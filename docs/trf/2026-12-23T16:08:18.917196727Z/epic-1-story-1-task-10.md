---
carried-out: 27d31010907290ac1f1202905f4b9758ca4837a4
---

1. In emacs-as-harness.el and in every file of test/, put `UC-49: Get the model's answer in a Conversation` in the place of `UC-48: Get the model's answer in a Conversation`, 16 citations in all. Its steps and extensions are the same. (**UC-49: Get the model's answer in a Conversation**.)

2. In test/raw-api-start-test.el, put this in the place of `start-test--run-command`. The command is run in ~/notes/ of a home directory of the test's own, so that the reply is seen as the harness gives it. The tests that use it still pass; `raw-api-start-tells-what-is-missing` fails where `abbreviate-file-name` is taken out of the command, and passes again once it is back. (**UI-34: The reply where there is no Project**.)

   ```emacs-lisp
   (defun start-test--run-command (project answer)
     "What the command gives, the files it left, the Conversations, and how many
   requests it made, where PROJECT is whether it is run in one and ANSWER is
   called for the first message."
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
                              (call-interactively 'emacs-as-harness-start-conversation)
                            (quit 'quit))))
               (list given
                     (and (file-directory-p emacs-as-harness-session-root)
                          (directory-files emacs-as-harness-session-root nil
                                           directory-files-no-dot-files-regexp))
                     (length emacs-as-harness--conversations)
                     requests)))
         (delete-directory home t))))
   ```

3. Add this at the end of that file, and see the test fail. (**UI-46: The reply where a function that follows events fails**; **IO-47: The events an Extension can follow**, the paragraph on the writer; **UC-49: Get the model's answer in a Conversation**, Main success scenario step 1.)

   ```emacs-lisp
   (defun start-test--messages (function)
     "What the user is told in the echo area while FUNCTION runs, in order."
     (let ((messages nil))
       (cl-letf (((symbol-function 'message)
                  (lambda (&rest arguments)
                    (push (apply #'format-message arguments) messages))))
         (funcall function))
       (reverse messages)))

   (defun start-test--fails (_)
     (error "This function fails"))

   ; UI-46: The reply where a function that follows events fails
   ; IO-47: The events an Extension can follow, the paragraph on the writer
   ; UC-49: Get the model's answer in a Conversation, Main success scenario step 1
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
   ```

4. In emacs-as-harness.el, put this in the place of `emacs-as-harness--tell`, and see the test pass. (**UI-46: The reply where a function that follows events fails**; **IO-47: The events an Extension can follow**, the paragraph on the writer; **ADR-8: Extend the harness with ordinary Emacs Lisp**, Decision.)

   ```emacs-lisp
   ; IO-47: The events an Extension can follow, Format, Each field, and the paragraph on the writer
   ; UI-46: The reply where a function that follows events fails
   ; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
   (defun emacs-as-harness--tell (conversation type)
     "Tell event"
     (run-hook-wrapped
      'emacs-as-harness-event-functions
      (lambda (function)
        (condition-case failure
            (funcall function
                     (list :type type
                           :session-id (emacs-as-harness--conversation-session-id
                                        conversation)))
          ((error quit)
           (message "%s failed: %s"
                    (if (symbolp function) function "unnamed function")
                    (error-message-string failure))))
        nil)))
   ```

5. Run every test: 67 pass, and 69 with EMACS_AS_HARNESS_TEST_ENDPOINT set as the knowledge base's note says. Byte-compile emacs-as-harness.el with warnings as errors, writing the compiled file outside the repository: it gives no output. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **Local Emacs test tool notes**, E-Unit, Elk, and A real server for the end-to-end tests.)
