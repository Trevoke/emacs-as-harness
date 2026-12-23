---
carried-out: 2d6a2fbec0917a62079d52db735b8bcf93d01723
---

1. Add these at the end of test/raw-api-start-test.el, and see both fail. (**UI-45: The notice that a Conversation has its answer, or gets none**; **UC-49: Get the model's answer in a Conversation**, Main success scenario step 4 and Extensions 1a and 4b.)

   ```emacs-lisp
   ; UI-45: The notice that a Conversation has its answer, or gets none
   ; UC-49: Get the model's answer in a Conversation, Main success scenario step 4 and Extensions 1a and 4b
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
                             (lambda () (funcall (nth end request) given))))))))))

   ; UI-45: The notice that a Conversation has its answer, or gets none, the first message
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
                          (emacs-as-harness--notice
                           (make-emacs-as-harness--conversation
                            :transcript "/home/someone/ses_123.org"
                            :messages `(((role . "system") (content . "Rules"))
                                        ((role . "user") (content . ,(car case)))
                                        ((role . "assistant") (content . "Done"))
                                        ((role . "user") (content . "Go on"))))
                           'answered)))))))
   ```

2. In emacs-as-harness.el, put these in the place of `emacs-as-harness--tell`, and see both pass. The notice is given before the functions that follow events are run. The clause of **UI-45: The notice that a Conversation has its answer, or gets none** on the selected window is left for epic 2, which has the view. (**UI-45: The notice that a Conversation has its answer, or gets none**; **UI-44: The reply where the model provider gives no answer**, its reasons; **UC-49: Get the model's answer in a Conversation**, Main success scenario step 4 and Extensions 1a, 3b, and 4b.)

   ```emacs-lisp
   ; UI-45: The notice that a Conversation has its answer, or gets none
   ; UI-44: The reply where the model provider gives no answer, its reasons
   ; UC-49: Get the model's answer in a Conversation, Main success scenario step 4 and Extensions 1a, 3b, and 4b
   (defun emacs-as-harness--notice (conversation type)
     "Notice"
     (let* ((path (abbreviate-file-name
                   (emacs-as-harness--conversation-transcript conversation)))
            (notice (pcase type
                      ('answered (cons "Answered" path))
                      ('failed (cons "No answer"
                                     (emacs-as-harness--conversation-reason conversation)))
                      ('unwritten (cons "Not written" path)))))
       (when notice
         (let* ((first (seq-find (lambda (message)
                                   (equal (cdr (assq 'role message)) "user"))
                                 (emacs-as-harness--conversation-messages conversation)))
                (line (car (split-string (cdr (assq 'content first)) "\n" t "[ \t\r]+"))))
           (message "%s: %s (%s)"
                    (car notice)
                    (if (> (length line) 40) (concat (substring line 0 40) "…") line)
                    (cdr notice))))))

   ; IO-47: The events an Extension can follow, Format, Each field, and the paragraph on the writer
   ; UI-46: The reply where a function that follows events fails
   ; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
   (defun emacs-as-harness--tell (conversation type)
     "Tell event"
     (emacs-as-harness--notice conversation type)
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

3. Run every test: 69 pass, and 71 with EMACS_AS_HARNESS_TEST_ENDPOINT set as the knowledge base's note says. Byte-compile emacs-as-harness.el with warnings as errors, writing the compiled file outside the repository: it gives no output. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **Local Emacs test tool notes**, E-Unit, Elk, and A real server for the end-to-end tests.)
