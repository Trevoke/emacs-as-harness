---
carried-out: d06cc94a097264b5a0eb9ec388c3497a58552bbe
---

1. In test/raw-api-start-test.el, have `raw-api-start-finds-project-root-from-subdirectory` run the command: bind `emacs-as-harness-model` to `"test-model"` in its `let*`, put `(call-interactively 'emacs-as-harness-start-conversation)` in the place of `(emacs-as-harness--start-conversation)`, and cite **UI-31: The command that starts a Conversation**. Add the helper and the three tests below at the end of the file, and see all four tests fail. (**UC-42: Inspect a project read-only**, Main success scenario step 1 and Extensions 1a, 1c, and 2a; **UI-31: The command that starts a Conversation**; **UI-34: The reply where there is no Project**; **UI-36: The words that ask the user for a Conversation's first message**; **UI-37: The reply where no model is set**; **UC-48: Get the model's answer in a Conversation**, Main success scenario step 1; **DD-20: Conversation status**, running; **UL-4: Project**.)

   ```emacs-lisp
   (defun start-test--run-command (project answer)
     "What the command gives, the files it left, the Conversations, and how many
   requests it made, where PROJECT is whether it is run in one and ANSWER is
   called for the first message."
     (let* ((root (file-name-as-directory (make-temp-file "start-command-" t)))
            (default-directory root)
            (emacs-as-harness-session-root (expand-file-name "sessions/" root))
            (emacs-as-harness--conversations nil)
            (requests 0))
       (unwind-protect
           (cl-letf (((symbol-function 'read-string) (lambda (&rest _) (funcall answer)))
                     ((symbol-function 'emacs-as-harness--raw-api-request)
                      (lambda (&rest _) (setq requests (1+ requests)))))
             (when project (make-directory (expand-file-name ".git" root)))
             (let ((given (condition-case nil
                              (call-interactively 'emacs-as-harness-start-conversation)
                            (quit 'quit))))
               (list (if (stringp given) (string-replace root "~/notes/" given) given)
                     (and (file-directory-p emacs-as-harness-session-root)
                          (directory-files emacs-as-harness-session-root nil
                                           directory-files-no-dot-files-regexp))
                     (length emacs-as-harness--conversations)
                     requests)))
         (delete-directory root t))))

   ; UC-42: Inspect a project read-only, Extensions 1a and 1c
   ; UI-34: The reply where there is no Project
   ; UI-37: The reply where no model is set
   (deftest raw-api-start-tells-what-is-missing ()
     (let ((answer (lambda () (error "The user is asked for a message")))
           (emacs-as-harness-model nil))
       (assert-equal '("Not in a Project: ~/notes/ is not under version control." nil 0 0)
                     (start-test--run-command nil answer))
       (assert-equal '("Set emacs-as-harness-model before starting a Conversation." nil 0 0)
                     (start-test--run-command t answer))))

   ; UC-42: Inspect a project read-only, Extension 2a
   ; UI-36: The words that ask the user for a Conversation's first message
   (deftest raw-api-start-leaves-nothing-without-first-message ()
     (let ((emacs-as-harness-model "test-model"))
       (dolist (text '("" " \n\t "))
         (assert-equal '(nil nil 0 0) (start-test--run-command t (lambda () text))
                       (format "%S" text)))
       (assert-equal '(quit nil 0 0)
                     (start-test--run-command t (lambda () (signal 'quit nil))))))

   ; UC-48: Get the model's answer in a Conversation, Main success scenario step 1
   ; DD-20: Conversation status, running
   (deftest raw-api-start-sends-first-message-whole-where-user-quits-late ()
     (let ((emacs-as-harness-model "test-model")
           (emacs-as-harness-event-functions (list (lambda (_) (setq quit-flag t)))))
       (assert-equal '(quit 1 1 1)
                     (let ((result (start-test--run-command
                                    t (lambda () "Inspect this project"))))
                       (list (car result) (length (cadr result))
                             (nth 2 result) (nth 3 result))))))
   ```

2. In emacs-as-harness.el, have the Project's root be nil where there is no Project. (**UL-4: Project**; **Emacs Lisp HTTP and JSON interfaces**, Version control root.)

   ```emacs-lisp
   ; UL-4: Project, definition
   ; Emacs Lisp HTTP and JSON interfaces, Version control root
   ; Emacs Lisp HTTP and JSON interfaces, The version control root is given abbreviated
   (defun emacs-as-harness--project-root ()
     "Project root"
     (when-let* ((backend (vc-responsible-backend default-directory t)))
       (vc-call-backend backend 'root default-directory)))
   ```

3. Put this in the place of `emacs-as-harness--start-conversation`. Where no message comes of the question, however it is left, the transcript is deleted. Once there is one, a C-g waits until the message is written and sent, so that the status is true. (**UC-42: Inspect a project read-only**, Main success scenario steps 1 and 2 and Extension 2a; **UI-36: The words that ask the user for a Conversation's first message**; **UC-48: Get the model's answer in a Conversation**, Main success scenario step 1; **DD-20: Conversation status**, running.)

   ```emacs-lisp
   ; UC-42: Inspect a project read-only, Main success scenario steps 1 and 2
   ; UC-42: Inspect a project read-only, Extension 2a
   ; UC-48: Get the model's answer in a Conversation, Main success scenario steps 1 and 4
   ; UC-48: Get the model's answer in a Conversation, Extension 1a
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
                (emacs-as-harness--tell conversation 'failed)))))
         session-id)))
   ```

4. Put the command below it, and see the four tests pass. (**UC-42: Inspect a project read-only**, Main success scenario step 1 and Extensions 1a and 1c; **UI-31: The command that starts a Conversation**; **UI-34: The reply where there is no Project**; **UI-37: The reply where no model is set**.)

   ```emacs-lisp
   ; UI-31: The command that starts a Conversation
   ; UC-42: Inspect a project read-only, Main success scenario step 1
   ; UC-42: Inspect a project read-only, Extensions 1a and 1c
   ; UI-34: The reply where there is no Project
   ; UI-37: The reply where no model is set
   (defun emacs-as-harness-start-conversation ()
     "Start a Conversation"
     (interactive)
     (let ((project-root (emacs-as-harness--project-root)))
       (cond
        ((not project-root)
         (message "Not in a Project: %s is not under version control."
                  (abbreviate-file-name default-directory)))
        ((not emacs-as-harness-model)
         (message "Set emacs-as-harness-model before starting a Conversation."))
        (t (emacs-as-harness--start-conversation project-root)))))
   ```

5. Run every test: 65 pass, and 67 with EMACS_AS_HARNESS_TEST_ENDPOINT set as the knowledge base's note says. Byte-compile emacs-as-harness.el with warnings as errors, writing the compiled file outside the repository: it gives no output. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **Local Emacs test tool notes**, E-Unit, Elk, and A real server for the end-to-end tests.)
