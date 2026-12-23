---
carried-out: c917fb76091caed65cc2067789d3102ac38549fe
---

Nothing calls `emacs-as-harness--carry-out` before task 5. What it gives comes always after it has returned, so that the Conversation goes on outside the Tool.

1. Add these at the end of test/emacs-as-harness-test.el, and see the four tests fail. (**BR-49: A request to a Tool is checked whole before the user is asked**, Rule and Example 1; **IO-44: Tool interaction messages**; **IO-40: The form that declares a Tool**, Each field: function, and the paragraph on a string argument; **BR-44: A Tool's operation ends once, and in time**, Rule and Example 1; **BR-15: Only enabled Tools are offered to a model**, Example 2; **BR-17: User source state changes only by a change the user approved**, Example 1; **BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule.)

   ```emacs-lisp
   (defun emacs-as-harness-test--carry-out (function &rest requests)
     "What the harness gives for each of REQUESTS, an operation and its arguments,
   where FUNCTION is that of each Tool declared here."
     (let ((emacs-as-harness--tools nil)
           (emacs-as-harness-enabled-tools '("look" "edit" "run" "change" "no_tool")))
       (dolist (tool '(("look" reads) ("disabled" reads) ("edit" edits)
                       ("run" runs) ("change" changes-emacs)))
         (emacs-as-harness-define-tool (car tool)
           :description "d" :effect (cadr tool) :function function
           :parameters '(("target" :type string :description "d")
                         ("count" :type integer :description "d" :optional t)
                         ("all" :type boolean :description "d" :optional t))))
       (mapcar (lambda (request)
                 (let ((given nil))
                   (emacs-as-harness--carry-out
                    '(:session-id "ses_123" :root "/project/") (car request) (cadr request)
                    (lambda (message) (push message given)))
                   (assert-equal nil given "nothing is given before the call returns")
                   (let ((deadline (+ (float-time) 5)))
                     (while (and (null given) (< (float-time) deadline))
                       (accept-process-output nil 0.01)))
                   (accept-process-output nil 0.01)
                   (assert-equal 1 (length given) (format "%S ends once" request))
                   (mapcar #'cdr (car given))))
               requests)))

   ; BR-49: A request to a Tool is checked whole before the user is asked, Rule and Example 1
   ; IO-44: Tool interaction messages, Each field: message and reason
   ; BR-15: Only enabled Tools are offered to a model, Example 2
   ; BR-17: User source state changes only by a change the user approved, Example 1
   (deftest emacs-as-harness-carry-out-tells-the-first-fault ()
     (dolist (case '(("disabled" "[" "refusal" "operation not declared")
                     ("no_tool" "{}" "refusal" "operation not declared")
                     ("edit" "[" "refusal" "this Conversation has no Worktree")
                     ("run" "[" "refusal" "this Conversation has no Worktree")
                     ("change" "{}" "error" "missing argument: target")
                     ("change" "{\"target\":\"a\"}" "refusal" "the user did not approve this change")
                     ("look" "" "error" "arguments are not a JSON object")
                     ("look" "[]" "error" "arguments are not a JSON object")
                     ("look" "null" "error" "arguments are not a JSON object")
                     ("look" "{} {}" "error" "arguments are not a JSON object")
                     ("look" "{\"count\":\"a\",\"x\":1}" "error" "missing argument: target")
                     ("look" "{\"target\":null}" "error" "missing argument: target")
                     ("look" "{\"target\":1,\"x\":null,\"y\":1}" "error" "unknown argument: x")
                     ("look" "{\"target\":\"a\",\"Target\":\"a\"}" "error" "unknown argument: Target")
                     ("look" "{\"count\":\"1\",\"target\":1}" "error" "argument target is not a string")
                     ("look" "{\"target\":false}" "error" "argument target is not a string")
                     ("look" "{\"target\":\"a\",\"count\":1.5}" "error" "argument count is not a integer")
                     ("look" "{\"target\":\"a\",\"count\":true}" "error" "argument count is not a integer")
                     ("look" "{\"target\":\"a\",\"all\":0}" "error" "argument all is not a boolean")
                     ("look" "{\"target\":\"a\",\"all\":\"true\"}" "error" "argument all is not a boolean")))
       (assert-equal (list (list (nth 2 case) (car case) (nth 3 case)))
                     (emacs-as-harness-test--carry-out
                      (lambda (_ _ give) (funcall give '(result "carried out")))
                      (list (car case) (cadr case)))
                     (format "%S" case))))

   ; IO-40: The form that declares a Tool, Each field: function, and the paragraph on a string argument
   (deftest emacs-as-harness-carry-out-gives-arguments-as-declared ()
     (dolist (case '(("{\"target\":\"\"}" (:target ""))
                     ("{\"target\":\"é\",\"count\":null,\"all\":null}" (:target "é"))
                     ("{\"all\":false,\"count\":3.0,\"target\":\"a\"}" (:target "a" :count 3 :all nil))
                     ("{\"all\":true,\"count\":-2,\"target\":\"a\",\"target\":\"b\"}"
                      (:target "b" :count -2 :all t))))
       (assert-equal (list (list "result" "look"
                                 (format "%S" (list '(:session-id "ses_123" :root "/project/")
                                                    (cadr case)))))
                     (emacs-as-harness-test--carry-out
                      (lambda (context arguments give)
                        (funcall give (list 'result (format "%S" (list context arguments)))))
                      (list "look" (car case))))))

   ; BR-44: A Tool's operation ends once, and in time, Rule and Example 1
   ; UC-50: Get the model's answer in a Conversation, Extension 3a
   ; IO-40: The form that declares a Tool, Each field: function
   (deftest emacs-as-harness-carry-out-takes-the-first-end ()
     (dolist (case (list
                    (list '("result" "one")
                          (lambda (_ _ give)
                            (funcall give '(result "one")) (funcall give '(error "two"))))
                    (list '("result" "one")
                          (lambda (_ _ give) (funcall give '(result "one")) (error "Two")))
                    (list '("error" "One")
                          (lambda (_ _ give)
                            (run-at-time 0 nil give '(result "two")) (error "One")))
                    (list '("result" "later")
                          (lambda (_ _ give) (run-at-time 0.02 nil give '(result "later"))))
                    (list '("error" "Quit") (lambda (_ _ _) (signal 'quit nil)))
                    (list '("error" "the Tool gave no result")
                          (lambda (_ _ give) (funcall give "text")))
                    (list '("error" "the Tool gave no result")
                          (lambda (_ _ give) (funcall give '(result 5))))
                    (list '("result" "a\xfffd\xfffd")
                          (lambda (_ _ give)
                            (funcall give (list 'result (string ?a #x3fffff #xd800)))))
                    (list '("result" "declared before")
                          (lambda (_ _ give)
                            (emacs-as-harness-define-tool "look"
                              :description "d" :effect 'reads
                              :function (lambda (_ _ give) (funcall give '(result "after"))))
                            (funcall give '(result "declared before"))))))
       (assert-equal (list (list (caar case) "look" (cadar case)))
                     (emacs-as-harness-test--carry-out
                      (cadr case) '("look" "{\"target\":\"a\"}")))))

   ; IO-40: The form that declares a Tool, Each field: function
   ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
   (deftest emacs-as-harness-call-tool-leaves-the-caller-as-it-was ()
     (let ((given nil))
       (with-temp-buffer
         (insert "one two")
         (goto-char 3)
         (string-match "b" "abc")
         (let ((buffer (current-buffer))
               (asked (list enable-local-variables enable-local-eval large-file-warning-threshold))
               (inside nil))
           (catch 'out
             (emacs-as-harness--call-tool
              (lambda (_ _ _)
                (setq inside (list enable-local-variables enable-local-eval
                                   large-file-warning-threshold inhibit-quit))
                (goto-char 1)
                (narrow-to-region 1 2)
                (string-match "c" "abc")
                (set-buffer (get-buffer-create "*scratch*"))
                (throw 'out nil))
              nil nil (lambda (message) (push message given))))
           (assert-equal '(:safe nil nil nil) inside)
           (assert-equal asked (list enable-local-variables enable-local-eval
                                     large-file-warning-threshold))
           (assert-equal (list buffer 3 8 1)
                         (list (current-buffer) (point) (point-max) (match-beginning 0)))))
       (accept-process-output nil 0.05)
       (assert-equal '((error "the Tool gave no result")) given
                     "a Tool that is left by a throw has ended")))
   ```

2. In emacs-as-harness.el, put these above the `emacs-as-harness--conversation` struct and its comments. (**BR-49: A request to a Tool is checked whole before the user is asked**, Rule and Example 1; **IO-44: Tool interaction messages**, Format and Each field; **IO-40: The form that declares a Tool**, the paragraph on a string argument; **DD-12: Tool message**; **DD-19: Enabled Tools defcustom**.)

   ```emacs-lisp
   ; DD-19: Enabled Tools defcustom, EnabledTools doc comment
   ; BR-15: Only enabled Tools are offered to a model, Rule
   (defcustom emacs-as-harness-enabled-tools nil
     "Names of the Tools a model is offered"
     :type '(repeat string)
     :group 'emacs-as-harness)

   ; IO-22: OpenAI-style raw API interaction messages, Each field: arguments
   ; IO-44: Tool interaction messages, Each field: arguments
   (defun emacs-as-harness--arguments (json)
     "Arguments by name, or nil where JSON is no object"
     (let ((arguments (ignore-errors
                        (json-parse-string json :null-object :null :false-object :false))))
       (and (hash-table-p arguments) arguments)))

   ; IO-40: The form that declares a Tool, Each field: parameters
   ; IO-44: Tool interaction messages, Format
   (defun emacs-as-harness--of-type-p (type value)
     "Of type"
     (pcase type
       ('string (stringp value))
       ('integer (or (integerp value)
                     (and (floatp value)
                          (ignore-errors (= value (truncate value))))))
       ('boolean (memq value '(t :false)))))

   ; BR-49: A request to a Tool is checked whole before the user is asked, Rule and Example 1
   ; IO-44: Tool interaction messages, Each field: message
   (defun emacs-as-harness--arguments-fault (parameters arguments)
     "First fault of the arguments, or nil"
     (let ((value (lambda (parameter)
                    (gethash (car parameter) arguments :null))))
       (if (null arguments)
           "arguments are not a JSON object"
         (or (cl-loop for parameter in parameters
                      when (and (not (plist-get (cdr parameter) :optional))
                                (eq (funcall value parameter) :null))
                      return (format "missing argument: %s" (car parameter)))
             (cl-loop for name being the hash-keys of arguments
                      unless (assoc name parameters)
                      return (format "unknown argument: %s" name))
             (cl-loop for parameter in parameters
                      for type = (plist-get (cdr parameter) :type)
                      unless (or (eq (funcall value parameter) :null)
                                 (emacs-as-harness--of-type-p type (funcall value parameter)))
                      return (format "argument %s is not a %s" (car parameter) type))))))

   ; IO-40: The form that declares a Tool, the paragraph on a string argument
   (defun emacs-as-harness--arguments-plist (parameters arguments)
     "Arguments as a Tool's function takes them"
     (cl-loop for (name . keys) in parameters
              for value = (gethash name arguments :null)
              unless (eq value :null)
              append (list (intern (concat ":" name))
                           (pcase (plist-get keys :type)
                             ('integer (truncate value))
                             ('boolean (eq value t))
                             (_ value)))))

   ; IO-44: Tool interaction messages, Format and Each field
   ; DD-12: Tool message
   (defun emacs-as-harness--tool-message (type operation text)
     "Tool message"
     `((type . ,(symbol-name type))
       (operation . ,operation)
       (,(pcase type ('result 'content) ('error 'message) ('refusal 'reason))
        . ,(replace-regexp-in-string "[\xd800-\xdfff\x110000-\x3fff7f\x3fff80-\x3fffff]" "\xfffd"
                                     (string-to-multibyte (substring-no-properties text))))))
   ```

3. Put these below them, and see the four tests pass. (**BR-44: A Tool's operation ends once, and in time**, Rule and Example 1; **BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule; **BR-49: A request to a Tool is checked whole before the user is asked**, Rule; **BR-4: Undeclared operations are refused**, Rule; **BR-15: Only enabled Tools are offered to a model**, Example 2; **BR-17: User source state changes only by a change the user approved**, Example 1; **UC-50: Get the model's answer in a Conversation**, Extensions 2a, 2b, and 3a.)

   ```emacs-lisp
   ; IO-40: The form that declares a Tool, Each field: function
   ; BR-44: A Tool's operation ends once, and in time, Rule and Example 1
   ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
   ; UC-50: Get the model's answer in a Conversation, Extension 3a
   ; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
   (defun emacs-as-harness--call-tool (function context arguments give)
     "Call GIVE once, after FUNCTION is left, with the first end it gave"
     (let* ((ended nil)
            (left nil)
            (end (lambda (given)
                   (unless ended
                     (setq ended t)
                     (run-at-time
                      0 nil
                      (lambda ()
                        (save-match-data
                          (funcall give
                                   (pcase given
                                     (`(,(or 'result 'error) ,(pred stringp)) given)
                                     (_ '(error "the Tool gave no result"))))))))
                   nil)))
       (unwind-protect
           (condition-case failure
               (save-match-data
                 (save-excursion
                   (save-restriction
                     (let ((inhibit-quit nil)
                           (enable-local-variables :safe)
                           (enable-local-eval nil)
                           (large-file-warning-threshold nil))
                       (funcall function context arguments end)
                       (setq left t)))))
             ((error quit)
              (setq left t)
              (funcall end (list 'error (error-message-string failure)))))
         (unless left
           (funcall end nil)))
       nil))

   ; BR-49: A request to a Tool is checked whole before the user is asked, Rule and Example 1
   ; BR-4: Undeclared operations are refused, Rule
   ; BR-15: Only enabled Tools are offered to a model, Example 2
   ; BR-17: User source state changes only by a change the user approved, Example 1
   ; UC-50: Get the model's answer in a Conversation, Extensions 2a, 2b, and 3a
   ; IO-44: Tool interaction messages, Each field: message and reason
   (defun emacs-as-harness--carry-out (context operation json give)
     "Call GIVE once, later, with the Tool message that answers a request"
     (let* ((tool (and (member operation emacs-as-harness-enabled-tools)
                       (cdr (assoc operation emacs-as-harness--tools))))
            (effect (plist-get tool :effect))
            (parameters (plist-get tool :parameters))
            (arguments (emacs-as-harness--arguments json))
            (fault (and tool (emacs-as-harness--arguments-fault parameters arguments)))
            (end (lambda (type text)
                   (funcall give (emacs-as-harness--tool-message type operation text))))
            (tell (lambda (type text)
                    (run-at-time 0 nil end type text))))
       (cond ((null tool) (funcall tell 'refusal "operation not declared"))
             ((memq effect '(edits runs))
              (funcall tell 'refusal "this Conversation has no Worktree"))
             (fault (funcall tell 'error fault))
             ((not (eq effect 'reads))
              (funcall tell 'refusal "the user did not approve this change"))
             (t (emacs-as-harness--call-tool
                 (plist-get tool :function) context
                 (emacs-as-harness--arguments-plist parameters arguments)
                 (lambda (given) (apply end given)))))
       nil))
   ```

4. Run every test: 87 pass, and 89 with EMACS_AS_HARNESS_TEST_ENDPOINT set as the knowledge base's note says. Byte-compile emacs-as-harness.el with warnings as errors, writing the compiled file outside the repository: it gives no output. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **Local Emacs test tool notes**, E-Unit, Elk, and A real server for the end-to-end tests.)
