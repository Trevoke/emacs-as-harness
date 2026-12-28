;;; emacs-as-harness-list.el --- The list of Conversations -*- lexical-binding: t -*-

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

;; Versions tried: etaf 0.3.27, ebox 3.1.20, ecss 0.1.5

;;; Code:

; ADR-27: Show the list of Conversations and other panels with ETAF, apart from the core, Decision and Consequences
; ADR-16: Build the harness's own features as Extensions, Decision
(require 'emacs-as-harness)
(require 'emacs-as-harness-views)
(require 'etaf)

; UI-113: The list of Conversations, its words
(defvar emacs-as-harness-list--rows nil
  "What was read of each Conversation.
Its session_id, root, status, first line, the directory its root is, and
the session_id of its source, or nil.")

; UI-162: The list of Conversations, "grouped under the name of their [[UL-4][Project]]'s root directory"
; BR-51: Nothing goes to another machine without the user's agreement, Rule
(defun emacs-as-harness-list--directory (root)
  "The directory ROOT is: with its symbolic links followed, where it is local."
  (file-name-as-directory
   (or (and (not (file-remote-p root))
            (ignore-errors (file-truename root)))
       root)))

; UI-113: The list of Conversations, its words and first example
; IO-117: What an Extension can do with a Conversation, Each field: root, status, shown, and source
; ETAF, a text application framework for Emacs, A Host of one line cuts a longer text
(defun emacs-as-harness-list--row (session-id)
  "Read the Conversation of SESSION-ID, or nil where its root cannot be read."
  ; UI-162: The list of Conversations, "keeps the list up to date while it is shown"
  (when-let* ((conversation
               (ignore-errors (emacs-as-harness-conversation session-id))))
    (list session-id
          (plist-get conversation :root)
          (plist-get conversation :status)
          ; UI-162: The list of Conversations, "one to a line"
          ; UC-61: Follow several Conversations at once, interest i1
          (seq-take
           (car (split-string
                 (string-trim-left
                  ; UI-162: The list of Conversations, case 2
                  (or (cdr (assoc "user" (plist-get conversation :shown)))
                      "no message yet"))
                 "\n"))
           500)
          (emacs-as-harness-list--directory (plist-get conversation :root))
          (plist-get conversation :source))))

; UI-113: The list of Conversations, "A fork is listed under its source, indented, where the source is listed too" and first example
(defun emacs-as-harness-list--forks (rows &optional source depth)
  "ROWS, newest first, with each fork after its source, and how deep it is.
The depth is added at the end of each row.  SOURCE and DEPTH are for the forks
of one of them."
  (mapcan (lambda (row)
            (when (if source
                      (equal (nth 5 row) source)
                    (not (assoc (nth 5 row) rows)))
              (cons (append row (list (or depth 0)))
                    (emacs-as-harness-list--forks
                     rows (car row) (1+ (or depth 0))))))
          rows))

; UI-113: The list of Conversations, its words
; IO-117: What an Extension can do with a Conversation, Format, list, and the paragraph after the fields
(defun emacs-as-harness-list--projects (&optional changed)
  "What the list says: for each Project its directory, its name, and its rows.
The name is that of the root its newest Conversation has.
A Conversation read before is read again only where its session_id is CHANGED."
  (setq emacs-as-harness-list--rows
        ; UI-162: The list of Conversations, "keeps the list up to date while it is shown"
        (seq-keep (lambda (session-id)
                    (let ((read (assoc session-id emacs-as-harness-list--rows)))
                      (or (and (not (equal session-id changed)) read)
                          (emacs-as-harness-list--row session-id)
                          read)))
                  (emacs-as-harness-conversations)))
  (mapcar (lambda (directory)
            (let* ((rows (seq-filter (lambda (row) (equal (nth 4 row) directory))
                                     emacs-as-harness-list--rows))
                   (root (nth 1 (car rows))))
              ; UI-113: The list of Conversations, its words
              (cons directory
                    (cons (if (equal root "/")
                              root
                            (file-name-nondirectory (directory-file-name root)))
                          ; UI-162: The list of Conversations, "A fork is listed under its source, indented, where the source is listed too"
                          (emacs-as-harness-list--forks rows)))))
          (seq-uniq (mapcar (lambda (row) (nth 4 row))
                            emacs-as-harness-list--rows))))

; UI-113: The list of Conversations, its words and case 1
(defvar emacs-as-harness-list--items (etaf-ref nil)
  "What the list shows.")

; UI-113: The list of Conversations, "one to a line, each opened by RET" and first example
; ETAF, a text application framework for Emacs, A Host of one line cuts a longer text
; ETAF, a text application framework for Emacs, A Host's :ref is a symbol, a function, or nil
(etaf-define-component emacs-as-harness-list-line (&key id status line depth)
  :view (box :ref (intern id) :width 'stretch :height '(lh 1) :overflow 'hidden
          ; UI-113: The list of Conversations, "A fork is listed under its source, indented, where the source is listed too" and first example
          (text (expr (format "%s  %-7s  %s" (make-string (* 2 depth) ?\s)
                              status line)))))

; UI-113: The list of Conversations, its words, case 1, and examples
; ETAF, a text application framework for Emacs, A list with no scrolling Host keeps point on its line, but not where a group comes above
(etaf-define-component emacs-as-harness-list-view ()
  :view (column :width 'stretch
          (expr
           (or (cl-loop for (root name . rows) in (etaf-value emacs-as-harness-list--items)
                        collect (etaf-node 'text (list :key root :ref (intern root))
                                           (list name))
                        append (cl-loop for (id _ status line _ _ depth) in rows
                                        collect (etaf-node 'emacs-as-harness-list-line
                                                           (list :key id :id id :status status
                                                                 :line line :depth depth)
                                                           nil)))
               (etaf-node 'text nil (list "No Conversations yet."))))))

; ETAF, a text application framework for Emacs, In a list, ETAF's keys leave point where it is, unless they are taken out
; ETAF, a text application framework for Emacs, A Host's :ref is a symbol, a function, or nil
(defun emacs-as-harness-list--ref ()
  "The ref of the line point is on: a Project's root or a session_id, or nil."
  (etaf-host-ref-at (etaf-runtime-for-buffer (current-buffer))
                    (line-beginning-position)))

; UI-113: The list of Conversations, its words and case 1
; IO-117: What an Extension can do with a Conversation, Each field: session-id
(defun emacs-as-harness-list-session-id-at-point ()
  "The session_id of the Conversation on whose line point is, or nil."
  (car (assoc (symbol-name (emacs-as-harness-list--ref))
              emacs-as-harness-list--rows)))

; UI-162: The list of Conversations, "The list's directory is the root of the Project"
(defvar emacs-as-harness-list--from nil
  "The directory of the Buffer the command that lists was last run from.")

; UI-162: The list of Conversations, "The list's directory is the root of the Project"
; BR-51: Nothing goes to another machine without the user's agreement, Rule
(defun emacs-as-harness-list--set-directory ()
  "Give the list, the current Buffer, the directory that goes with point."
  (let* ((name (symbol-name (emacs-as-harness-list--ref)))
         (row (or (assoc name emacs-as-harness-list--rows)
                  (seq-find (lambda (row) (equal (nth 4 row) name))
                            emacs-as-harness-list--rows))))
    (setq default-directory
          (if row
              (file-name-as-directory (nth 1 row))
            (or emacs-as-harness-list--from default-directory)))))

; UI-162: The list of Conversations, "each opened by RET"
; UC-61: Follow several Conversations at once, Main success scenario step 2
(defun emacs-as-harness-list-open ()
  "Open the view of the Conversation on whose line point is."
  (interactive)
  (when-let* ((session-id (emacs-as-harness-list-session-id-at-point)))
    (emacs-as-harness-views-open session-id)))

; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; UI-162: The list of Conversations, "one to a line, each opened by RET"
; UI-140: The command that stops a Conversation, "C-c C-k runs it in the view and in the list"
(defvar-keymap emacs-as-harness-list-map
  :doc "Keys of the list of Conversations."
  :parent special-mode-map
  "RET" #'emacs-as-harness-list-open
  "C-c C-k" #'emacs-as-harness-stop-conversation)

; UI-162: The list of Conversations, "keeps the list up to date while it is shown"
(defvar emacs-as-harness-list--buffer nil
  "The Buffer of the list, whatever its name.")

; UI-162: The list of Conversations, "when the user runs the command emacs-as-harness-list-conversations"
; UC-61: Follow several Conversations at once, Main success scenario step 1
(defun emacs-as-harness-list-conversations ()
  "List the Conversations opened in the running Emacs."
  (interactive)
  (let ((buffer (if (buffer-live-p emacs-as-harness-list--buffer)
                    emacs-as-harness-list--buffer
                  (setq emacs-as-harness-list--buffer
                        (get-buffer-create "*Conversations*")))))
    ; UI-162: The list of Conversations, "that of the buffer the command was last run from"
    (unless (eq (current-buffer) buffer)
      (setq emacs-as-harness-list--from default-directory))
    (pop-to-buffer buffer)
    (unless (etaf-runtime-for-buffer buffer)
      (setq emacs-as-harness-list--rows nil)
      (etaf-set-value emacs-as-harness-list--items (emacs-as-harness-list--projects))
      (etaf-mount buffer (etaf-view (emacs-as-harness-list-view)))
      ; ETAF, a text application framework for Emacs, In a list, ETAF's keys leave point where it is, unless they are taken out
      (setq-local emulation-mode-map-alists
                  (remq 'etaf--keys-alist emulation-mode-map-alists))
      (use-local-map emacs-as-harness-list-map)
      ; IO-117: What an Extension can do with a Conversation, Each field: at
      (setq-local emacs-as-harness-session-id-at-point-function
                  #'emacs-as-harness-list-session-id-at-point)
      ; UI-162: The list of Conversations, "The list's directory is the root of the Project"
      (add-hook 'post-command-hook #'emacs-as-harness-list--set-directory nil t))
    (emacs-as-harness-list--set-directory)))

; UI-162: The list of Conversations, "each opened by RET"
; ETAF, a text application framework for Emacs, A list with no scrolling Host keeps point on its line, but not where a group comes above
(defun emacs-as-harness-list--place (position)
  "The ref of the line POSITION is on, with its column, or nil."
  (save-excursion
    (goto-char position)
    (when-let* ((ref (emacs-as-harness-list--ref)))
      (cons ref (current-column)))))

; ETAF, a text application framework for Emacs, In a list, ETAF's keys leave point where it is, unless they are taken out
(defun emacs-as-harness-list--position (place)
  "Where PLACE, a ref with a column, is now."
  (save-excursion
    (goto-char (etaf-host-ref-position
                (etaf-runtime-for-buffer (current-buffer))
                (car place)))
    (move-to-column (cdr place))
    (point)))

; UI-162: The list of Conversations, "keeps the list up to date while it is shown" and "each opened by RET"
; UC-61: Follow several Conversations at once, Main success scenario steps 1 and 2
; IO-133: The events an Extension can follow, Each field: session-id
; ETAF, a text application framework for Emacs, A view of messages follows its newest text, and stays where the user scrolled
; ETAF, a text application framework for Emacs, A list with no scrolling Host keeps point on its line, but not where a group comes above
(defun emacs-as-harness-list--follow (event)
  "Bring the list, where there is one, up to date with what EVENT tells of.
Point stays on its line, in the Buffer and in each window."
  ; UI-113: The list of Conversations
  (when-let* (((not (eq (plist-get event :type) 'writing)))
              (runtime (etaf-runtime-for-buffer
                        emacs-as-harness-list--buffer)))
    (with-current-buffer (etaf-runtime-buffer runtime)
      (let ((place (emacs-as-harness-list--place (point)))
            (places (mapcar (lambda (window)
                              (cons window (emacs-as-harness-list--place
                                            (window-point window))))
                            (get-buffer-window-list nil nil t))))
        (etaf-set-value emacs-as-harness-list--items
                        (emacs-as-harness-list--projects
                         (plist-get event :session-id)))
        (when place
          (goto-char (emacs-as-harness-list--position place)))
        (pcase-dolist (`(,window . ,place) places)
          (when place
            (set-window-point window
                              (emacs-as-harness-list--position place)))))
      ; UI-162: The list of Conversations, "The list's directory is the root of the Project"
      (emacs-as-harness-list--set-directory))))

; IO-133: The events an Extension can follow
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(add-hook 'emacs-as-harness-event-functions #'emacs-as-harness-list--follow)

(provide 'emacs-as-harness-list)
;;; emacs-as-harness-list.el ends here
