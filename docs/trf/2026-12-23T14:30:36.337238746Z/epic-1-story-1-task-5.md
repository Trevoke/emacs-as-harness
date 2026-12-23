---
carried-out: a72f77a7dfbf921c0f804efe473ef20ebea453cc
---

1. In emacs-as-harness.el and test/, bring the 29 citations of a withdrawn record up to date: 12 of `UC-46` cite **UC-48: Get the model's answer in a Conversation**, 6 of `BR-41` cite **BR-43: Emacs asks the user nothing of its own accord while a model answers**, and 11 of `UI-42` cite **UI-44: The reply where the model provider gives no answer**. The sections they name are the same. (**UC-48: Get the model's answer in a Conversation**, Main success scenario steps 1 and 4 and Extension 1a; **BR-43: Emacs asks the user nothing of its own accord while a model answers**, Rule and Examples 1 to 3; **UI-44: The reply where the model provider gives no answer**, cases 1 to 4, 7, and 8.)
2. Correct these citations. In test/raw-api-request-test.el, `raw-api-request-tells-provider-cannot-be-reached` also cites **DD-17: Provider time limit defcustom**, ProviderSeconds doc comment, and `raw-api-request-reads-endpoint-address` also cites **UI-44: The reply where the model provider gives no answer**, first case. In emacs-as-harness.el, `emacs-as-harness--http-post` cites **HTTP clients for Emacs**, What asks the user about a connection, in the place of What checks the certificate of a connection. (**UI-44: The reply where the model provider gives no answer**, first case; **DD-17: Provider time limit defcustom**; **HTTP clients for Emacs**, What asks the user about a connection.)
3. Keep the answer where the transcript has CRLF line endings. Add the test below at the end of test/emacs-as-harness-test.el and see it fail; then, in `emacs-as-harness--append-message`, bind `coding-system-for-read` to `'utf-8` in the place of `'utf-8-unix`. (**IO-16: Canonical Org transcript encoding**, Each section; **UC-48: Get the model's answer in a Conversation**, Main success scenario step 4; **Emacs Lisp HTTP and JSON interfaces**, How a file's coding system is told.)

   ```emacs-lisp
   ; IO-16: Canonical Org transcript encoding, Each section: messages and tool-calls
   ; UC-48: Get the model's answer in a Conversation, Main success scenario step 4
   (deftest emacs-as-harness-append-keeps-answer-in-transcript-with-crlf ()
     (let ((transcript (make-temp-file "transcript-")))
       (unwind-protect
           (progn
             (let ((coding-system-for-write 'utf-8-dos))
               (write-region "* Messages\n* Tool calls\n" nil transcript))
             (emacs-as-harness--append-message transcript "assistant" "é")
             (assert-equal "* Messages\n:PROPERTIES:\n:role: assistant\n:content: é\n:END:\n* Tool calls\n"
                           (let ((coding-system-for-read 'utf-8-unix))
                             (with-temp-buffer
                               (insert-file-contents transcript)
                               (buffer-string)))))
         (delete-file transcript))))
   ```

4. Send AGENTS.md as it reads. Add the test below at the end of test/emacs-as-harness-test.el and see it fail for UTF-8; then, in `emacs-as-harness--messages-for-user-input`, put `(let ((coding-system-for-read 'prefer-utf-8)) ...)` around `(insert-file-contents agents-file)`. (**IO-22: OpenAI-style raw API interaction messages**, Format and Each field: content; **Emacs Lisp HTTP and JSON interfaces**, How a file's coding system is told.)

   ```emacs-lisp
   ; IO-22: OpenAI-style raw API interaction messages, Format and Each field: content
   (deftest emacs-as-harness-sends-agents-file-as-it-reads ()
     (let* ((root (file-name-as-directory (make-temp-file "project-" t)))
            (file (expand-file-name "AGENTS.md" root)))
       (unwind-protect
           (with-coding-priority '(iso-latin-1)
             (dolist (coding '(utf-8-unix iso-latin-1-unix))
               (let ((coding-system-for-write coding))
                 (write-region "café olé" nil file))
               (assert-equal "café olé"
                             (cdr (assq 'content
                                        (car (emacs-as-harness--messages-for-user-input
                                              root "x"))))
                             (format "%s" coding))))
         (delete-directory root t))))
   ```

5. Use an untrusted certificate only where the user accepted that one, and end the request where Emacs cannot finish checking. In test/raw-api-request-test.el, put the first three tests below after `raw-api-request-asks-nothing-about-insecure-connection`, and see the first two fail; the third passes on the code as it is, and keeps what it asserts. Cite **BR-42: What the user settled in Emacs about secure connections holds for the harness**, Example 3, for `raw-api-request-checks-certificates`, and Example 2 for `raw-api-request-asks-nothing-about-insecure-connection`, and put the fourth form below there before `(setq nsm-permanent-host-settings (list (append known ...)))`; it passes on the code as it is. (**BR-42: What the user settled in Emacs about secure connections holds for the harness**, Rule and Examples 1 to 3; **BR-43: Emacs asks the user nothing of its own accord while a model answers**, Rule; **UI-44: The reply where the model provider gives no answer**, cases 7 and 8.)

   ```emacs-lisp
   ; BR-42: What the user settled in Emacs about secure connections holds for the harness, Rule and Examples 1 and 3
   ; UI-44: The reply where the model provider gives no answer, case 7
   ; HTTP clients for Emacs, What asks the user about a connection
   (deftest raw-api-request-uses-only-certificate-user-accepted ()
     (raw-api-test--call-with-encrypted-server
      nil
      (lambda (endpoint port request-file)
        (cl-letf (((symbol-function 'nsm-query-user) (lambda (&rest _) "session only")))
          (delete-process (open-network-stream "other" nil "localhost" port :type 'tls)))
        (dolist (case '((medium nil) (low nil) (medium t)))
          (let ((network-security-level (car case))
                (gnutls-verify-error (cadr case)))
            (assert-equal '((answer "Inspection complete"))
                          (car (raw-api-test--send endpoint))
                          (format "the certificate the user accepted: %S" case))))
        (let ((accepted (car nsm-temporary-host-settings)))
          (dolist (known (list (plist-put (copy-sequence accepted) :fingerprints '("sha1:other"))
                               (plist-put (copy-sequence accepted) :conditions nil)))
            (setq nsm-temporary-host-settings (list known))
            (dolist (network-security-level '(medium low))
              (assert-equal '((no-answer "untrusted certificate"))
                            (car (raw-api-test--send endpoint))
                            (format "another certificate or fault, %s: %S"
                                    network-security-level known)))))
        (assert-equal 3 (cdr (assq 'requests (raw-api-test--record request-file)))
                      "nothing more was sent")
        (assert-equal 0 raw-api-test--questions "the user is asked nothing"))))
   ```

   ```emacs-lisp
   ; BR-43: Emacs asks the user nothing of its own accord while a model answers, Rule
   ; UI-44: The reply where the model provider gives no answer, case 8
   ; HTTP clients for Emacs, What asks the user about a connection
   (deftest raw-api-request-ends-where-connection-check-fails ()
     (raw-api-test--call-with-encrypted-server
      nil
      (lambda (endpoint _ request-file)
        (let ((gnutls-trustfiles (list raw-api-test--certificate)))
          (dolist (condition '(error quit))
            (let ((nsm-tls-post-check-functions
                   (list (lambda (&rest _) (signal condition nil)))))
              (assert-equal '((no-answer "insecure connection"))
                            (car (raw-api-test--send endpoint))
                            (format "Emacs's check ends in: %s" condition))))
          (assert-equal nil (raw-api-test--record request-file) "nothing was sent")))))
   ```

   ```emacs-lisp
   ; UI-44: The reply where the model provider gives no answer, first case
   ; HTTP clients for Emacs, An encrypted connection sometimes never opens
   (deftest raw-api-request-tells-checked-connection-that-closes-unreachable ()
     (let ((process (make-pipe-process :name "raw-api-test" :noquery t
                                       :plist (list 'emacs-as-harness 'unreachable))))
       (unwind-protect
           (progn
             (assert-equal process (emacs-as-harness--verify-connection
                                    (lambda (process &rest _) process)
                                    process "localhost" 443))
             (assert-equal 'unreachable (process-get process 'emacs-as-harness)))
         (delete-process process))))
   ```

   ```emacs-lisp
   (let ((network-security-level 'low))
     (assert-equal '((answer "Inspection complete"))
                   (car (raw-api-test--send endpoint))
                   "the same connection where Emacs looks less closely"))
   ```

   Then put this in the place of `emacs-as-harness--verify-connection`. The property still goes back to `unreachable` once a check has passed: a connection that never opens has passed it, and where the provider then closes that connection, the reason is that it cannot be reached. (**ADR-14: Send provider requests with an HTTP client of the harness's own**, Consequences; **HTTP clients for Emacs**, What asks the user about a connection.)

   ```emacs-lisp
   ; BR-42: What the user settled in Emacs about secure connections holds for the harness, Rule
   ; BR-43: Emacs asks the user nothing of its own accord while a model answers, Rule and Examples 1 and 2
   ; UI-44: The reply where the model provider gives no answer, cases 7 and 8
   ; HTTP clients for Emacs, What asks the user about a connection
   (defun emacs-as-harness--verify-connection (verify process host port &rest arguments)
     "Verify connection"
     (if (not (process-get process 'emacs-as-harness))
         (apply verify process host port arguments)
       (process-put process 'emacs-as-harness 'insecure)
       (condition-case nil
           (let* ((nsm-noninteractive t)
                  (status (gnutls-peer-status process))
                  (settings (nsm-host-settings (nsm-id host port))))
             (if (or (null (plist-get status :warnings))
                     (and (nsm-warnings-ok-p status settings)
                          (member (nsm-fingerprint status)
                                  (plist-get settings :fingerprints))))
                 (when (apply verify process host port arguments)
                   (process-put process 'emacs-as-harness 'unreachable)
                   process)
               (process-put process 'emacs-as-harness 'untrusted)
               nil))
         ((error quit) nil))))
   ```

6. Take the advice away when the harness is unloaded. Add the test below at the end of test/emacs-as-harness-test.el, which unloads the harness in an Emacs of its own, and see it fail; then put the function below after the `advice-add`. (**ADR-14: Send provider requests with an HTTP client of the harness's own**, Consequences; **HTTP clients for Emacs**, What asks the user about a connection.)

   ```emacs-lisp
   ; HTTP clients for Emacs, What asks the user about a connection
   (deftest emacs-as-harness-unload-takes-advice-away ()
     (assert-equal
      "nil"
      (with-temp-buffer
        (call-process (expand-file-name invocation-name invocation-directory)
                      nil '(t nil) nil "-Q" "--batch"
                      "-L" (file-name-directory (locate-library "emacs-as-harness"))
                      "--eval"
                      (prin1-to-string
                       '(progn
                          (require 'emacs-as-harness)
                          (unload-feature 'emacs-as-harness t)
                          (prin1 (advice-member-p 'emacs-as-harness--verify-connection
                                                  'nsm-verify-connection)))))
        (buffer-string))))
   ```

   ```emacs-lisp
   ; HTTP clients for Emacs, What asks the user about a connection
   (defun emacs-as-harness-unload-function ()
     "Unload"
     (advice-remove 'nsm-verify-connection #'emacs-as-harness--verify-connection)
     nil)
   ```

7. Run the tests three times with `../e-unit.el/elk/elk test` from the repository's root, with HOME set to an empty directory: 55 pass each time, in about 40 seconds; and once with EMACS_AS_HARNESS_TEST_ENDPOINT set as the knowledge base's note says: 57 pass. Byte-compile emacs-as-harness.el with warnings as errors, writing the compiled file outside the repository: it gives no output. Search it and test/ for `UC-46`, `BR-41`, and `UI-42`, each as a whole word: none is found. Where the code is broken on purpose to see a test fail, run Emacs under `trap '' PIPE`. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **Local Emacs test tool notes**, E-Unit, Elk, and A real server for the end-to-end tests; **HTTP clients for Emacs**, What asks the user about a connection.)
