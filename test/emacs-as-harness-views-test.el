;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(require 'lisp-mnt)
(require 'emacs-as-harness)

; ADR-6: Show Conversations with ETAF, apart from the core, Consequences
(if (not (locate-library "etaf"))
    (message "Skipped emacs-as-harness-views-test.el: ETAF is not in ../emacs-taf")

  (require 'emacs-as-harness-views)

  (defvar views-test--hooked
    (and (memq 'emacs-as-harness-views--follow emacs-as-harness-event-functions) t)
    "Whether loading the views had them follow the events")

  ; ADR-6: Show Conversations with ETAF, apart from the core, Consequences
  (remove-hook 'emacs-as-harness-event-functions #'emacs-as-harness-views--follow)

  (defvar views-test--file (locate-library "emacs-as-harness-views.el"))

  (defun views-test--forms ()
    "The forms of the file of the views."
    (with-temp-buffer
      (insert-file-contents views-test--file)
      (let ((forms nil))
        (condition-case nil
            (while t (push (read (current-buffer)) forms))
          (end-of-file (nreverse forms))))))

  (defun views-test--core-names (form)
    "The names of the harness in FORM that are not the views' own."
    (cond ((and (symbolp form)
                (string-prefix-p "emacs-as-harness" (symbol-name form))
                (not (string-prefix-p "emacs-as-harness-views" (symbol-name form))))
           (list form))
          ((consp form) (append (views-test--core-names (car form))
                                (views-test--core-names (cdr form))))
          ((vectorp form) (views-test--core-names (append form nil)))))

  (defun views-test--lines (buffer)
    "The header line of BUFFER, then its lines, without the space at their ends and
the empty ones last."
    (with-current-buffer buffer
      (let ((lines (mapcar #'string-trim-right
                           (split-string (buffer-substring-no-properties
                                          (point-min) (point-max))
                                         "\n"))))
        (while (and lines (equal (car (last lines)) ""))
          (setq lines (butlast lines)))
        (cons header-line-format lines))))

  (defvar views-test--message "Inspect this project")

  (defun views-test--unwrapped (lines)
    "LINES, with the reply about the transcript as one again where it was wrapped."
    (let ((start (seq-position lines "The transcript"
                               (lambda (line prefix) (string-prefix-p prefix line)))))
      (if start
          (append (seq-take lines start)
                  (list (string-join (seq-drop lines start) " ")))
        lines)))

  (defun views-test--call (function &optional modes)
    "Start a Conversation with the command, its view alone following the events,
and whose requests are kept and not sent. The transcript gets MODES before the
first message, which `views-test--message' gives. Call FUNCTION with the view's
Buffer, what gives the arguments of the last request, and the Conversation."
    (let* ((root (file-name-as-directory (make-temp-file "views-" t)))
           (emacs-as-harness-session-root root)
           (emacs-as-harness-provider-endpoint "http://127.0.0.1:9/v1")
           (emacs-as-harness-model "test-model")
           (emacs-as-harness--conversations nil)
           (emacs-as-harness--requests nil)
           (emacs-as-harness-views--views nil)
           (emacs-as-harness-event-functions (list #'emacs-as-harness-views--follow))
           (request nil)
           (buffers (buffer-list)))
      (unwind-protect
          (save-window-excursion
            (delete-other-windows)
            (cl-letf (((symbol-function 'emacs-as-harness--project-root)
                       (lambda () root))
                      ((symbol-function 'emacs-as-harness--raw-api-request)
                       (lambda (&rest arguments) (setq request arguments) #'ignore))
                      ((symbol-function 'read-string)
                       (lambda (&rest _)
                         (when modes
                           (set-file-modes
                            (car (directory-files root t "\\.org\\'")) modes))
                         views-test--message)))
              (call-interactively 'emacs-as-harness-start-conversation)
              (funcall function
                       (window-buffer (selected-window))
                       (lambda () request)
                       (cdar emacs-as-harness--conversations))))
        (dolist (buffer (seq-difference (buffer-list) buffers))
          (when (buffer-live-p buffer)
            (kill-buffer buffer)))
        (delete-directory root t))))

  (defun views-test--answer (request content &optional calls)
    "Give REQUEST the answer CONTENT, or CALLS, the JSON of its Tool calls."
    (funcall (nth 1 request) content (and calls (json-parse-string calls))))

  ; ADR-6: Show Conversations with ETAF, apart from the core, Consequences
  (deftest views-are-built-on-the-versions-etaf-states ()
    (let ((stated (lm-with-file views-test--file (lm-package-requires))))
      (dolist (case '(("etaf" etaf "0.3.27") ("ebox" ebox "3.1.20") ("ecss" ecss "0.1.5")))
        (pcase-let ((`(,library ,package ,version) case))
          ; ADR-6: Show Conversations with ETAF, apart from the core, Consequences
          (assert-equal version
                        (lm-with-file (locate-library (concat library ".el"))
                                      (lm-header "version"))
                        (format "ETAF's own file states the version of %s tried" library))
          ; ADR-6: Show Conversations with ETAF, apart from the core, Consequences
          (assert-equal (list version) (cdr (assq package stated))
                        (format "the views state that version of %s" library))))))

  ; ADR-6: Show Conversations with ETAF, apart from the core, Decision and Consequences
  ; ADR-16: Build the harness's own features as Extensions, Decision
  (deftest views-use-of-the-core-what-an-extension-can ()
    ; ADR-16: Build the harness's own features as Extensions, Decision
    (assert-equal '(emacs-as-harness emacs-as-harness-conversation
                                     emacs-as-harness-event-functions
                                     emacs-as-harness-view-session-id)
                  (sort (delete-dups (views-test--core-names (views-test--forms)))
                        (lambda (a b) (string< a b)))
                  "the core's documented function, hook, and variable, and nothing else of it")
    ; ADR-6: Show Conversations with ETAF, apart from the core, Decision
    (assert-equal nil
                  (with-temp-buffer
                    (insert-file-contents (locate-library "emacs-as-harness.el"))
                    (re-search-forward "etaf\\|harness-views" nil t))
                  "the core names neither the views nor ETAF")
    ; ADR-16: Build the harness's own features as Extensions, Decision
    (assert-equal t views-test--hooked "loading the views has them follow the events"))

  ; UI-57: The view of one Conversation, its words and first example
  ; IO-56: What an Extension can do with a Conversation, Each field: shown, role, content, and line
  (deftest views-show-the-status-and-what-is-shown ()
    (let ((views-test--message "Why does C-c c differ in this buffer?"))
      (views-test--call
       (lambda (buffer request conversation)
         (views-test--answer (funcall request) nil
                             "[{\"id\":\"call_1\",\"function\":{\"name\":\"describe_key\",\"arguments\":\"{\\\"target\\\":\\\"C-c c\\\"}\"}}]")
         (dotimes (_ 10) (accept-process-output nil 0.01))
         (views-test--answer (funcall request) "In this buffer C-c c runs org-capture.")
         ; UI-57: The view of one Conversation, its words and first example
         (assert-equal '("waiting"
                         "user"
                         "Why does C-c c differ in this buffer?"
                         "describe_key C-c c"
                         "assistant"
                         "In this buffer C-c c runs org-capture.")
                       (views-test--lines buffer)
                       "the status, then each message under its role, with the request's line")
         (with-current-buffer buffer
           (goto-char (point-min))
           (re-search-forward "^user")
           ; UI-57: The view of one Conversation, its words
           (assert-equal 'bold
                         (plist-get (get-text-property (match-beginning 0) 'face) :weight)
                         "a role is in bold"))))))

  ; UI-57: The view of one Conversation, its words
  ; IO-56: What an Extension can do with a Conversation, Each field: content
  (deftest views-show-each-line-of-a-content ()
    (let ((views-test--message "one\n\n  two"))
      (views-test--call
       (lambda (buffer request _)
         ; IO-56: What an Extension can do with a Conversation, Each field: content
         (assert-equal '("running" "user" "one" "" "  two")
                       (views-test--lines buffer)
                       "an empty line of a content is an empty line")
         (views-test--answer (funcall request) nil)
         ; IO-56: What an Extension can do with a Conversation, Each field: content
         (assert-equal '("waiting" "user" "one" "" "  two" "assistant")
                       (views-test--lines buffer)
                       "nothing stands below the role where the content is nil")))))

  ; UC-56: Inspect a project read-only, Main success scenario step 2
  ; UI-45: The notice that a Conversation has its answer, or gets none
  (deftest views-open-as-a-conversation-starts ()
    (let ((views-test--message
           "\n  Inspect this project and tell me what it does, please \nand more"))
      (views-test--call
       (lambda (buffer _ _)
         ; UC-56: Inspect a project read-only, Main success scenario step 2
         (assert-equal (format "Inspect this project and tell me what it… (%s)"
                               (caar emacs-as-harness--conversations))
                       (buffer-name buffer)
                       "the view is in the selected window, named by the first message")
         ; UI-57: The view of one Conversation, its words
         (assert-equal '("running" "user" "")
                       (seq-take (views-test--lines buffer) 3)
                       "the status, then the message under its role")
         ; UC-56: Inspect a project read-only, Main success scenario step 2
         (assert-equal t (and (member "and more" (views-test--lines buffer)) t)
                       "the user's message is in it")))))

  ; BR-50: A Conversation goes on only once its transcript is whole, Example 5
  ; UI-43: The reply where a transcript cannot be written
  (deftest views-open-where-the-first-message-cannot-be-written ()
    (views-test--call
     (lambda (buffer request conversation)
       ; BR-50: A Conversation goes on only once its transcript is whole, Example 5
       (assert-equal nil (funcall request) "nothing is sent")
       ; UI-43: The reply where a transcript cannot be written
       (assert-equal (list "waiting"
                           "user"
                           "Inspect this project"
                           (format "The transcript cannot be written, and lacks what came last: %s."
                                   (abbreviate-file-name
                                    (plist-get (emacs-as-harness-conversation
                                                (caar emacs-as-harness--conversations))
                                               :transcript))))
                     (views-test--unwrapped (views-test--lines buffer))
                     "the view opens with the reply"))
     #o444))

  ; UC-59: Get the model's answer in a Conversation, Main success scenario step 4
  ; IO-57: The events an Extension can follow, Each field: type
  (deftest views-are-brought-up-to-date-wherever-the-user-is ()
    (views-test--call
     (lambda (buffer request _)
       (switch-to-buffer (get-buffer-create " *views-other*"))
       (with-temp-buffer
         (let ((current (current-buffer))
               (window (selected-window))
               (shown (window-buffer (selected-window))))
           (views-test--answer (funcall request) "Done")
           ; UC-59: Get the model's answer in a Conversation, Main success scenario step 4
           (assert-equal '("waiting" "user" "Inspect this project" "assistant" "Done")
                         (views-test--lines buffer)
                         "a view in no window has the answer")
           ; UC-59: Get the model's answer in a Conversation, Main success scenario step 1
           (assert-equal (list t t t)
                         (list (eq current (current-buffer))
                               (eq window (selected-window))
                               (eq shown (window-buffer (selected-window))))
                         "neither the selected window nor the current Buffer changes"))))))

  ; UC-59: Get the model's answer in a Conversation, Main success scenario steps 2 and 3
  ; IO-57: The events an Extension can follow, Each field: type
  (deftest views-show-a-tool-request-and-asking ()
    (views-test--call
     (lambda (buffer request _)
       (let ((first (funcall request)))
         ; IO-57: The events an Extension can follow, Each field: type
         (funcall (nth 3 first) 'asking)
         ; DD-20: Conversation status, asking
         (assert-equal "asking" (car (views-test--lines buffer))
                       "the status is asking as soon as it is told")
         ; IO-57: The events an Extension can follow, Each field: type
         (funcall (nth 3 first) 'running)
         ; DD-20: Conversation status, running
         (assert-equal "running" (car (views-test--lines buffer))
                       "and running once that is told")
         (views-test--answer first nil
                             "[{\"id\":\"call_1\",\"function\":{\"name\":\"read_file\",\"arguments\":\"{\\\"target\\\":\\\"x.el\\\"}\"}}]")
         ; UI-57: The view of one Conversation, its words
         (assert-equal '("running" "user" "Inspect this project" "read_file x.el")
                       (views-test--lines buffer)
                       "a request has its line as it is told of")))))

  ; UC-59: Get the model's answer in a Conversation, Extensions 1a, 3c, and 3d
  ; UI-64: The reply where the model provider gives no answer, its words
  (deftest views-show-that-no-answer-came ()
    (views-test--call
     (lambda (buffer request _)
       (funcall (nth 2 (funcall request)) "HTTP 500")
       ; UI-64: The reply where the model provider gives no answer, its words
       (assert-equal '("failed" "user" "Inspect this project"
                       "The model provider did not answer: HTTP 500.")
                     (views-test--lines buffer)
                     "the reply stands after the last message"))))

  ; UC-59: Get the model's answer in a Conversation, Extension 4b
  ; UI-43: The reply where a transcript cannot be written
  (deftest views-show-an-answer-that-cannot-be-written ()
    (views-test--call
     (lambda (buffer request conversation)
       (set-file-modes (plist-get (emacs-as-harness-conversation
                                   (caar emacs-as-harness--conversations))
                                  :transcript)
                       #o444)
       (views-test--answer (funcall request) "Done")
       (let ((lines (views-test--unwrapped (views-test--lines buffer))))
         ; UC-59: Get the model's answer in a Conversation, Extension 4b
         (assert-equal '("waiting" "user" "Inspect this project" "assistant" "Done")
                       (butlast lines)
                       "the answer is shown")
         ; UI-43: The reply where a transcript cannot be written
         (assert-equal t (string-prefix-p
                          "The transcript cannot be written, and lacks what came last: "
                          (car (last lines)))
                       "with the reply after it")))))

  ; UI-57: The view of one Conversation, "The view follows the newest text until the user scrolls away from it"
  (deftest views-follow-the-newest-text-until-the-user-scrolls-away ()
    (let ((views-test--message (mapconcat (lambda (n) (format "line %d" n))
                                          (number-sequence 1 60) "\n")))
      (views-test--call
       (lambda (buffer _ conversation)
         (let* ((runtime (etaf-runtime-for-buffer buffer))
                (holds (lambda (line) (and (member line (views-test--lines buffer)) t)))
                (add (lambda (content)
                       (emacs-as-harness--add conversation
                                              `((role . "assistant") (content . ,content))
                                              'answered))))
           ; UI-57: The view of one Conversation, how the view follows the newest text
           (assert-equal '(t nil "running")
                         (list (funcall holds "line 60") (funcall holds "line 1")
                               (car (views-test--lines buffer)))
                         "it begins at its newest text, the status at the top")
           (funcall add "first answer")
           ; UI-57: The view of one Conversation, how the view follows the newest text
           (assert-equal t (funcall holds "first answer") "it follows")
           (etaf-scroll-to runtime 'emacs-as-harness-views-conversation 3)
           (funcall add "second answer")
           ; UI-57: The view of one Conversation, how the view follows the newest text
           (assert-equal '(t nil) (list (funcall holds "line 4") (funcall holds "second answer"))
                         "scrolled away, it stays where the user is")
           (etaf-scroll-to runtime 'emacs-as-harness-views-conversation 'end)
           (funcall add "third answer")
           ; UI-57: The view of one Conversation, how the view follows the newest text
           (assert-equal t (funcall holds "third answer")
                         "back at the end, it follows again"))))))

  ; UI-57: The view of one Conversation, "The view follows the newest text until the user scrolls away from it"
  ; ETAF, a text application framework for Emacs, With the status in the header line, every key scrolls, and M-< needs a binding
  (deftest views-scroll-away-by-emacs-keys-as-they-open ()
    (views-test--call
     (lambda (buffer request conversation)
       (let ((holds (lambda (line) (and (member line (views-test--lines buffer)) t))))
         (views-test--answer (funcall request)
                             (mapconcat (lambda (n) (format "line %d" n))
                                        (number-sequence 1 60) "\n"))
         (execute-kbd-macro (kbd "M-v"))
         (emacs-as-harness--add conversation
                                '((role . "assistant") (content . "second answer"))
                                'answered)
         ; UI-57: The view of one Conversation, how the view follows the newest text
         (assert-equal '(nil nil)
                       (list (funcall holds "line 60") (funcall holds "second answer"))
                       "the user scrolls up from the view as it opened, and stays there")))))

  ; UI-57: The view of one Conversation, "The view follows the newest text until the user scrolls away from it"
  ; ETAF, a text application framework for Emacs, With the status in the header line, every key scrolls, and M-< needs a binding
  (deftest views-are-read-from-the-start-by-emacs-keys ()
    (dolist (from '(as-opened first-position))
      (views-test--call
       (lambda (buffer request conversation)
         (let* ((count 0)
                (add (lambda ()
                       (emacs-as-harness--add
                        conversation
                        `((role . "assistant")
                          (content . ,(format "message %d" (cl-incf count))))
                        'answered)))
                (top (lambda () (seq-take (cdr (views-test--lines buffer)) 4)))
                (newest (lambda () (car (last (views-test--lines buffer)))))
                (moves (lambda (key)
                         (let ((before (list (views-test--lines buffer) (point))))
                           (execute-kbd-macro (kbd key))
                           (not (equal before (list (views-test--lines buffer) (point)))))))
                (start '("user" "Inspect this project" "assistant" "message 1")))
           (views-test--answer (funcall request) "message 1")
           (setq count 1)
           (dotimes (_ 39) (funcall add))
           ; UI-57: The view of one Conversation, how the view follows the newest text
           (assert-equal "message 40" (funcall newest) "it is at its newest text")
           (when (eq from 'first-position)
             (goto-char (point-min)))
           (execute-kbd-macro (kbd "M-<"))
           ; UI-57: The view of one Conversation, how the view follows the newest text
           (assert-equal (list start t) (list (funcall top) (bobp))
                         (format "%s: M-< shows the first message, point at its start" from))
           (dolist (key '("C-v" "M-v" "<next>" "<prior>" "C-n"))
             ; UI-57: The view of one Conversation, how the view follows the newest text
             (assert-equal t (funcall moves key)
                           (format "%s: %s scrolls or moves" from key)))
           (let ((before (list (views-test--lines buffer) (point))))
             (funcall add)
             ; UI-57: The view of one Conversation, how the view follows the newest text
             (assert-equal before (list (views-test--lines buffer) (point))
                           (format "%s: an answer that comes meanwhile moves nothing" from)))
           (execute-kbd-macro (kbd "M->"))
           ; UI-57: The view of one Conversation, how the view follows the newest text
           (assert-equal '("message 41" t)
                         (list (funcall newest) (looking-at-p "[ \n]*\\'"))
                         (format "%s: M-> shows the newest text, point at its end" from))
           (funcall add)
           ; UI-57: The view of one Conversation, how the view follows the newest text
           (assert-equal "message 42" (funcall newest)
                         (format "%s: and the next answer is shown as it comes" from)))))))

  ; UI-57: The view of one Conversation, "The view follows the newest text until the user scrolls away from it"
  ; ETAF, a text application framework for Emacs, A window that shrinks under a view shows what is around point
  (deftest views-put-point-at-the-end-of-the-newest-text ()
    (views-test--call
     (lambda (_ request _)
       (let ((at-end (lambda (text)
                       (list (looking-back (regexp-quote text) (line-beginning-position))
                             (looking-at-p "[ \n]*\\'")))))
         ; UI-57: The view of one Conversation, how the view follows the newest text
         (assert-equal '(t t) (funcall at-end "Inspect this project")
                       "as it opens, point is where the text ends, not below it")
         (views-test--answer (funcall request) "Done")
         (execute-kbd-macro (kbd "M->"))
         ; UI-57: The view of one Conversation, how the view follows the newest text
         (assert-equal '(t t) (funcall at-end "Done")
                       "and so after M->")))))

  ; UI-45: The notice that a Conversation has its answer, or gets none, its words
  (deftest views-get-no-notice-while-selected ()
    (views-test--call
     (lambda (buffer request conversation)
       (let ((told (lambda (answer)
                     (let ((given nil))
                       (cl-letf (((symbol-function 'emacs-as-harness--say)
                                  (lambda (text) (push (car (split-string text " (")) given))))
                         (funcall answer))
                       given))))
         ; UI-45: The notice that a Conversation has its answer, or gets none, its words
         (assert-equal nil
                       (funcall told (lambda ()
                                       (views-test--answer (funcall request) "Done")))
                       "none while the view is selected")
         (switch-to-buffer (get-buffer-create " *views-other*"))
         ; UI-45: The notice that a Conversation has its answer, or gets none, its words
         (assert-equal '("Answered: Inspect this project")
                       (funcall told (lambda ()
                                       (emacs-as-harness--add
                                        conversation
                                        '((role . "assistant") (content . "Again"))
                                        'answered)))
                       "one once another Buffer is")))))

  ; ADR-6: Show Conversations with ETAF, apart from the core, Decision
  (deftest views-open-none-once-the-user-killed-one ()
    (views-test--call
     (lambda (buffer request _)
       (kill-buffer buffer)
       (let ((buffers (length (buffer-list)))
             (told nil))
         (cl-letf (((symbol-function 'emacs-as-harness--say)
                    (lambda (text) (push text told))))
           (views-test--answer (funcall request) "Done"))
         ; ADR-6: Show Conversations with ETAF, apart from the core, Decision
         (assert-equal (list 1 buffers)
                       (list (length told) (length (buffer-list)))
                       "the notice alone is given, and no view is opened")))))

  ; UI-46: The reply where a function that follows events fails
  ; ADR-6: Show Conversations with ETAF, apart from the core, Decision
  (deftest views-leave-nothing-where-one-cannot-be-mounted ()
    (let ((told nil)
          (other (get-buffer-create " *views-before*"))
          (say (symbol-function 'emacs-as-harness--say)))
      (save-window-excursion
        (cl-letf (((symbol-function 'etaf-mount) (lambda (&rest _) (error "Injected")))
                  ((symbol-function 'emacs-as-harness--say)
                   (lambda (text) (push text told) (funcall say text))))
          (switch-to-buffer other)
          (views-test--call
           (lambda (_ request conversation)
             ; UI-46: The reply where a function that follows events fails
             (assert-equal '("emacs-as-harness-views--follow failed: Injected") told
                           "the user is told that the function failed")
             ; ADR-6: Show Conversations with ETAF, apart from the core, Decision
             (assert-equal '(1 " *views-before*" nil)
                           (list (length (window-list))
                                 (buffer-name (window-buffer (selected-window)))
                                 (seq-find (lambda (name)
                                             (string-prefix-p "Inspect this project (" name))
                                           (mapcar #'buffer-name (buffer-list))))
                           "the window is as it was, and no Buffer is left for the view")
             (views-test--answer (funcall request) "Done")
             ; ADR-6: Show Conversations with ETAF, apart from the core, Decision
             (assert-equal t (with-temp-buffer
                               (insert-file-contents
                                (plist-get (emacs-as-harness-conversation
                                            (caar emacs-as-harness--conversations))
                                           :transcript))
                               (and (search-forward "Done" nil t) t))
                           "the Conversation goes on"))))))))
