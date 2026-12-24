;;; emacs-as-harness-views.el --- Views of Conversations -*- lexical-binding: t -*-

;; Package-Requires: ((etaf "0.3.27") (ebox "3.1.20") (ecss "0.1.5"))

;;; Code:

; ADR-6: Show Conversations with ETAF, apart from the core, Decision and Consequences
; ADR-16: Build the harness's own features as Extensions, Decision
(require 'emacs-as-harness)
(require 'etaf)

; IO-57: The events an Extension can follow, Each field: session-id
; UC-56: Inspect a project read-only, Main success scenario step 2
(defvar emacs-as-harness-views--views nil
  "Views by session_id, each a Buffer and the refs of what it shows.
A Conversation that told of an event and has no view has no more than its
session_id.")

; UI-57: The view of one Conversation, its words
; IO-56: What an Extension can do with a Conversation, Each field: shown, role, content, and line
(defun emacs-as-harness-views--item (item)
  "The View of ITEM of what is shown"
  (etaf-node
   'column (list :width 'stretch)
   (if (stringp item)
       (list (etaf-node 'text nil (list item)))
     (cons (etaf-node 'text (list :font-weight 'bold) (list (car item)))
           (and (cdr item)
                ; ETAF, a text application framework for Emacs, Trial of many Conversations
                ; ETAF, a text application framework for Emacs, A text node keeps spaces, tabs, and an empty line
                (mapcar (lambda (line) (etaf-node 'text nil (list line)))
                        (split-string (cdr item) "\n")))))))

; UI-57: The view of one Conversation, the status, and how the view follows the newest text
; ETAF, a text application framework for Emacs, A view of messages follows its newest text, and stays where the user scrolled
(etaf-define-component emacs-as-harness-views--view (&key status shown)
  :view
  (column :width 'stretch :height (list 'lh (cdr (etaf-viewport))) :overflow 'hidden
    (text (expr (symbol-name (etaf-value status))))
    (column :ref 'emacs-as-harness-views-conversation
            :width 'stretch :height (list 'lh (1- (cdr (etaf-viewport))))
            :overflow 'scroll :scroll-anchor 'end
      (expr (mapcar #'emacs-as-harness-views--item (etaf-value shown))))))

; UI-45: The notice that a Conversation has its answer, or gets none
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness-views--name (session-id shown)
  "Name of the Buffer of the view of SESSION-ID, which shows SHOWN"
  (let ((line (seq-find (lambda (line) (not (equal line "")))
                        (mapcar #'string-trim
                                (string-lines (cdr (assoc "user" shown)))))))
    (format "%s (%s)"
            (if (length> line 40) (concat (string-limit line 40) "…") line)
            session-id)))

; UC-56: Inspect a project read-only, Main success scenario step 2
; ADR-15: Use what Emacs and its packages have before writing our own, Consequences
; UI-46: The reply where a function that follows events fails
; ADR-6: Show Conversations with ETAF, apart from the core, Decision
; ETAF, a text application framework for Emacs, ETAF loads from its source
; ETAF, a text application framework for Emacs, A view is mounted only in a Buffer a window shows
; ETAF, a text application framework for Emacs, A mount that fails leaves an empty Buffer in its window
(defun emacs-as-harness-views--open (session-id conversation)
  "Open the view of SESSION-ID over what is read of CONVERSATION; return it"
  (let* ((status (etaf-ref (plist-get conversation :status)))
         (shown (etaf-ref (plist-get conversation :shown)))
         (window (selected-window))
         (current (current-buffer))
         (buffer (generate-new-buffer
                  (emacs-as-harness-views--name
                   session-id (plist-get conversation :shown))))
         (mounted nil))
    (unwind-protect
        (progn
          (pop-to-buffer buffer)
          ; UI-45: The notice that a Conversation has its answer, or gets none, its words
          ; ADR-16: Build the harness's own features as Extensions, Decision
          (setq-local emacs-as-harness-view-session-id session-id)
          (etaf-mount buffer (etaf-view (emacs-as-harness-views--view
                                         :status status :shown shown)))
          ; UI-57: The view of one Conversation, how the view follows the newest text
          ; ETAF, a text application framework for Emacs, A view scrolls by keys only where point is in the text that scrolls
          (goto-char (etaf-host-ref-position
                      (etaf-runtime-for-buffer buffer)
                      'emacs-as-harness-views-conversation))
          (setq mounted t))
      (unless mounted
        (when-let* ((shows (get-buffer-window buffer t)))
          (quit-restore-window shows 'kill))
        (when (buffer-live-p buffer)
          (kill-buffer buffer))
        (select-window window)
        (set-buffer current)))
    (list buffer status shown)))

; UC-56: Inspect a project read-only, Main success scenario step 2
; BR-50: A Conversation goes on only once its transcript is whole, Example 5
; UC-59: Get the model's answer in a Conversation, Main success scenario step 4
; UC-59: Get the model's answer in a Conversation, Extensions 1a, 1c, 3b, 3c, 3d, and 4b
; IO-57: The events an Extension can follow, Each field: type and session-id
; IO-56: What an Extension can do with a Conversation, Format
; ADR-6: Show Conversations with ETAF, apart from the core, Decision
; ETAF, a text application framework for Emacs, A view can be brought up to date as a question opens and closes
(defun emacs-as-harness-views--follow (event)
  "Open or bring up to date the view of the Conversation EVENT tells of"
  (let* ((session-id (plist-get event :session-id))
         (entry (assoc session-id emacs-as-harness-views--views))
         (conversation (emacs-as-harness-conversation session-id)))
    (if (not entry)
        (progn
          (setq entry (list session-id))
          (push entry emacs-as-harness-views--views)
          (when (memq (plist-get event :type) '(started unwritten))
            (setcdr entry (emacs-as-harness-views--open session-id conversation))))
      (pcase (cdr entry)
        (`(,buffer ,status ,shown)
         (when (buffer-live-p buffer)
           (etaf-set-value status (plist-get conversation :status))
           (etaf-set-value shown (plist-get conversation :shown))))))))

; IO-57: The events an Extension can follow, the paragraph on the writer
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(add-hook 'emacs-as-harness-event-functions #'emacs-as-harness-views--follow)

(provide 'emacs-as-harness-views)
;;; emacs-as-harness-views.el ends here
