---
carried-out: 0080b515bc0c8535c5c837e42964388f7831139c
---

1. In emacs-as-harness.el and test/, bring the 31 citations of a withdrawn record up to date: `UC-44` cites **UC-46: Get the model's answer in a Conversation**, `BR-37` cites **BR-39: Nothing goes to another machine without the user's agreement**, `UI-38` cites **UI-42: The reply where the model provider gives no answer**, and `IO-26` cites **IO-45: Canonical transcript message encoding**. The sections they name are the same, and nothing else in them changes. (**UC-46: Get the model's answer in a Conversation**, Main success scenario steps 1 and 4 and Extension 1a; **BR-39: Nothing goes to another machine without the user's agreement**, Rule and Example 6; **UI-42: The reply where the model provider gives no answer**, cases 1 to 4; **IO-45: Canonical transcript message encoding**, Format and Each field.)
2. In test/raw-api-request-test.el, add these citations to tests that lack them: **UI-42: The reply where the model provider gives no answer**, cases 2 to 4, and **DD-17: Provider time limit defcustom**, ProviderSeconds doc comment, to `raw-api-request-ends-before-connection-closes`; **UI-42: The reply where the model provider gives no answer**, case 4, and **DD-17: Provider time limit defcustom**, ProviderSeconds doc comment, to `raw-api-request-ends-once-where-server-does-not-read`. Remove `raw-api-request-reads-large-response-in-time`, with its citations. Removed because no record gives the bound it asserts, and `raw-api-request-reads-response-split-at-any-byte` asserts all else it did. (**UI-42: The reply where the model provider gives no answer**, cases 2 to 4; **DD-17: Provider time limit defcustom**.)
3. Write the transcript in UTF-8. Add the test below at the end of test/emacs-as-harness-test.el, which requires `cl-lib` for it, and see it fail. Then, in `emacs-as-harness--write-canonical-transcript`, bind `coding-system-for-write` to `'utf-8-unix` in its `let*`, after `path`; and in `emacs-as-harness--append-message`, put a `let` around its `with-temp-buffer` that binds `coding-system-for-read` and `coding-system-for-write` to `'utf-8-unix`. Cite `IO-45: Canonical transcript message encoding, Format` beside the first, and `BR-41: Getting an answer asks the user only the harness's own questions, Example 3` beside the second. (**IO-45: Canonical transcript message encoding**, Format; **BR-41: Getting an answer asks the user only the harness's own questions**, Example 3; **Emacs Lisp HTTP and JSON interfaces**, What asks the user for a coding system.)

   ```emacs-lisp
   ; IO-45: Canonical transcript message encoding, Format
   ; BR-41: Getting an answer asks the user only the harness's own questions, Example 3
   (deftest emacs-as-harness-transcript-is-utf-8 ()
     (let* ((emacs-as-harness-session-root
             (file-name-as-directory (make-temp-file "transcript-" t)))
            (questions 0)
            (content "é — 😀"))
       (unwind-protect
           (cl-letf (((default-value 'buffer-file-coding-system) 'latin-1)
                     ((symbol-function 'select-safe-coding-system)
                      (lambda (&rest _) (setq questions (1+ questions)) 'latin-1)))
             (let* ((coding-system-for-read 'latin-1)
                    (transcript (emacs-as-harness--write-canonical-transcript
                                 "ses_123" "/tmp/é😀/")))
               (dotimes (_ 2)
                 (emacs-as-harness--append-message transcript "assistant" content))
               (assert-equal 0 questions "Emacs asks for no coding system")
               (assert-equal
                (let ((drawer (concat ":PROPERTIES:\n:role: assistant\n:content: "
                                      content "\n:END:\n")))
                  (concat "#+TITLE: Conversation\n#+PROJECT: /tmp/é😀/\n* Messages\n"
                          drawer drawer "* Tool calls\n* Approvals\n* Branches\n"))
                (let ((coding-system-for-read 'utf-8-unix))
                  (with-temp-buffer
                    (insert-file-contents transcript)
                    (buffer-string)))
                "the transcript is UTF-8")))
         (delete-directory emacs-as-harness-session-root t))))
   ```

4. Append to a transcript that the user has open without a question of Emacs's. Add the test below at the end of test/emacs-as-harness-test.el and see it fail; then have `emacs-as-harness--append-message` give `write-region`, after `transcript`, the arguments `nil nil (concat transcript ".append")`: the last is the name it locks, and no Buffer visits a file of that name. Beside it, cite `BR-41: Getting an answer asks the user only the harness's own questions, Rule and Example 3` in the place of Example 3 alone, and `Emacs Lisp HTTP and JSON interfaces, What asks the user about a file another holds`. (**BR-41: Getting an answer asks the user only the harness's own questions**, Rule; **UC-46: Get the model's answer in a Conversation**, Main success scenario step 4; **Emacs Lisp HTTP and JSON interfaces**, What asks the user about a file another holds.)

   ```emacs-lisp
   ; BR-41: Getting an answer asks the user only the harness's own questions, Rule
   ; UC-46: Get the model's answer in a Conversation, Main success scenario step 4
   (deftest emacs-as-harness-append-asks-nothing-about-open-transcript ()
     (let* ((emacs-as-harness-session-root
             (file-name-as-directory (make-temp-file "transcript-" t)))
            (transcript (emacs-as-harness--write-canonical-transcript "ses_123" "/p/"))
            (lock (expand-file-name ".#ses_123.org" (file-name-directory transcript)))
            (buffer (find-file-noselect transcript))
            (create-lockfiles t)
            (questions nil))
       (unwind-protect
           (cl-letf (((symbol-function 'userlock--ask-user-about-supersession-threat)
                      (lambda (&rest _) (push 'changed questions)))
                     ((symbol-function 'ask-user-about-lock)
                      (lambda (&rest _) (push 'locked questions) t)))
             (dotimes (_ 2)
               (emacs-as-harness--append-message transcript "assistant" "x"))
             (make-symbolic-link "someone@elsewhere.1:1" lock)
             (emacs-as-harness--append-message transcript "assistant" "x")
             (assert-equal nil questions "Emacs asks nothing about the transcript")
             (assert-equal "someone@elsewhere.1:1" (file-symlink-p lock)
                           "the other Emacs's lock is left alone")
             (assert-equal 3 (with-temp-buffer
                               (insert-file-contents transcript)
                               (count-matches "^:role: assistant$"))
                           "each message is appended"))
         (kill-buffer buffer)
         (delete-directory emacs-as-harness-session-root t))))
   ```

5. Give no address to an endpoint whose port is none. Add `"http://127.0.0.1:0/v1"` and `"http://127.0.0.1:65536/v1"` to the endpoints without one in `raw-api-request-reads-endpoint-address`, see it fail, and have `emacs-as-harness--endpoint-address` give an address only where the port, or the one the scheme gives, is from 1 to 65535. (**IO-22: OpenAI-style raw API interaction messages**, Each field: endpoint; **UI-42: The reply where the model provider gives no answer**, first case.)
6. Tell of an unknown host within a time limit of 1 second. Add the form below at the end of `raw-api-request-tells-provider-cannot-be-reached` and see it fail; then have the limit's timer in `emacs-as-harness--http-post` look at the process first. (**UI-42: The reply where the model provider gives no answer**, first case; **DD-17: Provider time limit defcustom**, ProviderSeconds doc comment.)

   ```emacs-lisp
   (let ((emacs-as-harness-provider-seconds 1))
     (assert-equal '((no-answer "cannot reach http://no-such-host.invalid/v1"))
                   (car (raw-api-test--ask nil nil "http://no-such-host.invalid/v1"))
                   "an unknown host is told before the time limit"))
   ```

   ```emacs-lisp
   (run-at-time seconds nil
                (lambda ()
                  (when (eq (process-status process) 'failed)
                    (funcall closed))
                  (funcall end 'late)))
   ```

7. In test/raw_api_server.py, have the mode `tls FILE [SECONDS]` hold each handshake back for SECONDS, and have the record of a request hold how many connections were made, as `connections`. Add `connections = 0` and `context = None` after `requests = 0`, put the two methods below above `do_POST`, add `"connections": connections` to the record, and take out the line that wraps `server.socket`, since each connection now shakes hands in its own thread. The tests that are there pass on it as they are. (**ADR-14: Send provider requests with an HTTP client of the harness's own**, Decision; **Local Emacs test tool notes**, A test waits for an asynchronous answer.)

   ```python
       def setup(self):
           global connections
           with lock:
               connections += 1
           if context:
               time.sleep(float(arguments[1]) if arguments[1:] else 0)
               self.request = context.wrap_socket(self.request, server_side=True)
           super().setup()

       def finish(self):
           super().finish()
           self.connection.close()
   ```

8. In test/raw-api-request-test.el, put what is below in the place of `raw-api-request-checks-certificates`, and see the first two tests fail. The third passes on the code as it is; see it fail with `(when t` for one run in the place of `(when (gnutls-peer-status process)`, which is what kept a slow connection from being left alone unseen. (**BR-41: Getting an answer asks the user only the harness's own questions**, Rule and Examples 1 and 2; **UI-42: The reply where the model provider gives no answer**, cases 7 and 8; **ADR-14: Send provider requests with an HTTP client of the harness's own**, Decision and Consequences; **HTTP clients for Emacs**, What asks the user about a connection.)

   ```emacs-lisp
   (defvar raw-api-test--questions 0)

   (defconst raw-api-test--certificate
     (expand-file-name "raw_api_server.pem" raw-api-test--directory))

   (defun raw-api-test--call-with-encrypted-server (server-args function)
     "Call FUNCTION with an https endpoint, its port, and the file of requests."
     (raw-api-test--call-with-server
      (append (list "tls" raw-api-test--certificate) server-args)
      (lambda (endpoint request-file)
        (let ((noninteractive nil)
              (nsm-settings-file (make-temp-name "/tmp/opencode/raw-api-nsm-"))
              (nsm-permanent-host-settings nil)
              (nsm-temporary-host-settings nil))
          (cl-letf (((symbol-function 'nsm-query-user)
                     (lambda (&rest _)
                       (setq raw-api-test--questions (1+ raw-api-test--questions))
                       "no")))
            (setq raw-api-test--questions 0)
            (funcall function
                     (replace-regexp-in-string "http://127.0.0.1" "https://localhost" endpoint)
                     (string-to-number (nth 2 (split-string endpoint "[:/]+")))
                     request-file))))))

   ; UI-42: The reply where the model provider gives no answer, case 7
   ; BR-41: Getting an answer asks the user only the harness's own questions, Rule
   ; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
   ; HTTP clients for Emacs, What asks the user about a connection
   (deftest raw-api-request-checks-certificates ()
     (raw-api-test--call-with-encrypted-server
      nil
      (lambda (endpoint port request-file)
        (dolist (case '((medium nil) (low nil) (medium t)))
          (let ((network-security-level (car case))
                (gnutls-verify-error (cadr case)))
            (assert-equal '((no-answer "untrusted certificate"))
                          (car (raw-api-test--send endpoint))
                          (format "a certificate Emacs does not trust: %S" case))))
        (let ((gnutls-trustfiles (list raw-api-test--certificate)))
          (assert-equal '((no-answer "untrusted certificate"))
                        (car (raw-api-test--send (format "https://127.0.0.1:%d/v1" port)))
                        "a certificate of another host")
          (assert-equal nil (raw-api-test--record request-file) "nothing was sent")
          (assert-equal '((answer "Inspection complete"))
                        (car (raw-api-test--send endpoint))
                        "a trusted certificate is answered over"))
        (assert-equal 0 raw-api-test--questions "the user is asked nothing"))))

   ; BR-41: Getting an answer asks the user only the harness's own questions, Examples 1 and 2
   ; UI-42: The reply where the model provider gives no answer, case 8
   ; HTTP clients for Emacs, What asks the user about a connection
   (deftest raw-api-request-asks-nothing-about-insecure-connection ()
     (raw-api-test--call-with-encrypted-server
      nil
      (lambda (endpoint port request-file)
        (let* ((gnutls-trustfiles (list raw-api-test--certificate))
               (known (list :id (nsm-id "localhost" port) :fingerprints '("sha1:other"))))
          (setq nsm-permanent-host-settings (list known))
          (assert-equal '((no-answer "insecure connection"))
                        (car (raw-api-test--send endpoint))
                        "a certificate that is not the one Emacs knows")
          (assert-equal nil (raw-api-test--record request-file) "nothing was sent")
          (assert-equal 0 raw-api-test--questions "the user is asked nothing")
          (ignore-errors
            (delete-process (open-network-stream "emacs-as-harness" nil "localhost" port
                                                 :type 'tls)))
          (assert-equal 1 raw-api-test--questions
                        "Emacs asks about a connection that is not the harness's")
          (setq nsm-permanent-host-settings
                (list (append known '(:conditions (:same-cert)))))
          (assert-equal '((answer "Inspection complete"))
                        (car (raw-api-test--send endpoint))
                        "a connection the user accepted for good is answered over")
          (assert-equal 1 raw-api-test--questions "the user is asked nothing more")))))

   ; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision
   ; HTTP clients for Emacs, An encrypted connection sometimes never opens
   (deftest raw-api-request-leaves-slow-connection-alone ()
     (raw-api-test--call-with-encrypted-server
      '("2.3")
      (lambda (endpoint _ request-file)
        (let ((gnutls-trustfiles (list raw-api-test--certificate)))
          (assert-equal '((answer "Inspection complete"))
                        (car (raw-api-test--send endpoint)))
          (assert-equal 1 (cdr (assq 'connections (raw-api-test--record request-file)))
                        "one connection is made")))))
   ```

9. In emacs-as-harness.el, settle what Emacs would ask about a connection without the user. (**BR-41: Getting an answer asks the user only the harness's own questions**, Rule and Examples 1 and 2; **UI-42: The reply where the model provider gives no answer**, cases 7 and 8; **UC-46: Get the model's answer in a Conversation**, Main success scenario step 1 and Extension 1a; **ADR-14: Send provider requests with an HTTP client of the harness's own**, Consequences; **HTTP clients for Emacs**, What asks the user about a connection.)
   - Put the function and the advice below above `emacs-as-harness--http-post`. The advice acts only on a process that has the property `emacs-as-harness`, which holds the outcome of a connection that does not open. It is set before nsm is called, since nsm deletes the process it refuses and the sentinel runs at once.

     ```emacs-lisp
     ; BR-41: Getting an answer asks the user only the harness's own questions, Rule and Examples 1 and 2
     ; UI-42: The reply where the model provider gives no answer, cases 7 and 8
     ; HTTP clients for Emacs, What asks the user about a connection
     (defun emacs-as-harness--verify-connection (verify process host port &rest arguments)
       "Verify connection"
       (if (not (process-get process 'emacs-as-harness))
           (apply verify process host port arguments)
         (let* ((nsm-noninteractive t)
                (trusted (nsm-warnings-ok-p (gnutls-peer-status process)
                                            (nsm-host-settings (nsm-id host port)))))
           (process-put process 'emacs-as-harness (if trusted 'insecure 'untrusted))
           (when (and trusted (apply verify process host port arguments))
             (process-put process 'emacs-as-harness 'unreachable)
             process))))

     (advice-add 'nsm-verify-connection :around #'emacs-as-harness--verify-connection)
     ```

   - In `emacs-as-harness--http-post`, give `make-network-process` the argument `:plist (list 'emacs-as-harness 'unreachable)`, and have `closed` end a request whose connection never opened with that property.

     ```emacs-lisp
     (closed (lambda ()
               (funcall end (if opened
                                (funcall reader nil)
                              (process-get process 'emacs-as-harness)))))
     ```

   - Make the parameters of an encrypted connection without `:verify-error`, as below: gnutls would refuse a certificate the user has accepted for good before nsm could tell, and with no reason of its own.

     ```emacs-lisp
     :tls-parameters
     (when (plist-get address :tls)
       (let ((gnutls-verify-error nil))
         (cons 'gnutls-x509pki
               (gnutls-boot-parameters :type 'gnutls-x509pki
                                       :hostname host))))
     ```

   - In `emacs-as-harness--raw-api-request`, give the outcome `untrusted` the reason "untrusted certificate" and `insecure` the reason "insecure connection", and cite cases 1 to 4, 7, and 8 of **UI-42: The reply where the model provider gives no answer**.
10. Run the tests three times with `../e-unit.el/elk/elk test` from the repository's root: 49 pass each time, in about 30 seconds; and once with EMACS_AS_HARNESS_TEST_ENDPOINT set as the knowledge base's note says: 51 pass. Byte-compile emacs-as-harness.el with warnings as errors, writing the compiled file outside the repository: it gives no output. Search it and test/ for `UC-44`, `BR-37`, `UI-38`, and `IO-26`, each as a whole word: none is found. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **Local Emacs test tool notes**, E-Unit, Elk, and A real server for the end-to-end tests.)
