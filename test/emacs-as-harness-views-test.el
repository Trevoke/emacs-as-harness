;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(require 'emacs-as-harness)


(require 'emacs-as-harness-views)

(defvar views-test--hooked
  (and (memq 'emacs-as-harness-views--follow emacs-as-harness-event-functions) t)
  "Whether loading the views had them follow the events")

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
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
  "The header line of BUFFER, then its lines."
  (with-current-buffer buffer
    (cons header-line-format
          (split-string (buffer-substring-no-properties (point-min) (point-max))
                        "\n"))))

(defvar views-test--message "Inspect this project")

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

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision and Consequences
; ADR-16: Build the harness's own features as Extensions, Decision
(deftest views-use-of-the-core-what-an-extension-can ()
  ; ADR-16: Build the harness's own features as Extensions, Decision
  (assert-equal '(emacs-as-harness emacs-as-harness-conversation
                                   emacs-as-harness-event-functions
                                   emacs-as-harness-view-session-id)
                (sort (delete-dups (views-test--core-names (views-test--forms)))
                      (lambda (a b) (string< a b)))
                "the core's documented function, hook, and variable, and nothing else of it")
  ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
  (assert-equal nil
                (with-temp-buffer
                  (insert-file-contents (locate-library "emacs-as-harness.el"))
                  (re-search-forward "etaf\\|harness-views" nil t))
                "the core names neither the views nor ETAF")
  ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
  (assert-equal nil
                (with-temp-buffer
                  (insert-file-contents views-test--file)
                  (let ((case-fold-search t))
                    (re-search-forward "etaf" nil t)))
                "the views name no ETAF")
  ; ADR-16: Build the harness's own features as Extensions, Decision
  (assert-equal t views-test--hooked "loading the views has them follow the events"))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
(deftest views-are-ordinary-read-only-text ()
  (let ((views-test--message
         "(defun f ()\n\t1)   \nand a line that is wider than the window, so that Emacs wraps it where the window ends and nowhere in the text itself"))
    (views-test--call
     (lambda (buffer _ _)
       (with-current-buffer buffer
         ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
         (assert-equal '(t t nil nil t)
                       (list (and (derived-mode-p 'special-mode) t)
                             buffer-read-only
                             truncate-lines
                             truncate-partial-width-windows
                             word-wrap)
                       "a read-only Buffer of its own mode, whose lines Emacs wraps between words")
         ; UI-68: The view of one Conversation, "The view follows the newest text while point is at its end"
         (assert-equal 101 scroll-conservatively
                       "a window that loses or gains lines keeps the newest text at its foot")
         ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
         (assert-equal (concat "user\n" views-test--message)
                       (buffer-substring-no-properties (point-min) (point-max))
                       "the text is that of the message, no more and no less"))))))

(defun views-test--changes (buffer function)
  "Call FUNCTION, and return the first place in BUFFER that was changed, or nil."
  (let ((first nil))
    (with-current-buffer buffer
      (add-hook 'before-change-functions
                (lambda (from _) (setq first (min from (or first from))))
                nil t))
    (funcall function)
    first))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
(deftest views-put-in-only-what-is-new ()
  (views-test--call
   (lambda (buffer request conversation)
     (let ((end (with-current-buffer buffer (point-max))))
       ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
       (assert-equal end
                     (views-test--changes
                      buffer (lambda () (views-test--answer (funcall request) "Done")))
                     "an answer changes nothing above where it is put in"))
     (with-current-buffer buffer
       (setq-local before-change-functions nil))
     ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
     (assert-equal nil
                   (views-test--changes
                    buffer (lambda () (emacs-as-harness--set-status conversation 'running)))
                   "an event that brings nothing to show changes no text"))))

; IO-58: What an Extension can do with a Conversation, Each field: shown
(deftest views-take-a-reply-away-once-a-message-follows ()
  (views-test--call
   (lambda (buffer request conversation)
     (let ((end (with-current-buffer buffer (point-max))))
       (funcall (nth 2 (funcall request)) "HTTP 500")
       (let ((first (views-test--changes
                     buffer
                     (lambda ()
                       (emacs-as-harness--set-status conversation 'running)
                       (emacs-as-harness--add conversation
                                              '((role . "user") (content . "And again"))
                                              'message)))))
         ; IO-58: What an Extension can do with a Conversation, Each field: shown
         (assert-equal '("running" "user" "Inspect this project" "user" "And again")
                       (views-test--lines buffer)
                       "the reply is gone, and the message stands after the last one")
         ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
         (assert-equal end first "nothing above the reply is touched"))))))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
(deftest views-copy-a-message-as-it-was-sent ()
  (let ((views-test--message
         (concat "(defun f ()\n\t(list 1   \n\t      2))  \n" (make-string 200 ?x))))
    (views-test--call
     (lambda (buffer request _)
       (views-test--answer (funcall request) "Done")
       (let ((kill-ring nil)
             (kill-ring-yank-pointer nil)
             (interprogram-cut-function nil)
             (interprogram-paste-function nil)
             (transient-mark-mode t))
         (goto-char (point-min))
         (forward-line 1)
         (push-mark (point) t t)
         (search-forward "xxx\nassistant")
         (forward-line 0)
         (backward-char)
         (execute-kbd-macro (kbd "M-w"))
         ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
         (assert-equal views-test--message (current-kill 0 t)
                       "a tab, spaces at a line's end, and a wide line are copied"))))))

; UI-68: The view of one Conversation, its words and first example
; IO-58: What an Extension can do with a Conversation, Each field: shown, role, content, and line
(deftest views-show-the-status-and-what-is-shown ()
  (let ((views-test--message "Why does C-c c differ in this buffer?"))
    (views-test--call
     (lambda (buffer request conversation)
       (views-test--answer (funcall request) nil
                           "[{\"id\":\"call_1\",\"function\":{\"name\":\"describe_key\",\"arguments\":\"{\\\"target\\\":\\\"C-c c\\\"}\"}}]")
       (dotimes (_ 10) (accept-process-output nil 0.01))
       (views-test--answer (funcall request) "In this buffer C-c c runs org-capture.")
       ; UI-68: The view of one Conversation, its words and first example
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
         ; UI-68: The view of one Conversation, its words
         (assert-equal 'bold
                       (get-text-property (match-beginning 0) 'face)
                       "a role is in bold"))))))

; UI-68: The view of one Conversation, its words
; IO-58: What an Extension can do with a Conversation, Each field: content
(deftest views-show-each-line-of-a-content ()
  (let ((views-test--message "one\n\n  two"))
    (views-test--call
     (lambda (buffer request _)
       ; IO-58: What an Extension can do with a Conversation, Each field: content
       (assert-equal '("running" "user" "one" "" "  two")
                     (views-test--lines buffer)
                     "an empty line of a content is an empty line")
       (views-test--answer (funcall request) nil)
       ; IO-58: What an Extension can do with a Conversation, Each field: content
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
       ; UI-68: The view of one Conversation, its words
       (assert-equal '("running" "user" "")
                     (seq-take (views-test--lines buffer) 3)
                     "the status, then the message under its role")
       ; UC-56: Inspect a project read-only, Main success scenario step 2
       (assert-equal t (and (member "and more" (views-test--lines buffer)) t)
                     "the user's message is in it")))))

; UC-56: Inspect a project read-only, Main success scenario step 2
(deftest views-open-only-as-a-conversation-starts ()
  (dolist (first '(message status answered))
    (views-test--call
     (lambda (buffer _ _)
       (kill-buffer buffer)
       (setq emacs-as-harness-views--views nil)
       (let ((window (selected-window))
             (buffers (buffer-list))
             (session-id (caar emacs-as-harness--conversations)))
         (dolist (type (list first 'answered))
           (emacs-as-harness-views--follow (list :type type :session-id session-id))
           ; UC-56: Inspect a project read-only, Main success scenario step 2
           (assert-equal (list t nil)
                         (list (eq window (selected-window))
                               (seq-difference (buffer-list) buffers))
                         (format "%s first: no view opens at %s" first type))))))))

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
                   (views-test--lines buffer)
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
       ; UI-68: The view of one Conversation, its words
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
     (let ((lines (views-test--lines buffer)))
       ; UC-59: Get the model's answer in a Conversation, Extension 4b
       (assert-equal '("waiting" "user" "Inspect this project" "assistant" "Done")
                     (butlast lines)
                     "the answer is shown")
       ; UI-43: The reply where a transcript cannot be written
       (assert-equal t (string-prefix-p
                        "The transcript cannot be written, and lacks what came last: "
                        (car (last lines)))
                     "with the reply after it")))))

(defun views-test--add (conversation content)
  "Have the CONVERSATION get CONTENT, an answer."
  (emacs-as-harness--add conversation
                         `((role . "assistant") (content . ,content))
                         'answered))

(defun views-test--lines-of (count)
  "A text of COUNT lines."
  (mapconcat (lambda (n) (format "line %d" n)) (number-sequence 1 count) "\n"))

(defun views-test--place (window)
  "Where WINDOW is in its Buffer: its point and its start."
  (list (window-point window) (window-start window)))

(defun views-test--end-in-window-p (window)
  "Whether WINDOW starts so that the end of its Buffer is in it."
  (with-current-buffer (window-buffer window)
    (<= (count-screen-lines (window-start window) (point-max) nil window)
        (window-body-height window))))

(defun views-test--newest-p (window)
  "Whether WINDOW has point at the end of its Buffer, and starts so that the end
is in it."
  (with-current-buffer (window-buffer window)
    (and (= (window-point window) (point-max))
         (views-test--end-in-window-p window))))

; UI-68: The view of one Conversation, "The view follows the newest text while point is at its end"
(deftest views-follow-the-newest-text-at-the-end ()
  (let ((views-test--message (views-test--lines-of 60)))
    (views-test--call
     (lambda (_ request conversation)
       (let ((window (selected-window)))
         ; UI-68: The view of one Conversation, "The view follows the newest text while point is at its end"
         (assert-equal t (views-test--newest-p window) "it opens at its newest text")
         (views-test--answer (funcall request) (views-test--lines-of 40))
         ; UI-68: The view of one Conversation, "The view follows the newest text while point is at its end"
         (assert-equal t (views-test--newest-p window) "it follows an answer")
         (views-test--add conversation "second")
         ; UI-68: The view of one Conversation, "The view follows the newest text while point is at its end"
         (assert-equal t (views-test--newest-p window) "and the next one"))))))

; UI-68: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
(deftest views-stay-once-scrolled-up ()
  (views-test--call
   (lambda (_ request conversation)
     (views-test--answer (funcall request) (views-test--lines-of 60))
     (execute-kbd-macro (kbd "M-v"))
     (let ((place (views-test--place (selected-window))))
       (views-test--add conversation "second")
       ; UI-68: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
       (assert-equal place (views-test--place (selected-window))
                     "after M-v the text stays where the user is")))))

; UI-68: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
(deftest views-are-read-from-the-start-by-emacs-keys ()
  (views-test--call
   (lambda (_ request conversation)
     (let ((window (selected-window)))
       (views-test--answer (funcall request) (views-test--lines-of 60))
       (execute-kbd-macro (kbd "M-<"))
       ; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
       (recenter 0)
       ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
       (assert-equal '(1 1) (views-test--place window)
                     "M-< shows the first message, point at its start")
       (dolist (key '("C-v" "M-v" "<next>" "<prior>" "C-n"))
         (let ((before (views-test--place window)))
           (execute-kbd-macro (kbd key))
           ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
           (assert-equal nil (equal before (views-test--place window))
                         (format "%s scrolls or moves" key))))
       (let ((before (views-test--place window)))
         (views-test--add conversation "second")
         ; UI-68: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
         (assert-equal before (views-test--place window)
                       "an answer that comes meanwhile moves nothing"))
       (execute-kbd-macro (kbd "M->"))
       (views-test--add conversation (views-test--lines-of 30))
       ; UI-68: The view of one Conversation, "The view follows the newest text while point is at its end"
       (assert-equal t (views-test--newest-p window)
                     "after M-> the next answer is followed")))))

; UI-68: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
(deftest views-stay-with-the-end-in-sight-and-point-above-it ()
  (dolist (key '("C-p C-p" "C-r Inspect RET"))
    (views-test--call
     (lambda (_ request conversation)
       (let ((window (selected-window)))
         (views-test--answer (funcall request) "Done")
         (execute-kbd-macro (kbd key))
         ; UI-68: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
         (assert-equal (list t nil) (list (views-test--end-in-window-p window)
                                          (= (window-point window) (point-max)))
                       (format "after %s, point is above the end, which is in sight" key))
         (let ((place (views-test--place window)))
           (views-test--add conversation (views-test--lines-of 60))
           ; UI-68: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
           (assert-equal place (views-test--place window)
                         (format "after %s, with the end in sight, nothing moves" key)))
         (execute-kbd-macro (kbd "M->"))
         (views-test--add conversation (views-test--lines-of 60))
         ; UI-68: The view of one Conversation, "The view follows the newest text while point is at its end"
         (assert-equal t (views-test--newest-p window)
                       (format "after %s and M->, the next is followed" key)))))))

; UI-68: The view of one Conversation, "it does not move while the user has text selected in it"
(deftest views-do-not-move-while-text-is-selected ()
  (dolist (where '(at-the-end higher-up))
    (views-test--call
     (lambda (buffer request conversation)
       (let ((transient-mark-mode t)
             (window (selected-window)))
         (views-test--answer (funcall request) (views-test--lines-of 60))
         (when (eq where 'higher-up)
           (execute-kbd-macro (kbd "M-v")))
         (push-mark (point) t t)
         (forward-line -3)
         (when (eq where 'at-the-end)
           (exchange-point-and-mark))
         (let ((selected (buffer-substring (region-beginning) (region-end)))
               (place (views-test--place window)))
           (setq deactivate-mark nil)
           (views-test--add conversation "second")
           (views-test--add conversation "third")
           ; UI-68: The view of one Conversation, "it does not move while the user has text selected in it"
           (assert-equal (list selected place t nil)
                         (list (buffer-substring (region-beginning) (region-end))
                               (views-test--place window)
                               (region-active-p)
                               (buffer-local-value 'deactivate-mark buffer))
                         (format "%s: the selection stays, and nothing moves" where))))))))

; UI-68: The view of one Conversation, "it does not move while the user has text selected in it"
(deftest views-do-not-move-another-window-while-text-is-selected ()
  (views-test--call
   (lambda (_ request conversation)
     (let ((transient-mark-mode t))
       (views-test--answer (funcall request) (views-test--lines-of 60))
       (let* ((at-end (selected-window))
              (selecting (split-window)))
         (select-window selecting)
         (execute-kbd-macro (kbd "M-v"))
         (push-mark (point) t t)
         (forward-line -3)
         (let ((place (views-test--place at-end)))
           (views-test--add conversation "second")
           ; UI-68: The view of one Conversation, "it does not move while the user has text selected in it"
           (assert-equal place (views-test--place at-end)
                         "a second window at the end stays as well")))))))

; UI-68: The view of one Conversation, "The view follows the newest text while point is at its end"
(deftest views-follow-in-each-window-by-itself ()
  (dolist (selected '(follower stayer))
    (views-test--call
     (lambda (_ request conversation)
       (views-test--answer (funcall request) (views-test--lines-of 60))
       (let ((stayer (selected-window))
             (follower (split-window)))
         (execute-kbd-macro (kbd "M-<"))
         (select-window follower)
         (execute-kbd-macro (kbd "M->"))
         (when (eq selected 'stayer)
           (select-window stayer))
         (let ((place (views-test--place stayer)))
           (views-test--add conversation (views-test--lines-of 30))
           ; UI-68: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
           (assert-equal (list place t)
                         (list (views-test--place stayer)
                               (views-test--newest-p follower))
                         (format "the %s selected: one stays, the other follows"
                                 selected))))))))

; UI-68: The view of one Conversation, "The view follows the newest text while point is at its end"
(deftest views-are-at-the-newest-text-when-shown-again ()
  (dolist (in '(the-same-window a-window-new-to-it))
    (dolist (left '(at-the-end scrolled-away))
      (views-test--call
       (lambda (buffer request conversation)
         (views-test--answer (funcall request) (views-test--lines-of 60))
         (when (eq left 'scrolled-away)
           (execute-kbd-macro (kbd "M-v")))
         (let ((point (point)))
           (switch-to-buffer (get-buffer-create " *views-other*"))
           (views-test--add conversation "second")
           (when (eq in 'a-window-new-to-it)
             (set-window-prev-buffers (selected-window) nil))
           (switch-to-buffer buffer)
           ; UI-68: The view of one Conversation, "The view follows the newest text while point is at its end"
           (assert-equal (if (eq left 'at-the-end) (point-max) point)
                         (window-point)
                         (format "%s, left %s" in left))))))))
; UI-68: The view of one Conversation, "The view follows the newest text while point is at its end"
; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
(deftest views-follow-in-a-window-on-another-frame ()
  (views-test--call
   (lambda (buffer request _)
     (let ((process (let ((process-connection-type 'pty))
                      (start-process "pty" nil "sleep" "20")))
           (frame nil))
       (unwind-protect
           (progn
             (switch-to-buffer (get-buffer-create " *views-other*"))
             (setq frame (make-frame `((window-system . nil)
                                       (tty . ,(process-tty-name process))
                                       (tty-type . "xterm"))))
             (let ((window (frame-selected-window frame)))
               (set-window-buffer window buffer)
               (set-window-point window (with-current-buffer buffer (point-max)))
               (views-test--answer (funcall request) (views-test--lines-of 40))
               ; UI-68: The view of one Conversation, "The view follows the newest text while point is at its end"
               (assert-equal (with-current-buffer buffer (point-max))
                             (window-point window)
                             "a window on another frame that was at the end is at the new one")))
         (when frame
           (delete-frame frame t))
         (delete-process process))))))

; UI-68: The view of one Conversation, "it does not move while the user has text selected in it"
(deftest views-do-not-move-in-no-window-while-text-is-selected ()
  (views-test--call
   (lambda (buffer request _)
     (let ((transient-mark-mode t))
       (switch-to-buffer (get-buffer-create " *views-other*"))
       (with-current-buffer buffer
         (goto-char (point-min))
         (push-mark (point) t t)
         (goto-char (point-max))
         (let ((end (point)))
           (views-test--answer (funcall request) "Done")
           ; UI-68: The view of one Conversation, "it does not move while the user has text selected in it"
           (assert-equal (list 1 end t)
                         (list (mark) (point) (region-active-p))
                         "with text selected up to its end, point stays where it was")))))))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
(deftest views-are-not-marked-as-modified ()
  (views-test--call
   (lambda (buffer request _)
     ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
     (assert-equal nil (buffer-modified-p buffer) "not as it opens")
     (views-test--answer (funcall request) "Done")
     ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
     (assert-equal nil (buffer-modified-p buffer) "nor once an answer is put in"))))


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

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
(deftest views-open-none-once-the-user-killed-one ()
  (views-test--call
   (lambda (buffer request _)
     (kill-buffer buffer)
     (let ((buffers (length (buffer-list)))
           (told nil))
       (cl-letf (((symbol-function 'emacs-as-harness--say)
                  (lambda (text) (push text told))))
         (views-test--answer (funcall request) "Done"))
       ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
       (assert-equal (list 1 buffers)
                     (list (length told) (length (buffer-list)))
                     "the notice alone is given, and no view is opened")))))

; UI-46: The reply where a function that follows events fails
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
(deftest views-leave-nothing-where-one-cannot-be-opened ()
  (dolist (where '(at-pop-to-buffer once-it-is-shown))
    (let ((told nil)
          (other (get-buffer-create " *views-before*"))
          (say (symbol-function 'emacs-as-harness--say))
          (pop (symbol-function 'pop-to-buffer))
          (recenter (symbol-function 'recenter)))
      (save-window-excursion
        (cl-letf (((symbol-function 'pop-to-buffer)
                   (if (eq where 'at-pop-to-buffer)
                       (lambda (&rest _) (error "Injected"))
                     pop))
                  ((symbol-function 'recenter)
                   (if (eq where 'once-it-is-shown)
                       (lambda (&rest _) (error "Injected"))
                     recenter))
                  ((symbol-function 'emacs-as-harness--say)
                   (lambda (text) (push text told) (funcall say text))))
          (switch-to-buffer other)
          (views-test--call
           (lambda (_ request conversation)
             ; UI-46: The reply where a function that follows events fails
             (assert-equal '("emacs-as-harness-views--follow failed: Injected") told
                           (format "%s: the user is told that the function failed" where))
             ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
             (assert-equal '(1 " *views-before*" nil)
                           (list (length (window-list))
                                 (buffer-name (window-buffer (selected-window)))
                                 (seq-find (lambda (name)
                                             (string-prefix-p "Inspect this project (" name))
                                           (mapcar #'buffer-name (buffer-list))))
                           "the window is as it was, and no Buffer is left for the view")
             (views-test--answer (funcall request) "Done")
             ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
             (assert-equal t (with-temp-buffer
                               (insert-file-contents
                                (plist-get (emacs-as-harness-conversation
                                            (caar emacs-as-harness--conversations))
                                           :transcript))
                               (and (search-forward "Done" nil t) t))
                           "the Conversation goes on"))))))))
