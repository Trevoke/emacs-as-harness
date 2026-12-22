;;; -*- lexical-binding: t -*-
; Emacs Lisp HTTP and JSON interfaces, Established facts
(require 'json)
(require 'url)
; ADR-3: Realize the harness in Emacs Lisp, Decision
(defgroup emacs-as-harness nil
  "Emacs harness"
  :group 'emacs)

; BR-8: Session storage root is configurable through a defcustom, Rule
; DD-4: Session storage root defcustom, SessionStorageRoot doc comment
(defcustom emacs-as-harness-session-root "~/.emacs.d/emacs-as-harness/sessions/"
  "Session storage root"
  :type 'directory
  :group 'emacs-as-harness)

; BR-9: Raw API endpoint is configurable through a defcustom, Rule
; DD-6: Raw API endpoint defcustom, ProviderEndpoint doc comment
(defcustom emacs-as-harness-provider-endpoint "http://127.0.0.1:8080/v1"
  "Raw API endpoint"
  :type 'string
  :group 'emacs-as-harness)

; BR-10: Raw API model is configurable through a defcustom, Rule
; DD-7: Raw API model defcustom, ProviderModel doc comment
(defcustom emacs-as-harness-model nil
  "Raw API model"
  :type 'string
  :group 'emacs-as-harness)

; DD-4: Session storage root defcustom, SessionStorageRoot doc comment
; ADR-2: Keep canonical transcripts outside the Project, Decision
(defun emacs-as-harness--session-root ()
  "Session storage root"
  (expand-file-name emacs-as-harness-session-root))

; IO-8: Canonical transcript filename, Format and Each field
; IO-4: Canonical Org transcript encoding, Format and Each section
; ADR-1: Use an Org-native canonical transcript, Decision
; BR-5: User source state remains unchanged, Example 2
(defun emacs-as-harness--write-canonical-transcript (session-id)
  "Canonical Org transcript"
  (let* ((root (emacs-as-harness--session-root))
         (path (expand-file-name (concat session-id ".org") root)))
    (make-directory root t)
    (with-temp-file path
      (insert "#+TITLE: Conversation\n"
              "* Messages\n"
              "* Tool calls\n"
              "* Approvals\n"
              "* Branches\n"))
    path))

; UC-24: Inspect a project read-only, Main success scenario step 1
; IO-7: OpenAI-style raw API interaction messages, Each field: messages, role, and content
(defun emacs-as-harness--messages-for-user-input (project-root user-message)
  "Messages for user input"
  (let ((agents-file (expand-file-name "AGENTS.md" project-root)))
    (append
     (when (file-exists-p agents-file)
       (with-temp-buffer
         (insert-file-contents agents-file)
         (list (list (cons 'role "system") (cons 'content (buffer-string))))))
     (list (list (cons 'role "user") (cons 'content user-message))))))

; IO-9: Raw API session identifier generation, Format and Each field
(defun emacs-as-harness--new-session-id ()
  "Session identifier"
  (make-temp-name "ses_"))

; IO-11: Canonical transcript message encoding, Format and Each field
; Emacs Lisp HTTP and JSON interfaces, Established facts
(defun emacs-as-harness--escape-content (content)
  "Escaped message content"
  (substring (json-encode content) 1 -1))

; IO-11: Canonical transcript message encoding, Format and Each field
; IO-4: Canonical Org transcript encoding, Sections messages and tool-calls
(defun emacs-as-harness--append-message (session-id role content)
  "Append message"
  (let* ((root (emacs-as-harness--session-root))
         (path (expand-file-name (concat session-id ".org") root)))
    (with-temp-buffer
      (insert-file-contents path)
      (goto-char (point-min))
      (re-search-forward "^\\* Tool calls$")
      (beginning-of-line)
      (insert (format ":PROPERTIES:\n:role: %s\n" role))
      (when content
        (insert (format ":content: %s\n"
                        (emacs-as-harness--escape-content content))))
      (insert ":END:\n")
      (write-region (point-min) (point-max) path))
    path))

; IO-7: OpenAI-style raw API interaction messages, Format and Each field
; BR-9: Raw API endpoint is configurable through a defcustom, Rule
; BR-10: Raw API model is configurable through a defcustom, Rule
; Emacs Lisp HTTP and JSON interfaces, Established facts
(defun emacs-as-harness--raw-api-request (messages)
  "Raw API request"
  (let* ((url (concat emacs-as-harness-provider-endpoint "/chat/completions"))
         (url-request-method "POST")
         (url-request-extra-headers '(("Content-Type" . "application/json")))
         (url-request-data (json-encode `((model . ,emacs-as-harness-model)
                                          (messages . ,messages))))
         (buffer (url-retrieve-synchronously url)))
    (unwind-protect
        (with-current-buffer buffer
          (goto-char (point-min))
          (if (search-forward "\r\n\r\n" nil t)
              nil
            (search-forward "\n\n" nil t))
          (let ((json-array-type 'list)
                (json-object-type 'alist)
                (json-key-type 'symbol))
            (let* ((response (json-read))
                   (choices (cdr (assq 'choices response)))
                   (message (cdr (assq 'message (car choices)))))
              (cdr (assq 'content message)))))
      (kill-buffer buffer))))

; UC-24: Inspect a project read-only, Main success scenario step 1
; IO-7: OpenAI-style raw API interaction messages, Format and Each field
; IO-8: Canonical transcript filename, Format and Each field
; IO-9: Raw API session identifier generation, Format and Each field
; IO-11: Canonical transcript message encoding, Format and Each field
; UI-1: The words that ask the user for a Conversation's first message
; BR-5: User source state remains unchanged, Example 2
(defun emacs-as-harness--start-conversation (&optional project-root)
  "Start conversation"
  (let ((project-root (or project-root default-directory))
        (session-id (emacs-as-harness--new-session-id)))
    (emacs-as-harness--write-canonical-transcript session-id)
    (let ((messages (emacs-as-harness--messages-for-user-input
                     project-root (read-string "User message: "))))
      (dolist (message messages)
        (emacs-as-harness--append-message
         session-id
         (cdr (assq 'role message))
         (cdr (assq 'content message))))
      (emacs-as-harness--append-message
       session-id "assistant" (emacs-as-harness--raw-api-request messages)))
    session-id))

(provide 'emacs-as-harness)
