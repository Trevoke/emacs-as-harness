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

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision and Consequences
; ADR-16: Build the harness's own features as Extensions, Decision
(require 'emacs-as-harness)
(require 'emacs-as-harness-diff)
(require 'emacs-as-harness-escape)

; IO-65: The events an Extension can follow, Each field: session-id
; UC-74: Inspect a project read-only, Main success scenario step 2
(defvar emacs-as-harness-views--views nil
  "Views by session_id, each the Buffer of one.
A Conversation that told of an event and has no view has no more than its
session_id.")

; IO-65: The events an Extension can follow, Each field: type and operation
(defvar emacs-as-harness-views--trying nil
  "The session_ids of the Conversations whose last event is a request to load
an Extension, which is tried until the next.")

; UI-147: The view of one Conversation, "In the field RET puts in a new line, and C-c C-c sends the message"
; UI-140: The command that stops a Conversation, "C-c C-k runs it in the view"
; UI-148: The question before the running Emacs is changed, "C-c C-k refuses from anywhere in the view"
(defvar-keymap emacs-as-harness-views-mode-map
  :doc "Keys of the view of a Conversation."
  "C-c C-c" #'emacs-as-harness-views-send
  "C-c C-k" #'emacs-as-harness-views-refuse-or-stop
  ; UI-85: The command that undoes a change to Emacs, "where C-c C-u runs it"
  "C-c C-u" #'emacs-as-harness-undo-change)

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
; UI-147: The view of one Conversation, "then a field in which the user writes the next message"
; UI-73: The question before a message not sent is lost
; A text that grows, in an ordinary Emacs Buffer, A view with a draft is modified, and is asked about before it is killed
; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
; A text that grows, in an ordinary Emacs Buffer, A read-only Buffer follows its newest text in each window
; A text that grows, in an ordinary Emacs Buffer, A narrow window truncates lines unless truncate-partial-width-windows is nil
; A text that grows, in an ordinary Emacs Buffer, With scroll-conservatively a window that changes its lines stays filled up to the newest text
; A text that grows, in an ordinary Emacs Buffer, A paragraph command takes the line above the field for part of the draft
(define-derived-mode emacs-as-harness-views-mode text-mode "Conversation"
  "Mode of the view of a Conversation."
  ; UI-147: The view of one Conversation, "The harness shows an open [[UL-1][Conversation]] in a buffer of its own"
  :interactive nil
  ; UI-148: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
  ; A text that grows, in an ordinary Emacs Buffer, What of the display settings reaches a question, and what keeps it out
  :after-hook (setq-local truncate-lines nil
                          truncate-partial-width-windows nil
                          auto-composition-mode nil)
  (setq-local font-lock-function #'ignore
              word-wrap t
              scroll-conservatively 101
              paragraph-start (concat "Message$\\|" paragraph-start)
              paragraph-separate (concat "Message$\\|" paragraph-separate))
  (add-hook 'kill-buffer-query-functions #'emacs-as-harness-views--may-kill-p nil t))

; UI-144: The command that loads an Extension's file as it is now
; UI-148: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
; A text that grows, in an ordinary Emacs Buffer, What of the display settings reaches a question, and what keeps it out
(define-derived-mode emacs-as-harness-views-loading-mode special-mode "Extension"
  "Mode of the Buffer that shows an Extension before it is loaded by a command."
  :interactive nil
  :after-hook (setq-local truncate-lines nil
                          truncate-partial-width-windows nil
                          auto-composition-mode nil)
  (setq-local font-lock-function #'ignore))

; UI-147: The view of one Conversation, "Say" 'Message' beside the field
(defconst emacs-as-harness-views--label-text "\nMessage\n"
  "The line above the field, with the line break before it.")

; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
(defvar-local emacs-as-harness-views--label nil
  "Where the line above the field begins, with the line break before it.")

; UI-147: The view of one Conversation, "which is anywhere in the field"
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
; UC-61: Follow several Conversations at once, Extension 3c
; A text that grows, in an ordinary Emacs Buffer, A view with a draft is modified, and is asked about before it is killed
(defun emacs-as-harness-views--may-kill-p ()
  "Whether the view in the current Buffer may be killed, asking where it must"
  (or (not (emacs-as-harness-views--draft-p))
      (let ((use-dialog-box nil))
        (yes-or-no-p "Kill this view, and lose the message you have not sent? "))))

; UI-73: The question before a message not sent is lost, case 1
; UC-61: Follow several Conversations at once, Extension 3c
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

; UI-147: The view of one Conversation, "then a field in which the user writes the next message"
; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
(defun emacs-as-harness-views--protect (from to)
  "Have the user's editing leave the text from FROM to TO as it is"
  (add-text-properties from to '(read-only t front-sticky (read-only))))

; UI-148: The question before the running Emacs is changed, "C-c C-c approves only with point on the question"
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

; UI-148: The question before the running Emacs is changed
(defun emacs-as-harness-views--question-start (change)
  "Where the question about CHANGE begins"
  (text-property-any (point-min) (point-max) 'emacs-as-harness-views--change change))

; UI-148: The question before the running Emacs is changed, its words and examples
; ADR-16: Build the harness's own features as Extensions, Decision
; IO-112: What an Extension can do with a Conversation, Each field: asks and before
(defun emacs-as-harness-views--question (change)
  "The question about CHANGE, which its text carries"
  (let* ((arguments (plist-get change :arguments))
         (key (plist-get arguments :key))
         (buffer (plist-get arguments :buffer)))
    (propertize
     (if (equal (plist-get change :operation) "load_extension")
         (emacs-as-harness-views--load-question change)
       (format "Change this Emacs? %s in %s: %s → %s\nC-c C-c approve, C-c C-k refuse"
               ; A text that grows, in an ordinary Emacs Buffer, A right-to-left value is drawn in its place with a mark after it
               (if key (bidi-string-mark-left-to-right key) (plist-get arguments :target))
               (cond (key (or (plist-get arguments :keymap) "global-map"))
                     (buffer (bidi-string-mark-left-to-right buffer))
                     (t "every Buffer without its own value"))
               (bidi-string-mark-left-to-right (plist-get change :before))
               (bidi-string-mark-left-to-right
                (plist-get arguments (if key :command :value)))))
     'emacs-as-harness-views--change change)))

; UI-148: The question before the running Emacs is changed, "is drawn as its text is"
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
; IO-112: What an Extension can do with a Conversation, Each field: asks, arguments, before, and redefines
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
     (format "Load %s into this Emacs? It can do anything Emacs can. %s%s\n%sC-c C-c load, C-c C-k refuse"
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
               (or diff (concat text (if ended "" "\n"))) t))))))

; UI-147: The view of one Conversation, its words and first example
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
; IO-112: What an Extension can do with a Conversation, Each field: shown, role, content, and line
(defun emacs-as-harness-views--insert (item)
  "Insert ITEM of what is shown at point, on a line of its own"
  (unless (bobp)
    (insert "\n"))
  (pcase item
    ((pred stringp) (insert item))
    ; A text that grows, in an ordinary Emacs Buffer, A right-to-left value is drawn in its place with a mark after it
    (`(:change ,id :line ,line)
     (insert (propertize
              (mapconcat #'bidi-string-mark-left-to-right (split-string line " → ") " → ")
              'emacs-as-harness-views--change-id id)))
    (`(:question ,change) (insert (emacs-as-harness-views--question change)))
    (`(,role . ,content)
     (insert (propertize role 'face 'bold))
     (when content
       (insert "\n" content)))))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
; A text that grows, in an ordinary Emacs Buffer, Only what is new is inserted, and it takes tens of milliseconds
(defvar-local emacs-as-harness-views--items nil
  "The items the view in this Buffer holds, in order, each with where it ends.")

; UI-147: The view of one Conversation, "The view follows the newest text while point is at its end, which is anywhere in the field"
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

; UI-147: The view of one Conversation, "The view follows the newest text while point is at its end, which is anywhere in the field"
; UI-147: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
; UI-147: The view of one Conversation, "while the user has text selected in it, it scrolls only as far as Emacs needs to keep point in the window"
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
; A text that grows, in an ordinary Emacs Buffer, A read-only Buffer follows its newest text in each window
; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
(defun emacs-as-harness-views--following (change)
  "Call CHANGE, which changes the current Buffer but not the draft, and follow.
The newest text is followed in each window that had point in the field, unless
text is selected.  A place on the line above the field keeps its number; any
other stays with its text."
  (let* ((windows (get-buffer-window-list nil nil t))
         (field (emacs-as-harness-views--field))
         (above (seq-filter (lambda (window) (< (window-point window) field)) windows))
         (on-label (cl-loop for window in above
                            when (> (window-point window) emacs-as-harness-views--label)
                            collect (cons window (window-point window))))
         (follow (unless (region-active-p)
                   (seq-difference windows above)))
         (deactivate-mark nil))
    (funcall change)
    (pcase-dolist (`(,window . ,point) on-label)
      (set-window-point window point))
    (dolist (window follow)
      (with-selected-window window
        (emacs-as-harness-views--show-newest)))
    ; UI-147: The view of one Conversation, "while the user has text selected in it, it scrolls only as far as Emacs needs to keep point in the window"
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
  (unless (or (zerop shift) (atom buffer-undo-list))
    (let ((list buffer-undo-list))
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
; A text that grows, in an ordinary Emacs Buffer, Only what is new is inserted, and it takes tens of milliseconds
; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
(defun emacs-as-harness-views--put (shown)
  "Have the view in the current Buffer hold SHOWN above its field.
The items at its start that are the same as before are left as they are."
  (let ((old emacs-as-harness-views--items)
        (kept nil))
    (while (and old shown (equal (car (car old)) (car shown)))
      (push (pop old) kept)
      (pop shown))
    ; UI-147: The view of one Conversation, "then a field in which the user writes the next message"
    (when (or old shown (not emacs-as-harness-views--label))
      (emacs-as-harness-views--following
       (lambda ()
         (save-restriction
           (widen)
           (let ((field (emacs-as-harness-views--field)))
             ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
             (let ((buffer-undo-list t)
                   (inhibit-read-only t)
                   (modified (buffer-modified-p))
                   (opening (not emacs-as-harness-views--label)))
               (save-excursion
                 (unless emacs-as-harness-views--label
                   (goto-char (point-min))
                   (insert emacs-as-harness-views--label-text)
                   (emacs-as-harness-views--protect (point-min) (point))
                   ; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
                   (put-text-property (1- (point)) (point) 'rear-nonsticky t)
                   (setq emacs-as-harness-views--label (copy-marker (point-min) t))
                   ; IO-112: What an Extension can do with a Conversation, Each field: end
                   (setq-local emacs-as-harness-view-end
                               emacs-as-harness-views--label))
                 (let* ((from (if kept (cdr (car kept)) (point-min)))
                        (ends nil)
                        (new (with-temp-buffer
                               ; UI-147: The view of one Conversation, its words and first example
                               (when kept
                                 (insert " "))
                               (let ((start (point)))
                                 (dolist (item shown)
                                   (emacs-as-harness-views--insert item)
                                   (push (cons item (- (point) start)) ends))
                                 (emacs-as-harness-views--protect start (point))
                                 (buffer-substring start (point))))))
                   ; UI-147: The view of one Conversation, "and otherwise stays still until point is there again"
                   ; A text that grows, in an ordinary Emacs Buffer, Replacing only what differs leaves places with their text
                   ; A text that grows, in an ordinary Emacs Buffer, A string given to replace-region-contents stays in a work buffer of Emacs
                   ; UC-100: Get the model's answer in a Conversation, Main success scenario step 1
                   ; A text that grows, in an ordinary Emacs Buffer, Comparing texts that differ much takes time that grows with the square of their size
                   (replace-region-contents from emacs-as-harness-views--label
                                            (substring-no-properties new)
                                            0.05 64)
                   (pcase-dolist (`(,beg ,end ,properties) (object-intervals new))
                     (set-text-properties (+ from beg) (+ from end) properties))
                   (pcase-dolist (`(,item . ,end) (nreverse ends))
                     (push (cons item (copy-marker (+ from end))) kept))))
               ; UI-147: The view of one Conversation, "then a field in which the user writes the next message"
               (when opening
                 (goto-char (point-max)))
               ; UI-147: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified"
               ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
               (restore-buffer-modified-p modified))
             (emacs-as-harness-views--move-undo
              (- (emacs-as-harness-views--field) field))))
         (setq emacs-as-harness-views--items (nreverse kept)))))))

; UI-148: The question before the running Emacs is changed, "under the request"
(defun emacs-as-harness-views--shown (conversation)
  "What the view of CONVERSATION holds: what is shown, and the question it asks"
  (let ((shown (plist-get conversation :shown))
        (asks (plist-get conversation :asks)))
    (if (not asks)
        shown
      (let ((after (1+ (cl-position :change shown :key #'car-safe :from-end t))))
        (append (seq-take shown after)
                (cons (list :question asks) (nthcdr after shown)))))))

; BR-28: An Approval covers one exact change, Rule
; UI-148: The question before the running Emacs is changed, "C-c C-c approves only with point on the question"
; A text that grows, in an ordinary Emacs Buffer, Text put in above point can put a question under it
(defun emacs-as-harness-views--keeping-off-questions (function)
  "Call FUNCTION, and leave no point on a question it was not on before"
  (let* ((windows (get-buffer-window-list nil nil t))
         (places (cons (cons nil (emacs-as-harness-views--change-at (point)))
                       (mapcar (lambda (window)
                                 (cons window (emacs-as-harness-views--change-at
                                               (window-point window))))
                               windows))))
    (funcall function)
    (pcase-dolist (`(,window . ,before) places)
      (let* ((place (if window (window-point window) (point)))
             (change (emacs-as-harness-views--change-at place)))
        (when (and change (not (equal change before)))
          (let ((end (1- (emacs-as-harness-views--question-start change))))
            (if window
                (set-window-point window end)
              (goto-char end))))))))

; UI-148: The question before the running Emacs is changed
(defun emacs-as-harness-views--asked ()
  "The change of the question the view in the current Buffer holds, or nil"
  (cl-some (lambda (entry)
             (and (eq (car-safe (car entry)) :question) (cadr (car entry))))
           emacs-as-harness-views--items))

; UI-148: The question before the running Emacs is changed, "once the question has stood as it is for one second without another key pressed, and once both its start and its end have been in sight"
; UC-64: Let a model change the running Emacs, Main success scenario step 2
(defvar emacs-as-harness-views--clock #'float-time
  "What gives the time, in seconds.")

(defvar emacs-as-harness-views--pressed 0
  "When the last key was pressed, other than one that approves a question.")

(defvar emacs-as-harness-views--waiting nil
  "Whether keys waited as the last command ended, so that it may not be drawn.")

(defvar-local emacs-as-harness-views--drawn nil
  "When the question of this view was first drawn, as it is, or nil.")

(defvar-local emacs-as-harness-views--start-seen nil
  "Whether the start of the question of this view has been in sight.")

(defvar-local emacs-as-harness-views--end-seen nil
  "Whether the end of the question of this view has been in sight.")

; UI-148: The question before the running Emacs is changed, "once both its start and its end have been in sight"
; UC-64: Let a model change the running Emacs, Main success scenario step 2
; A text that grows, in an ordinary Emacs Buffer, Lines taller than the default are counted as if they were not
(defun emacs-as-harness-views--see ()
  "Note which ends of its view's question the selected window has in sight.
A question that was never drawn has not been in sight, and a line partly in
sight is not."
  (with-current-buffer (window-buffer)
    (when-let* (((derived-mode-p 'emacs-as-harness-views-mode))
                (emacs-as-harness-views--drawn)
                (start (text-property-not-all (point-min) (point-max)
                                              'emacs-as-harness-views--change nil))
                (end (1- (next-single-property-change
                          start 'emacs-as-harness-views--change nil (point-max)))))
      (when (pos-visible-in-window-p start)
        (setq emacs-as-harness-views--start-seen t))
      (when (pos-visible-in-window-p end)
        (setq emacs-as-harness-views--end-seen t)))))

; UI-148: The question before the running Emacs is changed, "C-c C-c approves only with point on the question" and "without another key pressed"
(defun emacs-as-harness-views--note-command ()
  "Note when a key was pressed, and what is in sight, before its command runs.
The key is noted whatever fails: an error would take this off the hook."
  (let ((before emacs-as-harness-views--pressed))
    (setq emacs-as-harness-views--pressed (funcall emacs-as-harness-views--clock))
    (condition-case nil
        (progn
          ; A text that grows, in an ordinary Emacs Buffer, What keys that wait keep from being drawn
          (unless emacs-as-harness-views--waiting
            (emacs-as-harness-views--see))
          (when (and (emacs-as-harness-views--approving-key-p)
                     (with-current-buffer (window-buffer)
                       (emacs-as-harness-views--change-at (point))))
            (setq emacs-as-harness-views--pressed before)))
      (error nil))))

; UI-148: The question before the running Emacs is changed, "once both its start and its end have been in sight"
; A text that grows, in an ordinary Emacs Buffer, What keys that wait keep from being drawn
(defun emacs-as-harness-views--note-waiting ()
  "Note whether keys wait, as a command ends: Emacs reads them before it draws."
  (setq emacs-as-harness-views--waiting (input-pending-p)))

; UI-148: The question before the running Emacs is changed, "Any key the user has bound to the command that sends a message approves as C-c C-c does" and "M-x does not"
; A text that grows, in an ordinary Emacs Buffer, A command tells whether a key ran it by what the key is bound to
(defun emacs-as-harness-views--approving-key-p ()
  "Whether the command running sends, and the keys pressed are bound to it"
  (let ((send (indirect-function 'emacs-as-harness-views-send)))
    (and (eq (indirect-function this-command) send)
         (eq (indirect-function (key-binding (this-single-command-keys) t)) send))))

; UI-148: The question before the running Emacs is changed, "As it is asked, the view moves to its first line and point goes there, unless the field holds text or the user has text selected in the view" and "A keyboard macro neither approves nor refuses: only the user does, by pressing the keys"
; A text that grows, in an ordinary Emacs Buffer, A question is moved to in each window, and in those that show the view later
(defun emacs-as-harness-views--go-to-question (change arriving)
  "Move the view in the current Buffer to the first line of the question on CHANGE.
With ARRIVING, the question comes of its own accord, and the selected window is
left as it is while the user types: a key pressed for the field answers
nothing."
  (unless (or (region-active-p)
              (save-restriction
                (widen)
                (< (emacs-as-harness-views--field) (point-max))))
    (let* ((buffer (current-buffer))
           (start (emacs-as-harness-views--question-start change))
           (typing (and arriving
                        (eq (window-buffer) buffer)
                        (or (input-pending-p)
                            (< 0 (length (this-command-keys-vector)))))))
      (unless typing
        (goto-char start))
      (dolist (window (get-buffer-window-list nil nil t))
        (unless (and typing (eq window (selected-window)))
          (set-window-start window start)
          (set-window-point window start)))
      (walk-windows (lambda (window)
                      (when-let* ((entry (assq buffer (window-prev-buffers window))))
                        (set-marker (nth 1 entry) start buffer)
                        (set-marker (nth 2 entry) start buffer)))
                    nil t))))

; UI-148: The question before the running Emacs is changed, "the view moves to its first line and point goes there" and "Once the user has answered, point is at the end of the field"
; UI-147: The view of one Conversation, "The view follows the newest text while point is at its end"
(defun emacs-as-harness-views--bringing-question (function &optional arriving)
  "Call FUNCTION, which updates the view in the current Buffer, and go to a
question it brings; where it takes one away, the windows on it go to the end.
ARRIVING is as `emacs-as-harness-views--go-to-question' takes it."
  (let* ((asked (emacs-as-harness-views--asked))
         (on-it (and asked
                     (seq-filter (lambda (window)
                                   (equal asked (emacs-as-harness-views--change-at
                                                 (window-point window))))
                                 (get-buffer-window-list nil nil t)))))
    (funcall function)
    (let ((now (emacs-as-harness-views--asked)))
      (cond ((equal now asked))
            (now (setq emacs-as-harness-views--drawn nil
                       emacs-as-harness-views--start-seen nil
                       emacs-as-harness-views--end-seen nil)
                 (emacs-as-harness-views--go-to-question now arriving))
            (t (dolist (window on-it)
                 (with-selected-window window
                   (goto-char (point-max))
                   (emacs-as-harness-views--show-newest))))))))

; UI-147: The view of one Conversation, its words
; UI-148: The question before the running Emacs is changed
(defun emacs-as-harness-views--update (conversation)
  "Bring the view in the current Buffer up to date with CONVERSATION"
  (emacs-as-harness-views--show-status conversation)
  (emacs-as-harness-views--put (emacs-as-harness-views--shown conversation)))

; UI-147: The view of one Conversation, its words
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; A text that grows, in an ordinary Emacs Buffer, A new header line is drawn with nothing else changed
; UI-149: The question before an Extension of one file is loaded, "While the Extension is tried, '[status]' in the view is 'trying [Extension]'"
; IO-112: What an Extension can do with a Conversation, Each field: status and shown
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
    (setq-local header-line-format
                (if name (concat "trying " name) (symbol-name status)))))

; UI-70: The notice that a Conversation has its answer, or gets none
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness-views--name (session-id shown)
  "Name of the Buffer of the view of SESSION-ID, which shows SHOWN"
  (let ((line (seq-find (lambda (line) (not (equal line "")))
                        (mapcar (lambda (line)
                                  (reverse (string-trim-left
                                            (reverse (string-trim-left line)))))
                                ; UI-113: The list of Conversations, case 2
                                (string-lines (or (cdr (assoc "user" shown))
                                                  "no message yet"))))))
    (format "%s (%s)"
            (if (length> line 40) (concat (string-limit line 40) "…") line)
            session-id)))

; UI-147: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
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
           ; UI-147: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified"
           (when (= (emacs-as-harness-views--field) (point-max))
             (set-buffer-modified-p nil)))))
      (setq buffer-undo-list nil))))

; UI-147: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
; IO-65: The events an Extension can follow, Each field: type, and the paragraph on the writer
(defvar emacs-as-harness-views--sending nil
  "What a view is sending, or nil.
The session_id, the text, and a marker at each of its ends in the view's Buffer.")

; UI-147: The view of one Conversation, "In the field RET puts in a new line, and C-c C-c sends the message"
; UI-147: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript, and keeps its text otherwise"
; UI-147: The view of one Conversation, case 1
; UI-148: The question before the running Emacs is changed, "C-c C-c approves only with point on the question", and case 1
; UI-148: The question before the running Emacs is changed, "Any key the user has bound to the command that sends a message approves as C-c C-c does"
; BR-28: An Approval covers one exact change, Example 3
; UC-61: Follow several Conversations at once, Main success scenario step 3 and Extensions 3a and 3b
; UI-148: The question before the running Emacs is changed, "A keyboard macro neither approves nor refuses", and case 2
; Describing the running Emacs from Emacs Lisp, Which keymaps the ones Emacs reads answers and keys from inherit from, and how a keyboard macro is told apart
; A text that grows, in an ordinary Emacs Buffer, A message given within a keyboard macro is gone when it ends
; IO-112: What an Extension can do with a Conversation, Format, send, and Each field: written, running, empty, and unwritten
; ADR-16: Build the harness's own features as Extensions, Decision
(defun emacs-as-harness-views-send ()
  "Send what the field holds to the Conversation the view shows.
With point on the question before a change, approve that change instead, where a
key bound to this command was pressed, once the question's start and its end
have been in sight, and it has stood for a second with no other key pressed.
With point elsewhere while one is asked about, send nothing."
  (interactive nil emacs-as-harness-views-mode)
  (let ((change (emacs-as-harness-views--change-at (point))))
    (cond
     ((and change executing-kbd-macro)
      (user-error "A keyboard macro cannot answer this question."))
     (change
      (let ((start (emacs-as-harness-views--question-start change))
            (now (funcall emacs-as-harness-views--clock)))
        (cond
         ; UI-148: The question before the running Emacs is changed, "where the start has not been in sight, it only scrolls to it, and where the end has not, it only scrolls on by a window"
         ; A text that grows, in an ordinary Emacs Buffer, A key pressed twice is run on what the first left, drawn or not
         ((not (and emacs-as-harness-views--start-seen emacs-as-harness-views--end-seen))
          (if (not emacs-as-harness-views--start-seen)
              (progn (goto-char start)
                     (recenter 0))
            (scroll-up)
            (goto-char (max start (window-start))))
          ; UI-148: The question before the running Emacs is changed, "once the question has stood as it is for one second without another key pressed"
          (setq emacs-as-harness-views--pressed now)
          (discard-input))
         (t
          ; UI-148: The question before the running Emacs is changed, "once the question has stood as it is for one second"
          (setq emacs-as-harness-views--drawn (min now emacs-as-harness-views--drawn)
                emacs-as-harness-views--pressed (min now emacs-as-harness-views--pressed))
          (cond
           ; UI-148: The question before the running Emacs is changed, case 3
           ((or (not (emacs-as-harness-views--approving-key-p))
                (< (- now (max emacs-as-harness-views--drawn emacs-as-harness-views--pressed))
                   1))
            (message "Read the question first."))
           ((not (emacs-as-harness-views--answer change t))
            (emacs-as-harness-views--bringing-question
             (lambda ()
               (emacs-as-harness-views--update
                (emacs-as-harness-conversation emacs-as-harness-view-session-id))))
            ; BR-28: An Approval covers one exact change, Example 3
            ; A text that grows, in an ordinary Emacs Buffer, A key pressed twice is run on what the first left, drawn or not
            (discard-input)))))))
     ((plist-get (emacs-as-harness-conversation emacs-as-harness-view-session-id) :asks)
      (message "Answer the question first."))
     (t (emacs-as-harness-views--send-field)))))

; UI-147: The view of one Conversation, "In the field RET puts in a new line, and C-c C-c sends the message"
(defun emacs-as-harness-views--send-field ()
  "Send what the field of the current Buffer holds"
  ; UI-147: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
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

; UI-148: The question before the running Emacs is changed, "Once the user has answered, point is at the end of the field"
(defun emacs-as-harness-views--answer (change approved)
  "Answer CHANGE, as APPROVED says; return nil where it is not asked about now.
Once it is answered, point is at the end of the field."
  ; IO-65: The events an Extension can follow, Format
  (when (save-current-buffer
          (emacs-as-harness-answer-change emacs-as-harness-view-session-id change approved))
    (goto-char (point-max))
    t))

; UI-148: The question before the running Emacs is changed, "C-c C-k refuses from anywhere in the view"
; UI-140: The command that stops a Conversation, "while a question that names that key is open in the view, it answers the question"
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
; IO-112: What an Extension can do with a Conversation, Format, undo, and Each field: no-change
; ADR-16: Build the harness's own features as Extensions, Decision
(defun emacs-as-harness-undo-change ()
  "Undo the change to the running Emacs whose line point is on."
  (interactive)
  (let ((id (and (derived-mode-p 'emacs-as-harness-views-mode)
                 (emacs-as-harness-views--change-at
                  (point) 'emacs-as-harness-views--change-id))))
    (when (or (not id)
              ; IO-65: The events an Extension can follow, Format
              (eq (save-current-buffer
                    (emacs-as-harness-undo emacs-as-harness-view-session-id id))
                  'no-change))
      (message "No change here."))))

; UI-148: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
; A text that grows, in an ordinary Emacs Buffer, Settings that cut, hide, or turn a question after its view is made
(defconst emacs-as-harness-views--question-settings
  '((truncate-lines . nil)
    (truncate-partial-width-windows . nil)
    (bidi-paragraph-direction . left-to-right)
    (display-line-numbers . nil)
    (tab-width . 8)
    (selective-display . nil))
  "What the view has while it shows a question, however each came to be set.")

; UI-148: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
; A text that grows, in an ordinary Emacs Buffer, What of the display settings reaches a question, and what keeps it out
(defvar emacs-as-harness-views--tables (make-hash-table :test #'eq :weakness 'key)
  "By display table of the harness's, a cons of the table its window had
before and the text of the question it was last filled for.")

; UI-148: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
; A text that grows, in an ordinary Emacs Buffer, What of the display settings reaches a question, and what keeps it out
(defun emacs-as-harness-views--draw-question (window)
  "Have the question WINDOW shows drawn as its text is, and note when it was.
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
      ; UI-148: The question before the running Emacs is changed, "is drawn as its text is"
      (when text
        ; UI-148: The question before the running Emacs is changed, "once the question has stood as it is for one second"
        (unless emacs-as-harness-views--drawn
          (setq emacs-as-harness-views--drawn (funcall emacs-as-harness-views--clock)))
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

; UC-74: Inspect a project read-only, Main success scenario step 2
; ADR-15: Use what Emacs and its packages have before writing our own, Consequences
; UI-46: The reply where a function that follows events fails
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
            ; IO-112: What an Extension can do with a Conversation, Each field: view
            (setq-local emacs-as-harness-view-session-id session-id)
            (emacs-as-harness-views--show-status conversation))
          (pop-to-buffer buffer)
          (emacs-as-harness-views--bringing-question
           (lambda ()
             (emacs-as-harness-views--put (emacs-as-harness-views--shown conversation))))
          (setq opened t))
      (unless opened
        (when-let* ((shows (get-buffer-window buffer t)))
          (quit-restore-window shows 'kill))
        (when (buffer-live-p buffer)
          (kill-buffer buffer))
        (select-window window)
        (set-buffer current)))
    buffer))

; UC-61: Follow several Conversations at once, Main success scenario step 2
; UI-147: The view of one Conversation, its words
(defun emacs-as-harness-views-open (session-id)
  "Select the view of the Conversation of SESSION-ID, opening one where none is."
  (let ((entry (or (assoc session-id emacs-as-harness-views--views)
                   (car (push (list session-id) emacs-as-harness-views--views)))))
    (if (buffer-live-p (cdr entry))
        (pop-to-buffer (cdr entry))
      (setcdr entry (emacs-as-harness-views--open
                     session-id (emacs-as-harness-conversation session-id))))))

; UC-74: Inspect a project read-only, Main success scenario step 2
; BR-50: A Conversation goes on only once its transcript is whole, Example 5
; UC-95: Resume a conversation, Main success scenario step 2
; UC-97: Fork a conversation with its files, Main success scenario step 4
; UC-100: Get the model's answer in a Conversation, Main success scenario step 4
; UC-100: Get the model's answer in a Conversation, Extensions 1a, 1c, 3b, 3c, 3d, and 4b
; IO-65: The events an Extension can follow, Each field: type and session-id
; IO-112: What an Extension can do with a Conversation, Format
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
(defun emacs-as-harness-views--follow (event)
  "Open or bring up to date the view of the Conversation EVENT tells of"
  (let* ((session-id (plist-get event :session-id))
         (entry (assoc session-id emacs-as-harness-views--views))
         (conversation (emacs-as-harness-conversation session-id)))
    ; IO-65: The events an Extension can follow, Each field: type and operation
    (setq emacs-as-harness-views--trying
          (delete session-id emacs-as-harness-views--trying))
    (when (and (eq (plist-get event :type) 'tool-requested)
               (equal (plist-get event :operation) "load_extension"))
      (push session-id emacs-as-harness-views--trying))
    ; UI-147: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript, and keeps its text otherwise"
    ; IO-65: The events an Extension can follow, Each field: type, and the paragraph on the writer
    ; IO-112: What an Extension can do with a Conversation, Each field: shown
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
      ; UC-74: Inspect a project read-only, Main success scenario step 2
      ; UC-95: Resume a conversation, Main success scenario step 2
      ; IO-112: What an Extension can do with a Conversation, the paragraph after the fields
      (if (and (not (cdr entry))
               (memq (plist-get event :type)
                     (if new '(started resumed forked unwritten) '(started resumed forked))))
          (setcdr entry (emacs-as-harness-views--open session-id conversation))
        (when (buffer-live-p (cdr entry))
          (with-current-buffer (cdr entry)
            ; UI-70: The notice that a Conversation has its answer, or gets none
            (when (eq (plist-get event :type) 'started)
              (rename-buffer (emacs-as-harness-views--name
                              session-id (plist-get conversation :shown))
                             t))
            (emacs-as-harness-views--bringing-question
             (lambda ()
               (emacs-as-harness-views--keeping-off-questions
                (lambda ()
                  (emacs-as-harness-views--update conversation))))
             t)))))))

; IO-65: The events an Extension can follow, the paragraph on the writer
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(add-hook 'emacs-as-harness-event-functions #'emacs-as-harness-views--follow)

; UI-148: The question before the running Emacs is changed, "once both its start and its end have been in sight" and "without another key pressed"
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(add-hook 'pre-command-hook #'emacs-as-harness-views--note-command)

; UI-148: The question before the running Emacs is changed, "once both its start and its end have been in sight"
(add-hook 'post-command-hook #'emacs-as-harness-views--note-waiting)

; UI-148: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(add-hook 'pre-redisplay-functions #'emacs-as-harness-views--draw-question)

; UI-73: The question before a message not sent is lost, case 1
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(add-hook 'kill-emacs-query-functions #'emacs-as-harness-views--may-quit-p)

(provide 'emacs-as-harness-views)

; ADR-16: Build the harness's own features as Extensions, Decision
; UI-105: The command that reviews a Worktree's changes, "where C-c C-r runs it"
(load "emacs-as-harness-review" nil t)

; ADR-16: Build the harness's own features as Extensions, Decision
; UI-103: The command that forks a Conversation, "where C-c C-f runs it"
(load "emacs-as-harness-fork" nil t)
;;; emacs-as-harness-views.el ends here
