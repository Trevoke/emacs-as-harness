---
carried-out: 5f6ac6938a8741d029fb3b5dafd3381d809835d3
---

1. Add these at the end of test/emacs-as-harness-test.el, and see both fail. (**IO-40: The form that declares a Tool**, Format, Each field, and the paragraphs on the function and the writer; **DD-11: Tool effect**.)

   ```emacs-lisp
   ; IO-40: The form that declares a Tool, Format, Each field, and the paragraph on the writer
   ; DD-11: Tool effect
   (deftest emacs-as-harness-define-tool-declares-and-replaces ()
     (let ((emacs-as-harness--tools nil)
           (parameters '(("file" :type string :description "Path from the Project's root")
                         ("depth" :type integer :description "How deep" :optional t)
                         ("done" :type boolean :description "Those done too" :optional t))))
       (emacs-as-harness-define-tool "list_todos"
         :description "List the TODO headings" :parameters parameters
         :effect 'reads :function #'ignore)
       (dolist (effect '(edits runs changes-emacs))
         (emacs-as-harness-define-tool (copy-sequence "Tool_2")
           :description "Another" :effect effect :function (lambda (_ _ _))))
       (assert-equal '("list_todos" "Tool_2")
                     (sort (mapcar #'car emacs-as-harness--tools) #'string-greaterp))
       (let ((tool (cdr (assoc "list_todos" emacs-as-harness--tools))))
         (assert-equal (list "List the TODO headings" parameters 'reads #'ignore)
                       (mapcar (lambda (key) (plist-get tool key))
                               '(:description :parameters :effect :function))))
       (let ((tool (cdr (assoc "Tool_2" emacs-as-harness--tools))))
         (assert-equal '(nil changes-emacs)
                       (list (plist-get tool :parameters) (plist-get tool :effect))
                       "declared again, it is replaced"))))

   ; IO-40: The form that declares a Tool, the paragraph on the function
   (deftest emacs-as-harness-define-tool-declares-nothing-out-of-form ()
     (dolist (case `(("name" "list todos") ("name" "") ("name" "é") ("name" list_todos)
                     ("description" "t" :description nil)
                     ("effect" "t" :effect nil) ("effect" "t" :effect writes)
                     ("function" "t" :function nil)
                     ("function" "t" :function emacs-as-harness-test--no-such-function)
                     ,@(mapcar (lambda (parameters) `("parameters" "t" :parameters ,parameters))
                               '("file" ("file") (("file")) (("file" :type string))
                                 (("" :type string :description "d"))
                                 ((file :type string :description "d"))
                                 (("file" :type number :description "d"))
                                 (("file" :type string :description "d" :default "x"))
                                 (("file" :type string :description "d" :optional))
                                 (("file" :type string :description "d")
                                  ("file" :type integer :description "d"))))))
       (let ((emacs-as-harness--tools nil))
         (assert-equal (list 'error (format "Tool %s is out of its form at %s"
                                            (nth 1 case) (car case)))
                       (condition-case failure
                           (apply #'emacs-as-harness-define-tool (nth 1 case)
                                  (append (nthcdr 2 case)
                                          (list :description "d" :effect 'reads
                                                :function #'ignore)))
                         (error failure))
                       (format "%S" case))
         (assert-equal nil emacs-as-harness--tools))))
   ```

2. In emacs-as-harness.el, put these above the `emacs-as-harness--conversation` struct and its comments, and see both pass. The error names the first field that is out of its form. (**IO-40: The form that declares a Tool**, Format, Each field, and the paragraphs on the function and the writer; **DD-11: Tool effect**; **ADR-8: Extend the harness with ordinary Emacs Lisp**, Decision.)

   ```emacs-lisp
   ; UL-2: Tool, definition
   ; IO-40: The form that declares a Tool, the paragraph on the writer
   (defvar emacs-as-harness--tools nil
     "Tools by name")

   ; IO-40: The form that declares a Tool, Format and Each field: parameters
   (defun emacs-as-harness--parameter-p (parameter)
     "Parameter"
     (pcase parameter
       (`(,(and name (pred stringp)) . ,(and keys (pred plistp)))
        (and (not (equal name ""))
             (cl-loop for (key _) on keys by #'cddr
                      always (memq key '(:type :description :optional)))
             (memq (plist-get keys :type) '(string integer boolean))
             (stringp (plist-get keys :description))))))

   ; IO-40: The form that declares a Tool, Format, Each field, and the paragraphs on the function and the writer
   ; DD-11: Tool effect
   ; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
   (cl-defun emacs-as-harness-define-tool (name &key description parameters effect function)
     "Declare the Tool NAME, or declare it again"
     (cl-flet ((check (field right)
                 (unless right
                   (error "Tool %s is out of its form at %s" name field))))
       (check "name" (and (stringp name)
                          (let ((case-fold-search nil))
                            (string-match-p "\\`[A-Za-z0-9_]+\\'" name))))
       (check "description" (stringp description))
       (check "parameters" (and (proper-list-p parameters)
                                (seq-every-p #'emacs-as-harness--parameter-p parameters)
                                (let ((names (mapcar #'car parameters)))
                                  (equal names (seq-uniq names)))))
       (check "effect" (memq effect '(reads edits runs changes-emacs)))
       (check "function" (functionp function)))
     (setf (alist-get name emacs-as-harness--tools nil nil #'equal)
           (list :description description :parameters parameters
                 :effect effect :function function))
     name)
   ```

3. Run every test: 83 pass, and 85 with EMACS_AS_HARNESS_TEST_ENDPOINT set as the knowledge base's note says. Byte-compile emacs-as-harness.el with warnings as errors, writing the compiled file outside the repository: it gives no output. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **Local Emacs test tool notes**, E-Unit, Elk, and A real server for the end-to-end tests.)
