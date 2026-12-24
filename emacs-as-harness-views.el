;;; emacs-as-harness-views.el --- Views of Conversations -*- lexical-binding: t -*-

;;; Code:

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision and Consequences
; ADR-16: Build the harness's own features as Extensions, Decision
(require 'emacs-as-harness)

; IO-57: The events an Extension can follow, Each field: session-id
; UC-56: Inspect a project read-only, Main success scenario step 2
(defvar emacs-as-harness-views--views nil
  "Views by session_id, each the Buffer of one.
A Conversation that told of an event and has no view has no more than its
session_id.")

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
; A text that grows, in an ordinary Emacs Buffer, A read-only Buffer follows its newest text in each window
; A text that grows, in an ordinary Emacs Buffer, A narrow window truncates lines unless truncate-partial-width-windows is nil
; A text that grows, in an ordinary Emacs Buffer, Only scroll-conservatively keeps the newest text at the foot of a window that changes its lines
(define-derived-mode emacs-as-harness-views-mode special-mode "Conversation"
  "Mode of the view of a Conversation."
  (setq-local truncate-lines nil
              truncate-partial-width-windows nil
              word-wrap t
              window-point-insertion-type t
              scroll-conservatively 101))

; UI-67: The view of one Conversation, its words and first example
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
; IO-58: What an Extension can do with a Conversation, Each field: shown, role, content, and line
(defun emacs-as-harness-views--insert (item)
  "Insert ITEM of what is shown at point, on a line of its own"
  (unless (bobp)
    (insert "\n"))
  (if (stringp item)
      (insert item)
    (insert (propertize (car item) 'face 'bold))
    (when (cdr item)
      (insert "\n" (cdr item)))))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
; A text that grows, in an ordinary Emacs Buffer, Only what is new is inserted, and it takes tens of milliseconds
(defvar-local emacs-as-harness-views--items nil
  "The items the view in this Buffer holds, in order, each with where it ends.")

; UI-67: The view of one Conversation, "The view follows the newest text until the user scrolls away from it"
; UI-67: The view of one Conversation, "does not move while the user has text selected in it"
; A text that grows, in an ordinary Emacs Buffer, A read-only Buffer follows its newest text in each window
; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
(defun emacs-as-harness-views--following (change)
  "Call CHANGE, which changes the text of the current Buffer, and follow that text
in each window that had point at its end, or its end in sight, unless text is
selected"
  (let* ((windows (get-buffer-window-list nil nil t))
         (points (mapcar (lambda (window) (cons window (window-point window)))
                         windows))
         (selected (region-active-p))
         (follow (unless selected
                   (seq-filter (lambda (window)
                                 (or (= (window-point window) (point-max))
                                     (pos-visible-in-window-p (point-max) window)))
                               windows)))
         (at-end (seq-filter (lambda (window) (= (window-point window) (point-max)))
                             follow))
         (end (and (not selected) (= (point) (point-max))))
         (deactivate-mark nil))
    (funcall change)
    (when end
      (goto-char (point-max)))
    (pcase-dolist (`(,window . ,point) points)
      (set-window-point window point))
    (dolist (window follow)
      (when (or (memq window at-end)
                (not (pos-visible-in-window-p (point-max) window)))
        (with-selected-window window
          (goto-char (point-max))
          (recenter -1))))))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
; A text that grows, in an ordinary Emacs Buffer, Only what is new is inserted, and it takes tens of milliseconds
(defun emacs-as-harness-views--put (shown)
  "Have the view in the current Buffer hold SHOWN.
The items at its start that are the same as before are left as they are."
  (let ((old emacs-as-harness-views--items)
        (kept nil))
    (while (and old shown (equal (car (car old)) (car shown)))
      (push (pop old) kept)
      (pop shown))
    (when (or old shown)
      (emacs-as-harness-views--following
       (lambda ()
         (save-restriction
           (widen)
           (let ((inhibit-read-only t))
             (save-excursion
               (goto-char (if kept (cdr (car kept)) (point-min)))
               (delete-region (point) (point-max))
               (dolist (item shown)
                 (emacs-as-harness-views--insert item)
                 (push (cons item (copy-marker (point))) kept)))))
         (setq emacs-as-harness-views--items (nreverse kept)))))))

; UI-67: The view of one Conversation, its words
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; A text that grows, in an ordinary Emacs Buffer, A new header line is drawn with nothing else changed
(defun emacs-as-harness-views--show-status (status)
  "Show STATUS in the header line of the current Buffer"
  (setq-local header-line-format (symbol-name status)))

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
          ; A text that grows, in an ordinary Emacs Buffer, A window takes window-point-insertion-type as it is given the Buffer
          (with-current-buffer buffer
            (emacs-as-harness-views-mode)
            ; UI-45: The notice that a Conversation has its answer, or gets none, its words
            ; ADR-16: Build the harness's own features as Extensions, Decision
            ; IO-58: What an Extension can do with a Conversation, Each field: view
            (setq-local emacs-as-harness-view-session-id session-id)
            (emacs-as-harness-views--show-status (plist-get conversation :status)))
          (pop-to-buffer buffer)
          (emacs-as-harness-views--put (plist-get conversation :shown))
          (setq opened t))
      (unless opened
        (when-let* ((shows (get-buffer-window buffer t)))
          (quit-restore-window shows 'kill))
        (when (buffer-live-p buffer)
          (kill-buffer buffer))
        (select-window window)
        (set-buffer current)))
    buffer))

; UC-56: Inspect a project read-only, Main success scenario step 2
; BR-50: A Conversation goes on only once its transcript is whole, Example 5
; UC-59: Get the model's answer in a Conversation, Main success scenario step 4
; UC-59: Get the model's answer in a Conversation, Extensions 1a, 1c, 3b, 3c, 3d, and 4b
; IO-57: The events an Extension can follow, Each field: type and session-id
; IO-58: What an Extension can do with a Conversation, Format
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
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
      (when (buffer-live-p (cdr entry))
        (with-current-buffer (cdr entry)
          (emacs-as-harness-views--show-status (plist-get conversation :status))
          (emacs-as-harness-views--put (plist-get conversation :shown)))))))

; IO-57: The events an Extension can follow, the paragraph on the writer
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(add-hook 'emacs-as-harness-event-functions #'emacs-as-harness-views--follow)

(provide 'emacs-as-harness-views)
;;; emacs-as-harness-views.el ends here
