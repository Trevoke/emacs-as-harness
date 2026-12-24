;;; emacs-as-harness-list.el --- The list of Conversations -*- lexical-binding: t -*-

;; Versions tried: etaf 0.3.27, ebox 3.1.20, ecss 0.1.5

;;; Code:

; ADR-20: Show the list of Conversations and other panels with ETAF, apart from the core, Decision and Consequences
; ADR-16: Build the harness's own features as Extensions, Decision
(require 'emacs-as-harness)
(require 'etaf)

; UI-13: The list of Conversations, its words
(defvar emacs-as-harness-list--rows nil
  "What was read of each Conversation: session_id, root, status, first line.")

; UI-13: The list of Conversations, its words and first example
; IO-62: What an Extension can do with a Conversation, Each field: root, status, and shown
(defun emacs-as-harness-list--row (session-id)
  "Read the Conversation of SESSION-ID."
  (let ((conversation (emacs-as-harness-conversation session-id)))
    (list session-id
          (plist-get conversation :root)
          (plist-get conversation :status)
          (car (split-string
                (string-trim
                 (cdr (assoc "user" (plist-get conversation :shown))))
                "\n")))))

; UI-13: The list of Conversations, its words
; IO-62: What an Extension can do with a Conversation, Format, list, and the paragraph after the fields
(defun emacs-as-harness-list--projects (&optional changed)
  "What the list says: for each Project its root, its name, and its rows.
A Conversation read before is read again only where its session_id is CHANGED."
  (setq emacs-as-harness-list--rows
        (mapcar (lambda (session-id)
                  (or (and (not (equal session-id changed))
                           (assoc session-id emacs-as-harness-list--rows))
                      (emacs-as-harness-list--row session-id)))
                (emacs-as-harness-conversations)))
  (mapcar (lambda (root)
            (cons root
                  (cons (file-name-nondirectory (directory-file-name root))
                        (seq-filter (lambda (row) (equal (nth 1 row) root))
                                    emacs-as-harness-list--rows))))
          (seq-uniq (mapcar #'cadr emacs-as-harness-list--rows))))

; UI-13: The list of Conversations, its words and case 1
(defvar emacs-as-harness-list--items (etaf-ref nil)
  "What the list shows.")

; UI-13: The list of Conversations, "one to a line" and first example
; ETAF, a text application framework for Emacs, A Host of one line cuts a longer text
(etaf-define-component emacs-as-harness-list-line (&key status line)
  :view (box :width 'stretch :height '(lh 1) :overflow 'hidden
          (text (expr (format "  %-7s  %s" status line)))))

; UI-13: The list of Conversations, its words, case 1, and examples
; ETAF, a text application framework for Emacs, A list with no scrolling Host keeps point on its line, but not where a group comes above
(etaf-define-component emacs-as-harness-list-view ()
  :view (column :width 'stretch
          (expr
           (or (cl-loop for (root name . rows) in (etaf-value emacs-as-harness-list--items)
                        collect (etaf-node 'text (list :key root) (list name))
                        append (cl-loop for (id _ status line) in rows
                                        collect (etaf-node 'emacs-as-harness-list-line
                                                           (list :key id :status status :line line)
                                                           nil)))
               (etaf-node 'text nil (list "No Conversations yet."))))))

; UI-13: The list of Conversations, "when the user runs the command emacs-as-harness-list-conversations"
; UC-61: Follow several Conversations at once, Main success scenario step 1
(defun emacs-as-harness-list-conversations ()
  "List the Conversations opened in the running Emacs."
  (interactive)
  (let ((buffer (get-buffer-create "*Conversations*")))
    (pop-to-buffer buffer)
    (unless (etaf-runtime-for-buffer buffer)
      (setq emacs-as-harness-list--rows nil)
      (etaf-set-value emacs-as-harness-list--items (emacs-as-harness-list--projects))
      (etaf-mount buffer (etaf-view (emacs-as-harness-list-view))))))

; UI-13: The list of Conversations, "keeps the list up to date while it is shown"
; IO-57: The events an Extension can follow, Each field: session-id
; ETAF, a text application framework for Emacs, A view of messages follows its newest text, and stays where the user scrolled
(defun emacs-as-harness-list--follow (event)
  "Bring the list, where there is one, up to date with what EVENT tells of."
  (when (etaf-runtime-for-buffer "*Conversations*")
    (etaf-set-value emacs-as-harness-list--items
                    (emacs-as-harness-list--projects (plist-get event :session-id)))))

; IO-57: The events an Extension can follow
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(add-hook 'emacs-as-harness-event-functions #'emacs-as-harness-list--follow)

(provide 'emacs-as-harness-list)
;;; emacs-as-harness-list.el ends here
