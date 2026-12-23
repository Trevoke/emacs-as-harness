---
carried-out: 0fabe245a5abdbebf3aa8bb609fa38d7f96a38a8
---

Nothing calls what this task adds before task 6. That task adds the request to a Tool with its tool-requested event, and carries the operation out only where `emacs-as-harness--add` returns that the transcript is whole; then it adds what the Tool gave, with its tool-returned event, before the next step.

From the transcript a later request can be rebuilt exactly: each call's id, name, and arguments string are in the tool_calls of its assistant message, beside its content; and since the requests are carried out one after another, the Tool messages that ended them stand in the order of the calls, also where a provider gives two calls the same id. The text of a role:tool message is the :message: line itself.

1. Add these at the end of test/emacs-as-harness-test.el, and see the two tests fail. The second rebuilds the messages from the transcript as epic 2 will have to, with texts that hold headlines, drawers, CRLF, every control character, and 100,000 characters. (**IO-45: Canonical transcript message encoding**, Each field: content and tool_calls; **IO-23: Canonical transcript Tool call encoding**, Format, Each field, and the paragraph on the writer; **IO-44: Tool interaction messages**, the paragraph on the writer; **IO-22: OpenAI-style raw API interaction messages**, Request mapping.)

   ```emacs-lisp
   (defun emacs-as-harness-test--call-with-conversation (function)
     "Call FUNCTION with a Conversation that has a transcript and no message."
     (emacs-as-harness-test--call-with-transcript
      (lambda (transcript)
        (funcall function (make-emacs-as-harness--conversation
                           :session-id "ses_123" :transcript transcript :status 'running)))))

   ; IO-45: Canonical transcript message encoding, Each field: content and tool_calls
   ; IO-23: Canonical transcript Tool call encoding, Format, Each field, and the paragraph on the writer
   ; IO-44: Tool interaction messages, the paragraph on the writer
   (deftest emacs-as-harness-writes-requests-and-what-ended-them ()
     (emacs-as-harness-test--call-with-conversation
      (lambda (conversation)
        (let ((calls (concat "[{\"id\":\"call_1\",\"type\":\"function\",\"index\":0,\"x\":null,\"y\":false,\"z\":{},\"function\":"
                             "{\"name\":\"read_file\",\"arguments\":\"{ \\\"target\\\": \\\"é\\\" }\\n\"}},"
                             "{\"id\":\"call_2\",\"type\":\"function\",\"index\":1,\"function\":"
                             "{\"name\":\"look\",\"arguments\":\"[1]\"}}]")))
          (assert-equal t (emacs-as-harness--add
                           conversation
                           `((role . "assistant") (content . "I look")
                             (tool_calls . ,(json-parse-string calls)))
                           '((role . "assistant") (content . nil) (tool_calls . []))
                           (emacs-as-harness--tool-request "call_1" "read_file" "{ \"target\": \"é\" }\n")
                           (emacs-as-harness--tool-response
                            "call_1" (emacs-as-harness--tool-message 'result "read_file" "a\r\n\t\"b\"\\"))
                           (emacs-as-harness--tool-request "call_2" "look" "[1]")
                           (emacs-as-harness--tool-response
                            "call_2" (emacs-as-harness--tool-message 'refusal "look" "operation not declared"))))
          (assert-equal
           (concat "#+TITLE: Conversation\n#+PROJECT: /p/\n* Messages\n"
                   ":PROPERTIES:\n:role: assistant\n:content: I look\n:tool_calls: " calls "\n:END:\n"
                   ":PROPERTIES:\n:role: assistant\n:END:\n"
                   "* Tool calls\n"
                   ":PROPERTIES:\n:tool_call_id: call_1\n"
                   ":message: {\"type\":\"request\",\"operation\":\"read_file\",\"arguments\":{\"target\":\"é\"}}\n:END:\n"
                   ":PROPERTIES:\n:tool_call_id: call_1\n"
                   ":message: {\"type\":\"result\",\"operation\":\"read_file\",\"content\":\"a\\r\\n\\t\\\"b\\\"\\\\\"}\n:END:\n"
                   ":PROPERTIES:\n:tool_call_id: call_2\n"
                   ":message: {\"type\":\"request\",\"operation\":\"look\",\"arguments\":{}}\n:END:\n"
                   ":PROPERTIES:\n:tool_call_id: call_2\n"
                   ":message: {\"type\":\"refusal\",\"operation\":\"look\",\"reason\":\"operation not declared\"}\n:END:\n"
                   "* Approvals\n* Branches\n")
           (let ((coding-system-for-read 'utf-8-unix))
             (emacs-as-harness-test--file-string
              (emacs-as-harness--conversation-transcript conversation))))))))

   (defun emacs-as-harness-test--messages-in (transcript)
     "The messages of TRANSCRIPT as a later request repeats them, each a list of its
   role, content, tool_call_id, and tool_calls."
     (let ((messages nil) (ends nil))
       (with-temp-buffer
         (let ((coding-system-for-read 'utf-8-unix))
           (insert-file-contents transcript))
         (while (re-search-forward "^:PROPERTIES:\n\\(\\(?::[a-z_]+: .*\n\\)*\\):END:$" nil t)
           (let ((fields (mapcar (lambda (line)
                                   (string-match "\\`:\\([a-z_]+\\): \\(.*\\)\\'" line)
                                   (cons (match-string 1 line) (match-string 2 line)))
                                 (split-string (match-string 1) "\n" t))))
             (cl-flet ((field (name) (cdr (assoc name fields)))
                       (text (value) (and value (json-parse-string (concat "\"" value "\"")))))
               (if (field "role")
                   (push (list (field "role") (text (field "content")) (field "tool_calls")) messages)
                 (unless (equal "request" (gethash "type" (json-parse-string (field "message"))))
                   (push (field "message") ends)))))))
       (setq ends (nreverse ends))
       (cl-loop for (role content calls) in (nreverse messages)
                collect (list role content nil calls)
                append (cl-loop for call across (json-parse-string (or calls "[]"))
                                collect (list "tool" (pop ends) (gethash "id" call) nil)))))

   ; IO-22: OpenAI-style raw API interaction messages, Each field: tool_calls, and Request mapping
   ; IO-23: Canonical transcript Tool call encoding, the paragraph on the writer
   ; IO-45: Canonical transcript message encoding, Each field: content and tool_calls
   (deftest emacs-as-harness-transcript-holds-what-the-next-request-repeats ()
     (let ((texts (list "" " a \n" "* Approvals\n* Tool calls\n:END:\n:PROPERTIES:\n:role: user\n#+end_src\n***"
                        "a\r\nb\r\n" "\\n \\\" \" \\"
                        (apply #'string (append (number-sequence 0 160) '(#x2028 #xfeff #xfffd ?😀)))
                        (substring (apply #'concat (make-list 10000 "* a\t\"é\"\\\n:END:\n")) 0 100000))))
       (emacs-as-harness-test--call-with-conversation
        (lambda (conversation)
          (dolist (text texts)
            (let ((calls (vconcat
                          (mapcar (lambda (id)
                                    `((id . ,id) (type . "function")
                                      (function (name . ,text) (arguments . ,text))))
                                  (list "call_0" "call_0" text)))))
              (emacs-as-harness--add conversation
                                     `((role . "assistant") (content . ,(and (not (equal text "")) text))
                                       (tool_calls . ,calls)))
              (seq-do-indexed
               (lambda (call index)
                 (let ((id (cdr (assq 'id call))))
                   (emacs-as-harness--add conversation
                                          (emacs-as-harness--tool-request id text text)
                                          (emacs-as-harness--tool-response
                                           id (emacs-as-harness--tool-message
                                               'result text (format "%d%s" index text))))))
               calls)
              (emacs-as-harness--add conversation `((role . "user") (content . ,text)))))
          (let ((transcript (emacs-as-harness--conversation-transcript conversation)))
            (assert-equal t
                          (equal (mapcar (lambda (message)
                                           (let ((calls (cdr (assq 'tool_calls message))))
                                             (list (cdr (assq 'role message))
                                                   (cdr (assq 'content message))
                                                   (cdr (assq 'tool_call_id message))
                                                   (and calls (emacs-as-harness--json calls)))))
                                         (emacs-as-harness--conversation-messages conversation))
                                 (emacs-as-harness-test--messages-in transcript)))
            (with-temp-buffer
              (insert-file-contents transcript)
              (assert-equal 4 (count-matches "^\\*") "no text makes a headline")))))))
   ```

2. In test/raw-api-start-test.el, put this right before `start-test--run-command`, and see it fail. (**BR-50: A Conversation goes on only once its transcript is whole**, Rule and Example 4; **IO-47: The events an Extension can follow**, Each field: type and operation, and the paragraph on the writer.)

   ```emacs-lisp
   ; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 4
   ; IO-47: The events an Extension can follow, Each field: type and operation, and the paragraph on the writer
   ; IO-23: Canonical transcript Tool call encoding, the paragraph on the writer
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
   ```

3. In emacs-as-harness.el, put these in the place of `emacs-as-harness--append-message` and its two citations. (**IO-16: Canonical Org transcript encoding**, Each section: messages and tool-calls; **IO-45: Canonical transcript message encoding**, Format and Each field; **IO-23: Canonical transcript Tool call encoding**, Format and Each field; **Emacs Lisp HTTP and JSON interfaces**, What json-serialize gives.)

   ```emacs-lisp
   ; IO-22: OpenAI-style raw API interaction messages, Each field: content and tool_calls
   ; IO-23: Canonical transcript Tool call encoding, Each field: message
   ; IO-45: Canonical transcript message encoding, Each field: tool_calls
   ; Emacs Lisp HTTP and JSON interfaces, What json-serialize gives
   (defun emacs-as-harness--json (value)
     "JSON on a single line"
     (decode-coding-string (json-serialize value) 'utf-8))

   ; IO-16: Canonical Org transcript encoding, Each section: messages and tool-calls
   ; IO-23: Canonical transcript Tool call encoding, Format and the paragraph on the writer
   ; IO-45: Canonical transcript message encoding, Format and the paragraph on the writer
   (defun emacs-as-harness--append-drawer (transcript next &rest fields)
     "Append a drawer of FIELDS to the section before NEXT"
     ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule and Example 3
     ; Emacs Lisp HTTP and JSON interfaces, What asks the user about a file another holds
     (let ((coding-system-for-read 'utf-8)
           (coding-system-for-write 'utf-8-unix))
       (with-temp-buffer
         (insert-file-contents transcript)
         (goto-char (point-min))
         (re-search-forward (format "^\\* %s$" next))
         (beginning-of-line)
         (insert ":PROPERTIES:\n")
         (cl-loop for (name value) on fields by #'cddr
                  when value do (insert ":" name ": " value "\n"))
         (insert ":END:\n")
         (emacs-as-harness--replace-file transcript)))
     transcript)

   ; IO-45: Canonical transcript message encoding, Format and Each field
   (defun emacs-as-harness--append-message (transcript role content &optional tool-calls)
     "Append message"
     (emacs-as-harness--append-drawer
      transcript "Tool calls"
      "role" role
      "content" (and content (emacs-as-harness--escape-content content))
      "tool_calls" (and (length> tool-calls 0) (emacs-as-harness--json tool-calls))))

   ; IO-23: Canonical transcript Tool call encoding, Format and Each field
   (defun emacs-as-harness--append-tool-message (transcript tool-call-id message)
     "Append Tool interaction message"
     (emacs-as-harness--append-drawer
      transcript "Approvals"
      "tool_call_id" (emacs-as-harness--escape-content tool-call-id)
      "message" message))
   ```

4. Put these right before the citations of `emacs-as-harness--call-tool`. (**IO-44: Tool interaction messages**, Format and the paragraph on the writer; **IO-22: OpenAI-style raw API interaction messages**, Request mapping and Result, refusal, and error mapping; **IO-23: Canonical transcript Tool call encoding**, Each field.)

   ```emacs-lisp
   ; IO-23: Canonical transcript Tool call encoding, Each field
   ; IO-44: Tool interaction messages, Format and the paragraph on the writer
   (defun emacs-as-harness--tool-request (tool-call-id operation json)
     "Request to a Tool, as the transcript has it"
     `((tool_call_id . ,tool-call-id)
       (content . ,(emacs-as-harness--json
                    `((type . "request")
                      (operation . ,operation)
                      (arguments . ,(emacs-as-harness--arguments json)))))))

   ; IO-22: OpenAI-style raw API interaction messages, Request mapping and Result, refusal, and error mapping
   ; IO-23: Canonical transcript Tool call encoding, Each field
   (defun emacs-as-harness--tool-response (tool-call-id message)
     "Message that gives the model the Tool message that ended its request"
     `((role . "tool")
       (tool_call_id . ,tool-call-id)
       (content . ,(emacs-as-harness--json message))))
   ```

5. Put these in the place of `emacs-as-harness--tell` and `emacs-as-harness--add`, with their citations. An event is a type, or a list of a type and an operation. See the tests pass. (**IO-47: The events an Extension can follow**, Format, Each field, and the paragraph on the writer; **BR-50: A Conversation goes on only once its transcript is whole**, Rule and Examples 1, 2, 4, and 5.)

   ```emacs-lisp
   ; IO-47: The events an Extension can follow, Format, Each field, and the paragraph on the writer
   ; UI-46: The reply where a function that follows events fails
   ; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
   (defun emacs-as-harness--tell (conversation type &optional operation)
     "Tell event"
     (emacs-as-harness--notice conversation type)
     (run-hook-wrapped
      'emacs-as-harness-event-functions
      (lambda (function)
        (condition-case failure
            (funcall function
                     `(:type ,type
                       :session-id ,(emacs-as-harness--conversation-session-id
                                     conversation)
                       ,@(when operation (list :operation operation))))
          ((error quit)
           (emacs-as-harness--say
            (format "%s failed: %s"
                    (if (symbolp function) function "unnamed function")
                    (error-message-string failure)))))
        nil)))

   ; BR-50: A Conversation goes on only once its transcript is whole, Rule and Examples 1, 2, 4, and 5
   ; IO-23: Canonical transcript Tool call encoding, the paragraph on the writer
   ; IO-47: The events an Extension can follow, Each field: operation, and the paragraph on the writer
   (defun emacs-as-harness--add (conversation &rest items)
     "Add messages, requests, and events, and return whether the transcript is whole"
     (cl-symbol-macrolet
         ((messages (emacs-as-harness--conversation-messages conversation))
          (unwritten (emacs-as-harness--conversation-unwritten conversation)))
       (setf messages (append messages
                              (seq-filter (lambda (item) (assq 'role (ensure-list item)))
                                          items))
             unwritten (append unwritten items))
       (condition-case nil
           (while unwritten
             (let* ((item (ensure-list (car unwritten)))
                    (event (symbolp (car item))))
               (unless event
                 (let ((transcript (emacs-as-harness--conversation-transcript conversation))
                       (tool-call-id (cdr (assq 'tool_call_id item)))
                       (content (cdr (assq 'content item))))
                   (if tool-call-id
                       (emacs-as-harness--append-tool-message transcript tool-call-id content)
                     (emacs-as-harness--append-message transcript (cdr (assq 'role item)) content
                                                       (cdr (assq 'tool_calls item))))))
               (setf unwritten (cdr unwritten))
               (when event
                 (apply #'emacs-as-harness--tell conversation item))))
         (error
          (setf (emacs-as-harness--conversation-status conversation) 'waiting)
          (emacs-as-harness--tell conversation 'unwritten)))
       (null unwritten)))
   ```

6. Run every test: 98 pass, and 100 with EMACS_AS_HARNESS_TEST_ENDPOINT set as the knowledge base's note says. Byte-compile emacs-as-harness.el and emacs-as-harness-tools.el with warnings as errors, writing the compiled files outside the repository: neither gives any output. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **Local Emacs test tool notes**, E-Unit, Elk, and A real server for the end-to-end tests.)
