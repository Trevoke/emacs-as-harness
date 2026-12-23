;;; -*- lexical-binding: t -*-
; Emacs Lisp HTTP and JSON interfaces, Established facts
(require 'json)
(require 'url)
(require 'url-auth)
(require 'url-http)
(require 'vc)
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

; DD-17: Provider time limit defcustom, ProviderSeconds doc comment
(defcustom emacs-as-harness-provider-seconds 600
  "Provider time limit"
  :type 'natnum
  :group 'emacs-as-harness)

; DD-4: Session storage root defcustom, SessionStorageRoot doc comment
; ADR-2: Keep canonical transcripts outside the Project, Decision
(defun emacs-as-harness--session-root ()
  "Session storage root"
  (expand-file-name emacs-as-harness-session-root))

; IO-8: Canonical transcript filename, Format and Each field
; IO-16: Canonical Org transcript encoding, Format and Each section
; ADR-1: Use an Org-native canonical transcript, Decision
; BR-17: User source state changes only by a change the user approved, Example 2
; Emacs Lisp HTTP and JSON interfaces, The version control root is given abbreviated
(defun emacs-as-harness--write-canonical-transcript (session-id project-root)
  "Canonical Org transcript"
  (let* ((root (emacs-as-harness--session-root))
         (path (expand-file-name (concat session-id ".org") root)))
    (make-directory root t)
    (with-temp-file path
      (insert "#+TITLE: Conversation\n"
              "#+PROJECT: "
              (file-name-as-directory (expand-file-name project-root))
              "\n"
              "* Messages\n"
              "* Tool calls\n"
              "* Approvals\n"
              "* Branches\n"))
    path))

; UC-40: Inspect a project read-only, Main success scenario step 2
; IO-22: OpenAI-style raw API interaction messages, Each field: messages, role, and content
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

; IO-26: Canonical transcript message encoding, Format and Each field
; Emacs Lisp HTTP and JSON interfaces, Established facts
(defun emacs-as-harness--escape-content (content)
  "Escaped message content"
  (substring (json-encode content) 1 -1))

; IO-26: Canonical transcript message encoding, Format and Each field
; IO-16: Canonical Org transcript encoding, Each section: messages and tool-calls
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

; Emacs Lisp HTTP and JSON interfaces, What ends a request url-retrieve sent, and what does not
(defvar url-http-end-of-headers)
(defvar url-http-extra-headers)
(defvar url-http-process)
(defvar url-http-response-status)

; IO-22: OpenAI-style raw API interaction messages, Each field: choices and content
(defun emacs-as-harness--response-content ()
  "Response content"
  (condition-case nil
      (let* ((json-array-type 'list)
             (json-object-type 'alist)
             (json-key-type 'symbol)
             (json-null :null)
             (response (json-read-from-string
                        (decode-coding-string
                         (buffer-substring-no-properties
                          url-http-end-of-headers (point-max))
                         'utf-8)))
             (message (cdr (assq 'message (car (cdr (assq 'choices response))))))
             (content (cdr (assq 'content message))))
        (cond ((stringp content) (list content))
              ((eq content :null) (list nil))))
    (error nil)))

; Emacs Lisp HTTP and JSON interfaces, What ends a request url-retrieve sent, and what does not
(defun emacs-as-harness--discard-request (buffer)
  "Discard request"
  (when (buffer-live-p buffer)
    (let ((process (buffer-local-value 'url-http-process buffer))
          (kill-buffer-query-functions nil))
      (when (processp process)
        (set-process-sentinel process #'ignore)
        (set-process-filter process #'ignore)
        (delete-process process))
      (kill-buffer buffer))))

; IO-22: OpenAI-style raw API interaction messages, Each field: key
; Emacs Lisp HTTP and JSON interfaces, What ends a request url-retrieve sent, and what does not
; Emacs Lisp HTTP and JSON interfaces, What url-retrieve sends that it was not told to
(defun emacs-as-harness--keep-request-unauthenticated (buffer)
  "Keep request unauthenticated"
  (with-current-buffer buffer
    (setq-local url-registered-auth-schemes nil)
    (add-function :before (process-filter url-http-process)
                  (lambda (&rest _)
                    (when (buffer-live-p buffer)
                      (with-current-buffer buffer
                        (unless (assoc "Authorization" url-http-extra-headers)
                          (push (cons "Authorization" "")
                                url-http-extra-headers))))))))

; ADR-5: Send provider requests asynchronously, Decision
; UC-39: Get the model's answer in a Conversation, Extension 1a
; UI-29: The reply where the model provider gives no answer, cases 1 to 4
; DD-17: Provider time limit defcustom, ProviderSeconds doc comment
; IO-22: OpenAI-style raw API interaction messages, Format and Each field
; BR-9: Raw API endpoint is configurable through a defcustom, Rule
; BR-10: Raw API model is configurable through a defcustom, Rule
; BR-35: Nothing goes to another machine without the user's agreement, Rule
; Emacs Lisp HTTP and JSON interfaces, What ends a request url-retrieve sent, and what does not
; Emacs Lisp HTTP and JSON interfaces, What url-retrieve sends that it was not told to
(defun emacs-as-harness--raw-api-request (messages on-answer on-no-answer)
  "Raw API request"
  (let* ((endpoint emacs-as-harness-provider-endpoint)
         (seconds emacs-as-harness-provider-seconds)
         (unreachable (format "cannot reach %s" endpoint))
         (buffer nil)
         (timers nil)
         (end (lambda (function argument)
                (mapc #'cancel-timer timers)
                (emacs-as-harness--discard-request buffer)
                (funcall function argument)))
         (url-request-method "POST")
         (url-request-extra-headers '(("Content-Type" . "application/json")))
         (url-request-data (encode-coding-string
                            (json-encode `((model . ,emacs-as-harness-model)
                                           (messages . ,messages)))
                            'utf-8))
         (url-request-noninteractive t)
         (url-max-redirections 0)
         (url-proxy-locator (lambda (&rest _) "DIRECT")))
    (condition-case nil
        (progn
          (setq buffer
                (url-retrieve
                 (concat endpoint "/chat/completions")
                 (lambda (status)
                   (let ((code url-http-response-status)
                         (content (emacs-as-harness--response-content)))
                     (cond
                      ((and code (not (<= 200 code 299)))
                       (funcall end on-no-answer (format "HTTP %d" code)))
                      ((and (null code) (plist-get status :error))
                       (funcall end on-no-answer unreachable))
                      (content (funcall end on-answer (car content)))
                      (t (funcall end on-no-answer "unreadable answer")))))
                 nil t t))
          (emacs-as-harness--keep-request-unauthenticated buffer)
          (let ((process (buffer-local-value 'url-http-process buffer)))
            (setq timers
                  (list
                   (run-at-time seconds nil
                                (lambda ()
                                  (funcall end on-no-answer
                                           (format "no answer in %d seconds"
                                                   seconds))))
                   (run-at-time 1 1
                                (lambda ()
                                  (when (eq (process-status process) 'failed)
                                    (funcall end on-no-answer unreachable))))))))
      (error (funcall end on-no-answer unreachable)))
    nil))

; UL-4: Project, definition
; Emacs Lisp HTTP and JSON interfaces, Version control root
; Emacs Lisp HTTP and JSON interfaces, The version control root is given abbreviated
(defun emacs-as-harness--project-root ()
  "Project root"
  (vc-call-backend (vc-responsible-backend default-directory)
                   'root default-directory))

; UC-40: Inspect a project read-only, Main success scenario steps 1 and 2
; UC-39: Get the model's answer in a Conversation, Main success scenario steps 1 and 4
; UC-39: Get the model's answer in a Conversation, Extension 1a
; IO-22: OpenAI-style raw API interaction messages, Format and Each field
; IO-8: Canonical transcript filename, Format and Each field
; IO-9: Raw API session identifier generation, Format and Each field
; IO-26: Canonical transcript message encoding, Format and Each field
; UI-1: The words that ask the user for a Conversation's first message
; BR-17: User source state changes only by a change the user approved, Example 2
(defun emacs-as-harness--start-conversation (&optional project-root)
  "Start conversation"
  (let ((project-root (or project-root (emacs-as-harness--project-root)))
        (session-id (emacs-as-harness--new-session-id)))
    (emacs-as-harness--write-canonical-transcript session-id project-root)
    (let ((messages (emacs-as-harness--messages-for-user-input
                     project-root (read-string "User message: "))))
      (dolist (message messages)
        (emacs-as-harness--append-message
         session-id
         (cdr (assq 'role message))
         (cdr (assq 'content message))))
      (emacs-as-harness--raw-api-request
       messages
       (lambda (content)
         (emacs-as-harness--append-message session-id "assistant" content))
       #'ignore))
    session-id))

(provide 'emacs-as-harness)
