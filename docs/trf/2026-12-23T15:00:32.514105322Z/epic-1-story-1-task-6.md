---
carried-out: ab96f9f24688f1919633e72324351e33cd1bce4e
---

1. In emacs-as-harness.el and test/, have the 7 citations of `BR-43` cite **BR-48: Emacs asks the user nothing of its own accord while a model answers**; the sections they name are the same. (**BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule and Examples 1 to 3.)
2. Add the helpers and the four tests below at the end of test/raw-api-start-test.el, and see the tests fail. They send nothing and wait for nothing: the request is kept, and the test itself gives the answer. (**IO-47: The events an Extension can follow**, Format and Each field; **DD-20: Conversation status**; **BR-50: A Conversation goes on only once its transcript is whole**, Rule and Examples 1, 2, and 5; **UC-48: Get the model's answer in a Conversation**, Main success scenario steps 1 and 4 and Extension 1a.)

   ```emacs-lisp
   (defun start-test--call-with-conversation (modes function)
     "Start a Conversation whose transcript gets MODES before its first message, and
   whose request is kept and not sent. Call FUNCTION with the Conversation, the
   request's arguments, and a function that gives each event so far with the
   status it came at."
     (let* ((root (file-name-as-directory (make-temp-file "start-follow-" t)))
            (emacs-as-harness-session-root root)
            (emacs-as-harness--conversations nil)
            (request nil)
            (events nil)
            (emacs-as-harness-event-functions
             (list (lambda (_) (error "This function fails"))
                   (lambda (event)
                     (push (list (plist-get event :type)
                                 (emacs-as-harness--conversation-status
                                  (cdr (assoc (plist-get event :session-id)
                                              emacs-as-harness--conversations))))
                           events)))))
       (unwind-protect
           (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                      (lambda (&rest arguments) (setq request arguments)))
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
         (delete-directory root t))))

   (defun start-test--roles (conversation)
     "The roles of the messages in the transcript, in order."
     (with-temp-buffer
       (insert-file-contents (emacs-as-harness--conversation-transcript conversation))
       (let ((roles nil))
         (while (re-search-forward "^:role: \\(.*\\)$" nil t)
           (push (match-string 1) roles))
         (reverse roles))))

   ; IO-47: The events an Extension can follow, Format, each field, and the paragraph on the writer
   ; DD-20: Conversation status, waiting and running
   ; UC-48: Get the model's answer in a Conversation, Main success scenario steps 1 and 4
   (deftest raw-api-start-tells-of-start-and-answer ()
     (start-test--call-with-conversation
      #o644
      (lambda (conversation request events)
        (assert-equal '((started running)) (funcall events))
        (funcall (nth 1 request) "Inspection complete")
        (assert-equal '((started running) (answered waiting)) (funcall events))
        (assert-equal '("user" "assistant") (start-test--roles conversation))
        (assert-equal '(((role . "user") (content . "Inspect this project"))
                        ((role . "assistant") (content . "Inspection complete")))
                      (emacs-as-harness--conversation-messages conversation)))))

   ; IO-47: The events an Extension can follow, Each field: type
   ; DD-20: Conversation status, failed
   ; UC-48: Get the model's answer in a Conversation, Extension 1a
   (deftest raw-api-start-tells-where-no-answer-comes ()
     (start-test--call-with-conversation
      #o644
      (lambda (conversation request events)
        (funcall (nth 2 request) "HTTP 500")
        (assert-equal '((started running) (failed failed)) (funcall events))
        (assert-equal "HTTP 500" (emacs-as-harness--conversation-reason conversation)))))

   ; BR-50: A Conversation goes on only once its transcript is whole, Rule and Examples 1 and 2
   ; IO-47: The events an Extension can follow, the paragraph on the writer
   (deftest raw-api-start-keeps-answer-transcript-lacks ()
     (start-test--call-with-conversation
      #o644
      (lambda (conversation request events)
        (let ((transcript (emacs-as-harness--conversation-transcript conversation)))
          (set-file-modes transcript #o444)
          (funcall (nth 1 request) "Inspection complete")
          (assert-equal '((started running) (unwritten waiting)) (funcall events))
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
   ```

3. In emacs-as-harness.el, require `cl-lib` before `gnutls`, and put this above `emacs-as-harness--start-conversation`. What the transcript lacks is one list, in order, of messages and of the types of the events to tell of once the messages before them are written; an item leaves it only once it is written. (**BR-50: A Conversation goes on only once its transcript is whole**, Rule and Examples 1, 2, and 5; **IO-47: The events an Extension can follow**, Format, Each field, and the paragraph on the writer; **DD-20: Conversation status**; **ADR-8: Extend the harness with ordinary Emacs Lisp**, Decision.)

   ```emacs-lisp
   ; UL-1: Conversation, definition
   ; DD-20: Conversation status
   ; BR-50: A Conversation goes on only once its transcript is whole, Rule
   (cl-defstruct emacs-as-harness--conversation
     session-id transcript messages unwritten status reason)

   ; UL-1: Conversation, definition
   (defvar emacs-as-harness--conversations nil
     "Conversations by session identifier")

   ; IO-47: The events an Extension can follow
   (defvar emacs-as-harness-event-functions nil
     "Event functions")

   ; IO-47: The events an Extension can follow, Format and Each field
   ; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
   (defun emacs-as-harness--tell (conversation type)
     "Tell event"
     (run-hook-wrapped
      'emacs-as-harness-event-functions
      (lambda (function)
        (ignore-errors
          (funcall function
                   (list :type type
                         :session-id (emacs-as-harness--conversation-session-id
                                      conversation))))
        nil)))

   ; BR-50: A Conversation goes on only once its transcript is whole, Rule and Examples 1, 2, and 5
   ; IO-47: The events an Extension can follow, the paragraph on the writer
   (defun emacs-as-harness--add (conversation &rest items)
     "Add messages and event types, and return whether the transcript is whole"
     (cl-symbol-macrolet
         ((messages (emacs-as-harness--conversation-messages conversation))
          (unwritten (emacs-as-harness--conversation-unwritten conversation)))
       (setf messages (append messages (seq-remove #'symbolp items))
             unwritten (append unwritten items))
       (condition-case nil
           (while unwritten
             (let ((item (car unwritten)))
               (unless (symbolp item)
                 (emacs-as-harness--append-message
                  (emacs-as-harness--conversation-transcript conversation)
                  (cdr (assq 'role item))
                  (cdr (assq 'content item))))
               (setf unwritten (cdr unwritten))
               (when (symbolp item)
                 (emacs-as-harness--tell conversation item))))
         (error
          (setf (emacs-as-harness--conversation-status conversation) 'waiting)
          (emacs-as-harness--tell conversation 'unwritten)))
       (null unwritten)))
   ```

4. Put this in the place of `emacs-as-harness--start-conversation`, and see the four tests pass. The request goes only where the transcript is whole. (**UC-48: Get the model's answer in a Conversation**, Main success scenario steps 1 and 4 and Extension 1a; **BR-50: A Conversation goes on only once its transcript is whole**, Examples 1 and 5; **IO-47: The events an Extension can follow**, Each field: type; **DD-20: Conversation status**.)

   ```emacs-lisp
   ; UC-42: Inspect a project read-only, Main success scenario steps 1 and 2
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
   (defun emacs-as-harness--start-conversation (&optional project-root)
     "Start conversation"
     (let* ((project-root (or project-root (emacs-as-harness--project-root)))
            (session-id (emacs-as-harness--new-session-id))
            (transcript (emacs-as-harness--write-canonical-transcript
                         session-id project-root))
            (messages (emacs-as-harness--messages-for-user-input
                       project-root (read-string "User message: ")))
            (conversation (make-emacs-as-harness--conversation
                           :session-id session-id :transcript transcript
                           :status 'running)))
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
            (emacs-as-harness--tell conversation 'failed))))
       session-id))
   ```

5. Run every test: 59 pass, and 61 with EMACS_AS_HARNESS_TEST_ENDPOINT set as the knowledge base's note says. Byte-compile emacs-as-harness.el with warnings as errors, writing the compiled file outside the repository: it gives no output. Search it and test/ for `BR-43` as a whole word: none is found. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **Local Emacs test tool notes**, E-Unit, Elk, and A real server for the end-to-end tests.)
