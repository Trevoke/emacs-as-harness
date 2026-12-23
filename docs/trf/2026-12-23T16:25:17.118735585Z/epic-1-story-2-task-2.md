---
carried-out: c51e43379bfa9032cc7a46c1f562abab78cddd08
---

This task decides what leaves the user's machine without a question, and writes a file the user may edit. Whether an endpoint may be used is told by `emacs-as-harness--may-use-p`, which knows nothing of how a request is sent, and says no of an endpoint without an address.

1. No test may reach the file of agreements of whoever runs it. In test/raw-api-request-test.el, put these in the place of `raw-api-test--call-with-question` and `raw-api-request-tells-provider-cannot-be-reached`. (**IO-36: Where agreements to providers are kept**, Format.)

   ```emacs-lisp
   (defvar raw-api-test--home nil
     "The home directory of the test's own, where there is one.")

   (defun raw-api-test--call-with-home (function)
     "Call FUNCTION with the path of the file of agreements, in a home directory of
   the test's own: the one there is, or one made for the call."
     (let* ((made (unless raw-api-test--home (make-temp-file "raw-api-home-" t)))
            (raw-api-test--home (or raw-api-test--home made))
            (process-environment (cons (concat "HOME=" raw-api-test--home)
                                       process-environment)))
       (unwind-protect
           (funcall function (concat raw-api-test--home
                                     "/.emacs.d/emacs-as-harness/agreed-providers"))
         (when made (delete-directory made t)))))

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
         (raw-api-test--call-with-home
          (lambda (_)
            (emacs-as-harness--raw-api-request
             '(((role . "user") (content . "Inspect this project")))
             #'ignore (lambda (reason) (push reason reasons))))))
       (list questions sent reasons)))
   ```

   ```emacs-lisp
   ; UI-44: The reply where the model provider gives no answer, first case
   ; DD-17: Provider time limit defcustom, ProviderSeconds doc comment
   (deftest raw-api-request-tells-provider-cannot-be-reached ()
     (raw-api-test--call-with-home
      (lambda (_)
        (cl-letf (((symbol-function 'yes-or-no-p) (lambda (_) t)))
          (dolist (endpoint '("http://127.0.0.1:1/v1" "http://no-such-host.invalid/v1"
                              "ftp://127.0.0.1:1/v1" "127.0.0.1:1/v1" ""))
            (assert-equal (list (list 'no-answer (concat "cannot reach " endpoint)))
                          (car (raw-api-test--ask nil nil endpoint))
                          (format "the request ends once, unreachable: %s" endpoint)))
          (let ((emacs-as-harness-provider-seconds 1))
            (assert-equal '((no-answer "cannot reach http://no-such-host.invalid/v1"))
                          (car (raw-api-test--ask nil nil "http://no-such-host.invalid/v1"))
                          "an unknown host is told before the time limit"))))))
   ```

   In test/raw-api-start-test.el, bind this in `raw-api-start-keeps-message-where-user-does-not-agree`, after `root` in its `let*`; and in test/provider-end-to-end-test.el, in the same place in `provider-answers-in-the-transcript`:

   ```emacs-lisp
   (process-environment (cons (concat "HOME=" root) process-environment))
   ```

   Put this in the place of `provider-answers-two-requests-at-once`:

   ```emacs-lisp
     ; IO-22: OpenAI-style raw API interaction messages, Format
     ; ADR-5: Send provider requests asynchronously, Consequences
     (deftest provider-answers-two-requests-at-once ()
       (let* ((home (make-temp-file "provider-test-" t))
              (process-environment (cons (concat "HOME=" home) process-environment))
              (emacs-as-harness-provider-endpoint provider-test--endpoint)
              (emacs-as-harness-model provider-test--model)
              (emacs-as-harness-provider-seconds 60)
              (ends nil))
         (unwind-protect
             (progn
               (cl-letf (((symbol-function 'yes-or-no-p) (lambda (_) t)))
                 (dotimes (_ 2)
                   (emacs-as-harness--raw-api-request
                    '(((role . "user") (content . "This is a test. Reply with one word.")))
                    (lambda (content) (push (provider-test--text-p content) ends))
                    (lambda (reason) (push reason ends)))))
               (provider-test--wait-until (lambda () (cdr ends)))
               (assert-equal '(t t) ends "each request gets text"))
           (delete-directory home t))))
   ```

2. Add these at the end of test/raw-api-request-test.el, and see the three tests fail. (**BR-51: Nothing goes to another machine without the user's agreement**, Rule and Examples 3, 4, and 7; **IO-36: Where agreements to providers are kept**; **BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule.)

   ```emacs-lisp
   (defun raw-api-test--asked-p (endpoint &optional answer)
     "Whether the user is asked about ENDPOINT, where ANSWER is the answer."
     (let ((given (raw-api-test--call-with-question endpoint (lambda () answer))))
       (assert-equal (and (or answer (null (car given))) (list (list endpoint "test-model")))
                     (nth 1 given))
       (and (car given) t)))

   ; BR-51: Nothing goes to another machine without the user's agreement, Examples 3, 4, and 7
   ; IO-36: Where agreements to providers are kept, Format and the paragraph on the writer
   (deftest raw-api-request-keeps-agreement-until-withdrawn ()
     (raw-api-test--call-with-home
      (lambda (file)
        (let ((one "https://api.example.com/v1") (other "https://api.example.com/v2"))
          (assert-equal t (raw-api-test--asked-p one))
          (assert-equal nil (file-exists-p file) "no agreement is kept where none is given")
          (assert-equal t (raw-api-test--asked-p one t))
          (assert-equal nil (raw-api-test--asked-p one))
          (assert-equal t (raw-api-test--asked-p other t))
          (assert-equal nil (raw-api-test--asked-p one) "changed back")
          (assert-equal (concat one "\n" other "\n") (raw-api-test--file-string file))
          (write-region (concat other "\n") nil file nil 'quiet)
          (assert-equal t (raw-api-test--asked-p one) "its line is removed")
          (assert-equal nil (raw-api-test--asked-p other))))))

   ; IO-36: Where agreements to providers are kept, Format and Each field
   ; BR-51: Nothing goes to another machine without the user's agreement, Rule
   (deftest raw-api-request-reads-agreements-edited-by-hand ()
     (raw-api-test--call-with-home
      (lambda (file)
        (make-directory (file-name-directory file) t)
        (dolist (case '((nil "https://a.example/v1")
                        (nil "https://b.example/v1\r\nhttps://a.example/v1\r\n")
                        (nil "\n\xff\nhttps://a.example/v1\nwork\n")
                        (t "")
                        (t "a.example\n")
                        (t "#https://a.example/v1\n")
                        (t "https://a.example/v1/\nhttps://a.example/v10\nHTTPS://a.example/v1\n")))
          (let ((coding-system-for-write 'no-conversion))
            (write-region (cadr case) nil file nil 'quiet))
          (assert-equal (car case) (raw-api-test--asked-p "https://a.example/v1")
                        (format "%S" (cadr case)))))))

   ; IO-36: Where agreements to providers are kept, the paragraph on the writer
   ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
   (deftest raw-api-request-keeps-the-other-agreements ()
     (raw-api-test--call-with-home
      (lambda (file)
        (make-directory (file-name-directory file) t)
        (let ((text (string-to-multibyte
                     "https://b.example/v1\r\n\xff\r\nhttps://c.example/v1"))
              (one "https://a.example/v1")
              (coding-system-for-write 'no-conversion)
              (coding-system-for-read 'no-conversion))
          (write-region text nil file nil 'quiet)
          (let ((buffer (find-file-noselect file)))
            (unwind-protect
                (progn
                  (with-current-buffer buffer (insert "not saved"))
                  (write-region text nil file nil 'quiet)
                  (set-file-times file (time-add nil 60))
                  (cl-letf (((symbol-function 'userlock--ask-user-about-supersession-threat)
                             (lambda (&rest _) (error "Emacs asks about the open file"))))
                    (assert-equal t (raw-api-test--asked-p one t))))
              (with-current-buffer buffer (set-buffer-modified-p nil))
              (kill-buffer buffer)))
          (assert-equal (concat text "\n" one "\n") (raw-api-test--file-string file))
          (assert-equal (list file) (directory-files (file-name-directory file) t "[a-z]"))
          (emacs-as-harness--keep-agreement one)
          (assert-equal (concat text "\n" one "\n") (raw-api-test--file-string file)
                        "an agreement is there once, so that one line withdraws it")
          (set-file-modes file 0)
          (assert-equal t (raw-api-test--asked-p one t) "the file cannot be read")
          (set-file-modes file #o600)
          (assert-equal (concat text "\n" one "\n") (raw-api-test--file-string file)
                        "what cannot be read is not written over")))))
   ```

3. In emacs-as-harness.el, have `emacs-as-harness--replace-file` make a file that is not there yet, which then only the user can read: put this in the place of `(set-file-modes new (file-modes file))`. (**IO-36: Where agreements to providers are kept**, the paragraph on the writer.)

   ```emacs-lisp
   (when-let* ((modes (file-modes file)))
     (set-file-modes new modes))
   ```

4. Put these above `emacs-as-harness--raw-api-request`. The agreement is added to what the file holds, byte for byte, and a file that cannot be read is not written. An error in keeping it is passed over here; task 3 tells the user. (**IO-36: Where agreements to providers are kept**; **BR-51: Nothing goes to another machine without the user's agreement**, Rule and Examples 1 to 4 and 7; **UC-50: Get the model's answer in a Conversation**, Extension 1c; **BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule.)

   ```emacs-lisp
   ; IO-36: Where agreements to providers are kept, Format
   (defconst emacs-as-harness--agreements "~/.emacs.d/emacs-as-harness/agreed-providers"
     "Agreements")

   ; IO-36: Where agreements to providers are kept, Format and Each field
   ; BR-51: Nothing goes to another machine without the user's agreement, Rule and Examples 3, 4, and 7
   (defun emacs-as-harness--agreed-p (endpoint)
     "Agreed"
     (ignore-errors
       (with-temp-buffer
         (let ((coding-system-for-read 'utf-8-unix))
           (insert-file-contents emacs-as-harness--agreements))
         (member endpoint (split-string (buffer-string) "\r?\n")))))

   ; IO-36: Where agreements to providers are kept, Format and the paragraph on the writer
   ; UC-50: Get the model's answer in a Conversation, Extension 1c
   ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
   ; Emacs Lisp HTTP and JSON interfaces, What asks the user about a file another holds
   (defun emacs-as-harness--keep-agreement (endpoint)
     "Keep agreement"
     (unless (emacs-as-harness--agreed-p endpoint)
       (let ((coding-system-for-read 'utf-8-unix)
             (coding-system-for-write 'utf-8-unix)
             (file (file-truename emacs-as-harness--agreements)))
         (make-directory (file-name-directory file) t)
         (with-temp-buffer
           (when (file-exists-p file)
             (insert-file-contents file))
           (goto-char (point-max))
           (unless (bolp) (insert "\n"))
           (insert endpoint "\n")
           (emacs-as-harness--replace-file file)))))

   ; BR-51: Nothing goes to another machine without the user's agreement, Rule and Examples 1 to 4 and 7
   ; UC-50: Get the model's answer in a Conversation, Extension 1c
   ; DD-20: Conversation status, asking
   (defun emacs-as-harness--may-use-p (endpoint on-status)
     "May use"
     (when-let* ((address (ignore-errors (emacs-as-harness--endpoint-address endpoint))))
       (or (emacs-as-harness--this-machine-p (plist-get address :host))
           (emacs-as-harness--agreed-p endpoint)
           (progn
             (funcall on-status 'asking)
             (when (emacs-as-harness--agree-p address)
               (ignore-errors (emacs-as-harness--keep-agreement endpoint))
               t)))))
   ```

5. Put this in the place of `emacs-as-harness--raw-api-request`, and see the tests of step 2 pass. (**BR-51: Nothing goes to another machine without the user's agreement**, Rule; **UC-50: Get the model's answer in a Conversation**, Extension 1c.)

   ```emacs-lisp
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
            (on-status (or on-status #'ignore)))
       (if (and address (not (emacs-as-harness--may-use-p endpoint on-status)))
           (funcall on-no-answer
                    (format "you did not agree to use %s" (plist-get address :host)))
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

6. Run every test: 77 pass, and 79 with EMACS_AS_HARNESS_TEST_ENDPOINT set as the knowledge base's note says; no `agreed-providers` file has come or changed under the home directory of whoever runs them. Byte-compile emacs-as-harness.el with warnings as errors, writing the compiled file outside the repository: it gives no output. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **Local Emacs test tool notes**, E-Unit, Elk, and A real server for the end-to-end tests.)
