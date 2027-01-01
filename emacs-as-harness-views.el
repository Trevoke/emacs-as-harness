;;; emacs-as-harness-views.el --- Views of Conversations -*- lexical-binding: t -*-

;; Copyright (C) 2026 Aldric Giacomoni

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Code:

; UC-114: Install the harness, Success guarantee
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
; Emacs packages, An autoload names the file that loads all the command needs
; UI-168: The command that starts a Conversation
;;;###autoload (autoload 'emacs-as-harness-start-conversation "emacs-as-harness-views" nil t)
; UI-32: The command that starts a Conversation that can edit
;;;###autoload (autoload 'emacs-as-harness-start-change "emacs-as-harness-views" nil t)
; UI-158: The command that resumes a Conversation
;;;###autoload (autoload 'emacs-as-harness-resume-conversation "emacs-as-harness-views" nil t)
; UI-177: The command that stops a Conversation
;;;###autoload (autoload 'emacs-as-harness-stop-conversation "emacs-as-harness-views" nil t)
; UI-103: The command that forks a Conversation
;;;###autoload (autoload 'emacs-as-harness-fork-conversation "emacs-as-harness-views" nil t)
; UI-105: The command that reviews a Worktree's changes
;;;###autoload (autoload 'emacs-as-harness-review "emacs-as-harness-views" nil t)
; UI-19: The command that removes a Worktree
;;;###autoload (autoload 'emacs-as-harness-remove-worktree "emacs-as-harness-views" nil t)
; UI-85: The command that undoes a change to Emacs
;;;###autoload (autoload 'emacs-as-harness-undo-change "emacs-as-harness-views" nil t)
; UI-128: The command that has an Extension built
;;;###autoload (autoload 'emacs-as-harness-build-extension "emacs-as-harness-views" nil t)
; UI-144: The command that loads an Extension's file as it is now
;;;###autoload (autoload 'emacs-as-harness-load-extension "emacs-as-harness-views" nil t)
; UI-96: The command that turns Extensions off
;;;###autoload (autoload 'emacs-as-harness-toggle-extensions "emacs-as-harness-views" nil t)
; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
;;;###autoload (autoload 'emacs-as-harness-load-extensions "emacs-as-harness-views")

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision and Consequences
; ADR-16: Build the harness's own features as Extensions, Decision
(require 'emacs-as-harness)
(require 'emacs-as-harness-diff)
(require 'emacs-as-harness-escape)

; IO-133: The events an Extension can follow, Each field: session-id
; UC-107: Inspect a project read-only, Main success scenario step 2
(defvar emacs-as-harness-views--views nil
  "Views by session_id, each the Buffer of one.
A Conversation that told of an event and has no view has no more than its
session_id.")

; IO-133: The events an Extension can follow, Each field: type and operation
(defvar emacs-as-harness-views--trying nil
  "The session_ids of the Conversations whose last event is a request to load
an Extension, which is tried until the next.")

; UI-173: The view of one Conversation, case 5, "the time since the user sent the message"
(defvar emacs-as-harness-views--sent nil
  "By session_id, when the user sent the last message.")

; UI-173: The view of one Conversation, "What comes moves neither point, nor selected text, nor the text in the field"
; A text that grows ten times a second, while the user types
(defvar-local emacs-as-harness-views--came nil
  "Whether text was put in above the field since the last command ended.")

; UI-173: The view of one Conversation, "The status line says how the Conversation stands"
(defvar-local emacs-as-harness-views--standing nil
  "The status of the Conversation of this view, the words that say it, and how
many tokens it takes up and its model's context holds, each nil where not known.")

; UI-173: The view of one Conversation, case 5, "with a sign that moves"
(defvar emacs-as-harness-views--timer nil
  "The timer that moves the signs, while one is to move.")

; UI-173: The view of one Conversation, "In the field RET puts in a new line, and C-c C-c sends the message"
; UI-177: The command that stops a Conversation, "C-c C-k runs it in the view"
; UI-152: The question before the running Emacs is changed, "C-c C-k refuses from anywhere in the view"
(defvar-keymap emacs-as-harness-views-mode-map
  :doc "Keys of the view of a Conversation."
  "C-c C-c" #'emacs-as-harness-views-send
  "C-c C-k" #'emacs-as-harness-views-refuse-or-stop
  ; UI-173: The view of one Conversation, "TAB with point on that line opens and closes it"
  ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
  "TAB" `(menu-item "" emacs-as-harness-views-open-or-close
                    :filter ,(lambda (command)
                               (and (get-text-property (pos-bol) 'emacs-as-harness-views--fold)
                                    command)))
  ; UI-166: The Artifact of a table or a chart, "RET on its line in the view opens it"
  ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
  "RET" `(menu-item "" emacs-as-harness-views-open-artifact
                    :filter ,(lambda (command)
                               (and (get-text-property (pos-bol) 'emacs-as-harness-views--artifact)
                                    command)))
  ; UI-85: The command that undoes a change to Emacs, "where C-c C-u runs it"
  "C-c C-u" #'emacs-as-harness-undo-change)

; SG-2: Colours of the view of a Conversation, "a bar at its left and a name in one face, and a background in another" and the recommended faces
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defface emacs-as-harness-user-name
  '((default :inherit bold)
    (((class color) (background light)) :foreground "#2f6fd0")
    (((class color) (background dark)) :foreground "#7aa8f0"))
  "Face of the name and the bar of the user's message in a view."
  :group 'emacs-as-harness)

(defface emacs-as-harness-user
  '((((class color) (min-colors 256) (background light)) :background "#e8f0fc" :extend t)
    (((class color) (min-colors 256) (background dark)) :background "#1c2a40" :extend t))
  "Background of the user's message in a view."
  :group 'emacs-as-harness)

(defface emacs-as-harness-assistant-name
  '((default :inherit bold)
    (((class color) (background light)) :foreground "#7a4fb5")
    (((class color) (background dark)) :foreground "#b99aea"))
  "Face of the name and the bar of the assistant's message in a view."
  :group 'emacs-as-harness)

(defface emacs-as-harness-assistant
  '((((class color) (min-colors 256) (background light)) :background "#f5f1fa" :extend t)
    (((class color) (min-colors 256) (background dark)) :background "#2a2236" :extend t))
  "Background of the assistant's message in a view."
  :group 'emacs-as-harness)

(defface emacs-as-harness-question-name
  '((default :inherit bold)
    (((class color) (background light)) :foreground "#b35900")
    (((class color) (background dark)) :foreground "#ffb066"))
  "Face of the name and the bar of a question in a view."
  :group 'emacs-as-harness)

(defface emacs-as-harness-question
  '((((class color) (min-colors 256) (background light)) :background "#fff3e0" :extend t)
    (((class color) (min-colors 256) (background dark)) :background "#3a2a14" :extend t))
  "Background of a question in a view."
  :group 'emacs-as-harness)

(defface emacs-as-harness-field-name
  '((default :inherit bold)
    (((class color) (background light)) :foreground "#666666")
    (((class color) (background dark)) :foreground "#a8a8a8"))
  "Face of the name and the bar of the field in a view."
  :group 'emacs-as-harness)

(defface emacs-as-harness-field
  '((((class color) (min-colors 256) (background light)) :background "#f0f0f0" :extend t)
    (((class color) (min-colors 256) (background dark)) :background "#2a2a2a" :extend t))
  "Background of the field in a view."
  :group 'emacs-as-harness)

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
; UI-73: The question before a message not sent is lost
; A text that grows, in an ordinary Emacs Buffer, A view with a draft is modified, and is asked about before it is killed
; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
; A text that grows, in an ordinary Emacs Buffer, A read-only Buffer follows its newest text in each window
; A text that grows, in an ordinary Emacs Buffer, A narrow window truncates lines unless truncate-partial-width-windows is nil
; A text that grows, in an ordinary Emacs Buffer, With scroll-conservatively a window that changes its lines stays filled up to the newest text
; A text that grows, in an ordinary Emacs Buffer, A paragraph command takes the line above the field for part of the draft
(define-derived-mode emacs-as-harness-views-mode text-mode "Conversation"
  "Mode of the view of a Conversation."
  ; UI-173: The view of one Conversation, "emacs-as-harness shows an open [[UL-1][Conversation]] in a buffer of its own"
  :interactive nil
  ; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
  ; A text that grows, in an ordinary Emacs Buffer, What of the display settings reaches a question, and what keeps it out
  :after-hook (setq-local truncate-lines nil
                          truncate-partial-width-windows nil
                          auto-composition-mode nil)
  (setq-local font-lock-function #'ignore
              word-wrap t
              scroll-conservatively 101
              paragraph-start (concat "Message$\\|" paragraph-start)
              paragraph-separate (concat "Message$\\|" paragraph-separate))
  ; UI-173: The view of one Conversation, "these are no part of its text, and are not copied with it"
  (add-function :filter-return (local 'filter-buffer-substring-function)
                #'substring-no-properties)
  ; UI-173: The view of one Conversation, case 5
  (add-hook 'window-buffer-change-functions
            #'emacs-as-harness-views--keep-moving nil t)
  (add-hook 'kill-buffer-query-functions #'emacs-as-harness-views--may-kill-p nil t)
  ; UI-173: The view of one Conversation, "a search finds what is folded, and opens it where the search ends there"
  (add-hook 'isearch-mode-end-hook #'emacs-as-harness-views--open-found nil t)
  ; UI-173: The view of one Conversation, "What comes moves neither point, nor selected text, nor the text in the field"
  (add-hook 'post-command-hook #'emacs-as-harness-views--forget-points nil t)
  ; UI-173: The view of one Conversation, "that Buffer's directory while it is open and the user's home directory once it is not"
  (add-hook 'post-command-hook #'emacs-as-harness-views--keep-directory nil t))

; UI-144: The command that loads an Extension's file as it is now
; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
; A text that grows, in an ordinary Emacs Buffer, What of the display settings reaches a question, and what keeps it out
(define-derived-mode emacs-as-harness-views-loading-mode special-mode "Extension"
  "Mode of the Buffer that shows an Extension before it is loaded by a command."
  :interactive nil
  :after-hook (setq-local truncate-lines nil
                          truncate-partial-width-windows nil
                          auto-composition-mode nil)
  (setq-local font-lock-function #'ignore))

; UI-173: The view of one Conversation, "Say" 'Message' beside the field
(defconst emacs-as-harness-views--label-text "\nMessage\n"
  "The line above the field, with the line break before it.")

; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
(defvar-local emacs-as-harness-views--label nil
  "Where the line above the field begins, with the line break before it.")

; UI-173: The view of one Conversation, "which is anywhere in the field"
(defun emacs-as-harness-views--field ()
  "Where the field begins; the Buffer's end before there is one"
  (if emacs-as-harness-views--label
      (+ emacs-as-harness-views--label (length emacs-as-harness-views--label-text))
    (point-max)))

; UI-73: The question before a message not sent is lost, "more than spaces and line breaks"
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness-views--draft-p ()
  "Whether the field holds a message"
  (save-restriction
    (widen)
    (not (string-blank-p (buffer-substring-no-properties
                          (emacs-as-harness-views--field) (point-max))))))

; UI-73: The question before a message not sent is lost, its words
; UC-108: Follow several Conversations at once, Extension 3c
; A text that grows, in an ordinary Emacs Buffer, A view with a draft is modified, and is asked about before it is killed
(defun emacs-as-harness-views--may-kill-p ()
  "Whether the view in the current Buffer may be killed, asking where it must"
  (or (not (emacs-as-harness-views--draft-p))
      (let ((use-dialog-box nil))
        (yes-or-no-p "Kill this view, and lose the message you have not sent? "))))

; UI-73: The question before a message not sent is lost, case 1
; UC-108: Follow several Conversations at once, Extension 3c
; Windows and messages in Emacs, What is asked as Emacs is quit
(defun emacs-as-harness-views--may-quit-p ()
  "Whether Emacs may be quit, asking where it must"
  (or (not (seq-some (lambda (entry)
                       (and (buffer-live-p (cdr entry))
                            (with-current-buffer (cdr entry)
                              (emacs-as-harness-views--draft-p))))
                     emacs-as-harness-views--views))
      (let ((use-dialog-box nil))
        (yes-or-no-p "Quit Emacs, and lose what you have not sent? "))))

; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
(defun emacs-as-harness-views--protect (from to)
  "Have the user's editing leave the text from FROM to TO as it is"
  (add-text-properties from to '(read-only t front-sticky (read-only))))

; UI-152: The question before the running Emacs is changed, "Point is on the question, and both have been in sight, wherever the window is then: it approves"
; UI-85: The command that undoes a change to Emacs, "run with point on that change's line"
(defun emacs-as-harness-views--change-at (position &optional property)
  "The change of the question at POSITION, either end of it included, or nil.
With PROPERTY, what that property holds there instead, as the id of the change
whose line it is.  What stands in the field is neither."
  (let ((property (or property 'emacs-as-harness-views--change)))
    (and (< position (emacs-as-harness-views--field))
         (or (get-text-property position property)
             (and (> position (point-min))
                  (get-text-property (1- position) property))))))

; UI-152: The question before the running Emacs is changed
(defun emacs-as-harness-views--question-start (change)
  "Where the question about CHANGE begins"
  (text-property-any (point-min) (point-max) 'emacs-as-harness-views--change change))

; UI-152: The question before the running Emacs is changed, "both have been in sight"
(defun emacs-as-harness-views--question-end (start)
  "Where the last line of the question that begins at START ends"
  (1- (next-single-property-change
       start 'emacs-as-harness-views--change nil (point-max))))

; UI-152: The question before the running Emacs is changed, its words and examples
; ADR-16: Build the harness's own features as Extensions, Decision
; IO-153: What an Extension can do with a Conversation, Each field: asks and before
(defun emacs-as-harness-views--question (change)
  "The question about CHANGE, which its text carries"
  (let* ((arguments (plist-get change :arguments))
         (key (plist-get arguments :key))
         (buffer (plist-get arguments :buffer)))
    (propertize
     (if (equal (plist-get change :operation) "load_extension")
         (emacs-as-harness-views--load-question change)
       (format "Change this Emacs?\n%s in %s: %s → %s"
               ; A text that grows, in an ordinary Emacs Buffer, A right-to-left value is drawn in its place with a mark after it
               (if key (bidi-string-mark-left-to-right key) (plist-get arguments :target))
               (cond (key (or (plist-get arguments :keymap) "global-map"))
                     (buffer (bidi-string-mark-left-to-right buffer))
                     (t "every Buffer without its own value"))
               (bidi-string-mark-left-to-right (plist-get change :before))
               (bidi-string-mark-left-to-right
                (plist-get arguments (if key :command :value)))))
     'emacs-as-harness-views--change change)))

; UI-152: The question before the running Emacs is changed, "is drawn as its text is"
; A text that grows, in an ordinary Emacs Buffer, Right-to-left letters in code are drawn in another order than they stand in
(defun emacs-as-harness-views--mark-right-to-left (text)
  "TEXT with a left-to-right mark around each run of right-to-left letters"
  (with-temp-buffer
    (insert text)
    (goto-char (point-min))
    (let ((inside nil))
      (while (not (eobp))
        (let ((run (and (memq (get-char-code-property (char-after) 'bidi-class) '(R AL AN)) t)))
          (unless (eq run inside)
            (insert "\u200e")
            (setq inside run)))
        (forward-char))
      (when inside
        (insert "\u200e")))
    (buffer-string)))

; UI-149: The question before an Extension of one file is loaded, its words, its first, third, fourth, and fifth examples, and cases 2 to 4
; BR-66: The user is told what an Extension redefines, Example 3
; ADR-16: Build the harness's own features as Extensions, Decision
; ADR-12: Evaluate a model's Emacs Lisp in a separate Emacs, Decision
; IO-153: What an Extension can do with a Conversation, Each field: asks, arguments, before, and redefines
(defun emacs-as-harness-views--load-question (change)
  "The words of the question about CHANGE, which loads an Extension"
  (let* ((arguments (plist-get change :arguments))
         (text (plist-get arguments :text))
         (ended (string-suffix-p "\n" text))
         (lines (+ (cl-count ?\n text) (if ended 0 1)))
         (redefines (plist-get change :redefines))
         (before (plist-get change :before))
         ; IO-108: Arguments and results of the Tools that change Emacs, Each field: version
         (diff (and (not (equal before "no version"))
                    (emacs-as-harness-diff before text))))
    (emacs-as-harness-views--mark-right-to-left
     (format "Load %s into this Emacs?\nIt can do anything Emacs can. %s%s\n%s"
             (plist-get arguments :name)
             (if (= lines 1) "It has 1 line." (format "It has %d lines." lines))
             (if redefines
                 (format " It redefines: %s%s." (string-join (seq-take redefines 20) ", ")
                         (if (length> redefines 20)
                             (format " and %d more" (- (length redefines) 20))
                           ""))
               "")
             ; UI-149: The question before an Extension of one file is loaded, "is shown as an escape; line breaks, spaces, and tabs are shown as they are"
             (emacs-as-harness-escape-widthless
              (emacs-as-harness-escape-unseen
               (string-remove-suffix "\n" (or diff text)) t))))))

; UI-173: The view of one Conversation, its words and first example
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
; IO-153: What an Extension can do with a Conversation, Each field: shown, role, content, and line
(defun emacs-as-harness-views--insert (item)
  "Insert ITEM of what is shown at point, on a line of its own"
  (unless (bobp)
    (insert "\n"))
  (pcase item
    ((pred stringp) (insert item))
    ; UI-173: The view of one Conversation, "Four kinds of line do not fold"
    ; IO-153: What an Extension can do with a Conversation, Each field: not-done
    (`(:not-done ,line) (insert line))
    ; UI-173: The view of one Conversation, case 15
    (`(:artifact ,id :line ,line)
     (insert (propertize (concat line "   RET opens it")
                         'emacs-as-harness-views--artifact id)))
    ; UI-173: The view of one Conversation, cases 8 and 10
    (`(:fold ,words ,state)
     (insert (propertize (concat (if (eq state 'open) "▾ " "▸ ") words)
                         'emacs-as-harness-views--fold
                         (emacs-as-harness-views--fold-kind item))))
    ; UI-173: The view of one Conversation, case 11
    (:cut-off (insert "Cut off here."))
    (`(:thinking ,text) (insert text))
    ; A text that grows, in an ordinary Emacs Buffer, A right-to-left value is drawn in its place with a mark after it
    (`(:change ,id :line ,line)
     (insert (propertize
              (mapconcat #'bidi-string-mark-left-to-right (split-string line " → ") " → ")
              'emacs-as-harness-views--change-id id)))
    (`(:question ,change) (insert (emacs-as-harness-views--question change)))
    ; UI-152: The question before the running Emacs is changed, "which the last line of the question and the status line name"
    (`(:next ,change ,step)
     (insert (format "C-c C-c %s, C-c C-k refuse" step))
     (put-text-property (1- (line-beginning-position)) (point)
                        'emacs-as-harness-views--change change))
    (`(,role . ,content)
     ; UI-173: The view of one Conversation, "then 'You' or 'Assistant' over '[content]' for each message"
     (insert (if (equal role "user") "You" "Assistant"))
     (when content
       (insert "\n" content)))))

; SG-2: Colours of the view of a Conversation, "give each block a bar at its left"
; A text that grows, in an ordinary Emacs Buffer, A bar at the left of a block
(defconst emacs-as-harness-views--half-column
  '(when (display-graphic-p) . (space :width 0.5))
  "Draws half a column where Emacs can, and leaves a whole one in a terminal.")

(defun emacs-as-harness-views--bar (kind)
  "The bar at the left of a block of KIND, with the space after it"
  (let ((name (intern (format "emacs-as-harness-%s-name" kind))))
    (concat (propertize " " 'face (list :inherit name :inverse-video t)
                        'display emacs-as-harness-views--half-column)
            (propertize " " 'face (intern (format "emacs-as-harness-%s" kind))))))

; A text that grows, in an ordinary Emacs Buffer, A bar at the left of a block
(defun emacs-as-harness-views--cover (from to &rest properties)
  "Lay an overlay with PROPERTIES from FROM to TO, and return it.
It takes text typed at TO, and gives way to an overlay of any other priority
from -99 up, as that of `hl-line-mode'."
  (let ((overlay (make-overlay from to nil nil t)))
    ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
    (overlay-put overlay 'priority -100)
    (while properties
      (overlay-put overlay (pop properties) (pop properties)))
    overlay))

; UI-173: The view of one Conversation, "Each message, the question the Conversation asks, and the field is a block"
; UI-173: The view of one Conversation, "these are no part of its text, and are not copied with it"
; SG-2: Colours of the view of a Conversation, the blocks and "the line of a Tool request, and the one that stands for several: shadow"
(defun emacs-as-harness-views--dress (item from to)
  "Give the text of ITEM, FROM to TO with the line break after it, its looks"
  (let* ((kind (pcase item
                 (`("user" . ,_) 'user)
                 (`("assistant" . ,_) 'assistant)
                 (`(,(or :question :next) . ,_) 'question)))
         (face (if kind (intern (format "emacs-as-harness-%s" kind)) 'shadow))
         (bar (if kind
                  (emacs-as-harness-views--bar kind)
                (concat (propertize " " 'display emacs-as-harness-views--half-column)
                        " ")))
         (cover (lambda (from to face)
                  (emacs-as-harness-views--cover
                   from to 'face face 'line-prefix bar 'wrap-prefix bar
                   'emacs-as-harness-views--item-look t 'evaporate t))))
    (when (and kind (not (eq (car item) :next)))
      (let ((second (save-excursion (goto-char from) (1+ (pos-eol)))))
        (funcall cover from second
                 (list (intern (format "%s-name" face)) face))
        (setq from second)))
    (funcall cover from to face)))

; UI-173: The view of one Conversation, "and the field is a block" and "over the field"
(defvar-local emacs-as-harness-views--hint nil
  "The overlay on the word over the field, which shows what is to be done there.")

; SG-2: Colours of the view of a Conversation, the field
; A text that grows, in an ordinary Emacs Buffer, A bar at the left of a block
(defun emacs-as-harness-views--dress-field ()
  "Give the field and the word over it their looks"
  (let* ((from (1+ emacs-as-harness-views--label))
         (bar (emacs-as-harness-views--bar 'field)))
    (setq-local line-prefix bar
                wrap-prefix bar)
    (emacs-as-harness-views--cover from (point-max) 'face 'emacs-as-harness-field
                                   'line-prefix bar 'wrap-prefix bar)
    (setq emacs-as-harness-views--hint
          (emacs-as-harness-views--cover from (+ from (length "Message"))
                                         'face 'emacs-as-harness-field-name))))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
; A text that grows, in an ordinary Emacs Buffer, Only what is new is inserted, and it takes tens of milliseconds
(defvar-local emacs-as-harness-views--items nil
  "The items the view in this Buffer holds, in order, each with where it ends.")

; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end, which is anywhere in the field"
; A text that grows, in an ordinary Emacs Buffer, Point high in a long field takes the newest text out of sight
(defun emacs-as-harness-views--show-newest ()
  "Scroll the selected window to the newest text, keeping point in sight.
The Buffer's end is at the window's foot.  Where that would take the newest
text out of sight and point's line can be at the foot with it in sight, point's
line is there instead."
  (let ((newest (marker-position emacs-as-harness-views--label)))
    (cl-flet ((from-end () (save-excursion
                             (goto-char (point-max))
                             (recenter -1))))
      (from-end)
      (when (< newest (window-start))
        (recenter -1)
        (when (< newest (window-start))
          (from-end))))))

; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end, which is anywhere in the field"
; UI-173: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
; UI-173: The view of one Conversation, "while the user has text selected in it, it scrolls only as far as Emacs needs to keep point in the window"
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
; A text that grows, in an ordinary Emacs Buffer, A read-only Buffer follows its newest text in each window
; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
(defun emacs-as-harness-views--following (change)
  "Call CHANGE, which changes the current Buffer but not the draft, and follow.
The newest text is followed in each window that had point in the field, unless
text is selected.  A place on the line above the field keeps its number where no
question is in the view before or after; any other stays with its text."
  (let* ((windows (get-buffer-window-list nil nil t))
         (field (emacs-as-harness-views--field))
         (asked (emacs-as-harness-views--asked))
         (above (seq-filter (lambda (window) (< (window-point window) field)) windows))
         (on-label (cl-loop for window in above
                            when (> (window-point window) emacs-as-harness-views--label)
                            collect (cons window (window-point window))))
         (follow (unless (region-active-p)
                   (seq-difference windows above)))
         (deactivate-mark nil))
    (funcall change)
    ; UI-152: The question before the running Emacs is changed, "As it is asked, point stays where it is, and is not on the question"
    (unless (or asked (emacs-as-harness-views--asked))
      (pcase-dolist (`(,window . ,point) on-label)
        (set-window-point window point)))
    (dolist (window follow)
      (with-selected-window window
        (emacs-as-harness-views--show-newest)))
    ; UI-173: The view of one Conversation, "while the user has text selected in it, it scrolls only as far as Emacs needs to keep point in the window"
    ; A text that grows, in an ordinary Emacs Buffer, Whether a place is in sight is known before redisplay, where point is in sight
    (when (and (region-active-p)
               (eq (window-buffer) (current-buffer))
               (not (pos-visible-in-window-p)))
      (recenter -1))))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
(defun emacs-as-harness-views--move-undo (shift)
  "Move the places `buffer-undo-list' records by SHIFT, changing that list itself.
It is written after `erc-update-undo-list'."
  ; A text that grows ten times a second, while the user types
  (let ((list (buffer-local-toplevel-value 'buffer-undo-list)))
    (unless (or (zerop shift) (atom list))
      (while list
        (let ((change (car list)))
          (cond
           ((integerp change) (setcar list (+ change shift)))
           ((or (atom change) (markerp (car change))))
           ((integerp (car change))
            (cl-incf (car change) shift)
            (cl-incf (cdr change) shift))
           ((stringp (car change))
            (cl-incf (cdr change) (if (natnump (cdr change)) shift (- shift))))
           ((null (car change))
            (let ((range (nthcdr 3 change)))
              (cl-incf (car range) shift)
              (cl-incf (cdr range) shift)))))
        (setq list (cdr list))))))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
(defun emacs-as-harness-views--above-field (change)
  "Call CHANGE, which changes only what is above the field of the current Buffer.
It is no change of the draft, to undo, to save, or to a window that follows."
  (emacs-as-harness-views--following
   (lambda ()
     (save-restriction
       (widen)
       (let ((field (emacs-as-harness-views--field)))
         ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
         (let ((buffer-undo-list t)
               (inhibit-read-only t)
               (modified (buffer-modified-p)))
           (funcall change)
           ; UI-173: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified"
           ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
           (restore-buffer-modified-p modified))
         (let ((shift (- (emacs-as-harness-views--field) field)))
           (unless (zerop shift)
             (setq emacs-as-harness-views--came t))
           (emacs-as-harness-views--move-undo shift)
           ; UI-173: The view of one Conversation, "What comes moves neither point, nor selected text, nor the text in the field"
           ; A text that grows ten times a second, while the user types
           (when (and isearch-mode (>= isearch-opoint field))
             (cl-incf isearch-opoint shift))))))))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
; A text that grows, in an ordinary Emacs Buffer, Only what is new is inserted, and it takes tens of milliseconds
; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
(defun emacs-as-harness-views--put (shown)
  "Have the view in the current Buffer hold SHOWN above its field.
The items at its start and at its end that are the same as before are left as
they are, so that what comes in between them is inserted and nothing else."
  (let ((old emacs-as-harness-views--items)
        (kept nil)
        (tail nil))
    ; UI-173: The view of one Conversation, "A message of the model is shown as it is written, and so is its thinking"
    (emacs-as-harness-views--lengthen old shown)
    (while (and old shown (equal (car (car old)) (car shown)))
      (push (pop old) kept)
      (pop shown))
    ; UI-152: The question before the running Emacs is changed, "As it is asked, point stays where it is, and is not on the question"
    ; A text that grows, in an ordinary Emacs Buffer, Replacing only what differs leaves places with their text
    (when kept
      (setq old (reverse old)
            shown (reverse shown))
      (while (and old shown (equal (car (car old)) (car shown)))
        (push (pop old) tail)
        (pop shown))
      (setq old (nreverse old)
            shown (nreverse shown)))
    ; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
    (when (or old shown (not emacs-as-harness-views--label))
      (emacs-as-harness-views--above-field
       (lambda ()
         (let ((opening (not emacs-as-harness-views--label)))
           (save-excursion
             (unless emacs-as-harness-views--label
               (goto-char (point-min))
               (insert emacs-as-harness-views--label-text)
               (emacs-as-harness-views--protect (point-min) (point))
               ; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
               (put-text-property (1- (point)) (point) 'rear-nonsticky t)
               (setq emacs-as-harness-views--label (copy-marker (point-min) t))
               (emacs-as-harness-views--dress-field)
               ; IO-153: What an Extension can do with a Conversation, Each field: end
               (setq-local emacs-as-harness-view-end
                           emacs-as-harness-views--label))
             (let* ((from (if kept (cdr (car kept)) (point-min)))
                    (to (cond ((not tail) emacs-as-harness-views--label)
                              (old (cdr (car (last old))))
                              (t from)))
                    (ends nil)
                    (new (with-temp-buffer
                           ; UI-173: The view of one Conversation, its words and first example
                           (when kept
                             (insert " "))
                           (let ((start (point)))
                             (dolist (item shown)
                               (emacs-as-harness-views--insert item)
                               (push (cons item (- (point) start)) ends))
                             (emacs-as-harness-views--protect start (point))
                             (buffer-substring start (point))))))
               ; UI-173: The view of one Conversation, "and otherwise stays still until point is there again"
               ; A text that grows, in an ordinary Emacs Buffer, Replacing only what differs leaves places with their text
               ; A text that grows, in an ordinary Emacs Buffer, A string given to replace-region-contents stays in a work buffer of Emacs
               ; UC-110: Get the model's answer in a Conversation, Main success scenario step 1
               ; A text that grows, in an ordinary Emacs Buffer, Comparing texts that differ much takes time that grows with the square of their size
               (replace-region-contents from to
                                        (substring-no-properties new)
                                        0.05 64)
               (pcase-dolist (`(,beg ,end ,properties) (object-intervals new))
                 (set-text-properties (+ from beg) (+ from end) properties))
               (pcase-dolist (`(,item . ,end) (nreverse ends))
                 (push (cons item (copy-marker (+ from end))) kept))))
           ; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
           (when opening
             (goto-char (point-max))))
         (setq emacs-as-harness-views--items (append (reverse kept) tail))
         ; UI-173: The view of one Conversation, "is a block"
         (save-restriction
           (widen)
           ; A text that grows, in an ordinary Emacs Buffer, Only what is new is inserted, and it takes tens of milliseconds
           ; What is new, and the item before it, whose line break may be new
           (let* ((items emacs-as-harness-views--items)
                  (beyond (length kept))
                  (first (max 0 (- beyond (length shown) 1)))
                  (start (if (= first 0)
                             (point-min)
                           (1+ (cdr (nth (1- first) items))))))
             ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
             (remove-overlays start
                              (1+ (if (= beyond 0) start (cdr (nth (1- beyond) items))))
                              'emacs-as-harness-views--item-look t)
             (pcase-dolist (`(,item . ,end) (take (- beyond first) (nthcdr first items)))
               (emacs-as-harness-views--dress item start
                                              (setq start (1+ end)))))
           (emacs-as-harness-views--hide)))))))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
; UI-173: The view of one Conversation, "A message of the model is shown as it is written, and so is its thinking"
(defun emacs-as-harness-views--more (old new)
  "What the item NEW has at its end that OLD lacks, where it has all of OLD.
It is nil where they are not the same text of the model, the one longer."
  (pcase (list old new)
    ((or `((:thinking ,before) (:thinking ,after))
         `(("assistant" . ,before) ("assistant" . ,after)))
     (and (stringp before)
          (stringp after)
          (< (length before) (length after))
          (string-prefix-p before after)
          (substring after (length before))))))

; UI-173: The view of one Conversation, "A message of the model is shown as it is written, and so is its thinking"
; SG-2: Colours of the view of a Conversation
; A text that grows ten times a second, while the user types
(defun emacs-as-harness-views--lengthen (items shown)
  "Put in, at the end of each of ITEMS, what its place in SHOWN has more of.
ITEMS are those of the view, and are looked at as long as each is in its place
in SHOWN, as it was or longer."
  (let ((grown nil)
        (more nil))
    (while (and items shown
                (or (equal (car (car items)) (car shown))
                    (setq more (emacs-as-harness-views--more
                                (car (car items)) (car shown)))))
      (when more
        (push (list (car items) (car shown) more) grown)
        (setq more nil))
      (pop items)
      (pop shown))
    (when grown
      (emacs-as-harness-views--above-field
       (lambda ()
         (pcase-dolist (`(,entry ,item ,text) (nreverse grown))
           (save-excursion
             (goto-char (cdr entry))
             (insert text)
             (emacs-as-harness-views--protect (cdr entry) (point))
             (setcar entry item)
             (set-marker (cdr entry) (point)))))))))

; UI-43: The reply where a transcript cannot be written
; UI-156: The reply where the model provider gives no answer, its words and examples
(defun emacs-as-harness-views--reply-p (item)
  "Whether ITEM is a reply of the harness, which stands after the messages"
  (and (stringp item)
       (string-match-p (concat "\\`\\(?:The transcript cannot be written, "
                               "\\|The model provider did not answer: "
                               "\\|The answer was cut off: \\)")
                       item)))

; UI-173: The view of one Conversation, "folded into one line above the text or the Tool requests it led to" and case 8
(defun emacs-as-harness-views--fold-kind (item)
  "`thinking' or `tools' where ITEM is a line that folds, by what it folds"
  (when (eq (car-safe item) :fold)
    (if (equal (nth 1 item) "Thinking") 'thinking 'tools)))

; UI-173: The view of one Conversation, "with the thinking between the same messages" and "Four kinds of line do not fold"
(defun emacs-as-harness-views--foldable-p (item)
  "Whether ITEM folds with the lines of Tool requests between two messages"
  (or (stringp item)
      (eq (car-safe item) :thinking)
      (eq (emacs-as-harness-views--fold-kind item) 'thinking)))

; UI-173: The view of one Conversation, "Once the answer to a message is there" and "Four kinds of line do not fold, and stay in sight in their place"
(defun emacs-as-harness-views--with-folds (shown states &optional running)
  "SHOWN, with a line over each thinking, and one before each group that folds.
STATES is a cons of what says in order whether each line for Tools is `open' or
`closed', where it ends no more are put in, and of the same for thinking, where
one it does not say is closed.  Where STATES is t, all are put in, closed.
RUNNING is non-nil where the Conversation is running."
  (let ((items nil)
        (group nil)
        ; UI-173: The view of one Conversation, "Once the answer to a message is there"
        ; IO-153: What an Extension can do with a Conversation, Each field: shown
        (answered (if (and running (equal (car-safe (car (last shown))) "assistant"))
                      nil
                    'unknown)))
    ; UI-173: The view of one Conversation, "Once the answer to a message is there"
    (dolist (item (reverse shown))
      (cond
       ; UI-173: The view of one Conversation, "Once the answer to a message is there"
       ((and (not group)
             (emacs-as-harness-views--reply-p item)
             (seq-every-p #'emacs-as-harness-views--reply-p items))
        (push item items))
       ; UI-173: The view of one Conversation, "Once the answer to a message is there"
       ((not (stringp (car-safe item)))
        (progn (push item group)
               (when (eq answered 'unknown)
                 (setq answered nil))))
       (t
        (when (eq answered 'unknown)
          (setq answered t))
        (let ((plain (seq-count #'stringp group)))
          ; UI-173: The view of one Conversation, "where two or more of the lines of Tool requests could fold; where only one could, it stays as it is", and case 8
          (when (and answered (< 1 plain))
            (let ((before (seq-take-while
                           (lambda (line)
                             (not (emacs-as-harness-views--foldable-p line)))
                           group))
                  (words (format "%s%d Tools used"
                                 (if (assq :thinking group) "Thinking, " "")
                                 plain)))
              (setq group (append before
                                  (list (list :fold words 'closed))
                                  (nthcdr (length before) group))))))
        (setq items (cons item (nconc group items))
              group nil)
        (when (equal (car item) "user")
          (setq answered 'unknown)))))
    (let ((tools (if (eq states t) t (car states)))
          (thoughts (and (consp states) (cdr states))))
      (mapcan (lambda (item)
                (pcase item
                  (`(:fold ,words ,_)
                   (cond ((eq tools t) (list item))
                         (tools (list (list :fold words (pop tools))))))
                  ; UI-173: The view of one Conversation, case 10
                  (`(:thinking ,_)
                   (list (list :fold "Thinking" (or (pop thoughts) 'closed)) item))
                  (_ (list item))))
              (nconc group items)))))

; UI-173: The view of one Conversation, "TAB with point on that line opens and closes it"
(defun emacs-as-harness-views--states ()
  "Whether each line that folds in the view is open or closed, in order, as a
cons of those for Tools and those for thinking; t where the view holds nothing"
  (if (not emacs-as-harness-views--items)
      t
    (cl-flet ((of (kind)
                (cl-loop for (item) in emacs-as-harness-views--items
                         when (eq (emacs-as-harness-views--fold-kind item) kind)
                         collect (nth 2 item))))
      (cons (of 'tools) (of 'thinking)))))

(defun emacs-as-harness-views--ranges ()
  "Each item of the view with where it begins and ends"
  (let ((start (point-min)))
    (mapcar (lambda (entry)
              (prog1 (list (car entry) start (marker-position (cdr entry)))
                (setq start (1+ (cdr entry)))))
            emacs-as-harness-views--items)))

; UI-173: The view of one Conversation, "one that has point or selected text in it, or is thinking the user opened, as the answer comes, with those that would fold with it, until TAB closes them"
(defun emacs-as-harness-views--held-p (ranges)
  "Whether point or selected text is in a line that would fold of RANGES, which
are items with where they begin and end, up to the next message"
  (let ((places (or (mapcar #'window-point (get-buffer-window-list nil nil t))
                    (list (point)))))
    (cl-loop for (item from to) in ranges
             ; UI-173: The view of one Conversation, "with those that would fold with it"
             until (stringp (car-safe item))
             thereis (and (emacs-as-harness-views--foldable-p item)
                          ; UI-173: The view of one Conversation, "or is thinking the user opened"
                          (or (equal item '(:fold "Thinking" open))
                              (seq-some (lambda (place) (<= from place to))
                                        places)
                              (and (region-active-p)
                                   (<= (region-beginning) to)
                                   (<= from (region-end))))))))

; UI-173: The view of one Conversation, "Once the answer to a message is there"
; A text that grows, in an ordinary Emacs Buffer, Comparing texts that differ much takes time that grows with the square of their size
(defun emacs-as-harness-views--fold-new (shown &optional running)
  "Put in the lines that the view does not have yet for those of SHOWN that fold.
RUNNING is non-nil where the Conversation is running.
Each is inserted before the entry of the items that comes to follow it, so that
no text is compared, and all of them in one change."
  (let ((old (seq-count (lambda (entry)
                          (eq (emacs-as-harness-views--fold-kind (car entry)) 'tools))
                        emacs-as-harness-views--items))
        (ranges (emacs-as-harness-views--ranges))
        (entries emacs-as-harness-views--items)
        (before nil)
        (new nil))
    (dolist (item (emacs-as-harness-views--with-folds shown t running))
      (if (and (eq (emacs-as-harness-views--fold-kind item) 'tools) (= old 0))
          (push (list before
                      (list :fold (nth 1 item)
                            (if (emacs-as-harness-views--held-p ranges)
                                'open
                              'closed)))
                new)
        (when (eq (emacs-as-harness-views--fold-kind item) 'tools)
          (cl-decf old))
        (setq before entries
              entries (cdr entries)
              ranges (cdr ranges))))
    (when new
      (emacs-as-harness-views--insert-folds new))))

; UI-173: The view of one Conversation, "fold into one line"
; A text that grows, in an ordinary Emacs Buffer, Only what is new is inserted, and it takes tens of milliseconds
(defun emacs-as-harness-views--insert-folds (folds)
  "Put in FOLDS, each a list of the cons of the items it follows and its item"
  (emacs-as-harness-views--above-field
   (lambda ()
     (save-excursion
       (pcase-dolist (`(,before ,item) folds)
         (goto-char (cdr (car before)))
         (let ((from (point)))
           (emacs-as-harness-views--insert item)
           (emacs-as-harness-views--protect from (point))
           ; UI-173: The view of one Conversation, "is a block"
           (remove-overlays (1+ from) (1+ (point))
                            'emacs-as-harness-views--item-look t)
           (emacs-as-harness-views--dress item (1+ from) (1+ (point))))
         (setcdr before (cons (cons item (point-marker)) (cdr before)))))
     (emacs-as-harness-views--hide))))

; UI-173: The view of one Conversation, "fold into one line" and "a search finds what is folded, and opens it where the search ends there"
; A text that grows, in an ordinary Emacs Buffer, A bar at the left of a block
; Folded lines in a view
(defun emacs-as-harness-views--hide ()
  "Hide what each closed line folds, and no other text.
The text of closed thinking may lie within what a closed line for Tools hides."
  (let ((wanted nil)
        (closed nil)
        (thought nil)
        (run nil))
    (pcase-dolist (`(,item ,from ,to) (emacs-as-harness-views--ranges))
      (pcase (emacs-as-harness-views--fold-kind item)
        ('tools (setq closed (eq (nth 2 item) 'closed)))
        ('thinking (setq thought (eq (nth 2 item) 'closed)))
        (_ (when (stringp (car-safe item))
             (setq closed nil))))
      (cond ((not (and closed (emacs-as-harness-views--foldable-p item)))
             (setq run nil))
            (run (setcdr run (1+ to)))
            (t (setq run (cons from (1+ to)))
               (push (cons 'tools run) wanted)))
      (when (and thought (eq (car-safe item) :thinking))
        (push (cons 'thinking (cons from (1+ to))) wanted)))
    (dolist (overlay (overlays-in (point-min) (point-max)))
      (when-let* ((kind (overlay-get overlay 'emacs-as-harness-views--fold)))
        (let ((range (cons kind (cons (overlay-start overlay) (overlay-end overlay)))))
          ; UI-173: The view of one Conversation, "a search finds what is folded, and opens it where the search ends there"
          ; Folded lines in a view
          (if-let* ((same (seq-find (lambda (other)
                                      (and (eq (car other) kind)
                                           (= (cadr other) (cadr range))))
                                    wanted)))
              (progn
                (setq wanted (delq same wanted))
                (move-overlay overlay (cadr same) (cddr same))
                ; SG-2: Colours of the view of a Conversation
                (overlay-put overlay 'line-prefix
                             (get-char-property (cddr same) 'line-prefix)))
            (delete-overlay overlay)))))
    (pcase-dolist (`(,kind ,from . ,to) wanted)
      (let ((overlay (make-overlay from to nil t)))
        (overlay-put overlay 'emacs-as-harness-views--fold kind)
        ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
        (overlay-put overlay 'invisible t)
        ; A screen line that begins with hidden text is drawn with that text's prefix
        (overlay-put overlay 'line-prefix (get-char-property to 'line-prefix))
        (overlay-put overlay 'isearch-open-invisible
                     (lambda (overlay)
                       (emacs-as-harness-views--turn-fold
                        (overlay-start overlay)
                        (overlay-get overlay 'emacs-as-harness-views--fold)
                        'open)))))))

; UI-173: The view of one Conversation, "What comes moves neither point, nor selected text, nor the text in the field"
; A text that grows ten times a second, while the user types
(defun emacs-as-harness-views--forget-points ()
  "Drop from `buffer-undo-list' the places of point that text put in made stale.
Emacs records where point was before a command, which text put in while the
command waited leaves behind, among the messages or in the draft."
  (let ((field (emacs-as-harness-views--field)))
    (dolist (change (and (consp buffer-undo-list) buffer-undo-list))
      (when (and (integerp change)
                 (or emacs-as-harness-views--came (< change field)))
        (setq buffer-undo-list (delq change buffer-undo-list)))))
  (setq emacs-as-harness-views--came nil))

; UI-173: The view of one Conversation, "a search finds what is folded, and opens it where the search ends there"
; Folded lines in a view
(defun emacs-as-harness-views--open-found ()
  "Open what a search backward found at the first character of hidden text.
Isearch takes point at the start of an overlay for outside it."
  (when (and isearch-success isearch-other-end (< (point) isearch-other-end)
             (not isearch-mode-end-hook-quit))
    ; Folded lines in a view
    (dolist (overlay (overlays-at (point)))
      (when (and (eql (overlay-start overlay) (point))
                 (overlay-get overlay 'emacs-as-harness-views--fold))
        (funcall (overlay-get overlay 'isearch-open-invisible) overlay)))))

; UI-173: The view of one Conversation, "TAB with point on that line opens and closes it" and "opens it where the search ends there"
(defun emacs-as-harness-views--turn-fold (position kind state)
  "Give the STATE to the last line of KIND that begins at or before POSITION"
  (let ((fold nil))
    (pcase-dolist (`(,item ,from ,_) (emacs-as-harness-views--ranges))
      (when (and (eq (emacs-as-harness-views--fold-kind item) kind) (<= from position))
        (setq fold item)))
    (emacs-as-harness-views--put
     (mapcar (pcase-lambda (`(,item . ,_))
               (if (eq item fold) (list :fold (nth 1 item) state) item))
             emacs-as-harness-views--items))))

; UI-173: The view of one Conversation, "TAB with point on that line opens and closes it"
(defun emacs-as-harness-views-open-or-close ()
  "Open or close what the line of point stands for: thinking, or Tool lines."
  (interactive nil emacs-as-harness-views-mode)
  (let ((open (save-excursion (beginning-of-line) (looking-at-p "▾"))))
    (emacs-as-harness-views--turn-fold
     (pos-bol)
     ; UI-173: The view of one Conversation, "TAB with point on that line opens and closes it"
     (or (get-text-property (pos-bol) 'emacs-as-harness-views--fold) 'tools)
     (if open 'closed 'open))))

; UI-166: The Artifact of a table or a chart, "RET on its line in the view opens it, and goes to it"
(declare-function emacs-as-harness-open-artifact "emacs-as-harness-artifacts" (session-id tool-call-id))
(defun emacs-as-harness-views-open-artifact ()
  "Open the Artifact whose line point is on."
  (interactive nil emacs-as-harness-views-mode)
  (emacs-as-harness-open-artifact
   emacs-as-harness-view-session-id
   (get-text-property (pos-bol) 'emacs-as-harness-views--artifact)))

; UI-152: The question before the running Emacs is changed, "under the request"
(defun emacs-as-harness-views--shown (conversation)
  "What the view of CONVERSATION holds: what is shown, and the question it asks"
  (let ((shown (emacs-as-harness-views--with-folds
                (plist-get conversation :shown) (emacs-as-harness-views--states)
                (eq (plist-get conversation :status) 'running)))
        (asks (plist-get conversation :asks))
        (held (emacs-as-harness-views--asked)))
    (if (not asks)
        shown
      ; A text that grows, in an ordinary Emacs Buffer, Replacing only what differs leaves places with their text
      (when (equal asks held)
        (setq asks held))
      (let ((after (1+ (cl-position :change shown :key #'car-safe :from-end t))))
        (append (seq-take shown after)
                (list (list :question asks)
                      (list :next asks (emacs-as-harness-views--step asks)))
                (nthcdr after shown))))))

; UI-152: The question before the running Emacs is changed
(defun emacs-as-harness-views--asked ()
  "The change of the question the view in the current Buffer holds, or nil"
  (cl-some (lambda (entry)
             (and (eq (car-safe (car entry)) :question) (cadr (car entry))))
           emacs-as-harness-views--items))

; UI-152: The question before the running Emacs is changed, "its start or its end has not been in sight"
(defun emacs-as-harness-views--invisible-p (from to)
  "Whether any of the text from FROM to TO is invisible, other than a mark
that the harness put there and hid"
  (while (and (< from to)
              (or (not (invisible-p from)) (eq (char-after from) ?\u200e)))
    (setq from (if (invisible-p from)
                   (1+ from)
                 (next-single-char-property-change from 'invisible nil to))))
  (< from to))

; UI-152: The question before the running Emacs is changed, "it shows the next part"
(defun emacs-as-harness-views--uncover ()
  "Have the whole question of the current Buffer's view able to be drawn.
Return non-nil where it was not."
  (let* ((cut (or (buffer-narrowed-p) (< 0 (window-hscroll))))
         (start (progn (widen)
                       (set-window-hscroll (selected-window) 0)
                       (emacs-as-harness-views--question-start
                        (emacs-as-harness-views--asked))))
         (end (emacs-as-harness-views--question-end start))
         (hidden (emacs-as-harness-views--invisible-p start end)))
    (dolist (overlay (overlays-in start end))
      (overlay-put overlay 'invisible nil))
    (with-silent-modifications
      (dolist (position (number-sequence start (1- end)))
        ; A text that grows, in an ordinary Emacs Buffer, A right-to-left value is drawn in its place with a mark after it
        (unless (eq (char-after position) ?\u200e)
          (remove-text-properties position (1+ position) '(invisible nil)))))
    (or cut hidden)))

; UI-152: The question before the running Emacs is changed, "Point is on the question, and both have been in sight, wherever the window is then: it approves"
; UC-64: Let a model change the running Emacs, Main success scenario step 2
(defvar emacs-as-harness-views--waiting nil
  "Whether keys waited as the last command ended, so that it may not be drawn.")

(defvar-local emacs-as-harness-views--start-seen nil
  "Whether the start of the question of this view has been in sight.")

(defvar-local emacs-as-harness-views--end-seen nil
  "Whether the end of the question of this view has been in sight, after its start.")

; UI-152: The question before the running Emacs is changed, "The end counts as in sight only once the start has been"
; UC-64: Let a model change the running Emacs, Main success scenario step 2
; A text that grows, in an ordinary Emacs Buffer, Lines taller than the default are counted as if they were not
; A text that grows, in an ordinary Emacs Buffer, What a window can have in sight without all of it being there to read
(defun emacs-as-harness-views--see ()
  "Note which ends of its view's question the selected window has in sight.
The window is as just drawn.  A line partly in sight is not.
Nothing is noted where the Buffer is narrowed, the window is scrolled sideways,
or any of the question is invisible."
  (with-current-buffer (window-buffer)
    (when-let* (((derived-mode-p 'emacs-as-harness-views-mode))
                ((not (buffer-narrowed-p)))
                ((zerop (window-hscroll)))
                (start (text-property-not-all (point-min) (point-max)
                                              'emacs-as-harness-views--change nil))
                (end (emacs-as-harness-views--question-end start))
                ((not (emacs-as-harness-views--invisible-p start end))))
      (when (pos-visible-in-window-p start)
        (setq emacs-as-harness-views--start-seen t))
      (when (and emacs-as-harness-views--start-seen (pos-visible-in-window-p end))
        (setq emacs-as-harness-views--end-seen t)))))

; UI-152: The question before the running Emacs is changed, "Each press of C-c C-c does one step, which the last line of the question and the status line name", and cases 4 and 5
; UI-149: The question before an Extension of one file is loaded, "where the last line says the next step as there, with load in place of approve"
(defun emacs-as-harness-views--step (change)
  "What C-c C-c does next with the question about CHANGE in the current Buffer"
  (let ((window (if (eq (window-buffer) (current-buffer))
                    (selected-window)
                  (get-buffer-window nil t))))
    (cond
     ((not (equal change (emacs-as-harness-views--change-at
                          (if window (window-point window) (point)))))
      "go to the question")
     ((not (and emacs-as-harness-views--start-seen emacs-as-harness-views--end-seen))
      "show the rest")
     ((equal (plist-get change :operation) "load_extension") "load")
     (t "approve"))))

; UI-152: The question before the running Emacs is changed, "That the last line changes is no change of the question"
; A text that grows, in an ordinary Emacs Buffer, Replacing only what differs leaves places with their text
(defun emacs-as-harness-views--tell-step ()
  "Have the last line of the question of the current Buffer's view say the step"
  (let ((step (emacs-as-harness-views--step (emacs-as-harness-views--asked))))
    (emacs-as-harness-views--put
     (mapcar (lambda (entry)
               (pcase (car entry)
                 (`(:next ,change ,_) (list :next change step))
                 (item item)))
             emacs-as-harness-views--items))
    (emacs-as-harness-views--draw-status)))

; UI-152: The question before the running Emacs is changed, "A key pressed before the last step was drawn is no further press"
; A text that grows, in an ordinary Emacs Buffer, redisplay draws also where a key waits
; A text that grows, in an ordinary Emacs Buffer, What keys that wait keep from being drawn
; A text that grows, in an ordinary Emacs Buffer, What a window can have in sight without all of it being there to read
(defun emacs-as-harness-views--note-drawn ()
  "As a command ends, draw its view's question, and note and say what that gives.
Where keys wait, and where one comes meanwhile, note that.  No error and no quit
leaves here: one would take this off the hook."
  (setq emacs-as-harness-views--waiting t)
  (unless (input-pending-p)
    (condition-case failure
        (progn
          (with-current-buffer (window-buffer)
            (when (and (derived-mode-p 'emacs-as-harness-views-mode)
                       (emacs-as-harness-views--asked))
              ; A text that grows, in an ordinary Emacs Buffer, What keys that wait keep from being drawn
              (when (redisplay)
                (emacs-as-harness-views--see))
              (emacs-as-harness-views--tell-step)
              (redisplay)))
          (setq emacs-as-harness-views--waiting (input-pending-p)))
      ((error quit) (message "%S" failure)))))

; UI-152: The question before the running Emacs is changed, "Any key the user has bound to the command that sends a message approves as C-c C-c does" and "M-x does not"
; A text that grows, in an ordinary Emacs Buffer, A command tells whether a key ran it by what the key is bound to
(defun emacs-as-harness-views--approving-key-p ()
  "Whether the command running sends, and the keys pressed are bound to it"
  (let ((send (indirect-function 'emacs-as-harness-views-send)))
    (and (eq (indirect-function this-command) send)
         (eq (indirect-function (key-binding (this-single-command-keys) t)) send))))

; UI-152: The question before the running Emacs is changed, "Once the user has answered, point is at the end of the field"
; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end"
(defun emacs-as-harness-views--leaving-a-gone-question (function)
  "Call FUNCTION, which updates the view in the current Buffer.
Where it takes the question away, the windows on it go to the end."
  (let* ((asked (emacs-as-harness-views--asked))
         (on-it (and asked
                     (seq-filter (lambda (window)
                                   (equal asked (emacs-as-harness-views--change-at
                                                 (window-point window))))
                                 (get-buffer-window-list nil nil t)))))
    (funcall function)
    (unless (emacs-as-harness-views--asked)
      (dolist (window on-it)
        (with-selected-window window
          (goto-char (point-max))
          (emacs-as-harness-views--show-newest))))))

; UI-173: The view of one Conversation, its words
; UI-152: The question before the running Emacs is changed, "A question shown anew, because what is there now changed meanwhile, is asked from the beginning: nothing of it has been in sight, and point that was on the one before is just above it"
; A text that grows, in an ordinary Emacs Buffer, Replacing only what differs leaves places with their text
(defun emacs-as-harness-views--update (conversation)
  "Bring the view in the current Buffer up to date with CONVERSATION"
  (let ((held (emacs-as-harness-views--asked)))
    (unless (equal held (plist-get conversation :asks))
      (setq emacs-as-harness-views--start-seen nil
            emacs-as-harness-views--end-seen nil)
      ; UI-152: The question before the running Emacs is changed, "and is not on the question"
      ; A text that grows, in an ordinary Emacs Buffer, Replacing only what differs leaves places with their text
      (emacs-as-harness-views--put (emacs-as-harness-views--with-folds
                                    (plist-get conversation :shown)
                                    (emacs-as-harness-views--states)
                                    (eq (plist-get conversation :status) 'running)))))
  (emacs-as-harness-views--put (emacs-as-harness-views--shown conversation))
  ; UI-173: The view of one Conversation, "Once the answer to a message is there"
  (emacs-as-harness-views--fold-new (plist-get conversation :shown)
                                    (eq (plist-get conversation :status) 'running))
  ; UI-173: The view of one Conversation, case 7
  (emacs-as-harness-views--show-status conversation))

; UI-173: The view of one Conversation, case 5
(defun emacs-as-harness-views--moving-p (buffer)
  "Whether BUFFER is a view in a window, of a Conversation that is running"
  (and (buffer-live-p buffer)
       (eq (car (buffer-local-value 'emacs-as-harness-views--standing buffer))
           'running)
       (get-buffer-window buffer t)))

; UI-173: The view of one Conversation, case 5, "with a sign that moves"
; UI-152: The question before the running Emacs is changed, "A key pressed before the last step was drawn is no further press"
; A text that grows, in an ordinary Emacs Buffer, A header line that changes by a timer
(defun emacs-as-harness-views--move ()
  "Move the sign of each view that has one, and end the timer where none does.
An error ends it too, and is told, so that it does not come back with each tick."
  (condition-case failure
      (let ((moving (seq-filter #'emacs-as-harness-views--moving-p
                                (mapcar #'cdr emacs-as-harness-views--views))))
        (dolist (buffer moving)
          (with-current-buffer buffer
            (emacs-as-harness-views--draw-status)))
        (unless moving
          (emacs-as-harness-views--stop-moving)))
    (error (emacs-as-harness-views--stop-moving)
           (message "%S" failure))))

; UI-173: The view of one Conversation, case 5
(defun emacs-as-harness-views--stop-moving ()
  "End the timer that moves the signs."
  (when emacs-as-harness-views--timer
    (cancel-timer emacs-as-harness-views--timer)
    (setq emacs-as-harness-views--timer nil)))

; UI-173: The view of one Conversation, case 5
(defun emacs-as-harness-views--keep-moving (&rest _)
  "Have the sign of the current Buffer's view move, where it has one to move"
  ; A header line that changes by a timer
  (when (and (not (memq emacs-as-harness-views--timer timer-list))
             (emacs-as-harness-views--moving-p (current-buffer)))
    (setq emacs-as-harness-views--timer
          (run-with-timer 0.2 0.2 #'emacs-as-harness-views--move))))

; UI-173: The view of one Conversation, cases 5 and 7
; SG-2: Colours of the view of a Conversation, the status
; A text that grows, in an ordinary Emacs Buffer, A header line that changes by a timer
; UI-173: The view of one Conversation, case 6
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; HTTP clients for Emacs, Numbers from a provider, and how they are written
(defun emacs-as-harness-views--size (tokens)
  "TOKENS as a number of thousands or millions"
  (if (< tokens 1000000000)
      (file-size-human-readable tokens 'si)
    (format "%dM" (/ tokens 1000000))))

(defun emacs-as-harness-views--draw-status ()
  "Have the header line of the current Buffer say how its Conversation stands"
  (pcase-let*
      ((`(,status ,words ,used ,total) emacs-as-harness-views--standing)
       (sent (alist-get emacs-as-harness-view-session-id
                        emacs-as-harness-views--sent nil nil #'equal))
       (now (float-time))
       ; UI-152: The question before the running Emacs is changed, "which the last line of the question and the status line name"
       (step (and (eq status 'asking)
                  (cl-some (lambda (entry)
                             (and (eq (car-safe (car entry)) :next)
                                  (nth 2 (car entry))))
                           emacs-as-harness-views--items)))
       (signs (if (char-displayable-p ?⠋) "⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏" "-\\|/")))
    (setq-local
     header-line-format
     (concat
      (propertize
       (cond ((eq status 'running)
              (concat (string (aref signs (mod (floor now 0.2) (length signs))))
                      " " words
                      ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
                      (when sent
                        (concat " " (format-seconds
                                     (if (< (- now sent) 3600)
                                         "%m:%.2s"
                                       "%h:%.2m:%.2s")
                                     (- now sent))))))
             (step (concat "● " words))
             (t words))
       'face (pcase status
               ('running 'success)
               ('asking 'warning)
               ('failed 'error)
               (_ 'shadow)))
      (and step (concat "   C-c C-c " step))
      ; UI-173: The view of one Conversation, case 6
      (and used
           (concat "   " (emacs-as-harness-views--size used)
                   (and total
                        (concat " of " (emacs-as-harness-views--size total)))))))))

; UI-173: The view of one Conversation, its words
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; A text that grows, in an ordinary Emacs Buffer, A new header line is drawn with nothing else changed
; UI-149: The question before an Extension of one file is loaded, "While the Extension is tried, '[status]' in the view is 'trying [Extension]'"
; IO-153: What an Extension can do with a Conversation, Each field: status and shown
(defun emacs-as-harness-views--show-status (conversation)
  "Show the status of CONVERSATION in the header line of the current Buffer"
  (let* ((status (plist-get conversation :status))
         (name (and (eq status 'running)
                    (member emacs-as-harness-view-session-id
                            emacs-as-harness-views--trying)
                    (seq-some
                     (lambda (item)
                       (and (stringp item)
                            (string-match "\\`load_extension \\([a-z][a-z0-9-]*\\)\\'" item)
                            (match-string 1 item)))
                     (reverse (seq-take-while
                               (lambda (item) (not (stringp (car-safe item))))
                               (reverse (plist-get conversation :shown))))))))
    ; UI-173: The view of one Conversation, "'Message   C-c C-c send · RET new line' over the field" and case 7
    (when emacs-as-harness-views--hint
      (overlay-put emacs-as-harness-views--hint 'after-string
                   (propertize (if (eq status 'asking)
                                   "   answer the question first"
                                 "   C-c C-c send · RET new line")
                               'face '(shadow emacs-as-harness-field))))
    (setq emacs-as-harness-views--standing
          (list status
                (if name (concat "trying " name) (symbol-name status))
                (plist-get conversation :context-used)
                (plist-get conversation :context-total)))
    (emacs-as-harness-views--draw-status)
    (emacs-as-harness-views--keep-moving)))

; UI-70: The notice that a Conversation has its answer, or gets none
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness-views--name (session-id shown)
  "Name of the Buffer of the view of SESSION-ID, which shows SHOWN"
  (let ((line (seq-find (lambda (line) (not (equal line "")))
                        (mapcar (lambda (line)
                                  (reverse (string-trim-left
                                            (reverse (string-trim-left line)))))
                                ; UI-178: The list of Conversations, case 2
                                (string-lines (or (cdr (assoc "user" shown))
                                                  "no message yet"))))))
    (format "%s (%s)"
            (if (length> line 40) (concat (string-limit line 40) "…") line)
            session-id)))

; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
(defun emacs-as-harness-views--empty (sent from to)
  "Take SENT out of the field, and begin its undo anew.
FROM and TO are the markers put around it as it was sent; where the text between
them is no longer SENT, the field keeps its text."
  (save-restriction
    (widen)
    (when (equal sent (buffer-substring-no-properties from to))
      (emacs-as-harness-views--following
       (lambda ()
         (let ((buffer-undo-list t))
           (delete-region from to)
           ; UI-173: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified"
           (when (= (emacs-as-harness-views--field) (point-max))
             (set-buffer-modified-p nil)))))
      (setq buffer-undo-list nil))))

; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
; IO-133: The events an Extension can follow, Each field: type, and the paragraph on the writer
(defvar emacs-as-harness-views--sending nil
  "What a view is sending, or nil.
The session_id, the text, and a marker at each of its ends in the view's Buffer.")

; UI-173: The view of one Conversation, "In the field RET puts in a new line, and C-c C-c sends the message"
; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript, and keeps its text otherwise"
; UI-173: The view of one Conversation, case 1
; UI-152: The question before the running Emacs is changed, "Point is on the question, and both have been in sight, wherever the window is then: it approves", and case 1
; UI-152: The question before the running Emacs is changed, "Any key the user has bound to the command that sends a message approves as C-c C-c does"
; BR-28: An Approval covers one exact change, Example 3
; UC-108: Follow several Conversations at once, Main success scenario step 3 and Extensions 3a and 3b
; UI-152: The question before the running Emacs is changed, "A keyboard macro neither approves nor refuses", and case 2
; Describing the running Emacs from Emacs Lisp, Which keymaps the ones Emacs reads answers and keys from inherit from, and how a keyboard macro is told apart
; A text that grows, in an ordinary Emacs Buffer, A message given within a keyboard macro is gone when it ends
; IO-153: What an Extension can do with a Conversation, Format, send, and Each field: written, running, empty, and unwritten
; ADR-16: Build the harness's own features as Extensions, Decision
(defun emacs-as-harness-views-send ()
  "Send what the field holds to the Conversation the view shows.
While a change is asked about, send nothing, and do one step: with point off the
question, or its start not yet in sight, go to it; then scroll on until its end
has been; then approve, where a key bound to this command was pressed."
  (interactive nil emacs-as-harness-views-mode)
  (let ((change (emacs-as-harness-views--change-at (point))))
    (cond
     ((and change executing-kbd-macro)
      (user-error "A keyboard macro cannot answer this question."))
     ((not (plist-get (emacs-as-harness-conversation emacs-as-harness-view-session-id) :asks))
      (emacs-as-harness-views--send-field))
     ; UI-152: The question before the running Emacs is changed, "A key pressed before the last step was drawn is no further press"
     ((and change emacs-as-harness-views--waiting))
     ; UI-152: The question before the running Emacs is changed, "it goes to the first line of the question, and does nothing else; the field keeps its text", "it shows the next part, scrolling to the start", and case 1
     ; A text that grows, in an ordinary Emacs Buffer, A key pressed twice is run on what the first left, drawn or not
     ((not (and change emacs-as-harness-views--start-seen))
      (deactivate-mark)
      (emacs-as-harness-views--uncover)
      (goto-char (emacs-as-harness-views--question-start
                  (emacs-as-harness-views--asked)))
      (recenter 0)
      (when (and (not change) (emacs-as-harness-views--draft-p))
        (message "Answer the question first.")))
     ; UI-152: The question before the running Emacs is changed, "or, once that has been in sight, on by a window"
     ((not emacs-as-harness-views--end-seen)
      ; UI-152: The question before the running Emacs is changed, "so that C-c C-c passes over nothing of a long question"
      (unless (emacs-as-harness-views--uncover)
        (scroll-up))
      (goto-char (max (emacs-as-harness-views--question-start change) (window-start))))
     ; UI-152: The question before the running Emacs is changed, "M-x does not"
     ((not (emacs-as-harness-views--approving-key-p)))
     ((not (emacs-as-harness-views--answer change t))
      (emacs-as-harness-views--leaving-a-gone-question
       (lambda ()
         (emacs-as-harness-views--update
          (emacs-as-harness-conversation emacs-as-harness-view-session-id))))))))

; UI-173: The view of one Conversation, "In the field RET puts in a new line, and C-c C-c sends the message"
(defun emacs-as-harness-views--send-field ()
  "Send what the field of the current Buffer holds"
  ; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
  (let ((emacs-as-harness-views--sending
         (save-restriction
           (widen)
           (let ((field (emacs-as-harness-views--field)))
             (list emacs-as-harness-view-session-id
                   (buffer-substring-no-properties field (point-max))
                   (copy-marker field t)
                   (point-max-marker))))))
    (when (eq (emacs-as-harness-send-message
               emacs-as-harness-view-session-id
               (nth 1 emacs-as-harness-views--sending))
              'running)
      (message "This Conversation is still running."))))

; UI-152: The question before the running Emacs is changed, "Once the user has answered, point is at the end of the field"
(defun emacs-as-harness-views--answer (change approved)
  "Answer CHANGE, as APPROVED says; return nil where it is not asked about now.
Once it is answered, point is at the end of the field."
  ; IO-133: The events an Extension can follow, Format
  (when (save-current-buffer
          (emacs-as-harness-answer-change emacs-as-harness-view-session-id change approved))
    (goto-char (point-max))
    t))

; UI-152: The question before the running Emacs is changed, "C-c C-k refuses from anywhere in the view"
; UI-177: The command that stops a Conversation, "while a question that names that key is open in the view, it answers the question"
(defun emacs-as-harness-views-refuse-or-stop ()
  "Refuse the change the Conversation asks about; where none is, stop it."
  (interactive nil emacs-as-harness-views-mode)
  (let ((change (plist-get (emacs-as-harness-conversation emacs-as-harness-view-session-id)
                           :asks)))
    (cond ((not change) (emacs-as-harness-stop-conversation))
          (executing-kbd-macro
           (user-error "A keyboard macro cannot answer this question."))
          (t (emacs-as-harness-views--answer change nil)))))

; UI-85: The command that undoes a change to Emacs, its words and example
; UI-84: The reply once a change is undone, or not, case 2
; IO-153: What an Extension can do with a Conversation, Format, undo, and Each field: no-change
; ADR-16: Build the harness's own features as Extensions, Decision
(defun emacs-as-harness-undo-change ()
  "Undo the change to the running Emacs whose line point is on."
  (interactive)
  (let ((id (and (derived-mode-p 'emacs-as-harness-views-mode)
                 (emacs-as-harness-views--change-at
                  (point) 'emacs-as-harness-views--change-id))))
    (when (or (not id)
              ; IO-133: The events an Extension can follow, Format
              (eq (save-current-buffer
                    (emacs-as-harness-undo emacs-as-harness-view-session-id id))
                  'no-change))
      (message "No change here."))))

; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
; A text that grows, in an ordinary Emacs Buffer, Settings that cut, hide, or turn a question after its view is made
(defconst emacs-as-harness-views--question-settings
  '((truncate-lines . nil)
    (truncate-partial-width-windows . nil)
    (bidi-paragraph-direction . left-to-right)
    (display-line-numbers . nil)
    (tab-width . 8)
    (selective-display . nil))
  "What the view has while it shows a question, however each came to be set.")

; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
; A text that grows, in an ordinary Emacs Buffer, What of the display settings reaches a question, and what keeps it out
(defvar emacs-as-harness-views--tables (make-hash-table :test #'eq :weakness 'key)
  "By display table of the harness's, a cons of the table its window had
before and the text of the question it was last filled for.")

; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
; A text that grows, in an ordinary Emacs Buffer, What of the display settings reaches a question, and what keeps it out
(defun emacs-as-harness-views--draw-question (window)
  "Have the question WINDOW shows drawn as its text is.
A window's own display table stands above every other, and one that draws each
character of the question as itself also keeps `glyphless-char-display' from
them.  Where WINDOW shows no question, give it back the table it had."
  (with-current-buffer (window-buffer window)
    (let* ((from (and (derived-mode-p 'emacs-as-harness-views-mode
                                      'emacs-as-harness-views-loading-mode)
                      (text-property-not-all (point-min) (point-max)
                                             'emacs-as-harness-views--change nil)))
           (text (and from (buffer-substring-no-properties
                            from (next-single-property-change
                                  from 'emacs-as-harness-views--change nil (point-max)))))
           (table (window-display-table window))
           (ours (and table (gethash table emacs-as-harness-views--tables))))
      ; UI-152: The question before the running Emacs is changed, "is drawn as its text is"
      (when text
        (pcase-dolist (`(,variable . ,value) emacs-as-harness-views--question-settings)
          (unless (equal (symbol-value variable) value)
            (set (make-local-variable variable) value))))
      (cond
       ((not text)
        (when ours (set-window-display-table window (car ours))))
       ((not (equal text (cdr ours)))
        (let ((filled (if ours table (make-display-table))))
          (mapc (lambda (char) (aset filled char (vector char))) text)
          (puthash filled (cons (if ours (car ours) table) text)
                   emacs-as-harness-views--tables)
          (set-window-display-table window filled)))))))

; UI-173: The view of one Conversation, "The directory of that buffer"
; IO-153: What an Extension can do with a Conversation, Each field: directory
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
(defvar-local emacs-as-harness-views--beside nil
  "The session_id of the Conversation this Buffer stands beside a view of.
It is then in the directory of that view.")

; UI-173: The view of one Conversation, "that Buffer's directory while it is open and the user's home directory once it is not"
; UI-166: The Artifact of a table or a chart, "Its directory is that of the Conversation's view"
; IO-153: What an Extension can do with a Conversation, Each field: directory
(defun emacs-as-harness-views--keep-directory ()
  "Bring the directory of the current Buffer up to date.
No event tells that the Buffer of a Conversation was killed."
  (when-let* ((session-id (or emacs-as-harness-view-session-id
                              emacs-as-harness-views--beside))
              (directory (emacs-as-harness-view-directory session-id)))
    (set-buffer-local-toplevel-value 'default-directory directory)))

; UI-166: The Artifact of a table or a chart, "Its directory is that of the Conversation's view"
(defun emacs-as-harness-views--set-directory (session-id)
  "Give the views of SESSION-ID, and what stands beside them, their directory."
  (when-let* ((directory (emacs-as-harness-view-directory session-id)))
    (dolist (buffer (buffer-list))
      (when (equal session-id (or (buffer-local-value 'emacs-as-harness-view-session-id buffer)
                                  (buffer-local-value 'emacs-as-harness-views--beside buffer)))
        (with-current-buffer buffer
          ; Emacs Lisp HTTP and JSON interfaces, A setq under a let of a Buffer's variable changes the bound value
          (set-buffer-local-toplevel-value 'default-directory directory))))))

; UC-107: Inspect a project read-only, Main success scenario step 2
; ADR-15: Use what Emacs and its packages have before writing our own, Consequences
; UI-157: The reply where a function that follows events fails
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
(defun emacs-as-harness-views--open (session-id conversation)
  "Open the view of SESSION-ID over what is read of CONVERSATION; return it"
  (let ((window (selected-window))
        (current (current-buffer))
        (buffer (generate-new-buffer
                 (emacs-as-harness-views--name
                  session-id (plist-get conversation :shown))))
        (opened nil))
    (unwind-protect
        (progn
          (with-current-buffer buffer
            (emacs-as-harness-views-mode)
            ; UI-70: The notice that a Conversation has its answer, or gets none, its words
            ; ADR-16: Build the harness's own features as Extensions, Decision
            ; IO-153: What an Extension can do with a Conversation, Each field: view
            (setq-local emacs-as-harness-view-session-id session-id)
            (emacs-as-harness-views--set-directory session-id)
            (emacs-as-harness-views--show-status conversation))
          (pop-to-buffer buffer)
          (emacs-as-harness-views--put (emacs-as-harness-views--shown conversation))
          (emacs-as-harness-views--show-status conversation)
          (setq opened t))
      (unless opened
        (when-let* ((shows (get-buffer-window buffer t)))
          (quit-restore-window shows 'kill))
        (when (buffer-live-p buffer)
          (kill-buffer buffer))
        (select-window window)
        (set-buffer current)))
    buffer))

; UC-108: Follow several Conversations at once, Main success scenario step 2
; UI-173: The view of one Conversation, its words
(defun emacs-as-harness-views-open (session-id)
  "Select the view of the Conversation of SESSION-ID, opening one where none is."
  (let ((entry (or (assoc session-id emacs-as-harness-views--views)
                   (car (push (list session-id) emacs-as-harness-views--views)))))
    (if (buffer-live-p (cdr entry))
        (pop-to-buffer (cdr entry))
      (setcdr entry (emacs-as-harness-views--open
                     session-id (emacs-as-harness-conversation session-id))))))

; UC-107: Inspect a project read-only, Main success scenario step 2
; BR-50: A Conversation goes on only once its transcript is whole, Example 5
; UC-109: Resume a conversation, Main success scenario step 2
; UC-97: Fork a conversation with its files, Main success scenario step 4
; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
; UC-110: Get the model's answer in a Conversation, Extensions 1a, 1c, 3b, 3c, 3d, and 4b
; IO-133: The events an Extension can follow, Each field: type and session-id
; IO-153: What an Extension can do with a Conversation, Format
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
(defun emacs-as-harness-views--follow (event)
  "Open or bring up to date the view of the Conversation EVENT tells of"
  ; IO-133: The events an Extension can follow, Each field: type
  ; UI-152: The question before the running Emacs is changed, "both have been in sight"
  (if (eq (plist-get event :type) 'writing)
      (emacs-as-harness-views--grow (plist-get event :session-id))
    (emacs-as-harness-views--bring event)))

; UI-173: The view of one Conversation, "A message of the model is shown as it is written, and so is its thinking"
; IO-133: The events an Extension can follow, Each field: type, and the paragraph on the writer
; UC-108: Follow several Conversations at once, Extension 3c
(defun emacs-as-harness-views--grow (session-id)
  "Bring the view of SESSION-ID, where there is one, up to date with what has come.
Only its last two items can differ, unless a text begins."
  (when-let* ((buffer (cdr (assoc session-id emacs-as-harness-views--views)))
              ((buffer-live-p buffer))
              (conversation (emacs-as-harness-conversation session-id)))
    (with-current-buffer buffer
      (let* ((shown (plist-get conversation :shown))
             (items (mapcar #'car emacs-as-harness-views--items))
             (held (seq-remove #'emacs-as-harness-views--fold-kind items))
             (last (last shown 2)))
        (if (and (not (plist-get conversation :asks))
                 (= (length held) (length shown))
                 (cl-every (lambda (old new)
                             (or (equal old new)
                                 (emacs-as-harness-views--more old new)))
                           (last held 2) last))
            (let ((grown (cl-mapcar #'cons (last held 2) last)))
              (emacs-as-harness-views--put
               (mapcar (lambda (item)
                         (if-let* ((pair (assq item grown))) (cdr pair) item))
                       items)))
          (emacs-as-harness-views--update conversation))))))

; IO-133: The events an Extension can follow, Each field: type and session-id
(defun emacs-as-harness-views--bring (event)
  "Bring the view up to date with what EVENT, other than `writing', tells of"
  (let* ((session-id (plist-get event :session-id))
         (entry (assoc session-id emacs-as-harness-views--views))
         (conversation (emacs-as-harness-conversation session-id)))
    ; IO-133: The events an Extension can follow, Each field: type and operation
    (setq emacs-as-harness-views--trying
          (delete session-id emacs-as-harness-views--trying))
    (when (and (eq (plist-get event :type) 'tool-requested)
               (equal (plist-get event :operation) "load_extension"))
      (push session-id emacs-as-harness-views--trying))
    ; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript, and keeps its text otherwise"
    ; IO-133: The events an Extension can follow, Each field: type, and the paragraph on the writer
    ; IO-153: What an Extension can do with a Conversation, Each field: shown
    ; UI-173: The view of one Conversation, case 5, "the time since the user sent the message"
    ; IO-133: The events an Extension can follow, Each field: type
    (when (memq (plist-get event :type) '(started message))
      (setf (alist-get session-id emacs-as-harness-views--sent nil nil #'equal)
            (float-time)))
    (pcase emacs-as-harness-views--sending
      (`(,id ,text ,from ,to)
       (when (and (memq (plist-get event :type) '(message started))
                  (equal id session-id)
                  (equal text (cdr (assoc "user" (reverse (plist-get conversation
                                                                     :shown))))))
         (setq emacs-as-harness-views--sending nil)
         (when (marker-buffer from)
           (with-current-buffer (marker-buffer from)
             (emacs-as-harness-views--empty text from to))))))
    (let ((new (not entry)))
      (when new
        (setq entry (list session-id))
        (push entry emacs-as-harness-views--views))
      ; UC-107: Inspect a project read-only, Main success scenario step 2
      ; UC-109: Resume a conversation, Main success scenario step 2
      ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
      (if (and (not (cdr entry))
               (memq (plist-get event :type)
                     (if new '(started resumed forked unwritten) '(started resumed forked))))
          (setcdr entry (emacs-as-harness-views--open session-id conversation))
        (when (buffer-live-p (cdr entry))
          (with-current-buffer (cdr entry)
            (emacs-as-harness-views--set-directory session-id)
            ; UI-70: The notice that a Conversation has its answer, or gets none
            (when (eq (plist-get event :type) 'started)
              (rename-buffer (emacs-as-harness-views--name
                              session-id (plist-get conversation :shown))
                             t))
            (emacs-as-harness-views--leaving-a-gone-question
             (lambda ()
               (emacs-as-harness-views--update conversation)))))))))

; IO-133: The events an Extension can follow, the paragraph on the writer
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(add-hook 'emacs-as-harness-event-functions #'emacs-as-harness-views--follow)


; UI-152: The question before the running Emacs is changed, "both have been in sight" and "A key pressed before the last step was drawn is no further press"
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(add-hook 'post-command-hook #'emacs-as-harness-views--note-drawn)

; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(add-hook 'pre-redisplay-functions #'emacs-as-harness-views--draw-question)

; UI-73: The question before a message not sent is lost, case 1
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(add-hook 'kill-emacs-query-functions #'emacs-as-harness-views--may-quit-p)

; ADR-16: Build the harness's own features as Extensions, Decision
; IO-153: What an Extension can do with a Conversation, Each field: view
(defun emacs-as-harness-views-unload-function ()
  "Take the views off the hooks, and let the unloading go on.
Those are the hooks that `unload-feature' does not know."
  (remove-hook 'emacs-as-harness-event-functions #'emacs-as-harness-views--follow)
  (remove-hook 'pre-redisplay-functions #'emacs-as-harness-views--draw-question)
  nil)

(provide 'emacs-as-harness-views)

; ADR-16: Build the harness's own features as Extensions, Decision
; UI-105: The command that reviews a Worktree's changes, "where C-c C-r runs it"
(load "emacs-as-harness-review" nil t)

; ADR-16: Build the harness's own features as Extensions, Decision
; UI-103: The command that forks a Conversation, "where C-c C-f runs it"
(load "emacs-as-harness-fork" nil t)

; ADR-16: Build the harness's own features as Extensions, Decision
; UI-166: The Artifact of a table or a chart
(load "emacs-as-harness-artifacts" nil t)
;;; emacs-as-harness-views.el ends here
