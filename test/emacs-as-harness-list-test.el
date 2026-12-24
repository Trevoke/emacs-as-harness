;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(require 'emacs-as-harness)

; ADR-20: Show the list of Conversations and other panels with ETAF, apart from the core, Consequences
(if (not (locate-library "etaf"))
    (message "Skipped emacs-as-harness-list-test.el: ETAF is not on the load path")

  (require 'emacs-as-harness-list)

  ; ADR-20: Show the list of Conversations and other panels with ETAF, apart from the core, Consequences
  (remove-hook 'emacs-as-harness-event-functions #'emacs-as-harness-list--follow)

  (defun list-test--call (function)
    "Call FUNCTION with what starts a Conversation, the list alone following.
What starts one takes a Project's directory, below a directory of the test's own,
and a first message.  It returns the arguments of the request, which is kept and
not sent."
    (let* ((top (file-name-as-directory (make-temp-file "list-" t)))
           (emacs-as-harness-session-root (file-name-as-directory
                                           (expand-file-name "sessions" top)))
           (emacs-as-harness-model "test-model")
           (emacs-as-harness--conversations nil)
           (emacs-as-harness--requests nil)
           (emacs-as-harness-list--rows nil)
           (emacs-as-harness-event-functions (list #'emacs-as-harness-list--follow))
           (request nil)
           (root nil)
           (message nil)
           (buffers (buffer-list)))
      (unwind-protect
          (save-window-excursion
            (delete-other-windows)
            (cl-letf (((symbol-function 'emacs-as-harness--project-root)
                       (lambda () root))
                      ((symbol-function 'emacs-as-harness--raw-api-request)
                       (lambda (&rest arguments) (setq request arguments) #'ignore))
                      ((symbol-function 'read-string)
                       (lambda (&rest _) message))
                      ((symbol-function 'emacs-as-harness--say) #'ignore))
              (funcall function
                       (lambda (project first)
                         (setq root (file-name-as-directory
                                     (expand-file-name project top))
                               message first)
                         (make-directory root t)
                         (call-interactively 'emacs-as-harness-start-conversation)
                         request))))
        ; UC-59: Get the model's answer in a Conversation, Extension 1b
        (let ((emacs-as-harness-event-functions nil))
          (dolist (entry emacs-as-harness--conversations)
            (emacs-as-harness--stop (cdr entry))))
        (dolist (buffer (seq-difference (buffer-list) buffers))
          (when (buffer-live-p buffer)
            (kill-buffer buffer)))
        (delete-directory top t))))

  (defun list-test--says ()
    "What the list says: each Project's name, with its status and message lines."
    (mapcar (lambda (project)
              (cons (nth 1 project)
                    (mapcar (lambda (row) (list (nth 0 row) (nth 2 row) (nth 3 row)))
                            (nthcdr 2 project))))
            (emacs-as-harness-list--projects)))

  ; UI-13: The list of Conversations, its words and first example
  ; IO-62: What an Extension can do with a Conversation, Each field: root, status, and shown
  (deftest list-says-the-projects-and-their-conversations ()
    (list-test--call
     (lambda (start)
       (funcall start "emacs-as-harness" "Where is the session root set?")
       (funcall start "e-unit.el" "\nInspect this project\nand say why")
       (funcall start "emacs-as-harness" "Why does C-c c differ in this buffer?")
       (pcase-let ((`(,third ,second ,first) (emacs-as-harness-conversations)))
         ; UI-13: The list of Conversations, its words and first example
         (assert-equal
          `(("emacs-as-harness"
             (,third running "Why does C-c c differ in this buffer?")
             (,first running "Where is the session root set?"))
            ("e-unit.el"
             (,second running "Inspect this project")))
          (list-test--says)
          "each Project with its Conversations, the one opened last first")))))

  ; UI-13: The list of Conversations, its words
  (deftest list-says-two-projects-of-one-name-apart ()
    (list-test--call
     (lambda (start)
       (funcall start "a/project" "First")
       (funcall start "b/project" "Second")
       (pcase-let ((`(,second ,first) (emacs-as-harness-conversations)))
         ; UI-13: The list of Conversations, its words
         (assert-equal `(("project" (,second running "Second"))
                         ("project" (,first running "First")))
                       (list-test--says)
                       "two Projects whose directories have one name stay two")))))

  (defun list-test--lines ()
    "The lines of the list, without the blanks at their ends."
    (let ((buffer (seq-find #'etaf-runtime-for-buffer (buffer-list))))
      (and buffer
           (with-current-buffer buffer
             (mapcar #'string-trim-right
                     (split-string (string-trim-right
                                    (buffer-substring-no-properties
                                     (point-min) (point-max)))
                                   "\n"))))))

  ; UI-13: The list of Conversations, case 1 and its second example
  (deftest list-shows-that-there-are-none ()
    (list-test--call
     (lambda (_)
       (call-interactively 'emacs-as-harness-list-conversations)
       ; UI-13: The list of Conversations, case 1 and its second example
       (assert-equal '("No Conversations yet.") (list-test--lines)
                     "no Conversation was opened"))))

  ; UI-13: The list of Conversations, its words and first example
  ; UC-61: Follow several Conversations at once, Main success scenario step 1
  (deftest list-shows-each-conversation-under-its-project ()
    (list-test--call
     (lambda (start)
       (funcall (nth 2 (funcall start "e-unit.el" "Inspect this project"))
                "no model")
       (funcall (nth 1 (funcall start "emacs-as-harness" "Where is the session root set?"))
                "Done" nil)
       (funcall start "emacs-as-harness" "Why does C-c c differ in this buffer?")
       (call-interactively 'emacs-as-harness-list-conversations)
       ; UI-13: The list of Conversations, its words and first example
       (assert-equal '("emacs-as-harness"
                       "  running  Why does C-c c differ in this buffer?"
                       "  waiting  Where is the session root set?"
                       "e-unit.el"
                       "  failed   Inspect this project")
                     (list-test--lines)
                     "the record's first example, without the fork"))))

  ; UI-13: The list of Conversations, "one to a line"
  (deftest list-cuts-a-long-first-message-at-the-windows-edge ()
    (list-test--call
     (lambda (start)
       (funcall start "project" (make-string 300 ?x))
       (call-interactively 'emacs-as-harness-list-conversations)
       (let ((lines (list-test--lines)))
         ; UI-13: The list of Conversations, "one to a line"
         (assert-equal (list 2 t t)
                       (list (length lines)
                             (string-prefix-p "  running  xxxx" (or (nth 1 lines) ""))
                             (< (string-width (or (nth 1 lines) ""))
                                (window-body-width)))
                       "one line, no wider than the window")))))

  ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
  ; UC-61: Follow several Conversations at once, Main success scenario step 1
  (deftest list-is-one-however-often-it-is-asked-for ()
    (list-test--call
     (lambda (start)
       (let ((request (funcall start "project" "Inspect this project")))
         (call-interactively 'emacs-as-harness-list-conversations)
         (let ((list (current-buffer))
               (buffers (length (buffer-list)))
               (runtime (etaf-runtime-for-buffer (current-buffer))))
           (delete-other-windows)
           (switch-to-buffer (get-buffer-create " *list-other*"))
           (call-interactively 'emacs-as-harness-list-conversations)
           ; UI-13: The list of Conversations, "when the user runs the command emacs-as-harness-list-conversations"
           (assert-equal (list t t (1+ buffers))
                         (list (eq list (current-buffer))
                               (eq runtime (etaf-runtime-for-buffer list))
                               (length (buffer-list)))
                         "the list there is is shown, and no other is made")
           (kill-buffer list)
           (let ((emacs-as-harness-event-functions nil))
             (funcall (nth 1 request) "Done" nil))
           (call-interactively 'emacs-as-harness-list-conversations)
           ; UI-13: The list of Conversations, its words
           (assert-equal '("project" "  waiting  Inspect this project")
                         (list-test--lines)
                         "a list made anew shows how each Conversation stands now"))))))

  ; UC-61: Follow several Conversations at once, Main success scenario step 1
  ; IO-57: The events an Extension can follow, Each field: type and session-id
  (deftest list-takes-up-a-conversation-that-starts ()
    (list-test--call
     (lambda (start)
       (call-interactively 'emacs-as-harness-list-conversations)
       (funcall start "e-unit.el" "Inspect this project")
       ; UI-13: The list of Conversations, "keeps the list up to date while it is shown"
       (assert-equal '("e-unit.el" "  running  Inspect this project")
                     (list-test--lines)
                     "the first, in a list that was empty")
       (funcall start "emacs-as-harness" "Where is the session root set?")
       ; UI-13: The list of Conversations, "the newest first"
       (assert-equal '("emacs-as-harness"
                       "  running  Where is the session root set?"
                       "e-unit.el"
                       "  running  Inspect this project")
                     (list-test--lines)
                     "one of another Project, the newest, above"))))

  ; UC-61: Follow several Conversations at once, Main success scenario step 1
  ; DD-20: Conversation status
  (deftest list-follows-each-status ()
    (list-test--call
     (lambda (start)
       (call-interactively 'emacs-as-harness-list-conversations)
       (let ((first (funcall start "project" "First"))
             (second (funcall start "project" "Second")))
         (funcall (nth 3 first) 'asking)
         ; UI-13: The list of Conversations, "keeps the list up to date while it is shown"
         (assert-equal '("project" "  running  Second" "  asking   First")
                       (list-test--lines)
                       "asking")
         (funcall (nth 3 first) 'running)
         (funcall (nth 1 first) "Done" nil)
         ; UI-13: The list of Conversations, "keeps the list up to date while it is shown"
         (assert-equal '("project" "  running  Second" "  waiting  First")
                       (list-test--lines)
                       "waiting")
         (funcall (nth 2 second) "no model")
         ; UI-13: The list of Conversations, "keeps the list up to date while it is shown"
         (assert-equal '("project" "  failed   Second" "  waiting  First")
                       (list-test--lines)
                       "failed")))))

  ; UI-13: The list of Conversations, "keeps the list up to date while it is shown"
  ; ETAF, a text application framework for Emacs, A view of messages follows its newest text, and stays where the user scrolled
  (deftest list-is-up-to-date-once-shown-again ()
    (list-test--call
     (lambda (start)
       (let ((request (funcall start "project" "Inspect this project")))
         (call-interactively 'emacs-as-harness-list-conversations)
         (let ((list (current-buffer)))
           (delete-other-windows)
           (switch-to-buffer (get-buffer-create " *list-other*"))
           (funcall (nth 1 request) "Done" nil)
           (switch-to-buffer list)
           ; UI-13: The list of Conversations, "keeps the list up to date while it is shown"
           (assert-equal '("project" "  waiting  Inspect this project")
                         (list-test--lines)
                         "what came while no window showed it")))))))
