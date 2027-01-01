;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(require 'ert-x)
(require 'json)
(require 'org-src)
(e-unit-initialize)
(require 'test-home)
(require 'doubles)
(require 'emacs-as-harness)

(defun start-test--file-string (path)
  (with-temp-buffer
    (insert-file-contents path)
    (buffer-string)))

(defun start-test--json-from-string (string)
  (let ((json-array-type 'list)
        (json-object-type 'alist)
        (json-key-type 'symbol))
    (json-read-from-string string)))

(defun start-test--status-response (status body &rest headers)
  "A response with STATUS, BODY, and HEADERS, after which the connection stays
open"
  (list (apply #'doubles-response status body "Content-Type: application/json" headers)
        'hold))

(defun start-test--invoke (project-root user-message &optional response)
  "Start a Conversation of PROJECT-ROOT with USER-MESSAGE, the provider a double
that gives RESPONSE, or else an answer, and give its session_id and the body of
its request, once no request is under way."
  ; BR-93: The model is told the names of the open Buffers with each message, Rule
  (cl-letf (((symbol-function 'emacs-as-harness--buffers-line) #'ignore))
    (let ((given nil))
      (doubles-with-provider
          (list (or response (start-test--response "Inspection complete")))
        (let* ((emacs-as-harness-session-root "/mock:/sessions/")
               (session-id
                (cl-letf (((symbol-function 'read-string)
                           (lambda (&rest _) user-message)))
                  (emacs-as-harness--start-conversation project-root))))
          (doubles-run-until (lambda () (null emacs-as-harness--requests))
                             "the end of the request" 5)
          (setq given (list session-id (car (doubles-requests))))))
      given)))

; UC-107: Inspect a project read-only, Main success scenario steps 1 and 2
; IO-146: OpenAI-style raw API interaction messages, Each field
; IO-9: Raw API session identifier generation, Each field
; IO-138: Canonical transcript message encoding, Each field
; BR-17: User source state changes only by a change the user approved, Example 2
(deftest raw-api-start-with-agents ()
  (assert-equal t (fboundp 'emacs-as-harness--start-conversation))
  (with-mock-fs '(("/project/AGENTS.md" . "system rules\nsecond line")
                  ("/sessions/" . nil)
                  ("/project/file.txt" . "original"))
    (with-temp-buffer
      (insert "buffer original")
      (let* ((result (start-test--invoke "/mock:/project/" "Inspect this project"))
             (session-id (car result))
             (body (start-test--json-from-string (cadr result)))
             (messages (cdr (assq 'messages body))))
        (assert-equal t (string-prefix-p "ses_" session-id))
        (assert-equal "system rules\nsecond line"
                      (cdr (assq 'content (car messages))))
        (assert-equal "Inspect this project"
                      (cdr (assq 'content (cadr messages))))
        (assert-equal "original"
                      (start-test--file-string "/mock:/project/file.txt"))
        (assert-equal "buffer original" (buffer-string))
        (let ((transcript (start-test--file-string
                           (expand-file-name (concat session-id ".org")
                                             "/mock:/sessions/"))))
          (assert-equal t (and (string-match-p ":role: system" transcript) t))
          (assert-equal t (and (string-match-p ":role: user" transcript) t))
          (assert-equal t (and (string-match-p ":role: assistant" transcript) t))
          (assert-equal t (and (string-match-p "Inspection complete" transcript) t)))))))

; UC-107: Inspect a project read-only, Main success scenario steps 1 and 2
; IO-146: OpenAI-style raw API interaction messages, Each field
; BR-17: User source state changes only by a change the user approved, Example 2
(deftest raw-api-start-without-agents ()
  (assert-equal t (fboundp 'emacs-as-harness--start-conversation))
  (with-mock-fs '(("/project/file.txt" . "original") ("/sessions/" . nil))
    (let* ((result (start-test--invoke "/mock:/project/" "Inspect this project"))
           (body (start-test--json-from-string (cadr result)))
           (messages (cdr (assq 'messages body))))
      (assert-equal "original"
                    (start-test--file-string "/mock:/project/file.txt"))
      (assert-equal 1 (length messages))
      (assert-equal "user" (cdr (assq 'role (car messages))))
      (assert-equal "Inspect this project"
                    (cdr (assq 'content (car messages)))))))

; UC-107: Inspect a project read-only, Main success scenario step 1
; IO-147: Canonical Org transcript encoding, Format
(deftest raw-api-start-creates-transcript-before-first-message ()
  (with-mock-fs '(("/project/" . nil) ("/sessions/" . nil))
    (let ((emacs-as-harness-session-root "/mock:/sessions/")
          (transcript-while-waiting nil)
          (requested nil))
      (cl-letf (((symbol-function 'emacs-as-harness--new-session-id)
                 (lambda () "ses_123"))
                ((symbol-function 'read-string)
                 (lambda (&rest _)
                   (setq transcript-while-waiting
                         (and (not requested)
                              (file-exists-p "/mock:/sessions/ses_123.org")
                              (start-test--file-string
                               "/mock:/sessions/ses_123.org")))
                   "Inspect this project"))
                ((symbol-function 'emacs-as-harness--raw-api-request)
                 (lambda (&rest _) (setq requested t) nil)))
        (emacs-as-harness--start-conversation "/mock:/project/"))
      (assert-equal (emacs-as-harness-test--transcript "/mock:/project/" nil)
                    transcript-while-waiting)
      (assert-equal t requested))))

; UI-169: The words that ask the user for a Conversation's first message
(deftest raw-api-start-asks-for-first-message ()
  (with-mock-fs '(("/project/" . nil) ("/sessions/" . nil))
    (let ((emacs-as-harness-session-root "/mock:/sessions/")
          (asked nil))
      (cl-letf (((symbol-function 'read-string)
                 (lambda (prompt &rest _)
                   (setq asked prompt)
                   "Inspect this project"))
                ((symbol-function 'emacs-as-harness--raw-api-request)
                 (lambda (&rest _) nil)))
        (emacs-as-harness--start-conversation "/mock:/project/"))
      (assert-equal "User message: " asked))))

; UC-107: Inspect a project read-only, Main success scenario steps 1 and 2
; IO-146: OpenAI-style raw API interaction messages, Format and Each field: content
; IO-138: Canonical transcript message encoding, Each field: text
(deftest raw-api-start-keeps-non-ascii-content ()
  (with-mock-fs '(("/project/" . nil) ("/sessions/" . nil))
    (let* ((result (start-test--invoke "/mock:/project/" "café — é"
                                       (start-test--response "café — é")))
           (body (start-test--json-from-string (cadr result))))
      (assert-equal "café — é"
                    (cdr (assq 'content (car (cdr (assq 'messages body))))))
      (assert-equal (emacs-as-harness-test--transcript "/mock:/project/" "127.0.0.1" (concat (emacs-as-harness-test--message "user" "café — é") (emacs-as-harness-test--message "assistant" "café — é")))
                    (start-test--file-string
                     (expand-file-name (concat (car result) ".org")
                                       "/mock:/sessions/"))))))

; UC-107: Inspect a project read-only, Main success scenario step 1
; UL-22: Project, definition
; UI-168: The command that starts a Conversation
(deftest raw-api-start-finds-project-root-from-subdirectory ()
                                        ; BR-93: The model is told the names of the open Buffers with each message, Rule
         (cl-letf (((symbol-function 'emacs-as-harness--buffers-line) #'ignore))
           (let* ((root (file-name-as-directory (make-temp-file "start-project-" t)))
                  (default-directory (expand-file-name "sub/" root))
                  (emacs-as-harness-session-root (expand-file-name "sessions/" root))
                  (emacs-as-harness-model "test-model")
                  (session-id nil)
                  (sent nil))
             (unwind-protect
                 (progn
                   (make-directory (expand-file-name ".git" root))
                   (make-directory default-directory)
                   (write-region "system rules" nil (expand-file-name "AGENTS.md" root)
                                 nil 'silent)
                   (cl-letf (((symbol-function 'read-string)
                              (lambda (&rest _) "Inspect this project"))
                             ((symbol-function 'emacs-as-harness--raw-api-request)
                              (lambda (messages &rest _) (setq sent messages) nil)))
                     (setq session-id (call-interactively 'emacs-as-harness-start-conversation)))
                   (assert-equal '(((role . "system") (content . "system rules"))
                                   ((role . "user") (content . "Inspect this project")))
                                 sent)
                                        ; UL-22: Project, definition
                                        ; UI-168: The command that starts a Conversation
                                        ; IO-147: Canonical Org transcript encoding, Each section: PROJECT
                   (assert-equal t
                                 (and (member (concat "#+PROJECT: " root)
                                              (split-string
                                               (start-test--file-string
                                                (expand-file-name
                                                 (concat session-id ".org")
                                                 emacs-as-harness-session-root))
                                               "\n"))
                                      t)
                                 "the transcript names the repository's root as its Project"))
               (delete-directory root t)))))

; UC-110: Get the model's answer in a Conversation, Extension 1a
; IO-138: Canonical transcript message encoding, Format
(deftest raw-api-start-appends-nothing-where-no-answer-comes ()
  (with-mock-fs '(("/project/" . nil) ("/sessions/" . nil))
    (let ((result (start-test--invoke
                   "/mock:/project/" "Inspect this project"
                   (start-test--status-response
                    "500 Internal Server Error"
                    (start-test--response "Inspection complete")))))
      (assert-equal (emacs-as-harness-test--transcript "/mock:/project/" nil (emacs-as-harness-test--message "user" "Inspect this project"))
                    (start-test--file-string
                     (expand-file-name (concat (car result) ".org")
                                       "/mock:/sessions/"))
                    "no assistant message is appended"))))

; UC-110: Get the model's answer in a Conversation, Main success scenario steps 1 and 4
; ADR-5: Send provider requests asynchronously, Decision
(deftest raw-api-start-returns-before-the-answer ()
                                        ; BR-93: The model is told the names of the open Buffers with each message, Rule
         (cl-letf (((symbol-function 'emacs-as-harness--buffers-line) #'ignore))
           (with-mock-fs '(("/project/" . nil) ("/sessions/" . nil))
             (doubles-with-provider
                 (list (list 0.5
                             (doubles-response "200 OK"
                                               (start-test--response "Inspection complete"))
                             'hold))
               (let* ((emacs-as-harness-session-root "/mock:/sessions/")
                      (session-id
                       (cl-letf (((symbol-function 'read-string)
                                  (lambda (&rest _) "Inspect this project")))
                         (emacs-as-harness--start-conversation "/mock:/project/")))
                      (transcript (expand-file-name (concat session-id ".org")
                                                    "/mock:/sessions/")))
                 (assert-equal (emacs-as-harness-test--transcript "/mock:/project/" nil (emacs-as-harness-test--message "user" "Inspect this project"))
                               (start-test--file-string transcript)
                               "the start returns before the answer is appended")
                 (doubles-run-until (lambda () (null emacs-as-harness--requests))
                                    "the answer" 5)
                 (assert-equal (emacs-as-harness-test--transcript "/mock:/project/" "127.0.0.1" (concat (emacs-as-harness-test--message "user" "Inspect this project") (emacs-as-harness-test--message "assistant" "Inspection complete")))
                               (start-test--file-string transcript)
                               "the answer is appended once it has come"))))))

; BR-38: Session storage root is configurable through a defcustom, Example 3
; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
(deftest raw-api-start-keeps-the-session-root-it-was-opened-with ()
                                        ; BR-93: The model is told the names of the open Buffers with each message, Rule
         (cl-letf (((symbol-function 'emacs-as-harness--buffers-line) #'ignore))
           (with-mock-fs '(("/project/" . nil) ("/sessions/" . nil) ("/other/" . nil))
                         (let ((emacs-as-harness-session-root "/mock:/sessions/")
                               (answer nil))
                           (cl-letf (((symbol-function 'read-string)
                                      (lambda (&rest _) "Inspect this project"))
                                     ((symbol-function 'emacs-as-harness--raw-api-request)
                                      (lambda (_ on-answer &rest _) (setq answer on-answer) nil)))
                             (let ((session-id (emacs-as-harness--start-conversation "/mock:/project/")))
                               (setq emacs-as-harness-session-root "/mock:/other/")
                               (funcall answer "Inspection complete" nil)
                               (assert-equal (emacs-as-harness-test--transcript "/mock:/project/" "127.0.0.1" (concat (emacs-as-harness-test--message "user" "Inspect this project") (emacs-as-harness-test--message "assistant" "Inspection complete")))
                                             (start-test--file-string
                                              (concat "/mock:/sessions/" session-id ".org"))
                                             "the answer is appended to the transcript where it is")
                               (assert-equal nil
                                             (file-exists-p (concat "/mock:/other/" session-id ".org"))
                                             "nothing is written under the root set since")))))))

(defvar start-test--follower nil
  "A further function that follows the events of a Conversation a helper starts")

(defun start-test--call-with-conversation (modes function)
  "Start a Conversation whose transcript gets MODES before its first message, and
whose request is kept and not sent. Call FUNCTION with the Conversation, the
request's arguments, and a function that gives each event so far with the
status it came at, `dropped' among them where the request was dropped."
  (doubles-with-clock
    ; BR-93: The model is told the names of the open Buffers with each message, Rule
    (cl-letf (((symbol-function 'emacs-as-harness--buffers-line) #'ignore))
      (let* ((root (file-name-as-directory (make-temp-file "start-follow-" t)))
             (emacs-as-harness-session-root root)
             (emacs-as-harness--conversations nil)
             (emacs-as-harness--requests nil)
             (emacs-as-harness--context-lengths nil)
             (request nil)
             (events nil)
             (drop (lambda (&optional asked)
                     (unless asked
                       (push (list 'dropped (emacs-as-harness--conversation-status
                                             (cdar emacs-as-harness--conversations)))
                             events))))
             (emacs-as-harness-event-functions
              (append
               (list (lambda (_) (error "This function fails"))
                     (lambda (event)
                       (push (list (plist-get event :type)
                                   (emacs-as-harness--conversation-status
                                    (cdr (assoc (plist-get event :session-id)
                                                emacs-as-harness--conversations))))
                             events)))
               (and start-test--follower (list start-test--follower)))))
        (unwind-protect
            (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                       (lambda (&rest arguments) (setq request arguments) drop))
                      ((symbol-function 'read-string)
                       (lambda (&rest _)
                         (set-file-modes
                          (car (directory-files root t "\\.org\\'")) modes)
                         "Inspect this project")))
              (let ((session-id (emacs-as-harness--start-conversation root)))
                (funcall function
                         (cdr (assoc session-id emacs-as-harness--conversations))
                         request
                         (lambda () (reverse events)))))
          (delete-directory root t))))))

(defun start-test--roles (conversation)
  "The roles of the messages in the transcript, in order."
  (with-temp-buffer
    (insert-file-contents (emacs-as-harness--conversation-transcript conversation))
    (let ((roles nil))
      (while (re-search-forward "^:role: \\(.*\\)$" nil t)
        (push (match-string 1) roles))
      (reverse roles))))

; IO-133: The events an Extension can follow, Format, each field, and the paragraph on the writer
; DD-25: Conversation status, waiting and running
; UC-110: Get the model's answer in a Conversation, Main success scenario steps 1 and 4
; BR-99: A provider's key goes to that provider alone, Rule
(deftest raw-api-start-tells-of-start-and-answer ()
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request events)
     (assert-equal '((started running)) (funcall events))
     (funcall (nth 1 request) "Inspection complete" nil)
     (assert-equal '((started running) (answered waiting)) (funcall events))
     ; BR-99: A provider's key goes to that provider alone, Rule
     (assert-equal '(nil nil)
                   (list (car (emacs-as-harness--conversation-run conversation))
                         emacs-as-harness--requests)
                   "once the model has answered, the Conversation keeps nothing to drop")
     (assert-equal '("user" "assistant") (start-test--roles conversation))
     (assert-equal '(((role . "user") (content . "Inspect this project"))
                     ((role . "assistant") (content . "Inspection complete")))
                   (emacs-as-harness--conversation-messages conversation)))))

; IO-133: The events an Extension can follow, Each field: type
; DD-25: Conversation status, failed
; UC-110: Get the model's answer in a Conversation, Extension 1a
; BR-99: A provider's key goes to that provider alone, Rule
(deftest raw-api-start-tells-where-no-answer-comes ()
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request events)
     (funcall (nth 2 request) "HTTP 500")
     (assert-equal '((started running) (failed failed)) (funcall events))
     ; BR-99: A provider's key goes to that provider alone, Rule
     (assert-equal '(nil nil)
                   (list (car (emacs-as-harness--conversation-run conversation))
                         emacs-as-harness--requests)
                   "once no answer has come, the Conversation keeps nothing to drop")
     (assert-equal "HTTP 500" (emacs-as-harness--conversation-reason conversation)))))

; BR-50: A Conversation goes on only once its transcript is whole, Rule and Examples 1 and 2
; IO-133: The events an Extension can follow, the paragraph on the writer
; BR-99: A provider's key goes to that provider alone, Rule
(deftest raw-api-start-keeps-answer-transcript-lacks ()
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request events)
     (let ((transcript (emacs-as-harness--conversation-transcript conversation)))
       (set-file-modes transcript #o444)
       (funcall (nth 1 request) "Inspection complete" nil)
       (assert-equal '((started running) (unwritten waiting)) (funcall events))
       ; BR-99: A provider's key goes to that provider alone, Rule
       (assert-equal '(nil nil)
                     (list (car (emacs-as-harness--conversation-run conversation))
                           emacs-as-harness--requests)
                     "once the transcript cannot be written, the Conversation keeps nothing to drop")
       (assert-equal '("user") (start-test--roles conversation))
       (set-file-modes transcript #o644)
       (assert-equal t (emacs-as-harness--add
                        conversation '((role . "user") (content . "Go on"))))
       (assert-equal '((started running) (unwritten waiting) (answered waiting))
                     (funcall events)
                     "the answer is told of once it is there")
       (assert-equal '("user" "assistant" "user") (start-test--roles conversation)
                     "each message is there once, in order")))))

; BR-50: A Conversation goes on only once its transcript is whole, Example 5
(deftest raw-api-start-sends-nothing-the-transcript-lacks ()
  (start-test--call-with-conversation
   #o444
   (lambda (conversation request events)
     (assert-equal nil request "nothing is sent")
     (assert-equal '((unwritten waiting)) (funcall events))
     (assert-equal '(((role . "user") (content . "Inspect this project")))
                   (emacs-as-harness--conversation-messages conversation)
                   "the Conversation is kept, with its message"))))

; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 4
; IO-133: The events an Extension can follow, Each field: type and operation, and the paragraph on the writer
; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
(deftest raw-api-start-tells-of-a-request-once-it-is-written ()
  (start-test--call-with-conversation
   #o644
   (lambda (conversation _ _)
     (let* ((transcript (emacs-as-harness--conversation-transcript conversation))
            (events nil)
            (emacs-as-harness-event-functions
             (list (lambda (event)
                     (push (list (plist-get event :type) (plist-get event :operation)
                                 (with-temp-buffer
                                   (insert-file-contents transcript)
                                   (count-matches "^:message: ")))
                           events))))
            (request (emacs-as-harness--tool-request "call_1" "look" "{}"))
            (response (emacs-as-harness--tool-response
                       "call_1" (emacs-as-harness--tool-message 'result "look" "text"))))
       (assert-equal t (emacs-as-harness--add conversation request '(tool-requested "look")))
       (set-file-modes transcript #o444)
       (assert-equal nil (emacs-as-harness--add conversation response '(tool-returned "look"))
                     "the Conversation does not go on")
       (assert-equal 'waiting (emacs-as-harness--conversation-status conversation))
       (assert-equal nil (emacs-as-harness--add conversation request '(tool-requested "look"))
                     "nor is another operation carried out")
       (set-file-modes transcript #o644)
       (assert-equal t (emacs-as-harness--add conversation))
       (assert-equal '((tool-requested "look" 1) (unwritten nil 1) (unwritten nil 1)
                       (tool-returned "look" 2) (tool-requested "look" 3))
                     (reverse events))
       (assert-equal '("user" "tool")
                     (mapcar (lambda (message) (cdr (assq 'role message)))
                             (emacs-as-harness--conversation-messages conversation))
                     "a request is no message to the model")))))

(defun start-test--run-command (project answer &optional command)
  "What COMMAND, or else the one that starts a Conversation, gives, the files it
left, the Conversations, and how many requests it made, where PROJECT is whether
it is run in one and ANSWER is called for the first message."
  (let* ((home (make-temp-file "start-command-" t))
         (root (concat home "/notes/"))
         (process-environment (cons (concat "HOME=" home) process-environment))
         (abbreviated-home-dir nil)
         (default-directory root)
         (emacs-as-harness-session-root (expand-file-name "sessions/" root))
         (emacs-as-harness--conversations nil)
         (requests 0))
    (unwind-protect
        (cl-letf (((symbol-function 'read-string) (lambda (&rest _) (funcall answer)))
                  ((symbol-function 'emacs-as-harness--raw-api-request)
                   (lambda (&rest _) (setq requests (1+ requests)))))
          (make-directory root)
          (when project (make-directory (expand-file-name ".git" root)))
          (let ((given (condition-case nil
                           (call-interactively
                            (or command 'emacs-as-harness-start-conversation))
                         (quit 'quit))))
            (list given
                  (and (file-directory-p emacs-as-harness-session-root)
                       (directory-files emacs-as-harness-session-root nil
                                        directory-files-no-dot-files-regexp))
                  (length emacs-as-harness--conversations)
                  requests)))
      (delete-directory home t))))

; UC-107: Inspect a project read-only, Extensions 1a and 1c
; UI-180: The reply where there is no Project
; UI-175: The reply where no model is set
(deftest raw-api-start-tells-what-is-missing ()
  (let ((answer (lambda () (error "The user is asked for a message")))
        (emacs-as-harness-model nil))
    (assert-equal '("Not in a Project: ~/notes/ is not under version control." nil 0 0)
                  (start-test--run-command nil answer 'emacs-as-harness-start-change))
    ; UC-111: Ask about a Buffer, Extension 1a
    (assert-equal '("Set emacs-as-harness-model before starting a Conversation." nil 0 0)
                  (start-test--run-command nil answer))
    (assert-equal '("Set emacs-as-harness-model before starting a Conversation." nil 0 0)
                  (start-test--run-command t answer))))

; UC-107: Inspect a project read-only, Extension 2a
; UI-169: The words that ask the user for a Conversation's first message
(deftest raw-api-start-leaves-nothing-without-first-message ()
  (let ((emacs-as-harness-model "test-model"))
    (dolist (text '("" " \n\t "))
      (assert-equal '(nil nil 0 0) (start-test--run-command t (lambda () text))
                    (format "%S" text)))
    (assert-equal '(quit nil 0 0)
                  (start-test--run-command t (lambda () (signal 'quit nil))))))

; UC-107: Inspect a project read-only, Extension 1e
; IO-8: Canonical transcript filename, Format
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(deftest raw-api-start-leaves-no-half-written-transcript ()
  (let* ((root (file-name-as-directory (make-temp-file "start-write-" t)))
         (emacs-as-harness-session-root root)
         (write (symbol-function 'write-region))
         (beside (concat root "ses_0.org")))
    (unwind-protect
        (progn
          (write-region "beside" nil beside nil 'silent)
          (dolist (failure '((file-error "Write error") (quit)))
            (let ((ended (condition-case signalled
                             (cl-letf (((symbol-function 'write-region)
                                        (lambda (&rest arguments)
                                          (apply write arguments)
                                          (signal (car failure) (cdr failure)))))
                               (emacs-as-harness--write-canonical-transcript
                                "ses_1" "/project/"))
                           ((error quit) signalled))))
              ; UC-107: Inspect a project read-only, Extension 1e
              (assert-equal failure ended "what ended the write goes on to the caller")
              ; IO-8: Canonical transcript filename, Format
              (assert-equal '("ses_0.org")
                            (directory-files root nil directory-files-no-dot-files-regexp)
                            "no transcript is left")
              (assert-equal "beside" (start-test--file-string beside)
                            "a file beside it is as it was"))))
      (delete-directory root t))))

; IO-8: Canonical transcript filename, Format
; UC-107: Inspect a project read-only, Extension 1e
(deftest raw-api-start-leaves-file-already-at-transcript-path ()
  (let* ((root (file-name-as-directory (make-temp-file "start-write-" t)))
         (emacs-as-harness-session-root root)
         (path (concat root "ses_1.org")))
    (unwind-protect
        (progn
          (write-region "there before" nil path nil 'silent)
          ; UC-107: Inspect a project read-only, Extension 1e
          (assert-equal 'file-already-exists
                        (condition-case signalled
                            (emacs-as-harness--write-canonical-transcript
                             "ses_1" "/project/")
                          (error (car signalled)))
                        "no transcript is created over a file")
          ; IO-8: Canonical transcript filename, Format
          (assert-equal "there before" (start-test--file-string path)
                        "the file is as it was"))
      (delete-directory root t))))

; UC-110: Get the model's answer in a Conversation, Main success scenario step 1
; DD-25: Conversation status, running
(deftest raw-api-start-sends-first-message-whole-where-user-quits-late ()
  (let ((emacs-as-harness-model "test-model")
        (emacs-as-harness-event-functions (list (lambda (_) (setq quit-flag t)))))
    (assert-equal '(quit 1 1 1)
                  (let ((result (start-test--run-command
                                 t (lambda () "Inspect this project"))))
                    (list (car result) (length (cadr result))
                          (nth 2 result) (nth 3 result))))))

(defun start-test--messages (function)
  "What the user is told in the echo area while FUNCTION runs, in order."
  ; BR-93: The model is told the names of the open Buffers with each message, Rule
  (cl-letf (((symbol-function 'emacs-as-harness--buffers-line) #'ignore))
    (let ((messages nil))
      (cl-letf (((symbol-function 'message)
                 (lambda (&rest arguments)
                   (push (apply #'format-message arguments) messages))))
        (funcall function))
      (reverse messages))))

(defun start-test--start-without-transcript (prepare)
  "What the command gives and leaves where PREPARE, called with the Project's
root, keeps the transcript from being created, and then what it does with a
Session storage root that can be written to."
  (let* ((home (make-temp-file "start-command-" t))
         (root (concat home "/notes/"))
         (process-environment (cons (concat "HOME=" home) process-environment))
         (abbreviated-home-dir nil)
         (default-directory root)
         (emacs-as-harness-session-root (expand-file-name "sessions/" root))
         (emacs-as-harness-model "test-model")
         (emacs-as-harness--conversations nil)
         (events nil)
         (emacs-as-harness-event-functions
          (list (lambda (event) (push (plist-get event :type) events))))
         (asked 0)
         (requests 0)
         (given 'nothing)
         (told nil)
         (refused nil))
    (unwind-protect
        (cl-letf (((symbol-function 'read-string)
                   (lambda (&rest _)
                     (setq asked (1+ asked))
                     "Inspect this project"))
                  ((symbol-function 'emacs-as-harness--raw-api-request)
                   (lambda (&rest _) (setq requests (1+ requests))))
                  ((symbol-function 'emacs-as-harness--new-session-id)
                   (lambda () "ses_1")))
          (make-directory (expand-file-name ".git" root) t)
          (funcall prepare root)
          (setq told (start-test--messages
                      (lambda ()
                        (setq given (call-interactively
                                     'emacs-as-harness-start-conversation)))))
          (setq refused (list given told asked
                              (length emacs-as-harness--conversations)
                              events requests
                              (mapcar (lambda (file) (file-relative-name file root))
                                      (directory-files-recursively home ""))))
          (setq emacs-as-harness-session-root (expand-file-name "other/" root))
          (setq given (call-interactively 'emacs-as-harness-start-conversation))
          (list refused
                (list given asked (length emacs-as-harness--conversations)
                      requests (and (memq 'started events) t))))
      (delete-directory home t))))

(defun start-test--no-transcript (path left)
  "What `start-test--start-without-transcript' gives where the transcript at
PATH cannot be created and the files LEFT are under the home."
  (list (list nil
              (list (format "No Conversation is started: %s cannot be created." path))
              0 0 nil 0 left)
        '("ses_1" 1 1 1 t)))

; UC-107: Inspect a project read-only, Extension 1e
; UI-56: The reply where a transcript cannot be created
; IO-8: Canonical transcript filename, Format
(deftest raw-api-start-tells-where-no-transcript-can-be-created ()
  ; UI-56: The reply where a transcript cannot be created
  (assert-equal (start-test--no-transcript "~/notes/sessions/ses_1.org" '("sessions"))
                (start-test--start-without-transcript
                 (lambda (root)
                   (write-region "" nil (concat root "sessions") nil 'silent)))
                "a Session storage root that is a file")
  ; UI-56: The reply where a transcript cannot be created
  (assert-equal (start-test--no-transcript "~/notes/file/sessions/ses_1.org" '("file"))
                (start-test--start-without-transcript
                 (lambda (root)
                   (write-region "" nil (concat root "file") nil 'silent)
                   (setq emacs-as-harness-session-root (concat root "file/sessions/"))))
                "a Session storage root below a file")
  ; UC-107: Inspect a project read-only, Extension 1e
  ; Emacs Lisp HTTP and JSON interfaces, How making a file in a directory fails
  (assert-equal (start-test--no-transcript "~/notes/sessions/ses_1.org" nil)
                (start-test--start-without-transcript
                 (lambda (root)
                   (make-directory (concat root "sessions"))
                   (make-symbolic-link "/dev/full" (concat root "sessions/ses_1.org"))))
                "a full disk"))

; UC-107: Inspect a project read-only, Extension 1e
; UI-56: The reply where a transcript cannot be created
(deftest raw-api-start-tells-where-session-root-cannot-be-written-to ()
  ; Emacs Lisp HTTP and JSON interfaces, How making a file in a directory fails
  (unless (= 0 (user-uid))
    ; UI-56: The reply where a transcript cannot be created
    (assert-equal (start-test--no-transcript "~/notes/sessions/ses_1.org" nil)
                  (start-test--start-without-transcript
                   (lambda (root)
                     (make-directory (concat root "sessions"))
                     (set-file-modes (concat root "sessions") #o555)))
                  "a Session storage root that cannot be written to")))

; UC-107: Inspect a project read-only, Extension 1e
(deftest raw-api-start-leaves-error-after-creation-as-it-is ()
  (let* ((emacs-as-harness-model "test-model")
         (given nil)
         (told (start-test--messages
                (lambda ()
                  (setq given
                        (condition-case nil
                            (start-test--run-command
                             t (lambda ()
                                 (make-directory
                                  (expand-file-name "AGENTS.md" default-directory))
                                 "Inspect this project"))
                          (file-error 'file-error)))))))
    ; UC-107: Inspect a project read-only, Extension 1e
    (assert-equal '(file-error nil) (list given told)
                  "an AGENTS.md that cannot be read is no failure to create")))

(defun start-test--fails (_)
  (error "This function fails"))

; UI-157: The reply where a function that follows events fails
; IO-133: The events an Extension can follow, the paragraph on the writer
; UC-110: Get the model's answer in a Conversation, Main success scenario step 1
(deftest raw-api-start-tells-which-event-function-failed ()
  (let* ((emacs-as-harness-model "test-model")
         (events nil)
         (emacs-as-harness-event-functions
          (list #'start-test--fails
                (lambda (_) (signal 'quit nil))
                (lambda (event) (push (plist-get event :type) events))))
         (result nil))
    (assert-equal '("start-test--fails failed: This function fails"
                    "unnamed function failed: Quit")
                  (start-test--messages
                   (lambda ()
                     (setq result (start-test--run-command
                                   t (lambda () "Inspect this project"))))))
    (assert-equal '(started) events "the function after them is run")
    (assert-equal 1 (nth 3 result) "the message is sent")))

; UI-70: The notice that a Conversation has its answer, or gets none
; UC-110: Get the model's answer in a Conversation, Main success scenario step 4 and Extensions 1a and 4b
(deftest raw-api-start-gives-notice-of-each-end ()
  (dolist (case '((1 "Inspection complete" #o644 "Answered: Inspect this project (%s)")
                  (2 "HTTP 500" #o644 "No answer: Inspect this project (HTTP 500)")
                  (1 "Inspection complete" #o444 "Not written: Inspect this project (%s)")))
    (pcase-let ((`(,end ,given ,modes ,notice) case))
      (start-test--call-with-conversation
       #o644
       (lambda (conversation request _)
         (let ((transcript (emacs-as-harness--conversation-transcript conversation))
               (emacs-as-harness-event-functions (list #'start-test--fails)))
           (set-file-modes transcript modes)
           (assert-equal (list (format notice transcript)
                               "start-test--fails failed: This function fails")
                         (start-test--messages
                          (lambda () (apply (nth end request) given (and (= end 1) '(nil))))))))))))

; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
; IO-153: What an Extension can do with a Conversation, Each field: view
(deftest raw-api-start-has-a-variable-for-what-a-buffer-shows ()
  ; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
  ; IO-153: What an Extension can do with a Conversation, Each field: view
  (assert-equal '(t t nil)
                (list (stringp (documentation-property
                                'emacs-as-harness-view-session-id 'variable-documentation))
                      (local-variable-if-set-p 'emacs-as-harness-view-session-id)
                      (default-value 'emacs-as-harness-view-session-id))
                "a documented variable, local to each Buffer, and nil unless set"))

; UI-70: The notice that a Conversation has its answer, or gets none, its words and cases 1 and 2
; UC-110: Get the model's answer in a Conversation, Main success scenario step 4 and Extensions 1a and 4b
(deftest raw-api-start-gives-no-notice-where-the-view-is-selected ()
  (dolist (case '((1 "Inspection complete" #o644 "Answered: Inspect this project (%s)" answered)
                  (2 "HTTP 500" #o644 "No answer: Inspect this project (HTTP 500)" failed)
                  (1 "Inspection complete" #o444 "Not written: Inspect this project (%s)"
                     unwritten)))
    (dolist (where '(selected not-selected another minibuffer))
      (pcase-let ((`(,end ,given ,modes ,notice ,type) case))
        (start-test--call-with-conversation
         #o644
         (lambda (conversation request events)
           (let* ((transcript (emacs-as-harness--conversation-transcript conversation))
                  (view (generate-new-buffer " *start-view*"))
                  (other (generate-new-buffer " *start-other*"))
                  (answer (lambda ()
                            (apply (nth end request) given (and (= end 1) '(nil))))))
             (unwind-protect
                 ; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
                 (cl-letf (((symbol-function 'pos-visible-in-window-p)
                            (lambda (&rest _) t)))
                  (save-window-excursion
                   (delete-other-windows)
                   (switch-to-buffer view)
                   (setq-local emacs-as-harness-view-session-id
                               (if (eq where 'another)
                                   "ses_another"
                                 (emacs-as-harness--conversation-session-id conversation)))
                   (when (eq where 'not-selected)
                     (select-window (split-window))
                     (switch-to-buffer other))
                   (set-file-modes transcript modes)
                   ; UI-70: The notice that a Conversation has its answer, or gets none, its words
                   (assert-equal
                    (append (unless (eq where 'selected) (list (format notice transcript)))
                            '("unnamed function failed: This function fails"))
                    (remove "" (start-test--messages
                                (if (eq where 'minibuffer)
                                    (lambda ()
                                      (minibuffer-with-setup-hook answer
                                        (ert-simulate-keys (kbd "RET") (read-from-minibuffer "A: "))))
                                  answer)))
                    (format "%s, with the user at %s" type where))
                   ; UI-70: The notice that a Conversation has its answer, or gets none, its words
                   (assert-equal type (car (car (last (funcall events))))
                                 (format "%s is told, with the user at %s" type where))))
               (kill-buffer view)
               (kill-buffer other)))))))))

; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
; IO-153: What an Extension can do with a Conversation, Each field: end
(deftest raw-api-start-has-a-variable-for-where-the-newest-text-ends ()
  ; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
  ; IO-153: What an Extension can do with a Conversation, Each field: end
  (assert-equal '(t t nil)
                (list (stringp (documentation-property
                                'emacs-as-harness-view-end 'variable-documentation))
                      (local-variable-if-set-p 'emacs-as-harness-view-end)
                      (default-value 'emacs-as-harness-view-end))
                "a documented variable, local to each Buffer, and nil unless set"))

; UI-70: The notice that a Conversation has its answer, or gets none, its words and cases 1 and 2
; IO-153: What an Extension can do with a Conversation, Each field: view and end
(deftest raw-api-start-gives-notice-where-the-view-s-end-is-out-of-sight ()
  (dolist (case '((1 "Inspection complete" #o644 "Answered: Inspect this project (%s)")
                  (2 "HTTP 500" #o644 "No answer: Inspect this project (HTTP 500)")
                  (1 "Inspection complete" #o444 "Not written: Inspect this project (%s)")))
    (dolist (end-seen '(t nil))
      (dolist (kind '(unset integer marker))
        (pcase-let ((`(,end ,given ,modes ,notice) case))
          (start-test--call-with-conversation
           #o644
           (lambda (conversation request _)
             (let ((transcript (emacs-as-harness--conversation-transcript conversation))
                   (view (generate-new-buffer " *start-view*"))
                   (asked nil))
               (unwind-protect
                   (save-window-excursion
                     (delete-other-windows)
                     (switch-to-buffer view)
                     (insert "newest\nbelow\n")
                     (goto-char (point-min))
                     (setq-local emacs-as-harness-view-session-id
                                 (emacs-as-harness--conversation-session-id conversation)
                                 emacs-as-harness-view-end
                                 (pcase kind ('integer 7) ('marker (copy-marker 7))))
                     (set-file-modes transcript modes)
                     (cl-letf (((symbol-function 'pos-visible-in-window-p)
                                (lambda (&optional position window &rest _)
                                  (push (list position (eq window (selected-window)))
                                        asked)
                                  end-seen)))
                       (let ((messages (start-test--messages
                                        (lambda ()
                                          (apply (nth end request) given
                                                 (and (= end 1) '(nil))))))
                             (where (format "%S, the end %s, seen: %S"
                                            notice kind end-seen)))
                         ; UI-70: The notice that a Conversation has its answer, or gets none, its words
                         (assert-equal
                          (cons "unnamed function failed: This function fails"
                                (unless end-seen (list (format notice transcript))))
                          (reverse (remove "" messages))
                          where)
                         ; IO-153: What an Extension can do with a Conversation, Each field: end
                         (assert-equal
                          (list (list (pcase kind
                                        ('unset (point-max))
                                        ('integer 7)
                                        ('marker emacs-as-harness-view-end))
                                      t))
                          (nreverse asked)
                          where))))
                 (kill-buffer view))))))))))

; UI-70: The notice that a Conversation has its answer, or gets none, case 1
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
(deftest raw-api-start-makes-the-notice-before-the-functions-run ()
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request _)
     (let ((emacs-as-harness-event-functions
            (list (lambda (event)
                    (when (eq (plist-get event :type) 'failed)
                      (setf (emacs-as-harness--conversation-reason conversation)
                            "later"))))))
       ; UI-70: The notice that a Conversation has its answer, or gets none, case 1
       (assert-equal '("No answer: Inspect this project (HTTP 500)")
                     (remove "" (start-test--messages
                                 (lambda () (funcall (nth 2 request) "HTTP 500"))))
                     "a function that changes the reason changes no notice")))))

; UI-157: The reply where a function that follows events fails
; UI-70: The notice that a Conversation has its answer, or gets none, its words
(deftest raw-api-start-holds-back-no-other-conversation-s-notice ()
  (cl-flet ((of (session-id)
              (make-emacs-as-harness--conversation
               :session-id session-id
               :transcript (format "/sessions/%s.org" session-id)
               :status 'waiting
               :messages '(((role . "user") (content . "hello"))))))
    (let* ((b (of "ses_b"))
           (told nil)
           (while-waiting nil)
           (emacs-as-harness-event-functions
            (list (lambda (event)
                    (when (equal (plist-get event :session-id) "ses_a")
                      (emacs-as-harness--tell b 'answered)
                      (setq while-waiting told))))))
      (cl-letf (((symbol-function 'emacs-as-harness--say)
                 (lambda (text) (push text told))))
        (emacs-as-harness--tell (of "ses_a") 'answered))
      ; UI-70: The notice that a Conversation has its answer, or gets none, its words
      (assert-equal '("Answered: hello (/sessions/ses_b.org)") while-waiting
                    "B's notice comes while the function called for A has not returned"))))

; UI-70: The notice that a Conversation has its answer, or gets none, its words
; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
(deftest raw-api-start-runs-no-timer-as-it-tells-of-an-answer ()
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request _)
     (let ((view (generate-new-buffer " *start-view*"))
           (timer nil))
       (unwind-protect
           (save-window-excursion
             (delete-other-windows)
             (select-window (split-window))
             (switch-to-buffer view)
             (setq-local emacs-as-harness-view-session-id
                         (emacs-as-harness--conversation-session-id conversation))
             ; A text that grows, in an ordinary Emacs Buffer, Redisplay runs the timers that are due, in batch too
             (let ((window (selected-window)))
               (setq timer (run-at-time 0 nil (lambda () (delete-window window)))))
             (let ((messages (start-test--messages
                              (lambda () (funcall (nth 1 request) "Done" nil)))))
               ; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
               (assert-equal 'waiting (emacs-as-harness--conversation-status conversation)
                             "the Conversation waits for the user")
               ; UI-70: The notice that a Conversation has its answer, or gets none, its words
               (assert-equal
                (list (format "Answered: Inspect this project (%s)"
                              (emacs-as-harness--conversation-transcript conversation))
                      "unnamed function failed: This function fails")
                (remove "" messages)
                "the notice is that of the answer")))
         (when timer (cancel-timer timer))
         (kill-buffer view))))))

; UI-70: The notice that a Conversation has its answer, or gets none, case 1
; UI-156: The reply where the model provider gives no answer, case 2
(deftest raw-api-start-gives-notice-with-the-provider-message ()
  (with-mock-fs '(("/project/" . nil) ("/sessions/" . nil))
    (assert-equal
     '("No answer: Inspect this project (HTTP 400: This model does not support tools.)")
     (start-test--messages
      (lambda ()
        (start-test--invoke
         "/mock:/project/" "Inspect this project"
         (start-test--status-response
          "400 Bad Request"
          "{\"error\":{\"message\":\"This model does not support tools.\"}}"))))
     "the notice gives the provider's message")))

; UI-70: The notice that a Conversation has its answer, or gets none, the first message
; UI-176: The reply once a Conversation is stopped
(deftest raw-api-start-notice-has-first-line-of-first-message ()
  (let ((forty (make-string 40 ?é))
        (process-environment (cons "HOME=/home/someone" process-environment))
        (abbreviated-home-dir nil))
    (dolist (case `(("Raise it by 50%s\nand say why" . "Raise it by 50%s")
                    (" \n\n  Inspect this project" . "Inspect this project")
                    (,forty . ,forty)
                    (,(concat forty "é") . ,(concat forty "…"))))
      (assert-equal (list (concat "Answered: " (cdr case) " (~/ses_123.org)"))
                    (start-test--messages
                     (lambda ()
                       (emacs-as-harness--tell
                        (make-emacs-as-harness--conversation
                         :session-id "ses_123"
                         :transcript "/home/someone/ses_123.org"
                         :messages `(((role . "system") (content . "Rules"))
                                     ((role . "user") (content . ,(car case)))
                                     ((role . "assistant") (content . "Done"))
                                     ((role . "user") (content . "Go on"))))
                        'answered))))
      (assert-equal (list (concat "Stopped: " (cdr case)))
                    (start-test--messages
                     (lambda ()
                       (emacs-as-harness--stop
                        (make-emacs-as-harness--conversation
                         :transcript "/home/someone/ses_123.org"
                         :messages `(((role . "user") (content . ,(car case))))))))
                    "the reply has the first message as the notice does"))))

; UC-110: Get the model's answer in a Conversation, Extension 1c
; DD-25: Conversation status, asking, running, and failed
; UI-70: The notice that a Conversation has its answer, or gets none, case 1
(deftest raw-api-start-keeps-message-where-user-does-not-agree ()
  (dolist (case '((t running nil)
                  (nil failed ("No answer: Inspect this project (you did not agree to use api.example.com)"))))
    (let* ((root (file-name-as-directory (make-temp-file "start-agree-" t)))
           (process-environment (cons (concat "HOME=" root) process-environment))
           (emacs-as-harness-session-root root)
           (emacs-as-harness-provider-endpoint "https://api.example.com/v1")
           (emacs-as-harness-model "test-model")
           (emacs-as-harness--conversations nil)
           (emacs-as-harness--context-lengths nil)
           (conversation (lambda () (cdar emacs-as-harness--conversations)))
           (asked nil))
      (unwind-protect
          (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Inspect this project"))
                    ((symbol-function 'emacs-as-harness--http-request) #'ignore)
                    ((symbol-function 'yes-or-no-p)
                     (lambda (_)
                       (setq asked (list (emacs-as-harness--conversation-status
                                          (funcall conversation))
                                         (start-test--roles (funcall conversation))))
                       (car case))))
            (assert-equal (nth 2 case)
                          (start-test--messages
                           (lambda () (emacs-as-harness--start-conversation root))))
            (assert-equal '(asking ("user")) asked)
            (assert-equal (nth 1 case)
                          (emacs-as-harness--conversation-status (funcall conversation)))
            (assert-equal '("user") (start-test--roles (funcall conversation))
                          "the message is in the transcript"))
        (delete-directory root t)))))

; UC-110: Get the model's answer in a Conversation, Extension 1c
; UI-70: The notice that a Conversation has its answer, or gets none, case 1
; UI-156: The reply where the model provider gives no answer, case 5
(deftest raw-api-start-names-a-listed-provider-where-user-does-not-agree ()
  (let* ((root (file-name-as-directory (make-temp-file "start-listed-" t)))
         (process-environment (cons (concat "HOME=" root) process-environment))
         (conversation (make-emacs-as-harness--conversation
                        :session-id "ses_1" :transcript (concat root "ses_1.org")
                        :provider '("work" :endpoint "https://api.example.com/v1"
                                    :model "example-model")
                        :messages '(((role . "user") (content . "Inspect this project")))
                        :status 'running :run (list nil 0))))
    (unwind-protect
        (cl-letf (((symbol-function 'emacs-as-harness--http-request)
                   (lambda (&rest _) (error "Nothing is to be sent")))
                  ((symbol-function 'yes-or-no-p) #'ignore))
          (assert-equal '("No answer: Inspect this project (you did not agree to use work)")
                        (start-test--messages
                         (lambda () (emacs-as-harness--agent-loop conversation))))
          (assert-equal 'failed (emacs-as-harness--conversation-status conversation)))
      (delete-directory root t))))

; UC-110: Get the model's answer in a Conversation, Extension 1b
; DD-25: Conversation status
(deftest raw-api-start-keeps-a-function-to-the-run-it-was-given-in ()
  (assert-equal t (fboundp 'emacs-as-harness--while-running)
                "a function can be kept to a run")
  (let* ((conversation (make-emacs-as-harness--conversation :run (list nil)))
         (calls nil)
         (kept (emacs-as-harness--while-running
                conversation
                (lambda (&rest arguments) (push arguments calls) 'given))))
    (assert-equal 'given (funcall kept 1 2) "in the run it gives what the function gives")
    (setf (emacs-as-harness--conversation-run conversation) (list nil))
    (assert-equal nil (funcall kept 3) "in a later run it gives nothing")
    (setf (emacs-as-harness--conversation-run conversation) nil)
    (assert-equal nil (funcall kept 4) "without a run it gives nothing")
    (assert-equal '((1 2)) calls "the function is called in its run only")))

; UC-110: Get the model's answer in a Conversation, Extension 1b
; DD-25: Conversation status
(deftest raw-api-start-takes-nothing-given-for-another-run ()
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request events)
     (setf (emacs-as-harness--conversation-run conversation) (list nil))
     (funcall (nth 1 request) "Inspection complete" nil)
     (funcall (nth 2 request) "HTTP 500")
     (funcall (nth 3 request) 'asking)
     (assert-equal '((started running)) (funcall events) "nothing is told")
     (assert-equal 'running (emacs-as-harness--conversation-status conversation)
                   "the status is as it was")
     (assert-equal '("user") (start-test--roles conversation)
                   "the transcript is as it was"))))

; UC-110: Get the model's answer in a Conversation, Extension 1b
; DD-25: Conversation status, waiting
; IO-133: The events an Extension can follow, Each field: type
; UI-176: The reply once a Conversation is stopped
(deftest raw-api-start-uses-nothing-that-arrives-once-stopped ()
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request events)
     (assert-equal t (fboundp 'emacs-as-harness--stop) "a Conversation can be stopped")
     (assert-equal '("Stopped: Inspect this project"
                     "unnamed function failed: This function fails")
                   (start-test--messages
                    (lambda () (emacs-as-harness--stop conversation)))
                   "the reply is given, then the event is told")
     (assert-equal 'waiting (emacs-as-harness--conversation-status conversation))
     (let ((told '((started running) (dropped waiting) (stopped waiting)))
           (messages (emacs-as-harness--conversation-messages conversation))
           (transcript (start-test--file-string
                        (emacs-as-harness--conversation-transcript conversation))))
       (assert-equal told (funcall events) "the request is dropped, and the stop told once")
       (assert-equal nil
                     (start-test--messages
                      (lambda ()
                        (funcall (nth 1 request) "Inspection complete" nil)
                        (funcall (nth 2 request) "HTTP 500")
                        (funcall (nth 3 request) 'running)))
                     "the echo area is as it was")
       (assert-equal told (funcall events) "nothing more is told")
       (assert-equal 'waiting (emacs-as-harness--conversation-status conversation))
       (assert-equal messages (emacs-as-harness--conversation-messages conversation))
       (assert-equal transcript
                     (start-test--file-string
                      (emacs-as-harness--conversation-transcript conversation)))))))

(defun start-test--stop-before-sending (moment answer)
  "Start a Conversation with a provider on another machine, stop it at MOMENT,
where the user answers ANSWER when asked, and give what was sent, what was told
in the echo area, and the status."
  (let* ((root (file-name-as-directory (make-temp-file "start-stop-" t)))
         (process-environment (cons (concat "HOME=" root) process-environment))
         (emacs-as-harness-session-root root)
         (emacs-as-harness-provider-endpoint "https://api.example.com/v1")
         (emacs-as-harness-model "test-model")
         (emacs-as-harness--conversations nil)
         (emacs-as-harness--context-lengths nil)
         (stop (lambda () (emacs-as-harness--stop (cdar emacs-as-harness--conversations))))
         (emacs-as-harness-event-functions
          (and (eq moment 'started)
               (list (lambda (event)
                       (when (eq (plist-get event :type) 'started)
                         (funcall stop))))))
         (sent 0)
         (told nil))
    (unwind-protect
        (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Inspect this project"))
                  ((symbol-function 'emacs-as-harness--http-request)
                   (lambda (&rest _) (setq sent (1+ sent)) #'ignore))
                  ((symbol-function 'yes-or-no-p)
                   (lambda (_)
                     (when (eq moment 'asked)
                       (funcall stop))
                     answer)))
          (setq told (start-test--messages
                      (lambda () (emacs-as-harness--start-conversation root))))
          (list sent told (emacs-as-harness--conversation-status
                           (cdar emacs-as-harness--conversations))))
      (delete-directory root t))))

; UC-110: Get the model's answer in a Conversation, Extensions 1b and 1c
; BR-51: Nothing goes to another machine without the user's agreement, Rule
; DD-25: Conversation status, asking and waiting
(deftest raw-api-start-sends-nothing-once-stopped ()
  (dolist (case '((asked t) (asked nil) (started t)))
    (assert-equal '(0 ("Stopped: Inspect this project") waiting)
                  (apply #'start-test--stop-before-sending case)
                  (format "nothing is sent, and the Conversation waits: %S" case))))

(defun start-test--noting (note)
  "A function that follows events, and calls NOTE with the type of each and the
status read then."
  (lambda (event)
    (funcall note (plist-get event :type)
             (plist-get (emacs-as-harness-conversation (plist-get event :session-id))
                        :status))))

(defun start-test--follow-to-another-machine (answer &optional stop-at)
  "Start a Conversation with a provider on another machine, where the user
answers ANSWER when asked, and stop it at the event status that comes at the
status STOP-AT. Give whether the user was asked, what was sent, each event with
the status read at it, and the status after."
  (let* ((root (file-name-as-directory (make-temp-file "start-status-" t)))
         (process-environment (cons (concat "HOME=" root) process-environment))
         (emacs-as-harness-session-root root)
         (emacs-as-harness-provider-endpoint "https://api.example.com/v1")
         (emacs-as-harness-model "test-model")
         (emacs-as-harness--conversations nil)
         (emacs-as-harness--context-lengths nil)
         (asked nil)
         (sent 0)
         (events nil)
         (emacs-as-harness-event-functions
          (list (start-test--noting
                 (lambda (type status)
                   (push (list type status) events)
                   (when (and (eq type 'status) (eq status stop-at))
                     (emacs-as-harness--stop
                      (cdar emacs-as-harness--conversations))))))))
    (unwind-protect
        (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Inspect this project"))
                  ((symbol-function 'emacs-as-harness--http-request)
                   (lambda (&rest _) (setq sent (1+ sent)) #'ignore))
                  ((symbol-function 'yes-or-no-p)
                   (lambda (_) (setq asked t) answer)))
          (start-test--messages
           (lambda () (emacs-as-harness--start-conversation root)))
          (list asked sent (reverse events)
                (emacs-as-harness--conversation-status
                 (cdar emacs-as-harness--conversations))))
      (delete-directory root t))))

; IO-133: The events an Extension can follow, Each field: type, and the paragraph on the writer
; DD-25: Conversation status, asking and running
(deftest raw-api-start-tells-the-status-around-the-question-before-another-machine ()
  ; IO-133: The events an Extension can follow, Each field: type
  ; IO-118: OpenAI-style raw API list of models, the paragraph on when it is sent: two requests
  (assert-equal '(t 2 ((started running) (status asking) (status running)) running)
                (start-test--follow-to-another-machine t)
                "asking, then running where the user agrees")
  ; IO-133: The events an Extension can follow, Each field: type
  (assert-equal '(t 0 ((started running) (status asking) (failed failed)) failed)
                (start-test--follow-to-another-machine nil)
                "asking, then failed, which its own type tells"))

; UC-110: Get the model's answer in a Conversation, Extension 1b
; IO-133: The events an Extension can follow, Each field: type
(deftest raw-api-start-goes-no-further-once-stopped-at-the-status ()
  ; UC-110: Get the model's answer in a Conversation, Extension 1b
  (assert-equal '(nil 0 ((started running) (status asking) (stopped waiting)) waiting)
                (start-test--follow-to-another-machine t 'asking)
                "stopped at asking, the user is asked nothing and nothing is sent")
  ; UC-110: Get the model's answer in a Conversation, Extension 1b
  (assert-equal '(t 0 ((started running) (status asking) (status running)
                       (stopped waiting))
                    waiting)
                (start-test--follow-to-another-machine t 'running)
                "stopped at running, nothing is sent"))

; IO-133: The events an Extension can follow, Each field: type
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule and Example 4
(deftest raw-api-start-tells-the-status-around-a-key-functions-question ()
  (let* ((root (file-name-as-directory (make-temp-file "start-status-key-" t)))
         (emacs-as-harness-session-root root)
         (emacs-as-harness-provider-endpoint "http://127.0.0.1:9/v1")
         (emacs-as-harness--conversations nil)
         (emacs-as-harness--context-lengths nil)
         (events nil)
         (emacs-as-harness-event-functions
          (list (start-test--noting
                 (lambda (type status) (push (list type status) events))))))
    (unwind-protect
        (cl-letf (((symbol-function 'emacs-as-harness--http-request)
                   (lambda (&rest _) #'ignore)))
          (start-test--call-with-key-function
           (lambda () (read-passwd "Passphrase: "))
           (lambda ()
             (ert-simulate-keys "Inspect this project\rsk-made-up\r"
               (emacs-as-harness--start-conversation root))))
          ; IO-133: The events an Extension can follow, Each field: type
          (assert-equal '((started running) (status asking) (status running))
                        (reverse events)
                        "asking while the question is open, then running"))
      (delete-directory root t))))

; IO-133: The events an Extension can follow, Each field: type
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule and Example 5
(deftest raw-api-start-tells-the-status-around-a-tools-question ()
  (let* ((events nil)
         (start-test--follower
          (start-test--noting
           (lambda (type status) (push (list type status) events)))))
    (start-test--ask-in-a-tool "a\r" nil)
    ; IO-133: The events an Extension can follow, Each field: type
    (assert-equal '((started running) (tool-requested running) (status asking)
                    (status running) (tool-returned running))
                  (reverse events)
                  "asking while the question is open, then running")))

; IO-133: The events an Extension can follow, Each field: type
(deftest raw-api-start-tells-no-status-where-it-asks-nothing ()
  (let* ((events nil)
         (start-test--follower
          (start-test--noting
           (lambda (type status) (push (list type status) events)))))
    (start-test--call-after-turns
     (list (start-test--response nil '("call_1" "now"))
           (start-test--response "I looked"))
     (lambda (&rest _)
       ; IO-133: The events an Extension can follow, Each field: type
       (assert-equal '((started running) (tool-requested running)
                       (tool-returned running) (answered waiting))
                     (reverse events)
                     "no status is told from the start to the answer")))))

(defun start-test--stop-command (statuses answer)
  "Run the command that stops a Conversation over Conversations of STATUSES,
newest first, `ses_1' the oldest, all with the same first message. ANSWER is
called with the Conversations by session_id and gives what the user enters.
Give what was asked, what was told in the echo area, and the statuses after."
  (let* ((number (length statuses))
         (emacs-as-harness--conversations
          (cl-loop for status in statuses
                   for id = (format "ses_%d" number)
                   do (setq number (1- number))
                   collect (cons id (make-emacs-as-harness--conversation
                                     :session-id id :transcript "/p/t.org" :status status
                                     :messages '(((role . "user")
                                                  (content . "Inspect this project")))))))
         (asked nil)
         (told nil))
    (cl-letf (((symbol-function 'completing-read)
               (lambda (prompt names &optional predicate require-match &rest _)
                 (let ((metadata (completion-metadata "" names predicate)))
                   (setq asked
                         (list prompt
                               (all-completions "" names predicate)
                               (completion-metadata-get metadata 'display-sort-function)
                               (completion-metadata-get metadata 'cycle-sort-function)
                               require-match
                               enable-recursive-minibuffers)))
                 (funcall answer emacs-as-harness--conversations))))
      (setq told (start-test--messages
                  (lambda ()
                    (condition-case nil
                        (call-interactively 'emacs-as-harness-stop-conversation)
                      (quit nil))))))
    (list asked told
          (mapcar (lambda (entry) (emacs-as-harness--conversation-status (cdr entry)))
                  emacs-as-harness--conversations))))

; UI-177: The command that stops a Conversation
; UI-176: The reply once a Conversation is stopped, case 1
; DD-25: Conversation status, running and asking
(deftest raw-api-start-stops-the-one-running-conversation ()
  (assert-equal t (commandp 'emacs-as-harness-stop-conversation)
                "there is a command that stops a Conversation")
  (let ((answer (lambda (_) (error "The user is asked which"))))
    (dolist (statuses '(nil (waiting failed)))
      (assert-equal (list nil '("No Conversation is running.") statuses)
                    (start-test--stop-command statuses answer)
                    (format "where none runs, it says so: %S" statuses)))
    (dolist (status '(running asking))
      (assert-equal '(nil ("Stopped: Inspect this project") (waiting waiting failed))
                    (start-test--stop-command (list 'waiting status 'failed) answer)
                    (format "the one that runs is stopped: %s" status)))))

; UI-50: The words that ask which Conversation to stop
; UI-177: The command that stops a Conversation
; ADR-5: Send provider requests asynchronously, Consequences
(deftest raw-api-start-asks-which-conversation-to-stop ()
  (assert-equal t (commandp 'emacs-as-harness-stop-conversation)
                "there is a command that stops a Conversation")
  (let ((asked '("Stop which Conversation? "
                 ("Inspect this project (ses_3)" "Inspect this project (ses_1)")
                 identity identity t t)))
    (assert-equal (list asked '("Stopped: Inspect this project") '(running waiting waiting))
                  (start-test--stop-command
                   '(running waiting asking)
                   (lambda (_) "Inspect this project (ses_1)"))
                  "it asks over the running ones, newest first, and stops the chosen one")
    (assert-equal (list asked nil '(running waiting asking))
                  (start-test--stop-command '(running waiting asking) (lambda (_) ""))
                  "nothing typed stops none")
    (assert-equal (list asked nil '(running waiting asking))
                  (start-test--stop-command '(running waiting asking)
                                            (lambda (_) (signal 'quit nil)))
                  "quitting stops none")
    (assert-equal (list asked nil '(running waiting failed))
                  (start-test--stop-command
                   '(running waiting asking)
                   (lambda (conversations)
                     (setf (emacs-as-harness--conversation-status
                            (cdr (assoc "ses_1" conversations)))
                           'failed)
                     "Inspect this project (ses_1)"))
                  "where the chosen one has ended, none is stopped")
    (assert-equal (list asked '("No Conversation is running.") '(failed waiting failed))
                  (start-test--stop-command
                   '(running waiting asking)
                   (lambda (conversations)
                     (dolist (entry conversations)
                       (unless (eq (emacs-as-harness--conversation-status (cdr entry)) 'waiting)
                         (setf (emacs-as-harness--conversation-status (cdr entry)) 'failed)))
                     "Inspect this project (ses_1)"))
                  "where none runs any more, it says so")))

; IO-153: What an Extension can do with a Conversation, Format, stop, and the paragraph after the fields
; UI-176: The reply once a Conversation is stopped, its words
; UC-110: Get the model's answer in a Conversation, Extension 1b
; DD-25: Conversation status, running and asking
(deftest raw-api-start-stops-the-conversation-that-is-named ()
  (dolist (status '(running asking))
    (let* ((dropped nil)
           (given nil)
           (made (lambda (id status)
                   (cons id (make-emacs-as-harness--conversation
                             :session-id id :transcript "/p/t.org" :status status
                             :run (list (lambda () (push id dropped)) 0)
                             :messages '(((role . "user")
                                          (content . "Inspect this project")))))))
           (emacs-as-harness--conversations (list (funcall made "ses_3" 'waiting)
                                                  (funcall made "ses_2" 'running)
                                                  (funcall made "ses_1" status)))
           (told (start-test--messages
                  (lambda ()
                    (setq given
                          (mapcar (lambda (id)
                                    (condition-case failure
                                        (emacs-as-harness-stop-conversation id)
                                      (wrong-number-of-arguments (car failure))))
                                  '("ses_1" "ses_3" "ses_none")))))))
      ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
      (assert-equal '(t nil nil) given
                    (format "t where it stopped one, nil where none runs or is open: %s" status))
      ; UC-110: Get the model's answer in a Conversation, Extension 1b
      (assert-equal '(("ses_1") (waiting running waiting))
                    (list dropped
                          (mapcar (lambda (entry)
                                    (emacs-as-harness--conversation-status (cdr entry)))
                                  emacs-as-harness--conversations))
                    (format "the named one's request is dropped, and the other goes on: %s" status))
      ; UI-176: The reply once a Conversation is stopped, its words
      (assert-equal '("Stopped: Inspect this project") told
                    (format "the user reads it once, of the one stopped: %s" status)))))

; IO-153: What an Extension can do with a Conversation, Format, stop, and the paragraph after the fields
(deftest raw-api-start-says-nothing-where-no-conversation-named-runs ()
  (let* ((given nil)
         (emacs-as-harness--conversations
          (list (cons "ses_1" (make-emacs-as-harness--conversation
                               :session-id "ses_1" :transcript "/p/t.org"
                               :status 'waiting))))
         (told (start-test--messages
                (lambda ()
                  (setq given (mapcar #'emacs-as-harness-stop-conversation
                                      '("ses_1" "ses_none")))))))
    ; IO-153: What an Extension can do with a Conversation, Format, stop
    (assert-equal '((nil nil) nil) (list given told)
                  "nil for one that waits and one that is not open, and nothing is said")))

; UI-177: The command that stops a Conversation
; UI-176: The reply once a Conversation is stopped, its words and case 2
; IO-153: What an Extension can do with a Conversation, Each field: at
(deftest raw-api-start-stops-the-conversation-the-user-is-at ()
  (let ((answer (lambda (_) "")))
    (dolist (where (list (cons "a view"
                               (lambda ()
                                 (setq-local emacs-as-harness-view-session-id "ses_1")))
                         (cons "a Buffer with such a function"
                               (lambda ()
                                 (setq-local emacs-as-harness-session-id-at-point-function
                                             (lambda () "ses_1"))))))
      (with-temp-buffer
        (funcall (cdr where))
        ; UI-177: The command that stops a Conversation
        (assert-equal '(nil ("Stopped: Inspect this project") (running waiting))
                      (start-test--stop-command '(running running) answer)
                      (format "%s: its Conversation is stopped, and nothing is asked" (car where)))
        ; UI-176: The reply once a Conversation is stopped, case 2
        (assert-equal '(nil ("This Conversation is not running.") (running waiting))
                      (start-test--stop-command '(running waiting) answer)
                      (format "%s: its Conversation waits, and the other goes on" (car where)))))
    ; UI-176: The reply once a Conversation is stopped, case 3
    ; IO-153: What an Extension can do with a Conversation, Each field: at
    (dolist (statuses '((running running) (waiting waiting)))
      (with-temp-buffer
        (setq-local emacs-as-harness-session-id-at-point-function #'ignore)
        ; UI-176: The reply once a Conversation is stopped, case 3
        (assert-equal (list nil '("There is no Conversation here.") statuses)
                      (start-test--stop-command statuses answer)
                      (format "on no Conversation's line, with %s: nothing is stopped or asked"
                              statuses))))))

; BR-83: The default provider answers unless the user chooses another, Rule and Example 4
(deftest raw-api-start-keeps-the-provider-it-started-with ()
  (assert-equal t (fboundp 'emacs-as-harness--agent-loop) "the loop has a function of its own")
  (let* ((root (file-name-as-directory (make-temp-file "start-keep-" t)))
         (emacs-as-harness-session-root root)
         (emacs-as-harness-provider-endpoint "http://127.0.0.1:1/v1")
         (emacs-as-harness-model "first-model")
         (emacs-as-harness--conversations nil)
         (emacs-as-harness--context-lengths nil)
         (sent nil))
    (unwind-protect
        (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Inspect this project"))
                  ((symbol-function 'emacs-as-harness--http-request)
                   (lambda (endpoint path body &rest _)
                     (push (list endpoint path
                                 (and body (cdr (assq 'model (start-test--json-from-string body)))))
                           sent)
                     #'ignore)))
          (emacs-as-harness--start-conversation root)
          (let ((conversation (cdar emacs-as-harness--conversations)))
            (assert-equal root (emacs-as-harness--conversation-root conversation)
                          "the Project's root is kept")
            (setq emacs-as-harness-provider-endpoint "http://127.0.0.1:2/v1"
                  emacs-as-harness-model "second-model")
            (assert-equal '(nil :endpoint "http://127.0.0.1:1/v1" :model "first-model")
                          (emacs-as-harness--conversation-provider conversation)
                          "the provider it started with is kept")
            (emacs-as-harness--agent-loop conversation)
            ; IO-118: OpenAI-style raw API list of models, the paragraph on when it is sent
            (assert-equal '(("http://127.0.0.1:1/v1" "/chat/completions" "first-model")
                            ("http://127.0.0.1:1/v1" "/models" nil)
                            ("http://127.0.0.1:1/v1" "/chat/completions" "first-model"))
                          (reverse sent)
                          "every request goes where the first did, for its model")))
      (delete-directory root t))))

(defun start-test--response (content &rest calls)
  "A response with CONTENT, and a Tool call for each of CALLS, an id, an operation,
and the arguments where there are any."
  (let ((message `((role . "assistant") (content . ,(or content :null)))))
    (when calls
      (let ((tool-calls (mapcar (lambda (call)
                                  `((id . ,(car call))
                                    (type . "function")
                                    (function (name . ,(cadr call))
                                              (arguments . ,(or (nth 2 call) "{}")))))
                                calls)))
        (setq message (append message (list (cons 'tool_calls (vconcat tool-calls)))))))
    (decode-coding-string
     (json-serialize `((id . "chatcmpl-test") (choices . [((message . ,message))])))
     'utf-8)))

(defvar start-test--description "Now"
  "Description of its Tool `now'")

(defvar start-test--git nil
  "Whether `start-test--call-after-turns' makes its Project a Git repository")

(defvar start-test--more-tools nil
  "Names of the Tools `start-test--call-after-turns' offers besides its own")

(defvar start-test--agents nil
  "Text of the AGENTS.md `start-test--call-after-turns' writes, or nil for none")

(defun start-test--call-with-turns (provider function)
  "Start a Conversation whose Tools are `now', which gives its result at once,
`later', read_code, and those of `start-test--more-tools'. Once no more is under
way, as where it asks, call FUNCTION with the Project's root, the transcript's
text, the events, each with the status it came at, what the Tools were called
with, and the body of each request.

PROVIDER is called with the root and a function, which it is to call with the
endpoint of the provider it has made, and functions that give for each request
for the list of models whether its connection was not its own, and the bodies of
the requests."
  ; BR-93: The model is told the names of the open Buffers with each message, Rule
  (cl-letf (((symbol-function 'emacs-as-harness--buffers-line) #'ignore))
    (let* ((root (file-name-as-directory (make-temp-file "start-loop-" t)))
           (emacs-as-harness-session-root root)
           (emacs-as-harness-model "test-model")
           (emacs-as-harness--conversations nil)
           (emacs-as-harness--context-lengths nil)
           (emacs-as-harness--tools
            (mapcar (lambda (name) (assoc name emacs-as-harness--tools))
                    (cons "read_code" start-test--more-tools)))
           (emacs-as-harness-enabled-tools
            (append '("now" "later" "read_code") start-test--more-tools))
           (called nil)
           (events nil)
           (emacs-as-harness-event-functions
            (cons (lambda (event)
                    (when (assoc (plist-get event :session-id) emacs-as-harness--conversations)
                      (push (list (plist-get event :type) (plist-get event :operation)
                                  (emacs-as-harness--conversation-status
                                   (cdar emacs-as-harness--conversations)))
                            events)))
                  (and start-test--follower (list start-test--follower)))))
      (unwind-protect
          (progn
            (when start-test--git
              (call-process "git" nil nil nil "-C" root "init" "-q"))
            (when start-test--agents
              (write-region start-test--agents nil (concat root "AGENTS.md")))
            (emacs-as-harness-define-tool "now"
                                          :description start-test--description :effect 'reads
                                          :function (lambda (context _ give)
                                                      (push (list "now" context) called)
                                                      (funcall give '(result "at once"))))
            (emacs-as-harness-define-tool "later"
                                          :description "Later" :effect 'reads
                                          :function (lambda (context _ give)
                                                      (push (list "later" context) called)
                                                      (run-at-time 0.1 nil give '(result "after a while"))))
            (funcall
             provider root
             (lambda (endpoint shared bodies)
               (let* ((emacs-as-harness-provider-endpoint endpoint)
                      (session-id
                       (condition-case nil
                           (doubles-start-conversation root "Inspect this project")
                         (error (caar emacs-as-harness--conversations)))))
                 (start-test--wait-until
                  (lambda ()
                    (or (assq 'answered events) (assq 'failed events)
                        (memq (emacs-as-harness--conversation-status
                               (cdar emacs-as-harness--conversations))
                              '(failed asking))))
                  5 "an answer, a failure, or a question")
                 (start-test--wait)
                 (start-test--wait-for-lists)
                                        ; IO-118: OpenAI-style raw API list of models, the paragraph on when it is sent
                 (let ((lists (funcall shared)))
                   (assert-equal
                    (if (funcall bodies) 1 0) (length lists)
                    "the list is asked once, after the first request, or not at all")
                   (when lists
                                        ; HTTP clients for Emacs, Two connections opened in one go may arrive the other way round
                     (assert-equal nil (car lists)
                                   "by a connection of its own")))
                 (funcall function
                          root
                          (start-test--file-string (concat root session-id ".org"))
                          (reverse events)
                          (mapcar (lambda (call) (cons session-id call)) (reverse called))
                          (funcall bodies))))))
        (delete-directory root t)))))

(defun start-test--call-after-turns (responses function)
  "`start-test--call-with-turns', the provider a double that gives RESPONSES in
turn."
  (start-test--call-with-turns
   (lambda (_ run)
     (doubles-with-provider responses
       (funcall run doubles-address #'doubles-lists #'doubles-requests)))
   function))

; UC-110: Get the model's answer in a Conversation, Main success scenario steps 1 to 4, and Extensions 2a and 3a
; IO-146: OpenAI-style raw API interaction messages, Request mapping and Result, refusal, and error mapping
; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
; IO-133: The events an Extension can follow, the paragraph on the writer
; ADR-4: Run the agent loop in the harness, Decision
(deftest raw-api-start-goes-on-until-the-model-answers ()
  (start-test--call-after-turns
   (list (start-test--response "I look" '("call_1" "gone") '("call_2" "later"))
         (start-test--response nil '("call_3" "now"))
         (start-test--response "I looked"))
   (lambda (root transcript events called bodies)
     (let ((session-id (car (car called)))
           (first (concat "[{\"id\":\"call_1\",\"type\":\"function\",\"function\":{\"name\":\"gone\",\"arguments\":\"{}\"}},"
                          "{\"id\":\"call_2\",\"type\":\"function\",\"function\":{\"name\":\"later\",\"arguments\":\"{}\"}}]"))
           (second "[{\"id\":\"call_3\",\"type\":\"function\",\"function\":{\"name\":\"now\",\"arguments\":\"{}\"}}]"))
       (assert-equal
        '((started nil running)
          (tool-requested "gone" running) (tool-returned "gone" running)
          (tool-requested "later" running) (tool-returned "later" running)
          (tool-requested "now" running) (tool-returned "now" running)
          (answered nil waiting))
        events)
       (assert-equal (list (list session-id "later" (list :session-id session-id :root root))
                           (list session-id "now" (list :session-id session-id :root root)))
                     called
                     "each enabled Tool is called with the Conversation's session_id and root")
       (assert-equal
        (emacs-as-harness-test--transcript
         root "127.0.0.1"
         (concat (emacs-as-harness-test--message "user" "Inspect this project")
                 (emacs-as-harness-test--message "assistant" "I look" :calls first)
                 (emacs-as-harness-test--message "assistant" nil :calls second)
                 (emacs-as-harness-test--message "assistant" "I looked"))
                (mapconcat
                 (lambda (entry)
                   (format "%s:PROPERTIES:\n:tool_call_id: %s\n:message: %s\n:END:\n"
                           (emacs-as-harness-test--kind (cadr entry)) (car entry) (cadr entry)))
                 '(("call_1" "{\"type\":\"request\",\"operation\":\"gone\",\"arguments\":{}}")
                   ("call_1" "{\"type\":\"refusal\",\"operation\":\"gone\",\"reason\":\"operation not declared\"}")
                   ("call_2" "{\"type\":\"request\",\"operation\":\"later\",\"arguments\":{}}")
                   ("call_2" "{\"type\":\"result\",\"operation\":\"later\",\"content\":\"after a while\"}")
                   ("call_3" "{\"type\":\"request\",\"operation\":\"now\",\"arguments\":{}}")
                   ("call_3" "{\"type\":\"result\",\"operation\":\"now\",\"content\":\"at once\"}"))))
        transcript)
       (assert-equal 3 (length bodies) "one request for each response")
       (assert-equal
        (concat "[{\"role\":\"user\",\"content\":\"Inspect this project\"},"
                "{\"role\":\"assistant\",\"content\":\"I look\",\"tool_calls\":" first "},"
                "{\"role\":\"tool\",\"tool_call_id\":\"call_1\",\"content\":"
                "\"{\\\"type\\\":\\\"refusal\\\",\\\"operation\\\":\\\"gone\\\",\\\"reason\\\":\\\"operation not declared\\\"}\"},"
                "{\"role\":\"tool\",\"tool_call_id\":\"call_2\",\"content\":"
                "\"{\\\"type\\\":\\\"result\\\",\\\"operation\\\":\\\"later\\\",\\\"content\\\":\\\"after a while\\\"}\"}]")
        (emacs-as-harness--json (gethash "messages" (json-parse-string (or (nth 1 bodies) "{\"messages\":[]}"))))
        "the second request has the response's message, then what ended each call, in their order")))))

; UC-110: Get the model's answer in a Conversation, Extension 3a
; IO-106: Tool interaction messages, Each field: message, and the paragraph on the writer
(deftest raw-api-start-gives-an-error-for-deeply-nested-arguments ()
  (let ((nested (concat "{\"a\":" (make-string 60 ?\[) (make-string 60 ?\]) "}")))
    (start-test--call-after-turns
     (list (start-test--response nil (list "call_1" "now" nested))
           (start-test--response "I looked"))
     (lambda (_ transcript events _ bodies)
       (assert-equal '(answered nil waiting) (car (last events)) "the Conversation goes on")
       (assert-equal 2 (length bodies) "the model is sent the error")
       (dolist (message '("{\"type\":\"request\",\"operation\":\"now\",\"arguments\":{}}"
                          "{\"type\":\"error\",\"operation\":\"now\",\"message\":\"unknown argument: a\"}"))
         (assert-equal t (and (string-search (concat ":message: " message "\n") transcript) t)
                       message))))))

; BR-53: A model that keeps requesting Tools is stopped, Rule and Example 2
; UC-110: Get the model's answer in a Conversation, Extension 3c
; UI-156: The reply where the model provider gives no answer, case 9
; UI-70: The notice that a Conversation has its answer, or gets none, case 1
; DD-25: Conversation status, failed
(deftest raw-api-start-stops-a-model-at-the-request-limit ()
  (let ((emacs-as-harness-requests-per-message 2)
        (found nil))
    (let ((told (start-test--messages
                 (lambda ()
                   (start-test--call-after-turns
                    (list (start-test--response nil '("call_1" "now") '("call_2" "now"))
                          (start-test--response nil '("call_3" "now") '("call_4" "later"))
                          (start-test--response "I looked"))
                    (lambda (_ transcript events _ bodies)
                      (setq found (list (length bodies)
                                        (mapcar (lambda (event) (list (car event) (nth 2 event)))
                                                (last events 2))
                                        transcript))))))))
      (pcase-let ((`(,sent ,ends ,transcript) found))
        (assert-equal 2 sent "no third request is sent")
        (assert-equal '((tool-returned running) (failed failed)) ends
                      "the failed event is told once, after the last result")
        (dolist (call '("call_3" "call_4"))
          (dolist (type '("request" "result"))
            (assert-equal t
                          (and (string-match-p
                                (format ":tool_call_id: %s\n:message: {\"type\":\"%s\"" call type)
                                transcript)
                               t)
                          (format "the transcript has the %s of %s" type call))))
        (assert-equal '("No answer: Inspect this project (no answer after 2 requests)") told)))))

; BR-53: A model that keeps requesting Tools is stopped, Rule and Example 1
(deftest raw-api-start-gives-the-answer-within-the-request-limit ()
  (let ((emacs-as-harness-requests-per-message 2))
    (start-test--call-after-turns
     (list (start-test--response nil '("call_1" "now"))
           (start-test--response "I looked"))
     (lambda (_ _ events _ bodies)
       (assert-equal 2 (length bodies) "the request at the limit is sent")
       (assert-equal '(answered nil waiting) (car (last events))
                     "the user gets the answer")))))

(defun start-test--wait ()
  "Let what is due run."
  (let ((steps 5))
    (doubles-run-until (lambda () (< (setq steps (1- steps)) 0)) "what is due")))

(defun start-test--wait-until (function seconds what)
  "Wait until FUNCTION gives non-nil, for SECONDS at most of the clock of the
doubles, where it fails after them. WHAT is waited for."
  (doubles-run-until function what seconds))

(defun start-test--use-tools (moment)
  "Answer the first request of a Conversation with two Tool calls. At MOMENT the
Conversation is stopped, or its transcript made read-only: `working', as the first
Tool works, which gives its result after, or `last-working', as the second does;
`tool-requested' or `tool-returned', by
a function that follows that event; `response', before the calls can be written;
`result', before the first result can be, or `last-result', before the second can
be. Give the operations carried out, the
requests sent after the first, the events with `dropped' among them where the
request was, and the entries of the transcript."
  (let ((found nil))
    (start-test--call-with-conversation
     #o644
     (lambda (conversation request events)
       (let* ((transcript (emacs-as-harness--conversation-transcript conversation))
              (read-only (lambda () (set-file-modes transcript #o444)))
              (stop (lambda () (emacs-as-harness--stop conversation)))
              (called nil)
              (sent 0)
              (give nil)
              (emacs-as-harness--tools nil)
              (emacs-as-harness-enabled-tools '("one" "two"))
              (emacs-as-harness-event-functions
               (append emacs-as-harness-event-functions
                       (list (lambda (event)
                               (when (eq (plist-get event :type) moment)
                                 (funcall stop)))))))
         (dolist (name '("one" "two"))
           (emacs-as-harness-define-tool name
             :description "d" :effect 'reads
             :function (lambda (_ _ end)
                         (push name called)
                         (when (or (eq moment 'result)
                                   (and (eq moment 'last-result) (equal name "two")))
                           (funcall read-only))
                         (if (or (eq moment 'working)
                                 (and (eq moment 'last-working) (equal name "two")))
                             (setq give end)
                           (funcall end '(result "text"))))))
         (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                    (lambda (&rest _) (setq sent (1+ sent)) #'ignore)))
           (when (eq moment 'response)
             (funcall read-only))
           (start-test--messages
            (lambda ()
              (funcall (nth 1 request) nil
                       (json-parse-string
                        (concat "[{\"id\":\"call_1\",\"function\":{\"name\":\"one\",\"arguments\":\"{}\"}},"
                                "{\"id\":\"call_2\",\"function\":{\"name\":\"two\",\"arguments\":\"{}\"}}]")))
              (start-test--wait)
              (when (memq moment '(working last-working))
                (funcall stop)
                (funcall give '(result "too late"))
                (start-test--wait)))))
         (set-file-modes transcript #o644)
         (setq found (list (reverse called)
                           sent
                           (mapcar #'car (funcall events))
                           (with-temp-buffer
                             (insert-file-contents transcript)
                             (count-matches "^:END:$")))))))
    found))

; UC-110: Get the model's answer in a Conversation, Extension 1b
(deftest raw-api-start-carries-out-nothing-once-stopped ()
  (assert-equal '(("one") 0 (started tool-requested stopped) 3)
                (start-test--use-tools 'working)
                "a result that comes late is not used, and the finished request is not dropped")
  (assert-equal '(nil 0 (started tool-requested stopped) 3)
                (start-test--use-tools 'tool-requested)
                "nothing is carried out")
  (assert-equal '(("one") 0 (started tool-requested tool-returned stopped) 4)
                (start-test--use-tools 'tool-returned)
                "the call that is left is not carried out"))

; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 4
; UC-110: Get the model's answer in a Conversation, Extension 3b
(deftest raw-api-start-goes-no-further-than-the-transcript ()
  (assert-equal '(nil 0 (started unwritten) 1)
                (start-test--use-tools 'response)
                "no operation is carried out")
  (assert-equal '(("one") 0 (started tool-requested unwritten) 3)
                (start-test--use-tools 'result)
                "no further operation is carried out, and nothing is sent"))

; UC-110: Get the model's answer in a Conversation, Extensions 1b and 3b
(deftest raw-api-start-ends-at-the-request-limit-as-before-it ()
  (let ((emacs-as-harness-requests-per-message 1))
    (assert-equal '(("one" "two") 0 (started tool-requested tool-returned tool-requested stopped) 5)
                  (start-test--use-tools 'last-working)
                  "the Conversation stopped as its last Tool works has no failed event")
    (assert-equal '(("one" "two") 0 (started tool-requested tool-returned tool-requested unwritten) 5)
                  (start-test--use-tools 'last-result)
                  "the last result that cannot be written gives no failed event")))

; UC-110: Get the model's answer in a Conversation, Extension 1b
(deftest raw-api-start-stops-the-request-that-follows-a-tool ()
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request _)
     (let ((dropped nil)
           (emacs-as-harness--tools nil)
           (emacs-as-harness-enabled-tools '("one")))
       (emacs-as-harness-define-tool "one"
         :description "d" :effect 'reads
         :function (lambda (_ _ end) (funcall end '(result "text"))))
       (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                  (lambda (&rest _)
                    (lambda (&optional asked) (unless asked (setq dropped t))))))
         (start-test--messages
          (lambda ()
            (funcall (nth 1 request) nil
                     (json-parse-string "[{\"id\":\"call_1\",\"function\":{\"name\":\"one\",\"arguments\":\"{}\"}}]"))
            (start-test--wait)
            (emacs-as-harness--stop conversation))))
       (assert-equal t dropped "the request under way is dropped")))))

(defun start-test--stop-a-tool (moment how)
  "Carry out a Tool that gives nothing, or a result where MOMENT is `given', and
stop the Conversation: where HOW is `inside', from inside the Tool's function,
else once it is left. Give what is left of it: the events, the timers that are
new, and the requests."
  (let ((found nil))
    (start-test--call-with-conversation
     #o644
     (lambda (conversation request events)
       (let* ((emacs-as-harness--tools nil)
              (emacs-as-harness-enabled-tools '("one"))
              (emacs-as-harness--requests nil)
              (emacs-as-harness--context-lengths nil)
              (stop (lambda () (emacs-as-harness--stop conversation)))
              (timers (copy-sequence timer-list)))
         (emacs-as-harness-define-tool "one"
           :description "d" :effect 'reads
           :function (lambda (_ _ end)
                       (when (eq moment 'given)
                         (funcall end '(result "text")))
                       (when (eq how 'inside)
                         (funcall stop))))
         (start-test--messages
          (lambda ()
            (funcall (nth 1 request) nil
                     (json-parse-string "[{\"id\":\"call_1\",\"function\":{\"name\":\"one\",\"arguments\":\"{}\"}}]"))
            (unless (eq how 'inside)
              (funcall stop))))
         (let ((left (list (seq-difference timer-list timers #'eq) emacs-as-harness--requests)))
           (start-test--wait)
           (setq found (cons (mapcar #'car (funcall events)) left))))))
    found))

; UC-110: Get the model's answer in a Conversation, Extension 1b
; BR-44: A Tool's operation ends once, and in time, Rule
(deftest raw-api-start-drops-a-tools-operation-once-stopped ()
  (dolist (moment '(nothing given))
    (dolist (how '(after inside))
      (assert-equal '((started tool-requested stopped) nil nil)
                    (start-test--stop-a-tool moment how)
                    (format "nothing is given, and no timer is left: %s %s" moment how)))))

; BR-44: A Tool's operation ends once, and in time, Example 2
; UC-110: Get the model's answer in a Conversation, Extension 3a
; IO-133: The events an Extension can follow, Each field: type
(deftest raw-api-start-goes-on-after-a-tool-that-reaches-the-time-limit ()
  (let* ((directory (file-name-as-directory (make-temp-file "start-grep-" t)))
         (grep-program (concat directory "grep"))
         (running (concat directory "running"))
         (emacs-as-harness-provider-seconds 1)
         (timers (copy-sequence timer-list))
         (make (symbol-function 'make-process))
         (processes (process-list))
         (names nil))
    (unwind-protect
        (progn
          (write-region
           (concat "#!/bin/sh\ncase $1 in -E) exit 1;; -sLaF) exec grep \"$@\";; esac\n"
                   "echo $$ >'" running "'\nexec sleep 30\n")
           nil grep-program nil 'silent)
          (set-file-modes grep-program #o700)
          (cl-letf (((symbol-function 'make-process)
                     (lambda (&rest arguments)
                       (let ((process (apply make arguments)))
                         (when (equal (plist-get arguments :name) "grep")
                           (setq names (car (last (plist-get arguments :command)))))
                         process))))
            (start-test--call-after-turns
             (list (start-test--response nil '("call_1" "read_code" "{\"query\":\"in\"}")
                                         '("call_2" "now"))
                   (start-test--response "I looked"))
             (lambda (_ transcript events _ bodies)
               (let ((error (concat "{\"type\":\"error\",\"operation\":\"read_code\","
                                    "\"message\":\"no result in 1 seconds\"}"))
                     (result "{\"type\":\"result\",\"operation\":\"now\",\"content\":\"at once\"}"))
                 (assert-equal t (and (string-search (concat ":message: " error) transcript) t)
                               "the error is in the transcript")
                 (assert-equal (list error result)
                               (cl-loop for message across
                                        (gethash "messages"
                                                 (json-parse-string
                                                  (or (nth 1 bodies) "{\"messages\":[]}")))
                                        when (equal (gethash "role" message) "tool")
                                        collect (gethash "content" message))
                               "the next request is carried out, and the model is sent both"))
               (assert-equal '(answered nil waiting) (car (last events)))
               (start-test--wait)
               (assert-equal t (and names t) "grep ran")
               (assert-equal nil (seq-filter (lambda (process)
                                               (string-prefix-p "grep" (process-name process)))
                                             (seq-difference (process-list) processes))
                             "no process is left")
               (assert-equal nil (file-exists-p names) "the file of names is taken away")
               (assert-equal 1 (length emacs-as-harness-event-functions)
                             "no function that follows events is left"))))
          (assert-equal t (and (member (alist-get 'state (process-attributes
                                                          (string-to-number
                                                           (start-test--file-string running))))
                                       '(nil "Z"))
                               t)
                        "what grep was is ended")
          (assert-equal nil (seq-difference timer-list timers #'eq) "no timer is left"))
      (delete-directory directory t))))

; Emacs Lisp HTTP and JSON interfaces, What tells that a function asks in the minibuffer
(defun start-test--ask-in-a-tool (keys stop)
  "Have the Tool of a Conversation's call ask, KEYS typed at its question, and
where STOP is non-nil, stop the Conversation while it is open. Give the status
while it is open, once it is answered, and at the next request, the events, the timers, functions that
end operations, and whether the hook functions are as before, and how the
transcript ends the call."
  (let ((found nil))
    (start-test--call-with-conversation
     #o644
     (lambda (conversation request events)
       (let* ((emacs-as-harness--tools nil)
              (emacs-as-harness-enabled-tools '("one"))
              (emacs-as-harness--requests nil)
              (emacs-as-harness--context-lengths nil)
              (emacs-as-harness-provider-seconds 1)
              (statuses nil)
              (status (lambda ()
                        (push (emacs-as-harness--conversation-status conversation) statuses)))
              (minibuffer-setup-hook
               (list (lambda ()
                       (when stop
                         (emacs-as-harness--stop conversation))
                       (funcall status))))
              (hooks (list minibuffer-setup-hook minibuffer-exit-hook))
              (timers (copy-sequence timer-list)))
         (emacs-as-harness-define-tool "one"
           :description "d" :effect 'reads
           :function (lambda (_ _ end)
                       (let ((answer (read-from-minibuffer "A: ")))
                         (funcall status)
                         (funcall end (list 'result answer)))))
         (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                    (lambda (&rest _) (funcall status) #'ignore)))
           (start-test--messages
            (lambda ()
              (condition-case nil
                  (ert-simulate-keys keys
                    (funcall (nth 1 request) nil
                             (json-parse-string "[{\"id\":\"call_1\",\"function\":{\"name\":\"one\",\"arguments\":\"{}\"}}]")))
                (quit (push 'quit statuses)))
              (start-test--wait))))
         (setq found
               (list (reverse statuses)
                     (mapcar #'car (funcall events))
                     (remq 'undo-auto--boundary-timer
                           (mapcar #'timer--function (seq-difference timer-list timers #'eq)))
                     emacs-as-harness--requests
                     (equal hooks (list minibuffer-setup-hook minibuffer-exit-hook))
                     (with-temp-buffer
                       (insert-file-contents
                        (emacs-as-harness--conversation-transcript conversation))
                       (and (re-search-forward
                             (concat "\"type\":\"\\(result\\|error\\)\".*"
                                     "\"\\(?:content\\|message\\)\":\"\\([^\"]*\\)\"")
                             nil t)
                            (list (match-string 1) (match-string 2)))))))))
    found))

; DD-25: Conversation status, asking and running
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule and Example 5
(deftest raw-api-start-is-asking-while-a-tools-question-is-open ()
  (assert-equal '((asking running running) (started tool-requested status status tool-returned) nil nil t
                  ("result" "a"))
                (start-test--ask-in-a-tool "a\r" nil)))

; UC-110: Get the model's answer in a Conversation, Extension 1b
; DD-25: Conversation status, waiting
(deftest raw-api-start-leaves-a-tools-question-open-once-stopped ()
  (assert-equal '((waiting waiting) (started tool-requested status stopped) nil nil t nil)
                (start-test--ask-in-a-tool "a\r" t)
                "nothing the answer brings is used")
  (assert-equal '((waiting) (started tool-requested status stopped) nil nil t nil)
                (start-test--ask-in-a-tool "\C-g" t)
                "nor where the user then cancels"))

; BR-48: Emacs asks the user nothing of its own accord while a model answers, Example 7
; UC-110: Get the model's answer in a Conversation, Extension 3a
(deftest raw-api-start-goes-on-where-the-user-cancels-a-tools-question ()
  (assert-equal '((asking running) (started tool-requested status status tool-returned) nil nil t
                  ("error" "Quit"))
                (start-test--ask-in-a-tool "\C-g" nil)
                "the model is given an error, and the next request is sent"))

(defun start-test--call-awaiting (directory function)
  "Start a Conversation in DIRECTORY that awaits the answer of a double, and call
FUNCTION with a function that gives the answer."
  (doubles-with-clock
    (doubles-with-connections
      (let ((emacs-as-harness--context-lengths nil)
            (emacs-as-harness-provider-endpoint doubles-address))
        (doubles-start-conversation directory "Go on")
        (doubles-open (car (doubles-connections)))
        (let ((connections (doubles-connections)))
          (funcall function
                   (lambda ()
                     (doubles-answer (car connections)
                                     (start-test--response "Inspection complete"))
                     (dolist (list (cdr connections))
                       (doubles-open list)
                       (doubles-answer list "{\"data\":[]}")))))))))

(defun start-test--fail (inject &rest responses)
  "Start a Conversation that awaits its answer, then, with INJECT around it, one
whose provider gives RESPONSES. Give of the second the failed events, the status,
the reason, the requests recorded, whether the transcript holds a result, and
what is left under way; and of the first its status once its answer has come."
  (let* ((directory (file-name-as-directory (make-temp-file "start-fail-" t)))
         (processes (process-list))
         (timers (copy-sequence timer-list))
         (requests emacs-as-harness--requests)
         (emacs-as-harness-session-root directory)
         (emacs-as-harness-model "test-model")
         (emacs-as-harness--conversations nil)
         (found nil))
    (unwind-protect
        (start-test--call-awaiting
         directory
         (lambda (answer)
           (let ((other (cdar emacs-as-harness--conversations)))
             (funcall
              inject
              (lambda ()
                (funcall
                 #'start-test--call-after-turns
                 responses
                 (lambda (_ transcript events _ bodies)
                   (let ((failed (cdar emacs-as-harness--conversations)))
                     (funcall answer)
                     (start-test--wait-until
                      (lambda ()
                        (not (eq (emacs-as-harness--conversation-status other) 'running)))
                      5 "the first Conversation's answer")
                     (start-test--wait)
                     (setq found
                           (list (seq-count (lambda (event) (eq (car event) 'failed)) events)
                                 (emacs-as-harness--conversation-status failed)
                                 (emacs-as-harness--conversation-reason failed)
                                 (length bodies)
                                 (and (string-search "\"content\":\"at once\"" transcript) t)
                                 (list (seq-difference (process-list) processes)
                                       (remq 'undo-auto--boundary-timer
                                             (mapcar #'timer--function
                                                     (seq-difference timer-list timers #'eq)))
                                       (seq-difference emacs-as-harness--requests requests))
                                 (emacs-as-harness--conversation-status other)))))))))))
      (delete-directory directory t))
    found))

(defun start-test--failed (reason requests &optional result events)
  "What `start-test--fail' gives where its Conversation ends as failed once"
  (list (or events 1) 'failed (concat "error in the harness: " reason)
        requests result '(nil nil nil) 'waiting))

; UC-110: Get the model's answer in a Conversation, Extension 3d
; UI-156: The reply where the model provider gives no answer, case 10
; DD-25: Conversation status, failed
(deftest raw-api-start-ends-as-failed-where-the-first-request-cannot-be-made ()
  (let ((start-test--description "caf\351"))
    (assert-equal (start-test--failed "Wrong type argument: json-value-p, \"caf\\351\"" 0)
                  (start-test--fail #'funcall (start-test--response "I looked")))))

; UC-110: Get the model's answer in a Conversation, Extension 3d
; UI-156: The reply where the model provider gives no answer, case 10
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
(deftest raw-api-start-ends-as-failed-where-the-request-after-a-tool-cannot-be-made ()
  (let ((serialize (symbol-function 'json-serialize))
        (sent 0))
    (assert-equal (start-test--failed "Injected" 1 t)
                  (start-test--fail
                   (lambda (run)
                     (cl-letf (((symbol-function 'json-serialize)
                                (lambda (value &rest arguments)
                                  (when (and (consp value) (assq 'model value) (= (cl-incf sent) 2))
                                    (error "\nInjected\nand more"))
                                  (apply serialize value arguments))))
                       (funcall run)))
                   (start-test--response nil '("call_1" "now"))
                   (start-test--response "I looked")))))

(defun start-test--call-with-reader (reader function)
  "Call FUNCTION with READER reading the responses it then asks for"
  (cl-letf (((symbol-function 'emacs-as-harness--response-reader) (lambda (&rest _) reader)))
    (funcall function)))

; UC-110: Get the model's answer in a Conversation, Extension 3d
; UI-156: The reply where the model provider gives no answer, case 10
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
(deftest raw-api-start-ends-as-failed-where-reading-the-answer-fails ()
  (dolist (case (list (list (lambda (_) (error "%s" (make-string 201 ?x)))
                            (concat (make-string 200 ?x) "…"))
                      (list (lambda (_) (signal 'quit nil)) "Quit")))
    (assert-equal (start-test--failed (nth 1 case) 1)
                  (start-test--fail
                   (apply-partially #'start-test--call-with-reader (car case))
                   '("HTTP/1.1 200 OK\r\n" 3))
                  (nth 1 case))))

; UC-110: Get the model's answer in a Conversation, Extension 3d
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
(deftest raw-api-start-ends-as-failed-where-the-end-of-a-connection-or-of-its-time-fails ()
  (dolist (case '((sentinel (0.1) nil) (time-limit (3) late)))
    (pcase-let ((`(,name ,response ,ends) case))
      (assert-equal (start-test--failed "Injected" 1)
                    (start-test--fail
                     (lambda (run)
                       (let ((emacs-as-harness-provider-seconds 1))
                         (start-test--call-with-reader
                          (lambda (bytes)
                            (when (eq bytes ends)
                              (error "Injected")))
                          run)))
                     response)
                    (format "%s" name)))))

; UC-110: Get the model's answer in a Conversation, Extension 3d
; HTTP clients for Emacs, An encrypted connection sometimes never opens
(deftest raw-api-start-ends-as-failed-where-watching-the-connection-fails ()
  (let ((status (symbol-function 'doubles--status))
        (armed nil))
    (assert-equal
     (start-test--failed "Injected" 1)
     (start-test--fail
      (lambda (run)
        (let ((others (process-list)))
          (cl-letf (((symbol-function 'doubles--status)
                     (lambda (process)
                       (when (and armed
                                  (not (memq process others))
                                  (string-prefix-p "emacs-as-harness" (process-name process)))
                         (setq armed nil)
                         (error "Injected"))
                       (funcall status process))))
            (run-at-time 0.8 nil (lambda () (setq armed t)))
            (funcall run))))
      '(3)))))

; UC-110: Get the model's answer in a Conversation, Extension 3d
; BR-44: A Tool's operation ends once, and in time, Rule
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
(deftest raw-api-start-ends-as-failed-where-taking-a-tools-result-fails ()
  (assert-equal (start-test--failed "Injected" 1)
                (start-test--fail
                 (lambda (run)
                   (cl-letf (((symbol-function 'emacs-as-harness--later)
                              (lambda (_) (error "Injected"))))
                     (funcall run)))
                 (start-test--response nil '("call_1" "later"))
                 (start-test--response "I looked"))))

; UC-110: Get the model's answer in a Conversation, Extension 3d
; DD-25: Conversation status, failed
(deftest raw-api-start-ends-a-conversation-as-failed-once ()
  (let ((notice (symbol-function 'emacs-as-harness--notice))
        (again t))
    (assert-equal
     (start-test--failed "Injected" 1)
     (start-test--fail
      (lambda (run)
        (cl-letf (((symbol-function 'emacs-as-harness--later)
                   (lambda (_) (error "Injected")))
                  ((symbol-function 'emacs-as-harness--notice)
                   (lambda (conversation type)
                     (when (and again (eq type 'failed))
                       (setq again nil)
                       (funcall emacs-as-harness--failure '(error "Again")))
                     (funcall notice conversation type))))
          (funcall run)))
      (start-test--response nil '("call_1" "later"))
      (start-test--response "I looked")))))

; UC-110: Get the model's answer in a Conversation, Extensions 3b and 3d
; BR-50: A Conversation goes on only once its transcript is whole, Rule
; UI-70: The notice that a Conversation has its answer, or gets none, case 1
; DD-25: Conversation status, failed
(deftest raw-api-start-ends-as-failed-where-the-notice-fails ()
  (let ((notice (symbol-function 'emacs-as-harness--notice)))
    (assert-equal
     (start-test--failed "Injected" 1 nil 0)
     (start-test--fail
      (lambda (run)
        (cl-letf (((symbol-function 'emacs-as-harness--notice)
                   (lambda (conversation type)
                     (when (and (memq type '(answered failed))
                                (rassq conversation emacs-as-harness--conversations))
                       (error "Injected"))
                     (funcall notice conversation type))))
          (funcall run)))
      (start-test--response "I looked")))))

(defun start-test--call-with-listed-provider (function do)
  "Call DO, the provider a Conversation starts with listed as \"work\", with the
key function FUNCTION."
  (cl-letf (((symbol-function 'start-test--key-function) function)
            ((symbol-function 'emacs-as-harness--default-provider)
             (lambda ()
               (list "work" :endpoint emacs-as-harness-provider-endpoint
                     :model "test-model" :key-function 'start-test--key-function))))
    (funcall do)))

(defun start-test--call-with-key-function (function do)
  "As `start-test--call-with-listed-provider'; give what was told in the echo
area."
  (start-test--call-with-listed-provider
   function (lambda () (start-test--messages do))))

; IO-134: The form of an entry in the list of providers, Each field: key-function
; UC-110: Get the model's answer in a Conversation, Main success scenario step 1
(deftest raw-api-start-asks-for-the-key-for-each-request ()
  (let ((statuses nil))
    (start-test--call-with-key-function
     (lambda ()
       (push (emacs-as-harness--conversation-status
              (cdar emacs-as-harness--conversations))
             statuses)
       "sk-made-up")
     (lambda ()
       (start-test--call-after-turns
        (list (start-test--response nil '("call_1" "now"))
              (start-test--response "I looked"))
        (lambda (_ _ events _ bodies)
          (assert-equal 2 (length bodies) "both requests are sent")
          (assert-equal '(answered nil waiting) (car (last events)))))))
    ; IO-134: The form of an entry in the list of providers, Each field: key-function
    (assert-equal '(running running) statuses
                  "the function is called once for each request")))

; UC-110: Get the model's answer in a Conversation, Extension 1a
; UI-156: The reply where the model provider gives no answer, case 6
; BR-99: A provider's key goes to that provider alone, Rule
; DD-25: Conversation status, failed
(deftest raw-api-start-sends-nothing-where-there-is-no-key ()
  (dolist (sent '(0 1))
    (let* ((calls 0)
           (found nil)
           (told (start-test--call-with-key-function
                  (lambda ()
                    (if (< (setq calls (1+ calls)) (1+ sent))
                        "sk-made-up"
                      (error "Bad %s" "sk-made-up")))
                  (lambda ()
                    (start-test--call-after-turns
                     (list (start-test--response nil '("call_1" "now"))
                           (start-test--response "I looked"))
                     (lambda (_ _ events _ bodies)
                       (setq found (list (length bodies)
                                         (car (car (last events)))
                                         (nth 2 (car (last events)))))))))))
      ; UI-156: The reply where the model provider gives no answer, case 6
      (assert-equal (list sent 'failed 'failed) found
                    (format "after %d requests nothing more is sent" sent))
      ; BR-99: A provider's key goes to that provider alone, Rule
      (assert-equal '("No answer: Inspect this project (no key for work)") told
                    "the user is told that there is no key, and nothing of the error"))))

; UC-110: Get the model's answer in a Conversation, Extension 1b
; DD-25: Conversation status, waiting
(deftest raw-api-start-sends-nothing-once-stopped-as-the-key-is-asked-for ()
  (dolist (answer '("sk-made-up\r" "\C-g"))
    (let* ((root (file-name-as-directory (make-temp-file "start-stop-key-" t)))
           (emacs-as-harness-session-root root)
           (emacs-as-harness-provider-endpoint "http://127.0.0.1:9/v1")
           (emacs-as-harness--conversations nil)
           (emacs-as-harness--context-lengths nil)
           (sent 0)
           (open nil)
           (minibuffer-setup-hook
            (list (lambda ()
                    (when (equal (minibuffer-prompt) "Passphrase: ")
                      (run-at-time 0 nil (lambda ()
                                           (emacs-as-harness--stop
                                            (cdar emacs-as-harness--conversations))
                                           (setq open (minibuffer-depth))))
                      (let ((deadline (+ (float-time) 5)))
                        (while (and (not open) (< (float-time) deadline))
                          (accept-process-output nil 0.01))))))))
      (unwind-protect
          (cl-letf (((symbol-function 'emacs-as-harness--http-request)
                     (lambda (&rest _) (setq sent (1+ sent)) #'ignore)))
            (let ((told (start-test--call-with-key-function
                         (lambda () (read-passwd "Passphrase: "))
                         (lambda ()
                           (ert-simulate-keys (concat "Inspect this project\r" answer)
                             (emacs-as-harness--start-conversation root))))))
              (assert-equal 1 open "it is stopped while the question is open")
              ; UC-110: Get the model's answer in a Conversation, Extension 1b
              (assert-equal 0 sent (format "nothing is sent: %S" answer))
              ; UC-110: Get the model's answer in a Conversation, Extension 1b
              (assert-equal '("Stopped: Inspect this project") (remove "" told)
                            (format "the user reads only that it stopped: %S" answer))
              ; DD-25: Conversation status, waiting
              (assert-equal 'waiting
                            (emacs-as-harness--conversation-status
                             (cdar emacs-as-harness--conversations))
                            (format "the status stays waiting: %S" answer))))
        (delete-directory root t)))))

(defun start-test--fail-with-key (inject &rest responses)
  "As `start-test--fail', the second Conversation's provider having a made-up
key. Give what it gives, and what the errors handed to what ends that
Conversation print as."
  (let ((key (concat "sk-made-" "up"))
        (failing (symbol-function 'emacs-as-harness--failing))
        (given nil)
        (found nil))
    (setq found
          (apply #'start-test--fail
                 (lambda (run)
                   (cl-letf (((symbol-function 'emacs-as-harness--failing)
                              (lambda (conversation)
                                (let ((fail (funcall failing conversation)))
                                  (lambda (failure)
                                    (push (prin1-to-string failure) given)
                                    (funcall fail failure))))))
                     (start-test--call-with-key-function
                      (lambda () key)
                      (lambda () (funcall inject run)))))
                 responses))
    (list found (string-join given " "))))

; UC-110: Get the model's answer in a Conversation, Extension 3d
; UI-156: The reply where the model provider gives no answer, case 10
; BR-99: A provider's key goes to that provider alone, Rule
; Emacs Lisp HTTP and JSON interfaces, What an error made of another error's text says
(deftest raw-api-start-leaves-the-key-out-of-an-error-as-the-request-is-made ()
  (let ((key (concat "sk-made-" "up"))
        (before (make-string 195 ?x)))
    (dolist (case (list (list (lambda () (error "Injected %s here" key))
                              "Injected [key] here" "Injected")
                        (list (lambda () (signal 'wrong-type-argument (list 'stringp key)))
                              "Wrong type argument: stringp, \"[key]\"" "stringp")
                        (list (lambda () (error "%s%s and more" before key))
                              (concat before "[key]\u2026") before)
                        (list (lambda () (error "Injected"))
                              "Injected" "Injected")))
      (pcase-let* ((`(,signals ,reason ,words) case)
                   (`(,found ,given)
                    (start-test--fail-with-key
                     (lambda (run)
                       (cl-letf (((symbol-function 'emacs-as-harness--response-reader)
                                  (lambda (&rest _) (funcall signals))))
                         (funcall run)))
                     (start-test--response "I looked"))))
        ; UI-156: The reply where the model provider gives no answer, case 10
        (assert-equal (start-test--failed reason 0) found reason)
        (assert-equal t (and (string-search words given) t)
                      "the error that is handed on has the words around the key")
        ; BR-99: A provider's key goes to that provider alone, Rule
        (assert-equal nil (string-search key given)
                      (format "what ends the Conversation is not given the key: %s" reason))))))

; UC-110: Get the model's answer in a Conversation, Extension 3d
; UI-156: The reply where the model provider gives no answer, case 10
; BR-99: A provider's key goes to that provider alone, Rule
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
(deftest raw-api-start-leaves-the-key-out-of-an-error-as-the-answer-is-read ()
  (let ((key (concat "sk-made-" "up")))
    (pcase-let ((`(,found ,given)
                 (start-test--fail-with-key
                  (apply-partially #'start-test--call-with-reader
                                   (lambda (_) (error "Injected %s here" key)))
                  '("HTTP/1.1 200 OK\r\n" 3))))
      ; UI-156: The reply where the model provider gives no answer, case 10
      (assert-equal (start-test--failed "Injected [key] here" 1) found)
      (assert-equal t (and (string-search "Injected" given) t)
                    "the error that is handed on has the words around the key")
      ; BR-99: A provider's key goes to that provider alone, Rule
      (assert-equal nil (string-search key given)
                    "what ends the Conversation is not given the key"))))

; UC-110: Get the model's answer in a Conversation, Extension 3d
; UI-156: The reply where the model provider gives no answer, case 10
; BR-99: A provider's key goes to that provider alone, Rule
; BR-44: A Tool's operation ends once, and in time, Rule
(deftest raw-api-start-leaves-the-key-out-of-an-error-as-a-tools-result-is-taken ()
  (let ((key (concat "sk-made-" "up")))
    (pcase-let ((`(,found ,given)
                 (start-test--fail-with-key
                  (lambda (run)
                    (cl-letf (((symbol-function 'emacs-as-harness--later)
                               (lambda (_) (error "Injected %s here" key))))
                      (funcall run)))
                  (start-test--response nil '("call_1" "later"))
                  (start-test--response "I looked"))))
      ; UI-156: The reply where the model provider gives no answer, case 10
      (assert-equal (start-test--failed "Injected [key] here" 1) found)
      (assert-equal t (and (string-search "Injected" given) t)
                    "the error that is handed on has the words around the key")
      ; BR-99: A provider's key goes to that provider alone, Rule
      (assert-equal nil (string-search key given)
                    "what ends the Conversation is not given the key"))))

(defun start-test--authorizations ()
  "The Authorization header of each request but for the list of models, or nil"
  (cl-loop for (_ head) in (doubles-sent)
           unless (string-prefix-p "GET " head)
           collect (and (string-match "\r\nAuthorization: \\(.*\\)\r\n" head)
                        (match-string 1 head))))

(defun start-test--shown-with-key (responses)
  "Start a Conversation whose provider, with a made-up key, gives RESPONSES.
Give the Conversation as `prin1' and as `cl-prin1' write it, what *Messages*
got, the transcript, and the events."
  (require 'cl-print)
  (let* ((events nil)
         (shown nil)
         (start-test--follower (lambda (event) (push event events)))
         (logged (with-current-buffer (messages-buffer) (point-max-marker))))
    (start-test--call-with-listed-provider
     (lambda () (concat "sk-made-" "up"))
     (lambda ()
       (let ((inhibit-message t))
         (funcall
          #'start-test--call-after-turns
          responses
          (lambda (_ transcript &rest _)
            (let ((conversation (cdar emacs-as-harness--conversations))
                  (print-circle t))
              (setq shown (list (prin1-to-string conversation)
                                (cl-prin1-to-string conversation)
                                (with-current-buffer (messages-buffer)
                                  (buffer-substring-no-properties logged (point-max)))
                                transcript
                                (prin1-to-string (reverse events))))))))))
    (set-marker logged nil)
    shown))

(defun start-test--check-shown (shown reason)
  "Check that SHOWN, as `start-test--shown-with-key' gives it, tells REASON and
holds no key."
  (cl-loop for text in shown
           for (name words) in `(("the Conversation as prin1 writes it" ,reason)
                                 ("the Conversation as cl-prin1 writes it" ,reason)
                                 ("*Messages*" ,(format "No answer: Inspect this project (%s)" reason))
                                 ("the transcript" "Inspect this project")
                                 ("the events" ":type failed"))
           do
           (assert-equal t (and (string-search words text) t)
                         (format "%s has the words around the key" name))
           ; BR-99: A provider's key goes to that provider alone, Rule
           (assert-equal nil (string-search (concat "sk-made-" "up") text)
                         (format "%s does not hold the key" name)))
  ; BR-99: A provider's key goes to that provider alone, Rule
  (assert-equal 5 (length shown) "all that is shown was looked at"))

; BR-99: A provider's key goes to that provider alone, Rule and Example 2
; UI-156: The reply where the model provider gives no answer, case 2
; UI-70: The notice that a Conversation has its answer, or gets none, case 1
; IO-133: The events an Extension can follow, Format
(deftest raw-api-start-shows-no-key-the-providers-message-repeats ()
  (start-test--check-shown
   (start-test--shown-with-key
    (list (start-test--status-response
           "401 Unauthorized"
           (concat "{\"error\":{\"message\":\"Incorrect API key: " "sk-made-" "up" "\"}}"))))
   "HTTP 401: Incorrect API key: [key]"))

; BR-99: A provider's key goes to that provider alone, Rule
; UC-110: Get the model's answer in a Conversation, Extension 3d
; UI-156: The reply where the model provider gives no answer, case 10
; UI-70: The notice that a Conversation has its answer, or gets none, case 1
; IO-133: The events an Extension can follow, Format
(deftest raw-api-start-shows-no-key-where-the-harness-fails-with-it ()
  (cl-letf (((symbol-function 'emacs-as-harness--response-reader)
             (lambda (&rest _) (error "Injected %s here" (concat "sk-made-" "up")))))
    (start-test--check-shown
     (start-test--shown-with-key (list (start-test--response "I looked")))
     "error in the harness: Injected [key] here")))

(defun start-test--exchange (scheme kind)
  "The Authorization headers and the bodies of a request and of the one after a
Tool, over SCHEME, to the provider of KIND: `keyed' or `unkeyed', listed with a
key function or without one, or `default', as the defcustoms give it."
  (let ((doubles-address (if (equal scheme "https") "https://localhost:1/v1" doubles-address))
        (start-test--description "Now, é")
        (default (symbol-function 'emacs-as-harness--default-provider))
        (given nil))
    (cl-letf (((symbol-function 'start-test--key) (lambda () (concat "sk-made-" "up")))
              ((symbol-function 'emacs-as-harness--default-provider)
               (if (eq kind 'default)
                   default
                 (lambda ()
                   (append (list "work" :endpoint emacs-as-harness-provider-endpoint
                                 :model "test-model")
                           (and (eq kind 'keyed) '(:key-function start-test--key)))))))
      (start-test--call-after-turns
       (list (start-test--response nil '("call_1" "now"))
             (start-test--response "I looked"))
       (lambda (_ _ _ _ bodies)
         (setq given (list (start-test--authorizations) bodies)))))
    given))

; IO-146: OpenAI-style raw API interaction messages, Format, Each field: key, and the paragraph on the Authorization header
; BR-99: A provider's key goes to that provider alone, Rule and Example 1
; UC-110: Get the model's answer in a Conversation, Main success scenario step 1
(deftest raw-api-start-sends-a-providers-key-to-it ()
  (let ((before (cadr (start-test--exchange "http" 'default))))
    (assert-equal '(2 t) (list (length before)
                               (and (string-search "Now, é" (car before)) t))
                  "there are two requests, and the first holds the é")
    (dolist (scheme '("http" "https"))
      (dolist (kind '(keyed unkeyed default))
        (pcase-let ((`(,authorizations ,bodies) (start-test--exchange scheme kind)))
          ; IO-146: OpenAI-style raw API interaction messages, Format
          (assert-equal before bodies
                        (format "the bodies are as before: %s %s" scheme kind))
          ; IO-146: OpenAI-style raw API interaction messages, the paragraph on the Authorization header
          (assert-equal (if (eq kind 'keyed)
                            '("Bearer sk-made-up" "Bearer sk-made-up")
                          '(nil nil))
                        authorizations
                        (format "the Authorization headers: %s %s" scheme kind)))))))

(defvar start-test--users-key nil
  "A variable of the user's that has a key as its value")

(defvar start-test--users-api-key nil
  "A variable of the user's that has a key as its value, and says so")

(defun start-test--described (symbol)
  "What the Tool describe_symbol gives a model for SYMBOL"
  (let ((given nil))
    (funcall (plist-get (cdr (assoc "describe_symbol" emacs-as-harness--tools)) :function)
             nil (list :target (symbol-name symbol))
             (lambda (result) (setq given (cadr result))))
    given))

(defun start-test--call-while-held (function)
  "Start a Conversation whose provider, a double, has a key, and call FUNCTION
while its request is under way, with the key."
  (let* ((root (file-name-as-directory (make-temp-file "start-held-" t)))
         (start-test--users-key (concat "sk-made-" "up"))
         (start-test--users-api-key start-test--users-key)
         (emacs-as-harness-session-root root)
         (emacs-as-harness-event-functions nil))
    (unwind-protect
        (doubles-with-provider '((hold))
          (cl-letf (((symbol-function 'start-test--key) (lambda () start-test--users-key))
                    ((symbol-function 'read-string)
                     (lambda (&rest _) "Inspect this project")))
            (emacs-as-harness--start-conversation
             root (list "work" :endpoint doubles-address
                        :model "test-model" :key-function 'start-test--key))
            (doubles-run-until #'doubles-requests "the request" 5)
            ; Writing tests here, A test that fails now and then
            (start-test--wait-for-lists)
            (unwind-protect
                (progn
                  (assert-equal "Bearer sk-made-up"
                                (car (last (start-test--authorizations)))
                                "the request under way has the key")
                  (funcall function start-test--users-key))
              (start-test--messages
               (lambda ()
                 (emacs-as-harness--stop
                  (cdar emacs-as-harness--conversations)))))))
      (delete-directory root t))))

; BR-99: A provider's key goes to that provider alone, Rule and Examples 3 and 4
; BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule
(deftest raw-api-start-shows-a-model-no-key-while-a-request-is-under-way ()
  (start-test--call-while-held
   (lambda (key)
     (dolist (case '((timer-list "Connection: close" "(key key)")
                     (emacs-as-harness--requests "#<process emacs-as-harness" "(key key)")
                     (emacs-as-harness--conversations "Inspect this project" "(key key)")))
       (let ((given (start-test--described (car case))))
         (dolist (words (cdr case))
           (assert-equal t (and (string-search words given) t)
                         (format "%s holds %s" (car case) words)))
         ; BR-99: A provider's key goes to that provider alone, Rule and Example 3
         (assert-equal nil (string-search key given)
                       (format "%s is given without the key" (car case)))))
     ; BR-99: A provider's key goes to that provider alone, Example 4
     (assert-equal t (string-suffix-p (format "Value: %S" key)
                                      (start-test--described 'start-test--users-key))
                   "a variable of the user's is given with the key it has")
     ; BR-99: A provider's key goes to that provider alone, Example 6
     (let ((given (start-test--described 'start-test--users-api-key)))
       (assert-equal t (string-suffix-p "(its value may be a secret, and is not given)" given)
                     "a variable whose name says that it holds a key is not given")
       (assert-equal nil (string-search key given) "nor is the key it has")))))

; BR-99: A provider's key goes to that provider alone, Rule and Example 2
; UI-156: The reply where the model provider gives no answer, case 2
; UI-70: The notice that a Conversation has its answer, or gets none
(deftest raw-api-start-leaves-a-key-the-provider-repeats-out-of-the-reason ()
  (let ((key (concat "sk-made-" "up"))
        (authorization nil)
        (reason nil)
        (transcript nil)
        (told nil))
    (setq told (start-test--call-with-key-function
                (lambda () key)
                (lambda ()
                  (start-test--call-after-turns
                   (list (start-test--status-response
                          "401 Unauthorized"
                          (concat "{\"error\":{\"message\":\"Incorrect API key provided: Bearer "
                                  key "\"}}")))
                   (lambda (_ text &rest _)
                     (setq transcript text
                           reason (emacs-as-harness--conversation-reason
                                   (cdar emacs-as-harness--conversations))
                           authorization (car (start-test--authorizations))))))))
    ; BR-99: A provider's key goes to that provider alone, Example 1
    (assert-equal (concat "Bearer " key) authorization "the server got the key")
    ; BR-99: A provider's key goes to that provider alone, Example 2
    (assert-equal "HTTP 401: Incorrect API key provided: Bearer [key]" reason
                  "the reason has [key] in its place")
    (assert-equal '("No answer: Inspect this project (HTTP 401: Incorrect API key provided: Bearer [key])")
                  told "and so has the notice")
    ; BR-99: A provider's key goes to that provider alone, Rule
    (assert-equal '(t nil)
                  (list (and (string-search "Inspect this project" transcript) t)
                        (string-search key transcript))
                  "the transcript is written without the key")))

; UI-173: The view of one Conversation, its words for a Tool request and its first example
; IO-146: OpenAI-style raw API interaction messages, Each field: arguments
(deftest raw-api-shown-request-gives-the-first-argument ()
  (assert-equal t (fboundp 'emacs-as-harness--request-line))
  ; UI-173: The view of one Conversation, its first example
  (assert-equal "describe_key C-c c"
                (emacs-as-harness--request-line
                 "describe_key" "{\"buffer\":\"notes\",\"target\":\"C-c c\"}")
                "the line has the operation and the first argument its Tool declares"))

; UI-173: The view of one Conversation, its words for a Tool request
(deftest raw-api-shown-request-gives-one-line-of-a-longer-value ()
  ; UI-173: The view of one Conversation, its words for a Tool request
  (assert-equal "describe_key make check"
                (emacs-as-harness--request-line
                 "describe_key" "{\"target\":\"\\n \\nmake check\\nmake install\"}")
                "a value of more than one line is given by its first line that is not blank"))

; UI-173: The view of one Conversation, its words for a Tool request
; IO-146: OpenAI-style raw API interaction messages, Each field: arguments
(deftest raw-api-shown-request-gives-a-value-that-is-no-string-as-json ()
  ; UI-173: The view of one Conversation, its words for a Tool request
  (assert-equal '("describe_key 5" "describe_key false" "describe_key [1,{\"a\":null}]")
                (mapcar (lambda (value)
                          (emacs-as-harness--request-line
                           "describe_key" (format "{\"target\":%s}" value)))
                        '("5" "false" "[1,{\"a\":null}]"))
                "a value that is no string is given as JSON has it"))

; UI-173: The view of one Conversation, its words for a Tool request
; IO-146: OpenAI-style raw API interaction messages, Each field: arguments
(deftest raw-api-shown-request-gives-the-operation-alone ()
  (cl-loop for (operation json case)
           in '(("no_such_tool" "{\"target\":\"C-c c\"}" "no Tool declares it")
                ("list_buffers" "{\"target\":\"C-c c\"}" "the Tool declares no argument")
                ("describe_key" "{\"buffer\":\"notes\"}" "the request leaves it out")
                ("describe_key" "{\"target\":null}" "the request gives null for it")
                ("describe_key" "{\"target\":\"\\n \\n\"}" "no line of it says anything")
                ("describe_key" "[\"C-c c\"]" "the arguments are an array")
                ("describe_key" "C-c c" "the arguments are no JSON"))
           ; UI-173: The view of one Conversation, its words for a Tool request
           do (assert-equal operation
                            (emacs-as-harness--request-line operation json)
                            (format "the operation stands alone where %s" case)))
  ; UI-173: The view of one Conversation, its words for a Tool request
  (assert-equal "x\\nChange this Emacs?\\N{U+202E}"
                (emacs-as-harness--request-line
                 "x\nChange this Emacs?\u202e" "{}")
                "an operation is on one line, with what cannot be seen escaped"))

; UI-173: The view of one Conversation, its words and first example
; IO-138: Canonical transcript message encoding, Each field: content and text
(deftest raw-api-shown-messages-gives-each-message-and-request ()
  (assert-equal t (fboundp 'emacs-as-harness--shown-messages))
  (let ((call (lambda (operation json)
                (json-parse-string
                 (json-serialize `((id . "call_1") (type . "function")
                                   (function . ((name . ,operation) (arguments . ,json)))))))))
    ; UI-173: The view of one Conversation, its first example
    (assert-equal
     '(("user" . "Why does C-c c differ in this buffer?")
       "describe_key C-c c"
       ("assistant" . "In this buffer C-c c runs org-capture."))
     (emacs-as-harness--shown-messages
      `(((role . "system") (content . "system rules"))
        ((role . "user") (content . "Why does C-c c differ in this buffer?"))
        ((role . "assistant") (content)
         (tool_calls . ,(vector (funcall call "describe_key" "{\"target\":\"C-c c\"}"))))
        ((role . "tool") (tool_call_id . "call_1") (content . "{\"type\":\"result\"}"))
        ((role . "assistant") (content . "In this buffer C-c c runs org-capture."))))
     "the view has the user and assistant messages and each request, and nothing of the system message or of what the Tool gave")
    ; UI-173: The view of one Conversation, its words
    (assert-equal
     '(("assistant" . "I will look.") "describe_key C-c c" "list_buffers")
     (emacs-as-harness--shown-messages
      `(((role . "assistant") (content . "I will look.")
         (tool_calls . ,(vector (funcall call "describe_key" "{\"target\":\"C-c c\"}")
                                (funcall call "list_buffers" "{}"))))))
     "a message has a line for each Tool it requested, in order")
    ; IO-138: Canonical transcript message encoding, Each field: content and text
    (assert-equal '(("assistant"))
                  (emacs-as-harness--shown-messages '(((role . "assistant") (content))))
                  "an answer whose content is null is given under its role, with nothing below")))

(defun start-test--shown (status &optional reason unwritten)
  ; Emacs Lisp HTTP and JSON interfaces, abbreviate-file-name keeps the home it first saw
  (let ((abbreviated-home-dir nil))
    (emacs-as-harness--shown
     (make-emacs-as-harness--conversation
      :transcript (expand-file-name "~/sessions/ses_123.org")
      :messages '(((role . "user") (content . "Inspect this project")))
      :status status :reason reason :unwritten unwritten))))

; UI-156: The reply where the model provider gives no answer, its words and examples
; DD-25: Conversation status, failed
(deftest raw-api-shown-gives-the-reply-where-no-answer-came ()
  (assert-equal t (fboundp 'emacs-as-harness--shown))
  (cl-loop for (reason reply)
           ; UI-156: The reply where the model provider gives no answer, its examples
           in '(("HTTP 500" "The model provider did not answer: HTTP 500.")
                ("no answer after 50 requests"
                 "The model provider did not answer: no answer after 50 requests.")
                ; UI-156: The reply where the model provider gives no answer, its words
                ("HTTP 400: This model does not support tools."
                 "The model provider did not answer: HTTP 400: This model does not support tools."))
           do (assert-equal (list '("user" . "Inspect this project") reply)
                            (start-test--shown 'failed reason)
                            "the reply stands after the last message, with one full stop"))
  (dolist (status '(waiting running asking))
    ; DD-25: Conversation status, failed
    (assert-equal '(("user" . "Inspect this project"))
                  (start-test--shown status "HTTP 500")
                  (format "a Conversation that is %s has no reply" status))))

; UI-43: The reply where a transcript cannot be written
; BR-50: A Conversation goes on only once its transcript is whole, Example 1
(deftest raw-api-shown-gives-the-reply-where-the-transcript-lacks-something ()
  (dolist (status '(waiting failed))
    ; UI-43: The reply where a transcript cannot be written, its example
    (assert-equal
     '(("user" . "Inspect this project")
       "The transcript cannot be written, and lacks what came last: ~/sessions/ses_123.org.")
     (start-test--shown status "HTTP 500" '(((role . "assistant") (content . "Done"))))
     "the reply stands alone, with the transcript's path")))

; UI-173: The view of one Conversation, its words and first example
; IO-138: Canonical transcript message encoding, Each field: content and text
; UI-173: The view of one Conversation, case 2 and its example
; IO-106: Tool interaction messages, Format
; IO-104: Arguments and results of run_command, Each field: error
(deftest raw-api-shown-line-of-a-command-says-why-it-did-not-run ()
  (let* ((calls (json-parse-string "[{\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"run_command\",\"arguments\":\"{\\\"command\\\":\\\"make check\\\"}\"}}]"))
         (answers
          (list (emacs-as-harness--tool-message
                 'error "run_command" "bubblewrap (bwrap) is not installed")
                (emacs-as-harness--tool-message 'error "run_command" "first\nsecond")
                (emacs-as-harness--tool-message
                 'error "run_command"
                 "no result: the Tool call was interrupted, and may or may not have been carried out")
                (emacs-as-harness--tool-message
                 'refusal "run_command" "this Conversation has no Worktree")
                nil)))
    ; UI-173: The view of one Conversation, case 2 and its example
    (assert-equal
     '((:not-done "run_command make check: bubblewrap (bwrap) is not installed")
       (:not-done "run_command make check: first")
       (:not-done "run_command make check: no result: the Tool call was interrupted, and may or may not have been carried out")
       "run_command make check"
       "run_command make check")
     (mapcar (lambda (answer)
               (car (emacs-as-harness--shown-messages
                     (cons `((role . "assistant") (content) (tool_calls . ,calls))
                           (and answer
                                `(((role . "tool") (tool_call_id . "c")
                                   (content . ,(emacs-as-harness--json answer)))))))))
             answers)
     "the first line of an error follows the request, and a refusal or no answer adds nothing")))

(deftest raw-api-shown-messages-leaves-out-the-role-over-requests-alone ()
  (let ((calls (vector (json-parse-string
                        (json-serialize '((id . "call_1") (type . "function")
                                          (function . ((name . "list_buffers")
                                                       (arguments . "{}")))))))))
    (dolist (content '("" "\n" " \n " nil))
      ; UI-173: The view of one Conversation, its first example
      (assert-equal '("list_buffers")
                    (emacs-as-harness--shown-messages
                     `(((role . "assistant") (content . ,content) (tool_calls . ,calls))))
                    (format "the request stands alone where the content is %S" content)))
    ; UI-173: The view of one Conversation, its words
    (assert-equal '(("assistant" . " I will look.\n") "list_buffers")
                  (emacs-as-harness--shown-messages
                   `(((role . "assistant") (content . " I will look.\n") (tool_calls . ,calls))))
                  "a content with text keeps its role, as it was received")
    ; IO-138: Canonical transcript message encoding, Each field: content and text
    (assert-equal '(("assistant" . ""))
                  (emacs-as-harness--shown-messages '(((role . "assistant") (content . ""))))
                  "an answer without text is given under its role")))

; IO-153: What an Extension can do with a Conversation, Format and the paragraph after the fields
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(deftest raw-api-conversations-gives-the-one-opened-last-first ()
  ; IO-153: What an Extension can do with a Conversation, Format
  (assert-equal t (fboundp 'emacs-as-harness-conversations))
  (let ((emacs-as-harness--conversations nil))
    ; IO-153: What an Extension can do with a Conversation, Format
    (assert-equal nil (emacs-as-harness-conversations) "there is none before one is opened"))
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request _)
     (let* ((first (emacs-as-harness--conversation-session-id conversation))
            (answer nil)
            (second (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                               (lambda (&rest arguments) (setq answer (nth 1 arguments)) #'ignore)))
                      (emacs-as-harness--start-conversation
                       (emacs-as-harness--conversation-root conversation)))))
       (funcall answer "Second" nil)
       (funcall (nth 1 request) "First" nil)
       ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
       (assert-equal (list second first) (emacs-as-harness-conversations)
                     "the one opened last is first, though the other answered last")))))

; IO-153: What an Extension can do with a Conversation, Format, Each field, and first example
(deftest raw-api-conversation-gives-what-a-view-needs ()
  ; IO-153: What an Extension can do with a Conversation, Format
  (assert-equal t (fboundp 'emacs-as-harness-conversation))
  (let* ((call (json-parse-string
                (json-serialize '((id . "call_1") (type . "function")
                                  (function . ((name . "describe_key")
                                               (arguments . "{\"target\":\"C-c c\"}")))))))
         (conversation
          (make-emacs-as-harness--conversation
           :session-id "ses_123" :root "/home/me/example/"
           :transcript "/home/me/sessions/ses_123.org" :status 'waiting
           :messages `(((role . "user") (content . "Why does C-c c differ in this buffer?"))
                       ((role . "assistant") (content) (tool_calls . ,(vector call)))
                       ((role . "tool") (tool_call_id . "call_1") (content . "{}"))
                       ((role . "assistant")
                        (content . "In this buffer C-c c runs org-capture.")))))
         (emacs-as-harness--conversations (list (cons "ses_123" conversation))))
    ; IO-153: What an Extension can do with a Conversation, first example
    (assert-equal
     '(:root "/home/me/example/" :buffer nil :file nil :buffer-shown nil :status waiting :transcript "/home/me/sessions/ses_123.org"
       :shown (("user" . "Why does C-c c differ in this buffer?")
               "describe_key C-c c"
               ("assistant" . "In this buffer C-c c runs org-capture."))
       :asks nil :source nil :worktree nil :context-used nil :context-total nil)
     (emacs-as-harness-conversation "ses_123")
     "it gives the root, the status, the transcript, and what is shown")
    ; DD-25: Conversation status
    (dolist (status '(waiting running asking failed))
      (setf (emacs-as-harness--conversation-status conversation) status
            (emacs-as-harness--conversation-reason conversation) "HTTP 500")
      ; DD-25: Conversation status
      (assert-equal status (plist-get (emacs-as-harness-conversation "ses_123") :status)
                    (format "the status is given as %s" status)))
    ; IO-153: What an Extension can do with a Conversation, Each field: shown
    ; UI-156: The reply where the model provider gives no answer, its words and examples
    (assert-equal "The model provider did not answer: HTTP 500."
                  (car (last (plist-get (emacs-as-harness-conversation "ses_123") :shown)))
                  "the reply of a failed Conversation is last")
    ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
    (assert-equal nil (emacs-as-harness-conversation "ses_456")
                  "a session_id no open Conversation has gives nil")))

; IO-153: What an Extension can do with a Conversation, Each field: root and transcript
; Emacs Lisp HTTP and JSON interfaces, The version control root is given abbreviated
(deftest raw-api-conversation-gives-absolute-paths ()
  ; IO-153: What an Extension can do with a Conversation, Format
  (assert-equal t (fboundp 'emacs-as-harness-conversation))
  (let* ((home (file-name-as-directory (make-temp-file "start-home-" t)))
         (process-environment (cons (concat "HOME=" (directory-file-name home))
                                    process-environment))
         (emacs-as-harness-session-root "~/sessions/")
         (emacs-as-harness--conversations nil)
         (emacs-as-harness--requests nil)
         (emacs-as-harness--context-lengths nil))
    (unwind-protect
        (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                   (lambda (&rest _) #'ignore))
                  ((symbol-function 'read-string)
                   (lambda (&rest _) "Inspect this project")))
          (let* ((session-id (emacs-as-harness--start-conversation "~/project/"))
                 (given (emacs-as-harness-conversation session-id)))
            ; IO-153: What an Extension can do with a Conversation, Each field: root and transcript
            (assert-equal (list (concat home "project/")
                                (concat home "sessions/" session-id ".org"))
                          (list (plist-get given :root) (plist-get given :transcript))
                          "neither path is given with ~")))
      (delete-directory home t))))

; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
(deftest raw-api-conversation-gives-copies ()
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request _)
     (funcall (nth 1 request) "Done" nil)
     (let* ((session-id (emacs-as-harness--conversation-session-id conversation))
            (kept (copy-sequence session-id))
            (ids (emacs-as-harness-conversations))
            (given (emacs-as-harness-conversation session-id))
            (first (prin1-to-string given))
            (item (car (plist-get given :shown))))
       (aset (car ids) 0 ?X)
       (setcar ids "ses_other")
       (aset (car item) 0 ?X)
       (aset (cdr item) 0 ?X)
       (setcar item "system")
       (setcdr item "changed")
       (setcar (plist-get given :shown) "changed")
       (aset (plist-get given :root) 0 ?X)
       (aset (plist-get given :transcript) 0 ?X)
       ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
       (assert-equal (list kept) (emacs-as-harness-conversations)
                     "the list is as it was")
       ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
       (assert-equal first (prin1-to-string (emacs-as-harness-conversation kept))
                     "the Conversation is read as it was")
       ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
       (assert-equal '(((role . "user") (content . "Inspect this project"))
                       ((role . "assistant") (content . "Done")))
                     (emacs-as-harness--conversation-messages conversation)
                     "the messages the provider is sent are as they were")))))

; IO-153: What an Extension can do with a Conversation, Each field: not-done
; UI-173: The view of one Conversation, cases 2, 4, and 9
(deftest raw-api-shown-lines-say-which-requests-were-refused-or-failed ()
  (cl-flet ((given (name arguments answer)
              (let* ((call (json-parse-string
                            (json-serialize
                             `((id . "c") (type . "function")
                               (function . ((name . ,name)
                                            (arguments . ,(json-serialize arguments))))))))
                     (emacs-as-harness--conversations
                      (list (cons "ses_123"
                                  (make-emacs-as-harness--conversation
                                   :session-id "ses_123" :root "/p/" :transcript "/s/ses_123.org"
                                   :status 'waiting
                                   :messages `(((role . "assistant") (content)
                                                (tool_calls . ,(vector call)))
                                               ,@(and answer
                                                      `(((role . "tool") (tool_call_id . "c")
                                                         (content . ,(emacs-as-harness--json answer))))))))))
                     (item (car (plist-get (emacs-as-harness-conversation "ses_123") :shown)))
                     (read (prin1-to-string item)))
                ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
                (when (consp item)
                  (aset (cadr item) 0 ?X)
                  (setcar item :other))
                (assert-equal read
                              (prin1-to-string
                               (car (plist-get (emacs-as-harness-conversation "ses_123") :shown)))
                              "changing what was read changes no Conversation")
                (car (read-from-string read)))))
    ; UI-173: The view of one Conversation, cases 2, 4, and 9
    (assert-equal
     '("read_file x"
       "read_file x"
       "run_command make"
       "run_command make: exit 0"
       (:not-done "run_command make: exit 2")
       (:not-done "run_command make: bubblewrap (bwrap) is not installed")
       "run_command echo : : exit 0"
       "edit_file a, not changed: +1 -1"
       (:not-done "edit_file a, not changed")
       (:not-done "load_extension e, not loaded")
       "load_extension e"
       (:not-done "\"search_\\\"web\\nx\", no such Tool")
       "search_\\\"web\\nx"
       "read_file x"
       (:not-done "write_file a, may have changed")
       (:not-done "set_variable fill-column, refused")
       (:not-done "bind_key C-c q, refused")
       "list_todos"
       (:not-done "edit_file a, may have changed"))
     (list (given "read_file" '((target . "x")) nil)
           (given "read_file" '((target . "x"))
                  (emacs-as-harness--tool-message 'error "read_file" "no such file"))
           (given "run_command" '((command . "make")) nil)
           (given "run_command" '((command . "make"))
                  (emacs-as-harness--tool-message 'result "run_command" "exit 0\nok"))
           (given "run_command" '((command . "make"))
                  (emacs-as-harness--tool-message 'result "run_command" "exit 2"))
           (given "run_command" '((command . "make"))
                  (emacs-as-harness--tool-message
                   'error "run_command" "bubblewrap (bwrap) is not installed"))
           (given "run_command" '((command . "echo : "))
                  (emacs-as-harness--tool-message 'result "run_command" "exit 0"))
           (given "edit_file" '((target . "a, not changed") (old . "a") (new . "b"))
                  (emacs-as-harness--tool-message 'result "edit_file" "@@ -1 +1 @@\n-a\n+b\n"))
           (given "edit_file" '((target . "a") (old . "a") (new . "b"))
                  (emacs-as-harness--tool-message 'error "edit_file" "old is not found"))
           (given "load_extension" '((name . "e") (text . "x"))
                  (emacs-as-harness--tool-message 'refusal "load_extension" "it cannot be loaded"))
           (given "load_extension" '((name . "e") (text . "x"))
                  (emacs-as-harness--tool-message 'result "load_extension" "loaded"))
           ; UI-173: The view of one Conversation, case 12
           (given "search_\"web\nx" '((q . "a"))
                  (emacs-as-harness--tool-message 'refusal "search_\"web\nx" "operation not declared"))
           (given "search_\"web\nx" '((q . "a")) nil)
           (let ((emacs-as-harness-enabled-tools nil))
             (given "read_file" '((target . "x"))
                    (emacs-as-harness--tool-message 'refusal "read_file" "operation not declared")))
           ; UI-173: The view of one Conversation, case 13
           (given "write_file" '((target . "a") (text . "b"))
                  (emacs-as-harness--tool-message
                   'error "write_file" "no result: the Tool call was interrupted, and may or may not have been carried out"))
           ; UI-173: The view of one Conversation, case 14
           (given "set_variable" '((target . "fill-column") (value . "80"))
                  (emacs-as-harness--tool-message 'refusal "set_variable" "the user did not approve this change"))
           (given "bind_key" '((key . "C-c q") (command . "quick-calc"))
                  (emacs-as-harness--tool-message 'refusal "bind_key" "the user did not approve this change"))
           ; a Tool of an Extension that is not loaded now: refused unasked
           (given "list_todos" '((file . "x"))
                  (emacs-as-harness--tool-message 'refusal "list_todos" "the user did not approve this change"))
           ; UI-173: The view of one Conversation, case 13
           (given "edit_file" '((target . "a") (old . "a") (new . "b"))
                  (emacs-as-harness--tool-message 'error "edit_file" "no result in 5 seconds")))
     "a line that says that its request was refused or failed, and no other")))

; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
(deftest raw-api-conversation-gives-copies-of-its-lines ()
  (let* ((call (json-parse-string
                (json-serialize '((id . "call_1") (type . "function")
                                  (function . ((name . "list_buffers") (arguments . "{}")))))))
         (emacs-as-harness--conversations
          (list (cons "ses_123"
                      (make-emacs-as-harness--conversation
                       :session-id "ses_123" :root "/p/" :transcript "/s/ses_123.org"
                       :status 'waiting
                       :messages `(((role . "assistant") (content)
                                    (tool_calls . ,(vector call)))))))))
    (aset (car (plist-get (emacs-as-harness-conversation "ses_123") :shown)) 0 ?X)
    ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
    (assert-equal '("list_buffers")
                  (plist-get (emacs-as-harness-conversation "ses_123") :shown)
                  "a line that is the operation alone is as it was")))

; IO-133: The events an Extension can follow, Each field: session-id, and the paragraph on the writer
; ADR-16: Build the harness's own features as Extensions, Decision
; IO-153: What an Extension can do with a Conversation, Format
(deftest raw-api-conversation-is-read-as-each-event-tells-of-it ()
  (let* ((read nil)
         (start-test--follower
          (lambda (event)
            (let ((id (plist-get event :session-id)))
              (when (memq (plist-get event :type) '(started answered))
                (let ((given (emacs-as-harness-conversation id)))
                  (push (list (plist-get event :type)
                              (and (member id (emacs-as-harness-conversations)) t)
                              (plist-get given :status)
                              (plist-get given :shown))
                        read)))))))
    (start-test--call-after-turns
     (list (start-test--response "Done"))
     (lambda (&rest _)
       ; IO-133: The events an Extension can follow, the paragraph on the writer
       (assert-equal
        '((started t running (("user" . "Inspect this project")))
          (answered t waiting (("user" . "Inspect this project") ("assistant" . "Done"))))
        (reverse read)
        "at each event the Conversation already holds what the event tells of")))))

(defun start-test--state (conversation events)
  "What a message that is not sent leaves as it was: the transcript, the
messages, the status, and the EVENTS so far."
  (list (start-test--file-string
         (emacs-as-harness--conversation-transcript conversation))
        (copy-tree (emacs-as-harness--conversation-messages conversation))
        (emacs-as-harness--conversation-status conversation)
        (funcall events)))

; IO-153: What an Extension can do with a Conversation, Format and Each field: not-open, empty, and running
; UC-108: Follow several Conversations at once, Extensions 3a and 3b
(deftest raw-api-send-says-why-it-does-not-send ()
  ; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
  (assert-equal t (and (fboundp 'emacs-as-harness-send-message)
                       (stringp (documentation 'emacs-as-harness-send-message)))
                "a documented function")
  (start-test--call-with-conversation
   #o644
   (lambda (conversation _ events)
     (let ((id (emacs-as-harness--conversation-session-id conversation))
           (requests 0))
       (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                  (lambda (&rest _) (setq requests (1+ requests)) #'ignore)))
         (dolist (status '(waiting failed running asking))
           (setf (emacs-as-harness--conversation-status conversation) status)
           (let* ((busy (memq status '(running asking)))
                  (state (start-test--state conversation events))
                  (given nil)
                  (told (start-test--messages
                         (lambda ()
                           (setq given
                                 (mapcar (lambda (arguments)
                                           (condition-case failure
                                               (apply #'emacs-as-harness-send-message arguments)
                                             (wrong-type-argument (car failure))))
                                         (append
                                          `((,id nil) ("ses_none" 7)
                                            ("ses_none" "Go on") ("ses_none" "")
                                            (,id "") (,id " \n\n "))
                                          (and busy `((,id "Go on")))))))))
                  )
             ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
             (assert-equal (append '(wrong-type-argument wrong-type-argument
                                     not-open not-open empty empty)
                                   (and busy '(running)))
                           given
                           (format "the first that holds, in order: %s" status))
             ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
             (assert-equal (list nil state 0)
                           (list told (start-test--state conversation events) requests)
                           (format "nothing is said, written, told, or sent: %s" status)))))))))

(defun start-test--send (conversation text)
  "Send TEXT to CONVERSATION. Give what was returned, what the user was told,
and the messages of each request made."
  (let ((requests nil)
        (given nil))
    (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
               (lambda (messages &rest _)
                 (push (copy-tree messages) requests)
                 #'ignore)))
      (let ((told (start-test--messages
                   (lambda ()
                     (setq given (emacs-as-harness-send-message
                                  (emacs-as-harness--conversation-session-id conversation)
                                  text))))))
        (list given
              (remove "unnamed function failed: This function fails" told)
              (reverse requests))))))

(defun start-test--transcript-of (conversation)
  "The sections of CONVERSATION's transcript."
  (let ((text (start-test--file-string
               (emacs-as-harness--conversation-transcript conversation))))
    (substring text (string-search "* Messages\n" text))))

(defun start-test--sections (messages &optional calls)
  "The sections of a transcript that holds MESSAGES, each a role, a content, and
the tool_calls where it has them, and CALLS, each an id and a message."
  (concat "* Messages\n"
          (mapconcat (lambda (message)
                       (emacs-as-harness-test--message
                        (car message) (cadr message) :calls (nth 2 message)))
                     messages)
          "* Tool calls\n"
          (mapconcat (lambda (call)
                       (format "%s:PROPERTIES:\n:tool_call_id: %s\n:message: %s\n:END:\n"
                               (emacs-as-harness-test--kind (cadr call))
                               (car call) (cadr call)))
                     calls)
          "* Approvals\n* Branches\n\f\n"))

(defun start-test--message (role content)
  "A message of ROLE with CONTENT, as a Conversation has it."
  `((role . ,role) (content . ,content)))

; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 3
; IO-133: The events an Extension can follow, Each field: type
(deftest raw-api-send-sends-nothing-while-the-transcript-lacks-something ()
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request events)
     (let* ((transcript (emacs-as-harness--conversation-transcript conversation))
            (lacking (progn
                       (set-file-modes transcript #o444)
                       (start-test--messages
                        (lambda () (funcall (nth 1 request) "Inspection complete" nil)))
                       (start-test--state conversation events))))
       (dolist (text '("Go on" "Go on then"))
         (let ((sent (start-test--send conversation text)))
           ; BR-50: A Conversation goes on only once its transcript is whole, Example 3
           (assert-equal (list 'unwritten
                               (list (format "Not written: Inspect this project (%s)" transcript))
                               nil)
                         sent
                         "nothing is sent, and the user is told again")))
       ; BR-50: A Conversation goes on only once its transcript is whole, Example 3
       (assert-equal (butlast lacking)
                     (butlast (start-test--state conversation events))
                     "the message is neither in the transcript nor in the Conversation")
       ; IO-133: The events an Extension can follow, Each field: type
       (assert-equal '((started running) (unwritten waiting) (unwritten waiting)
                       (unwritten waiting))
                     (funcall events)
                     "the event unwritten is told at each")))))

(defun start-test--shown-of (conversation)
  "What is read as shown of CONVERSATION."
  (plist-get (emacs-as-harness-conversation
              (emacs-as-harness--conversation-session-id conversation))
             :shown))

; IO-153: What an Extension can do with a Conversation, Each field: unwritten, and the paragraph after the fields
; BR-50: A Conversation goes on only once its transcript is whole, Examples 2 and 3
; UI-43: The reply where a transcript cannot be written
(deftest raw-api-send-keeps-nowhere-a-message-that-cannot-be-written ()
  (dolist (end '((1 "Inspection complete" nil) (2 "HTTP 500")))
    (start-test--call-with-conversation
     #o644
     (lambda (conversation request events)
       (let ((transcript (emacs-as-harness--conversation-transcript conversation)))
         (start-test--messages
          (lambda () (apply (nth (car end) request) (cdr end))))
         (set-file-modes transcript #o444)
         (let ((text (start-test--file-string transcript))
               (messages (copy-tree (emacs-as-harness--conversation-messages conversation)))
               (told (length (funcall events)))
               (reply (format "The transcript cannot be written, and lacks what came last: %s."
                              (abbreviate-file-name transcript))))
           (dolist (again '("Go on" "Go on then"))
             ; BR-50: A Conversation goes on only once its transcript is whole, Example 3
             (assert-equal (list 'unwritten
                                 (list (format "Not written: Inspect this project (%s)" transcript))
                                 nil)
                           (start-test--send conversation again)
                           "nothing is sent, and the user is told again"))
           ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
           (assert-equal (list text messages 'waiting)
                         (butlast (start-test--state conversation events))
                         "the message is neither in the transcript nor in the Conversation")
           ; IO-133: The events an Extension can follow, Each field: type
           (assert-equal '((unwritten waiting) (unwritten waiting))
                         (nthcdr told (funcall events))
                         "the event unwritten is told at each")
           ; UI-43: The reply where a transcript cannot be written
           (assert-equal reply (car (last (start-test--shown-of conversation)))
                         "what is read ends with the reply")
           (set-file-modes transcript #o644)
           ; UI-43: The reply where a transcript cannot be written
           (assert-equal reply (car (last (start-test--shown-of conversation)))
                         "the reply stays until something is written")
           (let ((sent (start-test--send conversation "Once more")))
             ; BR-50: A Conversation goes on only once its transcript is whole, Example 2
             (assert-equal (list 'written nil
                                 (list (append messages
                                               (list (start-test--message "user" "Once more")))))
                           sent
                           "the text sent then goes, once, and no other"))
           ; IO-153: What an Extension can do with a Conversation, Each field: written
           (assert-equal (start-test--sections
                          (append '(("user" "Inspect this project"))
                                  (and (= (car end) 1) '(("assistant" "Inspection complete")))
                                  '(("user" "Once more"))))
                         (start-test--transcript-of conversation)
                         "the transcript has each message once, in order")
           ; IO-153: What an Extension can do with a Conversation, Each field: shown
           (assert-equal '("user" . "Once more")
                         (car (last (start-test--shown-of conversation)))
                         "no reply is left")))))))

; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 2
; IO-133: The events an Extension can follow, the paragraph on the writer
(deftest raw-api-send-writes-what-the-transcript-lacks-first ()
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request events)
     (let ((transcript (emacs-as-harness--conversation-transcript conversation)))
       (set-file-modes transcript #o444)
       (start-test--messages
        (lambda () (funcall (nth 1 request) "Inspection complete" nil)))
       (set-file-modes transcript #o644)
       (let ((sent (start-test--send conversation "Go on")))
         ; BR-50: A Conversation goes on only once its transcript is whole, Example 2
         (assert-equal (list 'written
                             ; IO-133: The events an Extension can follow, the paragraph on the writer
                             (list (format "Answered: Inspect this project (%s)" transcript))
                             (list (list (start-test--message "user" "Inspect this project")
                                         (start-test--message "assistant" "Inspection complete")
                                         (start-test--message "user" "Go on"))))
                       sent
                       "the answer is sent with the message"))
       ; BR-50: A Conversation goes on only once its transcript is whole, Example 2
       (assert-equal (start-test--sections '(("user" "Inspect this project")
                                             ("assistant" "Inspection complete")
                                             ("user" "Go on")))
                     (start-test--transcript-of conversation)
                     "the answer is written, then the message")
       ; IO-133: The events an Extension can follow, the paragraph on the writer
       (assert-equal '((started running) (unwritten waiting) (answered waiting)
                       (message running))
                     (funcall events)
                     "the answer is told of before the Conversation runs")))))

; BR-50: A Conversation goes on only once its transcript is whole, Rule
; IO-133: The events an Extension can follow, Each field: type
; IO-153: What an Extension can do with a Conversation, Each field: running
(deftest raw-api-send-gives-way-to-a-message-sent-at-an-event ()
  (dolist (moment '(answered message))
    (start-test--call-with-conversation
     #o644
     (lambda (conversation request _)
       (let* ((transcript (emacs-as-harness--conversation-transcript conversation))
              (id (emacs-as-harness--conversation-session-id conversation))
              (inner nil)
              (requests nil)
              (emacs-as-harness-event-functions
               (list (lambda (event)
                       (when (and (eq (plist-get event :type) moment) (not inner))
                         (setq inner 'asked
                               inner (emacs-as-harness-send-message id "From within")))))))
         (set-file-modes transcript #o444)
         (start-test--messages
          (lambda () (funcall (nth 1 request) "Inspection complete" nil)))
         (set-file-modes transcript #o644)
         (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                    (lambda (messages &rest _)
                      (push (mapcar (lambda (message) (cdr (assq 'content message))) messages)
                            requests)
                      #'ignore)))
           (let ((outer nil))
             (start-test--messages
              (lambda () (setq outer (emacs-as-harness-send-message id "Go on"))))
             (let ((asked (if (eq moment 'answered)
                              '("From within")
                            '("Go on"))))
               ; IO-153: What an Extension can do with a Conversation, Each field: running
               (assert-equal (if (eq moment 'answered) '(running written) '(written running))
                             (list outer inner)
                             (format "one of the two goes: %s" moment))
               ; BR-50: A Conversation goes on only once its transcript is whole, Rule
               (assert-equal (list (append '("Inspect this project" "Inspection complete") asked))
                             requests
                             (format "one request is made: %s" moment))
               ; IO-153: What an Extension can do with a Conversation, Each field: written
               (assert-equal (start-test--sections
                              (append '(("user" "Inspect this project")
                                        ("assistant" "Inspection complete"))
                                      (list (cons "user" asked))))
                             (start-test--transcript-of conversation)
                             (format "no message is written twice: %s" moment))))))))))

; UC-108: Follow several Conversations at once, Main success scenario steps 3 and 4
; IO-153: What an Extension can do with a Conversation, Format and Each field: written
; DD-25: Conversation status, running
(deftest raw-api-send-returns-without-waiting ()
  (dolist (before '(answered failed))
    (start-test--call-with-conversation
     #o644
     (lambda (conversation request events)
       (start-test--messages
        (lambda ()
          (if (eq before 'answered)
              (funcall (nth 1 request) "Inspection complete" nil)
            (funcall (nth 2 request) "HTTP 500"))))
       (let ((sent (start-test--send conversation (propertize "Go on" 'face 'bold))))
         ; IO-153: What an Extension can do with a Conversation, Each field: written
         (assert-equal '(written nil) (butlast sent) "no answer is awaited, and nothing is said"))
       ; DD-25: Conversation status, running
       (assert-equal '(message running) (car (last (funcall events)))
                     "the message is told, and the Conversation runs")
       ; IO-153: What an Extension can do with a Conversation, Each field: shown
       (assert-equal (append '(("user" . "Inspect this project"))
                             (and (eq before 'answered) '(("assistant" . "Inspection complete")))
                             '(("user" . "Go on")))
                     (start-test--shown-of conversation)
                     "no reply that there was no answer is left")
       ; IO-153: What an Extension can do with a Conversation, Each field: content
       (assert-equal nil (text-properties-at
                          0 (cdr (assq 'content
                                       (car (last (emacs-as-harness--conversation-messages
                                                   conversation))))))
                     "the message is the text alone")))))

; UC-110: Get the model's answer in a Conversation, Extension 1b
(deftest raw-api-send-uses-nothing-of-an-earlier-request ()
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request events)
     (start-test--messages
      (lambda () (emacs-as-harness--stop conversation)))
     ; IO-153: What an Extension can do with a Conversation, Each field: written
     (assert-equal 'written (car (start-test--send conversation "Go on"))
                   "the further message goes")
     (let ((state (start-test--state conversation events)))
       (start-test--messages
        (lambda ()
          (funcall (nth 1 request) "Too late" nil)
          (funcall (nth 2 request) "HTTP 500")))
       ; UC-110: Get the model's answer in a Conversation, Extension 1b
       (assert-equal state (start-test--state conversation events)
                     "what arrives for the request that was stopped is not used")))))

; ADR-5: Send provider requests asynchronously, Decision
; UC-110: Get the model's answer in a Conversation, Extension 3d
(deftest raw-api-send-guards-the-sending ()
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request events)
     (let ((id (emacs-as-harness--conversation-session-id conversation))
           (held nil))
       (start-test--messages
        (lambda ()
          (funcall (nth 1 request) "Inspection complete" nil)
          (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                     (lambda (&rest _)
                       (setq held inhibit-quit)
                       (error "Broken"))))
            ; IO-153: What an Extension can do with a Conversation, Each field: written
            (assert-equal 'written (emacs-as-harness-send-message id "Go on")
                          "the message is written, also where the run has ended"))))
       ; ADR-5: Send provider requests asynchronously, Decision
       (assert-equal t held "a quit does not end the sending halfway")
       ; UC-110: Get the model's answer in a Conversation, Extension 3d
       (assert-equal '(failed "error in the harness: Broken")
                     (list (emacs-as-harness--conversation-status conversation)
                           (emacs-as-harness--conversation-reason conversation))
                     "the run ends where the harness fails")))))

(defconst start-test--interrupted
  "no result: the Tool call was interrupted, and may or may not have been carried out")

(defun start-test--call (operation type &optional text)
  "The Tool message of TYPE for OPERATION with TEXT, as the transcript has it."
  (pcase type
    ('request (format "{\"type\":\"request\",\"operation\":\"%s\",\"arguments\":{}}" operation))
    ('result (format "{\"type\":\"result\",\"operation\":\"%s\",\"content\":\"text\"}" operation))
    ('error (format "{\"type\":\"error\",\"operation\":\"%s\",\"message\":\"%s\"}"
                    operation (or text start-test--interrupted)))))

(defun start-test--calls (&rest calls)
  "The tool_calls of a response with CALLS, each an id and an operation."
  (concat "[" (mapconcat (lambda (call)
                           (format "{\"id\":\"%s\",\"function\":{\"name\":\"%s\",\"arguments\":\"{}\"}}"
                                   (car call) (cadr call)))
                         calls ",")
          "]"))

(defun start-test--resume (moment function)
  "Break a Conversation off among its Tool calls, and call FUNCTION.
The model requests the Tools `one' and `two'. At MOMENT the Conversation is
stopped, or its transcript made read-only: `working', as the first Tool works;
`tool-requested' or `tool-returned', by a function that follows that event;
`response', before the calls can be written; `result', before the first result
can be; `request', before the second request can be. At `done' it is stopped once
both have results, and at `reused' the model requests `one' as call_1, and then
`two' as call_1 again, which the user stops as it works. FUNCTION is called with
the Conversation, the transcript writable again, with what gives each event as a
list of its type and operation, what gives the operations carried out, and what
gives the late results."
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request _)
     (let* ((transcript (emacs-as-harness--conversation-transcript conversation))
            (read-only (lambda () (set-file-modes transcript #o444)))
            (stop (lambda () (emacs-as-harness--stop conversation)))
            (called nil)
            (give nil)
            (events nil)
            (broken nil)
            (next nil)
            (emacs-as-harness--tools nil)
            (emacs-as-harness-enabled-tools '("one" "two"))
            (emacs-as-harness-event-functions
             (list (lambda (event)
                     (push (list (plist-get event :type) (plist-get event :operation))
                           events)
                     (when (and (not broken) (eq (plist-get event :type) moment)
                                (memq moment '(tool-requested tool-returned)))
                       (setq broken t)
                       (funcall stop))
                     (when (and (eq moment 'request) (not broken)
                                (eq (plist-get event :type) 'tool-returned))
                       (setq broken t)
                       (funcall read-only))))))
       (dolist (name '("one" "two"))
         (emacs-as-harness-define-tool name
           :description "d" :effect 'reads
           :function (lambda (_ _ end)
                       (push name called)
                       (when (and (eq moment 'result) (equal name "one"))
                         (funcall read-only))
                       (if (or (and (eq moment 'working) (equal name "one"))
                               (and (eq moment 'reused) (equal name "two")))
                           (setq give end)
                         (funcall end '(result "text"))))))
       (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                  (lambda (_ on-answer &rest _) (setq next on-answer) #'ignore)))
         (when (eq moment 'response)
           (funcall read-only))
         (start-test--messages
          (lambda ()
            (funcall (nth 1 request) nil
                     (json-parse-string
                      (if (eq moment 'reused)
                          (start-test--calls '("call_1" "one"))
                        (start-test--calls '("call_1" "one") '("call_2" "two")))))
            (start-test--wait)
            (when (eq moment 'reused)
              (funcall next nil (json-parse-string (start-test--calls '("call_1" "two"))))
              (start-test--wait))
            (when (memq moment '(working done reused))
              (funcall stop)))))
       (set-file-modes transcript #o644)
       (setq events nil)
       (funcall function conversation
                (lambda () (reverse events))
                (lambda () (reverse called))
                (lambda ()
                  (when give
                    (funcall give '(result "too late"))
                    (start-test--wait))))))))

(defun start-test--tool-contents (messages)
  "What MESSAGES, as sent, have of each: a role, with a call's id and content."
  (mapcar (lambda (message)
            (if (equal (cdr (assq 'role message)) "tool")
                (list "tool" (cdr (assq 'tool_call_id message)) (cdr (assq 'content message)))
              (list (cdr (assq 'role message)))))
          messages))

(defun start-test--resumed (moment)
  "Break a Conversation off at MOMENT, as `start-test--resume' gives, then send
it a message. Give what was returned, the events of the sending, the transcript's
tool calls, what was sent, and the operations carried out."
  (let ((found nil))
    (start-test--resume
     moment
     (lambda (conversation events called late)
       (let* ((sent (start-test--send conversation "Go on"))
              (told (funcall events)))
         (funcall late)
         (let ((text (start-test--transcript-of conversation)))
           (setq found
                 (list (car sent)
                       told
                       (substring text (string-search "* Tool calls\n" text))
                       (mapcar #'start-test--tool-contents (nth 2 sent))
                       (funcall called)
                       (start-test--sections
                        (list (list "user" "Go on")))
                       (and (string-search (concat (emacs-as-harness-test--message "user" "Go on")
                                                   "* Tool calls\n")
                                           text)
                            t)))))))
    found))

(defun start-test--answered (calls)
  "What is sent after CALLS, each an id and a message, for the calls of one
response each."
  (mapcar (lambda (call) (list "tool" (car call) (cadr call))) calls))

(defun start-test--tool-section (calls)
  "The sections of a transcript from its Tool calls CALLS on."
  (let ((text (start-test--sections nil calls)))
    (substring text (string-search "* Tool calls\n" text))))

(defun start-test--check-resumed (moment told one two called)
  "Check a message sent after a break at MOMENT, with TOLD the events, ONE and
TWO the types of what ends each call, and CALLED the operations carried out."
  (pcase-let* ((`(,given ,events ,calls ,sent ,carried ,_ ,last) (start-test--resumed moment))
               (ends (list (list "call_1" (start-test--call "one" one))
                           (list "call_2" (start-test--call "two" two)))))
    ; IO-153: What an Extension can do with a Conversation, Each field: written
    (assert-equal 'written given (format "the message goes: %s" moment))
    ; IO-133: The events an Extension can follow, Each field: type
    (assert-equal told events (format "the events of the sending: %s" moment))
    ; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
    (assert-equal (start-test--tool-section
                   (list (list "call_1" (start-test--call "one" 'request))
                         (car ends)
                         (list "call_2" (start-test--call "two" 'request))
                         (cadr ends)))
                  calls
                  (format "one request and one end for each call: %s" moment))
    ; BR-54: Every Tool call has an answer before the model is sent more, Rule
    (assert-equal (list (append '(("user") ("assistant"))
                                (start-test--answered ends)
                                '(("user"))))
                  sent
                  (format "the model is sent each end, and then the message: %s" moment))
    ; BR-54: Every Tool call has an answer before the model is sent more, Rule
    (assert-equal called carried (format "no operation is carried out then: %s" moment))
    ; IO-153: What an Extension can do with a Conversation, Each field: written
    (assert-equal t last (format "the message is in the transcript: %s" moment))))

; UC-110: Get the model's answer in a Conversation, Extension 1d
; BR-54: Every Tool call has an answer before the model is sent more, Rule and Examples 1 and 2
; IO-106: Tool interaction messages, Each field: message
(deftest raw-api-send-gives-each-interrupted-call-its-error ()
  (let ((both '((tool-returned "one") (tool-requested "two") (tool-returned "two")
                (message nil))))
    (start-test--check-resumed 'working both 'error 'error '("one"))
    (start-test--check-resumed 'tool-requested both 'error 'error nil)
    (start-test--check-resumed
     'tool-returned '((tool-requested "two") (tool-returned "two") (message nil))
     'result 'error '("one"))
    ; BR-54: Every Tool call has an answer before the model is sent more, Example 4
    (start-test--check-resumed 'done '((message nil)) 'result 'result '("one" "two"))))

; BR-50: A Conversation goes on only once its transcript is whole, Example 2
; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
(deftest raw-api-send-writes-no-request-twice ()
  (start-test--check-resumed
   'response
   '((tool-requested "one") (tool-returned "one") (tool-requested "two") (tool-returned "two")
     (message nil))
   'error 'error nil)
  (start-test--check-resumed
   'result
   '((tool-returned "one") (tool-requested "two") (tool-returned "two") (message nil))
   'result 'error '("one"))
  (start-test--check-resumed
   'request
   '((tool-requested "two") (tool-returned "two") (message nil))
   'result 'error '("one")))

; UC-110: Get the model's answer in a Conversation, Extension 1d
; IO-146: OpenAI-style raw API interaction messages, Request mapping and Result, refusal, and error mapping
(deftest raw-api-send-answers-a-call-whose-id-was-used-before ()
  (pcase-let ((`(,given ,events ,calls ,sent ,carried ,_ ,_) (start-test--resumed 'reused)))
    ; IO-153: What an Extension can do with a Conversation, Each field: written
    (assert-equal 'written given)
    ; IO-133: The events an Extension can follow, Each field: type
    (assert-equal '((tool-returned "two") (message nil)) events)
    ; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
    (assert-equal (start-test--tool-section
                   (list (list "call_1" (start-test--call "one" 'request))
                         (list "call_1" (start-test--call "one" 'result))
                         (list "call_1" (start-test--call "two" 'request))
                         (list "call_1" (start-test--call "two" 'error))))
                  calls
                  "the later call gets its error")
    ; BR-54: Every Tool call has an answer before the model is sent more, Rule
    (assert-equal (list (list '("user") '("assistant")
                              (list "tool" "call_1" (start-test--call "one" 'result))
                              '("assistant")
                              (list "tool" "call_1" (start-test--call "two" 'error))
                              '("user")))
                  sent)
    ; BR-54: Every Tool call has an answer before the model is sent more, Rule
    (assert-equal '("one" "two") carried)))

; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 4
; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
(deftest raw-api-send-writes-the-errors-once-the-transcript-can-be-written ()
  (start-test--resume
   'working
   (lambda (conversation events _ _)
     (let ((transcript (emacs-as-harness--conversation-transcript conversation)))
       (set-file-modes transcript #o444)
       (let ((sent (start-test--send conversation "Too soon")))
         ; BR-50: A Conversation goes on only once its transcript is whole, Rule
         (assert-equal (list 'unwritten
                             (list (format "Not written: Inspect this project (%s)" transcript))
                             nil)
                       sent
                       "nothing is sent"))
       ; IO-133: The events an Extension can follow, Each field: type
       (assert-equal '((unwritten nil)) (funcall events))
       (set-file-modes transcript #o644)
       ; IO-153: What an Extension can do with a Conversation, Each field: written
       (assert-equal 'written (car (start-test--send conversation "Go on")))
       (let ((text (start-test--transcript-of conversation)))
         ; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
         (assert-equal (start-test--tool-section
                        (list (list "call_1" (start-test--call "one" 'request))
                              (list "call_1" (start-test--call "one" 'error))
                              (list "call_2" (start-test--call "two" 'request))
                              (list "call_2" (start-test--call "two" 'error))))
                       (substring text (string-search "* Tool calls\n" text))
                       "each is written once")
         ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
         (assert-equal nil (string-search "Too soon" text)
                       "the message that could not be sent is nowhere"))))))

; IO-133: The events an Extension can follow, Each field: type
; IO-153: What an Extension can do with a Conversation, Each field: running
(deftest raw-api-send-gives-way-to-a-message-sent-at-an-error ()
  (dolist (moment '(tool-requested tool-returned))
    (start-test--resume
     'working
     (lambda (conversation _ _ _)
       (let* ((inner nil)
              (emacs-as-harness-event-functions
               (append emacs-as-harness-event-functions
                       (list (lambda (event)
                               (when (and (eq (plist-get event :type) moment) (not inner))
                                 (setq inner 'asked
                                       inner (emacs-as-harness-send-message
                                              (plist-get event :session-id)
                                              "From within")))))))
              (sent (start-test--send conversation "Go on"))
              (text (start-test--transcript-of conversation)))
         ; IO-153: What an Extension can do with a Conversation, Each field: running
         (assert-equal '(running written 1) (list (car sent) inner (length (nth 2 sent)))
                       (format "the one sent from within goes: %s" moment))
         ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
         (assert-equal nil (string-search "Go on" text)
                       (format "the other is nowhere: %s" moment))
         ; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
         (assert-equal (start-test--tool-section
                        (list (list "call_1" (start-test--call "one" 'request))
                              (list "call_1" (start-test--call "one" 'error))
                              (list "call_2" (start-test--call "two" 'request))
                              (list "call_2" (start-test--call "two" 'error))))
                       (substring text (string-search "* Tool calls\n" text))
                       (format "each is written once: %s" moment)))))))

; BR-53: A model that keeps requesting Tools is stopped, Rule and Example 3
; UC-108: Follow several Conversations at once, Main success scenario steps 3 and 4
; IO-146: OpenAI-style raw API interaction messages, Each field: messages
(deftest raw-api-send-may-take-as-many-requests-again ()
  (let ((emacs-as-harness-requests-per-message 2))
    (start-test--messages
     (lambda ()
       (start-test--call-after-turns
        (list (start-test--response nil '("call_1" "now"))
              (start-test--response nil '("call_2" "now"))
              (start-test--response nil '("call_3" "now"))
              (start-test--response "I looked"))
        (lambda (root &rest _)
          (let* ((id (caar emacs-as-harness--conversations))
                 (conversation (cdar emacs-as-harness--conversations)))
            ; BR-53: A model that keeps requesting Tools is stopped, Rule
            (assert-equal 'failed (emacs-as-harness--conversation-status conversation)
                          "the first message reaches the limit")
            ; IO-153: What an Extension can do with a Conversation, Each field: written
            (assert-equal 'written (emacs-as-harness-send-message id "Go on"))
            (start-test--wait-until
             (lambda () (not (memq (emacs-as-harness--conversation-status conversation)
                                   '(running asking))))
             5 "the further message to end")
            ; BR-53: A model that keeps requesting Tools is stopped, Example 3
            (assert-equal '(waiting t)
                          (list (emacs-as-harness--conversation-status conversation)
                                (and (nth 3 (doubles-requests)) t))
                          "the further message takes two requests again")
            (let ((sent (gethash "messages" (json-parse-string (nth 2 (doubles-requests))))))
              ; UC-108: Follow several Conversations at once, Main success scenario step 4
              (assert-equal '(("user" "Inspect this project") ("assistant") ("tool" "call_1")
                              ("assistant") ("tool" "call_2") ("user" "Go on"))
                            (mapcar (lambda (message)
                                      (pcase (gethash "role" message)
                                        ("user" (list "user" (gethash "content" message)))
                                        ("tool" (list "tool" (gethash "tool_call_id" message)))
                                        (role (list role))))
                                    (append sent nil))
                            "the provider gets the messages before it, and then this one"))
            ; IO-138: Canonical transcript message encoding, Format
            (assert-equal '("user" "assistant" "assistant" "user" "assistant" "assistant")
                          (start-test--roles conversation)
                          "the transcript holds the same, each once"))))))))

; BR-51: Nothing goes to another machine without the user's agreement, Rule and Example 5
(deftest raw-api-send-asks-again-before-another-machine ()
  (let* ((root (file-name-as-directory (make-temp-file "send-agree-" t)))
         (process-environment (cons (concat "HOME=" root) process-environment))
         (emacs-as-harness-session-root root)
         (emacs-as-harness-provider-endpoint "https://api.example.com/v1")
         (emacs-as-harness-model "test-model")
         (emacs-as-harness--conversations nil)
         (emacs-as-harness--context-lengths nil)
         (emacs-as-harness--held nil)
         (answer nil)
         (asked 0)
         (lists 0)
         (bodies nil))
    (unwind-protect
        (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Inspect this project"))
                  ((symbol-function 'emacs-as-harness--http-request)
                   (lambda (_ path body &rest _)
                     (if (equal path "/models") (setq lists (1+ lists)) (push body bodies))
                     #'ignore))
                  ((symbol-function 'yes-or-no-p)
                   (lambda (_) (setq asked (1+ asked)) answer)))
          (start-test--messages
           (lambda ()
             (let ((id (emacs-as-harness--start-conversation root)))
               ; BR-51: Nothing goes to another machine without the user's agreement, Example 5
               (assert-equal '(written 2 nil 0)
                             (list (emacs-as-harness-send-message id "Go on") asked bodies lists)
                             "the user is asked again, and on no nothing leaves")
               (setq answer t)
               ; BR-51: Nothing goes to another machine without the user's agreement, Rule
               (assert-equal '(written 3 1 1)
                             (list (emacs-as-harness-send-message id "Once more")
                                   asked (length bodies) lists)
                             "on yes one request leaves")
               ; BR-51: Nothing goes to another machine without the user's agreement, Rule
               (assert-equal '("Inspect this project" "Go on" "Once more")
                             (mapcar (lambda (message) (gethash "content" message))
                                     (append (gethash "messages"
                                                      (json-parse-string
                                                       (decode-coding-string (car bodies) 'utf-8)))
                                             nil))
                             "it has each message, once")))))
      (delete-directory root t))))

(defvar start-test--set-fails nil
  "Non-nil where `eah-test-asked' cannot be set")

(defcustom eah-test-asked 70
  "An option of the tests' own, to be changed by Approval."
  :type 'integer
  :set (lambda (symbol value)
         (when (eq start-test--set-fails 'throw)
           (throw 'start-test--left nil))
         (when start-test--set-fails
           (error "This option cannot be set now"))
         (set-default-toplevel-value symbol value))
  :group 'emacs)

(defun start-test--set-call (id target &optional value)
  "A Tool call ID of set_variable"
  (list id "set_variable"
        (json-serialize `((target . ,target) ,@(and value `((value . ,value)))))))

(defun start-test--ask (responses function)
  "Start a Conversation whose provider gives RESPONSES in turn and is offered
set_variable. Once it asks, or has its answer, call FUNCTION with its
session_id, the Project's root, and the events so far. Put back what the tests
set."
  (let ((start-test--more-tools (cons "set_variable" start-test--more-tools))
        (marks (copy-tree (get 'user 'theme-settings)))
        (kept (mapcar (lambda (symbol)
                        (list symbol (copy-tree (symbol-plist symbol))
                              (default-value symbol)))
                      '(eah-test-asked large-file-warning-threshold))))
    (unwind-protect
        (start-test--call-after-turns
         responses
         (lambda (root _ events &rest _)
           (funcall function (car (emacs-as-harness-conversations)) root events)))
      (pcase-dolist (`(,symbol ,plist ,value) kept)
        (set-default symbol value)
        (setplist symbol plist))
      (put 'user 'theme-settings marks))))

(defun start-test--asks (session-id)
  "The change the Conversation of SESSION-ID asks about"
  (plist-get (emacs-as-harness-conversation session-id) :asks))

(defun start-test--status (session-id)
  "The status of the Conversation of SESSION-ID"
  (plist-get (emacs-as-harness-conversation session-id) :status))

(defun start-test--wait-for-status (session-id status)
  "Wait until the Conversation of SESSION-ID has STATUS, and give its status"
  (start-test--wait-until (lambda () (eq (start-test--status session-id) status))
                          5 (format "status %s" status))
  (start-test--status session-id))

(defun start-test--approvals (root session-id)
  "The section Approvals of the transcript, each time written TIME"
  (let ((text (start-test--file-string (concat root session-id ".org"))))
    (replace-regexp-in-string
     "^:time: [0-9]\\{4\\}-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z$"
     ":time: TIME"
     (and (string-match "^\\* Approvals\n\\(\\(?:.*\n\\)*?\\)\\* Branches$" text)
          (match-string 1 text)))))

(defun start-test--entry (id target value answer before after)
  "The entry of the section Approvals, its time written TIME"
  (format (concat "** %s\n:PROPERTIES:\n:tool_call_id: %s\n"
                  ":asked: {\"type\":\"request\",\"operation\":\"set_variable\","
                  "\"arguments\":{\"target\":\"%s\",\"value\":\"%s\"}}\n"
                  ":answer: %s\n:time: TIME\n:before: %s\n:after: %s\n:END:\n")
          (capitalize answer) id target value answer before after))

(defun start-test--contents-sent (number)
  "The content of each Tool message in the request NUMBER"
  (when-let* ((body (nth (1- number) (doubles-requests))))
    (cl-loop for message across (gethash "messages" (json-parse-string body))
             when (equal (gethash "role" message) "tool")
             collect (gethash "content" message))))

(defconst start-test--change
  '(:operation "set_variable"
    :arguments (:target "eah-test-asked" :value "80")
    :before "70"
    :redefines nil)
  "The change `start-test--change-responses' asks about")

(defun start-test--change-responses ()
  "Responses whose first asks to set `eah-test-asked' to 80"
  (list (start-test--response nil (start-test--set-call "call_1" "eah-test-asked" "80"))
        (start-test--response "Done")))

; UC-64: Let a model change the running Emacs, Main success scenario
; IO-141: Canonical transcript Approval encoding, Format, Each field, and the paragraph on the writer
; BR-28: An Approval covers one exact change, Example 1
(deftest raw-api-start-asks-and-makes-an-approved-change ()
  (start-test--ask
   (start-test--change-responses)
   (lambda (session-id root events)
     (let ((entry (start-test--entry "call_1" "eah-test-asked" "80" "approved" "70" "80"))
           (change (start-test--asks session-id))
           (request (symbol-function 'emacs-as-harness--raw-api-request))
           (at-request nil))
       ; DD-25: Conversation status, asking
       ; IO-133: The events an Extension can follow, Each field: type, status
       (assert-equal '((status nil asking) asking)
                     (list (car (last events)) (start-test--status session-id))
                     "the Conversation asks, and its status is told of")
       ; IO-153: What an Extension can do with a Conversation, Each field: asks, operation, arguments, and before
       (assert-equal start-test--change change "the change is read")
       (assert-equal 70 eah-test-asked "nothing is changed before the Approval")
       (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                  (lambda (&rest arguments)
                    (setq at-request (start-test--approvals root session-id))
                    (apply request arguments))))
         (assert-equal t (emacs-as-harness-answer-change session-id change t)
                       "the change is answered"))
       (assert-equal 80 eah-test-asked "the change is made")
       (assert-equal entry at-request "the entry is written before the next request")
       ; BR-28: An Approval covers one exact change, Example 1
       (assert-equal nil (emacs-as-harness-answer-change session-id change t)
                     "a second answer with the same change does nothing")
       (assert-equal 'waiting (start-test--wait-for-status session-id 'waiting))
       (assert-equal entry (start-test--approvals root session-id) "one entry")
       (assert-equal '("{\"type\":\"result\",\"operation\":\"set_variable\",\"content\":\"70 → 80\"}")
                     (start-test--contents-sent 2)
                     "the model is told")))))

; UC-64: Let a model change the running Emacs, Extension 3a
; IO-141: Canonical transcript Approval encoding, Each field: after
; IO-106: Tool interaction messages, Each field: reason
(deftest raw-api-start-changes-nothing-where-the-user-refuses ()
  (start-test--ask
   (start-test--change-responses)
   (lambda (session-id root _)
     (assert-equal t (emacs-as-harness-answer-change
                      session-id (start-test--asks session-id) nil))
     (assert-equal 'waiting (start-test--wait-for-status session-id 'waiting))
     (assert-equal 70 eah-test-asked "the value stays")
     (assert-equal (start-test--entry "call_1" "eah-test-asked" "80" "refused" "70" "70")
                   (start-test--approvals root session-id)
                   "the transcript says so")
     (assert-equal '("{\"type\":\"refusal\",\"operation\":\"set_variable\",\"reason\":\"the user did not approve this change\"}")
                   (start-test--contents-sent 2)
                   "the next request says so"))))

; BR-28: An Approval covers one exact change, Example 3
; IO-141: Canonical transcript Approval encoding, the paragraph on the writer
(deftest raw-api-start-asks-again-where-the-value-changed-meanwhile ()
  (start-test--ask
   (start-test--change-responses)
   (lambda (session-id root _)
     (let ((change (start-test--asks session-id)))
       (set-default 'eah-test-asked 72)
       (assert-equal nil (emacs-as-harness-answer-change session-id change t)
                     "the Approval is of another change")
       (assert-equal 72 eah-test-asked "nothing is changed")
       (assert-equal "" (start-test--approvals root session-id) "nothing is written")
       (assert-equal '(asking "72")
                     (list (start-test--status session-id)
                           (plist-get (start-test--asks session-id) :before))
                     "the Conversation still asks, with the value there now")))))

; UC-64: Let a model change the running Emacs, Extension 3c
; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
(deftest raw-api-start-gives-the-model-the-error-of-an-approved-change ()
  (start-test--ask
   (start-test--change-responses)
   (lambda (session-id root _)
     (let ((start-test--set-fails t))
       (assert-equal t (emacs-as-harness-answer-change
                        session-id (start-test--asks session-id) t)))
     (assert-equal 'waiting (start-test--wait-for-status session-id 'waiting))
     (assert-equal (start-test--entry "call_1" "eah-test-asked" "80" "approved" "70" "70")
                   (start-test--approvals root session-id)
                   "the Approval is kept, with the value there then")
     (assert-equal '("{\"type\":\"error\",\"operation\":\"set_variable\",\"message\":\"This option cannot be set now\"}")
                   (start-test--contents-sent 2)
                   "the model gets the error"))))

; UC-64: Let a model change the running Emacs, Main success scenario step 3
; IO-141: Canonical transcript Approval encoding, Each field
(deftest raw-api-start-keeps-the-approval-where-the-setter-leaves-by-throw ()
  (start-test--ask
   (start-test--change-responses)
   (lambda (session-id root _)
     (let ((start-test--set-fails 'throw))
       (catch 'start-test--left
         (emacs-as-harness-answer-change
          session-id (start-test--asks session-id) t)))
     (assert-equal 'waiting (start-test--wait-for-status session-id 'waiting))
     (assert-equal (start-test--entry "call_1" "eah-test-asked" "80" "approved" "70" "70")
                   (start-test--approvals root session-id)
                   "the Approval is kept")
     (assert-equal '("{\"type\":\"error\",\"operation\":\"set_variable\",\"message\":\"the Tool gave no result\"}")
                   (start-test--contents-sent 2)
                   "the model is told"))))

; BR-49: A request to a Tool is checked whole before the user is asked, Example 2
; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Example 3
; IO-108: Arguments and results of the Tools that change Emacs, the paragraph on the writer
(deftest raw-api-start-asks-nothing-of-a-request-with-a-fault-or-to-another-tool ()
  (let ((emacs-as-harness--tools (copy-alist emacs-as-harness--tools))
        (start-test--more-tools '("eah_test_change"))
        (changed nil))
    (emacs-as-harness-define-tool "eah_test_change"
      :description "Change" :effect 'changes-emacs
      :function (lambda (&rest _) (setq changed t)))
    (start-test--ask
     (list (start-test--response nil
                                 (start-test--set-call "call_1" "eah-test-asked")
                                 (start-test--set-call "call_2" "before-save-hook" "nil")
                                 '("call_3" "eah_test_change"))
           (start-test--response "Done"))
     (lambda (session-id root events)
       (assert-equal nil (seq-filter (lambda (event) (eq (nth 2 event) 'asking)) events)
                     "the user is asked nothing")
       (assert-equal
        '("{\"type\":\"error\",\"operation\":\"set_variable\",\"message\":\"missing argument: value\"}"
          "{\"type\":\"error\",\"operation\":\"set_variable\",\"message\":\"before-save-hook cannot be set\"}"
          "{\"type\":\"refusal\",\"operation\":\"eah_test_change\",\"reason\":\"the user did not approve this change\"}")
        (start-test--contents-sent 2))
       (assert-equal (list nil "" nil)
                     (list changed (start-test--approvals root session-id)
                           (start-test--asks session-id)))))))

; UC-110: Get the model's answer in a Conversation, Extension 1b
(deftest raw-api-start-changes-nothing-once-stopped-while-it-asks ()
  (start-test--ask
   (start-test--change-responses)
   (lambda (session-id root _)
     (let ((change (start-test--asks session-id)))
       (assert-equal t (emacs-as-harness-stop-conversation session-id))
       (assert-equal nil (start-test--asks session-id) "the question is gone")
       (assert-equal nil (emacs-as-harness-answer-change session-id change t))
       (start-test--wait)
       (assert-equal '(70 waiting "")
                     (list eah-test-asked (start-test--status session-id)
                           (start-test--approvals root session-id)))))))

; UC-64: Let a model change the running Emacs, "The change is made, and the model is told"
(deftest raw-api-start-changes-a-variable-the-harness-binds-around-a-tool ()
  (start-test--ask
   (list (start-test--response
          nil (start-test--set-call "call_1" "large-file-warning-threshold" "5"))
         (start-test--response "Done"))
   (lambda (session-id _ _)
     (assert-equal t (emacs-as-harness-answer-change
                      session-id (start-test--asks session-id) t))
     (assert-equal 'waiting (start-test--wait-for-status session-id 'waiting))
     (assert-equal 5 large-file-warning-threshold
                   "the change stands once the Conversation has gone on"))))

; UC-64: Let a model change the running Emacs, Extension 3c
; IO-141: Canonical transcript Approval encoding, Each field: after
; UI-173: The view of one Conversation, case 3
(deftest raw-api-start-changes-nothing-while-the-variable-is-bound-by-a-let ()
  (pcase-dolist (`(,symbol ,value ,bound)
                 '((eah-test-asked "80" 1)
                   (large-file-warning-threshold "5" nil)))
    (start-test--ask
     (list (start-test--response
            nil (start-test--set-call "call_1" (symbol-name symbol) value))
           (start-test--response "Done"))
     (lambda (session-id root _)
       (let* ((before (default-value symbol))
              (change (start-test--asks session-id)))
         (cl-progv (list symbol) (list (or bound before))
           (assert-equal t (emacs-as-harness-answer-change session-id change t)))
         (assert-equal 'waiting (start-test--wait-for-status session-id 'waiting))
         (assert-equal before (default-value symbol) "the value stays")
         (assert-equal
          (list (start-test--entry "call_1" symbol value "approved" before before)
                (list (format "{\"type\":\"error\",\"operation\":\"set_variable\",\"message\":\"%s is in use by a running command\"}"
                              symbol))
                (format "set_variable %s in every Buffer without its own value: %s → %s, failed"
                        symbol before value))
          (list (start-test--approvals root session-id)
                (start-test--contents-sent 2)
                (cl-loop for item in (plist-get (emacs-as-harness-conversation session-id)
                                                :shown)
                         when (eq (car-safe item) :change)
                         return (plist-get item :line)))))))))

; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 2
; UC-110: Get the model's answer in a Conversation, Extension 3b
(deftest raw-api-start-waits-where-the-approval-cannot-be-written ()
  (start-test--ask
   (start-test--change-responses)
   (lambda (session-id root _)
     (let ((write (symbol-function 'emacs-as-harness--write))
           (writes 0)
           (events nil))
       (let ((emacs-as-harness-event-functions
              (list (lambda (event) (push (plist-get event :type) events)))))
         (cl-letf (((symbol-function 'emacs-as-harness--write)
                    (lambda (&rest arguments)
                      (and (< 1 (cl-incf writes)) (apply write arguments)))))
           (emacs-as-harness-answer-change session-id (start-test--asks session-id) t))
         (assert-equal '((unwritten) waiting nil "")
                       (list events
                             (start-test--status session-id)
                             (start-test--contents-sent 2)
                             (start-test--approvals root session-id))
                       "told once, and nothing more is sent"))
       (assert-equal 'written (emacs-as-harness-send-message session-id "Go on"))
       (assert-equal 'waiting (start-test--wait-for-status session-id 'waiting))
       (assert-equal
        (list (start-test--entry "call_1" "eah-test-asked" "80" "approved" "70" "80")
              '("{\"type\":\"result\",\"operation\":\"set_variable\",\"content\":\"70 → 80\"}"))
        (list (start-test--approvals root session-id)
              (start-test--contents-sent 2))
        "the next message writes the Approval and the result")))))

; BR-29: The running Emacs is changed by one Conversation at a time, Example 1
(deftest raw-api-start-leaves-the-first-asking-where-the-second-is-approved ()
  (let ((responses (start-test--change-responses)))
    (start-test--ask
     (list (car responses) (car responses) (cadr responses))
     (lambda (first root _)
       (let ((second (cl-letf (((symbol-function 'read-string)
                                (lambda (&rest _) "Set it too")))
                       (emacs-as-harness--start-conversation root))))
         (assert-equal 'asking (start-test--wait-for-status second 'asking))
         (assert-equal t (emacs-as-harness-answer-change
                          second (start-test--asks second) t))
         (assert-equal 'waiting (start-test--wait-for-status second 'waiting))
         (assert-equal (list 80 'asking "80" "")
                       (list eah-test-asked
                             (start-test--status first)
                             (plist-get (start-test--asks first) :before)
                             (start-test--approvals root first))
                       "the change is made, and the first still asks"))))))

(defun start-test--read-back (session-id root)
  "What the transcript of SESSION-ID gives, and what its Conversation holds"
  (let ((conversation (cdr (assoc session-id emacs-as-harness--conversations)))
        (read (emacs-as-harness--read-transcript (concat root session-id ".org"))))
    (list (prin1-to-string read)
          (prin1-to-string
           (list :root (emacs-as-harness--conversation-root conversation)
                 :buffer nil :file nil
                 ; IO-147: Canonical Org transcript encoding, Each section: PROVIDER
                 :provider (emacs-as-harness--conversation-last-provider conversation)
                 :messages (emacs-as-harness--conversation-messages conversation)
                 :requested (emacs-as-harness--conversation-requested conversation)
                 :approved (emacs-as-harness--conversation-approved conversation))))))

; UC-109: Resume a conversation, Main success scenario step 2
; IO-138: Canonical transcript message encoding, Format and Each field
; IO-140: Canonical transcript Tool call encoding, Format, Each field, and the paragraph on the writer
; IO-146: OpenAI-style raw API interaction messages, Each field: tool_calls and tool_call_id
; IO-141: Canonical transcript Approval encoding, Format
(deftest raw-api-start-reads-a-transcript-back ()
  (let* ((text "  spaces around  \n:END:\n* Messages\n\ttab \\ \"quoted\" 日本 💡\n")
         (start-test--agents text))
    (start-test--call-after-turns
     (list (start-test--response text '("call_1" "gone"))
           (start-test--response nil '("call_1" "now"))
           (start-test--response text))
     (lambda (root &rest _)
       (let ((both (start-test--read-back (car (emacs-as-harness-conversations)) root)))
         (assert-equal (cadr both) (car both)
                       "the root and messages are the Conversation's own")))))
  (start-test--ask
   (start-test--change-responses)
   (lambda (session-id root _)
     (emacs-as-harness-answer-change session-id (start-test--asks session-id) t)
     (start-test--wait-for-status session-id 'waiting)
     (assert-equal t (string-prefix-p "** Approved\n:PROPERTIES:" (start-test--approvals root session-id))
                   "the transcript holds an Approval")
     (let ((both (start-test--read-back session-id root)))
       (assert-equal (cadr both) (car both) "an Approval is passed over")))))

(defun start-test--read-ended (requests)
  "Write a transcript as far as REQUESTS of the two of its last response, and read it"
  (let* ((root (file-name-as-directory (make-temp-file "start-read-" t)))
         (emacs-as-harness-session-root root)
         (calls (json-parse-string
                 (concat "[{\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"now\",\"arguments\":\"{}\"}},"
                         "{\"id\":\"d\",\"type\":\"function\",\"function\":{\"name\":\"now\",\"arguments\":\"{}\"}}]"))))
    (unwind-protect
        (let ((path (emacs-as-harness--write-canonical-transcript "ses_1" root)))
          (emacs-as-harness--append-message path "user" "hi")
          (emacs-as-harness--append-message path "assistant" nil calls)
          (dotimes (index requests)
            (emacs-as-harness--append-tool-message
             path (gethash "id" (aref calls index))
             "{\"type\":\"request\",\"operation\":\"now\",\"arguments\":{}}"))
          (let ((read (emacs-as-harness--read-transcript path)))
            (list (mapcar (lambda (message) (cdr (assq 'role message)))
                          (plist-get read :messages))
                  (plist-get read :requested)
                  (plist-get read :fault))))
      (delete-directory root t))))

; UC-109: Resume a conversation, Main success scenario step 2
; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
; BR-54: Every Tool call has an answer before the model is sent more, Example 3
(deftest raw-api-start-reads-a-transcript-that-emacs-left ()
  (assert-equal '(("user" "assistant") 1 nil) (start-test--read-ended 1)
                "the first request is in the transcript, and neither call has an answer")
  (assert-equal '(("user" "assistant") 0 nil) (start-test--read-ended 0)
                "no request is in the transcript"))

; UC-109: Resume a conversation, Main success scenario step 2
; IO-138: Canonical transcript message encoding, Format, old-message
; IO-140: Canonical transcript Tool call encoding, Format
(deftest raw-api-start-reads-a-long-first-drawer ()
  (let* ((root (file-name-as-directory (make-temp-file "start-long-" t)))
         (emacs-as-harness-session-root root)
         (long (make-string 1000000 ?x)))
    (unwind-protect
        (let ((message (emacs-as-harness--write-canonical-transcript "ses_1" root))
              (request (emacs-as-harness--write-canonical-transcript "ses_2" root))
              (call (concat "{\"type\":\"request\",\"operation\":\"now\",\"arguments\":{\"x\":\""
                            long "\"}}")))
          (emacs-as-harness--append-message message "user" long)
          (emacs-as-harness--append-message request "user" "hi")
          (emacs-as-harness--append-message
           request "assistant" nil
           (json-parse-string
            "[{\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"now\",\"arguments\":\"{}\"}}]"))
          (emacs-as-harness--append-tool-message request "c" call)
          (let ((read (emacs-as-harness--read-transcript message)))
            (assert-equal (list nil t)
                          (list (plist-get read :fault)
                                (equal long (cdr (assq 'content (car (plist-get read :messages))))))
                          "a long first message is read back"))
          (let ((read (emacs-as-harness--read-transcript request)))
            (assert-equal '(nil 1)
                          (list (plist-get read :fault) (plist-get read :requested))
                          "a long first Tool request is read back")))
      (delete-directory root t))))

; IO-138: Canonical transcript message encoding, Format
; IO-146: OpenAI-style raw API interaction messages, Each field: content
(deftest raw-api-start-writes-what-the-model-got ()
  (let* ((root (file-name-as-directory (make-temp-file "start-chars-" t)))
         (emacs-as-harness-session-root root)
         (texts (mapcar (lambda (character) (string ?a character ?b))
                        (list #xd800 #xdfff #x110000 #x3fff7f #x3fff80 #x3fffe9))))
    (unwind-protect
        (let ((path (emacs-as-harness--write-canonical-transcript "ses_1" root)))
          (dolist (text texts)
            (emacs-as-harness--append-message path "user" text))
          (let ((read (emacs-as-harness--read-transcript path)))
            (assert-equal
             (list nil (make-list (length texts) "a\ufffdb"))
             (list (plist-get read :fault)
                   (mapcar (lambda (message) (cdr (assq 'content message)))
                           (plist-get read :messages)))
             "what is no Unicode character is written as it is sent")))
      (delete-directory root t))))

(defconst start-test--whole
  (concat "#+TITLE: Conversation\n#+PROJECT: /p/\n* Messages\n"
          ":PROPERTIES:\n:role: user\n:content: hi\n:END:\n"
          ":PROPERTIES:\n:role: assistant\n:tool_calls: [{\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"now\",\"arguments\":\"{}\"}}]\n:END:\n"
          ":PROPERTIES:\n:role: assistant\n:content: done\n:END:\n"
          "* Tool calls\n"
          ":PROPERTIES:\n:tool_call_id: c\n:message: {\"type\":\"request\",\"operation\":\"now\",\"arguments\":{}}\n:END:\n"
          ":PROPERTIES:\n:tool_call_id: c\n:message: {\"type\":\"result\",\"operation\":\"now\",\"content\":\"x\"}\n:END:\n"
          "* Approvals\n* Branches\n")
  "A transcript in its form")

; IO-147: Canonical Org transcript encoding, Format
; IO-138: Canonical transcript message encoding, Format and second Example
(defconst start-test--whole-headings
  (concat "#+TITLE: Conversation\n#+PROJECT: /p/\n#+STARTUP: showall\n* Messages\n"
          "** You\n:PROPERTIES:\n:role: user\n:END:\n#+begin_example\nhi\n#+end_example\n"
          "** Assistant\n:PROPERTIES:\n:role: assistant\n:snapshot: refs/x\n:END:\n#+begin_example\ndone\n#+end_example\n"
          "*** Thinking\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n#+begin_example\nhm\n#+end_example\n"
          "* Tool calls\n* Approvals\n* Branches\n\f\n")
  "A transcript in its form, its messages under headings")

; IO-146: OpenAI-style raw API interaction messages, Each field: reasoning_content
(defun start-test--thinking-response (content thinking &optional call)
  "A response with CONTENT and the fields THINKING, and a Tool call of `now'
with the id CALL where one is given."
  (decode-coding-string
   (json-serialize
    `((choices
       . [((message
            . ((role . "assistant") (content . ,(or content :null)) ,@thinking
               ,@(and call
                      `((tool_calls . [((id . ,call) (type . "function")
                                        (function (name . "now") (arguments . "{}")))]))))))])))
   'utf-8))

(defconst start-test--stream
  "HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\n\r\n"
  "The head of a response in pieces that ends with its connection")

(defun start-test--event (format &rest arguments)
  "The event of a piece that FORMAT and ARGUMENTS give"
  (concat "data: " (apply #'format format arguments) "\n\n"))

(defun start-test--piece (delta &optional finish)
  "The event of a piece with the fields DELTA, and the finish_reason FINISH"
  (start-test--event "{\"choices\":[{\"delta\":{%s}%s}]}" delta
                     (if finish (format ",\"finish_reason\":\"%s\"" finish) "")))

(defun start-test--breaking (responses)
  "RESPONSES, each the raw text of a response and \"close\" or \"hold\", as a
double gives them"
  (cl-loop for (text then) on responses by #'cddr
           collect (if (equal then "hold") (list text 'hold) (list text))))

(defun start-test--drawers (transcript)
  "The messages of TRANSCRIPT after the user's first, each as it stands there"
  (let ((messages (substring transcript
                             (+ (string-search "* Messages\n" transcript)
                                (length "* Messages\n"))
                             (string-search "* Tool calls\n" transcript))))
    (mapcar (lambda (message) (concat "** " message))
            (cddr (split-string messages "^\\*\\* ")))))

; UC-110: Get the model's answer in a Conversation, Extension 1e
; UI-156: The reply where the model provider gives no answer, cases 11 to 13
; IO-125: OpenAI-style raw API response in pieces, "A response that ends before either, with an error, or with an event out of this form, is cut off"
; IO-146: OpenAI-style raw API interaction messages, Each field: error, finish_reason, and stream
; BR-87: A model's message counts only once it is whole, Rule and Example 1
; BR-17: User source state changes only by a change the user approved
(deftest raw-api-start-keeps-what-came-of-a-message-cut-off ()
  (let* ((stream start-test--stream)
         (t1 (start-test--piece "\"content\":\"t\""))
         (stop (start-test--piece "" "stop"))
         (length (start-test--piece "" "length"))
         (usage (start-test--event "{\"choices\":[],\"usage\":{\"total_tokens\":80}}"))
         (done (start-test--event "[DONE]"))
         (failure (start-test--event "{\"error\":{\"message\":\"no\"}}"))
         (call (start-test--piece "\"tool_calls\":[{\"index\":0,\"id\":\"c\",\"function\":{\"name\":\"now\",\"arguments\":\"{}\"}}]"))
         (change (start-test--piece "\"tool_calls\":[{\"index\":0,\"id\":\"c\",\"function\":{\"name\":\"set_variable\",\"arguments\":\"{\\\"target\\\":\\\"eah-test-asked\\\",\\\"value\\\":\\\"80\\\"}\"}}]"))
         (calls (start-test--piece "" "tool_calls"))
         (answer (emacs-as-harness-test--message "assistant" "t"))
         (cut (emacs-as-harness-test--message "assistant" "t" :cut-off t))
         (bare (emacs-as-harness-test--message "assistant" nil :cut-off t))
         (short (lambda (text) (substring text 0 -1)))
         (said (lambda (reason) (format "The answer was cut off: %s." reason)))
         (unsaid (lambda (reason) (format "The model provider did not answer: %s." reason)))
         (none "(The model wrote no text.)")
         (number eah-test-asked))
    (pcase-dolist
        (`(,name ,limit ,responses ,status ,reason ,shown ,drawers ,called ,requests ,used)
         `(("a whole message" nil (,(concat stream t1 stop usage done) "close")
            waiting nil (("assistant" . "t")) (,answer) 0 1 80)
           ("[DONE], and held open" nil (,(concat stream t1 stop usage done) "hold")
            waiting nil (("assistant" . "t")) (,answer) 0 1 80)
           ("no [DONE], and held open" 1 (,(concat stream t1 stop usage) "hold")
            waiting nil (("assistant" . "t")) (,answer) 0 1 80)
           ("no usage" nil (,(concat stream t1 stop) "close")
            waiting nil (("assistant" . "t")) (,answer) 0 1 nil)
           ("the end" nil (,(concat stream t1) "close")
            failed "the connection ended"
            (("assistant" . "t") :cut-off ,(funcall said "the connection ended"))
            (,cut) 0 1 nil)
           ("silence" 1 (,(concat stream t1) "hold")
            failed "nothing came for 1 seconds"
            (("assistant" . "t") :cut-off ,(funcall said "nothing came for 1 seconds"))
            (,cut) 0 1 nil)
           ("an error" nil (,(concat stream t1 usage failure) "close")
            failed "no" (("assistant" . "t") :cut-off ,(funcall said "no")) (,cut) 0 1 80)
           ("an event out of its form" nil (,(concat stream t1 (start-test--event "{")) "close")
            failed "unreadable answer"
            (("assistant" . "t") :cut-off ,(funcall said "unreadable answer"))
            (,cut) 0 1 nil)
           ("the header, then the end" nil (,stream "close")
            failed "unreadable answer" (,(funcall unsaid "unreadable answer")) nil 0 1 nil)
           ("the header, then silence" 1 (,stream "hold")
            failed "no answer in 1 seconds"
            (,(funcall unsaid "no answer in 1 seconds")) nil 0 1 nil)
           ("an error alone" nil (,(concat stream failure) "close")
            failed "no" (,(funcall unsaid "no")) nil 0 1 nil)
           ("a role alone, and empty text"
            nil (,(concat stream (start-test--piece "\"role\":\"assistant\",\"content\":\"\"")) "close")
            failed "unreadable answer" (,(funcall unsaid "unreadable answer")) nil 0 1 nil)
           ("a Tool request, its finish_reason a byte short"
            nil (,(concat stream call (funcall short calls)) "close")
            failed "the connection ended"
            (:cut-off ,(funcall said "the connection ended")) (,bare) 0 1 nil)
           ("a change, its finish_reason a byte short"
            nil (,(concat stream change (funcall short calls)) "close")
            failed "the connection ended"
            (:cut-off ,(funcall said "the connection ended")) (,bare) 0 1 nil)
           ("a whole Tool request, then a message cut off"
            nil (,(concat stream call calls done) "close" ,(concat stream t1) "close")
            failed "the connection ended"
            ("now" ("assistant" . "t") :cut-off ,(funcall said "the connection ended"))
            (,(emacs-as-harness-test--message
               "assistant" nil :calls "[{\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"now\",\"arguments\":\"{}\"}}]")
             ,cut)
            1 2 nil)
           ("JSON, though asked for pieces"
            nil (,(doubles-response "200 OK" (start-test--response "t")
                                 "Content-Type: application/json")
                 "close")
            waiting nil (("assistant" . "t")) (,answer) 0 1 nil)
           ("JSON with an error in its choice"
            nil (,(doubles-response
                   "200 OK" "{\"choices\":[{\"message\":{\"content\":\"t\"},\"error\":{\"message\":\"no\"}}]}"
                   "Content-Type: application/json")
                 "close")
            failed "no" (("assistant" . "t") :cut-off ,(funcall said "no")) (,cut) 0 1 nil)
           ("status 500 with pieces"
            nil (,(doubles-response "500 No" "{\"error\":{\"message\":\"no\"}}"
                                 "Content-Type: text/event-stream")
                 "close")
            failed "HTTP 500: no" (,(funcall unsaid "HTTP 500: no")) nil 0 1 nil)
           ("length, then the usage" nil (,(concat stream t1 length usage done) "close")
            failed "the model ran out of tokens"
            (("assistant" . "t") :cut-off ,(funcall said "the model ran out of tokens"))
            (,cut) 0 1 80)
           ("length, then an error" nil (,(concat stream t1 length failure) "close")
            failed "the model ran out of tokens"
            (("assistant" . "t") :cut-off ,(funcall said "the model ran out of tokens"))
            (,cut) 0 1 nil)
           ("length, and held open" 1 (,(concat stream t1 length) "hold")
            failed "the model ran out of tokens"
            (("assistant" . "t") :cut-off ,(funcall said "the model ran out of tokens"))
            (,cut) 0 1 nil)
           ("a whole Tool request and length" nil (,(concat stream call length done) "close")
            failed "the model ran out of tokens"
            (:cut-off ,(funcall said "the model ran out of tokens")) (,bare) 0 1 nil)
           ("thinking and length"
            nil (,(concat stream (start-test--piece "\"reasoning_content\":\"v\"" "length") done) "close")
            waiting nil ((:thinking "v") ("assistant" . ,none))
            (,(emacs-as-harness-test--message "assistant" none :thinking "v")) 0 1 nil)
           ("thinking, then the end"
            nil (,(concat stream (start-test--piece "\"reasoning_content\":\"v\"")) "close")
            failed "the connection ended"
            ((:thinking "v") :cut-off ,(funcall said "the connection ended"))
            (,(emacs-as-harness-test--message "assistant" nil :thinking "v" :cut-off t)) 0 1 nil)
           ("abort after text" nil (,(concat stream t1 (start-test--piece "" "abort")) "close")
            failed "the provider broke it off"
            (("assistant" . "t") :cut-off ,(funcall said "the provider broke it off"))
            (,cut) 0 1 nil)
           ("abort alone" nil (,(concat stream (start-test--piece "" "abort")) "close")
            failed "the provider broke it off"
            (,(funcall unsaid "the provider broke it off")) nil 0 1 nil)
           ("a whole response with length"
            nil (,(doubles-response
                   "200 OK" "{\"choices\":[{\"finish_reason\":\"length\",\"message\":{\"content\":\"t\"}}],\"usage\":{\"total_tokens\":80}}"
                   "Content-Type: application/json")
                 "close")
            failed "the model ran out of tokens"
            (("assistant" . "t") :cut-off ,(funcall said "the model ran out of tokens"))
            (,cut) 0 1 80)
           ("thinking and empty text, and abort"
            nil (,(doubles-response
                   "200 OK" "{\"choices\":[{\"finish_reason\":\"abort\",\"message\":{\"content\":\"\",\"reasoning_content\":\"v\"}}]}"
                   "Content-Type: application/json")
                 "close")
            failed "the provider broke it off"
            ((:thinking "v") :cut-off ,(funcall said "the provider broke it off"))
            (,(emacs-as-harness-test--message "assistant" nil :thinking "v" :cut-off t)) 0 1 nil)
           ("a whole response with abort"
            nil (,(doubles-response
                   "200 OK" "{\"choices\":[{\"finish_reason\":\"abort\",\"message\":{\"content\":\"t\"}}]}"
                   "Content-Type: application/json")
                 "close")
            failed "the provider broke it off"
            (("assistant" . "t") :cut-off ,(funcall said "the provider broke it off"))
            (,cut) 0 1 nil)))
      (let ((emacs-as-harness-provider-seconds (or limit 600))
            (emacs-as-harness--tools nil)
            (start-test--more-tools '("set_variable")))
        (setq emacs-as-harness--tools
              (list (assoc "set_variable" (default-value 'emacs-as-harness--tools))))
        (start-test--call-after-turns
         (start-test--breaking responses)
         (lambda (_ transcript events seen bodies)
           (let ((conversation (emacs-as-harness-conversation
                                (caar emacs-as-harness--conversations))))
             (assert-equal (list status reason (cons '("user" . "Inspect this project") shown)
                                 drawers called requests used number)
                           (list (plist-get conversation :status)
                                 (emacs-as-harness--conversation-reason
                                  (cdar emacs-as-harness--conversations))
                                 (mapcar (lambda (item)
                                           (if (and (stringp item) (string-prefix-p "now" item))
                                               "now"
                                             item))
                                         (plist-get conversation :shown))
                                 (start-test--drawers transcript)
                                 (length seen)
                                 (length bodies)
                                 (plist-get conversation :context-used)
                                 eah-test-asked)
                           name)
             (assert-equal (if (eq status 'failed) '(failed nil failed) '(answered nil waiting))
                           (car (last events))
                           (concat name ": the last event"))
             (assert-equal nil (seq-filter (lambda (event) (eq (nth 2 event) 'asking)) events)
                           (concat name ": nothing is asked")))))))))

(defun start-test--call-breaking (responses function)
  "Start a Conversation whose provider, a double, gives RESPONSES, and call
FUNCTION with the Conversation and what gives the types of the events."
  (start-test--call-with-sessions
   (lambda (root)
     (doubles-with-provider responses
       (let* ((emacs-as-harness-enabled-tools nil)
              (events nil)
              (emacs-as-harness-event-functions
               (list (lambda (event) (push (plist-get event :type) events)))))
         (unwind-protect
             (progn
               (cl-letf (((symbol-function 'read-string)
                          (lambda (&rest _) "Inspect this project")))
                 (emacs-as-harness--start-conversation root))
               (funcall function (cdar emacs-as-harness--conversations)
                        (lambda () (reverse events))))
           (mapc #'funcall emacs-as-harness--requests)
           (start-test--wait-for-lists)))))))

; BR-87: A model's message counts only once it is whole, Rule
; IO-146: OpenAI-style raw API interaction messages, "An assistant message that was cut off is sent with the text that came"
; UC-110: Get the model's answer in a Conversation, Extension 1e
(deftest raw-api-start-sends-what-came-of-a-message-cut-off-with-the-next ()
  (start-test--call-breaking
   (list (list (concat start-test--stream (start-test--piece "\"content\":\"part\"")))
         (list (concat start-test--stream (start-test--piece "\"content\":\"ok\"" "stop")
                       (start-test--event "[DONE]"))))
   (lambda (conversation _)
     (let ((session-id (emacs-as-harness--conversation-session-id conversation)))
       (assert-equal 'failed (start-test--wait-for-status session-id 'failed))
       (emacs-as-harness-send-message session-id "Go on")
       (assert-equal 'waiting (start-test--wait-for-status session-id 'waiting))
       (assert-equal
        '(("user" "Inspect this project") ("assistant" "part") ("user" "Go on"))
        (seq-remove
         (lambda (message) (equal (car message) "system"))
         (mapcar (lambda (message)
                   (list (gethash "role" message) (gethash "content" message)))
                 (gethash "messages" (json-parse-string
                                      (nth 1 (doubles-requests))))))
        "the text that came is sent once, then the new message")))))

; DD-27: Provider time limit defcustom, "anything that comes starts the time again"
; IO-125: OpenAI-style raw API response in pieces, Each field: comment
(deftest raw-api-start-waits-while-the-provider-says-it-is-there ()
  (let ((emacs-as-harness-provider-seconds 1))
    (start-test--call-after-turns
     (list (list start-test--stream 0.35 ": a\n\n" 0.35 ": b\n\n" 0.35
                 ": c\n\n" 0.35 ": d\n\n" 0.35
                 (concat (start-test--piece "\"content\":\"t\"" "stop")
                         (start-test--event "[DONE]"))
                 0.35))
     (lambda (_ _ events &rest _)
       (assert-equal '(answered nil waiting) (car (last events)))))))

(defun start-test--counting-reader (got)
  "A change of the reader of pieces that counts in the car of GOT what it is given,
and signals once it has taken as much as the cadr of GOT, where that is non-nil"
  (lambda (reader)
    (lambda (input)
      (if (not (stringp input))
          (funcall reader input)
        (prog1 (funcall reader input)
          (cl-incf (car got) (length input))
          (when (and (cadr got) (>= (car got) (cadr got)))
            (error "Broken")))))))

(defun start-test--call-with-pieces (pieces fails function)
  "Call FUNCTION, once PIECES have been read of the response, which stays open,
with the Conversation and what gives the types of the events.  Where FAILS, the harness fails as it reads the last."
  (let* ((got (list 0 (and fails (string-bytes pieces))))
         (change (start-test--counting-reader got)))
    (advice-add 'emacs-as-harness--piece-reader :filter-return change)
    (unwind-protect
        (start-test--call-breaking
         (list (list (concat start-test--stream pieces) 'hold)
               (list (concat start-test--stream (start-test--piece "\"content\":\"ok\"" "stop")
                             (start-test--event "[DONE]"))))
         (lambda (conversation events)
           (doubles-run-until (lambda ()
                                (and (doubles-requests)
                                     (<= (string-bytes pieces) (car got))))
                              "what was sent to be read" 5)
           (start-test--wait-for-lists)
           (assert-equal (string-bytes pieces) (car got) "what was sent has been read")
           (funcall function conversation events)))
      (advice-remove 'emacs-as-harness--piece-reader change))))

(defun start-test--after-the-first (conversation)
  "The messages of CONVERSATION after its first, each a list of what it holds"
  (mapcar (lambda (message)
            (mapcar (lambda (field) (cdr (assq field message)))
                    '(role content thinking cut_off tool_calls snapshot)))
          (cdr (emacs-as-harness--conversation-messages conversation))))

; UC-110: Get the model's answer in a Conversation, Extensions 1b, 1e, and 4a
; BR-87: A model's message counts only once it is whole, Rule
; UI-176: The reply once a Conversation is stopped
; UI-173: The view of one Conversation, case 11
(deftest raw-api-start-keeps-what-came-of-a-message-stopped ()
  (let ((text (start-test--piece "\"content\":\"part\""))
        (request (concat "\"tool_calls\":[{\"index\":0,\"id\":\"c1\",\"type\":\"function\","
                         "\"function\":{\"name\":\"read\",\"arguments\":\"%s\"}}]")))
    (pcase-dolist
        (`(,name ,pieces ,kept)
         `(("nothing" "" nil)
           ("only thinking" ,(start-test--piece "\"reasoning_content\":\"hm\"")
            (("assistant" nil "hm" t nil nil)))
           ("text" ,text (("assistant" "part" nil t nil nil)))
           ("half a Tool request"
            ,(start-test--piece (format request "{\\\"pa"))
            (("assistant" nil nil t nil nil)))
           ("a whole Tool request, its usage waited for"
            ,(concat text (start-test--piece (format request "{}") "tool_calls"))
            (("assistant" "part" nil t nil nil)))
           ("a whole answer, its usage waited for"
            ,(concat text (start-test--piece "" "stop"))
            (("assistant" "part" nil nil nil nil)))
           ("a whole answer without text"
            ,(start-test--piece "" "stop")
            (("assistant" "(The model wrote no text.)" nil nil nil nil)))
           ("out of tokens" ,(concat text (start-test--piece "" "length"))
            (("assistant" "part" nil t nil nil)))))
      (let ((start-test--git t)
            (processes nil)
            (timers nil)
            (answer (and kept (not (nth 3 (car kept))))))
        (setq timers (copy-sequence timer-list))
        (start-test--call-with-pieces
         pieces nil
         (lambda (conversation events)
           (let (told)
             (setq processes (process-list))
             (setq told (start-test--messages
                         (lambda ()
                           (emacs-as-harness--stop conversation)
                           (start-test--wait))))
             (assert-equal
              (list 'waiting kept
                    (cond (answer '(started answered))
                          (t '(started stopped)))
                    (if answer 0 1)
                    (length kept)
                    nil)
              (list (emacs-as-harness--conversation-status conversation)
                    (start-test--after-the-first conversation)
                    (remq 'writing (funcall events))
                    (seq-count (lambda (words)
                                 (equal words "Stopped: Inspect this project"))
                               told)
                    (length (start-test--drawers
                             (start-test--file-string
                              (emacs-as-harness--conversation-transcript conversation))))
                    emacs-as-harness--requests)
              (concat name ": stopped, what came kept once"))
             (assert-equal nil (emacs-as-harness--conversation-coming conversation)
                           (concat name ": no message is under way"))
             (assert-equal (and kept (not answer) t)
                           (and (memq :cut-off (start-test--shown-of conversation)) t)
                           (concat name ": marked as cut off"))
             (assert-equal nil (seq-filter (lambda (process)
                                             (and (process-live-p process)
                                                  (string-prefix-p "emacs-as-harness"
                                                                   (process-name process))))
                                           (process-list))
                           (concat name ": no connection left"))
             (assert-equal nil (seq-remove (lambda (timer) (symbolp (timer--function timer)))
                                           (seq-difference timer-list timers))
                           (concat name ": no timer left"))
             (assert-equal (1+ (length kept))
                           (1- (length (car (nth 2 (start-test--send conversation "Go on")))))
                           (concat name ": the next request has what was kept")))))))))

; UC-110: Get the model's answer in a Conversation, Extensions 3b and 4b
; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 1
(deftest raw-api-start-waits-where-a-message-stopped-cannot-be-written ()
  (pcase-dolist (`(,finish ,events-then) '((nil (started unwritten stopped))
                                           ("stop" (started unwritten))))
    (start-test--call-with-pieces
     (start-test--piece "\"content\":\"part\"" finish) nil
     (lambda (conversation events)
       (let ((transcript (emacs-as-harness--conversation-transcript conversation)))
         (set-file-modes transcript #o444)
         (start-test--messages (lambda () (emacs-as-harness--stop conversation)))
         (assert-equal
          (list 'waiting events-then
                (format "The transcript cannot be written, and lacks what came last: %s."
                        (abbreviate-file-name transcript)))
          (list (emacs-as-harness--conversation-status conversation)
                (remq 'writing (funcall events))
                (car (last (start-test--shown-of conversation))))
          "what came is not in the transcript")
         (set-file-modes transcript #o644)
         (start-test--send conversation "Go on")
         (assert-equal 2 (length (start-test--drawers (start-test--file-string transcript)))
                       "the next message writes both"))))))

; UC-110: Get the model's answer in a Conversation, Extension 3d
(deftest raw-api-start-keeps-nothing-where-the-harness-fails-as-text-comes ()
  (start-test--messages
   (lambda ()
     (start-test--call-with-pieces
      (start-test--piece "\"content\":\"part\"") t
      (lambda (conversation events)
        (assert-equal
         (list 'failed "error in the harness: Broken" nil '(started failed) nil)
         (list (emacs-as-harness--conversation-status conversation)
               (emacs-as-harness--conversation-reason conversation)
               (start-test--after-the-first conversation)
               (remq 'writing (funcall events))
               emacs-as-harness--requests)))))))

(defconst start-test--quit-script
  '(progn
     (require 'doubles)
     (require 'emacs-as-harness)
     (doubles-with-provider (list (list (nth 4 argv) 'hold))
       (setq emacs-as-harness-session-root (nth 0 argv)
             emacs-as-harness-enabled-tools nil)
       (let ((root (nth 1 argv))
             (marks (nth 2 argv))
             (conversations nil))
         (setq default-directory root)
         (dolist (name '("first" "second" "third"))
           (cl-letf (((symbol-function 'read-string) (lambda (&rest _) name)))
             (emacs-as-harness--start-conversation root))
           (push (cdar emacs-as-harness--conversations) conversations))
         (doubles-run-until
          (lambda ()
            (seq-every-p (lambda (conversation)
                           (let ((coming (emacs-as-harness--conversation-coming
                                          conversation)))
                             (and coming (funcall coming 'came))))
                         conversations))
          "the three messages" 10)
         (set-file-modes (emacs-as-harness--conversation-transcript
                          (car (last conversations)))
                         #o444)
         (add-hook 'emacs-as-harness-event-functions
                   (lambda (event)
                     (unless (eq (plist-get event :type) 'writing)
                       (write-region (format "%s\n" (plist-get event :type)) nil
                                     (concat marks "told") t 'silent)
                       (read-string "Go on? "))))
         (write-region "" nil (concat marks "ready") nil 'silent)
         (if (equal (nth 3 argv) "kill")
             (kill-emacs 0)
           (dotimes (_ 500)
             (accept-process-output nil 0.02))))))
  "What an Emacs runs that is ended as the model of three Conversations writes")

; UC-110: Get the model's answer in a Conversation, Extensions 1e and 3b
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; DD-25: Conversation status, failed
(deftest raw-api-start-keeps-what-came-as-emacs-is-quit ()
  (dolist (end '("kill" "term"))
    (start-test--call-with-sessions
     (lambda (root)
       (let* ((marks (file-name-directory (directory-file-name root)))
              (response (concat start-test--stream (start-test--piece "\"content\":\"part\"")))
              (emacs nil))
         (unwind-protect
             (progn
               (with-temp-buffer
                 (setq emacs
                       (make-process
                        :name "start-test-emacs" :buffer (current-buffer) :noquery t
                        :command
                        (append
                         (list (expand-file-name invocation-name invocation-directory)
                               "-Q" "--batch")
                         (mapcan (lambda (library)
                                   (list "-L" (file-name-directory
                                               (locate-library library))))
                                 '("emacs-as-harness.el" "doubles.el" "e-unit.el"))
                         (list "--eval"
                               (prin1-to-string
                                `(let ((argv (list ,emacs-as-harness-session-root
                                                   ,root ,marks ,end ,response)))
                                   ,start-test--quit-script))))))
                 (let ((deadline (+ (float-time) 20)))
                   (while (and (not (file-exists-p (concat marks "ready")))
                               (process-live-p emacs)
                               (< (float-time) deadline))
                     (accept-process-output emacs 0.02))
                   (when (and (equal end "term") (process-live-p emacs))
                     (signal-process emacs 'TERM))
                   (while (and (process-live-p emacs) (< (float-time) deadline))
                     (accept-process-output emacs 0.02)))
                 (assert-equal (list t nil (if (equal end "kill") 0 15) nil)
                               (list (file-exists-p (concat marks "ready"))
                                     (process-live-p emacs)
                                     (process-exit-status emacs)
                                     (file-exists-p (concat marks "told")))
                               (format "%s: Emacs ended, nothing told: %s" end
                                       (buffer-string))))
               (let ((kept nil))
                 (dolist (path (directory-files emacs-as-harness-session-root t "\\.org\\'"))
                   (set-file-modes path #o644)
                   (let ((emacs-as-harness--conversations nil))
                     (start-test--messages
                      (lambda ()
                        (emacs-as-harness--resume path (emacs-as-harness--default-provider))))
                     (let ((conversation (cdar emacs-as-harness--conversations)))
                       (push (list (cdr (assq 'content
                                              (car (emacs-as-harness--conversation-messages
                                                    conversation))))
                                   (emacs-as-harness--conversation-status conversation)
                                   (emacs-as-harness--conversation-reason conversation)
                                   (start-test--after-the-first conversation))
                             kept))))
                 (let ((part '(("assistant" "part" nil t nil nil))))
                   (assert-equal
                    (list (list "first" 'failed nil nil)
                          (list "second" 'failed nil part)
                          (list "third" 'failed nil part))
                    (sort kept (lambda (one other) (string< (car one) (car other))))
                    (concat end ": what came is kept, but where it cannot be written")))))
           (when (process-live-p emacs) (delete-process emacs))))))))

; UC-110: Get the model's answer in a Conversation, Extension 4a
; BR-18: Saving a Snapshot changes nothing the user has, Rule
(deftest raw-api-quit-writes-once-an-answer-whose-snapshot-is-being-made ()
  (dolist (order '(snapshot-first quit-first))
    (start-test--call-with-conversation
     #o644
     (lambda (conversation request _)
       (let* ((root (emacs-as-harness--conversation-root conversation))
              (processes (process-list))
              (hooks kill-emacs-hook))
         (let ((default-directory root))
           (call-process "git" nil nil nil "init" "-q"))
         (funcall (nth 1 request) "Inspection complete" nil)
         (let* ((end (seq-difference kill-emacs-hook hooks))
                (run (append end (list #'emacs-as-harness--quit))))
           (assert-equal (list 1 t) (list (length end) (and (nth 3 (emacs-as-harness--conversation-run conversation)) t))
                         "a Snapshot is being made")
           (start-test--messages
            (lambda ()
              (mapc #'funcall (if (eq order 'quit-first) (reverse run) run))
              (emacs-as-harness--quit)
              (start-test--wait)))
           (assert-equal
            (list 'waiting 1 '(("assistant" "Inspection complete" nil nil nil nil)) nil)
            (list (emacs-as-harness--conversation-status conversation)
                  (length (start-test--drawers
                           (start-test--file-string
                            (emacs-as-harness--conversation-transcript conversation))))
                  (start-test--after-the-first conversation)
                  (seq-filter #'process-live-p (seq-difference (process-list) processes)))
            (format "%s: written once, and no process left" order))))))))

; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
(deftest raw-api-quit-lets-nothing-it-calls-ask ()
  (start-test--call-with-pieces
   (start-test--piece "\"content\":\"part\"") nil
   (lambda (_ _)
     (let ((asked nil))
       (cl-letf (((symbol-function 'emacs-as-harness--write)
                  (lambda (&rest _)
                    ; Writing tests here, A question a test stands in for
                    (setq asked (condition-case failure
                                    (progn (read-string "Write? ") 'answered)
                                  (error (car failure))))
                    t)))
         (emacs-as-harness--quit))
       (assert-equal 'inhibited-interaction asked)))))

; UC-110: Get the model's answer in a Conversation, Extension 1e
(deftest raw-api-quit-leaves-a-tool-that-runs ()
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request _)
     (cl-letf (((symbol-function 'emacs-as-harness--carry-out)
                (lambda (&rest _) #'ignore)))
       (funcall (nth 1 request) ""
                (json-parse-string
                 (concat "[{\"id\":\"c1\",\"type\":\"function\","
                         "\"function\":{\"name\":\"read\",\"arguments\":\"{}\"}}]"))))
     (let* ((transcript (emacs-as-harness--conversation-transcript conversation))
            (before (start-test--file-string transcript)))
       (emacs-as-harness--quit)
       (assert-equal (list before 'running)
                     (list (start-test--file-string transcript)
                           (emacs-as-harness--conversation-status conversation)))))))

(defun start-test--writing-timers ()
  "The timers set that tell of what has come"
  (seq-filter (lambda (timer) (eq (timer--function timer) 'emacs-as-harness--tell-writing))
              timer-list))

; IO-133: The events an Extension can follow, the paragraph on the writer
(deftest raw-api-start-tells-of-writing-in-rounds-of-one-timer ()
  (let* ((conversation (lambda (id)
                         (make-emacs-as-harness--conversation
                          :session-id id :transcript "x.org" :status 'running
                          :run (list nil 1 nil nil) :coming #'ignore)))
         (one (funcall conversation "one"))
         (two (funcall conversation "two"))
         (emacs-as-harness--writing nil)
         (emacs-as-harness--writing-timer nil)
         (told nil)
         (after nil)
         (during nil)
         (at-first nil)
         (emacs-as-harness-event-functions
          (list (lambda (event)
                  (push (list (plist-get event :type) (plist-get event :session-id)) told)
                  (push (length (start-test--writing-timers)) during)
                  (when at-first
                    (funcall at-first)
                    (setq at-first nil)))
                (lambda (event) (push (plist-get event :session-id) after))))
         (round (lambda ()
                  (cancel-timer emacs-as-harness--writing-timer)
                  (setq told nil during nil)
                  (emacs-as-harness--tell-writing)
                  (list (reverse told) during (length (start-test--writing-timers))))))
    (unwind-protect
        (progn
          (let ((before (current-time)))
            (dotimes (_ 5)
              (emacs-as-harness--note-writing one)
              (emacs-as-harness--note-writing two))
            (assert-equal 1 (length (start-test--writing-timers)) "one timer for all")
            ; IO-133: The events an Extension can follow, the paragraph on the writer
            (assert-equal t (<= 0.1 (float-time
                                     (time-subtract
                                      (timer--time emacs-as-harness--writing-timer)
                                      before)))
                          "it is due no sooner than a tenth of a second on"))
          (setq at-first (lambda () (emacs-as-harness--note-writing two)
                           (emacs-as-harness--note-writing one)))
          (assert-equal '(((writing "one") (writing "two")) (0 0) 1) (funcall round)
                        "each once, and the timer set again once all are told")
          (setq at-first (lambda () (setf (emacs-as-harness--conversation-coming one) nil)))
          (assert-equal '(((writing "two")) (0) 0) (funcall round)
                        "one stopped meanwhile is not told of, and no timer is left")
          (assert-equal nil emacs-as-harness--writing-timer)
          (setf (emacs-as-harness--conversation-coming one) #'ignore)
          (emacs-as-harness--note-writing one)
          (emacs-as-harness--note-writing two)
          (setq after nil)
          (setq at-first (lambda () (setf (emacs-as-harness--conversation-run one)
                                          (list nil 1 nil nil))))
          (assert-equal '(((writing "one") (writing "two")) ("two"))
                        (list (car (funcall round)) after)
                        "one given a new run is told of to no further function")
          (emacs-as-harness--note-writing one)
          (cl-incf (cadr (emacs-as-harness--conversation-run one)))
          (emacs-as-harness--note-writing two)
          (assert-equal '((writing "two")) (car (funcall round))
                        "one whose next request is sent is not told of")
          (emacs-as-harness--note-writing two)
          (let ((kill-emacs-hook kill-emacs-hook)
                (emacs-as-harness--requests nil))
            (cl-letf (((symbol-function 'advice-remove) #'ignore))
              (emacs-as-harness-unload-function)))
          (assert-equal (list 0 nil) (list (length (start-test--writing-timers))
                                           emacs-as-harness--writing-timer)
                        "an unload cancels it"))
      (mapc #'cancel-timer (start-test--writing-timers)))))

(defun start-test--request-connection (number)
  "The connection of the request NUMBER, counted from 0 and without those for
the list of models, once it is sent"
  (car (doubles-run-until
        (lambda ()
          (nth number (seq-remove (lambda (sent) (string-prefix-p "GET " (nth 1 sent)))
                                  (doubles-sent))))
        (format "request %d" number) 5)))

(defun start-test--call-in-steps (steps function)
  "Call FUNCTION with a Conversation in a Project under Git whose provider, a
double, gives STEPS, each once it is asked to, what asks for the step of a number
and lets what follows happen, and what gives the types of the events so far.  A
STEPS of \"end\" ends a response."
  (start-test--call-with-sessions
   (lambda (root)
     (call-process "git" nil nil nil "init" "-q")
     (doubles-with-provider '((hold))
       (let* ((emacs-as-harness--tools nil)
              (emacs-as-harness-enabled-tools '("one"))
              (events nil)
              (emacs-as-harness-event-functions
               (list (lambda (event) (push (plist-get event :type) events)))))
         (emacs-as-harness-define-tool "one"
           :description "d" :effect 'reads
           :function (lambda (_ _ end) (funcall end '(result "text"))))
         (unwind-protect
             (progn
               (cl-letf (((symbol-function 'read-string)
                          (lambda (&rest _) "Inspect this project")))
                 (emacs-as-harness--start-conversation root))
               (start-test--request-connection 0)
               (funcall function (cdar emacs-as-harness--conversations)
                        (lambda (&rest numbers)
                          (dolist (number numbers)
                            (let ((step (nth number steps))
                                  (connection
                                   (start-test--request-connection
                                    (seq-count (lambda (one) (equal one "end"))
                                               (seq-take steps number)))))
                              (if (equal step "end")
                                  (doubles-end connection)
                                (doubles-output connection step))))
                          (doubles-advance 0.35))
                        (lambda () (reverse events))))
           (mapc #'funcall emacs-as-harness--requests)
           (start-test--wait-for-lists)))))))

(defun start-test--written (conversation)
  "What is shown of CONVERSATION after the user's first message"
  (cdr (start-test--shown-of conversation)))

; IO-153: What an Extension can do with a Conversation, Each field: shown
; IO-133: The events an Extension can follow, Each field: type, and the paragraph on the writer
; BR-87: A model's message counts only once it is whole, Rule
(deftest raw-api-start-shows-a-message-as-it-is-written ()
  (let* ((call (concat "\"tool_calls\":[{\"index\":%d,\"id\":\"c%d\",\"type\":\"function\","
                       "\"function\":{\"name\":\"one\",\"arguments\":\"{}\"}}]"))
         (done (start-test--event "[DONE]"))
         (other (concat start-test--stream (start-test--piece "\"content\":\"other\"")))
         (seen nil)
         (spy nil))
    (start-test--call-in-steps
     (list (concat start-test--stream (start-test--piece "\"reasoning_content\":\"hm\""))
           (start-test--piece "\"content\":\"Let me look\"")
           (concat (start-test--piece (format call 0 0))
                   (start-test--piece (format call 1 1) "tool_calls"))
           done "end"
           (concat start-test--stream (start-test--piece "\"content\":\"It is\""))
           (start-test--piece "\"content\":\" done\"" "stop")
           done "end"
           (concat start-test--stream (start-test--piece "\"content\":\"more\""))
           "end"
           other
           "end")
     (lambda (conversation go events)
       (let ((session-id (emacs-as-harness--conversation-session-id conversation))
             (transcript (emacs-as-harness--conversation-transcript conversation))
             (thought '(:thinking "hm"))
             (look '("assistant" . "Let me look")))
         (setq spy (lambda (&rest _) (setq seen (start-test--written conversation))))
         (funcall go 0)
         (assert-equal (list thought) (start-test--written conversation))
         (funcall go 1)
         (assert-equal (list thought look) (start-test--written conversation))
         (assert-equal '(1 0 nil nil)
                       (list (length (emacs-as-harness--conversation-messages conversation))
                             (seq-count #'emacs-as-harness--answer-p
                                        (emacs-as-harness--conversation-messages conversation))
                             (emacs-as-harness-fork--answer-place
                              (emacs-as-harness--conversation-messages conversation) 1)
                             (string-search "Let me look" (start-test--file-string transcript)))
                       "nothing of it is a message, an answer, a fork, or in the transcript")
         (funcall go 2)
         (assert-equal (list thought look) (start-test--written conversation))
         (assert-equal '(started writing writing) (funcall events)
                       "a part of a Tool request is told of by none")
         (funcall go 3 4)
         (assert-equal (list thought look "one" "one") (start-test--written conversation))
         (funcall go 5)
         (assert-equal (list thought look "one" "one" '("assistant" . "It is"))
                       (start-test--written conversation))
         (funcall go 6)
         (advice-add 'emacs-as-harness--answered :after spy)
         (unwind-protect
             (progn (funcall go 7 8)
                    (start-test--wait-for-status session-id 'waiting))
           (advice-remove 'emacs-as-harness--answered spy))
         (doubles-advance 0.3)
         (let ((answered (list thought look "one" "one" '("assistant" . "It is done"))))
           (assert-equal answered seen "it stays while the Snapshot is made")
           (assert-equal answered (start-test--written conversation)
                         "it is there once after it"))
         (assert-equal '(started writing writing tool-requested tool-returned
                                 tool-requested tool-returned writing writing answered)
                       (funcall events))
         (start-test--messages
          (lambda () (emacs-as-harness-send-message session-id "Go on")))
         (funcall go 9 10)
         (assert-equal '(answered message failed) (nthcdr 9 (funcall events))
                       "no writing once it is told that no answer came")
         (start-test--messages
          (lambda () (emacs-as-harness-send-message session-id "Go on")))
         (doubles-output (start-test--request-connection 3) other)
         (doubles-run-until
          (lambda () (member "other" (mapcar #'cdr-safe (start-test--written conversation))))
          "the text that came" 5)
         (start-test--messages (lambda () (emacs-as-harness--stop conversation)))
         (doubles-advance 0.3)
         (assert-equal '(message stopped) (nthcdr 12 (funcall events))
                       "and none once it is stopped"))))))

; IO-153: What an Extension can do with a Conversation, Each field: shown, and the paragraph after the fields
(deftest raw-api-start-makes-anew-what-is-shown ()
  (let* ((calls (append (json-parse-string
                         (concat "[{\"id\":\"c1\",\"function\":{\"name\":\"set_variable\","
                                 "\"arguments\":\"{\\\"target\\\":\\\"a\\\"}\"}},"
                                 "{\"id\":\"c2\",\"function\":{\"name\":\"load_extension\","
                                 "\"arguments\":\"{\\\"name\\\":\\\"b\\\"}\"}}]"))
                        nil))
         (conversation (make-emacs-as-harness--conversation
                        :session-id "one" :root "/tmp/" :transcript "x.org" :status 'running
                        :messages (list '((role . "user") (content . "Look"))
                                        `((role . "assistant") (content)
                                          (tool_calls . ,(vconcat calls))))))
         (change (list :id "c1" :line nil))
         (emacs-as-harness--conversations (list (cons "one" conversation)))
         (read (lambda () (emacs-as-harness--shown conversation)))
         (seen nil)
         (emacs-as-harness--tools nil))
    (cl-flet ((anew (name)
                (let ((now (funcall read)))
                  (assert-equal nil (equal now seen) name)
                  (setq seen now)
                  (assert-equal t (eq (nth 0 seen) (nth 0 (funcall read)))
                                "and is kept until then"))))
      (anew "at first")
      (setf (emacs-as-harness--conversation-messages conversation)
            (append (emacs-as-harness--conversation-messages conversation)
                    (list '((role . "user") (content . "And")))))
      (anew "a message")
      (setf (emacs-as-harness--conversation-changes conversation)
            (list (cons (car calls) change)))
      (anew "a change asked about")
      (plist-put change :line "set_variable a, refused")
      (anew "a change answered")
      (plist-put change :line "set_variable a, refused, undone")
      (anew "one undone")
      (setf (emacs-as-harness--conversation-status conversation) 'waiting)
      (anew "a stop")
      (push (cadr calls) (emacs-as-harness--conversation-approved conversation))
      (anew "a change approved")
      (setf (emacs-as-harness--conversation-messages conversation)
            (append (emacs-as-harness--conversation-messages conversation)
                    (list `((role . "assistant") (content)
                            (tool_calls . ,(json-parse-string
                                            "[{\"id\":\"c3\",\"function\":{\"name\":\"zed\",\"arguments\":\"{}\"}}]")))
                          '((role . "tool") (tool_call_id . "c3")
                            (content . "{\"reason\":\"operation not declared\"}")))))
      (anew "a request for a Tool there is none of")
      (push (list "zed" :effect 'reads) emacs-as-harness--tools)
      (anew "that Tool added")
      (let ((shown (plist-get (emacs-as-harness-conversation "one") :shown)))
        (aset (cdar shown) 0 ?X)
        (setcar (car shown) "none")
        (assert-equal '("user" . "Look")
                      (car (plist-get (emacs-as-harness-conversation "one") :shown))
                      "changing what was read changes nothing")))))

; IO-153: What an Extension can do with a Conversation, Each field: shown
(deftest raw-api-start-shows-no-blank-text-that-comes ()
  (start-test--call-in-steps
   (list (concat start-test--stream
                 (start-test--piece "\"reasoning_content\":\"hm\"")
                 (start-test--piece "\"content\":\"\\n\\n\""))
         "end")
   (lambda (conversation go _)
     (funcall go 0)
     (assert-equal '((:thinking "hm")) (start-test--written conversation)))))

; UI-157: The reply where a function that follows events fails
; IO-133: The events an Extension can follow, the paragraph on the writer
(deftest raw-api-start-tells-once-of-a-function-that-fails-as-text-comes ()
  (let ((response (list (concat start-test--stream (start-test--piece "\"content\":\"a\""))
                        (start-test--piece "\"content\":\"b\"")
                        (concat (start-test--piece "" "stop") (start-test--event "[DONE]"))
                        "end")))
    (start-test--call-in-steps
     (append response response)
     (lambda (conversation go _)
       (let* ((session-id (emacs-as-harness--conversation-session-id conversation))
              (next nil)
              (emacs-as-harness-event-functions
               (list (lambda (_) (error "Broken"))
                     (lambda (event) (push (plist-get event :type) next)))))
         (dolist (steps '((0 1 2 3) (4 5 6 7)))
           (setq next nil)
           (let ((told (start-test--messages
                        (lambda ()
                          (unless (equal (car steps) 0)
                            (emacs-as-harness-send-message session-id "Go on")
                            (setq next nil))
                          (funcall go (nth 0 steps))
                          (funcall go (nth 1 steps))
                          (funcall go (nth 2 steps) (nth 3 steps))
                          (start-test--wait-for-status session-id 'waiting)))))
             (assert-equal
              (list (if (equal (car steps) 0) 2 3) '(writing writing answered))
              (list (seq-count (lambda (line) (equal line "unnamed function failed: Broken"))
                               told)
                    (reverse next))
              "one line for the writing of each message, one for each other event"))))))))

; UI-178: The list of Conversations
; UI-152: The question before the running Emacs is changed
(deftest raw-api-start-has-the-list-read-nothing-at-writing ()
  (let ((read 0)
        (event '(:type writing :session-id "one")))
    (cl-letf (((symbol-function 'emacs-as-harness-conversation)
               (lambda (_) (cl-incf read) nil))
              ((symbol-function 'etaf-runtime-for-buffer)
               (lambda (_) (cl-incf read) nil)))
      (when (fboundp 'emacs-as-harness-list--follow)
        (emacs-as-harness-list--follow event)))
    (assert-equal 0 read)))

; UC-110: Get the model's answer in a Conversation, Extension 1e
(deftest raw-api-quit-goes-on-past-a-conversation-that-fails ()
  (let* ((ended nil)
         (conversation (lambda (end)
                         (make-emacs-as-harness--conversation
                          :run (list end 0 nil nil) :coming #'ignore)))
         (emacs-as-harness--conversations
          (list (cons "one" (funcall conversation (lambda () (error "Broken"))))
                (cons "two" (funcall conversation (lambda () (signal 'quit nil))))
                (cons "three" (funcall conversation (lambda () (setq ended t)))))))
    (emacs-as-harness--quit)
    (assert-equal t ended "the third is ended too"))
  (let ((kill-emacs-hook kill-emacs-hook)
        (emacs-as-harness--requests nil))
    (assert-equal t (and (memq #'emacs-as-harness--quit kill-emacs-hook) t))
    (cl-letf (((symbol-function 'advice-remove) #'ignore))
      (emacs-as-harness-unload-function))
    (assert-equal nil (memq #'emacs-as-harness--quit kill-emacs-hook)
                  "an unload takes it off")))

; UC-110: Get the model's answer in a Conversation, Extensions 1e and 3b
; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 1
(deftest raw-api-start-waits-where-a-message-cut-off-cannot-be-written ()
  (start-test--call-breaking
   (list (list (concat start-test--stream (start-test--piece "\"content\":\"part\""))))
   (lambda (conversation events)
     (let ((transcript (emacs-as-harness--conversation-transcript conversation))
           (session-id (emacs-as-harness--conversation-session-id conversation)))
       (set-file-modes transcript #o444)
       (start-test--messages
        (lambda () (start-test--wait-for-status session-id 'waiting)))
       (assert-equal (list 'waiting '(started unwritten)
                           (format "The transcript cannot be written, and lacks what came last: %s."
                                   (abbreviate-file-name transcript)))
                     (list (emacs-as-harness--conversation-status conversation)
                           (funcall events)
                           (car (last (start-test--shown-of conversation)))))
       (set-file-modes transcript #o644)
       (start-test--send conversation "Go on")
       (assert-equal (list (emacs-as-harness-test--message "assistant" "part" :cut-off t)
                           (emacs-as-harness-test--message "user" "Go on"))
                     (start-test--drawers (start-test--file-string transcript))
                     "the next message writes both")))))

; BR-99: A provider's key goes to that provider alone, Rule and Examples 2, 3, and 5
; HTTP clients for Emacs, Where a key shows that a response repeats
(deftest raw-api-start-writes-no-key-a-response-in-pieces-repeats ()
  (let* ((key (concat "sk-made-" "up"))
         (text (start-test--piece (format "\"content\":\"%s\"" key))))
    (pcase-dolist
        (`(,name ,response ,hold ,reason ,kept)
         `(("text, with more to come" ,(concat start-test--stream text) 3 nil nil)
           ("half a line"
            ,(concat start-test--stream "data: {\"choices\":[{\"delta\":{\"content\":\"" key) 3 nil nil)
           ("a chunk half come"
            ,(concat "HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\nTransfer-Encoding: chunked\r\n\r\nfff\r\n"
                     text "data: " key)
            3 nil nil)
           ("a whole message, its usage waited for"
            ,(concat start-test--stream text (start-test--piece "" "stop")) 3 nil nil)
           ("an error in a piece"
            ,(concat start-test--stream text
                     (start-test--event "{\"error\":{\"message\":\"bad key %s\"}}" key))
            0 "bad key [key]" ,key)))
      (let* ((found nil)
             (written (start-test--timers-writing
                       (list response hold)
                       doubles-models 1
                       (lambda (conversation)
                         (setq found
                               (list (emacs-as-harness--conversation-reason conversation)
                                     (cdr (assq 'content
                                                (seq-find (lambda (message) (assq 'cut_off message))
                                                          (emacs-as-harness--conversation-messages
                                                           conversation))))))))))
        (assert-equal t (and (seq-find (lambda (text)
                                         (string-search "POST /v1/chat/completions" text))
                                       written)
                             t)
                      (concat name ": the request under way was written"))
        (assert-equal 0 (seq-count (lambda (text) (string-search key text)) written)
                      (concat name ": no key is written"))
        (assert-equal (list reason kept) found
                      (concat name ": the reason without the key, and the model's words"))
        ; BR-99: A provider's key goes to that provider alone, Rule and Example 3
        (when (equal name "text, with more to come")
          (assert-equal t (and (seq-find (lambda (text)
                                           (string-search "emacs-as-harness--tell-writing" text))
                                         written)
                               t)
                        "also while the timer that tells of it is set"))))))

; IO-146: OpenAI-style raw API interaction messages, Each field: content
; IO-138: Canonical transcript message encoding, Each field: text
; UI-70: The notice that a Conversation has its answer, or gets none
(deftest raw-api-start-gives-an-answer-without-text-one ()
  (let ((start-test--git t)
        (none "(The model wrote no text.)"))
    (start-test--call-after-turns
     (list (start-test--response nil '("call_1" "now"))
           (start-test--thinking-response nil '((reasoning_content . "word-mused")))
           (start-test--response " \n\n ")
           (start-test--response "done"))
     (lambda (root &rest _)
       (let* ((session-id (caar emacs-as-harness--conversations))
              (conversation (cdar emacs-as-harness--conversations))
              (told (start-test--messages
                     (lambda ()
                       (dolist (text '("Again" "Once more"))
                         (emacs-as-harness-send-message session-id text)
                         (start-test--wait-for-status session-id 'waiting)
                         (start-test--wait)))))
              (answers (seq-filter
                        (lambda (message) (equal (cdr (assq 'role message)) "assistant"))
                        (emacs-as-harness--conversation-messages conversation))))
         (assert-equal (list nil none none "done")
                       (mapcar (lambda (message) (cdr (assq 'content message))) answers)
                       "a Tool request keeps its content, and each answer has a text")
         ; UL-18: Snapshot, definition
         (assert-equal '(nil t t t)
                       (mapcar (lambda (message) (and (assq 'snapshot message) t)) answers)
                       "each answer has its Snapshot")
         (assert-equal (list none none "done")
                       (seq-keep (lambda (item)
                                   (and (equal (car-safe item) "assistant") (cdr item)))
                                 (start-test--shown-of conversation))
                       "the text is shown")
         (let ((text (start-test--transcript-of conversation)))
           (assert-equal 3 (length (split-string text (regexp-quote (emacs-as-harness-test--block none))))
                         "the text is in the transcript, once for each")
           (assert-equal t (and (string-search ":role: assistant\n:tool_calls: " text) t)
                         "the Tool request has no content there"))
         (assert-equal (list :null none none)
                       (seq-keep (lambda (message)
                                   (and (equal (gethash "role" message) "assistant")
                                        (gethash "content" message)))
                                 (gethash "messages"
                                          (json-parse-string
                                           (nth 3 (doubles-requests)))))
                       "the text is sent, and null stays with the Tool request")
         (assert-equal 2 (seq-count (lambda (line) (string-prefix-p "Answered: " line)) told)
                       "the user is told of each answer"))))))

; IO-138: Canonical transcript message encoding, Each field: content
; UC-109: Resume a conversation, Main success scenario step 2
; UC-97: Fork a conversation with its files, Main success scenario step 3
(deftest raw-api-resume-gives-an-old-answer-without-content-its-text ()
  (let* ((start-test--git t)
         (none "(The model wrote no text.)")
         ; IO-93: Where a Worktree and its branch are, Format
         (emacs-as-harness-worktree-root
          (file-name-as-directory (make-temp-file "start-trees-" t))))
    (unwind-protect
        (start-test--call-after-turns
         (list (start-test--response "done"))
         (lambda (root &rest _)
           (let* ((session-id (caar emacs-as-harness--conversations))
                  (path (concat root session-id ".org"))
                  ; IO-138: Canonical transcript message encoding, Format, old-message
                  (old (replace-regexp-in-string
                        "^\\*\\* Assistant\n\\(\\(?::.*\n\\)+\\)#\\+begin_example\ndone\n#\\+end_example\n" "\\1"
                        (string-replace
                         (emacs-as-harness-test--message "user" "Inspect this project")
                         ":PROPERTIES:\n:role: user\n:content: Inspect this project\n:END:\n"
                         (start-test--file-string path)))))
             (write-region old nil path nil 'silent)
             (setq emacs-as-harness--conversations nil)
             (emacs-as-harness--resume path (emacs-as-harness--default-provider))
             (let ((conversation (cdr (assoc session-id emacs-as-harness--conversations))))
               (assert-equal (list 'waiting (cons "assistant" none))
                             (list (emacs-as-harness--conversation-status conversation)
                                   (car (last (start-test--shown-of conversation))))
                             "resumed as waiting, and the text is shown")
               (let ((fork (start-test--fork session-id)))
                 (assert-equal nil (equal fork session-id) "a fork at it can be made")
                 (assert-equal t (and (string-search (concat ":END:\n" (emacs-as-harness-test--block none))
                                                     (start-test--file-string
                                                      (concat root fork ".org")))
                                      t)
                               "the fork writes the text"))
               (assert-equal old (start-test--file-string path) "the file is not changed")
               (assert-equal (cons "assistant" none)
                             (let ((sent (car (nth 2 (start-test--send conversation "Go on")))))
                               (cons (cdr (assq 'role (nth 1 sent))) (cdr (assq 'content (nth 1 sent)))))
                             "the text is sent")))))
      (delete-directory emacs-as-harness-worktree-root t))))

; IO-146: OpenAI-style raw API interaction messages, Each field: reasoning_content
; IO-138: Canonical transcript message encoding, Format and Each field: thinking
; IO-153: What an Extension can do with a Conversation, Each field: thinking and shown
; BR-99: A provider's key goes to that provider alone, Rule and Example 5
(deftest raw-api-start-keeps-thinking-and-never-sends-it ()
  (let* ((key (concat "sk-made-" "up"))
         (hard (format "say \"x\" \\ y\n* Tool calls\n:END:\né %s" key))
         ; Fields of the response, what is shown and written, the content, and the id of its call
         (rows `((((reasoning_content . "word-one")) "word-one" nil "call_1")
                 (((reasoning . "word-two")) "word-two" "" "call_2")
                 (((reasoning . "word-other") (reasoning_content . "word-three")) "word-three" nil "call_3")
                 (((reasoning_content . "") (reasoning . "word-four")) "word-four" nil "call_4")
                 (((reasoning_content . :null)) nil nil "call_5")
                 (((reasoning_content . "") (reasoning . "")) nil "" "call_6")
                 (((reasoning_content . 5) (reasoning . :null)) nil nil "call_7")
                 (((reasoning_content . ((word-object . 1)))) nil nil "call_8")
                 (((reasoning_content . ,hard)) ,hard nil "call_9")
                 (((reasoning_content . "word-last")) "word-last" "done" nil)))
         (shown nil))
    (start-test--call-with-listed-provider
     (lambda () key)
     (lambda ()
       (start-test--call-after-turns
        (mapcar (pcase-lambda (`(,fields ,_ ,content ,call))
                  (start-test--thinking-response content fields call))
                rows)
        (lambda (_ transcript _ _ bodies)
          (setq shown (plist-get (emacs-as-harness-conversation
                                  (caar emacs-as-harness--conversations))
                                 :shown))
          (assert-equal
           (mapcan (lambda (row)
                     (and (nth 1 row) (list (list :thinking (nth 1 row)))))
                   rows)
           (seq-filter (lambda (item) (eq (car-safe item) :thinking)) shown)
           "each thinking is shown, and no other")
          ; IO-153: What an Extension can do with a Conversation, Each field: thinking and shown
          (assert-equal
           '((:thinking "word-one") t (:thinking "word-two") t)
           (mapcar (lambda (item) (or (stringp item) item))
                   (take 4 (cdr shown)))
           "each before the line of the Tool request it led to")
          (assert-equal '((:thinking "word-last") ("assistant" . "done"))
                        (last shown 2)
                        "and before the message")
          ; IO-138: Canonical transcript message encoding, Each field: thinking and text
          (assert-equal
           (list "word-one" "word-two" "word-three" "word-four" hard "word-last")
           (seq-keep (lambda (message) (cdr (assq 'thinking message)))
                     (plist-get (emacs-as-harness--read-transcript
                                 (plist-get (emacs-as-harness-conversation
                                             (caar emacs-as-harness--conversations))
                                            :transcript))
                                :messages))
           "each thinking is written, and reads as it came")
          ; IO-138: Canonical transcript message encoding, Format, thought
          (assert-equal t (and (string-search
                                (emacs-as-harness-test--message
                                 "assistant" "done" :thinking "word-last")
                                transcript)
                               t)
                        "after the text")
          ; IO-146: OpenAI-style raw API interaction messages, Each field: reasoning_content
          (assert-equal (list (length rows) nil)
                        (list (length bodies)
                              (seq-filter
                               (lambda (body)
                                 (string-match-p
                                  (concat "word-\\|reasoning\\|thinking\\|:END:\\|" key)
                                  body))
                               bodies))
                        "no request has a word of it")))))))

; IO-138: Canonical transcript message encoding, Format and Each field: cut_off
; IO-147: Canonical Org transcript encoding, Each section: PROVIDER
(deftest raw-api-start-keeps-the-provider-named-as-a-message-cut-off-is-written ()
  (start-test--call-with-conversation
   #o644
   (lambda (conversation request _)
     (funcall (nth 1 request) "Inspection complete" nil)
     (let* ((transcript (emacs-as-harness--conversation-transcript conversation))
            (before (start-test--file-string transcript)))
       (setf (emacs-as-harness--conversation-provider conversation)
             '("other" :endpoint "http://127.0.0.1:9/v1" :model "m"))
       (emacs-as-harness--add conversation
                              (copy-tree '((role . "assistant") (content . "part")
                                           (thinking . "mused") (cut_off . t))))
       (assert-equal
        (string-replace "* Tool calls\n"
                        (concat (emacs-as-harness-test--message
                                 "assistant" "part" :thinking "mused" :cut-off t)
                                "* Tool calls\n")
                        before)
        (start-test--file-string transcript)
        "the message is written, and the provider named is the one before")))))

; BR-87: A model's message counts only once it is whole, Rule and Examples 2 and 3
; UC-109: Resume a conversation, Extension 2b
; IO-146: OpenAI-style raw API interaction messages, "not at all where no text came"
; IO-153: What an Extension can do with a Conversation, Each field: cut-off
(deftest raw-api-resume-and-send-after-a-message-cut-off ()
  (start-test--call-with-sessions
   (lambda (root)
     (let* ((drawer (lambda (role &rest lines)
                      (concat ":PROPERTIES:\n:role: " role "\n" (string-join lines "\n")
                              (and lines "\n") ":END:\n")))
            (asked (funcall drawer "user" ":content: q"))
            (cut (lambda (&rest lines)
                   (apply drawer "assistant" (append lines '(":cut_off: t")))))
            (call "[{\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"now\",\"arguments\":\"{}\"}}]")
            (entry (lambda (json)
                     (format ":PROPERTIES:\n:tool_call_id: c\n:message: %s\n:END:\n" json)))
            (emacs-as-harness-provider-endpoint "http://127.0.0.1:9/v1")
            (emacs-as-harness-model "test-model")
            (bodies nil))
       ; The messages and the Tool calls; the status, what is shown, and the messages sent
       (cl-letf (((symbol-function 'emacs-as-harness--http-request)
                  (lambda (_ path body _ callback &rest _)
                    (when (equal path "/chat/completions")
                      (push (decode-coding-string body 'utf-8) bodies)
                      (run-at-time
                       0 nil callback
                       "{\"choices\":[{\"message\":{\"role\":\"assistant\",\"content\":\"ok\"}}]}"))
                    #'ignore)))
         (pcase-dolist
             (`(,name ,messages ,calls ,status ,shown ,sent)
              `(("text and thinking" (,(funcall cut ":thinking: word-mused" ":content: part"))
                 "" failed
                 ((:thinking "word-mused") ("assistant" . "part") :cut-off)
                 (("assistant" "part")))
                ("thinking alone" (,(funcall cut ":thinking: word-mused"))
                 "" failed ((:thinking "word-mused") :cut-off) nil)
                ("neither, and spaces alone"
                 (,(funcall cut) ,(funcall cut ":content:  \\n "))
                 "" failed (:cut-off :cut-off) nil)
                ("after a result of a Tool"
                 (,(funcall drawer "assistant" (concat ":tool_calls: " call))
                  ,(funcall cut ":content: part"))
                 ,(concat (funcall entry "{\"type\":\"request\",\"operation\":\"now\",\"arguments\":{}}")
                          (funcall entry "{\"type\":\"result\",\"operation\":\"now\",\"content\":\"x\"}"))
                 failed ("now" ("assistant" . "part") :cut-off)
                 (("assistant" :null) ("tool" t) ("assistant" "part")))
                ("two cut off, and an answer"
                 (,(funcall cut ":content: one") ,(funcall cut ":content: two")
                  ,(funcall drawer "assistant" ":content: done"))
                 "" waiting
                 (("assistant" . "one") :cut-off ("assistant" . "two") :cut-off
                  ("assistant" . "done"))
                 (("assistant" "one") ("assistant" "two") ("assistant" "done")))))
           (let ((path (concat emacs-as-harness-session-root "ses_cut.org")))
             (make-directory emacs-as-harness-session-root t)
             (write-region (concat "#+TITLE: Conversation\n#+PROJECT: " root "\n* Messages\n"
                                   asked (apply #'concat messages)
                                   "* Tool calls\n" calls "* Approvals\n* Branches\n")
                           nil path nil 'silent)
             (setq emacs-as-harness--conversations nil
                   bodies nil)
             (emacs-as-harness--resume path (emacs-as-harness--default-provider))
             (let ((conversation (emacs-as-harness-conversation "ses_cut")))
               (assert-equal (list status (cons '("user" . "q") shown))
                             (list (plist-get conversation :status)
                                   (plist-get conversation :shown))
                             (concat name ": resumed")))
             (emacs-as-harness-send-message "ses_cut" "Go on")
             (start-test--wait)
             (assert-equal
              (append '(("user" "q")) sent '(("user" "Go on")))
              (mapcar (lambda (message)
                        (let ((role (gethash "role" message)))
                          (list role (if (equal role "tool") t (gethash "content" message)))))
                      (gethash "messages" (json-parse-string (car bodies))))
              (concat name ": sent"))
             (assert-equal nil (string-match-p "word-\\|thinking\\|cut_off" (car bodies))
                           (concat name ": no word of the thinking or of the field")))))))))

; UC-109: Resume a conversation, Extension 2a
; UI-79: The reply where a transcript cannot be read, the line, and case 1
; IO-147: Canonical Org transcript encoding, Format, Each section: PROJECT, and Example, refused
; IO-138: Canonical transcript message encoding, Format, Each field, and Example, refused
; IO-140: Canonical transcript Tool call encoding, Format, Each field, the paragraph on the writer, and Example, refused
; IO-106: Tool interaction messages, Each field
(deftest raw-api-start-reads-no-transcript-out-of-its-form ()
  (let* ((directory (file-name-as-directory (make-temp-file "start-form-" t)))
         (path (concat directory "ses_1.org"))
         (request ":PROPERTIES:\n:tool_call_id: c\n:message: {\"type\":\"request\",\"operation\":\"now\",\"arguments\":{}}\n:END:\n")
         (result ":PROPERTIES:\n:tool_call_id: c\n:message: {\"type\":\"result\",\"operation\":\"now\",\"content\":\"x\"}\n:END:\n")
         (read (lambda (text)
                 (let ((coding-system-for-write 'utf-8-unix))
                   (write-region text nil path nil 'silent))
                 (emacs-as-harness--read-transcript path)))
         (cases
          `(("content over two lines" ":content: hi" ":content: h\ni" 7)
            ("no role" ":role: user\n" "" 4)
            ; IO-138: Canonical transcript message encoding, Format, old-message, and Each field: thinking
            ("thinking not escaped" ":role: assistant\n" ":role: assistant\n:thinking: say \"hi\"\n" 10)
            ("thinking over two lines" ":role: assistant\n" ":role: assistant\n:thinking: h\ni\n" 11)
            ("thinking twice" ":role: assistant\n" ":role: assistant\n:thinking: hi\n:thinking: ho\n" 11)
            ("thinking after the content" ":content: done\n" ":content: done\n:thinking: hi\n" 15)
            ("thinking of a user" ":role: user\n" ":role: user\n:thinking: hi\n" 6)
            ; IO-138: Canonical transcript message encoding, Format and Each field: cut_off
            ("cut_off of another value" ":content: done\n" ":content: done\n:cut_off: nil\n" 15)
            ("cut_off with no value" ":content: done\n" ":content: done\n:cut_off:\n" 15)
            ("cut_off of a user" ":content: hi\n" ":content: hi\n:cut_off: t\n" 7)
            ("cut_off before the content" ":content: done\n" ":cut_off: t\n:content: done\n" 15)
            ("cut_off with tool_calls" "\"{}\"}}]\n" "\"{}\"}}]\n:cut_off: t\n" 10)
            ("cut_off with a Snapshot" ":content: done\n"
             ":content: done\n:snapshot: refs/x\n:cut_off: t\n" 15)
            ("a role that is none" ":role: user" ":role: tool" 5)
            ("a field of no form" ":role: user" ":name: user" 5)
            ("a field twice" ":content: hi\n" ":content: hi\n:content: ho\n" 7)
            ("content not escaped" ":content: hi" ":content: say \"hi\"" 6)
            ("no content of a user" ":content: hi\n" "" 4)
            ("tool_calls of no form" ":tool_calls: [" ":tool_calls: [1," 10)
            ("tool_calls of none" ":role: assistant\n:content: done" ":role: assistant\n:content: done\n:tool_calls: []" 15)
            ("tool_calls of a user" ":content: hi\n"
             ":content: hi\n:tool_calls: [{\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"now\",\"arguments\":\"{}\"}}]\n" 7)
            ("a drawer of no field" ":role: user\n:content: hi\n" "" 4)
            ("no tool_call_id" ,(concat ":tool_call_id: c\n:message: {\"type\":\"request\"") ":message: {\"type\":\"request\"" 17)
            ("no message" ":message: {\"type\":\"request\",\"operation\":\"now\",\"arguments\":{}}\n" "" 17)
            ("a message that is no JSON" "\"arguments\":{}}\n" "\"arguments\":{}\n" 19)
            ("a message of no type" "\"type\":\"result\"" "\"type\":\"answer\"" 23)
            ("a result of no content" ",\"content\":\"x\"" "" 23)
            ("a line between drawers" ":END:\n* Tool calls" ":END:\nnote\n* Tool calls" 16)
            ("a drawer with no end" ":content: done\n:END:\n" ":content: done\n" 12)
            ("fields in no drawer" ":PROPERTIES:\n:role: user\n:content: hi\n:END:\n" ":role: user\n:content: hi\n" 4)
            ("a headline in a section" ":content: done\n:END:\n" ":content: done\n:END:\n** note\n" 16)
            ("a section of none of the four" "* Tool calls" "* Notes\n* Tool calls" 16)
            ("an entry of another call" ,result ,(string-replace ": c\n" ": d\n" result) 21)
            ("a result in the place of a request" ,request "" 17)
            ("an entry of another operation" "\"result\",\"operation\":\"now\"" "\"result\",\"operation\":\"later\"" 21)
            ("an entry too many" ,result ,(concat result result) 25)
            ("a call with no answer before a message" ,result "" 8)
            ("a call with no entry before a message" ,(concat request result) "" 8)
            ("a section Messages after Branches" "* Branches\n" "* Branches\n* Messages\n" 27)
            ("a heading with a tag" "* Tool calls" "* Tool calls :x:" 16)
            ("a heading with a priority" "* Tool calls" "* [#A] Tool calls" 16)
            ("a heading made a comment" "* Tool calls" "* COMMENT Tool calls" 16)
            ("a heading with a space after it" "* Tool calls" "* Tool calls " 16)
            ("an empty line" ":END:\n* Tool calls" ":END:\n\n* Tool calls" 16)
            ("a second Project" "* Messages" "#+PROJECT: /q/\n* Messages" 3)
            ("a provider with no name" "* Messages" "#+PROVIDER: \n* Messages" 3)
            ("the provider above the Project" "#+PROJECT: /p/\n" "#+PROVIDER: local\n#+PROJECT: /p/\n" 2)
            ("another title" "#+TITLE: Conversation" "#+TITLE: Notes" 1)
            ("a first line with another encoding" "#+TITLE:"
             "# -*- mode: org; coding: latin-1 -*-\n#+TITLE:" 1)
            ("the first line twice" "#+TITLE:"
             "# -*- mode: org; coding: utf-8 -*-\n# -*- mode: org; coding: utf-8 -*-\n#+TITLE:" 2)
            ("the first line after TITLE" "#+PROJECT: /p/"
             "# -*- mode: org; coding: utf-8 -*-\n#+PROJECT: /p/" 2)
            ("an Approval that does not say what was asked" "* Branches"
             ":PROPERTIES:\n:tool_call_id: c\n:answer: approved\n:time: t\n:before: 1\n:after: 2\n:END:\n* Branches" 26)
            ("a drawer in Branches" "* Branches\n" "* Branches\n:PROPERTIES:\n:END:\n" 27)
            ("no Project" "#+PROJECT: /p/\n" "" nil)
            ("a Project that is no absolute path" "#+PROJECT: /p/" "#+PROJECT: p/" 2)
            ("no section Messages" ,(substring start-test--whole (string-search "* Messages" start-test--whole)
                                               (string-search "* Tool calls" start-test--whole))
             "" nil)
            ("no section Tool calls" ,(substring start-test--whole (string-search "* Tool calls" start-test--whole))
             "" nil)
            ("cut off before Approvals" "* Approvals\n* Branches\n" "" nil)
            ("cut off before Branches" "* Branches\n" "" nil)
            ("no text" ,start-test--whole "" nil)))
         (headed
          `(("a heading without a drawer" "** You\n:PROPERTIES:\n:role: user\n:END:\n" "** You\n" 5)
            ("a blank line after a heading" "** You\n" "** You\n\n" 5)
            ("a drawer indented" "** You\n:PROPERTIES:" "** You\n  :PROPERTIES:" 6)
            ("a field more" ":role: user\n" ":role: user\n:ID: 1\n" 8)
            ("no role" ":role: user\n" "" 6)
            ("thinking of a user" "hi\n#+end_example\n"
             "hi\n#+end_example\n*** Thinking\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n#+begin_example\nhm\n#+end_example\n" 12)
            ("VISIBILITY of another value" ":VISIBILITY: folded" ":VISIBILITY: all" 22)
            ("a heading of the user's own in a text" "hi\n" "hi\n** Notes\nmore\n" 11)
            ("a keyword of the user's own in a text" "hi\n" "hi\n  #+TBLFM: $1=1\n" 11)
            ("a byte that is no UTF-8" "hi\n"
             ,(concat "h" (string (unibyte-char-to-multibyte #xff)) "\n") 10)
            ("something after the page break" "\f\n" "\f\nx\n" 30))))
    (unwind-protect
        (progn
          (assert-equal nil (plist-get (funcall read start-test--whole) :fault)
                        "the one the cases are made of is in its form")
          (assert-equal nil (plist-get (funcall read (concat "# -*- mode: org; coding: utf-8 -*-\n" start-test--whole))
                                       :fault)
                        "and with the first line")
          (assert-equal
           (mapcar (lambda (case) (list (car case) (list :fault (nth 3 case)))) cases)
           (mapcar (pcase-lambda (`(,name ,old ,new ,_))
                     (list name (funcall read (string-replace old new start-test--whole))))
                   cases)
           "each fault is told, with its line or none")
          (assert-equal nil (plist-get (funcall read start-test--whole-headings) :fault)
                        "the one the second cases are made of is in its form")
          ; IO-138: Canonical transcript message encoding, Format, Each field, and Example, refused
          ; UI-79: The reply where a transcript cannot be read, the line
          (assert-equal
           (mapcar (lambda (case) (list (car case) (list :fault (nth 3 case)))) headed)
           (mapcar (pcase-lambda (`(,name ,old ,new ,_))
                     (cl-assert (string-search old start-test--whole-headings))
                     (list name (funcall read (string-replace
                                               old new start-test--whole-headings))))
                   headed)
           "each fault of a message under a heading is told, with its line")
          (funcall read start-test--whole)
          (set-file-modes path 0)
          (assert-equal '(:fault nil) (emacs-as-harness--read-transcript path)
                        "a file without read permission has a fault and no line"))
      (delete-directory directory t))))

; UC-109: Resume a conversation, Main success scenario step 2
; IO-147: Canonical Org transcript encoding, Format, "optional (#+STARTUP: showall newline)" and "page-break"
; IO-138: Canonical transcript message encoding, Format, Each field, and third Example
(deftest raw-api-start-reads-a-transcript-that-holds-both-forms ()
  (let* ((directory (file-name-as-directory (make-temp-file "start-form-" t)))
         (path (concat directory "ses_1.org")))
    (unwind-protect
        (progn
          (let ((coding-system-for-write 'utf-8-unix))
            (write-region
             (concat
              "#+TITLE: Conversation\n#+PROJECT: /p/\n#+PROVIDER: local\n"
              "#+STARTUP: showall\n* Messages\n"
              ":PROPERTIES:\n:role: system\n:content: the\\nrules\n:END:\n"
              "** You\n:PROPERTIES:\n:role: user\n:END:\n#+begin_example\nInspect\n,* this\n#+end_example\n"
              "** TODO Assistant :mine:\n:PROPERTIES:\n:role: assistant\n"
              ":tool_calls: [{\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"now\",\"arguments\":\"{}\"}}]\n"
              ":END:\n*** Thinking\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n#+begin_example\nFirst\nlook.\n#+end_example\n"
              "** Assistant\n:PROPERTIES:\n:role: assistant\n"
              ":snapshot: refs/emacs-as-harness/ses_1/1\n:END:\n#+begin_example\nDone.\n#+end_example\n"
              "** You\n:PROPERTIES:\n:role: user\n:END:\n#+begin_example\n\n#+end_example\n"
              "** Assistant\n:PROPERTIES:\n:role: assistant\n:cut_off: t\n:END:\n#+begin_example\nFirst, open\n#+end_example\n"
              "* Tool calls\n"
              ":PROPERTIES:\n:tool_call_id: c\n:message: {\"type\":\"request\",\"operation\":\"now\",\"arguments\":{}}\n:END:\n"
              ":PROPERTIES:\n:tool_call_id: c\n:message: {\"type\":\"result\",\"operation\":\"now\",\"content\":\"x\"}\n:END:\n"
              "* Approvals\n* Branches\n\f\n")
             nil path nil 'silent))
          (let* ((read (emacs-as-harness--read-transcript path))
                 (messages
                  (mapcar (lambda (message)
                            (mapcar (lambda (field)
                                      (if (eq (car field) 'tool_calls)
                                          (cons 'tool_calls
                                                (mapcar (lambda (call) (gethash "id" call))
                                                        (cdr field)))
                                        field))
                                    message))
                          (plist-get read :messages))))
            ; IO-138: Canonical transcript message encoding, Each field: role, text, thinking, content, tool_calls, snapshot, and cut_off
            (assert-equal
             '("/p/" "local"
               (((role . "system") (content . "the\nrules"))
                ((role . "user") (content . "Inspect\n* this"))
                ((role . "assistant") (content . nil) (thinking . "First\nlook.")
                 (tool_calls "c"))
                ((role . "tool") (tool_call_id . "c")
                 (content . "{\"type\":\"result\",\"operation\":\"now\",\"content\":\"x\"}"))
                ((role . "assistant") (content . "Done.")
                 (snapshot . "refs/emacs-as-harness/ses_1/1"))
                ((role . "user") (content . ""))
                ((role . "assistant") (content . "First, open") (cut_off . t))))
             (list (plist-get read :root) (plist-get read :provider) messages)
             "both forms give the same fields")))
      (delete-directory directory t))))

(defconst start-test--texts
  `(("none" nil)
    ("empty" "")
    ("only line breaks" "\n\n\n")
    ("several at the end" "a\n\n\n")
    ("the form's headings and drawers"
     "* Messages\n** You\n:PROPERTIES:\n:role: user\n:END:\n*** Thinking\n* Branches\n:END:")
    ("commas" ",* a\n,,* b\n  ,#+c\n\t* d\n#+e\n,\n,,,\nf,* g\n  plain")
    ("CR and a form feed" "a\r\n\fb\r\n\f\nc\r")
    ("a last line of 300,000 commas" ,(concat "a\n" (make-string 300000 ?,)))
    ("the ends of a block"
     "#+end_example\n,#+end_example\n  #+end_example\n#+END_EXAMPLE\n#+begin_example\n#+end_example x")
    ("code with a header"
     "src_elisp[:var x=1]{x} src,_a[]{b} src,,_c[d\ne]{ xsrc_src_f[g]{h} src_|i[]{\n| =src_j[]{} |")
    ("code in both letter cases"
     "SRC_a{b} Src,_c[d] sRc,,_e{ src_a_SRC,_f{ src_src_g[ Src_h{src_i}")
    ("code with none" "src_{a} src_ b[]{ src_c{d} src_e [f]{ src_g\n[h]{ src_i[ ]{ SRC_j[] src_k[l")
    ("a line of 2 MB" ,(make-string 2000000 ?x))
    ("20,000 src_ in a row" ,(concat (apply #'concat (make-list 20000 "src_")) "["))
    ("20,000 pieces of code" ,(apply #'concat (make-list 20000 "src_a[")))
    ("1 MB" ,(apply #'concat (make-list 26000 "* src_b[c] | =d | and prose\n"))))
  "Texts a transcript could be misled by, each after its name")

; IO-138: Canonical transcript message encoding, Each field: text
(deftest raw-api-start-reads-a-text-as-it-was ()
  (let* ((directory (file-name-as-directory (make-temp-file "start-form-" t)))
         (path (concat directory "ses_1.org"))
         (texts (append
                 start-test--texts
                 (let ((bits '("*" "#+" "end_example" "begin_example" "," "src" "SRC" "_" "["
                               "{" "]" " " "\t" "\n" "a" "|" ":END:" "\r")))
                   (random "made-up texts")
                   (mapcar (lambda (number)
                             (list (format "made up %d" number)
                                   (mapconcat (lambda (_) (nth (random (length bits)) bits))
                                              (make-list (1+ (random 30)) nil))))
                           (number-sequence 1 300)))))
         (drawer (lambda (&rest lines)
                   (concat ":PROPERTIES:\n" (mapconcat (lambda (line) (concat line "\n")) lines)
                           ":END:\n")))
         (body (lambda (text)
                 (if text
                     (with-temp-buffer
                       (emacs-as-harness--insert-text text)
                       (buffer-string))
                   ""))))
    (unwind-protect
        ; IO-138: Canonical transcript message encoding, Each field: text, "line for line as it is"
        (assert-equal
         (mapcar (pcase-lambda (`(,name ,text))
                   (list name text text))
                 texts)
         (mapcar
          (pcase-lambda (`(,name ,text))
            (let ((coding-system-for-write 'utf-8-unix))
              (write-region
               (concat "#+TITLE: Conversation\n#+PROJECT: /p/\n* Messages\n"
                       "** You\n" (funcall drawer ":role: user") (funcall body "hi")
                       "** Assistant\n"
                       (funcall drawer ":role: assistant" ":cut_off: t")
                       (funcall body text)
                       (if text
                           (concat "*** Thinking\n"
                                   (funcall drawer ":VISIBILITY: folded")
                                   (funcall body text))
                         "")
                       "* Tool calls\n* Approvals\n* Branches\n")
               nil path nil 'silent))
            (let ((message (nth 1 (plist-get (emacs-as-harness--read-transcript path)
                                             :messages))))
              (list name (cdr (assq 'content message)) (cdr (assq 'thinking message)))))
          texts)
         "each text and each thinking is read as it was")
      (delete-directory directory t))))

(defun start-test--call-with-sessions (function)
  "Call FUNCTION with the root of a new Project, which is `default-directory',
with a new Session storage root apart from it, and no Conversation opened."
  (doubles-with-clock
    ; BR-93: The model is told the names of the open Buffers with each message, Rule
    (cl-letf (((symbol-function 'emacs-as-harness--buffers-line) #'ignore))
      (let* ((home (file-name-as-directory (make-temp-file "start-sessions-" t)))
             (root (concat home "project/"))
             (default-directory root)
             (emacs-as-harness-session-root (concat home "sessions/"))
             (emacs-as-harness--conversations nil)
             (emacs-as-harness-event-functions nil)
             (emacs-as-harness-providers nil)
             (emacs-as-harness-model "test-model"))
        (unwind-protect
            (progn
              (make-directory (concat root ".git") t)
              (funcall function root))
          (delete-directory home t))))))

(defun start-test--write-transcript (session-id root minute &rest messages)
  "Write the transcript of SESSION-ID for the Project at ROOT, changed at MINUTE
past 14:00, with MESSAGES, each a role, a content, and the Tool calls where it
has them.  Return its path."
  (let ((path (emacs-as-harness--write-canonical-transcript session-id root)))
    (pcase-dolist (`(,role ,content ,calls) messages)
      (emacs-as-harness--append-message path role content calls))
    (set-file-times path (encode-time (list 0 minute 14 24 12 2026 nil -1 nil)))
    path))

(defun start-test--spoil (path old new)
  "Replace OLD with NEW in the file at PATH, and leave the time of its change."
  (let ((time (file-attribute-modification-time (file-attributes path)))
        (text (start-test--file-string path)))
    (cl-assert (string-search old text))
    (write-region (string-replace old new text) nil path nil 'silent)
    (set-file-times path time)))

(defun start-test--run-resume (prefix &optional pick)
  "Run the command that resumes with the prefix argument PREFIX, PICK called
with the names at each question for the answer.  Return what the command gives,
and each question with its names, whether one of them must be given, and how
they are sorted."
  (let ((asked nil))
    (cl-letf (((symbol-function 'completing-read)
               (lambda (prompt table &optional predicate require-match &rest _)
                 (let ((names (all-completions "" table predicate))
                       (metadata (completion-metadata "" table predicate)))
                   (push (list prompt names require-match
                               (completion-metadata-get metadata 'display-sort-function))
                         asked)
                   (funcall pick names)))))
      (let* ((current-prefix-arg prefix)
             (given (call-interactively 'emacs-as-harness-resume-conversation)))
        (list given (nreverse asked))))))

(defun start-test--transcript-at (session-id root time &rest messages)
  "Write the transcript of SESSION-ID for the Project at ROOT, changed at TIME,
a day and a time of December 2026, with MESSAGES.  Return its path."
  (let ((path (apply #'start-test--write-transcript session-id root 0 messages)))
    (set-file-times path (date-to-time (concat "2026-12-" time ":00")))
    path))

(defun start-test--offered (&optional names-only)
  "The names offered to resume, or nil; with NAMES-ONLY nil, what the command
gives before them"
  (pcase-let* ((`(,given ,questions) (start-test--run-resume nil (lambda (_) "")))
               (names (nth 1 (car questions))))
    (if names-only names (list given names))))

; UI-181: The words that ask which Conversation to resume, its words and examples
; UC-109: Resume a conversation, Main success scenario step 1 and Extension 1a
; UI-70: The notice that a Conversation has its answer, or gets none, its words
; IO-8: Canonical transcript filename, Format
; IO-147: Canonical Org transcript encoding, Each section: PROJECT
(deftest raw-api-resume-offers-the-conversations-of-every-project ()
  (assert-equal t (fboundp 'emacs-as-harness-resume-conversation))
  (start-test--call-with-sessions
   (lambda (root)
     (let* ((home (file-name-directory (directory-file-name root)))
            (other (concat home "e-unit.el/"))
            (gone (concat home "web/")))
       (make-directory other)
       (start-test--transcript-at "ses_123" root "24 14:05"
                                  '("system" "rules")
                                  '("user" "Inspect this project"))
       (start-test--transcript-at "ses_456" other "23 09:41"
                                  '("user" "Why does the build fail?"))
       (start-test--transcript-at "ses_1" root "22 10:00"
                                  '("user" "Say what it does, at length, so that all is told\nPlease"))
       (start-test--transcript-at "ses_789" gone "20 18:30" '("user" "Try the parser"))
       (start-test--transcript-at "ses_2" root "19 08:00" '("user" "Second \"one\""))
       (start-test--transcript-at "ses_6" root "24 15:00" '("user" "Open now"))
       (push (cons "ses_6" (make-emacs-as-harness--conversation))
             emacs-as-harness--conversations)
       (start-test--transcript-at "ses_7" other "24 16:00")
       (write-region "notes" nil
                     (expand-file-name "notes.org" emacs-as-harness-session-root)
                     nil 'silent)
       ; UI-181: The words that ask which Conversation to resume, "Those of the"
       (assert-equal
        '(nil (("Resume which Conversation? "
                ("Inspect this project (2026-12-24 14:05, ses_123)"
                 "Say what it does, at length, so that all… (2026-12-22 10:00, ses_1)"
                 "Second \"one\" (2026-12-19 08:00, ses_2)"
                 "Why does the build fail? (e-unit.el, 2026-12-23 09:41, ses_456)"
                 "Try the parser (web, no longer there, 2026-12-20 18:30, ses_789)")
                t identity)))
        (start-test--run-resume nil (lambda (_) ""))
        "the Project's first, and nothing given resumes none")
       (assert-equal 1 (length emacs-as-harness--conversations) "nothing is opened")
       ; UC-109: Resume a conversation, Extension 1a
       (assert-equal
        '("Inspect this project (project, 2026-12-24 14:05, ses_123)"
          "Why does the build fail? (e-unit.el, 2026-12-23 09:41, ses_456)"
          "Say what it does, at length, so that all… (project, 2026-12-22 10:00, ses_1)"
          "Try the parser (web, no longer there, 2026-12-20 18:30, ses_789)"
          "Second \"one\" (project, 2026-12-19 08:00, ses_2)")
        (let ((default-directory home)) (start-test--offered t))
        "in no Project all are given with theirs")))))

; UI-181: The words that ask which Conversation to resume, case 2
; UC-109: Resume a conversation, Extension 1f
(deftest raw-api-resume-looks-on-no-other-machine-for-a-project ()
  (start-test--call-with-sessions
   (lambda (root)
     (let* ((asked nil)
            (handler nil))
       (setq handler
             (lambda (operation &rest arguments)
               (push operation asked)
               (if (eq operation 'file-remote-p)
                   "/fake:host:"
                 (let ((inhibit-file-name-handlers
                        (cons handler (and (eq inhibit-file-name-operation operation)
                                           inhibit-file-name-handlers)))
                       (inhibit-file-name-operation operation))
                   (apply operation arguments)))))
       (start-test--transcript-at "ses_1" root "24 14:05" '("user" "Here"))
       (start-test--spoil
        (start-test--transcript-at "ses_2" root "23 09:41" '("user" "There"))
        (concat "#+PROJECT: " root) "#+PROJECT: /fake:host:/proj/")
       (start-test--spoil
        (start-test--transcript-at "ses_3" root "22 09:41")
        (concat "#+PROJECT: " root) "#+PROJECT: /fake:host:/proj/")
       (let ((file-name-handler-alist
              (cons (cons "\\`/fake:" handler) file-name-handler-alist)))
         (assert-equal '("Here (2026-12-24 14:05, ses_1)"
                         "There (proj, 2026-12-23 09:41, ses_2)")
                       (start-test--offered t)))
       (assert-equal t (and (memq 'file-remote-p asked) t))
       (assert-equal nil (seq-intersection
                          asked '(file-exists-p file-directory-p file-truename
                                  file-attributes file-readable-p file-symlink-p
                                  file-modes insert-file-contents directory-files
                                  access-file file-accessible-directory-p))
                     "nothing that looks at a file is asked of the other machine")))))

; UI-181: The words that ask which Conversation to resume, its words
; BR-51: Nothing goes to another machine without the user's agreement, Rule
(deftest raw-api-resume-asks-a-conversations-machine-nothing-to-order-them ()
  (start-test--call-with-sessions
   (lambda (root)
     (let* ((asked nil)
            (handler nil)
            (text '(expand-file-name file-name-directory file-name-nondirectory
                    file-name-as-directory directory-file-name file-remote-p
                    abbreviate-file-name substitute-in-file-name
                    unhandled-file-name-directory))
            ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
            (emacs-as-harness--conversations
             (list (cons "ses_8" (make-emacs-as-harness--conversation
                                  :session-id "ses_8" :about '(nil "*eah-mail*" nil)))
                   (cons "ses_9" (make-emacs-as-harness--conversation
                                  :session-id "ses_9" :root "/ssh:nowhere.invalid:/proj/")))))
       (setq handler
             (lambda (operation &rest arguments)
               (cond
                ((eq operation 'file-remote-p) "/ssh:nowhere.invalid:")
                ((not (memq operation text)) (push operation asked) nil)
                (t
                 (let ((inhibit-file-name-handlers
                        (cons handler (and (eq inhibit-file-name-operation operation)
                                           inhibit-file-name-handlers)))
                       (inhibit-file-name-operation operation))
                   (apply operation arguments))))))
       (start-test--transcript-at "ses_1" root "24 14:05" '("user" "Here"))
       (start-test--spoil
        (start-test--transcript-at "ses_2" root "23 09:41" '("user" "There"))
        (concat "#+PROJECT: " root) "#+PROJECT: /ssh:nowhere.invalid:/proj/")
       (let ((file-name-handler-alist
              (list (cons "\\`/ssh:nowhere" handler))))
         ; IO-153: What an Extension can do with a Conversation, Each field: view and at
         (dolist (where '(view list name))
           (with-temp-buffer
             (setq default-directory "/ssh:nowhere.invalid:/proj/")
             (if (eq where 'view)
                 (setq-local emacs-as-harness-view-session-id "ses_9")
               ; UI-178: The list of Conversations, "The list's directory is the root of the Project"
               (setq-local emacs-as-harness-session-id-at-point-function
                           (lambda () (and (eq where 'list) "ses_9"))))
             (assert-equal '("There (2026-12-23 09:41, ses_2)"
                             "Here (project, 2026-12-24 14:05, ses_1)")
                           (start-test--offered t)
                           (format "in the %s, its Project's come first" where)))))
       (assert-equal nil (delete-dups asked)
                     "nothing that looks at a file is asked of the other machine")))))

(defun start-test--about-transcript (session-id time header &rest messages)
  "Write the transcript of SESSION-ID, changed at TIME, with MESSAGES, HEADER
standing where the line of its Project would.  Return its path."
  (let ((path (apply #'start-test--transcript-at session-id "/eah-made-up/" time messages)))
    (start-test--spoil path "#+PROJECT: /eah-made-up/\n" header)
    path))

; UI-181: The words that ask which Conversation to resume, its words, "Those of the", cases 2 and 3, and its examples
; UC-109: Resume a conversation, Main success scenario step 1 and Extensions 1a and 1g
; BR-101: A folder is taken for a Project where version control keeps it, Rule and Example 4
; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
; IO-147: Canonical Org transcript encoding, Format and Each section: PROJECT, BUFFER, and FILE
(deftest raw-api-resume-offers-first-those-of-where-the-user-is ()
  (start-test--call-with-sessions
   (lambda (root)
     (let* ((plain (concat (file-name-directory (directory-file-name root)) "plain/"))
            (notes (concat plain "notes.org"))
            (buffers (buffer-list)))
       (make-directory plain)
       (write-region "notes" nil notes nil 'silent)
       (unwind-protect
           (let ((mail (start-test--buffer "*eah-mail*" plain "mail"))
                 (file (start-test--buffer "notes.org" plain "notes"))
                 (ours (start-test--buffer "*eah-in-project*" root ""))
                 (other (start-test--buffer "*eah-other*" plain ""))
                 (unseen (start-test--buffer "*eah-\ufffd*" plain ""))
                 (view (start-test--buffer "*eah-view*" root "")))
             (with-current-buffer file
               (setq buffer-file-name notes))
             (with-current-buffer view
               (setq-local emacs-as-harness-view-session-id "ses_v"))
             (push (cons "ses_v" (make-emacs-as-harness--conversation
                                  :session-id "ses_v" :about (list nil "*eah-mail*" nil)))
                   emacs-as-harness--conversations)
             (start-test--about-transcript
              "ses_1" "24 10:00" "#+BUFFER: \"*eah-mail*\"\n" '("user" "Mail one"))
             (start-test--about-transcript
              "ses_2" "23 10:00"
              (format "#+BUFFER: \"old.org\"\n#+FILE: \"%s\"\n" notes)
              '("user" "Notes"))
             (start-test--transcript-at "ses_3" root "22 10:00" '("user" "In the project"))
             (start-test--about-transcript
              "ses_4" "21 10:00" "#+BUFFER: \"*eah-mail*\"\n" '("user" "Mail two"))
             (start-test--about-transcript
              "ses_5" "20 10:00" "#+BUFFER: \"*eah-gone*\"\n" '("user" "Gone"))
             (start-test--spoil
              (start-test--about-transcript
               "ses_6" "19 10:00" "#+BUFFER: \"*eah-post*\"\n"
               (list "user" (concat "Look\n#+PROJECT: " root)))
              ",#+PROJECT: " "#+PROJECT: ")
             (start-test--about-transcript "ses_7" "18 10:00" "#+BUFFER: \"*eah-mail*\"\n")
             (start-test--about-transcript
              "ses_8" "17 10:00" "#+BUFFER: *eah-mail*\n" '("user" "Bad name"))
             (start-test--about-transcript
              "ses_9" "16 10:00" "#+BUFFER: \"notes.org\"\n#+FILE: \"notes.org\"\n"
              '("user" "Bad file"))
             (start-test--about-transcript
              "ses_10" "15 10:00" "#+BUFFER: \"notes.org\"\n" '("user" "Same name"))
             (start-test--about-transcript
              "ses_11" "14 10:00" "#+BUFFER: \"*eah-\ufffd*\"\n" '("user" "Unseen"))
             (start-test--spoil
              (start-test--about-transcript
               "ses_12" "13 10:00" "" (list "user" (concat "Headless\n#+PROJECT: " root)))
              ",#+PROJECT: " "#+PROJECT: ")
             (let* ((words
                     (lambda (closed)
                       `((1 "Mail one" ,(concat "*eah-mail*" closed) "24")
                         (2 "Notes" ,(abbreviate-file-name notes) "23")
                         (3 "In the project" "project" "22")
                         (4 "Mail two" ,(concat "*eah-mail*" closed) "21")
                         (5 "Gone" "*eah-gone*, not open" "20")
                         (6 "unreadable" "*eah-post*, not open" "19")
                         (8 "unreadable" nil "17")
                         (9 "unreadable" nil "16")
                         (10 "Same name" "Buffer notes.org, not open" "15")
                         (11 "Unseen" "*eah-\ufffd*, not open" "14")
                         (12 "unreadable" nil "13"))))
                    (expected
                     (lambda (first &optional closed)
                       (mapcar (pcase-lambda (`(,number ,message ,where ,day))
                                 (format "%s (%s2026-12-%s 10:00, ses_%d)"
                                         message
                                         (if (and where (not (memq number first)))
                                             (concat where ", ")
                                           "")
                                         day number))
                               (let ((all (funcall words (or closed ""))))
                                 (append (mapcar (lambda (number) (assq number all)) first)
                                         (seq-remove (lambda (one) (memq (car one) first))
                                                     all))))))
                    (offered
                     (lambda (buffer)
                       (with-current-buffer buffer
                         (start-test--offered t)))))
               (assert-equal (funcall expected '(1 4)) (funcall offered mail)
                             "in a Buffer in no Project, those about it")
               (assert-equal (funcall expected '(2)) (funcall offered file)
                             "in the Buffer of a file, those with that file")
               (assert-equal (funcall expected '(3)) (funcall offered ours)
                             "in a Project, those of it")
               (assert-equal (funcall expected nil) (funcall offered other)
                             "in a Buffer that none is about, none first")
               (assert-equal (funcall expected nil) (funcall offered unseen)
                             "a name read with U+FFFD in it is none the user is in")
               (assert-equal (funcall expected '(1 4)) (funcall offered view)
                             "in the view of one about a Buffer, those about that one")
               (kill-buffer mail)
               (assert-equal (funcall expected '(1 4) ", not open") (funcall offered view)
                             "and so once that Buffer is closed")
               (assert-equal (funcall expected nil ", not open") (funcall offered other)
                             "elsewhere it is said not to be open")))
         (dolist (buffer (seq-difference (buffer-list) buffers))
           (when (buffer-live-p buffer)
             (with-current-buffer buffer (set-buffer-modified-p nil))
             (kill-buffer buffer))))))))

; UI-181: The words that ask which Conversation to resume, its words and case 3
; BR-101: A folder is taken for a Project where version control keeps it, Rule
(deftest raw-api-resume-asks-version-control-once-for-each-directory ()
  (start-test--call-with-sessions
   (lambda (root)
     (let* ((home (file-name-directory (directory-file-name root)))
            (plain (concat home "plain/"))
            (kept (concat home "kept/"))
            (buffers (buffer-list))
            (asked nil)
            (ask (symbol-function 'vc-responsible-backend)))
       (make-directory plain)
       (make-directory (concat kept ".git") t)
       (unwind-protect
           (progn
             (pcase-dolist (`(,number ,day ,directory)
                            `((1 24 ,plain) (2 23 ,plain) (3 22 ,kept) (4 21 ,kept)))
               (start-test--buffer (format "*eah-%d*" number) directory "")
               (start-test--about-transcript
                (format "ses_%d" number) (format "%d 10:00" day)
                (format "#+BUFFER: \"*eah-%d*\"\n" number) '("user" "Hello")))
             (with-fake vc-responsible-backend
                 (lambda (directory &rest arguments)
                   (push directory asked)
                   (apply ask directory arguments))
               (dolist (question '(1 2))
                 ; UI-181: The words that ask which Conversation to resume, case 3
                 (assert-equal
                  '("Hello (*eah-1*, 2026-12-24 10:00, ses_1)"
                    "Hello (*eah-2*, 2026-12-23 10:00, ses_2)"
                    "Hello (*eah-3*, not open, 2026-12-22 10:00, ses_3)"
                    "Hello (*eah-4*, not open, 2026-12-21 10:00, ses_4)")
                  (start-test--offered t))
                 (assert-equal (list question question)
                               (list (cl-count plain asked :test #'equal)
                                     (cl-count kept asked :test #'equal))
                               "once for each directory, and again at the next question"))))
         (dolist (buffer (seq-difference (buffer-list) buffers))
           (when (buffer-live-p buffer)
             (kill-buffer buffer))))))))

; UI-181: The words that ask which Conversation to resume, "Asking this asks another machine for nothing"
; BR-101: A folder is taken for a Project where version control keeps it, Rule
; IO-153: What an Extension can do with a Conversation, Each field: root, view, and from
(deftest raw-api-resume-asks-another-machine-nothing-from-a-buffer-on-it ()
  (start-test--call-with-sessions
   (lambda (_)
     (let* ((asked nil)
            (handler nil)
            ; UI-181: The words that ask which Conversation to resume, "by its path alone"
            (text '(expand-file-name file-name-directory file-name-nondirectory
                    file-name-as-directory directory-file-name
                    substitute-in-file-name unhandled-file-name-directory))
            (far "/ssh:nowhere.invalid:")
            (kept (list
                   (cons "ses_v" (make-emacs-as-harness--conversation
                                  :session-id "ses_v"
                                  :root (concat far "~/proj/")
                                  :written-root (concat far "/srv/eah/proj/")))
                   (cons "ses_w" (make-emacs-as-harness--conversation
                                  :session-id "ses_w" :root (concat far "/proj/sub/open/"))))))
       (setq handler
             (lambda (operation &rest arguments)
               (cond
                ((eq operation 'file-remote-p) far)
                ; Emacs Lisp HTTP and JSON interfaces, Established facts
                ((and (memq operation text)
                      (not (and (eq operation 'expand-file-name)
                                (string-search ":~" (car arguments)))))
                 (let ((file-name-handler-alist nil))
                   (apply operation arguments)))
                (t (push operation asked)
                   (error "Nothing is asked of that machine: %s" operation)))))
       (pcase-dolist (`(,id ,time ,root)
                      `(("ses_1" "24 10:00" ,(concat far "/proj/"))
                        ("ses_2" "23 10:00" ,(concat far "/proj/sub/"))
                        ("ses_3" "22 10:00" ,(concat far "/pro"))
                        ("ses_4" "21 10:00" ,(concat far "/srv/eah/proj/"))
                        ("ses_5" "20 10:00" "/")))
         (start-test--spoil (start-test--transcript-at id "/eah-made-up/" time
                                                       (list "user" id))
                            "/eah-made-up/" root))
       (start-test--about-transcript
        "ses_6" "19 10:00" "#+BUFFER: \"*eah-far*\"\n" '("user" "ses_6"))
       (let ((file-name-handler-alist
              (cons (cons "\\`/ssh:nowhere" handler) file-name-handler-alist)))
         (pcase-dolist (`(,directory ,name ,shows ,first ,what)
                        `(("/proj/sub/dir/" "*eah-near*" nil "ses_2"
                           "below two roots, the deepest")
                          ("/proj/other/" "*eah-near*" nil "ses_1"
                           "below the outer alone")
                          ("/prose/" "*eah-far*" nil "ses_6"
                           "in no root, those about the Buffer the user is in")
                          ("/proj/sub/open/dir/" "*eah-near*" nil nil
                           "the root of an open Conversation counts too")
                          ("~/proj/" "*eah-near*" view "ses_4"
                           "in a view, by the whole root")
                          ("~/proj/" "*eah-near*" from "ses_4"
                           "on a line that says which, by the whole root")))
           (let ((emacs-as-harness--conversations (copy-sequence kept))
                 (buffer (generate-new-buffer name))
                 (given nil))
             (unwind-protect
                 (with-current-buffer buffer
                   (setq default-directory (concat far directory))
                   (pcase shows
                     ('view (setq-local emacs-as-harness-view-session-id "ses_v"))
                     ('from (setq-local emacs-as-harness-start-from-function
                                        (lambda () "ses_v"))))
                   (start-test--run-resume nil (lambda (names)
                                                 (setq given names)
                                                 (car names)))
                   ; UI-181: The words that ask which Conversation to resume, its words
                   (assert-equal
                    first
                    (and (string-match "\\`\\(ses_[0-9]\\) (2026-12-[0-9]+ 10:00, \\1)\\'"
                                       (car given))
                         (match-string 1 (car given)))
                    what)
                   (assert-equal 6 (length given) what)
                   ; UC-109: Resume a conversation, Main success scenario step 2
                   (assert-equal 3 (length emacs-as-harness--conversations)
                                 "the first is opened"))
               (kill-buffer buffer)))))
       (assert-equal nil asked "nothing is asked of the other machine")))))

; UI-181: The words that ask which Conversation to resume, "Where the first message cannot be read" and its third example
(deftest raw-api-resume-offers-the-transcripts-it-cannot-read ()
  (start-test--call-with-sessions
   (lambda (root)
     (let ((other (concat (file-name-directory (directory-file-name root)) "web/")))
       (make-directory other)
       (start-test--transcript-at "ses_1" root "20 10:00" '("user" "Here"))
       (start-test--spoil
        (start-test--transcript-at "ses_2" root "21 10:00" '("user" "hi"))
        ":role: user" ":role: nobody")
       (start-test--spoil
        (start-test--transcript-at "ses_3" other "19 10:00" '("user" "hi"))
        ":role: user" ":role: nobody")
       (start-test--spoil
        (start-test--transcript-at "ses_4" root "24 10:00" '("user" "No Project"))
        (concat "#+PROJECT: " root "\n") "")
       (start-test--spoil
        (start-test--transcript-at "ses_5" root "18 10:00" '("user" "Relative"))
        (concat "#+PROJECT: " root) "#+PROJECT: rel/dir")
       ; UI-181: The words that ask which Conversation to resume, "one whose Project or Buffer cannot be read is given among the others"
       (assert-equal '("unreadable (2026-12-21 10:00, ses_2)"
                       "Here (2026-12-20 10:00, ses_1)"
                       "unreadable (2026-12-24 10:00, ses_4)"
                       "unreadable (web, 2026-12-19 10:00, ses_3)"
                       "unreadable (2026-12-18 10:00, ses_5)")
                     (start-test--offered t))))))

; UI-181: The words that ask which Conversation to resume, "Where the first message cannot be read"
; IO-138: Canonical transcript message encoding, Each field: text, "Whatever else it holds"
(deftest raw-api-resume-offers-the-first-message-not-a-drawer-in-a-text ()
  (start-test--call-with-sessions
   (lambda (root)
     (make-directory emacs-as-harness-session-root t)
     (let ((path (concat emacs-as-harness-session-root "ses_1.org")))
       (write-region
        (concat "#+TITLE: Conversation\n#+PROJECT: " root "\n* Messages\n"
                "** System\n:PROPERTIES:\n:role: system\n:VISIBILITY: folded\n:END:\n"
                "#+begin_example\n:PROPERTIES:\n:role: user\n:content: another text\n:END:\n#+end_example\n"
                "** You\n:PROPERTIES:\n:role: user\n:END:\n#+begin_example\nmine\n#+end_example\n"
                "* Tool calls\n* Approvals\n* Branches\n")
        nil path nil 'silent)
       (set-file-times path (date-to-time "2026-12-24 14:05:00"))
       (assert-equal '("mine (2026-12-24 14:05, ses_1)")
                     (start-test--offered t)
                     "the user's own first message")))))

; UI-181: The words that ask which Conversation to resume, "It completes over those"
; Emacs Lisp HTTP and JSON interfaces, What completing-read gives for a choice with a first name
(deftest raw-api-resume-completes-a-project-s-name ()
  (start-test--call-with-sessions
   (lambda (root)
     (let ((other (concat (file-name-directory (directory-file-name root)) "e-unit/"))
           (left nil))
       (make-directory other)
       (start-test--transcript-at "ses_1" root "24 10:00" '("user" "Why does it fail in e-unit?"))
       (start-test--transcript-at "ses_2" other "23 10:00" '("user" "Inspect the parser"))
       (start-test--transcript-at "ses_3" root "22 10:00" '("user" "Another thing"))
       (cl-letf (((symbol-function 'completing-read)
                  (lambda (_ table &rest _)
                    (let ((all (completion-all-completions
                                "e-unit" table nil 6
                                (completion-metadata "e-unit" table nil))))
                      (when all
                        (setcdr (last all) nil))
                      (setq left (mapcar #'substring-no-properties all)))
                    "")))
         (emacs-as-harness-resume-conversation))
       (assert-equal '("Why does it fail in e-unit? (2026-12-24 10:00, ses_1)"
                       "Inspect the parser (e-unit, 2026-12-23 10:00, ses_2)")
                     left)))))

; UC-109: Resume a conversation, Extension 1f
(deftest raw-api-resume-goes-on-where-the-project-is-gone ()
  (start-test--call-with-sessions
   (lambda (root)
     (let ((gone (concat (file-name-directory (directory-file-name root)) "web/"))
           (bodies nil))
       (start-test--transcript-at "ses_1" gone "24 10:00" '("user" "Look")
                                  '("assistant" "Done"))
       (cl-letf (((symbol-function 'emacs-as-harness--http-request)
                  (lambda (_ path body _ callback &rest _)
                    (when (equal path "/chat/completions")
                      (push (decode-coding-string body 'utf-8) bodies)
                      (run-at-time
                       0 nil callback
                       (if (cdr bodies)
                           "{\"choices\":[{\"message\":{\"role\":\"assistant\",\"content\":\"ok\"}}]}"
                         "{\"choices\":[{\"message\":{\"role\":\"assistant\",\"content\":null,\"tool_calls\":[{\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"list_files\",\"arguments\":\"{}\"}}]}}]}")))
                    #'ignore)))
         (start-test--run-resume nil #'car)
         (assert-equal 'waiting (start-test--status "ses_1"))
         (emacs-as-harness-send-message "ses_1" "Go on")
         (assert-equal 'waiting (start-test--wait-for-status "ses_1" 'waiting))
         (assert-equal '(2 t)
                       (list (length bodies)
                             (and (string-search "Opening directory" (car bodies)) t))))))))

; UI-181: The words that ask which Conversation to resume, "Those of the"
(deftest raw-api-resume-offers-a-project-reached-by-a-symbolic-link ()
  (start-test--call-with-sessions
   (lambda (root)
     (let ((link (concat (file-name-directory (directory-file-name root)) "link"))
           (ours (lambda ()
                   (seq-count (lambda (name)
                                (string-match-p "\\`[^(]*([0-9]" name))
                              (start-test--offered t)))))
       (make-symbolic-link (directory-file-name root) link)
       (start-test--write-transcript "ses_1" (file-name-as-directory link) 1 '("user" "Through"))
       (start-test--write-transcript "ses_2" root 2 '("user" "Direct"))
       (assert-equal 2 (funcall ours)
                     "from the Project itself both are its own")
       (assert-equal 2 (let ((default-directory (file-name-as-directory link)))
                         (funcall ours))
                     "from the link both are its own")))))

; UI-181: The words that ask which Conversation to resume, "not open in the running Emacs"
(deftest raw-api-resume-leaves-a-conversation-opened-while-it-asks ()
  (start-test--call-with-sessions
   (lambda (root)
     (let ((path (start-test--write-transcript "ses_1" root 1 '("user" "hi")))
           (opened nil))
       (start-test--run-resume
        nil (lambda (names)
              (emacs-as-harness--resume path (emacs-as-harness--default-provider))
              (setq opened (cdr (assoc "ses_1" emacs-as-harness--conversations)))
              (car names)))
       (assert-equal (list 1 t)
                     (list (length emacs-as-harness--conversations)
                           (eq opened (cdr (assoc "ses_1" emacs-as-harness--conversations))))
                     "the one opened meanwhile stays, and no other is opened")))))

; UC-109: Resume a conversation, Main success scenario step 2 and Minimal guarantee
; BR-51: Nothing goes to another machine without the user's agreement, Rule
; IO-133: The events an Extension can follow, Each field: type
; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
; DD-25: Conversation status, waiting
(deftest raw-api-resume-opens-the-conversation-as-it-was ()
  (assert-equal t (fboundp 'emacs-as-harness-resume-conversation))
  (let ((request-function (symbol-function 'emacs-as-harness--raw-api-request))
        (emacs-as-harness-provider-endpoint "https://api.example.com/v1")
        (emacs-as-harness-model "test-model"))
    (start-test--call-with-conversation
     #o644
     (lambda (conversation request events)
       (let* ((session-id (emacs-as-harness--conversation-session-id conversation))
              (transcript (emacs-as-harness--conversation-transcript conversation))
              (root (file-name-directory transcript))
              (default-directory root)
              (process-environment (cons (concat "HOME=" root) process-environment))
              (emacs-as-harness--held nil)
              (asked nil)
              (sent 0))
         (funcall (nth 1 request) "Inspection complete" nil)
         (make-directory (concat root ".git"))
         (let ((before (emacs-as-harness-conversation session-id))
               (bytes (start-test--file-string transcript))
               (told (length (funcall events))))
           (setq emacs-as-harness--conversations
                 (list (cons "ses_other" (make-emacs-as-harness--conversation))))
           (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                      request-function)
                     ((symbol-function 'emacs-as-harness--http-request)
                      (lambda (&rest _) (setq sent (1+ sent)) #'ignore))
                     ((symbol-function 'yes-or-no-p)
                      (lambda (prompt) (push prompt asked) t)))
             (start-test--run-resume nil #'car))
           ; UC-109: Resume a conversation, Main success scenario step 2
           (assert-equal before (emacs-as-harness-conversation session-id)
                         "the root, status, and what is shown are as they were")
           (assert-equal 'waiting (plist-get before :status))
           ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
           (assert-equal (list session-id "ses_other") (emacs-as-harness-conversations)
                         "it is the one opened last")
           ; IO-133: The events an Extension can follow, Each field: type
           (assert-equal '((resumed waiting)) (nthcdr told (funcall events))
                         "resumed is the one event")
           ; UC-109: Resume a conversation, Minimal guarantee
           (assert-equal bytes (start-test--file-string transcript)
                         "the transcript has the same bytes")
           ; BR-51: Nothing goes to another machine without the user's agreement, Rule
           (assert-equal '(nil 0) (list asked sent) "nothing is asked or sent")))))))

; UC-109: Resume a conversation, Extension 2b
; UI-156: The reply where the model provider gives no answer, a Conversation resumed as failed
; DD-25: Conversation status, failed
(deftest raw-api-resume-opens-as-failed-where-the-last-message-has-no-answer ()
  (assert-equal t (fboundp 'emacs-as-harness-resume-conversation))
  (start-test--call-with-sessions
   (lambda (root)
     (start-test--write-transcript "ses_1" root 2 '("user" "hi"))
     (let ((path (start-test--write-transcript
                  "ses_2" root 1 '("user" "Set it")
                  (list "assistant" nil
                        (json-parse-string
                         "[{\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"set_variable\",\"arguments\":\"{\\\"target\\\":\\\"fill-column\\\",\\\"value\\\":\\\"80\\\"}\"}}]")))))
       (emacs-as-harness--append-tool-message
        path "c" "{\"type\":\"request\",\"operation\":\"set_variable\",\"arguments\":{\"target\":\"fill-column\",\"value\":\"80\"}}"))
     (start-test--run-resume nil #'car)
     (start-test--run-resume nil #'car)
     (let ((read (lambda (session-id)
                   (let ((conversation (emacs-as-harness-conversation session-id)))
                     (mapcar (lambda (key) (plist-get conversation key))
                             '(:status :shown :asks))))))
       ; UC-109: Resume a conversation, Extension 2b
       ; UI-156: The reply where the model provider gives no answer, a Conversation resumed as failed
       (assert-equal '(failed (("user" . "hi")) nil) (funcall read "ses_1")
                     "a message with no answer: failed, with no reply")
       (assert-equal '(failed (("user" . "Set it") "set_variable fill-column") nil)
                     (funcall read "ses_2")
                     "a change with no answer: failed, with no reply and no question")))))

; BR-83: The default provider answers unless the user chooses another, Example 5
; UC-109: Resume a conversation, Extension 1e
; UI-60: The words that ask which model provider to use
(deftest raw-api-resume-asks-which-provider-with-a-prefix-argument ()
  (assert-equal t (fboundp 'emacs-as-harness-resume-conversation))
  (start-test--call-with-sessions
   (lambda (root)
     (let* ((emacs-as-harness-provider-endpoint "http://127.0.0.1:9/v1")
            (work (list "work" :endpoint "http://127.0.0.1:10/v1" :model "work-model"))
            (emacs-as-harness-providers (list work))
            (run (lambda (prefix)
                   (setq emacs-as-harness--conversations nil)
                   (let ((asked (mapcar #'car
                                        (cadr (start-test--run-resume
                                               prefix
                                               (lambda (names)
                                                 (if (member "work" names)
                                                     "work"
                                                   (car names))))))))
                     (list asked
                           (emacs-as-harness--conversation-provider
                            (cdar emacs-as-harness--conversations)))))))
       (start-test--write-transcript "ses_1" root 1 '("user" "hi") '("assistant" "Hello"))
       ; BR-83: The default provider answers unless the user chooses another, Example 5
       (assert-equal (list '("Resume which Conversation? ")
                           '(nil :endpoint "http://127.0.0.1:9/v1" :model "test-model"))
                     (funcall run nil)
                     "the default provider, without a question")
       ; UC-109: Resume a conversation, Extension 1e
       (assert-equal (list '("Resume which Conversation? " "Model provider: ") work)
                     (funcall run '(4))
                     "with a prefix argument, the one chosen")))))

; UI-138: The question before another provider answers a resumed Conversation, its words and case 1
; BR-83: The default provider answers unless the user chooses another, Rule and Examples 5, 7, and 8
; UC-109: Resume a conversation, Extension 2d
(deftest raw-api-resume-asks-before-another-machine-answers ()
  (start-test--call-with-sessions
   (lambda (root)
     (let* ((far "https://api.example.com/v1")
            (answered '(("user" "hi") ("assistant" "Hello")))
            (requested (list '("user" "hi")
                             (list "assistant" nil
                                   (json-parse-string
                                    "[{\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"now\",\"arguments\":\"{}\"}}]"))))
            (another "local answered this Conversation before. Let api.example.com answer it now? ")
            (unknown "It is not known who answered this Conversation before. Let api.example.com answer it now? ")
            (rows
             `(("the same name" ,far "m" nil "api.example.com" ,answered nil t)
               ("another, yes" ,far "m" nil "local" ,answered nil t)
               ("another, no" ,far "m" nil "local" ,answered nil nil)
               ("another, C-g" ,far "m" nil "local" ,answered nil quit)
               ("none named" ,far "m" nil nil ,answered nil nil)
               ("another, a request for Tools only" ,far "m" nil "local" ,requested nil nil)
               ("none named, no message from a model" ,far "m" nil nil (("user" "hi")) nil nil)
               ("this machine" "http://127.0.0.1:9/v1" "m" nil "local" ,answered nil nil)
               ("chosen with C-u" ,far "m" nil "local" ,answered (4) nil)
               ("no model set, and chosen" "http://127.0.0.1:9/v1" nil
                (("work" :endpoint ,far :model "m")) "local" ,answered nil nil)))
            (number 0))
       ; UI-138: The question before another provider answers a resumed Conversation, its words and case 1
       ; BR-83: The default provider answers unless the user chooses another, Rule and Examples 5, 7, and 8
       ; UC-109: Resume a conversation, Extension 2d
       (assert-equal
        `(("the same name" nil t t)
          ("another, yes" ((,another nil)) t t)
          ("another, no" ((,another nil)) nil t)
          ("another, C-g" ((,another nil)) nil t)
          ("none named" ((,unknown nil)) nil t)
          ("another, a request for Tools only" ((,another nil)) nil t)
          ("none named, no message from a model" nil t t)
          ("this machine" nil t t)
          ("chosen with C-u" nil t t)
          ("no model set, and chosen" nil t t))
        (mapcar
         (pcase-lambda (`(,name ,endpoint ,model ,providers ,read ,messages ,prefix ,answer))
           (let* ((id (format "ses_%d" (cl-incf number)))
                  (emacs-as-harness-session-root
                   (concat emacs-as-harness-session-root id "/"))
                  (path (apply #'start-test--write-transcript id root 1 messages))
                  (emacs-as-harness-provider-endpoint endpoint)
                  (emacs-as-harness-model model)
                  (emacs-as-harness-providers providers)
                  (emacs-as-harness--conversations nil)
                  (asked nil))
             (when read
               (start-test--spoil path "#+STARTUP"
                                  (format "#+PROVIDER: %s\n#+STARTUP" read)))
             (let ((bytes (start-test--file-string path)))
               (cl-letf (((symbol-function 'yes-or-no-p)
                          (lambda (prompt)
                            (push (list prompt use-dialog-box) asked)
                            (if (eq answer 'quit) (signal 'quit nil) answer))))
                 (condition-case nil
                     (start-test--run-resume prefix #'car)
                   (quit nil)))
               (list name asked (and (assoc id emacs-as-harness--conversations) t)
                     (equal bytes (start-test--file-string path))))))
         rows)
        "asked only where another on another machine would answer unchosen, and opened only on a yes")
       ; UC-109: Resume a conversation, Extensions 1a and 2d
       (assert-equal
        `(((,another) nil) ((,another) nil))
        (let ((home (file-name-directory (directory-file-name root))))
          (mapcar
           (lambda (from)
             (let ((default-directory from)
                   (emacs-as-harness-session-root
                    (concat emacs-as-harness-session-root
                            (file-name-nondirectory (directory-file-name from))
                            "-asked/"))
                   (emacs-as-harness-provider-endpoint far)
                   (emacs-as-harness-model "m")
                   (emacs-as-harness--conversations nil)
                   (asked nil))
               (make-directory (concat home "other/.git") t)
               (start-test--spoil
                (apply #'start-test--write-transcript "ses_1" root 1 answered)
                "#+STARTUP" "#+PROVIDER: local\n#+STARTUP")
               (cl-letf (((symbol-function 'yes-or-no-p)
                          (lambda (prompt) (push prompt asked) nil)))
                 (start-test--run-resume nil #'car))
               (list asked emacs-as-harness--conversations)))
           (list (concat home "other/") home)))
        "asked too from another Project and from none, and not opened on a no")))))

; IO-147: Canonical Org transcript encoding, Each section: PROVIDER
; DD-18: Model provider, name
(deftest raw-api-transcript-names-the-provider-that-responded-last ()
  (start-test--call-with-sessions
   (lambda (_)
     (let* ((path (emacs-as-harness--write-canonical-transcript "ses_1" "/p/"))
            (by (lambda (name endpoint)
                  (make-emacs-as-harness--conversation
                   :transcript path
                   :provider (list name :endpoint endpoint :model "m"))))
            (one (funcall by "one" "https://one.example.com/v1"))
            (two (funcall by nil "https://api.example.com:8443/v1"))
            (blank (funcall by " " "https://one.example.com/v1"))
            (broken (funcall by "a\nb" "https://one.example.com/v1"))
            (header (lambda ()
                      (car (split-string (start-test--file-string path) "\\* Messages\n"))))
            (named (lambda (name)
                     (concat "# -*- mode: org; coding: utf-8 -*-\n#+TITLE: Conversation\n#+PROJECT: /p/\n#+PROVIDER: " name
                             "\n#+STARTUP: showall\n"))))
       (emacs-as-harness--write one '((role . "assistant") (content . "a")))
       (emacs-as-harness--write two '((role . "user") (content . "more")))
       ; IO-147: Canonical Org transcript encoding, Each section: PROVIDER
       (assert-equal (funcall named "one") (funcall header)
                     "the one that answered, and a message of the user's changes it not")
       (emacs-as-harness--write
        two `((role . "assistant") (content)
              (tool_calls . ,(json-parse-string
                              "[{\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"now\",\"arguments\":\"{}\"}}]"))))
       ; IO-147: Canonical Org transcript encoding, Each section: PROVIDER
       ; DD-18: Model provider, name
       (assert-equal (list (funcall named "api.example.com") "api.example.com" "api.example.com")
                     (list (funcall header)
                           (plist-get (emacs-as-harness--read-transcript path) :provider)
                           (emacs-as-harness--conversation-last-provider two))
                     "the one that requested Tools last, once, under PROJECT, and read back")
       (dolist (conversation (list blank broken))
         (emacs-as-harness--write one '((role . "assistant") (content . "a")))
         ; IO-147: Canonical Org transcript encoding, Each section: PROVIDER
         (assert-equal (list t "# -*- mode: org; coding: utf-8 -*-\n#+TITLE: Conversation\n#+PROJECT: /p/\n#+STARTUP: showall\n" nil)
                       (list (and (emacs-as-harness--write
                                   conversation '((role . "assistant") (content . "b")))
                                  t)
                             (funcall header)
                             (emacs-as-harness--conversation-last-provider conversation))
                       "a name that no line can hold leaves none"))))))

; UC-109: Resume a conversation, Extensions 1a to 1d and 2a
; UI-175: The reply where no model is set, case 1
; UI-62: The reply where the list of providers has a bad entry
; UI-181: The words that ask which Conversation to resume, case 1
; UI-79: The reply where a transcript cannot be read, its words and case 1
(deftest raw-api-resume-tells-why-it-resumes-nothing ()
  (assert-equal t (fboundp 'emacs-as-harness-resume-conversation))
  (start-test--call-with-sessions
   (lambda (root)
     (let ((run (lambda ()
                  (let ((given (car (start-test--run-resume nil #'car))))
                    (list given (length emacs-as-harness--conversations)))))
           (outside (file-name-directory (directory-file-name root))))
       ; UI-175: The reply where no model is set, case 1
       (assert-equal '("Set emacs-as-harness-model before resuming a Conversation." 0)
                     (let ((emacs-as-harness-model nil)) (funcall run)))
       ; UI-62: The reply where the list of providers has a bad entry
       (assert-equal '("Fix work in emacs-as-harness-providers: it has no model." 0)
                     (let ((emacs-as-harness-providers
                            '(("work" :endpoint "http://127.0.0.1:10/v1"))))
                       (funcall run)))
       ; UI-181: The words that ask which Conversation to resume, case 1
       (assert-equal '("No Conversation to resume." 0) (funcall run))
       ; UC-109: Resume a conversation, Extensions 1a and 1d
       (assert-equal '("No Conversation to resume." 0)
                     (let ((default-directory outside)) (funcall run)))
       (let ((path (start-test--write-transcript "ses_1" root 1 '("user" "hi")
                                                 '("assistant" "Hello"))))
         (start-test--spoil path ":role: assistant\n" ":role: assistant\nnote\n")
         ; UI-79: The reply where a transcript cannot be read, its words
         (assert-equal '("Cannot read ses_1.org, line 16." 0) (funcall run))
         (start-test--spoil path "* Branches\n" "")
         (start-test--spoil path "note\n" "")
         ; UI-79: The reply where a transcript cannot be read, case 1
         (assert-equal '("Cannot read ses_1.org." 0) (funcall run)))))))

(defun start-test--approve (session-id)
  "Approve the change the Conversation of SESSION-ID comes to ask about"
  (start-test--wait-for-status session-id 'asking)
  (emacs-as-harness-answer-change session-id (start-test--asks session-id) t))

(defun start-test--undo (session-id id)
  "What undoing ID gives, what is said, and the events it tells of"
  (let* ((said nil)
         (events nil)
         (emacs-as-harness-event-functions
          (list (lambda (event) (push (plist-get event :type) events))))
         (given (cl-letf (((symbol-function 'emacs-as-harness--say)
                           (lambda (text) (push text said))))
                  (emacs-as-harness-undo session-id id))))
    (list given (nreverse said) (nreverse events))))

(defun start-test--lines-of-changes (session-id)
  "The ID and line of each change shown of the Conversation of SESSION-ID"
  (cl-loop for item in (plist-get (emacs-as-harness-conversation session-id) :shown)
           when (eq (car-safe item) :change)
           collect (list (plist-get item :change) (plist-get item :line))))

(defun start-test--change-line (before after &optional end)
  "The line of the change of `eah-test-asked'"
  (format "set_variable eah-test-asked in every Buffer without its own value: %s → %s%s"
          before after (or end "")))

(defun start-test--marks (symbol)
  "What Customize records of SYMBOL"
  (copy-tree
   (list (get symbol 'theme-value)
         (get symbol 'customized-value)
         (seq-filter (lambda (entry) (eq (nth 1 entry) symbol))
                     (get 'user 'theme-settings)))))

(defun start-test--changes (target &rest calls)
  "Responses that ask to set TARGET for each of CALLS, an id and a value"
  (append (mapcar (lambda (call)
                    (start-test--response
                     nil (start-test--set-call (car call) target (cadr call))))
                  calls)
          (list (start-test--response "Done"))))

; BR-30: Undoing a change keeps what was changed after it, Rule and Examples 1 and 2
; UI-84: The reply once a change is undone, or not, its words and case 1
; IO-153: What an Extension can do with a Conversation, Each field: undone, changed, and no-change
; IO-133: The events an Extension can follow, Each field: type, undone
(deftest raw-api-start-undoes-two-changes-from-the-last-to-the-first ()
  (start-test--ask
   (start-test--changes "eah-test-asked" '("call_1" "80") '("call_2" "100"))
   (lambda (session-id root _)
     (let ((marks (start-test--marks 'eah-test-asked))
           (transcript (concat root session-id ".org")))
       (start-test--approve session-id)
       (start-test--approve session-id)
       (start-test--wait-for-status session-id 'waiting)
       (let ((written (start-test--file-string transcript)))
         (assert-equal '(changed ("Not undone: eah-test-asked is now 100.") nil)
                       (start-test--undo session-id "call_1")
                       "the first cannot be undone while the second stands")
         (assert-equal 100 eah-test-asked "the value stays")
         (assert-equal '(undone ("Undone: eah-test-asked is 80 again.") (undone))
                       (start-test--undo session-id "call_2")
                       "the second is undone")
         (assert-equal 80 eah-test-asked "as before the second")
         (assert-equal '(undone ("Undone: eah-test-asked is 70 again.") (undone))
                       (start-test--undo session-id "call_1")
                       "then the first is")
         (assert-equal 70 eah-test-asked "as before the first")
         (assert-equal marks (start-test--marks 'eah-test-asked)
                       "Customize records what it did before both")
         ; UI-173: The view of one Conversation, case 3
         (assert-equal (list (list "call_1" (start-test--change-line "70" "80" ", undone"))
                             (list "call_2" (start-test--change-line "80" "100" ", undone")))
                       (start-test--lines-of-changes session-id)
                       "each line says it is undone")
         (assert-equal '(no-change nil nil) (start-test--undo session-id "call_1")
                       "no change is undone twice")
         (assert-equal '(no-change nil nil) (start-test--undo session-id "call_9")
                       "an id of no change")
         (assert-equal '(no-change nil nil) (start-test--undo "ses_none" "call_1")
                       "a Conversation that is not open")
         (assert-equal (list 'waiting written)
                       (list (start-test--status session-id)
                             (start-test--file-string transcript))
                       "the status and the transcript stay"))))))

(defvar eah-test-in-step 2)

(defcustom eah-test-paired 1
  "An option of the tests' own, whose setter keeps a second variable in step."
  :type 'integer
  :set (lambda (symbol value)
         (setq eah-test-in-step (* 2 value))
         (set-default-toplevel-value symbol value))
  :group 'emacs)

(defcustom eah-test-unset 1
  "An option of the tests' own, for a test to leave without a value."
  :type 'integer
  :group 'emacs)

; UC-64: Let a model change the running Emacs, Extension 3b
; UI-84: The reply once a change is undone, or not, its words and case 3
(deftest raw-api-start-undoes-by-the-options-setter-and-to-no-value ()
  (let ((marks (copy-tree (get 'user 'theme-settings)))
        (plist (copy-tree (symbol-plist 'eah-test-paired))))
    (unwind-protect
        (progn
          (makunbound 'eah-test-unset)
          (start-test--ask
           (list (start-test--response
                  nil (start-test--set-call "call_1" "eah-test-paired" "5"))
                 (start-test--response
                  nil (start-test--set-call "call_2" "eah-test-unset" "7"))
                 (start-test--response "Done"))
           (lambda (session-id _ _)
             (start-test--approve session-id)
             (start-test--approve session-id)
             (start-test--wait-for-status session-id 'waiting)
             (assert-equal '(5 10 7) (list eah-test-paired eah-test-in-step eah-test-unset)
                           "both changes are made")
             (start-test--undo session-id "call_1")
             (assert-equal '(1 2) (list eah-test-paired eah-test-in-step)
                           "the option's setter has both as before")
             (assert-equal '(undone ("Undone: eah-test-unset has no value again.") (undone))
                           (start-test--undo session-id "call_2")
                           "the reply says so")
             (assert-equal nil (default-boundp 'eah-test-unset) "it has no value"))))
      (set-default 'eah-test-paired 1)
      (setplist 'eah-test-paired plist)
      (setq eah-test-in-step 2)
      (set-default 'eah-test-unset 1)
      (put 'user 'theme-settings marks))))

; BR-30: Undoing a change keeps what was changed after it, Rule
(deftest raw-api-start-undoes-a-change-to-an-option-saved-since ()
  (start-test--ask
   (start-test--change-responses)
   (lambda (session-id root _)
     (start-test--approve session-id)
     (start-test--wait-for-status session-id 'waiting)
     (let ((custom-file (concat root "custom.el")))
       (unwind-protect
           (customize-save-variable 'eah-test-asked 80)
         (when-let* ((visiting (find-buffer-visiting custom-file)))
           (kill-buffer visiting))))
     (assert-equal 'undone (car (start-test--undo session-id "call_1")))
     (assert-equal '(70 (80) (70) ((user 70)))
                   (list eah-test-asked
                         (get 'eah-test-asked 'saved-value)
                         (get 'eah-test-asked 'customized-value)
                         (get 'eah-test-asked 'theme-value))
                   "it is set back, what is saved stays, and Customize records the undoing"))))

; IO-153: What an Extension can do with a Conversation, Each field: failed
; UI-84: The reply once a change is undone, or not, case 4
(deftest raw-api-start-keeps-a-change-whose-undoing-fails ()
  (start-test--ask
   (start-test--change-responses)
   (lambda (session-id _ _)
     (start-test--approve session-id)
     (start-test--wait-for-status session-id 'waiting)
     (let ((marks (start-test--marks 'eah-test-asked)))
       (let ((start-test--set-fails t))
         (assert-equal
          '(failed ("Not undone: eah-test-asked: This option cannot be set now") nil)
          (start-test--undo session-id "call_1")
          "the reply gives the error"))
       (assert-equal (list 80 marks)
                     (list eah-test-asked (start-test--marks 'eah-test-asked))
                     "the value and the marks stay")
       (assert-equal (list (list "call_1" (start-test--change-line "70" "80")))
                     (start-test--lines-of-changes session-id)
                     "the line stays")
       (assert-equal '(undone 70)
                     (list (car (start-test--undo session-id "call_1")) eah-test-asked)
                     "a second try undoes it")))))

; IO-153: What an Extension can do with a Conversation, Each field: tool-call-id
(deftest raw-api-start-gives-each-change-under-one-id-its-own ()
  (start-test--ask
   (start-test--changes "eah-test-asked" '("call_1" "80") '("call_1" "90"))
   (lambda (session-id root _)
     (start-test--approve session-id)
     (start-test--approve session-id)
     (start-test--wait-for-status session-id 'waiting)
     (assert-equal '("call_1" "call_1#2")
                   (mapcar #'car (start-test--lines-of-changes session-id))
                   "the second is numbered")
     ; IO-153: What an Extension can do with a Conversation, Each field: tool-call-id
     (assert-equal (concat (start-test--entry "call_1" "eah-test-asked" "80" "approved" "70" "80")
                           (start-test--entry "call_1" "eah-test-asked" "90" "approved" "80" "90"))
                   (start-test--approvals root session-id)
                   "the transcript has the id as the provider gave it")
     (assert-equal 'undone (car (start-test--undo session-id "call_1#2")))
     (assert-equal (list 80 (list (list "call_1" (start-test--change-line "70" "80"))
                                  (list "call_1#2"
                                        (start-test--change-line "80" "90" ", undone"))))
                   (list eah-test-asked (start-test--lines-of-changes session-id))
                   "the first stands"))))

(defun start-test--lists ()
  "The head of each request for the list of models, in order."
  (cl-loop for (_ head) in (doubles-sent)
           when (string-prefix-p "GET " head)
           collect head))

(defun start-test--wait-for-lists ()
  "Wait until no list of models is under way."
  (start-test--wait-until
   (lambda () (not (rassq 'asked emacs-as-harness--context-lengths)))
   5 "the list of models")
  (start-test--wait))

(defun start-test--call-with-list (models responses function)
  "Call FUNCTION, the default provider a double that gives RESPONSES in turn, and
MODELS where it is asked for its models, with a made-up key. FUNCTION gets a root
for Conversations, what is told in the echo area so far, the events so far, and
the key."
  (let* ((root (file-name-as-directory (make-temp-file "start-list-" t)))
         (key (concat "sk-made-" "up"))
         (told nil)
         (events nil)
         (emacs-as-harness-session-root root)
         (emacs-as-harness-event-functions
          (list (lambda (event) (push (copy-sequence event) events)))))
    (unwind-protect
        (let ((doubles-models models))
          (doubles-with-provider responses
            (unwind-protect
                (cl-letf (((symbol-function 'read-string)
                           (lambda (&rest _) "Inspect this project"))
                          ((symbol-function 'message)
                           (lambda (format &rest arguments)
                             (when format
                               (push (apply #'format-message format arguments) told)))))
                  (start-test--call-with-listed-provider
                   (lambda () key)
                   (lambda ()
                     (funcall function root (lambda () told) (lambda () events) key))))
              (mapc #'emacs-as-harness--stop
                    (mapcar #'cdr emacs-as-harness--conversations)))))
      (delete-directory root t))))

(defun start-test--answers (session-id)
  "The model's answers in the Conversation of SESSION-ID."
  (seq-keep (lambda (item)
              (and (equal (car-safe item) "assistant") (cdr item)))
            (plist-get (emacs-as-harness-conversation session-id) :shown)))

; IO-118: OpenAI-style raw API list of models, Format, Each field: context_length, and the paragraph on when it is sent
; BR-99: A provider's key goes to that provider alone, Rule
; UI-156: The reply where the model provider gives no answer
(deftest raw-api-context-length-comes-only-from-a-good-list ()
  (let* ((entry (lambda (length)
                  (format "{\"id\":\"test-model\",\"context_length\":%s}" length)))
         (list-of (lambda (&rest entries)
                    (format "{\"object\":\"list\",\"data\":[%s]}"
                            (string-join entries ",")))))
    (dolist (row
             (list
              (list "a good list" (funcall list-of (funcall entry 524288)) 524288 1)
              (list "no context_length" (funcall list-of "{\"id\":\"test-model\"}") nil 1)
              (list "a string" (funcall list-of (funcall entry "\"8\"")) nil 1)
              (list "0" (funcall list-of (funcall entry 0)) nil 1)
              (list "below 0" (funcall list-of (funcall entry -3)) nil 1)
              (list "a fraction" (funcall list-of (funcall entry 5.7)) nil 1)
              (list "null" (funcall list-of (funcall entry "null")) nil 1)
              (list "another model's entry alone"
                    (funcall list-of "{\"id\":\"other\",\"context_length\":8}") nil 1)
              (list "entries that are no objects"
                    (funcall list-of "1" "\"test-model\"" "null" (funcall entry 8)) 8 1)
              (list "no JSON" "<html>" nil 1)
              ; IO-118: OpenAI-style raw API list of models, the paragraph on when it is sent:
              ; a status other than 2xx is asked again
              (list "401 that repeats the key"
                    (start-test--status-response
                     "401 Unauthorized"
                     "{\"error\":{\"message\":\"sk-made-up is wrong\"}}")
                    nil 2)
              (list "500" (start-test--status-response "500 Internal Server Error" "") nil 2)
              (list "a redirect"
                    (start-test--status-response
                     "302 Found" doubles-models "Location: http://127.0.0.1:2/v1/models")
                    nil 2)
              (list "no HTTP" '("hello\r\n\r\n") nil 2)
              (list "closed without a word" () nil 2)
              (list "later than the time limit"
                    (cons 2 (start-test--status-response "200 OK" doubles-models))
                    nil 2)))
      (pcase-let ((`(,name ,models ,total ,gets) row)
                  (emacs-as-harness-provider-seconds 1))
        (start-test--call-with-list
         models (list (start-test--response "one") (start-test--response "two"))
         (lambda (_ told events key)
           (let ((session-id (emacs-as-harness--start-conversation
                              emacs-as-harness-session-root)))
             (start-test--wait-for-status session-id 'waiting)
             (start-test--wait-for-lists)
             (emacs-as-harness-send-message session-id "Again")
             (start-test--wait-for-status session-id 'waiting)
             (start-test--wait-for-lists)
             ; IO-118: OpenAI-style raw API list of models, Each field: context_length
             (assert-equal
              (list '("one" "two") total gets)
              (list (start-test--answers session-id)
                    (plist-get (emacs-as-harness-conversation session-id)
                               :context-total)
                    (length (start-test--lists)))
              name)
             ; IO-118: OpenAI-style raw API list of models, "where it fails the user is told nothing"
             (assert-equal nil (seq-remove (lambda (line)
                                             (string-prefix-p "Answered: " line))
                                           (funcall told))
                           (concat name ": nothing but the answers is said"))
             ; BR-99: A provider's key goes to that provider alone, Rule
             (assert-equal
              (list (concat "Bearer " key) nil)
              (list (and (string-match "\r\nAuthorization: \\(.*\\)\r\n"
                                       (car (start-test--lists)))
                         (match-string 1 (car (start-test--lists))))
                    (string-search
                     key
                     (concat (prin1-to-string (funcall events))
                             (prin1-to-string (emacs-as-harness-conversation session-id))
                             (start-test--file-string
                              (plist-get (emacs-as-harness-conversation session-id)
                                         :transcript)))))
              (concat name ": the key goes to its provider alone")))))))))

; BR-99: A provider's key goes to that provider alone, Rule and Example 5
(deftest raw-api-a-key-in-the-models-answer-stays-as-it-came ()
  (let ((said (concat "Your key is sk-made-" "up.")))
    (start-test--call-with-list
     doubles-models (list (start-test--response said) (start-test--response "two"))
     (lambda (&rest _)
       (let ((session-id (emacs-as-harness--start-conversation
                          emacs-as-harness-session-root)))
         (start-test--wait-for-status session-id 'waiting)
         (start-test--wait-for-lists)
         (emacs-as-harness-send-message session-id "Again")
         (start-test--wait-for-status session-id 'waiting)
         (assert-equal
          (list (list said "two") t said)
          (list (start-test--answers session-id)
                (and (string-search
                      said (start-test--file-string
                            (plist-get (emacs-as-harness-conversation session-id)
                                       :transcript)))
                     t)
                (seq-some (lambda (message)
                            (and (equal (gethash "role" message) "assistant")
                                 (gethash "content" message)))
                          (gethash "messages"
                                   (json-parse-string
                                    (nth 1 (doubles-requests))))))
          "in the view, in the transcript, and in the next request"))))))

; DD-27: Provider time limit defcustom, "a model provider's response to one request"
; IO-118: OpenAI-style raw API list of models, Each field: context_length
(deftest raw-api-a-list-that-keeps-coming-is-read-past-the-time-limit ()
  (let ((body "{\"data\":[{\"id\":\"test-model\",\"context_length\":8}]}")
        (emacs-as-harness-provider-seconds 1))
    (start-test--call-with-list
     (mapcan (lambda (text) (list text 0.3))
             (append (list (format "HTTP/1.1 200 OK\r\nContent-Length: %d\r\n\r\n"
                                   (length body)))
                     (seq-map #'string (seq-take (string-to-list body) 6))
                     (list (substring body 6))))
     (list (start-test--response "one"))
     (lambda (root &rest _)
       (let ((session-id (emacs-as-harness--start-conversation root)))
         (start-test--wait-for-lists)
         (assert-equal 8 (plist-get (emacs-as-harness-conversation session-id)
                                    :context-total)))))))

; IO-118: OpenAI-style raw API list of models, "the message does not wait for it"
; BR-99: A provider's key goes to that provider alone, Rule and Example 3
; UC-110: Get the model's answer in a Conversation, Main success scenario step 1 and Extension 1b
(deftest raw-api-nothing-waits-for-the-list-of-models ()
  (start-test--call-with-list
   (cons 1.5 (start-test--status-response "200 OK" doubles-models))
   (list (start-test--response "one"))
   (lambda (root _ _ key)
     (let ((began (float-time))
           (stopped (emacs-as-harness--start-conversation root)))
       (emacs-as-harness-stop-conversation stopped)
       (let ((answered (emacs-as-harness--start-conversation root))
             (other (cl-letf (((symbol-function 'emacs-as-harness--default-provider)
                               (lambda ()
                                 (list "work"
                                       :endpoint emacs-as-harness-provider-endpoint
                                       :model "other-model"
                                       :key-function 'start-test--key-function))))
                      (emacs-as-harness--start-conversation root))))
         (start-test--wait-for-status answered 'waiting)
         (start-test--wait-for-status other 'waiting)
         ; IO-118: OpenAI-style raw API list of models, "the message does not wait for it"
         (assert-equal
          '(("one") t t)
          (list (start-test--answers answered)
                (and (rassq 'asked emacs-as-harness--context-lengths) t)
                (< (- (float-time) began) 1.4))
          "the answer comes, and a stop returns, while the list is held")
         ; BR-99: A provider's key goes to that provider alone, Example 3
         (dolist (symbol '(timer-list emacs-as-harness--requests
                                      emacs-as-harness--context-lengths))
           (assert-equal nil (string-search key (or (start-test--described symbol) ""))
                         (format "%s gives no key" symbol)))
         (start-test--wait-for-lists)
         ; IO-118: OpenAI-style raw API list of models, the paragraph on when it is sent
         (assert-equal
          '(2 524288 nil)
          (list (length (start-test--lists))
                (plist-get (emacs-as-harness-conversation stopped) :context-total)
                (plist-get (emacs-as-harness-conversation other) :context-total))
          "one list for each model, taken also where its Conversation was stopped"))))))

(defun start-test--context (session-id)
  "What the Conversation of SESSION-ID takes up, and what its model holds."
  (let ((conversation (emacs-as-harness-conversation session-id)))
    (list (plist-get conversation :context-used)
          (plist-get conversation :context-total))))

(defun start-test--usage (tokens content &rest calls)
  "As `start-test--response', with total_tokens TOKENS."
  (concat (substring (apply #'start-test--response content calls) 0 -1)
          (format ",\"usage\":{\"total_tokens\":%s}}" tokens)))

; IO-153: What an Extension can do with a Conversation, Each field: context-used and context-total
; IO-146: OpenAI-style raw API interaction messages, Each field: usage
(deftest raw-api-conversation-gives-how-much-of-the-context-it-takes-up ()
  (let ((emacs-as-harness--tools nil)
        (emacs-as-harness-enabled-tools '("now")))
    (emacs-as-harness-define-tool "now"
      :description "d" :effect 'reads
      :function (lambda (_ _ give) (funcall give '(result "at once"))))
    (start-test--call-with-list
     doubles-models
     (list (start-test--usage 100 nil '("call_1" "now"))
           (start-test--usage 200 "one")
           (start-test--response "two")
           (start-test--usage 300 "three")
           (start-test--usage "\"9\"" "four")
           (start-test--usage 400 "five"))
     (lambda (root &rest _)
       (let ((session-id (emacs-as-harness--start-conversation root))
             (send (lambda (session-id)
                     (emacs-as-harness-send-message session-id "Go on")
                     (start-test--wait-for-status session-id 'waiting)
                     (start-test--context session-id))))
         (start-test--wait-for-status session-id 'waiting)
         (start-test--wait-for-lists)
         ; IO-153: What an Extension can do with a Conversation, Each field: context-used
         (assert-equal '((200 524288) 1)
                       (list (start-test--context session-id)
                             (length (start-test--lists)))
                       "that of the last response, and one list for two requests")
         ; IO-146: OpenAI-style raw API interaction messages, Each field: usage
         (assert-equal '(nil 524288) (funcall send session-id)
                       "a response without it leaves none known")
         (assert-equal '(300 524288) (funcall send session-id) "the next")
         (emacs-as-harness-send-message session-id "Go on")
         (emacs-as-harness-stop-conversation session-id)
         ; IO-153: What an Extension can do with a Conversation, Each field: context-used
         (assert-equal '(300 524288) (start-test--context session-id)
                       "a stop leaves what was known")
         (start-test--wait)
         (assert-equal '(nil 524288) (funcall send session-id)
                       "a count that is no number is not known")
         (assert-equal '(400 524288) (funcall send session-id) "and known again")
         (let ((transcript (plist-get (emacs-as-harness-conversation session-id)
                                      :transcript)))
           (setq emacs-as-harness--conversations nil)
           (emacs-as-harness--resume transcript (emacs-as-harness--default-provider))
           ; IO-153: What an Extension can do with a Conversation, Each field: context-used
           (assert-equal '(nil 524288) (start-test--context session-id)
                         "a resumed one has its total at once")
           (let ((fork (start-test--fork session-id)))
             ; IO-153: What an Extension can do with a Conversation, Each field: context-total
             (assert-equal '(nil 524288) (start-test--context fork) "and a fork"))
           (setq emacs-as-harness--conversations nil)
           (emacs-as-harness--resume
            transcript (list nil :endpoint "http://127.0.0.1:9/v1" :model "test-model"))
           ; IO-153: What an Extension can do with a Conversation, Each field: context-total
           (assert-equal '(nil nil) (start-test--context session-id)
                         "with another provider it is that one's")))))))

(defun start-test--fork (session-id)
  "Fork the Conversation of SESSION-ID at its last answer; give the fork's."
  (require 'emacs-as-harness-fork)
  (emacs-as-harness-fork--at session-id nil)
  (caar emacs-as-harness--conversations))

; IO-118: OpenAI-style raw API list of models, "again with a later message only where no response came"
(deftest raw-api-asks-for-no-list-after-a-tool ()
  (let ((emacs-as-harness--tools nil)
        (emacs-as-harness-enabled-tools '("now")))
    (emacs-as-harness-define-tool "now"
      :description "d" :effect 'reads
      :function (lambda (_ _ give) (run-at-time 0.3 nil give '(result "later"))))
    (start-test--call-with-list
     ()
     (list (start-test--response nil '("call_1" "now"))
           (start-test--response "one"))
     (lambda (root &rest _)
       (let ((session-id (emacs-as-harness--start-conversation root)))
         (start-test--wait-for-status session-id 'waiting)
         (start-test--wait-for-lists)
         ; IO-118: OpenAI-style raw API list of models, the paragraph on when it is sent
         (assert-equal '(("one") 1)
                       (list (start-test--answers session-id)
                             (length (start-test--lists)))
                       "one list for the message, though no response came"))))))

; UI-156: The reply where the model provider gives no answer
; IO-118: OpenAI-style raw API list of models, "where it fails the user is told nothing"
(deftest raw-api-a-fault-in-taking-the-list-fails-no-conversation ()
  (start-test--call-with-list
   doubles-models (list (start-test--response "one"))
   (lambda (root _ events _)
     (cl-letf (((symbol-function 'emacs-as-harness--context-length)
                (lambda (&rest _) (error "Injected"))))
       (let ((session-id (emacs-as-harness--start-conversation root)))
         (start-test--wait-for-status session-id 'waiting)
         (start-test--wait-for-lists)
         (start-test--wait)
         ; UI-156: The reply where the model provider gives no answer
         (assert-equal '(("one") waiting nil)
                       (list (start-test--answers session-id)
                             (start-test--status session-id)
                             (seq-find (lambda (event) (eq (plist-get event :type) 'failed))
                                       (funcall events)))
                       "the Conversation is not failed by it"))))))

(defun start-test--timers-writing (response models seconds &optional then)
  "What Emacs writes of the timers and of the requests under way, each time a
timer is set and SECONDS after, in a Conversation whose provider, a double, has a
made-up key, and gives RESPONSE, and MODELS where asked for its list.  THEN is
called with the Conversation before it is stopped."
  (let* ((root (file-name-as-directory (make-temp-file "start-written-" t)))
         (emacs-as-harness-session-root root)
         (emacs-as-harness-event-functions nil)
         (written nil)
         (write (lambda (&rest _)
                  (let ((print-circle t))
                    (push (prin1-to-string (list timer-list emacs-as-harness--requests))
                          written)))))
    (unwind-protect
        (let ((doubles-models models))
          (doubles-with-provider (list response)
            (cl-letf (((symbol-function 'read-string)
                       (lambda (&rest _) "Inspect this project")))
              (unwind-protect
                  (progn
                    (advice-add 'timer-activate :after write)
                    (start-test--call-with-listed-provider
                     (lambda () (concat "sk-made-" "up"))
                     (lambda ()
                       (start-test--messages
                        (lambda ()
                          (emacs-as-harness--start-conversation root)
                          (doubles-advance seconds)
                          (funcall write)
                          (when then
                            (funcall then (cdar emacs-as-harness--conversations)))
                          (emacs-as-harness--stop
                           (cdar emacs-as-harness--conversations)))))))
                (advice-remove 'timer-activate write)
                (mapc #'funcall emacs-as-harness--requests)))))
      (delete-directory root t))
    written))

; BR-99: A provider's key goes to that provider alone, Rule and Examples 2 and 3
; BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule
; HTTP clients for Emacs, Where a key shows that is put into a request as it is sent
(deftest raw-api-start-writes-no-key-a-provider-repeats-with-its-timers ()
  (let* ((body "{\"error\":{\"message\":\"Incorrect API key: sk-made-up\"}}")
         (head "HTTP/1.1 401 Unauthorized\r\nContent-Length: %d\r\n\r\n"))
    (pcase-dolist (`(,name ,length ,hold)
                   (list (list "still coming" 500 5)
                         (list "all come" (length body) 0)))
      (let* ((response (concat (format head length) body))
             (written (start-test--timers-writing
                       (list response hold)
                       (list response hold)
                       1)))
        ; Writing tests here: what is looked at holds the requests it is to
        (assert-equal '(t t)
                      (mapcar (lambda (request)
                                (and (seq-find (lambda (text)
                                                 (string-search request text))
                                               written)
                                     t))
                              '("POST /v1/chat/completions" "GET /v1/models"))
                      (concat name ": both requests under way were written"))
        ; BR-99: A provider's key goes to that provider alone, Rule and Example 3
        (assert-equal 0 (seq-count (lambda (text) (string-search "sk-made-up" text))
                                   written)
                      (concat name ": no key is written"))))))

; BR-99: A provider's key goes to that provider alone, Rule and Examples 2 and 3
; BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule
; HTTP clients for Emacs, Where a key shows that a response repeats
(deftest raw-api-a-model-reads-no-key-the-list-under-way-repeats ()
  (let ((key (concat "sk-made-" "up")))
    (start-test--call-with-list
     (list (concat "HTTP/1.1 401 No\r\nContent-Length: 400\r\n\r\n"
                   "{\"error\":{\"message\":\"bad key " key)
           3)
     (mapcar (lambda (response)
               (list 0.5 (doubles-response "200 OK" response "Content-Type: application/json")
                     'hold))
             (list (start-test--response
                    nil '("call_1" "describe_symbol" "{\"target\":\"timer-list\"}"))
                   (start-test--response "one")))
     (lambda (root _ events _)
       (let ((session-id (emacs-as-harness--start-conversation root)))
         (start-test--wait-for-status session-id 'waiting)
         (let ((transcript (start-test--file-string
                            (plist-get (emacs-as-harness-conversation session-id)
                                       :transcript))))
           ; Writing tests here: the Tool looked while the list was under way
           (assert-equal '(("one") t t)
                         (list (start-test--answers session-id)
                               (and (string-search "GET /v1/models" transcript) t)
                               (and (rassq 'asked emacs-as-harness--context-lengths) t))
                         "the model is given the timers of the list under way")
           ; BR-99: A provider's key goes to that provider alone, Rule and Example 3
           (assert-equal '(nil nil nil)
                         (list (string-search key transcript)
                               (string-search key (nth 1 (doubles-requests)))
                               (string-search key (prin1-to-string (funcall events))))
                         "the key is in no result, later request, or event"))
         ; Writing tests here, Leaving nothing for the next test
         (start-test--wait-for-lists))))))

(defun start-test--lists-over-two-messages (models function)
  "Send two messages to a provider that gives MODELS where asked for its list,
and call FUNCTION with the session_id once no list is under way, or after 5
seconds."
  (start-test--call-with-list
   models (list (start-test--response "one") (start-test--response "two"))
   (lambda (root told _ _)
     (let* ((timers (copy-sequence timer-list))
            (session-id (emacs-as-harness--start-conversation root)))
       (start-test--wait-for-status session-id 'waiting)
       (start-test--wait-for-lists)
       (emacs-as-harness-send-message session-id "Again")
       (start-test--wait-for-status session-id 'waiting)
       (start-test--wait-for-lists)
       ; IO-118: OpenAI-style raw API list of models, "where it fails the user is told nothing"
       (assert-equal nil (seq-remove (lambda (line) (string-prefix-p "Answered: " line))
                                     (funcall told))
                     "nothing but the answers is said")
       (funcall function session-id timers)))))

(defun start-test--list-under-way (timers)
  "What is left of requests under way: how many, and their timers, those of
TIMERS not counted."
  (start-test--wait)
  (list (length emacs-as-harness--requests)
        (seq-count (lambda (timer) (not (symbolp (timer--function timer))))
                   (seq-difference timer-list timers #'eq))))

; IO-118: OpenAI-style raw API list of models, "again with a later message only where no response came"
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
(deftest raw-api-a-fault-in-reading-the-list-ends-its-request ()
  (start-test--lists-over-two-messages
   (list (concat "HTTP/1.1 200 OK\r\nContent-Length: " (make-string 30000 ?9)
                 "\r\n\r\nx")
         30)
   (lambda (session-id timers)
     ; IO-118: OpenAI-style raw API list of models, the paragraph on when it is sent
     (assert-equal '((0 0) nil 2 nil ("one" "two"))
                   (list (start-test--list-under-way timers)
                         emacs-as-harness--context-lengths
                         (length (start-test--lists))
                         (plist-get (emacs-as-harness-conversation session-id)
                                    :context-total)
                         (start-test--answers session-id))
                   "no request, timer, or mark is left, and it is asked again"))))

; IO-118: OpenAI-style raw API list of models, Each field: context_length, and "again with a later message only where no response came"
(deftest raw-api-a-list-is-read-no-further-than-its-bound ()
  ; IO-118: OpenAI-style raw API list of models, "at most 4 MiB of a response, 4194304 bytes"
  (assert-equal 4194304 emacs-as-harness--list-bytes)
  (let* ((list-of (lambda (length)
                    (let ((body "{\"data\":[{\"id\":\"test-model\",\"context_length\":8}]}"))
                      (concat body (make-string (- length (length body)) ?\s)))))
         (endless (lambda (head)
                    (list (concat head (make-string 800 ?x))
                          (make-string 800 ?x) (make-string 800 ?x) 'hold))))
    (dolist (row (list (list "within it" (funcall list-of 1000) 8)
                       (list "past it" (funcall list-of 3000) nil)
                       (list "a body with no end"
                             (funcall endless "HTTP/1.1 200 OK\r\n\r\n") nil)
                       (list "a head with no end"
                             (funcall endless "HTTP/1.1 200 OK\r\nX: ") nil)))
      (pcase-let ((`(,name ,models ,total) row)
                  (emacs-as-harness--list-bytes 2000))
        (start-test--lists-over-two-messages
         models
         (lambda (session-id timers)
           ; IO-118: OpenAI-style raw API list of models, the paragraph on when it is sent
           (assert-equal (list '(0 0) total 1)
                         (list (start-test--list-under-way timers)
                               (plist-get (emacs-as-harness-conversation session-id)
                                          :context-total)
                               (length (start-test--lists)))
                         name)))))))

; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
(deftest raw-api-compiled-alone-the-harness-binds-what-ends-a-conversation ()
  (let* ((directory (file-name-as-directory (make-temp-file "start-compile-" t)))
         (file (concat directory "emacs-as-harness.el")))
    (unwind-protect
        (with-temp-buffer
          (copy-file (locate-library "emacs-as-harness.el") file)
          (call-process
           (expand-file-name invocation-name invocation-directory) nil t nil
           "-Q" "--batch" "-L" (file-name-directory (locate-library "emacs-as-harness.el"))
           "-f" "batch-byte-compile" file)
          ; Writing tests here: it was compiled
          (assert-equal t (file-exists-p (concat file "c")) "it is compiled")
          ; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
          (assert-equal nil (string-search "emacs-as-harness--failure" (buffer-string))
                        "no binding of it is compiled before it is known to be dynamic"))
      (delete-directory directory t))))

; UL-22: Project, definition
; UI-180: The reply where there is no Project
(deftest raw-api-start-starts-nothing-from-a-directory-that-is-gone ()
  (start-test--call-with-sessions
   (lambda (root)
     (let ((inner (concat root "inner/"))
           (new (concat root "new/file.el")))
       (make-directory (concat inner ".git") t)
       (delete-directory inner t)
       (cl-letf (((symbol-function 'read-string) (lambda (&rest _) ""))
                 ((symbol-function 'emacs-as-harness--say) #'ignore))
         (assert-equal (list (format "Not in a Project: %s is not under version control."
                                     (abbreviate-file-name inner))
                             nil)
                       (let ((default-directory inner))
                         (list (call-interactively 'emacs-as-harness-start-change)
                               emacs-as-harness--conversations))))
       (let ((buffer (find-file-noselect new)))
         (unwind-protect
             (assert-equal root (file-name-as-directory
                                 (expand-file-name
                                  (with-current-buffer buffer
                                    (emacs-as-harness--project-root)))))
           (kill-buffer buffer)))))))

; IO-138: Canonical transcript message encoding, Each field: text and thinking, and the paragraph on the writer
; IO-27: Canonical transcript fork encoding, Format
(deftest raw-api-transcript-texts-come-back-as-written-and-forked ()
  (require 'emacs-as-harness-fork)
  (let* ((emacs-as-harness-session-root
          (file-name-as-directory (make-temp-file "start-texts-" t)))
         (number 0)
         (read (lambda (path)
                 (let ((message (nth 1 (plist-get (emacs-as-harness--read-transcript path)
                                                  :messages))))
                   (list (cdr (assq 'content message)) (cdr (assq 'thinking message)))))))
    (unwind-protect
        ; IO-138: Canonical transcript message encoding, Each field: text, "line for line as it is"
        (assert-equal
         (mapcar (pcase-lambda (`(,name ,text))
                   (list name (list text text) (list text text)))
                 start-test--texts)
         (mapcar
          (pcase-lambda (`(,name ,text))
            (let* ((id (format "ses_%d" (cl-incf number)))
                   (path (emacs-as-harness--write-canonical-transcript id "/p/"))
                   (fork (emacs-as-harness--write-canonical-transcript
                          (concat id "f") "/p/")))
              (emacs-as-harness--append-message path "user" "hi")
              (emacs-as-harness--append-message path "assistant" text nil nil text t)
              ; IO-27: Canonical transcript fork encoding, Each field: source_answer
              (emacs-as-harness--append-message path "assistant" "done")
              ; IO-147: Canonical Org transcript encoding, the paragraph on the writer
              (with-temp-buffer
                (insert-file-contents path)
                (flush-lines "^# -\\*- " (point-min) (point-max))
                (let ((coding-system-for-write 'utf-8-unix))
                  (write-region nil nil path nil 'silent)))
              (emacs-as-harness-fork--write
               fork
               (plist-get (emacs-as-harness--read-transcript path) :messages)
               id nil)
              (with-temp-buffer
                (insert-file-contents fork)
                (assert-equal 1 (how-many "^# -\\*- mode: org; coding: utf-8 -\\*-$")
                              "a fork has the first line once"))
              (list name (funcall read path) (funcall read fork))))
          start-test--texts)
         "each text and each thinking is read as it was, in a fork too")
      (delete-directory emacs-as-harness-session-root t))))

; BR-93: The model is told the names of the open Buffers with each message, Rule
(defconst start-test--buffers-line (symbol-function 'emacs-as-harness--buffers-line)
  "What makes the line of Buffers, which the shared functions leave out")

; UC-110: Get the model's answer in a Conversation, Main success scenario step 1
; BR-93: The model is told the names of the open Buffers with each message, Rule and Example 5
; IO-146: OpenAI-style raw API interaction messages, Each field: content and buffers
; IO-138: Canonical transcript message encoding, Each field: buffers, the paragraph on the writer, and first Example
(deftest raw-api-start-names-the-open-buffers-with-each-message ()
  (require 'emacs-as-harness-fork)
  (start-test--call-with-sessions
   (lambda (root)
     (let* ((file (generate-new-buffer "a.el"))
            (notes (generate-new-buffer "notes.org"))
            (chosen (list file notes))
            (sent nil)
            (line "[Told by Emacs. Buffers open in this Project: \"a.el\" (unsaved), \"notes.org\".]")
            (later "[Told by Emacs. Buffers open in this Project: \"notes.org\".]")
            (contents (lambda (body)
                        (mapcar (lambda (message) (gethash "content" message))
                                (append (gethash "messages" (json-parse-string body))
                                        nil)))))
       (unwind-protect
           (cl-letf (((symbol-function 'emacs-as-harness--buffers-line) start-test--buffers-line)
                     ((symbol-function 'emacs-as-harness--listed-buffer-p)
                      (lambda (buffer) (memq buffer chosen)))
                     ((symbol-function 'emacs-as-harness--http-request)
                      (lambda (_endpoint _path body &rest _)
                        (push (decode-coding-string body 'utf-8) sent)
                        #'ignore))
                     ((symbol-function 'emacs-as-harness--ask-context-length) #'ignore)
                     ((symbol-function 'read-string) (lambda (&rest _) "Inspect this project")))
             (with-current-buffer file
               (setq buffer-file-name (concat root "a.el"))
               (insert "x"))
             (let* ((id (emacs-as-harness--start-conversation root))
                    (path (emacs-as-harness--transcript-path id)))
               (assert-equal (list (concat "Inspect this project\n\n" line))
                             (funcall contents (car sent))
                             "the request has the line after the text")
               ; IO-138: Canonical transcript message encoding, first Example
               (assert-equal t (and (string-search
                                     (concat "** You\n:PROPERTIES:\n:role: user\n:buffers: " line
                                             "\n:END:\n#+begin_example\nInspect this project\n#+end_example\n* Tool calls\n")
                                     (start-test--file-string path))
                                    t)
                             "the drawer keeps the line")
               (assert-equal '(("user" . "Inspect this project"))
                             (plist-get (emacs-as-harness-conversation id) :shown)
                             "the text alone is shown")
               (emacs-as-harness-stop-conversation id)
               (setq emacs-as-harness--conversations nil
                     chosen (list notes))
               (emacs-as-harness--resume path (emacs-as-harness--default-provider))
               (emacs-as-harness-send-message id "again")
               (assert-equal (list (concat "Inspect this project\n\n" line)
                                   (concat "again\n\n" later))
                             (funcall contents (car sent))
                             "the earlier message goes as it was")
               (emacs-as-harness-stop-conversation id)
               (emacs-as-harness--append-message path "assistant" "done")
               (let ((fork (emacs-as-harness--write-canonical-transcript "ses_fork" root)))
                 (emacs-as-harness-fork--write
                  fork (plist-get (emacs-as-harness--read-transcript path) :messages) id nil)
                 (assert-equal (list line later nil)
                               (mapcar (lambda (message) (cdr (assq 'buffers message)))
                                       (plist-get (emacs-as-harness--read-transcript fork)
                                                  :messages))
                               "a fork has both"))))
         (with-current-buffer file
           (set-buffer-modified-p nil))
         (mapc #'kill-buffer (list file notes)))))))

; BR-93: The model is told the names of the open Buffers with each message, Rule
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
(deftest raw-api-start-sends-nothing-where-the-user-quits-as-buffers-are-named ()
  (start-test--call-with-conversation
   #o600
   (lambda (conversation _ _)
     (let ((id (emacs-as-harness--conversation-session-id conversation))
           (path (emacs-as-harness--conversation-transcript conversation)))
       (emacs-as-harness-stop-conversation id)
       (let ((before (start-test--file-string path)))
         (assert-equal
          'quit
          (cl-letf (((symbol-function 'emacs-as-harness--buffers-line)
                     (lambda (&rest _)
                       (setq quit-flag t)
                       (ignore))))
            (condition-case nil
                (progn
                  (emacs-as-harness-send-message id "again")
                  (ignore))
              (quit 'quit)))
          "the quit is taken")
         (assert-equal before (start-test--file-string path)
                       "the message is not in the transcript"))))))

; IO-138: Canonical transcript message encoding, Format and Each field: buffers
; UI-79: The reply where a transcript cannot be read, the line
(deftest raw-api-start-reads-no-buffers-of-an-assistant ()
  (let* ((directory (file-name-as-directory (make-temp-file "start-form-" t)))
         (path (concat directory "ses_1.org")))
    (unwind-protect
        (progn
          (write-region
           (concat "#+TITLE: Conversation\n#+PROJECT: /p/\n* Messages\n"
                   "** You\n:PROPERTIES:\n:role: user\n:buffers: [Told by Emacs.]\n:END:\n#+begin_example\nhi\n#+end_example\n"
                   "** Assistant\n:PROPERTIES:\n:role: assistant\n:buffers: [Told by Emacs.]\n:END:\n#+begin_example\nho\n#+end_example\n"
                   "* Tool calls\n* Approvals\n* Branches\n")
           nil path nil 'silent)
          (assert-equal 15 (plist-get (emacs-as-harness--read-transcript path) :fault)
                        "a line of Buffers of an assistant is at fault"))
      (delete-directory directory t))))

(defun start-test--call-outside (function)
  "Call FUNCTION with a folder without version control, which holds an AGENTS.md
and is the home directory, and no Buffer it makes left open at the end."
  (let* ((folder (file-name-as-directory (file-truename (make-temp-file "about-" t))))
         (process-environment (cons (concat "HOME=" (directory-file-name folder))
                                    process-environment))
         (abbreviated-home-dir nil)
         (default-directory folder)
         (emacs-as-harness-session-root (concat folder "sessions/"))
         (emacs-as-harness-worktree-root (concat folder "worktrees/"))
         (emacs-as-harness-event-functions nil)
         (buffers (buffer-list)))
    (unwind-protect
        (progn
          (write-region "rules of the folder" nil (concat folder "AGENTS.md") nil 'silent)
          (funcall function folder))
      (dolist (buffer (seq-difference (buffer-list) buffers))
        (when (buffer-live-p buffer)
          (with-current-buffer buffer (set-buffer-modified-p nil))
          (kill-buffer buffer)))
      (delete-directory folder t))))

(defun start-test--buffer (name directory text)
  "A Buffer of NAME in DIRECTORY that holds TEXT"
  (with-current-buffer (get-buffer-create name)
    (setq default-directory directory)
    (insert text)
    (current-buffer)))

(defun start-test--ran-out ()
  "Wait until no request is under way"
  (doubles-run-until (lambda () (null emacs-as-harness--requests))
                     "the end of the requests" 5))

(defun start-test--start-from (buffer message)
  "Run the command that starts a Conversation in BUFFER, the answer to the
question of the first message being MESSAGE, or what MESSAGE gives. Give the
words of the question."
  (let ((asked nil))
    (with-current-buffer buffer
      (with-fake read-string (lambda (prompt &rest _)
                               (setq asked prompt)
                               (if (functionp message) (funcall message) message))
        (call-interactively 'emacs-as-harness-start-conversation)))
    asked))

(defun start-test--sent-body (number)
  "The body of the request of NUMBER, from 0, read"
  (json-parse-string (nth number (doubles-requests))
                     :object-type 'alist :array-type 'list))

(defun start-test--sent-messages (number)
  "The role and content of each message of the request of NUMBER"
  (mapcar (lambda (message)
            (cons (alist-get 'role message) (alist-get 'content message)))
          (alist-get 'messages (start-test--sent-body number))))

(defun start-test--sent-tools (number)
  "The names of the Tools of the request of NUMBER, in order"
  (sort (mapcar (lambda (tool) (alist-get 'name (alist-get 'function tool)))
                (alist-get 'tools (start-test--sent-body number)))
        #'string<))

; UC-111: Ask about a Buffer, Main success scenario steps 1 to 3
; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule and Example 1
; IO-146: OpenAI-style raw API interaction messages, Each field: buffers
; IO-147: Canonical Org transcript encoding, Each section: BUFFER
; UC-110: Get the model's answer in a Conversation, Extension 4a
(deftest raw-api-start-gives-a-model-the-buffer-it-is-about-alone ()
  (start-test--call-outside
   (lambda (folder)
     (let ((mail (start-test--buffer "*eah-mail*" folder "mail text"))
           (snapshots 0))
       (start-test--buffer "eah-init.el" folder "init secret")
       (doubles-with-provider (list (start-test--response "Two are unread"))
         (with-fake emacs-as-harness--save-snapshot
             (lambda (&rest _) (setq snapshots (1+ snapshots)) nil)
           (let ((emacs-as-harness-enabled-tools
                  (append emacs-as-harness-enabled-tools '("eah_mine")))
                 (emacs-as-harness--tools emacs-as-harness--tools))
             (emacs-as-harness-define-tool "eah_mine" :description "Mine" :effect 'reads
                                           :function #'ignore)
             ; UI-169: The words that ask the user for a Conversation's first message, case 1
             (assert-equal "User message about *eah-mail*: "
                           (start-test--start-from mail "How many?"))
             (start-test--ran-out))
           ; UC-111: Ask about a Buffer, Main success scenario step 2
           ; IO-146: OpenAI-style raw API interaction messages, Each field: buffers
           (assert-equal
            '(("user" . "How many?\n\n[Told by Emacs. This Conversation is about the Buffer \"*eah-mail*\" alone.]"))
            (start-test--sent-messages 0)
            "the message and the line that names that Buffer alone, without AGENTS.md")
           ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
           (assert-equal '("apropos" "describe_key" "describe_symbol" "list_buffers"
                           "read_buffer" "read_library" "show_artifact")
                         (start-test--sent-tools 0))
           ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Example 1
           (assert-equal nil (seq-filter (lambda (word) (string-search word (nth 0 (doubles-requests))))
                                         '("eah-init" "init secret" "rules of the folder" "mail text")))
           (let* ((id (car (emacs-as-harness-conversations)))
                  (read (emacs-as-harness-conversation id))
                  (transcript (start-test--file-string
                               (concat folder "sessions/" id ".org"))))
             ; IO-147: Canonical Org transcript encoding, Each section: BUFFER
             (assert-equal t (and (string-search "#+TITLE: Conversation\n#+BUFFER: \"*eah-mail*\"\n#+PROVIDER: "
                                                 transcript)
                                  t))
             (assert-equal '(nil nil nil t)
                           (list (string-search "#+PROJECT:" transcript)
                                 (string-search "#+FILE:" transcript)
                                 (string-search ":snapshot:" transcript)
                                 (and (string-search "Two are unread" transcript) t)))
             ; UC-110: Get the model's answer in a Conversation, Extension 4a
             (assert-equal '(0 waiting) (list snapshots (plist-get read :status)))
             ; IO-153: What an Extension can do with a Conversation, Each field: root, buffer, and file
             (assert-equal '(nil "*eah-mail*" nil nil)
                           (mapcar (lambda (key) (plist-get read key))
                                   '(:root :buffer :file :worktree)))
             ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
             ; IO-146: OpenAI-style raw API interaction messages, Each field: buffers
             (with-current-buffer mail
               (rename-buffer "*eah-post*"))
             (emacs-as-harness-send-message id "And now?")
             (start-test--ran-out)
             (assert-equal
              '("user" . "And now?\n\n[Told by Emacs. This Conversation is about the Buffer \"*eah-post*\" alone.]")
              (car (last (start-test--sent-messages 1)))
              "the name the Buffer has now")
             (let* ((path (concat folder "eah-post.org"))
                    (header (lambda ()
                              (seq-filter (lambda (line) (string-match-p "\\`#[+][A-Z]+:" line))
                                          (split-string
                                           (start-test--file-string
                                            (concat folder "sessions/" id ".org"))
                                           "\n"))))
                    (lines (lambda (name &optional file)
                             (append (list "#+TITLE: Conversation"
                                           (format "#+BUFFER: \"%s\"" name))
                                     (and file (list (format "#+FILE: \"%s\"" file)))
                                     (list "#+PROVIDER: 127.0.0.1"
                                           "#+STARTUP: showall"))))
                    (send (lambda ()
                            (emacs-as-harness-send-message id "Again")
                            (start-test--ran-out))))
               ; IO-147: Canonical Org transcript encoding, Each section: BUFFER and FILE, and the paragraph on the writer
               (assert-equal (funcall lines "*eah-post*") (funcall header) "renamed")
               (with-current-buffer mail
                 (let ((vc-handled-backends nil))
                   (write-file path)))
               (let ((write (symbol-function 'emacs-as-harness--replace-file))
                     (written nil))
                 (with-fake emacs-as-harness--replace-file
                     (lambda (transcript)
                       (push (list (and (string-search "Once saved" (buffer-string)) t)
                                   (and (string-search "#+FILE: " (buffer-string)) t))
                             written)
                       (funcall write transcript))
                   (emacs-as-harness-send-message id "Once saved")
                   (start-test--ran-out))
                 ; IO-147: Canonical Org transcript encoding, the paragraph on the writer
                 (assert-equal '((t t)) (delete-dups written)
                               "the message and the lines are written in one write"))
               (assert-equal (funcall lines "eah-post.org" path) (funcall header)
                             "saved to a file")
               (funcall send)
               (assert-equal (funcall lines "eah-post.org" path) (funcall header)
                             "sent again with the file there")
               (with-current-buffer mail
                 (let ((vc-handled-backends nil))
                   (set-visited-file-name nil)))
               (funcall send)
               (assert-equal (funcall lines "eah-post.org") (funcall header)
                             "the Buffer has lost its file")
               (with-current-buffer mail
                 (setq buffer-file-name path)
                 (set-buffer-modified-p nil))
               (funcall send)
               (kill-buffer mail)
               (let ((transcript (concat folder "sessions/" id ".org")))
                 (with-temp-file transcript
                   (insert-file-contents transcript)
                   (search-forward "#+BUFFER: \"eah-post.org\"")
                   (replace-match "#+BUFFER: \"by hand\"" t t)))
               (funcall send)
               (assert-equal (funcall lines "by hand" path) (funcall header)
                             "not open, and the lines left as they are in the file")
               ; IO-146: OpenAI-style raw API interaction messages, Each field: buffers
               (assert-equal nil (seq-filter (lambda (request)
                                               (string-search "/eah-post.org" request))
                                             (doubles-requests))
                             "no request holds the path, abbreviated or not")
               (assert-equal
                nil (seq-difference
                     (cl-loop for number below (length (doubles-requests))
                              append (cl-loop for message in (alist-get
                                                              'messages
                                                              (start-test--sent-body number))
                                              append (mapcar #'car message)))
                     '(role content tool_calls tool_call_id))
                "a message has the fields of a message alone")))))))))

; UC-107: Inspect a project read-only, Main success scenario steps 1 and 2
; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
; BR-93: The model is told the names of the open Buffers with each message, Rule
; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Example 9
; IO-147: Canonical Org transcript encoding, Each section: PROJECT
(deftest raw-api-start-gives-a-project-its-rules-buffers-tools-and-snapshot ()
  (start-test--call-outside
   (lambda (folder)
     (let ((project (concat folder "project/"))
           (refs nil))
       (make-directory (concat project ".git") t)
       (write-region "rules of the project" nil (concat project "AGENTS.md") nil 'silent)
       (start-test--buffer "eah-init.el" folder "init secret")
       (let ((source (start-test--buffer "eah-source" project "code")))
         (doubles-with-provider (list (start-test--response "Done"))
           (with-fake emacs-as-harness--save-snapshot
               (lambda (directory ref give) (push (list directory ref) refs) (funcall give ref) nil)
             (assert-equal "User message: " (start-test--start-from source "What is this?"))
             (start-test--ran-out)
             (let* ((id (car (emacs-as-harness-conversations)))
                    (ref (format "refs/emacs-as-harness/%s/1" id))
                    (messages (start-test--sent-messages 0))
                    (transcript (start-test--file-string
                                 (concat folder "sessions/" id ".org"))))
               ; UC-107: Inspect a project read-only, Main success scenario step 2
               (assert-equal '("system" . "rules of the project") (car messages))
               ; BR-93: The model is told the names of the open Buffers with each message, Rule
               (assert-equal t (and (string-prefix-p
                                     "What is this?\n\n[Told by Emacs. Buffers open in this Project: \""
                                     (cdr (cadr messages)))
                                    (string-search "\"eah-init.el\"" (cdr (cadr messages)))
                                    t))
               ; BR-15: Only enabled Tools are offered to a model, Rule
               (assert-equal (sort (copy-sequence emacs-as-harness-enabled-tools) #'string<)
                             (start-test--sent-tools 0))
               ; IO-147: Canonical Org transcript encoding, Each section: PROJECT
               (assert-equal t (and (string-search (concat "#+PROJECT: " project "\n") transcript)
                                    t))
               ; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
               (assert-equal (list (list project ref))
                             (mapcar (lambda (call) (list (expand-file-name (car call)) (cadr call)))
                                     refs))
               (assert-equal t (and (string-search (concat ":snapshot: " ref) transcript) t))))))))))

; UC-111: Ask about a Buffer, Extensions 2a and 2b
; UC-108: Follow several Conversations at once, Extension 3d
; UI-167: The reply where the Buffer of a Conversation is not open
; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Example 8
(deftest raw-api-start-says-that-a-buffer-is-not-open ()
  (start-test--call-outside
   (lambda (folder)
     (let ((said nil)
           (line "[Told by Emacs. This Conversation is about the Buffer \"*eah-mail*\" alone. It is not open.]")
           (reply "*eah-mail* is not open; the model cannot read it."))
       (doubles-with-provider (list (start-test--response "Done"))
         (with-fake emacs-as-harness--say (lambda (text) (push text said))
           ; UC-111: Ask about a Buffer, Extension 2b
           (let ((mail (start-test--buffer "*eah-mail*" folder "mail text")))
             (start-test--start-from mail (lambda () (kill-buffer mail) "First")))
           (start-test--ran-out)
           ; UI-167: The reply where the Buffer of a Conversation is not open
           (assert-equal (list reply) (seq-filter (lambda (text) (equal text reply)) said))
           (assert-equal (list (cons "user" (concat "First\n\n" line)))
                         (start-test--sent-messages 0))
           ; UC-108: Follow several Conversations at once, Extension 3d
           (let ((mail (start-test--buffer "*eah-mail*" folder "mail text")))
             (start-test--start-from mail "Second")
             (start-test--ran-out)
             (setq said nil)
             (kill-buffer mail))
           (assert-equal 'written
                         (emacs-as-harness-send-message
                          (car (emacs-as-harness-conversations)) "Third"))
           (start-test--ran-out)
           ; UI-167: The reply where the Buffer of a Conversation is not open
           (assert-equal (list reply) (seq-filter (lambda (text) (equal text reply)) said))
           (assert-equal (cons "user" (concat "Third\n\n" line))
                         (car (last (start-test--sent-messages 2))))
           (let ((emacs-as-harness-provider-endpoint "http://model.made-up.invalid/v1")
                 (mail (start-test--buffer "*eah-mail*" folder "mail text")))
             ; UC-110: Get the model's answer in a Conversation, Extension 1c
             (with-fake yes-or-no-p (lambda (_) nil)
               (setq said nil)
               ; UI-167: The reply where the Buffer of a Conversation is not open, "The message is sent all the same"
               (start-test--start-from mail (lambda () (kill-buffer mail) "Fourth"))
               (assert-equal '(failed nil)
                             (list (plist-get (emacs-as-harness-conversation
                                               (car (emacs-as-harness-conversations)))
                                              :status)
                                   (and (member reply said) t))
                             "no word on the Buffer where the first message was not sent")
               (let ((id (car (last (emacs-as-harness-conversations)))))
                 (plist-put (cdr (emacs-as-harness--conversation-provider
                                  (cdr (assoc id emacs-as-harness--conversations))))
                            :endpoint emacs-as-harness-provider-endpoint)
                 (setq said nil)
                 (emacs-as-harness-send-message id "Fifth")
                 (assert-equal '(failed nil)
                               (list (plist-get (emacs-as-harness-conversation id) :status)
                                     (and (member reply said) t))
                               "nor where a further one was not"))))
           ; UI-167: The reply where the Buffer of a Conversation is not open, "The message is sent all the same"
           ; UC-111: Ask about a Buffer, Extension 2b
           (let ((sessions (concat folder "sessions/"))
                 (asked (length (doubles-requests))))
             (cl-flet ((told (before)
                         (let ((mail (start-test--buffer "*eah-mail*" folder "mail text")))
                           (setq said nil)
                           (start-test--start-from
                            mail (lambda () (kill-buffer mail) (funcall before) "Unsent")))
                         (list (- (length (doubles-requests)) asked)
                               (and (member reply said) t))))
               (assert-equal
                '((0 nil) (0 nil) (0 nil))
                (list
                 (unwind-protect
                     (told (lambda ()
                             (dolist (file (directory-files sessions t "org\\'"))
                               (set-file-modes file #o400))
                             (set-file-modes sessions #o500)))
                   (set-file-modes sessions #o700)
                   (dolist (file (directory-files sessions t "org\\'"))
                     (set-file-modes file #o600)))
                 (let ((emacs-as-harness-event-functions
                        (list (lambda (event)
                                (when (eq (plist-get event :type) 'started)
                                  (emacs-as-harness-stop-conversation
                                   (plist-get event :session-id)))))))
                   (told #'ignore))
                 (let ((emacs-as-harness-provider-endpoint "http://stopped.made-up.invalid/v1"))
                   (with-fake yes-or-no-p
                       (lambda (_)
                         (emacs-as-harness-stop-conversation
                          (car (emacs-as-harness-conversations)))
                         t)
                     (told #'ignore))))
                "not written, stopped as it starts, and stopped at the question on another machine")))
           ; UC-111: Ask about a Buffer, Extension 2a
           (let ((mail (start-test--buffer "*eah-mail*" folder "mail text"))
                 (transcripts (directory-files (concat folder "sessions/") nil "org\\'"))
                 (open (emacs-as-harness-conversations)))
             (condition-case nil
                 (start-test--start-from mail (lambda () (signal 'quit nil)))
               (quit nil))
             (assert-equal (list transcripts open)
                           (list (directory-files (concat folder "sessions/") nil "org\\'")
                                 (emacs-as-harness-conversations))))))))))

; BR-101: A folder is taken for a Project where version control keeps it, Rule and Examples 1 to 4
; UI-168: The command that starts a Conversation
; UI-180: The reply where there is no Project, its words and case 1
; UC-111: Ask about a Buffer, Extension 1c
(deftest raw-api-start-takes-a-buffer-or-a-project-by-where-it-starts ()
  (start-test--call-outside
   (lambda (folder)
     (let ((project (concat folder "project/"))
           (plain (concat folder "plain/"))
           (home (concat folder "home/"))
           (here nil))
       (make-directory (concat project ".git") t)
       (make-directory plain t)
       (make-directory (concat home ".git") t)
       (make-directory (concat folder "second/.git") t)
       (let ((file (start-test--buffer "eah-a.el" project "a"))
             (fileless (start-test--buffer "*eah-compilation*" project "make"))
             (none (start-test--buffer "*eah-mail*" plain "mail"))
             (view (start-test--buffer "*eah-view*" home ""))
             (of-project (start-test--buffer "*eah-project-view*" project ""))
             (line (start-test--buffer "*eah-lines*" home "")))
         (with-current-buffer file
           (setq buffer-file-name (concat project "a.el")))
         (doubles-with-provider (list (start-test--response "Done"))
           (cl-flet ((start (buffer)
                       (start-test--start-from buffer ""))
                     (change-says (buffer)
                       (let ((said nil))
                         (with-current-buffer buffer
                           (with-fake message (lambda (format &rest arguments)
                                                (setq said (apply #'format-message format arguments)))
                             (emacs-as-harness-start-change)))
                         said)))
             (start-test--start-from none "First")
             (start-test--ran-out)
             (let ((id (car (emacs-as-harness-conversations))))
               (with-current-buffer view
                 (setq-local emacs-as-harness-view-session-id id))
               (with-current-buffer line
                 (setq-local emacs-as-harness-session-id-at-point-function (lambda () id))))
             (with-current-buffer of-project
               (setq-local emacs-as-harness-view-session-id
                           (doubles-start-conversation project "Of the Project")))
             (setq here (list (start file) (start fileless) (start none)
                              (start view) (start line) (start of-project)))
             (kill-buffer none)
             (setq here (append here (list (start view))))
             ; BR-101: A folder is taken for a Project where version control keeps it, Examples 1 to 4
             (assert-equal
              '("User message: " "User message: " "User message about *eah-mail*: "
                "User message about *eah-mail*: " "User message about *eah-mail*: "
                "User message: " "User message about *eah-mail*: ")
              here
              "a file in a Project, a Buffer without one in it, a Buffer in none, the view and the line of a Conversation about a Buffer, the view of one for a Project, and the view once the Buffer is closed")
             (let ((one (start-test--buffer "*eah-one*" plain ""))
                   (two (start-test--buffer "*eah-two*" plain ""))
                   (stray (start-test--buffer "*eah-stray*" plain "")))
               (with-current-buffer one
                 (setq-local emacs-as-harness-start-from-function (lambda () two)))
               (with-current-buffer two
                 (setq-local emacs-as-harness-start-from-function (lambda () one)))
               (with-current-buffer stray
                 (setq-local emacs-as-harness-start-from-function (lambda () "ses_none")))
               ; IO-153: What an Extension can do with a Conversation, Each field: from
               (assert-equal
                '("User message about *eah-one*: " refused)
                (list (start one)
                      (condition-case nil (start stray) (error 'refused)))
                "two Buffers that name each other, and the session_id of no open Conversation"))
             (let* ((second (concat folder "second/"))
                    (extension (start-test--buffer "*eah-extension*" project ""))
                    (named (start-test--buffer "*eah-named*" second ""))
                    (roots nil))
               (with-current-buffer extension
                 (setq-local emacs-as-harness-start-from-function (lambda () named)))
               (with-fake emacs-as-harness--start-conversation
                   (lambda (root &rest _)
                     (push (and root (file-name-as-directory (expand-file-name root)))
                           roots))
                 (start extension)
                 (change-says extension))
               ; IO-153: What an Extension can do with a Conversation, Each field: from
               (assert-equal (list second second) roots
                             "the Project of the Buffer named, with or without editing"))
             ; UI-180: The reply where there is no Project, case 1
             (let ((emacs-as-harness-model nil))
               (assert-equal
                (list "Not in a Project: this Conversation is about *eah-mail*."
                      "Not in a Project: this Conversation is about *eah-mail*.")
                (list (change-says view) (change-says line)))
               (assert-equal
                "Not in a Project: ~/plain/ is not under version control."
                (change-says (start-test--buffer "*eah-other*" plain "")))))))))))
