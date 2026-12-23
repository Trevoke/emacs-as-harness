---
carried-out: 58932735e0a5db4a40cfdb632c2fd9604b5503bf
---

This task decides what leaves the user's machine. Every request to a model provider goes through `emacs-as-harness--raw-api-request`, so the question is asked there, and nowhere else.

1. In emacs-as-harness.el and in every file of test/, bring the citations of three withdrawn records to the ones that stand in their place, 34 in all: UC-49 to `UC-50: Get the model's answer in a Conversation`, UC-42 to `UC-51: Inspect a project read-only`, and BR-39 to `BR-51: Nothing goes to another machine without the user's agreement`. What they are cited for is the same. (**UC-50: Get the model's answer in a Conversation**; **UC-51: Inspect a project read-only**; **BR-51: Nothing goes to another machine without the user's agreement**.)

2. Add this at the end of test/emacs-as-harness-test.el. It passes at once: the harness already follows the link, and the record now says so. (**UC-51: Inspect a project read-only**, Main success scenario step 2.)

   ```emacs-lisp
   ; UC-51: Inspect a project read-only, Main success scenario step 2
   (deftest emacs-as-harness-sends-the-file-agents-file-links-to ()
     (let* ((directory (file-name-as-directory (make-temp-file "agents-link-" t)))
            (root (concat directory "project/"))
            (file (concat directory "rules.md")))
       (unwind-protect
           (progn
             (make-directory root)
             (write-region "Rules kept elsewhere" nil file nil 'quiet)
             (make-symbolic-link file (concat root "AGENTS.md"))
             (assert-equal '(((role . "system") (content . "Rules kept elsewhere"))
                             ((role . "user") (content . "Inspect this project")))
                           (emacs-as-harness--messages-for-user-input
                            root "Inspect this project")))
         (delete-directory directory t))))
   ```

3. In test/raw-api-start-test.el, have the four functions put in the place of `emacs-as-harness--raw-api-request` that take three arguments take any number: `(_ _ _)`, twice, becomes `(&rest _)`; `(messages _ _)` becomes `(messages &rest _)`; and `(_ on-answer _)` becomes `(_ on-answer &rest _)`. (**DD-20: Conversation status**, asking.)

4. In test/raw-api-request-test.el, add these three to the endpoints without an address in `raw-api-request-reads-endpoint-address`; they pass at once. (**BR-51: Nothing goes to another machine without the user's agreement**, Rule.)

   ```emacs-lisp
   "http://localhost@example.com/v1"
   "http://localhost:80@example.com/v1"
   "http://example.com\\@localhost/v1"
   ```

   One of the endpoints of `raw-api-request-tells-provider-cannot-be-reached` is another machine's, so have the user agree there:

   ```emacs-lisp
   ; UI-44: The reply where the model provider gives no answer, first case
   ; DD-17: Provider time limit defcustom, ProviderSeconds doc comment
   (deftest raw-api-request-tells-provider-cannot-be-reached ()
     (cl-letf (((symbol-function 'yes-or-no-p) (lambda (_) t)))
       (dolist (endpoint '("http://127.0.0.1:1/v1" "http://no-such-host.invalid/v1"
                           "ftp://127.0.0.1:1/v1" "127.0.0.1:1/v1" ""))
         (assert-equal (list (list 'no-answer (concat "cannot reach " endpoint)))
                       (car (raw-api-test--ask nil nil endpoint))
                       (format "the request ends once, unreachable: %s" endpoint)))
       (let ((emacs-as-harness-provider-seconds 1))
         (assert-equal '((no-answer "cannot reach http://no-such-host.invalid/v1"))
                       (car (raw-api-test--ask nil nil "http://no-such-host.invalid/v1"))
                       "an unknown host is told before the time limit"))))
   ```

5. Add these at the end of the same file, and see the last two fail. (**BR-51: Nothing goes to another machine without the user's agreement**, Rule and Examples 1 and 2; **UI-47: The question before a provider on another machine is used**, cases 1 and 2; **UI-44: The reply where the model provider gives no answer**, case 5; **DD-18: Model provider**, name.)

   ```emacs-lisp
   (defun raw-api-test--call-with-question (endpoint answer)
     "The questions asked of ENDPOINT, what was then sent, and why nothing came.
   ANSWER is called with nothing for the user's answer."
     (let ((emacs-as-harness-provider-endpoint endpoint)
           (emacs-as-harness-model "test-model")
           (questions nil)
           (sent nil)
           (reasons nil))
       (cl-letf (((symbol-function 'yes-or-no-p)
                  (lambda (question)
                    (push question questions)
                    (assert-equal nil sent "nothing is sent before the answer")
                    (funcall answer)))
                 ((symbol-function 'emacs-as-harness--http-post)
                  (lambda (endpoint _ body &rest _)
                    (push (list endpoint
                                (cdr (assq 'model (raw-api-test--json-from-string body))))
                          sent))))
         (emacs-as-harness--raw-api-request
          '(((role . "user") (content . "Inspect this project")))
          #'ignore (lambda (reason) (push reason reasons))))
       (list questions sent reasons)))

   ; BR-51: Nothing goes to another machine without the user's agreement, Example 1
   (deftest raw-api-request-asks-nothing-about-this-machine ()
     (dolist (host '("localhost" "LocalHost:8080" "127.0.0.1" "127.255.255.254:8080" "[::1]"))
       (let ((endpoint (format "http://%s/v1" host)))
         (assert-equal `(nil ((,endpoint "test-model")) nil)
                       (raw-api-test--call-with-question endpoint #'ignore)
                       host))))

   ; BR-51: Nothing goes to another machine without the user's agreement, Rule and Example 2
   ; UI-44: The reply where the model provider gives no answer, case 5
   ; DD-18: Model provider, name
   (deftest raw-api-request-sends-nothing-without-agreement ()
     (dolist (host '("api.example.com" "localhost." "localhost.example.com" "127.0.0.1.example.com"
                     "127.1" "127.0.0.256" "0x7f000001" "2130706433" "0.0.0.0" "10.127.0.0.1"
                     "[::ffff:127.0.0.1]" "[::]" "[::1:1]"))
       (dolist (answer (list #'ignore
                             (lambda () (signal 'quit nil))
                             (lambda () (error "No terminal"))))
         (let ((given (raw-api-test--call-with-question (format "http://%s/v1" host) answer)))
           (assert-equal 1 (length (car given)) host)
           (assert-equal (list nil (list (concat "you did not agree to use "
                                                 (string-trim host "\\[" "]"))))
                         (cdr given) host)))))

   ; UI-47: The question before a provider on another machine is used, cases 1 and 2
   ; BR-51: Nothing goes to another machine without the user's agreement, Rule
   (deftest raw-api-request-sends-to-what-the-user-agreed-to ()
     (dolist (case '(("https://api.example.com/v1"
                      "api.example.com is another machine. It can be sent any Buffer, variable, or Project file. Use it? ")
                     ("http://models.example.com:8080/v1"
                      "models.example.com is another machine. It can be sent any Buffer, variable, or Project file. The connection is not encrypted. Use it? ")))
       (assert-equal `((,(cadr case)) ((,(car case) "test-model")) nil)
                     (raw-api-test--call-with-question
                      (car case)
                      (lambda ()
                        (setq emacs-as-harness-provider-endpoint "http://other.example.com/v1"
                              emacs-as-harness-model "other-model")
                        t)))))
   ```

6. Add this at the end of test/raw-api-start-test.el, and see it fail. (**UC-50: Get the model's answer in a Conversation**, Extension 1c; **DD-20: Conversation status**, asking, running, and failed; **UI-45: The notice that a Conversation has its answer, or gets none**, case 1.)

   ```emacs-lisp
   ; UC-50: Get the model's answer in a Conversation, Extension 1c
   ; DD-20: Conversation status, asking, running, and failed
   ; UI-45: The notice that a Conversation has its answer, or gets none, case 1
   (deftest raw-api-start-keeps-message-where-user-does-not-agree ()
     (dolist (case '((t running nil)
                     (nil failed ("No answer: Inspect this project (you did not agree to use api.example.com)"))))
       (let* ((root (file-name-as-directory (make-temp-file "start-agree-" t)))
              (emacs-as-harness-session-root root)
              (emacs-as-harness-provider-endpoint "https://api.example.com/v1")
              (emacs-as-harness-model "test-model")
              (emacs-as-harness--conversations nil)
              (conversation (lambda () (cdar emacs-as-harness--conversations)))
              (asked nil))
         (unwind-protect
             (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Inspect this project"))
                       ((symbol-function 'emacs-as-harness--http-post) #'ignore)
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
   ```

7. In emacs-as-harness.el, put these in the place of `emacs-as-harness--raw-api-request`. The endpoint, the model, and the body are read once, before the question, so that what the user agreed to is what is used. (**BR-51: Nothing goes to another machine without the user's agreement**, Rule and Examples 1 and 2; **UI-47: The question before a provider on another machine is used**, cases 1 and 2; **UI-44: The reply where the model provider gives no answer**, case 5; **DD-20: Conversation status**, asking and running.)

   ```emacs-lisp
   ; BR-51: Nothing goes to another machine without the user's agreement, Example 1
   (defun emacs-as-harness--this-machine-p (host)
     "This machine"
     (or (member (downcase host) '("localhost" "::1"))
         (string-match-p "\\`127\\(?:\\.\\(?:25[0-5]\\|2[0-4][0-9]\\|1[0-9][0-9]\\|[1-9]?[0-9]\\)\\)\\{3\\}\\'"
                         host)))

   ; UI-47: The question before a provider on another machine is used, cases 1 and 2
   ; BR-51: Nothing goes to another machine without the user's agreement, Example 2
   (defun emacs-as-harness--agree-p (address)
     "Agree"
     (let ((use-dialog-box nil))
       (condition-case nil
           (yes-or-no-p
            (concat (plist-get address :host) " is another machine. "
                    "It can be sent any Buffer, variable, or Project file. "
                    (unless (plist-get address :tls) "The connection is not encrypted. ")
                    "Use it? "))
         ((error quit) nil))))

   ; UC-50: Get the model's answer in a Conversation, Main success scenario step 1
   ; UC-50: Get the model's answer in a Conversation, Extensions 1a and 1c
   ; UI-44: The reply where the model provider gives no answer, cases 1 to 5, 7, and 8
   ; IO-22: OpenAI-style raw API interaction messages, Format and Each field
   ; BR-9: Raw API endpoint is configurable through a defcustom, Rule
   ; BR-10: Raw API model is configurable through a defcustom, Rule
   ; BR-51: Nothing goes to another machine without the user's agreement, Rule and Examples 1 and 2
   ; DD-18: Model provider, name
   ; DD-20: Conversation status, asking and running
   (defun emacs-as-harness--raw-api-request (messages on-answer on-no-answer &optional on-status)
     "Raw API request"
     (let* ((endpoint emacs-as-harness-provider-endpoint)
            (seconds emacs-as-harness-provider-seconds)
            (body (encode-coding-string
                   (json-encode `((model . ,emacs-as-harness-model) (messages . ,messages)))
                   'utf-8))
            (address (ignore-errors (emacs-as-harness--endpoint-address endpoint)))
            (host (plist-get address :host))
            (on-status (or on-status #'ignore)))
       (if (not (or (null address)
                    (emacs-as-harness--this-machine-p host)
                    (progn
                      (funcall on-status 'asking)
                      (emacs-as-harness--agree-p address))))
           (funcall on-no-answer (format "you did not agree to use %s" host))
         (funcall on-status 'running)
         (emacs-as-harness--http-post
          endpoint "/chat/completions" body seconds
          (lambda (outcome)
            (let ((content (and (stringp outcome)
                                (emacs-as-harness--response-content outcome))))
              (if content
                  (funcall on-answer (car content))
                (funcall on-no-answer
                         (pcase outcome
                           ((pred integerp) (format "HTTP %d" outcome))
                           ('unreachable (format "cannot reach %s" endpoint))
                           ('late (format "no answer in %d seconds" seconds))
                           ('untrusted "untrusted certificate")
                           ('insecure "insecure connection")
                           (_ "unreadable answer"))))))))))
   ```

8. Put this in the place of `emacs-as-harness--start-conversation`: the request is given one function more, which keeps the status. See the tests of steps 5 and 6 pass. (**UC-50: Get the model's answer in a Conversation**, Extension 1c; **DD-20: Conversation status**, asking and running.)

   ```emacs-lisp
   ; UC-51: Inspect a project read-only, Main success scenario steps 1 and 2
   ; UC-51: Inspect a project read-only, Extension 2a
   ; UC-50: Get the model's answer in a Conversation, Main success scenario steps 1 and 4
   ; UC-50: Get the model's answer in a Conversation, Extensions 1a and 1c
   ; IO-22: OpenAI-style raw API interaction messages, Format and Each field
   ; IO-8: Canonical transcript filename, Format and Each field
   ; IO-9: Raw API session identifier generation, Format and Each field
   ; IO-47: The events an Extension can follow, Each field: type
   ; DD-20: Conversation status
   ; BR-50: A Conversation goes on only once its transcript is whole, Examples 1 and 5
   ; UI-36: The words that ask the user for a Conversation's first message
   ; BR-17: User source state changes only by a change the user approved, Example 2
   ; BR-38: Session storage root is configurable through a defcustom, Example 3
   (defun emacs-as-harness--start-conversation (project-root)
     "Start conversation"
     (let* ((session-id (emacs-as-harness--new-session-id))
            (transcript (emacs-as-harness--write-canonical-transcript
                         session-id project-root))
            (conversation (make-emacs-as-harness--conversation
                           :session-id session-id :transcript transcript
                           :status 'running))
            (messages nil))
       (unwind-protect
           (let ((text (read-string "User message: ")))
             (unless (string-blank-p text)
               (setq messages (emacs-as-harness--messages-for-user-input
                               project-root text))))
         (unless messages
           (delete-file transcript)))
       (when messages
         (let ((inhibit-quit t))
           (push (cons session-id conversation) emacs-as-harness--conversations)
           (when (apply #'emacs-as-harness--add conversation (append messages '(started)))
             (emacs-as-harness--raw-api-request
              (emacs-as-harness--conversation-messages conversation)
              (lambda (content)
                (setf (emacs-as-harness--conversation-status conversation) 'waiting)
                (emacs-as-harness--add conversation
                                       `((role . "assistant") (content . ,content))
                                       'answered))
              (lambda (reason)
                (setf (emacs-as-harness--conversation-status conversation) 'failed
                      (emacs-as-harness--conversation-reason conversation) reason)
                (emacs-as-harness--tell conversation 'failed))
              (lambda (status)
                (setf (emacs-as-harness--conversation-status conversation) status)))))
         session-id)))
   ```

9. In test/provider-end-to-end-test.el, the server may be on another machine, so have the user agree in both tests. (**BR-51: Nothing goes to another machine without the user's agreement**, Example 2.)

   ```emacs-lisp
     ; IO-22: OpenAI-style raw API interaction messages, Format
     ; ADR-5: Send provider requests asynchronously, Consequences
     (deftest provider-answers-two-requests-at-once ()
       (let ((emacs-as-harness-provider-endpoint provider-test--endpoint)
             (emacs-as-harness-model provider-test--model)
             (emacs-as-harness-provider-seconds 60)
             (ends nil))
         (cl-letf (((symbol-function 'yes-or-no-p) (lambda (_) t)))
           (dotimes (_ 2)
             (emacs-as-harness--raw-api-request
              '(((role . "user") (content . "This is a test. Reply with one word.")))
              (lambda (content) (push (provider-test--text-p content) ends))
              (lambda (reason) (push reason ends)))))
         (provider-test--wait-until (lambda () (cdr ends)))
         (assert-equal '(t t) ends "each request gets text")))
   ```

   ```emacs-lisp
     ; UC-50: Get the model's answer in a Conversation, Main success scenario steps 1 and 4
     ; IO-45: Canonical transcript message encoding, Format
     (deftest provider-answers-in-the-transcript ()
       (let* ((root (file-name-as-directory (make-temp-file "provider-test-" t)))
              (emacs-as-harness-session-root (concat root "sessions/"))
              (emacs-as-harness-provider-endpoint provider-test--endpoint)
              (emacs-as-harness-model provider-test--model)
              (emacs-as-harness-provider-seconds 60)
              (text nil))
         (unwind-protect
             (let ((transcript
                    (concat emacs-as-harness-session-root
                            (cl-letf (((symbol-function 'read-string)
                                       (lambda (&rest _) "This is a test. Reply with one word: é"))
                                      ((symbol-function 'yes-or-no-p) (lambda (_) t)))
                              (emacs-as-harness--start-conversation root))
                            ".org")))
               (provider-test--wait-until
                (lambda ()
                  (with-temp-buffer
                    (insert-file-contents transcript)
                    (setq text (buffer-string)))
                  (string-match-p ":role: assistant" text)))
               (assert-equal t (and (string-match-p
                                     ":role: user\n:content: This is a test. Reply with one word: é\n:END:\n:PROPERTIES:\n:role: assistant\n:content: .+\n:END:\n\\* Tool calls\n"
                                     text)
                                    t)
                             "the transcript holds the user's message, then an answer"))
           (delete-directory root t))))
   ```

10. Run every test: 74 pass, and 76 with EMACS_AS_HARNESS_TEST_ENDPOINT set as the knowledge base's note says. Byte-compile emacs-as-harness.el with warnings as errors, writing the compiled file outside the repository: it gives no output. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **Local Emacs test tool notes**, E-Unit, Elk, and A real server for the end-to-end tests.)
