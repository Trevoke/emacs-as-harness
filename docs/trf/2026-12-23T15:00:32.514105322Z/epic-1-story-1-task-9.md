---
carried-out: 1775ceb4f6d006eb1d328c3705804d43c7537241
---

An answer that has not come when the harness is unloaded is lost with its Conversation; the user's message stays in the canonical transcript.

1. In test/raw-api-request-test.el, have `raw-api-test--send` see that a request that has ended is no longer held as under way, and add the test below at the end of the file. It unloads the harness in an Emacs of its own, with one request connecting, one before its handshake, and one that has just ended, beside another package's connection and timer. See it fail. (**ADR-14: Send provider requests with an HTTP client of the harness's own**, Decision and Consequences; **BR-42: What the user settled in Emacs about secure connections holds for the harness**, Example 3; **BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule.)

   ```emacs-lisp
   (defun raw-api-test--send (endpoint &optional observe)
     "What the two functions were called with, and what OBSERVE returned."
     (let ((processes (process-list))
           (timers (raw-api-test--timers))
           (requests emacs-as-harness--requests)
           (ends nil)
           (emacs-as-harness-provider-endpoint endpoint)
           (emacs-as-harness-model (or emacs-as-harness-model "test-model")))
       (emacs-as-harness--raw-api-request
        '(((role . "user") (content . "Inspect this project")))
        (lambda (content) (push (list 'answer content) ends))
        (lambda (reason) (push (list 'no-answer reason) ends)))
       (assert-equal nil ends "nothing has come when the request returns")
       (raw-api-test--wait-until (lambda () ends)
                                 (+ 4 (min 6 emacs-as-harness-provider-seconds)))
       (let ((observed (and observe (funcall observe))))
         (assert-equal nil (seq-difference (process-list) processes)
                       "the request leaves no process")
         (assert-equal nil (seq-difference (raw-api-test--timers) timers)
                       "the request leaves no timer")
         (assert-equal nil (seq-difference emacs-as-harness--requests requests)
                       "the request is no longer under way")
         (list ends observed))))
   ```

   ```emacs-lisp
   ; BR-42: What the user settled in Emacs about secure connections holds for the harness, Example 3
   ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
   ; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision and Consequences
   (deftest raw-api-request-ends-where-harness-is-unloaded ()
     (assert-equal
      "(3 (\"other\") (other))"
      (with-temp-buffer
        (call-process
         (expand-file-name invocation-name invocation-directory)
         nil t nil "-Q" "--batch"
         "-L" (file-name-directory (locate-library "emacs-as-harness"))
         "--eval"
         (prin1-to-string
          '(progn
             (require 'emacs-as-harness)
             (setq timer-list nil)
             (defalias 'other #'ignore)
             (run-at-time 60 nil 'other)
             (let* ((server (make-network-process :name "other" :server t :noquery t
                                                  :host "127.0.0.1" :service t))
                    (port (process-contact server :service)))
               (dolist (endpoint (list (format "http://127.0.0.1:%d/v1" port)
                                       (format "https://127.0.0.1:%d/v1" port)
                                       "no address"))
                 (emacs-as-harness--http-post endpoint "" "{}" 60 #'ignore))
               (let ((requests (length emacs-as-harness--requests)))
                 (unload-feature 'emacs-as-harness t)
                 (prin1 (list requests
                              (mapcar #'process-name (process-list))
                              (mapcar #'timer--function timer-list))))))))
        (buffer-string))))
   ```

2. In emacs-as-harness.el, put this in the place of `emacs-as-harness-unload-function`. (**ADR-14: Send provider requests with an HTTP client of the harness's own**, Decision and Consequences; **BR-42: What the user settled in Emacs about secure connections holds for the harness**, Rule and Example 3; **BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule; **HTTP clients for Emacs**, What asks the user about a connection.)

   ```emacs-lisp
   ; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision
   (defvar emacs-as-harness--requests nil
     "Functions that end the requests under way")

   ; BR-42: What the user settled in Emacs about secure connections holds for the harness, Rule and Example 3
   ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
   ; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision and Consequences
   ; HTTP clients for Emacs, What asks the user about a connection
   (defun emacs-as-harness-unload-function ()
     "Unload"
     (mapc #'funcall emacs-as-harness--requests)
     (advice-remove 'nsm-verify-connection #'emacs-as-harness--verify-connection)
     nil)
   ```

3. In `emacs-as-harness--http-post`, put these two in the place of `end`, and `(push stop emacs-as-harness--requests)` as the first form of the `let*`'s body, before the `condition-case`. The timer that gives the outcome is among those cancelled, since the function it calls is gone too. See the test pass. (**ADR-14: Send provider requests with an HTTP client of the harness's own**, Decision.)

   ```emacs-lisp
            (stop (lambda ()
                    (setq ended t)
                    (mapc #'cancel-timer timers)
                    (funcall disconnect)))
            (end (lambda (outcome)
                   (unless ended
                     (funcall stop)
                     (setq timers
                           (list (run-at-time
                                  0 nil
                                  (lambda ()
                                    (setq emacs-as-harness--requests
                                          (delq stop emacs-as-harness--requests))
                                    (save-match-data (funcall on-end outcome)))))))))
   ```

4. Run every test: 66 pass, and 68 with EMACS_AS_HARNESS_TEST_ENDPOINT set as the knowledge base's note says. Byte-compile emacs-as-harness.el with warnings as errors, writing the compiled file outside the repository: it gives no output. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **Local Emacs test tool notes**, E-Unit, Elk, and A real server for the end-to-end tests.)
