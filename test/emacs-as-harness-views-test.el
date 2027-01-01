;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'rect)
(require 'register)
(require 'e-unit)
(require 'ert-x)
(require 'test-home)
(require 'doubles)
(require 'emacs-as-harness)


(require 'emacs-as-harness-views)

(defvar views-test--file (locate-library "emacs-as-harness-views.el"))

(defvar views-test--hooked
  (let ((emacs-as-harness-event-functions nil))
    (load views-test--file nil t)
    (and (memq 'emacs-as-harness-views--follow emacs-as-harness-event-functions) t))
  "Whether loading the views has them follow the events")

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
(remove-hook 'emacs-as-harness-event-functions #'emacs-as-harness-views--follow)

(defvar views-test--list-file (locate-library "emacs-as-harness-list.el"))

(defun views-test--forms (file)
  "The forms of FILE."
  (with-temp-buffer
    (insert-file-contents file)
    (let ((forms nil))
      (condition-case nil
          (while t (push (read (current-buffer)) forms))
        (end-of-file (nreverse forms))))))

(defun views-test--core-names (form own)
  "The names of the harness in FORM that do not begin with OWN."
  (cond ((and (symbolp form)
              (string-prefix-p "emacs-as-harness" (symbol-name form))
              (not (string-prefix-p own (symbol-name form))))
         (list form))
        ((consp form) (append (views-test--core-names (car form) own)
                              (views-test--core-names (cdr form) own)))
        ((vectorp form) (views-test--core-names (append form nil) own))))

(defun views-test--lines (buffer)
  "The header line of BUFFER, then its lines."
  (with-current-buffer buffer
    ; UI-173: The view of one Conversation, cases 5 and 7
    (cons (replace-regexp-in-string
           "\\`[-\\\\|/⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏●] \\| [0-9:]+\\'\\|   C-c .*" ""
           (substring-no-properties header-line-format))
          (split-string (buffer-substring-no-properties (point-min) (point-max))
                        "\n"))))

(defun views-test--field (buffer)
  "Where the field of the view in BUFFER begins: after its read-only text."
  (with-current-buffer buffer
    (next-single-property-change (point-min) 'read-only nil (point-max))))

(defun views-test--field-text (buffer)
  "The text of the field of the view in BUFFER."
  (with-current-buffer buffer
    (buffer-substring-no-properties (views-test--field buffer) (point-max))))

(defun views-test--type (keys)
  "Type KEYS, and return the error one of their commands signals, or nil."
  (condition-case failure
      ; A text that grows, in an ordinary Emacs Buffer, A keyboard macro after one that ended in an error of undo takes up that undo
      (let ((this-command nil))
        (execute-kbd-macro (kbd keys))
        nil)
    (error (car failure))))

(defun views-test--redisplay ()
  "Run what Emacs runs as it is about to draw each window."
  (dolist (window (window-list-1 nil nil t))
    (funcall pre-redisplay-function (list window))))

(defun views-test--visible (&optional position _window partially)
  "What `pos-visible-in-window-p' tells of the selected window in a terminal.
A terminal has no line partly in sight."
  (ignore partially)
  (let ((position (or position (point))))
    (and (<= (window-start) position)
         (< position (save-excursion
                       (goto-char (window-start))
                       (vertical-motion (floor (window-screen-lines)))
                       (point))))))

; A text that grows, in an ordinary Emacs Buffer, Batch Emacs tells nothing of what is in sight, and lays out screen lines all the same
(defvar views-test--sight #'views-test--visible
  "What stands in for `pos-visible-in-window-p' as a key is pressed.")

(defun views-test--note ()
  "Do what follows a command: draw, note what is in sight, and say the step."
  (cl-letf (((symbol-function 'pos-visible-in-window-p) views-test--sight))
    (emacs-as-harness-views--note-drawn)))

(defun views-test--press (keys)
  "Press KEYS, one key sequence, as the user does, outside any keyboard macro.
Its command is run in the selected window's Buffer, with point where it is.
Emacs draws before it reads the keys, and once their command is done.
What is in sight once the command is done is what `views-test--sight' tells."
  (views-test--redisplay)
  (with-current-buffer (window-buffer)
    (let ((this-command (key-binding (kbd keys) t)))
      (cl-letf (((symbol-function 'this-single-command-keys)
                 (lambda () (vconcat (kbd keys)))))
        (call-interactively this-command)
        (views-test--note))))
  (views-test--redisplay))

(defun views-test--said (keys)
  "Type KEYS, and return what the echo area is told."
  (let ((given nil))
    (cl-letf (((symbol-function 'message)
               (lambda (format &rest arguments)
                 (when (and format (not (equal format "")))
                   (push (apply #'format format arguments) given)))))
      (views-test--type keys))
    (nreverse given)))

(defun views-test--sent (request)
  "The contents of the messages REQUEST gives the provider."
  (mapcar (lambda (message) (cdr (assq 'content message)))
          (nth 0 (funcall request))))

(defvar views-test--message "Inspect this project")

(defvar views-test--endpoint "http://127.0.0.1:9/v1")

(defvar views-test--posts nil
  "Whether requests are made as they are, and kept as they would be posted.")

(defvar views-test--served nil
  "Whether requests that are made reach the provider at `views-test--endpoint'.")

(defun views-test--call (function &optional modes)
  "Start a Conversation with the command, its view alone following the events,
and whose requests are kept and not sent. The transcript gets MODES before the
first message, which `views-test--message' gives. Call FUNCTION with the view's
Buffer, what gives the arguments of the last request, and the Conversation."
  (doubles-with-clock
    (let* ((root (file-name-as-directory (make-temp-file "views-" t)))
           (emacs-as-harness-session-root root)
           ; A test that reaches the user's Emacs folder
           (emacs-as-harness-worktree-root (make-temp-file "views-worktrees-" t))
           (emacs-as-harness-provider-endpoint views-test--endpoint)
           (emacs-as-harness-model "test-model")
           (emacs-as-harness--conversations nil)
           (emacs-as-harness--requests nil)
           (emacs-as-harness--context-lengths nil)
           (emacs-as-harness-views--views nil)
           (emacs-as-harness-views--waiting nil)
           (emacs-as-harness-views--sent nil)
           (emacs-as-harness-views--timer nil)
           (emacs-as-harness-event-functions (list #'emacs-as-harness-views--follow
                                                   #'emacs-as-harness-artifacts--follow))
           (request nil)
           (buffers (buffer-list)))
      ; Writing tests here, Leaving nothing for the next test
      (cancel-function-timers #'emacs-as-harness-views--move)
      (unwind-protect
          (save-window-excursion
            (delete-other-windows)
            (cl-letf (((symbol-function 'emacs-as-harness--project-root)
                       (lambda () root))
                      ((symbol-function 'emacs-as-harness--raw-api-request)
                       (if views-test--posts
                           (symbol-function 'emacs-as-harness--raw-api-request)
                         (lambda (&rest arguments) (setq request arguments) #'ignore)))
                      ((symbol-function 'emacs-as-harness--http-request)
                       (if views-test--served
                           (symbol-function 'emacs-as-harness--http-request)
                         (lambda (_ _ body &rest _)
                           (when body (setq request body))
                           #'ignore)))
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
        ; Writing tests here, Leaving nothing for the next test
        (cancel-function-timers #'emacs-as-harness-views--move)
        ; UC-110: Get the model's answer in a Conversation, Extension 1b
        (let ((emacs-as-harness-event-functions nil))
          (dolist (entry emacs-as-harness--conversations)
            (emacs-as-harness--stop (cdr entry))))
        (dolist (buffer (seq-difference (buffer-list) buffers))
          (when (buffer-live-p buffer)
            ; UI-73: The question before a message not sent is lost
            (with-current-buffer buffer
              (setq kill-buffer-query-functions nil))
            (kill-buffer buffer)))
        ; A test that reaches the user's Emacs folder
        (delete-directory emacs-as-harness-worktree-root t)
        (delete-directory root t)))))

(defun views-test--answer (request content &optional calls)
  "Give REQUEST the answer CONTENT, or CALLS, the JSON of its Tool calls."
  (funcall (nth 1 request) content (and calls (json-parse-string calls))))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision and Consequences
; ADR-16: Build the harness's own features as Extensions, Decision
(deftest views-use-of-the-core-what-an-extension-can ()
  ; ADR-16: Build the harness's own features as Extensions, Decision
  (assert-equal '(emacs-as-harness emacs-as-harness-answer-change
                                   emacs-as-harness-conversation
                                   emacs-as-harness-diff
                                   emacs-as-harness-escape
                                   emacs-as-harness-escape-unseen
                                   emacs-as-harness-escape-widthless
                                   emacs-as-harness-event-functions
                                   emacs-as-harness-open-artifact
                                   emacs-as-harness-send-message
                                   emacs-as-harness-stop-conversation
                                   emacs-as-harness-undo
                                   emacs-as-harness-undo-change
                                   emacs-as-harness-view-directory
                                   emacs-as-harness-view-end
                                   emacs-as-harness-view-session-id)
                ; SG-2: Colours of the view of a Conversation, "both faces of its kind that the user can customize"
                (sort (seq-difference
                       (delete-dups (views-test--core-names
                                     (views-test--forms views-test--file)
                                     "emacs-as-harness-views"))
                       (mapcar #'cadr (seq-filter (lambda (form) (eq (car-safe form) 'defface))
                                                  (views-test--forms views-test--file))))
                      (lambda (a b) (string< a b)))
                "the core's documented functions, hook, and variables, and nothing else of it")
  ; ADR-16: Build the harness's own features as Extensions, Decision
  (assert-equal '(emacs-as-harness emacs-as-harness-conversation
                                   emacs-as-harness-conversations
                                   emacs-as-harness-event-functions
                                   emacs-as-harness-question
                                   emacs-as-harness-session-id-at-point-function
                                   emacs-as-harness-start-from-function
                                   emacs-as-harness-stop-conversation
                                   emacs-as-harness-view-directory
                                   emacs-as-harness-views
                                   emacs-as-harness-views-open)
                (sort (delete-dups (views-test--core-names
                                    (views-test--forms views-test--list-file)
                                    "emacs-as-harness-list"))
                      (lambda (a b) (string< a b)))
                "the list too: the core's documented functions, hook, and variable, and the views' function that opens one")
  ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
  (assert-equal nil
                (with-temp-buffer
                  (insert-file-contents (locate-library "emacs-as-harness.el"))
                  (re-search-forward "etaf\\|harness-views\\|harness-list" nil t))
                "the core names neither the views, the list, nor ETAF")
  ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
  (assert-equal nil
                (with-temp-buffer
                  (insert-file-contents views-test--file)
                  (let ((case-fold-search t))
                    (re-search-forward "etaf\\|harness-list" nil t)))
                "the views name neither the list nor ETAF")
  ; ADR-16: Build the harness's own features as Extensions, Decision
  (assert-equal t views-test--hooked "loading the views has them follow the events"))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
(deftest views-are-ordinary-text-read-only-above-the-field ()
  (let ((views-test--message
         "(defun f ()\n\t1)   \nand a line that is wider than the window, so that Emacs wraps it where the window ends and nowhere in the text itself"))
    (views-test--call
     (lambda (buffer _ _)
       (with-current-buffer buffer
         ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
         (assert-equal '(t nil nil nil nil t)
                       (list (and (derived-mode-p 'text-mode) t)
                             (and (derived-mode-p 'special-mode) t)
                             buffer-read-only
                             truncate-lines
                             truncate-partial-width-windows
                             word-wrap)
                       "a text Buffer of its own mode, whose lines Emacs wraps between words")
         ; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end"
         (assert-equal 101 scroll-conservatively
                       "a window that loses or gains lines keeps the newest text at its foot")
         ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
         (assert-equal (concat "You\n" views-test--message "\nMessage\n")
                       (buffer-substring-no-properties (point-min) (point-max))
                       "the text is that of the message and the field, no more and no less"))))))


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
     (let ((end (- (views-test--field buffer) (length "\nMessage\n"))))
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

; IO-153: What an Extension can do with a Conversation, Each field: shown
(deftest views-take-a-reply-away-once-a-message-follows ()
  (views-test--call
   (lambda (buffer request conversation)
     (let ((end (- (views-test--field buffer) (length "\nMessage\n"))))
       (funcall (nth 2 (funcall request)) "HTTP 500")
       (let ((first (views-test--changes
                     buffer
                     (lambda ()
                       (emacs-as-harness--set-status conversation 'running)
                       (emacs-as-harness--add conversation
                                              '((role . "user") (content . "And again"))
                                              'message)))))
         ; IO-153: What an Extension can do with a Conversation, Each field: shown
         (assert-equal '("running" "You" "Inspect this project" "You" "And again" "Message" "")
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

; UI-173: The view of one Conversation, its words and first example
; IO-153: What an Extension can do with a Conversation, Each field: shown, role, content, and line
(deftest views-show-the-status-and-what-is-shown ()
  (let ((views-test--message "Why does C-c c differ in this buffer?"))
    (views-test--call
     (lambda (buffer request conversation)
       (views-test--answer (funcall request) nil
                           "[{\"id\":\"call_1\",\"function\":{\"name\":\"describe_key\",\"arguments\":\"{\\\"target\\\":\\\"C-c c\\\"}\"}}]")
       (doubles-advance 0.1)
       (views-test--answer (funcall request) "In this buffer C-c c runs org-capture.")
       ; UI-173: The view of one Conversation, its words and first example
       (assert-equal '("waiting"
                       "You"
                       "Why does C-c c differ in this buffer?"
                       "describe_key C-c c"
                       "Assistant"
                       "In this buffer C-c c runs org-capture."
                       "Message" "")
                     (views-test--lines buffer)
                     "the status, then each message under its role, with the request's line")
       (with-current-buffer buffer
         (goto-char (point-min))
         (re-search-forward "^You")
         ; UI-173: The view of one Conversation, its words
         ; SG-2: Colours of the view of a Conversation, "a name in one face"
         (assert-equal '(emacs-as-harness-user-name emacs-as-harness-user)
                       (get-char-property (match-beginning 0) 'face)
                       "a name has the face of names"))))))

; UI-173: The view of one Conversation, its words
; IO-153: What an Extension can do with a Conversation, Each field: content
(deftest views-show-each-line-of-a-content ()
  (let ((views-test--message "one\n\n  two"))
    (views-test--call
     (lambda (buffer request _)
       ; IO-153: What an Extension can do with a Conversation, Each field: content
       (assert-equal '("running" "You" "one" "" "  two" "Message" "")
                     (views-test--lines buffer)
                     "an empty line of a content is an empty line")
       (views-test--answer (funcall request) nil)
       ; IO-146: OpenAI-style raw API interaction messages, Each field: content
       (assert-equal '("waiting" "You" "one" "" "  two" "Assistant"
                       "(The model wrote no text.)" "Message" "")
                     (views-test--lines buffer)
                     "an answer without content shows the text")
       (let ((path (emacs-as-harness--transcript-path
                    (caar emacs-as-harness--conversations))))
         (views-test--end-emacs)
         (let ((text (with-temp-buffer
                       (insert-file-contents path)
                       (buffer-string))))
           (write-region (string-replace "\n(The model wrote no text.)\n" "\n\n" text)
                         nil path nil 'silent)))
       (views-test--resume)
       ; A bar at the left of a block
       (with-current-buffer (window-buffer (selected-window))
         (assert-equal '("waiting" "You" "one" "" "  two" "Assistant" "" "Message" "")
                       (views-test--lines (current-buffer))
                       "an empty content is an empty line below the role")
         (assert-equal nil
                       (seq-filter (lambda (overlay)
                                     (and (overlay-get overlay 'emacs-as-harness-views--item-look)
                                          (= (overlay-start overlay) (overlay-end overlay))))
                                   (overlays-in (point-min) (point-max)))
                       "a name with no content leaves no empty overlay"))))))

; UC-107: Inspect a project read-only, Main success scenario step 2
; UI-70: The notice that a Conversation has its answer, or gets none
(deftest views-open-as-a-conversation-starts ()
  (let ((views-test--message
         "\n  Inspect this project and tell me what it does, please \nand more"))
    (views-test--call
     (lambda (buffer _ _)
       ; UC-107: Inspect a project read-only, Main success scenario step 2
       (assert-equal (format "Inspect this project and tell me what it… (%s)"
                             (caar emacs-as-harness--conversations))
                     (buffer-name buffer)
                     "the view is in the selected window, named by the first message")
       ; UI-173: The view of one Conversation, its words
       (assert-equal '("running" "You" "")
                     (seq-take (views-test--lines buffer) 3)
                     "the status, then the message under its role")
       ; UC-107: Inspect a project read-only, Main success scenario step 2
       (assert-equal t (and (member "and more" (views-test--lines buffer)) t)
                     "the user's message is in it")))))

; UC-107: Inspect a project read-only, Main success scenario step 2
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
           ; UC-107: Inspect a project read-only, Main success scenario step 2
           (assert-equal (list t nil)
                         (list (eq window (selected-window))
                               (seq-difference (buffer-list) buffers))
                         (format "%s first: no view opens at %s" first type))))))))

; UC-107: Inspect a project read-only, Main success scenario step 2
; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
(deftest views-open-where-the-conversation-is-stopped-as-it-starts ()
  (views-test--call
   (lambda (_ _ _)
     (let ((emacs-as-harness-event-functions
            (list (lambda (event)
                    (when (eq (plist-get event :type) 'started)
                      (emacs-as-harness-stop-conversation (plist-get event :session-id))))
                  #'emacs-as-harness-views--follow))
           (views-test--message "Stopped at once"))
       (call-interactively 'emacs-as-harness-start-conversation))
     ; UC-107: Inspect a project read-only, Main success scenario step 2
     (assert-equal '(t ("waiting" "You" "Stopped at once" "Message" ""))
                   (list (equal (caar emacs-as-harness--conversations)
                                (buffer-local-value 'emacs-as-harness-view-session-id
                                                    (window-buffer)))
                         (views-test--lines (window-buffer)))
                   "the view of the Conversation is in the selected window"))))

; BR-50: A Conversation goes on only once its transcript is whole, Example 5
; UI-43: The reply where a transcript cannot be written
(deftest views-open-where-the-first-message-cannot-be-written ()
  (views-test--call
   (lambda (buffer request conversation)
     ; BR-50: A Conversation goes on only once its transcript is whole, Example 5
     (assert-equal nil (funcall request) "nothing is sent")
     ; UI-43: The reply where a transcript cannot be written
     (assert-equal (list "waiting"
                         "You"
                         "Inspect this project"
                         (format "The transcript cannot be written, and lacks what came last: %s."
                                 (abbreviate-file-name
                                  (plist-get (emacs-as-harness-conversation
                                              (caar emacs-as-harness--conversations))
                                             :transcript)))
                         "Message" "")
                   (views-test--lines buffer)
                   "the view opens with the reply"))
   #o444))

; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
; IO-133: The events an Extension can follow, Each field: type
(deftest views-are-brought-up-to-date-wherever-the-user-is ()
  (views-test--call
   (lambda (buffer request _)
     (switch-to-buffer (get-buffer-create " *views-other*"))
     (with-temp-buffer
       (let ((current (current-buffer))
             (window (selected-window))
             (shown (window-buffer (selected-window))))
         (views-test--answer (funcall request) "Done")
         ; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
         (assert-equal '("waiting" "You" "Inspect this project" "Assistant" "Done" "Message" "")
                       (views-test--lines buffer)
                       "a view in no window has the answer")
         ; UC-110: Get the model's answer in a Conversation, Main success scenario step 1
         (assert-equal (list t t t)
                       (list (eq current (current-buffer))
                             (eq window (selected-window))
                             (eq shown (window-buffer (selected-window))))
                       "neither the selected window nor the current Buffer changes"))))))

; UC-110: Get the model's answer in a Conversation, Main success scenario steps 2 and 3
; IO-133: The events an Extension can follow, Each field: type
(deftest views-show-a-tool-request-and-asking ()
  (views-test--call
   (lambda (buffer request _)
     (let ((first (funcall request)))
       ; IO-133: The events an Extension can follow, Each field: type
       (funcall (nth 3 first) 'asking)
       ; DD-25: Conversation status, asking
       (assert-equal "asking" (car (views-test--lines buffer))
                     "the status is asking as soon as it is told")
       ; IO-133: The events an Extension can follow, Each field: type
       (funcall (nth 3 first) 'running)
       ; DD-25: Conversation status, running
       (assert-equal "running" (car (views-test--lines buffer))
                     "and running once that is told")
       (views-test--answer first nil
                           "[{\"id\":\"call_1\",\"function\":{\"name\":\"read_file\",\"arguments\":\"{\\\"target\\\":\\\"x.el\\\"}\"}}]")
       ; UI-173: The view of one Conversation, its words
       (assert-equal '("running" "You" "Inspect this project" "read_file x.el" "Message" "")
                     (views-test--lines buffer)
                     "a request has its line as it is told of")))))

; UC-110: Get the model's answer in a Conversation, Extensions 1a, 3c, and 3d
; UI-156: The reply where the model provider gives no answer, its words
(deftest views-show-that-no-answer-came ()
  (views-test--call
   (lambda (buffer request _)
     (funcall (nth 2 (funcall request)) "HTTP 500")
     ; UI-156: The reply where the model provider gives no answer, its words
     (assert-equal '("failed" "You" "Inspect this project"
                     "The model provider did not answer: HTTP 500."
                     "Message" "")
                   (views-test--lines buffer)
                   "the reply stands after the last message"))))

; UC-110: Get the model's answer in a Conversation, Extension 4b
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
       ; UC-110: Get the model's answer in a Conversation, Extension 4b
       (assert-equal '("waiting" "You" "Inspect this project" "Assistant" "Done")
                     (butlast lines 3)
                     "the answer is shown")
       ; UI-43: The reply where a transcript cannot be written
       (assert-equal t (string-prefix-p
                        "The transcript cannot be written, and lacks what came last: "
                        (car (last lines 3)))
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

; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end"
(deftest views-follow-the-newest-text-at-the-end ()
  (let ((views-test--message (views-test--lines-of 60)))
    (views-test--call
     (lambda (_ request conversation)
       (let ((window (selected-window)))
         ; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end"
         (assert-equal t (views-test--newest-p window) "it opens at its newest text")
         (views-test--answer (funcall request) (views-test--lines-of 40))
         ; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end"
         (assert-equal t (views-test--newest-p window) "it follows an answer")
         (views-test--add conversation "second")
         ; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end"
         (assert-equal t (views-test--newest-p window) "and the next one"))))))

; UI-173: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
(deftest views-stay-once-scrolled-up ()
  (views-test--call
   (lambda (_ request conversation)
     (views-test--answer (funcall request) (views-test--lines-of 60))
     (execute-kbd-macro (kbd "M-v"))
     (let ((place (views-test--place (selected-window))))
       (views-test--add conversation "second")
       ; UI-173: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
       (assert-equal place (views-test--place (selected-window))
                     "after M-v the text stays where the user is")))))

; UI-173: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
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
         ; UI-173: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
         (assert-equal before (views-test--place window)
                       "an answer that comes meanwhile moves nothing"))
       (execute-kbd-macro (kbd "M->"))
       (views-test--add conversation (views-test--lines-of 30))
       ; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end"
       (assert-equal t (views-test--newest-p window)
                     "after M-> the next answer is followed")))))

; UI-173: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
(deftest views-stay-with-the-end-in-sight-and-point-above-it ()
  (dolist (key '("C-p" "C-p C-p" "C-r Inspect RET"))
    (views-test--call
     (lambda (_ request conversation)
       (let ((window (selected-window)))
         (views-test--answer (funcall request) "Done")
         (execute-kbd-macro (kbd key))
         ; UI-173: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
         (assert-equal (list t nil) (list (views-test--end-in-window-p window)
                                          (= (window-point window) (point-max)))
                       (format "after %s, point is above the end, which is in sight" key))
         (let ((place (views-test--place window)))
           (views-test--add conversation (views-test--lines-of 60))
           ; UI-173: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
           (assert-equal place (views-test--place window)
                         (format "after %s, with the end in sight, nothing moves" key)))
         (execute-kbd-macro (kbd "M->"))
         (views-test--add conversation (views-test--lines-of 60))
         ; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end"
         (assert-equal t (views-test--newest-p window)
                       (format "after %s and M->, the next is followed" key)))))))

; UI-173: The view of one Conversation, "while the user has text selected in it, it scrolls only as far as Emacs needs to keep point in the window"
(deftest views-do-not-scroll-while-text-is-selected ()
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
               (mark (mark))
               (start (window-start window))
               (point (if (eq where 'at-the-end) 'end (window-point window))))
           (setq deactivate-mark nil)
           ; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
           (cl-letf (((symbol-function 'pos-visible-in-window-p)
                      (lambda (&rest _) t)))
             (views-test--add conversation "second")
             (views-test--add conversation "third"))
           ; UI-173: The view of one Conversation, "while the user has text selected in it, it scrolls only as far as Emacs needs to keep point in the window"
           (assert-equal (list t mark start point t nil)
                         (list (string-prefix-p
                                (car (split-string selected "\nMessage"))
                                (buffer-substring (region-beginning) (region-end)))
                               (mark)
                               (window-start window)
                               (if (and (eq where 'at-the-end)
                                        (= (window-point window) (point-max)))
                                   'end
                                 (window-point window))
                               (region-active-p)
                               (buffer-local-value 'deactivate-mark buffer))
                         (format "%s: the selection stays, and the view does not scroll" where))))))))

; UI-173: The view of one Conversation, "while the user has text selected in it, it scrolls only as far as Emacs needs to keep point in the window"
(deftest views-do-not-scroll-another-window-while-text-is-selected ()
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
         (let ((start (window-start at-end)))
           (views-test--add conversation "second")
           ; UI-173: The view of one Conversation, "while the user has text selected in it, it scrolls only as far as Emacs needs to keep point in the window"
           (assert-equal (list start (point-max))
                         (list (window-start at-end) (window-point at-end))
                         "the view does not scroll a second window at the end either, point in the field")))))))

; UI-173: The view of one Conversation, "while the user has text selected in it, it scrolls only as far as Emacs needs to keep point in the window"
; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
(deftest views-scroll-under-a-selection-only-as-far-as-keeps-point-in-sight ()
  (dolist (case '((selected nil) (selected t) (not-selected nil)))
    (pcase-let ((`(,where ,seen) case))
      (views-test--call
       (lambda (buffer request _)
         (let ((transient-mark-mode t)
               (window (selected-window)))
           (insert "a draft")
           (push-mark (- (point) 5) t t)
           (when (eq where 'not-selected)
             (select-window (split-window window) 'norecord)
             (switch-to-buffer (get-buffer-create " *views-other*")))
           (let ((start (window-start window))
                 (selection (with-current-buffer buffer
                              (buffer-substring (mark) (point))))
                 (told nil))
             (with-current-buffer buffer
               (setq deactivate-mark nil))
             (cl-letf (((symbol-function 'pos-visible-in-window-p)
                        (lambda (&rest _) seen))
                       ((symbol-function 'emacs-as-harness--say)
                        (lambda (text) (push text told))))
               (views-test--answer (funcall request) (views-test--lines-of 60)))
             ; UI-157: The reply where a function that follows events fails
             (assert-equal nil (seq-filter (lambda (text) (string-search " failed: " text))
                                           told)
                           (format "%s, point seen %s: the user is told of no failed function"
                                   where seen))
             ; UI-173: The view of one Conversation, "it scrolls only as far as Emacs needs to keep point in the window"
             (assert-equal
              (if (and (eq where 'selected) (not seen))
                  (1- (window-body-height window))
                start)
              (if (and (eq where 'selected) (not seen))
                  (with-current-buffer buffer
                    (count-lines (window-start window)
                                 (save-excursion
                                   (goto-char (window-point window))
                                   (line-beginning-position))))
                (window-start window))
              (format "%s, point seen %s: where the window starts" where seen))
             ; UI-173: The view of one Conversation, "while the user has text selected in it"
             (assert-equal (list selection t t)
                           (with-current-buffer buffer
                             (list (buffer-substring (mark) (window-point window))
                                   (= (window-point window) (point-max))
                                   mark-active))
                           (format "%s, point seen %s: the selection and point stay"
                                   where seen)))))))))

; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end"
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
           ; UI-173: The view of one Conversation, "otherwise stays still until point is there again, as after M->"
           (assert-equal (list place t)
                         (list (views-test--place stayer)
                               (views-test--newest-p follower))
                         (format "the %s selected: one stays, the other follows"
                                 selected))))))))

; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end"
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
           ; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end"
           (assert-equal (if (eq left 'at-the-end) (point-max) point)
                         (window-point)
                         (format "%s, left %s" in left))))))))

; UI-173: The view of one Conversation, its words and first example
(deftest views-have-a-field-below-the-messages ()
  (views-test--call
   (lambda (buffer request _)
     ; UI-173: The view of one Conversation, its words and first example
     (assert-equal '("running" "You" "Inspect this project" "Message" "")
                   (views-test--lines buffer)
                   "the field, beside the word Message, stands below the message")
     ; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
     (assert-equal (list (views-test--field buffer) (views-test--field buffer) "")
                   (list (window-point) (with-current-buffer buffer (point-max))
                         (views-test--field-text buffer))
                   "the view opens with point in the field, which is empty")
     (views-test--answer (funcall request) "Done")
     ; UI-173: The view of one Conversation, its words and first example
     (assert-equal '("waiting" "You" "Inspect this project" "Assistant" "Done"
                     "Message" "")
                   (views-test--lines buffer)
                   "an answer stands above the field"))))

; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
(deftest views-let-the-user-edit-the-field-alone ()
  (views-test--call
   (lambda (buffer request _)
     (views-test--answer (funcall request) "Done")
     (let ((lines (views-test--lines buffer))
           (field (views-test--field buffer)))
       (dolist (key '("x" "q" "SPC" "DEL" "RET"))
         (dolist (at (list (if (equal key "DEL") 2 1) 8 (- field 3)))
           (goto-char at)
           ; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
           (assert-equal (list 'text-read-only lines)
                         (list (views-test--type key) (views-test--lines buffer))
                         (format "%s at %d changes nothing" key at))))
       (goto-char field)
       ; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
       (assert-equal (list 'text-read-only lines)
                     (list (views-test--type "DEL") (views-test--lines buffer))
                     "DEL at the start of the field leaves the line above it")
       (views-test--type "q u i t SPC a b")
       (views-test--type "C-a")
       ; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
       (assert-equal (list "quit ab" field)
                     (list (views-test--field-text buffer) (point))
                     "letters and q are typed in the field, and C-a stops at its start")))))

; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
(deftest views-let-a-copied-message-be-edited-in-the-field ()
  (views-test--call
   (lambda (buffer _ _)
     (let ((kill-ring nil)
           (kill-ring-yank-pointer nil)
           (interprogram-cut-function nil)
           (interprogram-paste-function nil))
       (goto-char (point-min))
       (forward-line 1)
       (kill-ring-save (line-beginning-position) (line-end-position))
       (goto-char (point-max))
       ; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
       (assert-equal (list nil "Inspect the project")
                     (list (views-test--type "C-y M-b M-b M-f DEL DEL e")
                           (views-test--field-text buffer))
                     "the message is yanked and edited")))))

; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end, which is anywhere in the field"
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
(deftest views-follow-with-point-anywhere-in-the-field ()
  (dolist (back '(0 4 19))
    (dolist (where '(selected not-selected in-no-window))
      (views-test--call
       (lambda (buffer request conversation)
         (views-test--answer (funcall request) (views-test--lines-of 60))
         (insert "draft one\ndraft two")
         (backward-char back)
         (let ((window (selected-window)))
           (pcase where
             ('not-selected (select-window (split-window))
                            (execute-kbd-macro (kbd "M-<")))
             ('in-no-window (switch-to-buffer (get-buffer-create " *views-other*"))))
           (views-test--add conversation (views-test--lines-of 30))
           (when (eq where 'in-no-window)
             (switch-to-buffer buffer))
           ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
           (assert-equal (list "draft one\ndraft two" back)
                         (list (views-test--field-text buffer)
                               (- (with-current-buffer buffer (point-max))
                                  (window-point window)))
                         (format "%s, %d back: the draft and point's place in it stay"
                                 where back))
           (unless (eq where 'in-no-window)
             ; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end, which is anywhere in the field"
             (assert-equal t (views-test--end-in-window-p window)
                           (format "%s, %d back: the newest text is followed"
                                   where back)))))))))

; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end, which is anywhere in the field"
; IO-153: What an Extension can do with a Conversation, Each field: shown
(deftest views-keep-the-draft-while-a-reply-is-replaced ()
  (views-test--call
   (lambda (buffer request conversation)
     (funcall (nth 2 (funcall request)) "HTTP 500")
     (insert "draft one\ndraft two")
     (backward-char 4)
     (emacs-as-harness--set-status conversation 'running)
     (emacs-as-harness--add conversation
                            `((role . "user") (content . ,(views-test--lines-of 60)))
                            'message)
     ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
     (assert-equal '("Message" "draft one" "draft two")
                   (last (views-test--lines buffer) 3)
                   "the draft stands below the new message")
     ; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end, which is anywhere in the field"
     (assert-equal (list 4 t)
                   (list (- (point-max) (point))
                         (views-test--end-in-window-p (selected-window)))
                   "point stays at its place in the draft, and the message is followed"))))

; UC-110: Get the model's answer in a Conversation, Main success scenario step 1
; A text that grows, in an ordinary Emacs Buffer, Comparing texts that differ much takes time that grows with the square of their size
(deftest views-stay-right-where-comparing-takes-too-long ()
  (views-test--call
   (lambda (buffer request conversation)
     (funcall (nth 2 (funcall request)) "HTTP 500")
     (dolist (word '("one " "two " "three"))
       (insert word)
       (undo-boundary))
     (backward-char 4)
     (let* ((other (split-window))
            (limits nil)
            (reached (lambda (arguments)
                       (push (cons (nth 3 arguments) (nth 4 arguments)) limits)
                       (append (seq-take arguments 3) '(0)))))
       (set-window-point other 3)
       (advice-add 'replace-region-contents :filter-args reached)
       (unwind-protect
           (progn
             (emacs-as-harness--set-status conversation 'running)
             (views-test--add conversation (views-test--lines-of 3))
             (views-test--add conversation "last"))
         (advice-remove 'replace-region-contents reached))
       ; UC-110: Get the model's answer in a Conversation, Main success scenario step 1
       (assert-equal t (and limits
                            (seq-every-p (pcase-lambda (`(,seconds . ,costs))
                                           (and (numberp seconds) (< 0 seconds 0.1)
                                                (natnump costs) (<= costs 1000)))
                                         limits))
                     "each replacement is given a short time and a low cost to compare in")
       ; UI-173: The view of one Conversation, "then its user and assistant messages in order"
       (assert-equal '("running" "You" "Inspect this project" "Assistant"
                       "line 1" "line 2" "line 3" "Assistant" "last"
                       "Message" "one two three")
                     (views-test--lines buffer)
                     "the messages stand where the reply was")
       ; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end, which is anywhere in the field, and otherwise stays still"
       (assert-equal (list 4 3 t)
                     (list (- (point-max) (point))
                           (window-point other)
                           (= (marker-position emacs-as-harness-view-end)
                              (- (views-test--field buffer)
                                 (length "\nMessage\n"))))
                     "point stays in the draft and above it, and the newest text ends above the field")
       ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
       (assert-equal (list nil "one two ")
                     (list (views-test--type "C-_")
                           (views-test--field-text buffer))
                     "C-_ changes the draft alone")))))

; UI-173: The view of one Conversation, "emacs-as-harness shows an open [[UL-1][Conversation]] in a buffer of its own"
(deftest views-give-no-command-that-makes-a-buffer-a-view ()
  ; UI-173: The view of one Conversation, "emacs-as-harness shows an open [[UL-1][Conversation]] in a buffer of its own"
  (assert-equal nil (commandp 'emacs-as-harness-views-mode)
                "the mode of a view is no command for M-x"))

; UI-173: The view of one Conversation, "while the user has text selected in it, it scrolls only as far as Emacs needs to keep point in the window"
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
(deftest views-keep-a-selection-in-the-field ()
  (views-test--call
   (lambda (buffer request conversation)
     (views-test--answer (funcall request) (views-test--lines-of 60))
     (let ((transient-mark-mode t)
           (window (selected-window)))
       (insert "draft one\ndraft two")
       (goto-char (views-test--field buffer))
       (push-mark (point) t t)
       (end-of-line)
       (let ((start (window-start window)))
         (setq deactivate-mark nil)
         ; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
         (cl-letf (((symbol-function 'pos-visible-in-window-p)
                    (lambda (&rest _) t)))
           (views-test--add conversation "second"))
         ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
         (assert-equal (list "draft one" t start)
                       (list (buffer-substring (region-beginning) (region-end))
                             (region-active-p)
                             (window-start window))
                       "the selection stays in the draft, and the view does not scroll"))))))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
(deftest views-undo-the-draft-alone ()
  (views-test--call
   (lambda (buffer request _)
     (dolist (word '("one " "two " "three"))
       (insert word)
       (undo-boundary))
     (views-test--answer (funcall request) "Done")
     ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
     (assert-equal (list nil '("waiting" "You" "Inspect this project" "Assistant" "Done"
                               "Message" "one two "))
                   (list (views-test--type "C-_") (views-test--lines buffer))
                   "C-_ after a message has come changes the draft alone"))))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
(deftest views-undo-on-in-the-draft-after-a-message ()
  (views-test--call
   (lambda (buffer request conversation)
     (views-test--answer (funcall request) "Done")
     (dolist (word '("one " "two " "three"))
       (insert word)
       (undo-boundary))
     (let ((commands 0))
       (add-hook 'pre-command-hook
                 (lambda ()
                   (when (= (cl-incf commands) 2)
                     (views-test--add conversation "second")))
                 nil t)
       ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
       (assert-equal (list nil '("waiting" "You" "Inspect this project" "Assistant" "Done"
                                 "Assistant" "second" "Message" "one "))
                     (list (views-test--type "C-_ C-_") (views-test--lines buffer))
                     "a second C-_ undoes on, with a message come between the two")))))


; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
; A text that grows, in an ordinary Emacs Buffer, A field below the messages is text after a marker, and undo in it needs care
(deftest views-undo-a-removal-from-the-draft-after-a-message ()
  (views-test--call
   (lambda (buffer request _)
     (insert "one two")
     (undo-boundary)
     (views-test--type "M-DEL")
     (views-test--answer (funcall request) (views-test--lines-of 3))
     (undo-boundary)
     (views-test--type "C-_")
     ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
     (assert-equal (list (quote ("waiting" "You" "Inspect this project" "Assistant"
                                  "line 1" "line 2" "line 3" "Message" "one two"))
                         7)
                   (list (views-test--lines buffer)
                         (- (point) (views-test--field buffer)))
                   "what was removed is back in its place in the draft"))))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
(deftest views-record-nothing-they-put-in-for-undo ()
  (views-test--call
   (lambda (buffer request _)
     (views-test--answer (funcall request) "Done")
     (let ((lines (views-test--lines buffer)))
       ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
       (assert-equal (list 'user-error lines)
                     (list (views-test--type "C-_") (views-test--lines buffer))
                     "with nothing typed there is nothing to undo")))))

; UI-173: The view of one Conversation, "In the field RET puts in a new line, and C-c C-c sends the message"
; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
; UC-108: Follow several Conversations at once, Main success scenario step 3
(deftest views-send-the-field-with-c-c-c-c ()
  (dolist (from '(the-field the-messages))
    (views-test--call
     (lambda (buffer request _)
       (views-test--answer (funcall request) "Done")
       (views-test--type "o n e RET t w o")
       (when (eq from 'the-messages)
         (goto-char (point-min)))
       ; IO-153: What an Extension can do with a Conversation, Format, send
       (assert-equal nil (views-test--said "C-c C-c") "nothing is said")
       ; UC-108: Follow several Conversations at once, Main success scenario step 3
       (assert-equal '("Inspect this project" "Done" "one\ntwo")
                     (views-test--sent request)
                     (format "from %s, the field's lines are sent as one message" from))
       ; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
       (assert-equal '("running" "You" "Inspect this project" "Assistant" "Done"
                       "You" "one" "two" "Message" "")
                     (views-test--lines buffer)
                     "the message stands above the field, which is empty")
       (goto-char (point-max))
       ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
       (assert-equal (list 'user-error "")
                     (list (views-test--type "C-_") (views-test--field-text buffer))
                     "undo in the field begins anew")))))

; UI-173: The view of one Conversation, case 1
; UC-108: Follow several Conversations at once, Extension 3a
(deftest views-keep-the-field-while-the-conversation-is-running ()
  (dolist (status '(running asking))
    (views-test--call
     (lambda (buffer request _)
       (when (eq status 'asking)
         (funcall (nth 3 (funcall request)) 'asking))
       (views-test--type "a g a i n")
       (let ((sent (funcall request))
             (lines (views-test--lines buffer)))
         ; UI-173: The view of one Conversation, case 1
         (assert-equal '("This Conversation is still running.")
                       (views-test--said "C-c C-c")
                       (format "%s: the user is told" status))
         ; UC-108: Follow several Conversations at once, Extension 3a
         (assert-equal (list lines t)
                       (list (views-test--lines buffer) (eq sent (funcall request)))
                       (format "%s: the text stays, and nothing is sent" status)))))))

; UI-177: The command that stops a Conversation, "C-c C-k runs it in the view"
; UI-173: The view of one Conversation, "keeps its text otherwise"
(deftest views-stop-the-conversation-with-c-c-c-k ()
  (views-test--call
   (lambda (buffer _ _)
     (views-test--type "d r a f t")
     ; UI-177: The command that stops a Conversation, "C-c C-k runs it in the view"
     (assert-equal '("Stopped: Inspect this project")
                   (views-test--said "C-c C-k")
                   "the view's Conversation is stopped")
     ; UI-173: The view of one Conversation, "keeps its text otherwise"
     (assert-equal '("waiting" "You" "Inspect this project" "Message" "draft")
                   (views-test--lines buffer)
                   "it waits, the view says so, and the draft stays"))))

; UC-108: Follow several Conversations at once, Extension 3b
(deftest views-say-nothing-of-an-empty-field ()
  (views-test--call
   (lambda (buffer request _)
     (views-test--answer (funcall request) "Done")
     (views-test--type "SPC SPC RET SPC")
     (let ((sent (funcall request))
           (lines (views-test--lines buffer)))
       ; UC-108: Follow several Conversations at once, Extension 3b
       (assert-equal (list nil lines t)
                     (list (views-test--said "C-c C-c")
                           (views-test--lines buffer)
                           (eq sent (funcall request)))
                     "spaces and a line break stay, nothing is sent or said")))))

; UI-173: The view of one Conversation, "keeps its text otherwise"
; BR-50: A Conversation goes on only once its transcript is whole, Examples 2 and 3
; UI-43: The reply where a transcript cannot be written
(deftest views-keep-the-field-while-the-transcript-cannot-be-written ()
  (views-test--call
   (lambda (buffer request _)
     (views-test--answer (funcall request) "Done")
     (let ((transcript (plist-get (emacs-as-harness-conversation
                                   (caar emacs-as-harness--conversations))
                                  :transcript))
           (sent (funcall request)))
       (set-file-modes transcript #o444)
       (views-test--type "a g a i n C-c C-c")
       ; UI-173: The view of one Conversation, "keeps its text otherwise"
       (assert-equal (list (list (format "The transcript cannot be written, and lacks what came last: %s."
                                         (abbreviate-file-name transcript))
                                 "Message" "again")
                           t)
                     (list (last (views-test--lines buffer) 3)
                           (eq sent (funcall request)))
                     "the text stays below the reply, and nothing is sent")
       (set-file-modes transcript #o644)
       (views-test--type "C-c C-c")
       ; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
       (assert-equal '("running" "You" "Inspect this project" "Assistant" "Done"
                       "You" "again" "Message" "")
                     (views-test--lines buffer)
                     "once it can be written, the message is there once")))))

; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
; BR-51: Nothing goes to another machine without the user's agreement, Rule and Example 5
(deftest views-empty-the-field-where-the-user-does-not-agree ()
  (let* ((home (file-name-as-directory (make-temp-file "views-home-" t)))
         (process-environment (cons (concat "HOME=" home) process-environment))
         (views-test--endpoint "https://api.example.com/v1")
         (views-test--posts t)
         (emacs-as-harness--held nil)
         (asked 0))
    (unwind-protect
        (cl-letf (((symbol-function 'yes-or-no-p)
                   (lambda (_) (setq asked (1+ asked)) nil)))
          (views-test--call
           (lambda (buffer request _)
             (views-test--type "a g a i n C-c C-c")
             ; BR-51: Nothing goes to another machine without the user's agreement, Example 5
             (assert-equal (list 2 nil) (list asked (funcall request))
                           "the user is asked again, and nothing leaves")
             ; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
             (assert-equal (list t "")
                           (list (and (member "again" (views-test--lines buffer)) t)
                                 (views-test--field-text buffer))
                           "the message is in the view, and the field is empty"))))
      (delete-directory home t))))

; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
(deftest views-keep-what-is-typed-while-the-user-is-asked ()
  (let* ((home (file-name-as-directory (make-temp-file "views-home-" t)))
         (process-environment (cons (concat "HOME=" home) process-environment))
         (views-test--endpoint "https://api.example.com/v1")
         (views-test--posts t)
         (emacs-as-harness--held nil)
         (view nil))
    (unwind-protect
        (cl-letf (((symbol-function 'yes-or-no-p)
                   (lambda (_)
                     (when view
                       (with-current-buffer view
                         (goto-char (point-max))
                         (insert " more")))
                     nil)))
          (views-test--call
           (lambda (buffer _ _)
             (setq view buffer)
             (views-test--type "a g a i n C-c C-c")
             ; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
             (assert-equal " more" (views-test--field-text buffer)
                           "the text sent is gone, and what came after it stays")
             ; UI-173: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified"
             (assert-equal t (and (buffer-modified-p buffer) t)
                           "what stays is a message not sent"))))
      (delete-directory home t))))

; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
; IO-133: The events an Extension can follow, Each field: type
(deftest views-empty-the-field-of-the-view-that-sent ()
  (dolist (leave '(set-buffer switch-to-buffer))
    (views-test--call
     (lambda (buffer request _)
       (views-test--answer (funcall request) "Done")
       (call-interactively 'emacs-as-harness-start-conversation)
       (let ((other (window-buffer (selected-window))))
         (views-test--answer (funcall request) "Done")
         (with-current-buffer other
           (goto-char (point-max))
           (insert "again"))
         (switch-to-buffer buffer)
         (goto-char (point-max))
         (add-hook 'emacs-as-harness-event-functions
                   (lambda (event)
                     (when (eq (plist-get event :type) 'message)
                       (funcall leave other))))
         (views-test--type "a g a i n C-c C-c")
         ; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
         (assert-equal (list "" "again")
                       (list (views-test--field-text buffer)
                             (views-test--field-text other))
                       (format "%s: the view that sent is emptied, and the other's draft stays"
                               leave)))))))

; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript, and keeps its text otherwise"
; BR-51: Nothing goes to another machine without the user's agreement, Rule and Example 5
(deftest views-empty-the-field-before-the-user-is-asked ()
  (let* ((home (file-name-as-directory (make-temp-file "views-home-" t)))
         (process-environment (cons (concat "HOME=" home) process-environment))
         (views-test--endpoint "https://api.example.com/v1")
         (views-test--posts t)
         (emacs-as-harness--held nil)
         (view nil)
         (asked nil))
    (unwind-protect
        (cl-letf (((symbol-function 'yes-or-no-p)
                   (lambda (_)
                     (when view
                       (push (views-test--field-text view) asked)
                       (with-current-buffer view
                         (goto-char (views-test--field view))
                         (insert "Oh, ")))
                     nil)))
          (views-test--call
           (lambda (buffer _ _)
             (setq view buffer)
             (views-test--type "a g a i n C-c C-c")
             ; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
             (assert-equal '("") asked
                           "the field is empty while the user is asked")
             ; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
             (assert-equal "Oh, " (views-test--field-text buffer)
                           "what is written meanwhile is a new draft, and stays"))))
      (delete-directory home t))))

; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript, and keeps its text otherwise"
; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
(deftest views-keep-the-draft-while-an-extension-sends ()
  (views-test--call
   (lambda (buffer request _)
     (views-test--answer (funcall request) "Done")
     (views-test--type "m i n e")
     (emacs-as-harness-send-message (caar emacs-as-harness--conversations) "mine")
     ; UI-173: The view of one Conversation, "keeps its text otherwise"
     (assert-equal "mine" (views-test--field-text buffer)
                   "a message an Extension sends empties no draft"))))

; UI-173: The view of one Conversation, "keeps its text otherwise" and case 1
; UC-108: Follow several Conversations at once, Extension 3a
; BR-50: A Conversation goes on only once its transcript is whole, Examples 2 and 3
(deftest views-keep-the-draft-where-an-extension-sends-first ()
  (views-test--call
   (lambda (buffer request _)
     (let* ((session-id (caar emacs-as-harness--conversations))
            (transcript (plist-get (emacs-as-harness-conversation session-id)
                                   :transcript))
            (given nil))
       (set-file-modes transcript #o444)
       (views-test--answer (funcall request) "Done")
       (set-file-modes transcript #o644)
       (add-hook 'emacs-as-harness-event-functions
                 (lambda (event)
                   (when (and (eq (plist-get event :type) 'answered) (not given))
                     (setq given (emacs-as-harness-send-message session-id "theirs")))))
       (views-test--type "m i n e")
       ; UI-173: The view of one Conversation, case 1
       (assert-equal '("This Conversation is still running.")
                     ; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
                     (cl-letf (((symbol-function 'pos-visible-in-window-p)
                                (lambda (&rest _) t)))
                       (views-test--said "C-c C-c"))
                     "the user is told")
       ; UI-173: The view of one Conversation, "keeps its text otherwise"
       (assert-equal (list 'written "mine")
                     (list given (views-test--field-text buffer))
                     "the Extension's message is sent, and the draft stays")))))

; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
; BR-50: A Conversation goes on only once its transcript is whole, Example 2
(deftest views-take-what-was-sent-from-where-it-is-in-the-field ()
  (dolist (around '(("Oh " "" "") ("" "" " more") ("Oh " "" " more") ("" " not " "")))
    (pcase-let ((`(,before ,inside ,after) around))
      (views-test--call
       (lambda (buffer request _)
         (let ((typed nil))
           (let ((transcript (plist-get (emacs-as-harness-conversation
                                         (caar emacs-as-harness--conversations))
                                        :transcript)))
             (set-file-modes transcript #o444)
             (views-test--answer (funcall request) "Done")
             (set-file-modes transcript #o644))
           (add-hook 'emacs-as-harness-event-functions
                     (lambda (event)
                       (when (and (eq (plist-get event :type) 'answered) (not typed))
                         (setq typed t)
                         (with-current-buffer buffer
                           (goto-char (views-test--field buffer))
                           (insert before)
                           (save-excursion
                             (forward-char 2)
                             (insert inside))
                           (goto-char (point-max))
                           (insert after)))))
           (views-test--type "m i n e C-c C-c")
           ; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
           (assert-equal (list (if (equal inside "")
                                   (concat before after)
                                 (concat "mi" inside "ne"))
                               t)
                         (list (views-test--field-text buffer)
                               (buffer-modified-p buffer))
                         (format "%S: the message alone is taken out, and a field typed inside it stays whole"
                                 around))))))))

; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end, which is anywhere in the field"
; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
(deftest views-follow-with-point-high-in-a-long-draft ()
  (dolist (line '(third last-that-fits))
    (dolist (where '(selected not-selected))
      (views-test--call
       (lambda (buffer request _)
         (let* ((window (selected-window))
                (height (window-body-height window))
                (down (if (eq line 'third) 2 (- height 3))))
           (insert (views-test--lines-of (+ height 10)))
           (goto-char (views-test--field buffer))
           (forward-line down)
           (when (eq where 'not-selected)
             (select-window (split-window window (- (window-total-height window) 4))
                            'norecord)
             (switch-to-buffer (get-buffer-create " *views-other*"))
             (setq height (window-body-height window))
             (when (eq line 'last-that-fits)
               (setq down (- height 3))
               (with-current-buffer buffer
                 (set-window-point window (save-excursion
                                            (goto-char (views-test--field buffer))
                                            (forward-line down)
                                            (point))))))
           (views-test--answer (funcall request) (views-test--lines-of 6))
           (let ((newest (- (views-test--field buffer) (length "\nMessage\n")))
                 (start (window-start window))
                 (point (window-point window)))
             ; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end, which is anywhere in the field"
             (assert-equal (list t t)
                           (list (<= start newest)
                                 (with-current-buffer buffer
                                   (< (count-screen-lines start point nil window) height)))
                           (format "%s, %s: the newest text's end and point are both in sight"
                                   line where)))))))))

; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
(deftest views-fill-a-paragraph-of-the-draft ()
  (views-test--call
   (lambda (buffer request _)
     (views-test--answer (funcall request) "Done")
     (let ((lines (views-test--lines buffer)))
       (insert (mapconcat #'identity (make-list 30 "word") " "))
       ; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
       (assert-equal nil (views-test--type "M-q") "M-q in the first paragraph says nothing")
       ; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
       (assert-equal (list (butlast lines) t)
                     (list (seq-take (views-test--lines buffer) (1- (length lines)))
                           (and (string-match-p
                                 "\n" (views-test--field-text buffer))
                                t))
                     "the draft alone is filled")))))

; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end, which is anywhere in the field"
; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
(deftest views-stay-filled-once-a-long-draft-is-sent ()
  (views-test--call
   (lambda (buffer request _)
     (views-test--answer (funcall request) (views-test--lines-of 60))
     (insert (views-test--lines-of 40))
     (recenter -1)
     (views-test--type "C-c C-c")
     (let ((window (selected-window)))
       ; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end, which is anywhere in the field"
       (assert-equal (list "" t t)
                     (list (views-test--field-text buffer)
                           (views-test--newest-p window)
                           (>= (count-screen-lines (window-start window) (point-max)
                                                   nil window)
                               (1- (window-body-height window))))
                     "the window is filled up to the newest text")))))

; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end"
; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
(deftest views-follow-in-a-window-on-another-frame ()
  (views-test--call
   (lambda (buffer request _)
     (let ((process (let ((process-connection-type 'pty))
                      (start-process "pty" nil "sleep" "20")))
           (frame nil))
       (unwind-protect
           (progn
             ; How to write tests here, and how not to, What batch Emacs cannot show
             (set-process-window-size process 24 80)
             (switch-to-buffer (get-buffer-create " *views-other*"))
             (setq frame (make-frame `((window-system . nil)
                                       (tty . ,(process-tty-name process))
                                       (tty-type . "vt100"))))
             (let ((window (frame-selected-window frame)))
               (set-window-buffer window buffer)
               (set-window-point window (with-current-buffer buffer (point-max)))
               (views-test--answer (funcall request) (views-test--lines-of 40))
               ; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end"
               (assert-equal (with-current-buffer buffer (point-max))
                             (window-point window)
                             "a window on another frame that was at the end is at the new one")
               ; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end"
               (assert-equal t (< 1 (window-start window))
                             "and it scrolls to show it")))
         (when frame
           (delete-frame frame t))
         (delete-process process))))))

; UI-173: The view of one Conversation, "while the user has text selected in it, it scrolls only as far as Emacs needs to keep point in the window"
(deftest views-do-not-scroll-in-no-window-while-text-is-selected ()
  (views-test--call
   (lambda (buffer request _)
     (let ((transient-mark-mode t))
       (switch-to-buffer (get-buffer-create " *views-other*"))
       (with-current-buffer buffer
         (goto-char (point-min))
         (push-mark (point) t t)
         (goto-char (point-max))
         (let ((start (point-min)))
           (views-test--answer (funcall request) "Done")
           ; UI-173: The view of one Conversation, "while the user has text selected in it, it scrolls only as far as Emacs needs to keep point in the window"
           (assert-equal (list start t t)
                         (list (mark) (= (point) (point-max)) (region-active-p))
                         "with text selected up to its end, mark stays, and point stays in the field")))))))

; UI-173: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified"
(deftest views-are-modified-while-the-field-holds-a-message ()
  (views-test--call
   (lambda (buffer request conversation)
     (let ((is (lambda () (list (and (buffer-modified-p buffer) t)
                                (views-test--field-text buffer)))))
       ; UI-173: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified"
       (assert-equal '(nil "") (funcall is) "not as it opens")
       (views-test--answer (funcall request) "Done")
       ; UI-173: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified"
       (assert-equal '(nil "") (funcall is) "nor once a message comes with no draft")
       (views-test--type "d")
       ; UI-173: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified"
       (assert-equal '(t "d") (funcall is) "once a letter is typed")
       (views-test--add conversation "second")
       ; UI-173: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified"
       (assert-equal '(t "d") (funcall is) "a message comes while a draft stands")
       (views-test--type "C-_")
       ; UI-173: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified"
       (assert-equal '(nil "") (funcall is) "the letter undone")
       (views-test--type "C-M-_")
       ; UI-173: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified"
       (assert-equal '(t "d") (funcall is) "and redone")
       (views-test--type "C-e DEL C-_")
       ; UI-173: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified"
       (assert-equal '(t "d") (funcall is) "the draft deleted, and that undone")
       (views-test--type "C-c C-c")
       ; UI-173: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified"
       (assert-equal '(nil "") (funcall is) "once the draft is sent")
       (views-test--type "e C-c C-c")
       ; UI-173: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified"
       (assert-equal '(t "e") (funcall is) "one not sent, the Conversation running")))))

(defun views-test--kill (buffer &optional keys)
  "Kill BUFFER, answering with KEYS what is asked.
Return what was asked, each with `use-dialog-box' then, and whether BUFFER is
still there."
  (let ((asked nil))
    (minibuffer-with-setup-hook
        (lambda () (push (list (minibuffer-prompt) use-dialog-box) asked))
      (condition-case nil
          (ert-simulate-keys (or keys "") (kill-buffer buffer))
        (quit nil)))
    (list (nreverse asked) (buffer-live-p buffer))))

(defvar views-test--question
  '("Kill this view, and lose the message you have not sent? (yes or no) " nil)
  "What is asked before a view with a message not sent is killed, and where.")

; UI-73: The question before a message not sent is lost
; UC-108: Follow several Conversations at once, Extension 3c
(deftest views-ask-before-one-with-a-message-is-killed ()
  (dolist (answer '("yes\r" "no\r" "\C-g"))
    (dolist (where '(selected in-no-window narrowed))
      (views-test--call
       (lambda (buffer request conversation)
         (views-test--answer (funcall request) "Done")
         (insert "draft one\ndraft two")
         (backward-char 4)
         (pcase where
           ('in-no-window (switch-to-buffer (get-buffer-create " *views-other*")))
           ('narrowed (narrow-to-region (point-min) (views-test--field buffer))
                      (goto-char (point-min))))
         (let ((text (views-test--field-text buffer))
               (point (with-current-buffer buffer (point))))
           ; UI-73: The question before a message not sent is lost, its words
           (assert-equal (list (list views-test--question)
                               (not (equal answer "yes\r")))
                         (views-test--kill buffer answer)
                         (format "%s, %S: the user is asked in the minibuffer" where answer))
           (unless (equal answer "yes\r")
             ; UC-108: Follow several Conversations at once, Extension 3c
             (assert-equal (list text point)
                           (list (views-test--field-text buffer)
                                 (with-current-buffer buffer (point)))
                           (format "%s, %S: the draft and point stay" where answer)))
           ; UC-108: Follow several Conversations at once, minimal guarantee
           (assert-equal 'waiting
                         (emacs-as-harness--conversation-status conversation)
                         (format "%s, %S: the Conversation is as it was" where answer))))))))

; UI-73: The question before a message not sent is lost, "more than spaces and line breaks"
(deftest views-are-killed-without-a-question-where-no-message-stands ()
  (dolist (draft '("" "  \n \n"))
    (views-test--call
     (lambda (buffer _ conversation)
       (insert draft)
       ; UI-73: The question before a message not sent is lost, "more than spaces and line breaks"
       (assert-equal '(nil nil) (views-test--kill buffer)
                     (format "%S in the field: nothing is asked" draft))
       ; UC-108: Follow several Conversations at once, minimal guarantee
       (assert-equal 'running (emacs-as-harness--conversation-status conversation)
                     "the Conversation goes on")))))

(defvar views-test--quit-question
  '("Quit Emacs, and lose what you have not sent? (yes or no) " nil)
  "What is asked before Emacs is quit with a message not sent, and where.")

(defun views-test--quit (&optional keys)
  "Ask as quitting Emacs does, answering with KEYS what is asked.
Return what was asked, each with `use-dialog-box' then, and whether Emacs would
quit."
  (let* ((asked nil)
         (quits nil)
         (minibuffer-setup-hook
          (cons (lambda () (push (list (minibuffer-prompt) use-dialog-box) asked))
                minibuffer-setup-hook)))
    (condition-case nil
        ; Windows and messages in Emacs, What is asked as Emacs is quit
        (ert-simulate-keys (or keys "")
          (setq quits (run-hook-with-args-until-failure 'kill-emacs-query-functions)))
      (quit nil))
    (list (nreverse asked) (and quits t))))

; UI-73: The question before a message not sent is lost, case 1
; UC-108: Follow several Conversations at once, Extension 3c
(deftest views-ask-once-before-emacs-is-quit-with-messages ()
  (views-test--call
   (lambda (buffer request _)
     (views-test--answer (funcall request) "Done")
     (call-interactively 'emacs-as-harness-start-conversation)
     (let ((other (window-buffer (selected-window))))
       (views-test--answer (funcall request) "Done")
       (delete-other-windows)
       (with-current-buffer other
         (goto-char (point-max))
         (insert "theirs"))
       (with-current-buffer buffer
         (goto-char (point-max))
         (insert "mine"))
       (dolist (answer '("yes\r" "no\r" "\C-g"))
         ; UI-73: The question before a message not sent is lost, case 1
         (assert-equal (list (list views-test--quit-question)
                             (equal answer "yes\r"))
                       (views-test--quit (concat answer answer))
                       (format "%S: the user is asked once, and yes alone quits" answer))
         ; UC-108: Follow several Conversations at once, Extension 3c
         (assert-equal '("mine" "theirs")
                       (list (views-test--field-text buffer)
                             (views-test--field-text other))
                       (format "%S: each view keeps its message" answer)))
       (with-current-buffer other
         (delete-region (views-test--field other) (point-max)))
       ; UI-73: The question before a message not sent is lost, case 1
       (assert-equal (list (list views-test--quit-question) nil)
                     (views-test--quit "no\r")
                     "asked for the message of the view in no window alone")))))

; UI-73: The question before a message not sent is lost, case 1
(deftest views-let-emacs-quit-where-no-message-stands ()
  (views-test--call
   (lambda (buffer request _)
     (views-test--answer (funcall request) "Done")
     (call-interactively 'emacs-as-harness-start-conversation)
     (views-test--answer (funcall request) "Done")
     (with-current-buffer (window-buffer (selected-window))
       (goto-char (point-max))
       (insert "  \n \n"))
     ; UI-73: The question before a message not sent is lost, case 1
     (assert-equal '(nil t) (views-test--quit)
                   "nothing is asked, and Emacs quits")
     (with-current-buffer buffer
       (goto-char (point-max))
       (insert "mine")
       (setq kill-buffer-query-functions nil))
     (kill-buffer buffer)
     ; UI-73: The question before a message not sent is lost, case 1
     (assert-equal '(nil t) (views-test--quit)
                   "a view with a message that was killed: nothing is asked, and Emacs quits"))))

; UI-70: The notice that a Conversation has its answer, or gets none, its words
(deftest views-get-no-notice-while-selected ()
  (views-test--call
   (lambda (buffer request conversation)
     (let ((told (lambda (answer)
                   (let ((given nil))
                     (cl-letf (((symbol-function 'emacs-as-harness--say)
                                (lambda (text) (push (car (split-string text " (")) given))))
                       (funcall answer))
                     given))))
       ; UI-70: The notice that a Conversation has its answer, or gets none, its words
       (assert-equal nil
                     ; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
                     (cl-letf (((symbol-function 'pos-visible-in-window-p)
                                (lambda (&rest _) t)))
                       (funcall told (lambda ()
                                       (views-test--answer (funcall request) "Done"))))
                     "none while the view is selected")
       (switch-to-buffer (get-buffer-create " *views-other*"))
       ; UI-70: The notice that a Conversation has its answer, or gets none, its words
       (assert-equal '("Answered: Inspect this project")
                     (funcall told (lambda ()
                                     (emacs-as-harness--add
                                      conversation
                                      '((role . "assistant") (content . "Again"))
                                      'answered)))
                     "one once another Buffer is")))))

; UI-70: The notice that a Conversation has its answer, or gets none, its words
; IO-153: What an Extension can do with a Conversation, Each field: end
(deftest views-say-where-their-newest-text-ends ()
  (views-test--call
   (lambda (buffer request _)
     (let ((asked nil))
       (insert "draft one\ndraft two")
       ; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
       (cl-letf (((symbol-function 'pos-visible-in-window-p)
                  (lambda (&optional position &rest _)
                    (setq asked (list (and position (+ position 0))
                                      (views-test--lines buffer)))
                    t)))
         (views-test--answer (funcall request) "Done"))
       ; IO-153: What an Extension can do with a Conversation, Each field: end
       (assert-equal (list (- (views-test--field buffer) (length "\nMessage\n"))
                           '("waiting" "You" "Inspect this project" "Assistant" "Done"
                             "Message" "draft one" "draft two"))
                     asked
                     "the end of the newest text is asked about, once the view holds it")))))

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

; UI-157: The reply where a function that follows events fails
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
             ; UI-157: The reply where a function that follows events fails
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

; UC-108: Follow several Conversations at once, Main success scenario step 2
; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
(deftest views-open-the-view-there-is-as-it-was ()
  (views-test--call
   (lambda (buffer _ _)
     (execute-kbd-macro "draft")
     (backward-char 2)
     (let ((point (point))
           (session-id (caar emacs-as-harness--conversations)))
       (switch-to-buffer (get-buffer-create " *views-other*"))
       (let ((buffers (buffer-list)))
         (emacs-as-harness-views-open session-id)
         ; UC-108: Follow several Conversations at once, Main success scenario step 2
         (assert-equal (list t point "draft" nil)
                       (list (eq (window-buffer) buffer)
                             (window-point)
                             (views-test--field-text buffer)
                             (seq-difference (buffer-list) buffers))
                       "the view is selected, with its draft and point as they were"))))))

; UC-108: Follow several Conversations at once, Main success scenario step 2
; UI-173: The view of one Conversation, its words
(deftest views-open-anew-where-the-view-was-killed ()
  (views-test--call
   (lambda (buffer request _)
     (let ((session-id (caar emacs-as-harness--conversations)))
       (kill-buffer buffer)
       (emacs-as-harness-views-open session-id)
       (let ((anew (window-buffer)))
         ; UI-173: The view of one Conversation, its words
         (assert-equal '("running" "You" "Inspect this project" "Message" "")
                       (views-test--lines anew)
                       "a view with the messages is selected")
         (views-test--answer (funcall request) "Done")
         ; UI-173: The view of one Conversation, its words
         (assert-equal '("waiting" "You" "Inspect this project"
                         "Assistant" "Done" "Message" "")
                       (views-test--lines anew)
                       "it shows the next answer")
         (switch-to-buffer (get-buffer-create " *views-other*"))
         (emacs-as-harness-views-open session-id)
         ; UC-108: Follow several Conversations at once, Main success scenario step 2
         (assert-equal anew (window-buffer)
                       "it has the place of the one killed"))))))

; UC-108: Follow several Conversations at once, Main success scenario step 2
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
(deftest views-open-one-for-a-conversation-begun-without-them ()
  (views-test--call
   (lambda (_ request _)
     (let ((emacs-as-harness-event-functions nil)
           (views-test--message "Begun before the views"))
       (call-interactively 'emacs-as-harness-start-conversation))
     (emacs-as-harness-views-open (caar emacs-as-harness--conversations))
     (let ((buffer (window-buffer)))
       (views-test--answer (funcall request) "Done")
       ; UI-173: The view of one Conversation, its words
       (assert-equal '("waiting" "You" "Begun before the views"
                       "Assistant" "Done" "Message" "")
                     (views-test--lines buffer)
                     "its view is selected, and follows it")))))

(defvar views-test--set-declines nil
  "Whether `eah-views-test-asked' keeps its value, saying nothing.")

(defvar views-test--set-fails nil
  "Non-nil where `eah-views-test-asked' cannot be set.")

(defcustom eah-views-test-asked 70
  "An option of the tests' own, to be changed by Approval."
  :type 'integer
  :set (lambda (symbol value)
         (when views-test--set-fails
           (error "This option cannot be set now"))
         (unless views-test--set-declines
           (set-default-toplevel-value symbol value)))
  :group 'emacs)

(defun views-test--set-call (id value)
  "The JSON of a Tool call ID that sets `eah-views-test-asked' to VALUE."
  (json-serialize
   `((id . ,id) (type . "function")
     (function . ((name . "set_variable")
                  (arguments . ,(decode-coding-string
                                 (json-serialize `((target . "eah-views-test-asked")
                                                   (value . ,value)))
                                 'utf-8)))))))

(defun views-test--describe-call ()
  "The JSON of a Tool call that describes a key."
  (json-serialize '((id . "call_key") (type . "function")
                    (function . ((name . "describe_key")
                                 (arguments . "{\"target\":\"C-c c\"}"))))))

(defun views-test--asks ()
  "The change the Conversation of the test asks about."
  (plist-get (emacs-as-harness-conversation (caar emacs-as-harness--conversations))
             :asks))

(defun views-test--forget-keys ()
  "Be as an Emacs that waits for the user: no key sequence is half typed."
  ; A text that grows, in an ordinary Emacs Buffer, A question is moved to in each window, and in those that show the view later
  (clear-this-command-keys t))

(defun views-test--ask (request &rest calls)
  "Give REQUEST an answer of CALLS, and wait until the Conversation asks."
  (views-test--forget-keys)
  (views-test--answer request nil (concat "[" (string-join calls ",") "]"))
  ; A test waits for an asynchronous answer
  (doubles-run-until #'views-test--asks "the question" 5)
  (views-test--redisplay))

(defun views-test--call-asking (function)
  "Call FUNCTION as `views-test--call' does, and put back what it sets."
  (let ((marks (copy-tree (get 'user 'theme-settings)))
        (plist (copy-tree (symbol-plist 'eah-views-test-asked))))
    (unwind-protect
        (views-test--call function)
      (set-default 'eah-views-test-asked 70)
      (setplist 'eah-views-test-asked plist)
      (put 'user 'theme-settings marks))))

(defun views-test--to-question (buffer &optional where)
  "Put point on the question in BUFFER, at its `first' line, `last', or `end'."
  (select-window (get-buffer-window buffer))
  (set-buffer buffer)
  (goto-char (point-min))
  (search-forward "Change this Emacs?")
  (pcase where
    ('last (forward-line 2))
    ('end (forward-line 2) (end-of-line))
    (_ (beginning-of-line)))
  (views-test--note))

; UI-152: The question before the running Emacs is changed, its words and second example
(defun views-test--change-lines (step)
  "The lines of the question of the tests, the last one saying STEP."
  (list "Change this Emacs?"
        "eah-views-test-asked in every Buffer without its own value: 70 → 80"
        (concat "C-c C-c " step ", C-c C-k refuse")))

(defun views-test--at-end-p (buffer)
  "Where point and window point are in BUFFER, and whether that is its end."
  (with-current-buffer buffer
    (list (= (point) (point-max))
          (= (window-point (get-buffer-window buffer)) (point-max)))))

(defun views-test--line (after &rest ends)
  "The line of the change of the tests' option to AFTER, with ENDS."
  (concat "set_variable eah-views-test-asked in every Buffer without its own value: "
          after (apply #'concat ends)))

; UI-152: The question before the running Emacs is changed, its words and second example
; UI-173: The view of one Conversation, case 3
(deftest views-ask-under-the-request-and-approve-on-the-question ()
  (dolist (where '(first last end))
    (views-test--call-asking
     (lambda (buffer request _)
       ; IO-133: The events an Extension can follow, Format
       (add-hook 'emacs-as-harness-event-functions
                 (lambda (_) (set-buffer (get-buffer-create " *views-other*")))
                 t)
       ; IO-108: Arguments and results of the Tools that change Emacs, Each field: value
       (views-test--ask (funcall request) (views-test--set-call "call_1" " 80")
                        (views-test--describe-call))
       ; UI-152: The question before the running Emacs is changed, its words and second example
       (assert-equal `("asking" "You" "Inspect this project"
                       "set_variable eah-views-test-asked"
                       ,@(views-test--change-lines "go to the question")
                       "describe_key C-c c" "Message" "")
                     (views-test--lines buffer)
                     "the question stands under its request, with the value as read")
       (views-test--to-question buffer where)
       (views-test--press "C-c C-c")
       ; UI-152: The question before the running Emacs is changed, "Point is on the question, and both have been in sight, wherever the window is then: it approves"
       (assert-equal 80 eah-views-test-asked (format "approved at its %s" where))
       ; UI-152: The question before the running Emacs is changed, "Once the user has answered, point is at the end of the field"
       (assert-equal '(t t) (views-test--at-end-p buffer)
                     (format "point is at the end of the field: %s" where))
       ; UI-173: The view of one Conversation, case 3
       (assert-equal `("running" "You" "Inspect this project"
                       ,(views-test--line "70 → 80")
                       "describe_key C-c c" "Message" "")
                     (views-test--lines buffer)
                     (format "the question is gone and the line says what was done: %s" where))))))

; UI-152: The question before the running Emacs is changed, "A keyboard macro neither approves nor refuses", case 2, and its example where a keyboard macro would approve
(deftest views-let-no-keyboard-macro-answer-a-question ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (views-test--to-question buffer)
     (dolist (keys '("C-c C-c" "C-c C-k"))
       ; A text that grows, in an ordinary Emacs Buffer, A message given within a keyboard macro is gone when it ends
       (let ((said (condition-case failure
                       (progn (execute-kbd-macro (kbd keys)) nil)
                     (user-error (error-message-string failure)))))
         ; UI-152: The question before the running Emacs is changed, case 2
         (assert-equal "A keyboard macro cannot answer this question." said keys)
         ; UI-152: The question before the running Emacs is changed, "A keyboard macro neither approves nor refuses"
         (assert-equal '(70 t) (list eah-views-test-asked (and (views-test--asks) t))
                       (concat "nothing is answered: " keys))))
     (views-test--press "C-c C-c")
     ; UI-152: The question before the running Emacs is changed, "only the user does, by pressing the keys"
     (assert-equal 80 eah-views-test-asked "pressed by the user, it approves"))))

; UI-152: The question before the running Emacs is changed, "A keyboard macro neither approves nor refuses"
; UI-173: The view of one Conversation, "In the field RET puts in a new line, and C-c C-c sends the message"
; UI-177: The command that stops a Conversation, "C-c C-k runs it in the view"
(deftest views-send-and-stop-by-a-keyboard-macro ()
  (views-test--call
   (lambda (buffer request _)
     (select-window (get-buffer-window buffer))
     (set-buffer buffer)
     (goto-char (point-max))
     (execute-kbd-macro (kbd "C-c C-k"))
     ; UI-177: The command that stops a Conversation, "C-c C-k runs it in the view"
     (assert-equal "waiting" (car (views-test--lines buffer)) "stopped")
     (execute-kbd-macro (kbd "a g a i n C-c C-c"))
     ; UI-173: The view of one Conversation, "In the field RET puts in a new line, and C-c C-c sends the message"
     (assert-equal '("Inspect this project" "again") (views-test--sent request) "sent"))))

; UI-152: The question before the running Emacs is changed, case 1 and "C-c C-k refuses from anywhere in the view"
; UI-177: The command that stops a Conversation
(deftest views-answer-the-question-first-and-refuse-from-the-field ()
  (dolist (draft '("my draft" ""))
    (views-test--call-asking
     (lambda (buffer request _)
       (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
       (select-window (get-buffer-window buffer))
       (set-buffer buffer)
       (goto-char (point-max))
       (insert draft)
       ; UI-152: The question before the running Emacs is changed, case 1
       ; UI-152: The question before the running Emacs is changed, "Point is not on the question: it goes to the first line of the question, and does nothing else"
       (assert-equal (if (equal draft "") nil '("Answer the question first."))
                     (views-test--said "C-c C-c")
                     (format "with %S in the field" draft))
       ; UI-152: The question before the running Emacs is changed, "it goes to the first line of the question"
       (assert-equal (views-test--question-place buffer "Change this Emacs?") (point)
                     "point goes to the question")
       (assert-equal (list 70 draft t)
                     (list eah-views-test-asked (views-test--field-text buffer)
                           (and (views-test--asks) t))
                     "the draft and the value stay, and it still asks")
       (goto-char (point-min))
       (views-test--press "C-c C-k")
       ; UI-152: The question before the running Emacs is changed, "Once the user has answered, point is at the end of the field"
       (assert-equal '(t t) (views-test--at-end-p buffer)
                     "point is at the end of the field")
       ; UI-173: The view of one Conversation, case 3 and its example of a refusal
       (assert-equal `("running" "You" "Inspect this project"
                       ,(views-test--line "70 → 80" ", refused")
                       "Message" ,draft)
                     (views-test--lines buffer)
                     "the line says it was refused, the draft stays, and the Conversation runs")
       (assert-equal 70 eah-views-test-asked "the value stays")))))

; UI-152: The question before the running Emacs is changed, "it shows the next part, scrolling to the start"
(deftest views-scroll-to-the-start-of-a-question-before-approving-it ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (select-window (get-buffer-window buffer))
     (set-buffer buffer)
     (goto-char (views-test--question-place buffer "Change this Emacs?"))
     (let ((start (point)))
       (forward-line 1)
       (set-window-start (selected-window) (point))
       (goto-char start)
       (views-test--note)
       (views-test--press "C-c C-c")
       ; UI-152: The question before the running Emacs is changed, "it shows the next part, scrolling to the start"
       (assert-equal (list 70 t start start)
                     (list eah-views-test-asked (and (views-test--asks) t)
                           (window-start) (point))
                     "nothing is changed, and the window starts with the question")
       (views-test--press "C-c C-c")
       ; UI-152: The question before the running Emacs is changed, "Point is on the question, and both have been in sight, wherever the window is then: it approves"
       (assert-equal '(80 (t t))
                     (list eah-views-test-asked (views-test--at-end-p buffer))
                     "pressed again, it approves")))))

; UI-152: The question before the running Emacs is changed, "both have been in sight" and "or, once that has been in sight, on by a window"
(deftest views-scroll-on-until-the-end-of-a-question-has-been-in-sight ()
  (let ((text (concat ";; -*- lexical-binding: t -*-\n"
                      (mapconcat (lambda (n) (format ";; line %d" n))
                                 (number-sequence 1 62) "\n")
                      "\n(provide 'eah-views-test-end)")))
    (unwind-protect
        (views-test--call-loading
         '(:changed nil :defined nil)
         (lambda (buffer request _)
           (views-test--ask (funcall request)
                            (views-test--load-call "call_1" "eah-views-test-end" text))
           (views-test--to-load-question buffer)
           (use-local-map (copy-keymap (current-local-map)))
           (local-set-key (kbd "<f5>") #'emacs-as-harness-views-send)
           (let ((starts (list (window-start)))
                 (presses 0))
             (while (and (< presses 20) (not (featurep 'eah-views-test-end)))
               ; UI-152: The question before the running Emacs is changed, "Any key the user has bound to the command that sends a message approves as C-c C-c does"
               (views-test--press (if (= 1 (% presses 2)) "<f5>" "C-c C-c"))
               (push (window-start) starts)
               (cl-incf presses)
               (when (and (not (featurep 'eah-views-test-end))
                          ; A text that grows, in an ordinary Emacs Buffer, Batch Emacs tells nothing of what is in sight, and lays out screen lines all the same
                          (< (save-excursion (goto-char (point-min))
                                             (search-forward "C-c C-c "))
                             (save-excursion
                               (goto-char (window-start))
                               (vertical-motion (floor (window-screen-lines)))
                               (point))))
                 (setq presses 20)))
             ; UI-152: The question before the running Emacs is changed, "on by a window"
             (assert-equal (list nil t t t)
                           (list (featurep 'eah-views-test-end)
                                 (< 2 (length starts))
                                 (apply #'> starts)
                                 (cl-loop for (later earlier) on starts while earlier
                                          always (<= (count-lines earlier later)
                                                     (window-height))))
                           "each press moves on, by no more than a window, and loads nothing")
             (views-test--press "<f5>")
             ; UI-152: The question before the running Emacs is changed, "both have been in sight, wherever the window is then"
             (assert-equal t (featurep 'eah-views-test-end)
                           "with the start and the end seen, the next press loads it"))))
      (emacs-as-harness-test--unload "eah-views-test-end"))))

(defun views-test--step-line (buffer)
  "The last line of the question in BUFFER."
  (seq-find (lambda (line) (string-suffix-p ", C-c C-k refuse" line))
            (views-test--lines buffer)))

(defun views-test--said-by (keys)
  "Press KEYS, and return all that is said."
  (let ((said nil))
    (cl-letf (((symbol-function 'message)
               (lambda (format &rest arguments)
                 (when format
                   (push (apply #'format format arguments) said)))))
      (views-test--press keys))
    (nreverse said)))

(defun views-test--on-question (position)
  "Whether a question is at POSITION in the current Buffer."
  (and (emacs-as-harness-views--change-at position) t))

; UI-152: The question before the running Emacs is changed, "As it is asked, point stays where it is, and is not on the question"
(deftest views-leave-everything-where-it-is-as-a-question-is-asked ()
  (dolist (windows '(one two none))
    (dolist (where '(above empty-field draft selected))
      (views-test--call-asking
       (lambda (buffer request _)
         (let ((case (format "%s, shown in %s windows" where windows))
               (transient-mark-mode t)
               (other (and (eq windows 'two) (split-window))))
           (select-window (get-buffer-window buffer))
           (set-buffer buffer)
           (when other
             (set-window-buffer other buffer)
             (set-window-point other (point-min)))
           (goto-char (point-max))
           (when (memq where '(draft selected))
             (insert "my draft"))
           (when (eq where 'selected)
             (push-mark (emacs-as-harness-views--field) t t))
           (when (eq where 'above)
             (goto-char (point-min))
             (search-forward "Inspect"))
           (when (eq windows 'none)
             (switch-to-buffer (get-buffer-create " *views-elsewhere*")))
           (let* ((place
                   ; UI-152: The question before the running Emacs is changed, "As it is asked, point stays where it is"
                   (lambda (position)
                     (let ((field (emacs-as-harness-views--field)))
                       (if (< position field) position (list (- position field))))))
                  (state
                  (lambda ()
                    (with-current-buffer buffer
                      (list (funcall place (point)) (region-active-p)
                            (and (mark t) (funcall place (mark t)))
                            (views-test--field-text buffer)
                            (mapcar (lambda (window)
                                      (list (funcall place (window-point window))
                                            ; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end"
                                            (and (< (window-point window)
                                                    (emacs-as-harness-views--field))
                                                 (window-start window))))
                                    (get-buffer-window-list buffer nil t)))))))
             (let ((before (funcall state)))
               (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
               ; UI-152: The question before the running Emacs is changed, "As it is asked, point stays where it is"
               (assert-equal before (funcall state) (concat "all stays: " case))
               ; UI-152: The question before the running Emacs is changed, "and is not on the question"
               (assert-equal nil
                             (with-current-buffer buffer
                               (seq-some #'views-test--on-question
                                         (cons (point)
                                               (mapcar #'window-point
                                                       (get-buffer-window-list buffer nil t)))))
                             (concat "no point is on the question: " case))))))))))

; UI-152: The question before the running Emacs is changed, "Each press of C-c C-c does one step" and case 1
(deftest views-go-to-the-question-before-approving-it-from-anywhere ()
  (dolist (where '(message-in-field empty-field message-above selected))
    (views-test--call-asking
     (lambda (buffer request _)
       (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
       (select-window (get-buffer-window buffer))
       (set-buffer buffer)
       (let ((draft (if (eq where 'message-in-field) "my draft" ""))
             (start (views-test--question-place buffer "Change this Emacs?"))
             (transient-mark-mode t))
         (goto-char (point-max))
         (insert draft)
         (when (memq where '(message-above selected))
           (goto-char (point-min))
           (search-forward "Inspect"))
         (when (eq where 'selected)
           (push-mark (line-beginning-position) t t))
         ; UI-152: The question before the running Emacs is changed, "it goes to the first line of the question, and does nothing else; the field keeps its text" and case 1
         (assert-equal (list (and (eq where 'message-in-field) '("Answer the question first."))
                             70 start start start draft nil)
                       (list (views-test--said-by "C-c C-c") eah-views-test-asked
                             (point) (window-point) (window-start)
                             (views-test--field-text buffer) (region-active-p))
                       (format "the first press only goes there: %s" where))
         ; UI-152: The question before the running Emacs is changed, "Point is on the question, and both have been in sight, wherever the window is then: it approves"
         (assert-equal '(nil 80)
                       (list (views-test--said-by "C-c C-c") eah-views-test-asked)
                       (format "the second approves: %s" where)))))))

(defun views-test--typed-ahead (presses)
  "Press C-c C-c PRESSES times, the keys of all but the last waiting as each runs.
Return where the window begins after each."
  (let ((starts nil))
    (dotimes (press presses)
      (let ((unread-command-events (and (< press (1- presses)) (list ?\C-c ?\C-c))))
        (views-test--press "C-c C-c"))
      (push (window-start) starts))
    (nreverse starts)))

; UI-152: The question before the running Emacs is changed, "A key pressed before the last step was drawn is no further press"
(deftest views-take-a-key-typed-ahead-for-no-further-press ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (select-window (get-buffer-window buffer))
     (set-buffer buffer)
     (goto-char (point-max))
     (views-test--typed-ahead 3)
     ; UI-152: The question before the running Emacs is changed, "A key pressed before the last step was drawn is no further press"
     (assert-equal (list 70 (views-test--question-place buffer "Change this Emacs?"))
                   (list eah-views-test-asked (point))
                   "the first press went there, and no other did a step")
     (views-test--press "C-c C-c")
     (assert-equal 80 eah-views-test-asked "once none waits, one press does a step")))
  (let ((text (concat ";; -*- lexical-binding: t -*-\n"
                      (mapconcat (lambda (n) (format ";; line %d" n))
                                 (number-sequence 1 30) "\n")
                      "\n(provide 'eah-views-test-typed)")))
    (unwind-protect
        (views-test--call-loading
         '(:changed nil :defined nil)
         (lambda (buffer request _)
           (views-test--ask (funcall request)
                            (views-test--load-call "call_1" "eah-views-test-typed" text))
           (views-test--to-load-question buffer)
           (let ((starts (views-test--typed-ahead 3)))
             ; UI-152: The question before the running Emacs is changed, "A key pressed before the last step was drawn is no further press"
             (assert-equal (list (car starts) (car starts) nil)
                           (list (nth 1 starts) (nth 2 starts)
                                 (featurep 'eah-views-test-typed))
                           "only the first press scrolls, and nothing is loaded")
             (views-test--press "C-c C-c")
             ; UI-152: The question before the running Emacs is changed, "Each press of C-c C-c does one step"
             (assert-equal t (< (car starts) (window-start))
                           "once none waits, one press scrolls on"))))
      (emacs-as-harness-test--unload "eah-views-test-typed"))))

; UI-152: The question before the running Emacs is changed, "A question shown anew, because what is there now changed meanwhile, is asked from the beginning: nothing of it has been in sight, and point that was on the one before is just above it"
(deftest views-ask-a-question-shown-anew-from-the-beginning ()
  (dolist (shown '(selected another later))
    (dolist (where '(first last field))
      (views-test--call-asking
       (lambda (buffer request _)
         (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
         (views-test--to-question buffer)
         (let* ((window (if (eq shown 'selected) (selected-window) (split-window)))
                (case (format "point on %s, in the window %s" where shown)))
           (set-window-buffer window buffer)
           (with-current-buffer buffer
             (let ((place (pcase where
                            ('first (views-test--question-place buffer "Change this Emacs?"))
                            ('last (views-test--question-place buffer "C-c C-c "))
                            ('field (point-max)))))
               (goto-char place)
               (set-window-point window place)))
           (when (eq shown 'later)
             (set-window-buffer window (get-buffer-create " *views-elsewhere*")))
           (set-default 'eah-views-test-asked 72)
           ; BR-28: An Approval covers one exact change, Example 3
           (emacs-as-harness-answer-change (caar emacs-as-harness--conversations)
                                           (with-current-buffer buffer
                                             (emacs-as-harness-views--asked))
                                           t)
           (with-current-buffer buffer
             (emacs-as-harness-views--update
              (emacs-as-harness-conversation emacs-as-harness-view-session-id))
             (when (eq shown 'later)
               ; A text that grows, in an ordinary Emacs Buffer, A question is moved to in each window, and in those that show the view later
               (switch-to-prev-buffer window))
             ; UI-152: The question before the running Emacs is changed, "nothing of it has been in sight, and point that was on the one before is just above it"
             (assert-equal
              (list t nil nil nil)
              (list (and (views-test--question-place buffer "Change this Emacs?") t)
                    (seq-some #'views-test--on-question
                              (cons (point)
                                    (mapcar #'window-point
                                            (get-buffer-window-list buffer nil t))))
                    emacs-as-harness-views--start-seen
                    emacs-as-harness-views--end-seen)
              case))))))))

; UI-152: The question before the running Emacs is changed, cases 4 and 5 and "That the last line changes is no change of the question"
; UI-149: The question before an Extension of one file is loaded, "where the last line says the next step as there, with load in place of approve"
(deftest views-say-the-next-step-on-the-last-line ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (select-window (get-buffer-window buffer))
     (set-buffer buffer)
     (goto-char (point-max))
     (insert "a draft")
     (undo-boundary)
     ; UI-152: The question before the running Emacs is changed, case 4
     (assert-equal "C-c C-c go to the question, C-c C-k refuse"
                   (views-test--step-line buffer)
                   "from the field")
     (let ((modified (buffer-modified-p)))
       (views-test--to-question buffer 'end)
       ; UI-152: The question before the running Emacs is changed, "That the last line changes is no change of the question"
       (assert-equal (list "C-c C-c approve, C-c C-k refuse" t t t "")
                     (list (views-test--step-line buffer)
                           (views-test--on-question (point))
                           (eolp)
                           (and modified (buffer-modified-p))
                           (progn (save-excursion
                                    (primitive-undo 1 (if (car buffer-undo-list)
                                                          buffer-undo-list
                                                        (cdr buffer-undo-list))))
                                  (views-test--field-text buffer)))
                     "point stays on the question, and the mark and undo stay"))))
  (dolist (lines '(62 1))
    (let ((name (format "eah-views-test-step-%d" lines)))
      (unwind-protect
          (views-test--call-loading
           '(:changed nil :defined nil)
           (lambda (buffer request _)
             (views-test--ask
              (funcall request)
              (views-test--load-call
               "call_1" name
               (concat ";; -*- lexical-binding: t -*-\n"
                       (mapconcat (lambda (n) (format ";; line %d" n))
                                  (number-sequence 1 lines) "\n")
                       (format "\n(provide '%s)" name))))
             (views-test--to-load-question buffer)
             ; UI-152: The question before the running Emacs is changed, case 5
             ; UI-149: The question before an Extension of one file is loaded, its words
             (assert-equal (if (= lines 62)
                               "C-c C-c show the rest, C-c C-k refuse"
                             "C-c C-c load, C-c C-k refuse")
                           (views-test--step-line buffer)
                           (format "%d lines" lines))))
        (emacs-as-harness-test--unload name)))))

; UI-152: The question before the running Emacs is changed, "both have been in sight"
(deftest views-take-no-question-never-drawn-for-seen ()
    (let ((views-test--message (views-test--lines-of 40)))
   (views-test--call-asking
    (lambda (buffer request _)
     ; A text that grows, in an ordinary Emacs Buffer, What keys that wait keep from being drawn
     (cl-letf (((symbol-function 'input-pending-p) (lambda (&rest _) t)))
       (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
       (views-test--to-question buffer)
       (views-test--press "C-f"))
     (goto-char (views-test--question-place buffer "Change this Emacs?"))
     (recenter -1)
     (views-test--note)
     (let ((start (window-start)))
       (views-test--press "C-c C-c")
       ; UI-152: The question before the running Emacs is changed, "it shows the next part, scrolling to the start, or, once that has been in sight, on by a window"
       (assert-equal '(70 t)
                     (list eah-views-test-asked (< start (window-start)))
                     "the press scrolls on to the end"))))))

; UI-152: The question before the running Emacs is changed, "both have been in sight"
; A text that grows, in an ordinary Emacs Buffer, Lines taller than the default are counted as if they were not
(deftest views-take-no-line-partly-in-sight-for-seen ()
  (unwind-protect
      (views-test--call-loading
       '(:changed nil :defined nil)
       (lambda (buffer request _)
         (views-test--ask (funcall request)
                          (views-test--load-call
                           "call_1" "eah-views-test-tall"
                           ";; -*- lexical-binding: t -*-\n;; a\n(provide 'eah-views-test-tall)"))
         ; A text that grows, in an ordinary Emacs Buffer, Lines taller than the default are counted as if they were not
         (let ((loaded nil)
               (views-test--sight
                (lambda (&optional position _window partially)
                  (let ((position (or position (point))))
                    (and (<= (window-start) position)
                         (< (count-lines (window-start) position)
                            (if partially 5 4)))))))
           (views-test--to-load-question buffer)
           (dotimes (_ 2)
             (cl-letf (((symbol-function 'message) #'ignore))
               (views-test--press "C-c C-c"))
             (push (featurep 'eah-views-test-tall) loaded))
           ; UI-152: The question before the running Emacs is changed, "or, once that has been in sight, on by a window"
           (assert-equal '(nil t) (nreverse loaded)
                         "the first press only scrolls to the end, which is below"))))
    (emacs-as-harness-test--unload "eah-views-test-tall")))

; UI-152: The question before the running Emacs is changed, "Any key the user has bound to the command that sends a message approves as C-c C-c does"
(deftest views-approve-by-any-key-bound-to-send ()
  (defalias 'eah-views-test-send-alias #'emacs-as-harness-views-send)
  (dolist (command (list #'emacs-as-harness-views-send 'eah-views-test-send-alias))
    (views-test--call-asking
     (lambda (buffer request _)
       (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
       (views-test--to-question buffer)
       (use-local-map (copy-keymap (current-local-map)))
       (local-set-key (kbd "<f5>") command)
       ; UI-152: The question before the running Emacs is changed, "Any key the user has bound to the command that sends a message approves as C-c C-c does"
       (assert-equal '(nil 80)
                     (list (views-test--said-by "<f5>") eah-views-test-asked)
                     (format "the first press on a question seen whole approves: %s"
                             (eq command 'eah-views-test-send-alias)))))))

; UI-152: The question before the running Emacs is changed, "Any key the user has bound to the command that sends a message approves" and "M-x does not"
(deftest views-approve-by-no-other-way-to-send ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (views-test--to-question buffer)
     (use-local-map (copy-keymap (current-local-map)))
     (local-set-key (kbd "<f5>") (lambda ()
                                   (interactive)
                                   (call-interactively #'emacs-as-harness-views-send)))
     (local-set-key (kbd "<f6>") #'emacs-as-harness-views-send)
     (let ((said nil)
           ; UI-152: The question before the running Emacs is changed, "M-x does not"
           (suggest-key-bindings nil))
       (cl-letf (((symbol-function 'message)
                  (lambda (format &rest _) (push format said)))
                 ((symbol-function 'read-extended-command)
                  (lambda (&rest _) "emacs-as-harness-views-send")))
                (views-test--press "<f5>")
                (views-test--press "M-x"))
       ; UI-152: The question before the running Emacs is changed, "M-x does not"
       (assert-equal '(70 nil)
                     (list eah-views-test-asked (remq nil said))
                     "neither a command that calls it nor M-x approves"))
     ; UI-152: The question before the running Emacs is changed, "A keyboard macro neither approves nor refuses" and case 2
     (assert-equal "A keyboard macro cannot answer this question."
                   (condition-case failure
                       (progn (execute-kbd-macro (kbd "<f6>")) nil)
                     (user-error (error-message-string failure)))
                   "nor a keyboard macro of such a key"))))

; UI-152: The question before the running Emacs is changed, "Point is on the question, and both have been in sight, wherever the window is then: it approves" and "on by a window"
(deftest views-keep-point-on-a-question-as-they-scroll-on ()
  (let ((text (concat ";; -*- lexical-binding: t -*-\n"
                      (mapconcat (lambda (n) (format ";; line %d" n))
                                 (number-sequence 1 14) "\n")
                      "\n(provide 'eah-views-test-point)")))
    (unwind-protect
        (views-test--call-loading
         '(:changed nil :defined nil)
         (lambda (buffer request _)
           (views-test--ask (funcall request)
                            (views-test--load-call "call_1" "eah-views-test-point" text))
           (views-test--to-load-question buffer)
           (let ((scroll-preserve-screen-position 'always))
             (move-to-window-line -1)
             (views-test--press "C-c C-c"))
           ; UI-152: The question before the running Emacs is changed, "Point is on the question, and both have been in sight, wherever the window is then: it approves"
           (assert-equal t (and (get-text-property (point) 'emacs-as-harness-views--change) t)
                         "point is still on the question")))
      (emacs-as-harness-test--unload "eah-views-test-point"))))

; UI-152: The question before the running Emacs is changed, "both have been in sight"
(deftest views-have-the-end-of-each-question-seen-for-itself ()
  (let ((text (concat ";; -*- lexical-binding: t -*-\n"
                      (mapconcat (lambda (n) (format ";; line %d" n))
                                 (number-sequence 1 62) "\n")
                      "\n(provide 'eah-views-test-after)")))
    (unwind-protect
        (views-test--call-loading
         '(:changed nil :defined nil)
         (lambda (buffer request _)
           (views-test--ask (funcall request)
                            (views-test--load-call "call_1" "eah-views-test-short"
                                                   ";; -*- lexical-binding: t -*-\n(provide 'eah-views-test-short)")
                            (views-test--load-call "call_2" "eah-views-test-after" text))
           (views-test--to-load-question buffer)
           (views-test--press "C-c C-c")
           (views-test--wait-for #'views-test--asks "the question")
           (views-test--to-load-question buffer)
           (views-test--press "C-c C-c")
           ; UI-152: The question before the running Emacs is changed, "both have been in sight"
           (assert-equal '(t nil)
                         (list (featurep 'eah-views-test-short)
                               (featurep 'eah-views-test-after))
                         "the end seen of the first question does not stand for the second")))
      (emacs-as-harness-test--unload "eah-views-test-short")
      (emacs-as-harness-test--unload "eah-views-test-after"))))

; UI-152: The question before the running Emacs is changed, "both have been in sight"
; A text that grows, in an ordinary Emacs Buffer, A key pressed twice is run on what the first left, drawn or not
(deftest views-take-nothing-that-keys-kept-from-being-drawn-for-seen ()
  (let ((text (concat ";; -*- lexical-binding: t -*-\n"
                      (mapconcat (lambda (n) (format ";; line %d" n))
                                 (number-sequence 1 10) "\n")
                      "\n(provide 'eah-views-test-undrawn)"))
        (loaded nil))
    (dolist (waiting '(nil t))
      (unwind-protect
          (views-test--call-loading
           '(:changed nil :defined nil)
           (lambda (buffer request _)
             (views-test--ask (funcall request)
                              (views-test--load-call "call_1" "eah-views-test-undrawn" text))
             (views-test--to-load-question buffer)
             (recenter 0)
             (use-local-map (copy-keymap (current-local-map)))
             (local-set-key (kbd "<f5>") (lambda ()
                                           (interactive)
                                           (goto-char (views-test--question-place
                                                       buffer "C-c C-c "))
                                           (recenter -1)))
             (cl-letf (((symbol-function 'input-pending-p) (lambda (&rest _) waiting)))
                      (views-test--press "<f5>"))
             (views-test--to-load-question buffer)
             (recenter 0)
             (views-test--press "C-c C-c")
             (push (featurep 'eah-views-test-undrawn) loaded)))
        (emacs-as-harness-test--unload "eah-views-test-undrawn")))
    ; UI-152: The question before the running Emacs is changed, "both have been in sight"
    (assert-equal '(t nil) (nreverse loaded)
                  "what keys kept from being drawn has not been in sight")))

; UI-152: The question before the running Emacs is changed, "both have been in sight"
(deftest views-have-the-start-of-each-question-seen-for-itself ()
  (let ((text (concat ";; -*- lexical-binding: t -*-\n"
                      (mapconcat (lambda (n) (format ";; line %d" n))
                                 (number-sequence 1 30) "\n")
                      "\n(provide 'eah-views-test-next)")))
    (unwind-protect
        (views-test--call-loading
         '(:changed nil :defined nil)
         (lambda (buffer request _)
           (views-test--ask (funcall request)
                            (views-test--load-call "call_1" "eah-views-test-before"
                                                   ";; -*- lexical-binding: t -*-\n(provide 'eah-views-test-before)")
                            (views-test--load-call "call_2" "eah-views-test-next" text))
           (views-test--to-load-question buffer)
           (recenter 0)
           (views-test--press "C-c C-c")
           (views-test--wait-for #'views-test--asks "the question")
           (views-test--to-load-question buffer 'last)
           (recenter -1)
           (let ((end (window-start)))
             (views-test--press "C-c C-c")
             ; UI-152: The question before the running Emacs is changed, "it shows the next part, scrolling to the start"
             (assert-equal (list t nil t)
                           (list (featurep 'eah-views-test-before)
                                 (featurep 'eah-views-test-next)
                                 (< (window-start) end))
                           "the start seen of the first question does not stand for the second"))))
      (emacs-as-harness-test--unload "eah-views-test-before")
      (emacs-as-harness-test--unload "eah-views-test-next"))))

; UI-152: The question before the running Emacs is changed, "A key pressed before the last step was drawn is no further press"
(deftest views-leave-the-keys-that-wait-after-a-press-to-do-nothing ()
  (let ((text (concat ";; -*- lexical-binding: t -*-\n"
                      (mapconcat (lambda (n) (format ";; line %d" n))
                                 (number-sequence 1 30) "\n")
                      "\n(provide 'eah-views-test-ahead)")))
    (unwind-protect
        (views-test--call-loading
         '(:changed nil :defined nil)
         (lambda (buffer request _)
           (views-test--ask (funcall request)
                            (views-test--load-call "call_1" "eah-views-test-ahead" text))
           (views-test--to-load-question buffer)
           (let ((unread-command-events (list ?\C-c ?\C-c)))
             (views-test--press "C-c C-c")
             (let ((start (window-start)))
               (views-test--press "C-c C-c")
               ; UI-152: The question before the running Emacs is changed, "A key pressed before the last step was drawn is no further press"
               (assert-equal (list start nil (list ?\C-c ?\C-c))
                             (list (window-start) (featurep 'eah-views-test-ahead)
                                   unread-command-events)
                             "the next press neither scrolls nor loads, and the keys stay")))))
      (emacs-as-harness-test--unload "eah-views-test-ahead"))))

; UI-152: The question before the running Emacs is changed, "The end counts as in sight only once the start has been"
(deftest views-count-no-end-in-sight-before-the-start ()
  (let ((text (concat ";; -*- lexical-binding: t -*-\n"
                      (mapconcat (lambda (n) (format ";; line %d" n))
                                 (number-sequence 1 62) "\n")
                      "\n(provide 'eah-views-test-seen)")))
    (unwind-protect
        (views-test--call-loading
         '(:changed nil :defined nil)
         (lambda (buffer request _)
           (views-test--ask (funcall request)
                            (views-test--load-call "call_1" "eah-views-test-seen" text))
           (views-test--to-load-question buffer 'last)
           (recenter -1)
           (views-test--press "C-l")
           (views-test--to-load-question buffer)
           (let ((starts (list (window-start)))
                 (presses 0))
             (while (and (< presses 20) (not (featurep 'eah-views-test-seen)))
               (views-test--press "C-c C-c")
               (push (window-start) starts)
               (cl-incf presses))
             ; UI-152: The question before the running Emacs is changed, "so that C-c C-c passes over nothing of a long question"
             (assert-equal (list t t t)
                           (list (featurep 'eah-views-test-seen)
                                 (< 3 presses)
                                 (apply #'>= (cdr starts)))
                           "each press shows the next part before the last one loads"))))
      (emacs-as-harness-test--unload "eah-views-test-seen"))))

; UI-152: The question before the running Emacs is changed, "As it is asked, point stays where it is"
(deftest views-stay-where-text-is-selected-as-a-question-is-asked ()
  (views-test--call-asking
   (lambda (buffer request _)
     (let ((transient-mark-mode t))
       (with-current-buffer buffer
         (push-mark (point-min) t t)
         (goto-char (point-max)))
       (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
       ; UI-152: The question before the running Emacs is changed, "As it is asked, point stays where it is"
       (assert-equal (list (with-current-buffer buffer (point-max)) 1)
                     (list (window-point (selected-window))
                           (with-current-buffer buffer (mark t)))
                     "point and mark stay")))))

; UI-152: The question before the running Emacs is changed, "Point is on the question, and both have been in sight, wherever the window is then: it approves"
; BR-28: An Approval covers one exact change, Rule
(deftest views-leave-the-next-question-to-be-answered-by-itself ()
  (dolist (how '(key function))
    (views-test--call-asking
     (lambda (buffer request _)
       (views-test--ask (funcall request) (views-test--set-call "call_1" "80")
                        (views-test--set-call "call_2" "90"))
       (views-test--to-question buffer 'last)
       (if (eq how 'key)
           (views-test--press "C-c C-c")
         ; IO-153: What an Extension can do with a Conversation, Format, answer
         (emacs-as-harness-answer-change (caar emacs-as-harness--conversations)
                                         (views-test--asks) t))
       (views-test--forget-keys)
       (doubles-run-until #'views-test--asks "the next question" 5)
       ; UI-152: The question before the running Emacs is changed, "Once the user has answered, point is at the end of the field"
       (assert-equal (with-current-buffer buffer (point-max))
                     (window-point (get-buffer-window buffer))
                     (format "point is not on the next question: %s" how))
       (assert-equal (list 80 t) (list eah-views-test-asked (and (views-test--asks) t))
                     (format "the second change waits: %s" how))))))

; UI-152: The question before the running Emacs is changed, "Point is on the question, and both have been in sight, wherever the window is then: it approves"
(deftest views-take-no-copy-of-a-question-for-the-question ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (views-test--to-question buffer)
     (let ((copy (buffer-substring (point) (line-end-position 2))))
       (goto-char (point-max))
       (kill-new copy)
       (views-test--type "C-y")
       (search-backward "Change this Emacs?")
       ; UI-152: The question before the running Emacs is changed, case 1
       (assert-equal '("Answer the question first.") (views-test--said "C-c C-c")
                     "on the copy, the change is not approved")
       (assert-equal 70 eah-views-test-asked "the value stays")
       (views-test--press "C-c C-k")
       (views-test--answer (funcall request) "Done")
       (search-backward "Change this Emacs?")
       (views-test--press "C-c C-c")
       ; UI-173: The view of one Conversation, "In the field RET puts in a new line, and C-c C-c sends the message"
       (assert-equal (substring-no-properties copy)
                     (car (last (views-test--sent request)))
                     "once answered, the copy is sent as any message")))))

; UI-152: The question before the running Emacs is changed, its words
; UI-173: The view of one Conversation, case 3
(deftest views-keep-right-to-left-values-in-their-places ()
  (views-test--call-asking
   (lambda (buffer request _)
     (put 'eah-views-test-asked 'custom-type '(choice (const "אב") (const "גד")))
     (set-default 'eah-views-test-asked "אב")
     (views-test--ask (funcall request)
                      (views-test--set-call "call_1" "\"גד\""))
     ; A text that grows, in an ordinary Emacs Buffer, A right-to-left value is drawn in its place with a mark after it
     (assert-equal "eah-views-test-asked in every Buffer without its own value: \"אב\"\u200e → \"גד\"\u200e"
                   (nth 5 (views-test--lines buffer))
                   "each value of the question has a mark after it")
     (views-test--to-question buffer)
     (views-test--press "C-c C-c")
     (assert-equal (views-test--line "\"אב\"\u200e → \"גד\"\u200e")
                   (nth 3 (views-test--lines buffer))
                   "each value of the line has a mark after it")
     ; IO-153: What an Extension can do with a Conversation, Each field: line
     (assert-equal (views-test--line "\"אב\" → \"גד\"")
                   (plist-get (nth 1 (plist-get (emacs-as-harness-conversation
                                                 (caar emacs-as-harness--conversations))
                                                :shown))
                              :line)
                   "the line the harness gives holds no mark"))))

; BR-28: An Approval covers one exact change, Example 3
(deftest views-ask-again-where-the-value-changed-meanwhile ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (set-default 'eah-views-test-asked 72)
     (views-test--to-question buffer)
     (views-test--press "C-c C-c")
     ; BR-28: An Approval covers one exact change, Example 3
     (assert-equal 72 eah-views-test-asked "nothing is changed")
     (assert-equal "eah-views-test-asked in every Buffer without its own value: 72 → 80"
                   (nth 5 (views-test--lines buffer))
                   "the change is shown again")
     ; UI-152: The question before the running Emacs is changed, "point that was on the one before is just above it"
     (assert-equal (1- (views-test--question-place buffer "Change this Emacs?")) (point)
                   "point is just above it")
     (views-test--press "C-c C-c")
     (views-test--press "C-c C-c")
     (assert-equal (list 80 (views-test--line "72 → 80"))
                   (list eah-views-test-asked (nth 3 (views-test--lines buffer)))
                   "pressed again there, it approves"))))

; UI-173: The view of one Conversation, case 3
(deftest views-say-that-a-change-failed ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (views-test--to-question buffer)
     (let ((views-test--set-fails t))
       (views-test--press "C-c C-c"))
     ; UI-173: The view of one Conversation, case 3
     (assert-equal (views-test--line "70 → 80" ", failed")
                   (nth 3 (views-test--lines buffer))
                   "the line ends in failed"))))

; UI-152: The question before the running Emacs is changed
(deftest views-show-the-question-in-a-view-opened-anew ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (kill-buffer buffer)
     (emacs-as-harness-views-open (caar emacs-as-harness--conversations))
     ; UI-152: The question before the running Emacs is changed
     (assert-equal `("asking" "You" "Inspect this project"
                     "set_variable eah-views-test-asked"
                     ,@(views-test--change-lines "go to the question") "Message" "")
                   (views-test--lines (window-buffer))
                   "the view opens with the question"))))

; UI-76: The notice that a Conversation asks before it changes Emacs
(deftest views-get-a-notice-of-a-question-out-of-sight ()
  (dolist (seen '(nil t))
    (views-test--call-asking
     (lambda (_ request _)
       (let ((told nil))
         (unless seen
           (switch-to-buffer (get-buffer-create " *views-other*")))
         ; A text that grows, in an ordinary Emacs Buffer, Batch Emacs moves point, and does not draw
         (cl-letf (((symbol-function 'pos-visible-in-window-p) (lambda (&rest _) seen))
                   ((symbol-function 'emacs-as-harness--say)
                    (lambda (text) (push text told))))
           (views-test--ask (funcall request) (views-test--set-call "call_1" "80")))
         ; UI-76: The notice that a Conversation asks before it changes Emacs
         (assert-equal (unless seen '("Asks: Inspect this project (eah-views-test-asked)"))
                       told
                       (format "the end of the view in sight: %s" seen)))))))

; UI-173: The view of one Conversation, case 3
(deftest views-keep-a-line-for-each-change-under-one-id ()
  (views-test--call-asking
   (lambda (buffer request _)
     (dolist (value '("80" "90"))
       (views-test--ask (funcall request) (views-test--set-call "call_1" value))
       (views-test--to-question buffer)
       (views-test--press "C-c C-c"))
     ; UI-173: The view of one Conversation, case 3
     (assert-equal (list (views-test--line "70 → 80") (views-test--line "80 → 90"))
                   (seq-filter (lambda (line) (string-prefix-p "set_variable" line))
                               (cdr (views-test--lines buffer)))
                   "each change keeps its own line"))))

(defun views-test--end-emacs ()
  "Forget the Conversations and their views, as where Emacs ends."
  (dolist (entry emacs-as-harness-views--views)
    (when (buffer-live-p (cdr entry))
      (with-current-buffer (cdr entry)
        (setq kill-buffer-query-functions nil))
      (kill-buffer (cdr entry))))
  (setq emacs-as-harness-views--views nil
        emacs-as-harness--conversations nil))

(defun views-test--resume ()
  "Run the command that resumes, and choose the Conversation changed last."
  (cl-letf (((symbol-function 'completing-read)
             (lambda (_ table &rest _) (car (all-completions "" table)))))
    (call-interactively 'emacs-as-harness-resume-conversation)))

(defun views-test--shows ()
  "The session_id and lines of the view in the selected window, and whether
point is at its end."
  (let ((buffer (window-buffer (selected-window))))
    (list (buffer-local-value 'emacs-as-harness-view-session-id buffer)
          (views-test--lines buffer)
          (with-current-buffer buffer (= (window-point) (point-max))))))

; UI-149: The question before an Extension of one file is loaded, case 4
(deftest views-name-the-first-20-of-what-an-extension-redefines ()
  (let ((names (mapcar (lambda (n) (format "eah-views-test-r%02d" n)) (number-sequence 1 21))))
    (views-test--call-loading
     (list :changed names :defined nil)
     (lambda (buffer request _)
       (views-test--ask (funcall request)
                        (views-test--load-call "call_1" "eah-views-test-many"
                                               ";; -*- lexical-binding: t -*-\n(provide 'eah-views-test-many)"))
       ; UI-149: The question before an Extension of one file is loaded, case 4
       ; BR-66: The user is told what an Extension redefines, Example 3
       (assert-equal
        (list (concat "It can do anything Emacs can. It has 2 lines. It redefines: "
                      (string-join (seq-take names 20) ", ") " and 1 more.")
              names)
        (list (nth 1 (views-test--question-lines buffer))
              (plist-get (views-test--asks) :redefines))
        "20 are named, the rest counted, and an Extension reads them all")))))

; UI-134: The reply once an Extension is loaded, or not, case 11
(deftest views-tell-that-the-check-made-at-the-approval-failed ()
  (views-test--call-loading
   '(:changed nil :defined nil)
   (lambda (buffer request _)
     (views-test--ask (funcall request)
                      (views-test--load-call "call_1" "eah-views-test-linked"
                                             ";; -*- lexical-binding: t -*-\n(provide 'eah-views-test-linked)"))
     (let ((kept (emacs-as-harness-test--kept "eah-views-test-linked"))
           (told nil))
       (make-directory (file-name-directory kept) t)
       (make-symbolic-link "elsewhere.el" kept)
       (cl-letf (((symbol-function 'emacs-as-harness--say)
                  (lambda (words) (push words told))))
         (views-test--to-load-question buffer)
         (views-test--press "C-c C-c"))
       ; UI-134: The reply once an Extension is loaded, or not, case 11
       ; UI-149: The question before an Extension of one file is loaded, the line where it never loaded
       (assert-equal
        '(("eah-views-test-linked did not load: eah-views-test-linked is kept behind a symbolic link, and is not changed.")
          nil
          ("load_extension eah-views-test-linked, not loaded: eah-views-test-linked is kept behind a symbolic link, and is not changed"))
        (list told
              (featurep 'eah-views-test-linked)
              (views-test--load-lines buffer))
        "the user reads why, nothing is loaded, and the line says so")))))

(defun views-test--load-lines (buffer)
  "The lines of the view in BUFFER that give a request of load_extension."
  (seq-filter (lambda (line) (string-prefix-p "load_extension" line))
              (views-test--lines buffer)))

(defun views-test--wait-for (predicate what)
  "Wait until PREDICATE holds, for 5 seconds at most.  WHAT is waited for."
  ; A test waits for an asynchronous answer
  (doubles-run-until predicate what 5))

; UI-149: The question before an Extension of one file is loaded, "All three stay once the Conversation is resumed"
; UI-173: The view of one Conversation, case 3
(deftest views-keep-what-became-of-each-extension-once-resumed ()
  (unwind-protect
      (views-test--call-loading
       '(:changed nil :defined nil)
       (lambda (buffer request _)
         (cl-letf (((symbol-function 'emacs-as-harness--try-load)
                    (lambda (arguments give)
                      (pcase (plist-get arguments :name)
                        ("eah-views-test-untried" (run-at-time 0 nil give "no luck"))
                        ("eah-views-test-stopped" nil)
                        (_ (run-at-time 0 nil give '(:changed nil :defined nil))))
                      #'ignore)))
           (let ((call (lambda (name &optional text)
                         (views-test--load-call
                          "call_1" name (or text (format ";; -*- lexical-binding: t -*-\n(provide '%s)" name)))))
                 (asked (lambda (name)
                          (lambda ()
                            (equal (plist-get (plist-get (views-test--asks) :arguments) :name)
                                   name))))
                 (answer (lambda (keys)
                           (views-test--to-load-question buffer)
                           (views-test--press keys)))
                 (first (funcall request))
                 (lines nil))
             (views-test--ask (funcall request)
                              (funcall call "eah-views-test-untried")
                              (funcall call "eah-views-test-refused")
                              (funcall call "eah-views-test-broken" ";; -*- lexical-binding: t -*-\n(error \"broken\")"))
             (funcall answer "C-c C-k")
             (views-test--wait-for (funcall asked "eah-views-test-broken")
                                   "the question about eah-views-test-broken")
             (funcall answer "C-c C-c")
             (views-test--wait-for (lambda () (not (eq (funcall request) first))) "the request that follows")
             (views-test--ask (funcall request)
                              (funcall call "eah-views-test-linked")
                              (funcall call "eah-views-test-loaded")
                              (funcall call "eah-views-test-stopped"))
             (let ((kept (emacs-as-harness-test--kept "eah-views-test-linked")))
               (make-directory (file-name-directory kept) t)
               (make-symbolic-link "elsewhere.el" kept))
             (funcall answer "C-c C-c")
             (views-test--wait-for (funcall asked "eah-views-test-loaded")
                                   "the question about eah-views-test-loaded")
             (funcall answer "C-c C-c")
             (views-test--wait-for (lambda () (= (length (views-test--load-lines buffer)) 6))
                                   "a line for each Extension")
             ; UI-149: The question before an Extension of one file is loaded, the line where it never loaded
             (assert-equal "load_extension eah-views-test-stopped"
                           (car (last (views-test--load-lines buffer)))
                           "nothing is after the line while it is tried")
             (emacs-as-harness-stop-conversation (caar emacs-as-harness--conversations))
             (setq lines (views-test--load-lines buffer))
             ; UI-149: The question before an Extension of one file is loaded, the paragraph on the line
             (assert-equal '("load_extension eah-views-test-untried, not loaded: no luck"
                             "load_extension eah-views-test-refused, refused"
                             "load_extension eah-views-test-broken, failed"
                             "load_extension eah-views-test-linked, not loaded: eah-views-test-linked is kept behind a symbolic link, and is not changed"
                             "load_extension eah-views-test-loaded"
                             "load_extension eah-views-test-stopped, not loaded")
                           lines
                           "each line says what became of its Extension")
             (views-test--end-emacs)
             (views-test--resume)
             ; UI-149: The question before an Extension of one file is loaded, "All three stay once the Conversation is resumed"
             (assert-equal lines
                           (views-test--load-lines (window-buffer (selected-window)))
                           "and so once it is resumed")))))
    (emacs-as-harness-test--unload "eah-views-test-loaded")))

; UC-109: Resume a conversation, Main success scenario step 2
; UI-173: The view of one Conversation, its words and case 3
; UI-178: The list of Conversations, its words
; IO-133: The events an Extension can follow, Each field: type
(deftest views-open-as-a-conversation-is-resumed ()
  (views-test--call-asking
   (lambda (buffer request conversation)
     (let ((session-id (emacs-as-harness--conversation-session-id conversation))
           (first (funcall request))
           (list-there (locate-library "etaf")))
       (views-test--ask (funcall request)
                        (views-test--set-call "call_1" "80")
                        (views-test--describe-call))
       (emacs-as-harness-answer-change session-id (views-test--asks) t)
       ; A test waits for an asynchronous answer
       (doubles-run-until (lambda () (not (eq (funcall request) first)))
                          "the request that follows" 5)
       (views-test--answer (funcall request) "Done")
       (let ((before (views-test--lines buffer)))
         ; UI-173: The view of one Conversation, case 3
         (assert-equal t (and (member (views-test--line "70 → 80") before) t)
                       "the change has its line until Emacs ends")
         (views-test--end-emacs)
         ; ADR-27: Show the list of Conversations and other panels with ETAF, apart from the core, Consequences
         (when list-there
           (require 'emacs-as-harness-list)
           (add-hook 'emacs-as-harness-event-functions #'emacs-as-harness-list--follow t)
           (emacs-as-harness-list-conversations)
           (delete-other-windows))
         (views-test--resume)
         ; UC-109: Resume a conversation, Main success scenario step 2
         ; UI-173: The view of one Conversation, its words and case 3, "since Emacs was started"
         (assert-equal
          (list session-id
                ; UI-173: The view of one Conversation, case 8
                '("waiting" "You" "Inspect this project" "▸ 2 Tools used"
                  "set_variable eah-views-test-asked" "describe_key C-c c"
                  "Assistant" "Done" "Message" "")
                t)
          (views-test--shows)
          "the view is selected, as it was but for the line of the change")
         ; UI-178: The list of Conversations, its words
         (when list-there
           (assert-equal t (with-current-buffer "*Conversations*"
                             (and (string-match-p "waiting +Inspect this project"
                                                  (buffer-string))
                                  t))
                         "the list that is open shows it")))))))

; BR-54: Every Tool call has an answer before the model is sent more, Example 3
; UC-110: Get the model's answer in a Conversation, Extension 1d
; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
; UI-156: The reply where the model provider gives no answer, a Conversation resumed as failed
(deftest views-give-interrupted-calls-their-error-after-emacs-ended ()
  (views-test--call-asking
   (lambda (_ request conversation)
     (let ((session-id (emacs-as-harness--conversation-session-id conversation))
           (transcript (emacs-as-harness--conversation-transcript conversation))
           (entry (lambda (id type operation)
                    (format "%s {\"type\":\"%s\",\"operation\":\"%s\"" id type operation)))
           (error-of (lambda (operation)
                       (format "{\"type\":\"error\",\"operation\":\"%s\",\"message\":\"no result: the Tool call was interrupted, and may or may not have been carried out\"}"
                               operation))))
       (views-test--ask (funcall request)
                        (views-test--set-call "call_1" "80")
                        (views-test--describe-call))
       (views-test--end-emacs)
       (views-test--resume)
       ; UI-173: The view of one Conversation, its words
       ; UI-156: The reply where the model provider gives no answer, a Conversation resumed as failed
       (assert-equal (list session-id
                           '("failed" "You" "Inspect this project"
                             "set_variable eah-views-test-asked"
                             "describe_key C-c c" "Message" "")
                           t)
                     (views-test--shows)
                     "failed, with no question and no reply under the last line")
       (views-test--type "G o SPC o n C-c C-c")
       ; BR-54: Every Tool call has an answer before the model is sent more, Example 3
       ; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
       (assert-equal
        (list (funcall entry "call_1" "request" "set_variable")
              (funcall entry "call_1" "error" "set_variable")
              (funcall entry "call_key" "request" "describe_key")
              (funcall entry "call_key" "error" "describe_key"))
        (with-temp-buffer
          (insert-file-contents transcript)
          (let ((entries nil))
            (while (re-search-forward
                    "^:tool_call_id: \\(.*\\)\n:message: \\({\"type\":\"[a-z]*\",\"operation\":\"[a-z_]*\"\\)"
                    nil t)
              (push (concat (match-string 1) " " (match-string 2)) entries))
            (nreverse entries)))
        "the transcript has an error for each call, and the first request once")
       ; UC-110: Get the model's answer in a Conversation, Extension 1d
       (assert-equal
        (list '("user" nil "Inspect this project")
              '("assistant" nil nil)
              (list "tool" "call_1" (funcall error-of "set_variable"))
              (list "tool" "call_key" (funcall error-of "describe_key"))
              '("user" nil "Go on"))
        (mapcar (lambda (message)
                  (list (cdr (assq 'role message))
                        (cdr (assq 'tool_call_id message))
                        (cdr (assq 'content message))))
                (nth 0 (funcall request)))
        "the model is sent an error for each call, in order, and then the message")
       ; BR-54: Every Tool call has an answer before the model is sent more, Rule
       (assert-equal 70 (default-value 'eah-views-test-asked)
                     "the change is not made")))))

; UI-85: The command that undoes a change to Emacs
; UI-84: The reply once a change is undone, or not, its words and case 2
; UI-173: The view of one Conversation, case 3, undone
(deftest views-undo-a-change-from-its-line ()
  (views-test--call-asking
   (lambda (buffer request conversation)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (views-test--to-question buffer)
     (views-test--press "C-c C-c")
     (views-test--ask (funcall request) (views-test--set-call "call_2" "90"))
     (views-test--to-question buffer)
     (views-test--press "C-c C-k")
     (let ((transcript (emacs-as-harness--conversation-transcript conversation))
           (messages (copy-tree (emacs-as-harness--conversation-messages conversation) t)))
       (cl-flet ((go-to (text)
                   (goto-char (point-min))
                   (search-forward text)
                   (end-of-line))
                 (written ()
                   (with-temp-buffer
                     (insert-file-contents transcript)
                     (buffer-string))))
         (let ((before (written)))
           (select-window (get-buffer-window buffer))
           (set-buffer buffer)
           (goto-char (point-max))
           (insert "my draft")
           (go-to "70 → 80")
           ; UI-84: The reply once a change is undone, or not, its words
           (assert-equal '("Undone: eah-views-test-asked is 70 again.")
                         (views-test--said "C-c C-u")
                         "the reply is read")
           (assert-equal 70 eah-views-test-asked "the change is undone")
           ; UI-173: The view of one Conversation, case 3
           (assert-equal (views-test--line "70 → 80" ", undone")
                         (buffer-substring-no-properties
                          (line-beginning-position) (line-end-position))
                         "point stays on the line, which says so")
           (assert-equal (list before t)
                         (list (written)
                               (equal messages
                                      (emacs-as-harness--conversation-messages conversation)))
                         "the transcript and the messages are as they were")
           ; UI-84: The reply once a change is undone, or not, case 2
           (assert-equal '("No change here.") (views-test--said "C-c C-u")
                         "pressed again there")
           (go-to "80 → 90, refused")
           (assert-equal '("No change here.") (views-test--said "C-c C-u")
                         "on the line of a refused change")
           (goto-char (point-max))
           (assert-equal '("No change here.") (views-test--said "C-c C-u")
                         "in the field")
           (assert-equal "my draft" (views-test--field-text buffer)
                         "the draft stays")))))))

(defun views-test--places (window)
  "The text WINDOW's point and start, and the mark, are at, in its Buffer."
  (with-current-buffer (window-buffer window)
    (mapcar (lambda (position)
              (save-excursion
                (goto-char position)
                (buffer-substring-no-properties
                 position (min (point-max) (+ position 14)))))
            (list (window-point window) (window-start window) (mark t)))))

(defun views-test--put-places (buffer text)
  "Show BUFFER in a second window, its point, start, and the mark at TEXT."
  (let ((window (split-window (get-buffer-window buffer))))
    (with-current-buffer buffer
      (save-excursion
        (goto-char (point-min))
        (search-forward text)
        (beginning-of-line)
        (set-window-point window (point))
        (set-window-start window (point))
        (push-mark (point) t nil)))
    window))

; UI-173: The view of one Conversation, "otherwise stays still until point is there again" and case 3
(deftest views-leave-what-is-later-where-it-is-as-a-change-is-undone ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (views-test--to-question buffer)
     (views-test--press "C-c C-c")
     (views-test--answer (funcall request) (views-test--lines-of 60))
     (select-window (get-buffer-window buffer))
     (set-buffer buffer)
     (goto-char (point-max))
     (insert "my draft")
     (let ((other (views-test--put-places buffer "line 30")))
       (goto-char (point-min))
       (search-forward "70 → 80")
       (let ((places (views-test--places other)))
         (views-test--type "C-c C-u")
         ; UI-173: The view of one Conversation, case 3, undone
         (assert-equal (views-test--line "70 → 80" ", undone")
                       (nth 3 (views-test--lines buffer))
                       "the line says so")
         ; UI-173: The view of one Conversation, "otherwise stays still until point is there again"
         (assert-equal places (views-test--places other)
                       "the other window and the mark are on the same text")
         ; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
         (assert-equal (list "my draft" t)
                       (list (views-test--field-text buffer) (buffer-modified-p buffer))
                       "the draft stays"))))))

; UI-173: The view of one Conversation, "otherwise stays still until point is there again" and case 3
(deftest views-leave-what-is-later-where-it-is-as-a-line-says-what-became-of-a-change ()
  (dolist (case '((", refused" "C-c C-k" nil) (", failed" "C-c C-c" t)))
    (pcase-let ((`(,end ,keys ,fails) case))
      (views-test--call-asking
       (lambda (buffer request _)
         (views-test--ask (funcall request) (views-test--set-call "call_1" "80")
                          (views-test--describe-call))
         (views-test--to-question buffer)
         (let ((other (views-test--put-places buffer "describe_key"))
               (views-test--set-fails fails))
           (let ((places (views-test--places other)))
             (views-test--press keys)
             ; UI-173: The view of one Conversation, case 3
             (assert-equal (views-test--line "70 → 80" end)
                           (nth 3 (views-test--lines buffer))
                           "the line says so")
             ; UI-173: The view of one Conversation, "otherwise stays still until point is there again"
             (assert-equal places (views-test--places other)
                           (concat "the other window and the mark are on the same text" end)))))))))


; UI-152: The question before the running Emacs is changed, its words
(deftest views-show-what-is-there-in-a-question-once-a-change-is-undone ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (views-test--to-question buffer)
     (views-test--press "C-c C-c")
     (views-test--ask (funcall request) (views-test--set-call "call_2" "90"))
     (select-window (get-buffer-window buffer))
     (set-buffer buffer)
     (goto-char (point-min))
     (search-forward "70 → 80")
     (views-test--type "C-c C-u")
     ; UI-152: The question before the running Emacs is changed, its words
     (assert-equal (string-replace "70 → 80" "70 → 90"
                                   (nth 1 (views-test--change-lines "approve")))
                   (seq-find (lambda (line) (string-prefix-p "eah-views-test-asked in" line))
                             (cdr (views-test--lines buffer)))
                   "the question shows the value there now"))))

(defun key-test--check (key command &optional keymap)
  "What bind_key's check says of KEY, COMMAND, and KEYMAP: its text, or the error"
  (condition-case failure
      (emacs-as-harness--check-key
       (append (list :key key :command command) (and keymap (list :keymap keymap))))
    (error (error-message-string failure))))

(defun key-test--bind (key command &optional keymap)
  "Have bind_key bind KEY to COMMAND in KEYMAP; give its result and what undoes it"
  (let* ((given nil)
         (undo (emacs-as-harness--bind-key
                nil (append (list :key key :command command)
                            (and keymap (list :keymap keymap)))
                (lambda (message) (setq given message)))))
    (list :given given :undo undo)))

(defun key-test--entries (keymap)
  "Every binding KEYMAP itself holds, those under its prefixes too, sorted"
  (let ((found nil))
    (map-keymap-internal
     (lambda (event binding)
       (push (cons (format "%S" event)
                   (if (and (keymapp binding) (not (symbolp binding)))
                       (list 'prefix (key-test--entries binding))
                     binding))
             found))
     keymap)
    (sort found (lambda (one other) (string< (car one) (car other))))))

; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Example 5
; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
(deftest emacs-as-harness-bind-key-binds-a-key-in-global-map-and-loads-nothing ()
  (let ((key (kbd "C-c q")))
    (unwind-protect
        (progn
          ; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
          (assert-equal "unbound" (key-test--check "C-c q" "quick-calc")
                        "nothing is there")
          (let ((change (key-test--bind "C-c q" "quick-calc")))
            ; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
            (assert-equal '(result "unbound → quick-calc") (plist-get change :given)
                          "the result gives the command before and after")
            ; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Example 5
            (assert-equal 'quick-calc (lookup-key global-map key) "the key is bound")
            (assert-equal nil (featurep 'calc) "the command is not loaded")
            ; BR-30: Undoing a change keeps what was changed after it, Rule
            (assert-equal '((undone . "unbound") nil)
                          (list (and (plist-get change :undo)
                                     (funcall (plist-get change :undo)))
                                (lookup-key global-map key))
                          "undone, the key is unbound")))
      (define-key global-map key nil t))))

(defvar eah-test-key-map nil
  "A keymap of the tests' own.")

(defvar eah-test-key-parent nil
  "A keymap of the tests' own, the parent of `eah-test-key-map'.")

; BR-30: Undoing a change keeps what was changed after it, Rule and Example 1
(deftest emacs-as-harness-bind-key-is-undone-to-what-each-key-gave-before ()
  (let* ((keys '("a" "b" "c" "d" "C-c r s t" "C-x y" "C-x z" "M-n" "C-z w"))
         (looked-at (append keys '("C-c" "C-c r" "C-c r s" "C-x" "ESC" "C-z"))))
    (dolist (key keys)
      (setq eah-test-key-parent
            (define-keymap "b" #'undo "c" #'undo "d" #'undo "C-x y" #'undo "C-z y" #'undo))
      (setq eah-test-key-map
            (define-keymap :parent eah-test-key-parent "a" #'redo "d" #'undo))
      (define-key eah-test-key-map "c" nil)
      (define-key eah-test-key-map "\C-z" nil)
      (let* ((gives (lambda ()
                      (list (mapcar (lambda (looked)
                                      (let ((there (lookup-key eah-test-key-map (key-parse looked))))
                                        (if (keymapp there) 'prefix there)))
                                    looked-at)
                            (key-test--entries eah-test-key-map)
                            (key-test--entries eah-test-key-parent))))
             (before (funcall gives))
             (change (key-test--bind key "ignore" "eah-test-key-map")))
        ; BR-28: An Approval covers one exact change, Rule
        (assert-equal 'ignore (lookup-key eah-test-key-map (key-parse key))
                      (concat "bound: " key))
        (when (plist-get change :undo) (funcall (plist-get change :undo)))
        ; BR-30: Undoing a change keeps what was changed after it, Rule and Example 1
        (assert-equal before (funcall gives) (concat "as it was: " key))))))

; BR-30: Undoing a change keeps what was changed after it, Rule and Example 2
(deftest emacs-as-harness-bind-key-leaves-a-key-changed-since ()
  (setq eah-test-key-parent (make-sparse-keymap))
  (setq eah-test-key-map (define-keymap :parent eah-test-key-parent))
  (let ((bound (key-test--bind "C-c q" "ignore" "eah-test-key-map"))
        (prefixed (key-test--bind "p" "ignore" "eah-test-key-map"))
        (inherited (key-test--bind "u" "ignore" "eah-test-key-map"))
        (undo (lambda (change) (and (plist-get change :undo)
                                    (funcall (plist-get change :undo))))))
    (define-key eah-test-key-map (key-parse "C-c q") #'redo)
    (define-key eah-test-key-map "p" nil)
    (define-key eah-test-key-map "px" #'redo)
    (define-key eah-test-key-parent "u" #'undo)
    ; BR-30: Undoing a change keeps what was changed after it, Example 2
    (assert-equal '((changed . "redo") redo)
                  (list (funcall undo bound) (lookup-key eah-test-key-map (key-parse "C-c q")))
                  "bound to another command since")
    ; BR-30: Undoing a change keeps what was changed after it, Example 2
    (assert-equal '((changed . "a prefix of other keys") redo)
                  (list (funcall undo prefixed) (lookup-key eah-test-key-map "px"))
                  "a prefix since")
    ; BR-30: Undoing a change keeps what was changed after it, Rule
    (assert-equal '((changed . "undo") nil)
                  (list (funcall undo inherited)
                        (assoc (format "%S" ?u) (key-test--entries eah-test-key-map)))
                  "the parent's binding made since shows, and nothing hides it")))

(defvar eah-test-key-views nil "Holds the views' keymap.")
(defvar eah-test-key-answers nil "A keymap composed of one that answers questions.")
(defvar eah-test-key-holder nil "A keymap with the views' keymap under a prefix.")
(defvar eah-test-key-meta nil "A keymap that runs a command on ESC.")

; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule and Examples 4 and 7 to 9
; BR-49: A request to a Tool is checked whole before the user is asked, Example 3
(deftest emacs-as-harness-bind-key-binds-nothing-it-cannot-or-may-not ()
  (setq eah-test-key-views emacs-as-harness-views-mode-map
        eah-test-key-answers (make-composed-keymap y-or-n-p-map)
        eah-test-key-holder (define-keymap "h" emacs-as-harness-views-mode-map)
        eah-test-key-meta (define-keymap "ESC" #'ignore))
  (unwind-protect
      (progn
        (defvaralias 'eah-test-key-alias 'emacs-as-harness-views-mode-map)
        (defalias 'eah-test-key-send 'emacs-as-harness-views-send)
        (defalias 'eah-test-key-refuse
          (symbol-function 'emacs-as-harness-views-refuse-or-stop))
        (let* ((keymaps (list global-map emacs-as-harness-views-mode-map y-or-n-p-map
                              eah-test-key-holder eah-test-key-meta))
               (state (lambda () (mapcar #'key-test--entries keymaps)))
               (before (funcall state))
               (cases
                (append
                 '(("foo" "undo" nil "foo is not a key sequence")
                   ("" "undo" nil " is not a key sequence")
                   ("C-g" "undo" nil "C-g cannot be bound")
                   ("C-G" "undo" nil "C-G cannot be bound")
                   ("<t>" "undo" nil "<t> cannot be bound")
                   ("C-c <t>" "undo" nil "C-c <t> cannot be bound")
                   ("<remap> <keyboard-quit>" "undo" nil
                    "<remap> <keyboard-quit> cannot be bound")
                   ("<keymap>" "undo" nil "<keymap> cannot be bound")
                   ("C-c <keymap> a" "undo" nil "C-c <keymap> a cannot be bound")
                   ("C-c q" "eah-test-key-no-command" nil "no command eah-test-key-no-command")
                   ("C-c q" "car" nil "no command car")
                   ("C-n" "emacs-as-harness-views-send" nil
                    "emacs-as-harness-views-send cannot be bound")
                   ("C-n" "emacs-as-harness-views-refuse-or-stop" nil
                    "emacs-as-harness-views-refuse-or-stop cannot be bound")
                   ("C-n" "eah-test-key-send" nil "eah-test-key-send cannot be bound")
                   ("C-n" "eah-test-key-refuse" nil "eah-test-key-refuse cannot be bound")
                   ("C-c q" "undo" "eah-test-key-no-map" "no keymap eah-test-key-no-map")
                   ("C-c q" "undo" "fill-column" "no keymap fill-column")
                   ("q" "undo" "emacs-as-harness-views-mode-map"
                    "emacs-as-harness-views-mode-map cannot be changed")
                   ("q" "undo" "eah-test-key-views" "eah-test-key-views cannot be changed")
                   ("q" "undo" "eah-test-key-alias" "eah-test-key-alias cannot be changed")
                   ("n" "undo" "eah-test-key-answers" "eah-test-key-answers cannot be changed")
                   ("h x" "undo" "eah-test-key-holder" "eah-test-key-holder cannot be changed")
                   ("C-x" "undo" nil "C-x is a prefix of other keys")
                   ("C-f x" "undo" nil "C-f x begins with C-f, which runs forward-char")
                   ("M-n" "undo" "eah-test-key-meta" "M-n begins with ESC, which runs ignore"))
                 (mapcar (lambda (map)
                           (list "n" "undo" map (concat map " cannot be changed")))
                         '("key-translation-map" "input-decode-map" "local-function-key-map"
                           "function-key-map" "query-replace-map" "multi-query-replace-map"
                           "y-or-n-p-map" "special-event-map"))))
               (checked (mapcar (pcase-lambda (`(,key ,command ,map ,_))
                                  (key-test--check key command map))
                                cases))
               (bound (mapcar (pcase-lambda (`(,key ,command ,map ,_))
                                (condition-case failure
                                    (progn (key-test--bind key command map) nil)
                                  (error (error-message-string failure))))
                              cases)))
          ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
          (assert-equal (mapcar (lambda (case) (nth 3 case)) cases) checked
                        "the check says why")
          ; BR-49: A request to a Tool is checked whole before the user is asked, Rule
          (assert-equal (mapcar (lambda (case) (nth 3 case)) cases) bound
                        "and binding says the same")
          ; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Examples 4 and 7 to 9
          (assert-equal before (funcall state) "every keymap is as it was")
          (assert-equal '(nil nil)
                        (list (intern-soft "eah-test-key-no-command")
                              (intern-soft "eah-test-key-no-map"))
                        "looking a name up makes no symbol")))
    (internal-delete-indirect-variable 'eah-test-key-alias)
    (fmakunbound 'eah-test-key-send)
    (fmakunbound 'eah-test-key-refuse)))

; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Example 10
; IO-108: Arguments and results of the Tools that change Emacs, Each field: keymap
(deftest emacs-as-harness-bind-key-passes-another-command-and-a-keymap-not-loaded-yet ()
  (let ((file (make-temp-file "eah-test-key-library" nil ".el"
                              ";;; -*- lexical-binding: t -*-
(defvar eah-test-lazy-key-mode-map (make-sparse-keymap))
(defun eah-test-lazy-key-mode () nil)
(defun eah-test-lazy-key-command () (interactive))")))
    (unwind-protect
        (progn
          (autoload 'eah-test-lazy-key-mode file)
          ; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Example 10
          (assert-equal "unbound"
                        (key-test--check "C-c q" "emacs-as-harness-start-conversation")
                        "a command of the harness's that answers no question")
          ; IO-108: Arguments and results of the Tools that change Emacs, Each field: keymap
          (assert-equal "unbound"
                        (key-test--check "C-c q" "eah-test-lazy-key-command"
                                         "eah-test-lazy-key-mode-map")
                        "the library behind the keymap is loaded before the command is looked for")
          (assert-equal t (boundp 'eah-test-lazy-key-mode-map) "and the keymap is there"))
      (delete-file file)
      (fmakunbound 'eah-test-lazy-key-mode)
      (fmakunbound 'eah-test-lazy-key-command)
      (makunbound 'eah-test-lazy-key-mode-map))))

(defun key-test--undo (change)
  "Undo CHANGE, as `key-test--bind' gave it."
  (funcall (plist-get change :undo)))

; BR-30: Undoing a change keeps what was changed after it, Rule and Example 1
; IO-153: What an Extension can do with a Conversation, Each field: undone
(deftest emacs-as-harness-bind-key-undoes-two-changes-in-either-order ()
  (dolist (keys '(("C-c r s" "C-c r t") ("C-c r s" "C-c r s") ("a" "b")))
    (dolist (order '(older-first newer-first))
      (setq eah-test-key-parent (define-keymap "C-c r" #'redo "z" #'undo))
      (setq eah-test-key-map (make-sparse-keymap))
      (set-keymap-parent eah-test-key-map eah-test-key-parent)
      (define-key eah-test-key-map "\C-c" (make-sparse-keymap))
      (define-key eah-test-key-map "\C-cr" nil)
      (let* ((before (key-test--entries eah-test-key-map))
             (older (key-test--bind (car keys) "ignore" "eah-test-key-map"))
             (newer (key-test--bind (cadr keys) "forward-char" "eah-test-key-map")))
        (if (equal (car keys) (cadr keys))
            ; the same key twice is undone the newer first alone
            (progn (key-test--undo newer) (key-test--undo older))
          (mapc #'key-test--undo (if (eq order 'older-first)
                                     (list older newer)
                                   (list newer older))))
        ; BR-30: Undoing a change keeps what was changed after it, Example 1
        (assert-equal before (key-test--entries eah-test-key-map)
                      (format "as it was: %S %s" keys order)))))
  (dolist (order '(older-first newer-first))
    (setq eah-test-key-map (make-sparse-keymap))
    (let ((older (key-test--bind "C-c r s" "ignore" "eah-test-key-map"))
          (newer (key-test--bind "C-c r t" "forward-char" "eah-test-key-map")))
      (mapc #'key-test--undo (if (eq order 'older-first)
                                 (list older newer)
                               (list newer older)))
      ; IO-153: What an Extension can do with a Conversation, Each field: undone
      (assert-equal '(keymap) eah-test-key-map
                    (format "no empty prefix is left: %s" order)))))

; BR-30: Undoing a change keeps what was changed after it, Rule and Example 2
; IO-153: What an Extension can do with a Conversation, Each field: undone and changed
(deftest emacs-as-harness-bind-key-is-undone-in-the-keymap-the-variable-holds-now ()
  (setq eah-test-key-map (make-sparse-keymap))
  (let* ((change (key-test--bind "C-c q" "ignore" "eah-test-key-map"))
         (old eah-test-key-map))
    (setq eah-test-key-map (define-keymap "C-c q" #'redo))
    ; IO-153: What an Extension can do with a Conversation, Each field: changed
    (assert-equal '(changed . "redo") (key-test--undo change) "replaced since")
    (setq eah-test-key-map nil)
    ; IO-153: What an Extension can do with a Conversation, Each field: changed
    (assert-equal '(changed . "unbound") (key-test--undo change) "no keymap now")
    ; BR-30: Undoing a change keeps what was changed after it, Rule
    (setq eah-test-key-map (copy-keymap old))
    ; IO-153: What an Extension can do with a Conversation, Each field: undone
    (assert-equal '((undone . "unbound") (keymap))
                  (list (key-test--undo change) eah-test-key-map)
                  "copied with the binding in it")))

; BR-30: Undoing a change keeps what was changed after it, Rule
(deftest emacs-as-harness-bind-key-takes-away-no-prefix-the-user-bound-since ()
  (setq eah-test-key-map (make-sparse-keymap))
  (let ((older (key-test--bind "C-c r s" "ignore" "eah-test-key-map"))
        (mine (make-sparse-keymap)))
    (define-key eah-test-key-map (key-parse "C-c r") mine)
    (key-test--undo older)
    (let ((newer (key-test--bind "C-c r t" "ignore" "eah-test-key-map")))
      (key-test--undo newer)
      ; BR-30: Undoing a change keeps what was changed after it, Rule
      (assert-equal t (eq mine (lookup-key eah-test-key-map (key-parse "C-c r")))
                    "the user's own prefix stays"))))

; BR-30: Undoing a change keeps what was changed after it, Rule
(deftest emacs-as-harness-bind-key-forgets-a-prefix-it-has-taken-away ()
  (setq eah-test-key-map (make-sparse-keymap))
  (let* ((older (key-test--bind "C-c q" "ignore" "eah-test-key-map"))
         (prefix (lookup-key eah-test-key-map (key-parse "C-c"))))
    (key-test--undo older)
    (define-key eah-test-key-map (key-parse "C-c") prefix)
    (key-test--undo (key-test--bind "C-c r" "ignore" "eah-test-key-map"))
    ; BR-30: Undoing a change keeps what was changed after it, Rule
    (assert-equal t (eq prefix (lookup-key eah-test-key-map (key-parse "C-c")))
                  "bound there again by the user, it stays")))

(defvar eah-test-key-other nil "Holds the keymap `eah-test-key-map' holds.")

; BR-30: Undoing a change keeps what was changed after it, Rule and Example 1
(deftest emacs-as-harness-bind-key-takes-a-prefix-away-by-either-name-of-a-keymap ()
  (setq eah-test-key-map (make-sparse-keymap))
  (setq eah-test-key-other eah-test-key-map)
  (let ((older (key-test--bind "C-c s" "ignore" "eah-test-key-map"))
        (newer (key-test--bind "C-c t" "ignore" "eah-test-key-other")))
    (key-test--undo older)
    (key-test--undo newer)
    ; BR-30: Undoing a change keeps what was changed after it, Example 1
    (assert-equal '(keymap) eah-test-key-map "no empty prefix is left")))

; BR-30: Undoing a change keeps what was changed after it, Rule and Example 2
(deftest emacs-as-harness-bind-key-writes-nothing-into-a-keymap-that-only-inherits-the-key ()
  (setq eah-test-key-map (define-keymap "q" #'redo))
  (let ((change (key-test--bind "q" "ignore" "eah-test-key-map")))
    (setq eah-test-key-map (define-keymap :parent (define-keymap "q" #'ignore)))
    ; BR-30: Undoing a change keeps what was changed after it, Example 2
    (assert-equal '((changed . "ignore") nil)
                  (list (key-test--undo change) (key-test--entries eah-test-key-map))
                  "the new keymap never held the binding, and is left")))

; IO-153: What an Extension can do with a Conversation, Each field: undone
(deftest emacs-as-harness-bind-key-is-undone-from-a-buffer-with-shorthands ()
  (setq eah-test-key-map (make-sparse-keymap))
  (let ((change (key-test--bind "q" "ignore" "eah-test-key-map")))
    (with-temp-buffer
      (setq-local read-symbol-shorthands '(("eah-test-key-" . "eah-test-other-key-")))
      ; IO-153: What an Extension can do with a Conversation, Each field: undone
      (assert-equal '(undone . "unbound") (key-test--undo change)
                    "the keymap the change was made in, by its own name"))))

; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule and Examples 4 and 13
(deftest emacs-as-harness-bind-key-closes-a-keymap-as-it-is-outside-a-let ()
  (setq eah-test-key-views emacs-as-harness-views-mode-map)
  ; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule
  (assert-equal '("eah-test-key-views cannot be changed" "minibuffer-local-map cannot be changed")
                (let ((emacs-as-harness-views-mode-map (make-sparse-keymap))
                      (y-or-n-p-map (make-sparse-keymap)))
                  (list (key-test--check "z" "undo" "eah-test-key-views")
                        (key-test--check "n" "undo" "minibuffer-local-map")))
                "a keymap of the harness's, and one a closed keymap inherits from"))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: keymap
(deftest emacs-as-harness-bind-key-binds-in-the-keymap-outside-a-let ()
  (setq eah-test-key-map (make-sparse-keymap))
  (let ((change (let ((eah-test-key-map (make-sparse-keymap)))
                  (key-test--bind "q" "ignore" "eah-test-key-map"))))
    ; IO-108: Arguments and results of the Tools that change Emacs, Each field: keymap
    (assert-equal 'ignore (lookup-key eah-test-key-map "q") "the user's own keymap")
    ; IO-153: What an Extension can do with a Conversation, Each field: undone
    (assert-equal '((undone . "unbound") nil)
                  (list (let ((eah-test-key-map (make-sparse-keymap)))
                          (key-test--undo change))
                        (lookup-key eah-test-key-map "q"))
                  "undone there too")))

; BR-30: Undoing a change keeps what was changed after it, Rule and Example 1
(deftest emacs-as-harness-bind-key-is-undone-in-a-full-and-in-a-composed-keymap ()
  (dolist (map (list (let ((full (make-keymap)))
                       (define-key full "a" #'redo)
                       (define-key full "b" #'redo)
                       full)
                     (make-composed-keymap (list (define-keymap "a" #'redo)
                                                 (define-keymap "b" #'undo)))))
    (setq eah-test-key-map map)
    (let ((change (key-test--bind "a" "ignore" "eah-test-key-map")))
      ; BR-30: Undoing a change keeps what was changed after it, Example 1
      (assert-equal '((undone . "redo") redo)
                    (list (key-test--undo change) (lookup-key eah-test-key-map "a"))
                    (format "%S" (car-safe (cadr map)))))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: keymap
(deftest emacs-as-harness-bind-key-binds-under-an-autoloaded-keymap ()
  (let ((file (make-temp-file "eah-test-key-prefix" nil ".el"
                              "(defvar eah-test-loaded-prefix-map (make-sparse-keymap))
(defalias 'eah-test-loaded-prefix eah-test-loaded-prefix-map)")))
    (unwind-protect
        (dolist (where '(prefix keymap))
          (autoload 'eah-test-loaded-prefix file nil nil 'keymap)
          (setq eah-test-key-map (if (eq where 'prefix)
                                     (define-keymap "p" 'eah-test-loaded-prefix)
                                   'eah-test-loaded-prefix))
          (let* ((key (if (eq where 'prefix) "p q" "q"))
                 (change (key-test--bind key "ignore" "eah-test-key-map")))
            ; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
            (assert-equal '(result "unbound → ignore") (plist-get change :given)
                          (format "bound: %s" where))
            ; BR-30: Undoing a change keeps what was changed after it, Example 1
            (assert-equal '(undone . "unbound") (key-test--undo change)
                          (format "undone: %s" where))
            (fmakunbound 'eah-test-loaded-prefix)
            (makunbound 'eah-test-loaded-prefix-map)))
      (delete-file file)
      (fmakunbound 'eah-test-loaded-prefix)
      (makunbound 'eah-test-loaded-prefix-map))))

; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule
(deftest emacs-as-harness-bind-key-loads-an-autoloaded-prefix-before-judging-it ()
  (let ((file (make-temp-file "eah-test-key-closed" nil ".el"
                              "(defalias 'eah-test-loaded-closed y-or-n-p-map)")))
    (unwind-protect
        (progn
          (autoload 'eah-test-loaded-closed file nil nil 'keymap)
          (setq eah-test-key-map (define-keymap "p" 'eah-test-loaded-closed))
          ; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule
          (assert-equal "eah-test-key-map cannot be changed"
                        (key-test--check "p n" "undo" "eah-test-key-map")))
      (delete-file file)
      (fmakunbound 'eah-test-loaded-closed))))

; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule and Example 13
(deftest emacs-as-harness-bind-key-binds-in-nothing-a-closed-keymap-inherits-from ()
  (require 'kmacro)
  (let ((parent (keymap-parent input-decode-map))
        (xterm (make-sparse-keymap)))
    (setq eah-test-key-views xterm)
    (unwind-protect
        (progn
          ; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule
          (set-keymap-parent input-decode-map (make-composed-keymap (list xterm) parent))
          ; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Example 13
          (assert-equal '("eah-test-key-views cannot be changed"
                          "minibuffer-local-map cannot be changed")
                        (list (key-test--check "z" "undo" "eah-test-key-views")
                              (key-test--check "n" "undo" "minibuffer-local-map"))
                        "under input-decode-map, and under y-or-n-p-map"))
      (set-keymap-parent input-decode-map parent)))
  ; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule
  (assert-equal "unbound" (key-test--check "C-c q" "undo" "text-mode-map")
                "what a keymap of the harness's inherits from is open"))

; UL-13: Approval, definition
(deftest emacs-as-harness-bind-key-shows-a-key-as-emacs-writes-it-with-nothing-unseen ()
  ; UL-13: Approval, definition
  (assert-equal '((:key "C-\\" :command "undo")
                  (:key "M-x" :command "undo" :keymap "global-map")
                  (:key "\\N{U+200B}" :command "undo"))
                (mapcar (lambda (arguments)
                          (emacs-as-harness--shown-key arguments))
                        (list (list :key "C-\\" :command "undo")
                              (list :key "ESC x" :command "undo" :keymap "global-map")
                              (list :key "\u200b" :command "undo")))
                "as key-description writes the key, and an escape for what is not seen"))

(defvar eah-views-test-keys nil
  "A keymap of the tests' own, for a model to bind keys in.")

(defun views-test--bind-call (key command &optional keymap)
  "The JSON of a Tool call that binds KEY to COMMAND, in KEYMAP."
  (json-serialize
   `((id . "call_1") (type . "function")
     (function . ((name . "bind_key")
                  (arguments . ,(decode-coding-string
                                 (json-serialize
                                  `((key . ,key) (command . ,command)
                                    ,@(and keymap `((keymap . ,keymap)))))
                                 'utf-8)))))))

(defun views-test--bind-lines (buffer)
  "The lines of BUFFER that tell of a key: the question's first, or the change's."
  (seq-filter (lambda (line)
                (or (equal line "Change this Emacs?")
                    (string-search " → " line)))
              (cdr (views-test--lines buffer))))

; UI-152: The question before the running Emacs is changed, its words and third example
; UI-173: The view of one Conversation, case 3
; IO-141: Canonical transcript Approval encoding, Each field: before and after
; UI-84: The reply once a change is undone, or not, its words
(deftest views-bind-a-key-by-approval-and-undo-it ()
  (unwind-protect
      (views-test--call-asking
       (lambda (buffer request _)
         (views-test--ask (funcall request) (views-test--bind-call "C-c q" "quick-calc"))
         ; UI-152: The question before the running Emacs is changed, its words and third example
         (assert-equal '("Change this Emacs?" "C-c q in global-map: unbound → quick-calc")
                       (views-test--bind-lines buffer)
                       "the question names the key and global-map")
         (views-test--to-question buffer)
         (views-test--press "C-c C-c")
         (assert-equal 'quick-calc (lookup-key global-map (kbd "C-c q")) "the key is bound")
         ; UI-173: The view of one Conversation, case 3
         (assert-equal '("bind_key C-c q in global-map: unbound → quick-calc")
                       (views-test--bind-lines buffer)
                       "the line says what was done")
         ; IO-141: Canonical transcript Approval encoding, Each field: before and after
         (assert-equal t
                       (with-temp-buffer
                         (insert-file-contents
                          (plist-get (emacs-as-harness-conversation
                                      (caar emacs-as-harness--conversations))
                                     :transcript))
                         (and (search-forward ":before: unbound\n:after: quick-calc\n" nil t)
                              t))
                       "the Approval keeps both")
         (doubles-run-until (lambda ()
                              (seq-some (lambda (content)
                                          (and content (string-search "unbound → quick-calc" content)))
                                        (views-test--sent (lambda () (funcall request)))))
                            "the result of bind_key" 5)
         ; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
         (assert-equal "{\"type\":\"result\",\"operation\":\"bind_key\",\"content\":\"unbound → quick-calc\"}"
                       (car (last (views-test--sent (lambda () (funcall request)))))
                       "the model gets the result")
         (goto-char (point-min))
         (search-forward "bind_key C-c q in")
         ; UI-84: The reply once a change is undone, or not, its words
         (assert-equal '("Undone: C-c q is unbound again.") (views-test--said "C-c C-u")
                       "the user is told")
         (assert-equal nil (lookup-key global-map (kbd "C-c q")) "the key is unbound")))
    (define-key global-map (kbd "C-c q") nil t)))

; UI-173: The view of one Conversation, its example of a refusal
; UC-64: Let a model change the running Emacs, Extension 3a
(deftest views-name-the-keymap-of-a-key-the-user-refuses ()
  (setq eah-views-test-keys (make-sparse-keymap))
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request)
                      (views-test--bind-call "C-c א" "undo" "eah-views-test-keys"))
     ; UI-152: The question before the running Emacs is changed, its words
     (assert-equal '("Change this Emacs?" "C-c א\u200e in eah-views-test-keys: unbound → undo")
                   (views-test--bind-lines buffer)
                   "the question names the keymap, and the key has its mark")
     (views-test--to-question buffer)
     (views-test--press "C-c C-k")
     ; UI-173: The view of one Conversation, its example of a refusal
     (assert-equal '("bind_key C-c א in eah-views-test-keys: unbound\u200e → undo, refused")
                   (views-test--bind-lines buffer)
                   "the line says it was refused")
     ; UC-64: Let a model change the running Emacs, Extension 3a
     (assert-equal '(keymap) eah-views-test-keys "nothing is bound"))))

; BR-28: An Approval covers one exact change, Example 3
(deftest views-ask-again-where-the-key-was-bound-meanwhile ()
  (setq eah-views-test-keys (make-sparse-keymap))
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request)
                      (views-test--bind-call "q" "undo" "eah-views-test-keys"))
     (define-key eah-views-test-keys "q" #'redo)
     (views-test--to-question buffer)
     (views-test--press "C-c C-c")
     ; BR-28: An Approval covers one exact change, Example 3
     (assert-equal 'redo (lookup-key eah-views-test-keys "q") "nothing is changed")
     (assert-equal '("Change this Emacs?" "q in eah-views-test-keys: redo → undo")
                   (views-test--bind-lines buffer)
                   "the question shows that command"))))

; UI-84: The reply once a change is undone, or not, case 1
; BR-30: Undoing a change keeps what was changed after it, Example 2
(deftest views-leave-a-key-bound-since-the-change ()
  (setq eah-views-test-keys (make-sparse-keymap))
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request)
                      (views-test--bind-call "q" "undo" "eah-views-test-keys"))
     (views-test--to-question buffer)
     (views-test--press "C-c C-c")
     (define-key eah-views-test-keys "q" #'redo)
     (goto-char (point-min))
     (search-forward "bind_key q in")
     ; UI-84: The reply once a change is undone, or not, case 1
     (assert-equal '("Not undone: q is now redo.") (views-test--said "C-c C-u")
                   "the reply names the command")
     ; BR-30: Undoing a change keeps what was changed after it, Example 2
     (assert-equal 'redo (lookup-key eah-views-test-keys "q") "the key is left"))))

; BR-49: A request to a Tool is checked whole before the user is asked, Example 3
(deftest views-are-asked-nothing-about-a-command-nobody-has ()
  (views-test--call-asking
   (lambda (_ request _)
     (views-test--answer (funcall request) nil
                         (concat "[" (views-test--bind-call "C-c q" "eah-test-key-nobody") "]"))
     (let* ((error-given "{\"type\":\"error\",\"operation\":\"bind_key\",\"message\":\"no command eah-test-key-nobody\"}")
            (given (lambda ()
                     (member error-given (views-test--sent (lambda () (funcall request))))))
            (asked nil))
       (doubles-run-until (lambda () (or (funcall given) (setq asked (views-test--asks))))
                          "the error, or a question" 5)
       ; BR-49: A request to a Tool is checked whole before the user is asked, Example 3
       (assert-equal '(t nil) (list (and (funcall given) t) asked)
                     "the model is told, and the Conversation never asks")))))

; UI-76: The notice that a Conversation asks before it changes Emacs
(deftest views-get-a-notice-that-names-the-key ()
  (setq eah-views-test-keys (make-sparse-keymap))
  (views-test--call-asking
   (lambda (_ request _)
     (let ((told nil))
       (switch-to-buffer (get-buffer-create " *views-other*"))
       (cl-letf (((symbol-function 'emacs-as-harness--say)
                  (lambda (text) (push text told))))
         (views-test--ask (funcall request)
                          (views-test--bind-call "q" "undo" "eah-views-test-keys")))
       ; UI-76: The notice that a Conversation asks before it changes Emacs
       (assert-equal '("Asks: Inspect this project (q)") told "the notice names the key")))))

; UI-173: The view of one Conversation, case 3
; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
(deftest views-say-in-the-line-what-is-there-after-the-change ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (views-test--to-question buffer)
     (let ((views-test--set-declines t))
       (views-test--press "C-c C-c"))
     ; UI-173: The view of one Conversation, case 3
     (assert-equal (views-test--line "70 → 70")
                   (nth 3 (views-test--lines buffer))
                   "not the value asked for"))))

; UI-70: The notice that a Conversation has its answer, or gets none
; UI-178: The list of Conversations, "one to a line"
(deftest views-work-out-the-first-line-of-a-long-run-of-blanks-at-once ()
  (let* ((blanks (concat " \n a" (make-string 20000 ?\s) "b  \nc"))
         (start (float-time))
         (lines (list (emacs-as-harness--first-line blanks 40)
                      (emacs-as-harness-views--name "ses_1" `(("user" . ,blanks))))))
    (assert-equal (let ((cut (concat "a" (make-string 39 ?\s) "…")))
                    (list cut (concat cut " (ses_1)")))
                  lines "the line, cut")
    (assert-equal t (< (- (float-time) start) 0.5) "at once")))

(defun views-test--draw (window)
  "Run what Emacs runs as it is about to draw WINDOW."
  (funcall pre-redisplay-function (list window)))

(defun views-test--drawn-as (window char)
  "What WINDOW's display table has CHAR drawn as, nil where it has no table."
  (when (window-display-table window)
    (aref (window-display-table window) char)))

(defun views-test--table (from to)
  "A display table that draws FROM as TO."
  (let ((table (make-display-table)))
    (aset table from (vector to))
    table))

; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
(deftest views-draw-a-question-under-no-display-table-of-the-users ()
  (views-test--call-asking
   (lambda (buffer request _)
     (let ((window (get-buffer-window buffer))
           (standard standard-display-table)
           (theirs (views-test--table ?8 ?5)))
       (unwind-protect
           (progn
             (setq standard-display-table (views-test--table ?8 ?3))
             (with-current-buffer buffer
               (setq buffer-display-table (views-test--table ?8 ?4)))
             (set-window-display-table window theirs)
             (views-test--draw window)
             ; UI-152: The question before the running Emacs is changed, "The question before any change to the running Emacs is drawn as its text is"
             (assert-equal theirs (window-display-table window) "no question, no change")
             (views-test--ask (funcall request) (views-test--set-call "call_1" "800"))
             (views-test--draw window)
             ; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
             (assert-equal (list (vector ?8) (vector ?0) (vector ?→) (vector ?\s) (vector ?\n))
                           (mapcar (lambda (char) (views-test--drawn-as window char))
                                   (list ?8 ?0 ?→ ?\s ?\n))
                           "each character of the question is drawn as itself")
             (views-test--draw window)
             (views-test--to-question buffer)
             (views-test--press "C-c C-k")
             (views-test--draw window)
             (assert-equal theirs (window-display-table window)
                           "answered, the window has the user's table again"))
         (setq standard-display-table standard))))))

; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
(deftest views-give-a-window-its-display-table-back-as-it-leaves-the-question ()
  (views-test--call-asking
   (lambda (buffer request _)
     (let ((window (get-buffer-window buffer))
           (theirs (views-test--table ?8 ?5)))
       (views-test--ask (funcall request) (views-test--set-call "call_1" "800"))
       (set-window-display-table window theirs)
       (views-test--draw window)
       (set-window-buffer window (get-buffer-create " *views-other*"))
       (views-test--draw window)
       ; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
       (assert-equal theirs (window-display-table window)
                     "what the window shows next is drawn as the user has it")))))

; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
(deftest views-leave-no-display-table-behind-a-restored-window-configuration ()
  (views-test--call-asking
   (lambda (buffer request _)
     (let ((window (get-buffer-window buffer))
           (theirs (views-test--table ?8 ?5)))
       (set-window-display-table window theirs)
       (views-test--ask (funcall request) (views-test--set-call "call_1" "800"))
       (views-test--draw window)
       (let ((configuration (current-window-configuration)))
         (views-test--to-question buffer)
         (views-test--press "C-c C-k")
         (views-test--draw window)
         (set-window-configuration configuration)
         (views-test--draw window)
         ; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
         (assert-equal theirs (window-display-table window)
                       "with no question, the window has the user's table"))))))

; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
(deftest views-draw-the-next-question-of-a-view-as-its-text-is ()
  (views-test--call-asking
   (lambda (buffer request _)
     (let ((window (get-buffer-window buffer)))
       (views-test--ask (funcall request) (views-test--set-call "call_1" "800")
                        (views-test--set-call "call_2" "913"))
       (views-test--draw window)
       (views-test--to-question buffer)
       (views-test--press "C-c C-k")
       (doubles-run-until #'views-test--asks "the next question" 5)
       (views-test--draw window)
       ; UI-152: The question before the running Emacs is changed, "The question before any change to the running Emacs is drawn as its text is"
       (assert-equal (list (vector ?9) (vector ?1) (vector ?3))
                     (mapcar (lambda (char) (views-test--drawn-as window char))
                             (list ?9 ?1 ?3))
                     "characters the question before it lacked are drawn as themselves")))))

; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
(deftest views-draw-a-question-whole-whatever-is-set-after-the-view-is-made ()
  (views-test--call-asking
   (lambda (buffer request _)
     (let ((window (get-buffer-window buffer))
           (settings '((truncate-lines . t)
                       (truncate-partial-width-windows . t)
                       (bidi-paragraph-direction . right-to-left)
                       (display-line-numbers . t)
                       (tab-width . 1000)
                       (selective-display . 2)))
           (read (lambda (buffer)
                   (mapcar (lambda (name) (buffer-local-value name buffer))
                           '(truncate-lines truncate-partial-width-windows
                             bidi-paragraph-direction display-line-numbers
                             tab-width selective-display)))))
       (with-current-buffer buffer
         (pcase-dolist (`(,name . ,value) settings)
           (set (make-local-variable name) value)))
       (views-test--draw window)
       ; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
       (assert-equal (mapcar #'cdr settings) (funcall read buffer)
                     "with no question, the settings are left as they are")
       (views-test--ask (funcall request) (views-test--set-call "call_1" "800"))
       (views-test--draw window)
       ; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
       (assert-equal '(nil nil left-to-right nil 8 nil) (funcall read buffer)
                     "none of them cuts, hides, or turns a question")))))

; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
(deftest views-give-the-users-display-table-back-once-a-second-question-is-answered ()
  (views-test--call-asking
   (lambda (buffer request _)
     (let ((window (get-buffer-window buffer))
           (theirs (views-test--table ?8 ?5)))
       (set-window-display-table window theirs)
       (views-test--ask (funcall request) (views-test--set-call "call_1" "800")
                        (views-test--set-call "call_2" "913"))
       (views-test--draw window)
       (views-test--to-question buffer)
       (views-test--press "C-c C-k")
       (doubles-run-until #'views-test--asks "the next question" 5)
       (views-test--draw window)
       (views-test--to-question buffer)
       (views-test--press "C-c C-k")
       (views-test--draw window)
       ; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
       (assert-equal theirs (window-display-table window)
                     "not one of the harness's own")))))

; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
(deftest views-draw-a-question-from-left-to-right-under-right-to-left-text ()
  (views-test--call-asking
   (lambda (buffer request _)
     (let ((window (get-buffer-window buffer)))
       (views-test--answer (funcall request) "Here it is:\n\nשלום לכם"
                           (concat "[" (views-test--set-call "call_1" "800") "]"))
       ; A test waits for an asynchronous answer
       (doubles-run-until #'views-test--asks "the question" 5)
       (views-test--draw window)
       (views-test--to-question buffer)
       ; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
       (assert-equal 'left-to-right (current-bidi-paragraph-direction)
                     "the text above does not turn the question round")))))

; UI-149: The question before an Extension of one file is loaded
; UI-152: The question before the running Emacs is changed, "is drawn as its text is"
(deftest views-mark-arabic-letters-as-right-to-left ()
  ; UI-152: The question before the running Emacs is changed, "is drawn as its text is"
  (assert-equal "(f \"\u200eسلام\u200e\" \"\u200eب\u200e\" 1)"
                (emacs-as-harness-views--mark-right-to-left "(f \"سلام\" \"ب\" 1)")
                "a mark stands before and after each run of them"))

; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
(deftest views-have-no-font-lock ()
  (views-test--call-asking
   (lambda (buffer _ _)
     (with-current-buffer buffer
       (let ((noninteractive nil))
         (font-lock-add-keywords nil (list "Change"))
         (font-lock-mode 1)))
     ; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
     (assert-equal nil (buffer-local-value 'jit-lock-mode buffer)
                   "nothing is fontified in the view as it is drawn"))))

; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
(deftest views-cut-and-join-no-line-and-leave-the-direction-alone ()
  (let ((hook text-mode-hook))
    (unwind-protect
        (progn
          (add-hook 'text-mode-hook (lambda () (setq truncate-lines t)))
          (views-test--call-asking
           (lambda (buffer _ _)
             (with-current-buffer buffer
               ; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
               (assert-equal '(nil nil nil nil)
                             (list truncate-lines truncate-partial-width-windows
                                   auto-composition-mode
                                   (local-variable-p 'bidi-paragraph-direction))
                             "no line of the view is cut or joined, and its direction is the user's")))))
      (setq text-mode-hook hook))))

(defun views-test--load-call (id name text)
  "The JSON of a Tool call ID that gives the Extension NAME with TEXT."
  (json-serialize
   `((id . ,id) (type . "function")
     (function . ((name . "load_extension")
                  (arguments . ,(decode-coding-string
                                 (json-serialize `((name . ,name) (text . ,text)))
                                 'utf-8)))))))

(defun views-test--call-loading (tried function)
  "Call FUNCTION as `views-test--call' does, in a HOME of its own, where the try
of an Extension gives TRIED, or runs where TRIED is nil."
  (emacs-as-harness-test--call-with-home
   (lambda (_)
     (cl-letf (((symbol-function 'emacs-as-harness--try-load)
                (if tried
                    (lambda (_ give)
                      (run-at-time 0 nil give tried)
                      #'ignore)
                  (symbol-function 'emacs-as-harness--try-load))))
       (views-test--call function)))))

(defun views-test--loaded-none (name)
  "What is loaded or kept of the Extension NAME."
  (list (featurep (intern name))
        (file-exists-p (emacs-as-harness-test--kept name))))

(defun views-test--to-load-question (buffer &optional where)
  "Put point on the question about an Extension in BUFFER, at its `first' line
or the `last'."
  (select-window (get-buffer-window buffer))
  (set-buffer buffer)
  (goto-char (point-min))
  (if (eq where 'last)
      (re-search-forward "^C-c C-c .*, C-c C-k refuse$")
    (search-forward "Load ")
    (beginning-of-line)
    (recenter 0))
  (views-test--note))

(defun views-test--question-lines (buffer)
  "The lines of the question about an Extension in BUFFER."
  (let* ((lines (views-test--lines buffer))
         (from (seq-position lines "Load " (lambda (line start) (string-prefix-p start line))))
         (to (seq-position lines ", C-c C-k refuse"
                           (lambda (line end) (string-suffix-p end line)))))
    (and from to (seq-subseq lines from (1+ to)))))

(defun views-test--approval (conversation)
  "The section Approvals of CONVERSATION's transcript."
  (with-temp-buffer
    (insert-file-contents (emacs-as-harness--conversation-transcript conversation))
    (buffer-substring (progn (search-forward "\n* Approvals\n") (point))
                      (progn (search-forward "\n* Branches") (point)))))

; UC-98: Have a model write an Extension of one file, Extension 4a
; UI-149: The question before an Extension of one file is loaded, the line once the user has answered
(deftest views-load-nothing-of-an-extension-the-user-refuses ()
  (views-test--call-loading
   '(:changed nil :defined ("eah-views-test-fn"))
   (lambda (buffer request _)
     (views-test--ask (funcall request)
                      (views-test--load-call
                       "call_1" "eah-views-test-no"
                       ";; -*- lexical-binding: t -*-\n(defun eah-views-test-fn () 1)\n(provide 'eah-views-test-no)\n"))
     (views-test--to-load-question buffer)
     (views-test--press "C-c C-k")
     ; UC-98: Have a model write an Extension of one file, Extension 4a
     (assert-equal '(nil nil) (views-test--loaded-none "eah-views-test-no")
                   "nothing is loaded or kept")
     (assert-equal nil (fboundp 'eah-views-test-fn) "the function is not there")
     ; UI-149: The question before an Extension of one file is loaded, the line once the user has answered
     (assert-equal '("load_extension eah-views-test-no, refused")
                   (seq-filter (lambda (line) (string-prefix-p "load_extension" line))
                               (views-test--lines buffer))
                   "the line says it was refused"))))

; UC-98: Have a model write an Extension of one file, Extensions 2a and 2b
; UI-134: The reply once an Extension is loaded, or not, case 4
(deftest views-ask-nothing-about-an-extension-that-cannot-be-tried-or-does-not-load ()
  (let ((missing "cannot try an Extension: bubblewrap (bwrap) is not installed"))
    (pcase-dolist (`(,error ,said)
                   `(("Symbol's value as variable is void: x" nil)
                     (,missing
                      ("Cannot try an Extension: bubblewrap (bwrap) is not installed."))))
      (let ((told nil))
        (emacs-as-harness-test--call-with-home
         (lambda (_)
           (cl-letf (((symbol-function 'emacs-as-harness--try-extension)
                      (lambda (_ _ give)
                        (if (equal error missing)
                            (error "%s" error)
                          (run-at-time 0 nil give error))
                        #'ignore))
                     ((symbol-function 'emacs-as-harness--say)
                      (lambda (words)
                        (when (string-prefix-p "Cannot" words)
                          (push words told)))))
             (views-test--call
              (lambda (buffer request _)
                (let ((first (funcall request)))
                  (views-test--answer
                   first nil
                   (concat "[" (views-test--load-call "call_1" "eah-views-test-no"
                                                      ";; -*- lexical-binding: t -*-\n(provide 'eah-views-test-no)")
                           "]"))
                  ; A test waits for an asynchronous answer
                  (doubles-run-until (lambda () (not (eq (funcall request) first)))
                                     "the request that follows" 5))
                ; UC-98: Have a model write an Extension of one file, Extensions 2a and 2b
                (assert-equal
                 (list (format "{\"type\":\"error\",\"operation\":\"load_extension\",\"message\":\"%s\"}"
                               error)
                       nil nil)
                 (list (car (last (views-test--sent (lambda () (funcall request)))))
                       (views-test--asks)
                       (views-test--question-lines buffer))
                 "the model gets the error, and the user is asked nothing")
                ; UI-134: The reply once an Extension is loaded, or not, case 4
                (assert-equal said told "the user reads why none can be tried"))))))))))

; UC-110: Get the model's answer in a Conversation, Extension 1b
(deftest views-drop-the-try-of-a-conversation-that-is-stopped ()
  (let ((give nil)
        (dropped 0))
    (emacs-as-harness-test--call-with-home
     (lambda (_)
       (cl-letf (((symbol-function 'emacs-as-harness--try-extension)
                  (lambda (_ _ given)
                    (setq give given)
                    (lambda () (cl-incf dropped)))))
         (views-test--call
          (lambda (buffer request _)
            (views-test--answer
             (funcall request) nil
             (concat "[" (views-test--load-call "call_1" "eah-views-test-no"
                                                ";; -*- lexical-binding: t -*-\n(provide 'eah-views-test-no)")
                     "]"))
            ; A test waits for an asynchronous answer
            (doubles-run-until (lambda () give) "the try" 5)
            (emacs-as-harness-stop-conversation
             (caar emacs-as-harness--conversations))
            (funcall give '(:changed nil :defined nil))
            ; UC-110: Get the model's answer in a Conversation, Extension 1b
            (assert-equal (list 1 nil nil)
                          (list dropped
                                (views-test--asks)
                                (views-test--question-lines buffer))
                          "the try is dropped, and its outcome asks nothing"))))))))

; BR-28: An Approval covers one exact change, Example 3
(deftest views-ask-again-where-another-conversation-loaded-that-name ()
  (let ((second ";; -*- lexical-binding: t -*-\n(defun eah-views-test-two () 2)\n(provide 'eah-views-test-both)\n"))
    (unwind-protect
        (views-test--call-loading
         '(:changed nil :defined nil)
         (lambda (buffer request _)
           (views-test--ask (funcall request)
                            (views-test--load-call
                             "call_1" "eah-views-test-both"
                             ";; -*- lexical-binding: t -*-\n(defun eah-views-test-one () 1)\n(provide 'eah-views-test-both)\n"))
           (call-interactively 'emacs-as-harness-start-conversation)
           (let ((other (window-buffer (selected-window))))
             (views-test--ask (funcall request)
                              (views-test--load-call "call_2" "eah-views-test-both" second))
             (let ((id (buffer-local-value 'emacs-as-harness-view-session-id other)))
               (views-test--to-load-question buffer)
               (views-test--press "C-c C-c")
               (views-test--to-load-question other)
               (views-test--press "C-c C-c")
               ; BR-28: An Approval covers one exact change, Example 3
               (assert-equal '(t nil t)
                             (list (fboundp 'eah-views-test-one)
                                   (fboundp 'eah-views-test-two)
                                   (and (plist-get (emacs-as-harness-conversation id) :asks) t))
                             "the first is loaded, and the second is asked about still")
               (views-test--to-load-question other)
               (views-test--press "C-c C-c")
               (assert-equal (list t second)
                             (list (fboundp 'eah-views-test-two)
                                   (decode-coding-string
                                    (emacs-as-harness-test--bytes
                                     (emacs-as-harness-test--kept "eah-views-test-both"))
                                    'utf-8))
                             "pressed again it loads the second text")))))
      (emacs-as-harness-test--unload "eah-views-test-both"
                                     'eah-views-test-one 'eah-views-test-two))))

; UI-149: The question before an Extension of one file is loaded, its words
; UI-152: The question before the running Emacs is changed, "is drawn as its text is" and "it shows the next part, scrolling to the start"
(deftest views-show-a-long-extension-whole-with-its-escapes-and-marks ()
  (let ((text (concat ";; -*- lexical-binding: t -*-\n"
                      ";; a\r\n;; b\u200bc \\\r\n;; (f \"אָב\" \"١\" 1)\n"
                      (mapconcat (lambda (n) (format ";; line %d" n))
                                 (number-sequence 4 499) "\n")
                      "\n(provide 'eah-views-test-long)")))
    (unwind-protect
        (views-test--call-loading
         '(:changed nil :defined nil)
         (lambda (buffer request _)
           (views-test--ask (funcall request)
                            (views-test--load-call "call_1" "eah-views-test-long" text))
           (let ((lines (views-test--question-lines buffer)))
             ; UI-149: The question before an Extension of one file is loaded, its words
             (assert-equal
              (list "Load eah-views-test-long into this Emacs?"
                    "It can do anything Emacs can. It has 501 lines."
                    ";; -*- lexical-binding: t -*-"
                    ";; a\\N{U+000D}"
                    ";; b\\N{U+200B}c \\\\N{U+000D}"
                    ";; (f \"\u200eא\u200e\\N{U+05B8}\u200eב\u200e\" \"\u200e١\u200e\" 1)"
                    "(provide 'eah-views-test-long)"
                    "C-c C-c go to the question, C-c C-k refuse"
                    504)
              (append (seq-take lines 6) (last lines 2) (list (length lines)))
              "the text is whole, with its escapes, marks, and number of lines"))
           (views-test--to-load-question buffer 'last)
           (recenter -1)
           (views-test--press "C-c C-c")
           ; UI-152: The question before the running Emacs is changed, "it shows the next part, scrolling to the start"
           (assert-equal (list nil t)
                         (list (featurep 'eah-views-test-long)
                               (looking-at-p "Load "))
                         "the first press goes to the question's start")
           (let ((presses 0))
             (while (and (< presses 300) (not (featurep 'eah-views-test-long)))
               (views-test--press "C-c C-c")
               (cl-incf presses)))
           (assert-equal (list t (encode-coding-string text 'utf-8-unix))
                         (list (featurep 'eah-views-test-long)
                               (emacs-as-harness-test--bytes
                                (emacs-as-harness-test--kept "eah-views-test-long")))
                         "the file has the text's own bytes")))
      (emacs-as-harness-test--unload "eah-views-test-long"))))

; BR-66: The user is told what an Extension redefines, Rule and Example 2
; UI-149: The question before an Extension of one file is loaded, cases 2 and 3
(deftest views-name-what-an-extension-redefines-as-it-is-when-read ()
  (unwind-protect
      (progn
        (fset 'eah-views-test-there #'ignore)
        (views-test--call-loading
         '(:changed ("eah-views-test-there") :defined ("eah-views-test-later"))
         (lambda (buffer request _)
           (views-test--ask
            (funcall request)
            (views-test--load-call "call_1" "eah-views-test-one-line"
                                   ";; -*- lexical-binding: t -*-\n(provide 'eah-views-test-one-line)"))
           ; UI-149: The question before an Extension of one file is loaded, cases 2 and 3
           (assert-equal
            '("Load eah-views-test-one-line into this Emacs?"
              "It can do anything Emacs can. It has 2 lines. It redefines: eah-views-test-there."
              ";; -*- lexical-binding: t -*-"
              "(provide 'eah-views-test-one-line)"
              "C-c C-c go to the question, C-c C-k refuse")
            (views-test--question-lines buffer)
            "it has one line, and names the function")
           (fset 'eah-views-test-later #'ignore)
           (views-test--to-load-question buffer)
           (views-test--press "C-c C-c")
           ; BR-66: The user is told what an Extension redefines, Rule
           (assert-equal
            "It can do anything Emacs can. It has 2 lines. It redefines: eah-views-test-later, eah-views-test-there."
            (nth 1 (views-test--question-lines buffer))
            "a function defined meanwhile is named once the change is read again")
           (assert-equal nil (featurep 'eah-views-test-one-line) "nothing is loaded"))))
    (fmakunbound 'eah-views-test-there)
    (fmakunbound 'eah-views-test-later)))

; UC-109: Resume a conversation, Main success scenario step 2
(deftest views-resume-a-conversation-that-approved-an-extension ()
  (unwind-protect
      (views-test--call-loading
       '(:changed nil :defined nil)
       (lambda (buffer request conversation)
         (let ((session-id (emacs-as-harness--conversation-session-id conversation))
               (first (funcall request)))
           (views-test--ask (funcall request)
                            (views-test--load-call
                             "call_1" "eah-views-test-kept"
                             ";; -*- lexical-binding: t -*-\n(provide 'eah-views-test-kept)\n"))
           (views-test--to-load-question buffer)
           (views-test--press "C-c C-c")
           ; A test waits for an asynchronous answer
           (doubles-run-until (lambda () (not (eq (funcall request) first)))
                              "the request that follows" 5)
           (views-test--answer (funcall request) "Done")
           (views-test--end-emacs)
           (views-test--resume)
           ; UC-109: Resume a conversation, Main success scenario step 2
           (assert-equal
            (list session-id
                  '("waiting" "You" "Inspect this project"
                    "load_extension eah-views-test-kept" "Assistant" "Done" "Message" "")
                  t)
            (views-test--shows)
            "it is resumed with the line of the request"))))
    (emacs-as-harness-test--unload "eah-views-test-kept")))

(defun views-test--wait-for-request (request before)
  "Wait until REQUEST gives another request than BEFORE."
  ; A test waits for an asynchronous answer
  (doubles-run-until (lambda () (not (eq (funcall request) before))) "another request" 5))

; UC-98: Have a model write an Extension of one file, Main success scenario steps 3 and 4
; UI-149: The question before an Extension of one file is loaded, case 1
; IO-141: Canonical transcript Approval encoding, Each field: before and after
; UI-134: The reply once an Extension is loaded, or not, cases 1 and 14
(deftest views-ask-with-what-a-new-version-changes ()
  (let* ((first ";;; insert-date.el --- Insert today's date -*- lexical-binding: t -*-
\(defun insert-date ()
  \"Insert today's date.\"
  (interactive)
  (insert (format-time-string \"%Y-%m-%d\")))
\(provide 'insert-date)\n")
         (second (string-replace "%Y-%m-%d" "%d.%m.%Y" first)))
    (unwind-protect
        (views-test--call-loading
         '(:changed nil :defined ("insert-date"))
         (lambda (buffer request conversation)
           (let ((sent (funcall request)))
             (views-test--ask sent (views-test--load-call "call_1" "insert-date" first))
             (views-test--to-load-question buffer)
             (views-test--press "C-c C-c")
             (views-test--wait-for-request request sent))
           (views-test--ask (funcall request)
                            (views-test--load-call "call_2" "insert-date" second))
           ; UI-149: The question before an Extension of one file is loaded, case 1
           (assert-equal
            '("Load insert-date into this Emacs?"
              "It can do anything Emacs can. It has 6 lines."
              "@@ -2,5 +2,5 @@"
              " (defun insert-date ()"
              "   \"Insert today's date.\""
              "   (interactive)"
              "-  (insert (format-time-string \"%Y-%m-%d\")))"
              "+  (insert (format-time-string \"%d.%m.%Y\")))"
              " (provide 'insert-date)"
              "C-c C-c go to the question, C-c C-k refuse")
            (views-test--question-lines buffer)
            "the question is the record's example")
           (views-test--to-load-question buffer)
           ; UI-152: The question before the running Emacs is changed, "or, once that has been in sight, on by a window"
           (views-test--press "C-c C-c")
           (let ((told nil))
             (cl-letf (((symbol-function 'emacs-as-harness--say)
                        (lambda (words) (push words told))))
               (views-test--press "C-c C-c"))
             ; UI-134: The reply once an Extension is loaded, or not, cases 1 and 14
             (assert-equal
              '("insert-date is loaded. Some of the version before may last until Emacs is started again. To load it whenever Emacs starts, put (emacs-as-harness-load-extensions) in your init file.")
              told
              "the user is told that some of the version before may last"))
           ; UC-98: Have a model write an Extension of one file, Main success scenario step 4
           (assert-equal
            (list (format-time-string "%d.%m.%Y") second "on\ninsert-date\n")
            (list (with-temp-buffer (funcall 'insert-date) (buffer-string))
                  (emacs-as-harness-test--bytes (emacs-as-harness-test--kept "insert-date"))
                  (emacs-as-harness-test--bytes
                   (expand-file-name (emacs-as-harness--extensions-list))))
            "the command gives the new form, its file the new text, the list the name once")
           ; IO-141: Canonical transcript Approval encoding, Each field: before and after
           (assert-equal
            (list (concat ":before: " (emacs-as-harness--escape-content first))
                  (concat ":after: " (emacs-as-harness--escape-content second)))
            (seq-filter (lambda (line) (string-match-p "\\`:\\(before\\|after\\):" line))
                        (split-string
                         (car (last (split-string (views-test--approval conversation)
                                                  ":PROPERTIES:" t)))
                         "\n"))
            "the Approval has both texts")))
      (emacs-as-harness-test--unload "insert-date" 'insert-date))))

; UI-149: The question before an Extension of one file is loaded, case 1
(deftest views-show-what-a-new-version-changes-and-hide-no-line ()
  (let* ((kept (concat ";; -*- lexical-binding: t -*-\n"
                       ";; $Id: one $\n;; a\u200bb\n\n;; d\n;; e\n"
                       "(provide 'eah-views-test-diff)\n"))
         (next (string-replace "one" "two" kept))
         (shown '(";; a\\N{U+200B}b" "" ";; d" ";; e" "(provide 'eah-views-test-diff)")))
    (pcase-dolist
        (`(,case ,new ,git ,configured ,expected ,inherited)
         `(("the same text again" ,kept nil nil
            ,(append '(";; -*- lexical-binding: t -*-" ";; $Id: one $") shown '("C-c C-c go to the question, C-c C-k refuse")))
           ("Git not found" ,next "eah-views-test-no-git" nil
            ,(append '(";; -*- lexical-binding: t -*-" ";; $Id: two $") shown '("C-c C-c go to the question, C-c C-k refuse")))
           ("a zero-width space put in" ,(string-replace ";; e\n" ";; e\u200bf\n" kept) nil nil
            ("@@ -3,5 +3,5 @@" " ;; a\\N{U+200B}b" " " " ;; d" "-;; e" "+;; e\\N{U+200B}f"
             " (provide 'eah-views-test-diff)" "C-c C-c go to the question, C-c C-k refuse"))
           ("Emacs has a GIT_DIR whose attributes collapse $Id$" ,next nil nil
            ("@@ -1,5 +1,5 @@" " ;; -*- lexical-binding: t -*-" "-;; $Id: one $" "+;; $Id: two $" " ;; a\\N{U+200B}b" " " " ;; d" "C-c C-c go to the question, C-c C-k refuse")
            git-dir)
         ("Emacs has a GIT_DIFF_OPTS" ,next nil nil
            ("@@ -1,5 +1,5 @@" " ;; -*- lexical-binding: t -*-" "-;; $Id: one $" "+;; $Id: two $" " ;; a\\N{U+200B}b" " " " ;; d" "C-c C-c go to the question, C-c C-k refuse")
            git-opts)
         ("a Git configuration of the user's" ,next nil t
            ("@@ -1,5 +1,5 @@" " ;; -*- lexical-binding: t -*-" "-;; $Id: one $" "+;; $Id: two $" " ;; a\\N{U+200B}b" " " " ;; d" "C-c C-c go to the question, C-c C-k refuse"))))
      (views-test--call-loading
       '(:changed nil :defined nil)
       (lambda (buffer request _)
         (let ((vc-git-program (or git vc-git-program))
               (process-environment (cons (concat "XDG_CONFIG_HOME=" (expand-file-name "~/.config"))
                                          process-environment)))
           (when configured
             (write-region (concat "[diff]\n\tcontext = 0\n\tnoprefix = true\n"
                                   "\texternal = false\n\tsuppressBlankEmpty = true\n"
                                   "[color]\n\tui = always\n\tdiff = always\n")
                           nil (expand-file-name "~/.gitconfig") nil 'silent)
             ; Loading, reloading, and reviewing a file of Emacs Lisp, A user's Git attributes change a diff of two files
             (make-directory (expand-file-name "~/.config/git") t)
             (write-region "* ident\n" nil (expand-file-name "~/.config/git/attributes")
                           nil 'silent))
           ; UI-149: The question before an Extension of one file is loaded, case 1
           ; Loading, reloading, and reviewing a file of Emacs Lisp, A user's Git attributes change a diff of two files
           (pcase inherited
             ('git-dir
              (let ((repository (expand-file-name "~/repository")))
                (let ((default-directory temporary-file-directory))
                  (call-process "git" nil nil nil "init" "-q" repository))
                (write-region "* ident\n" nil
                              (expand-file-name ".git/info/attributes" repository) nil 'silent)
                (setenv "GIT_DIR" (expand-file-name ".git" repository))))
             ('git-opts (setenv "GIT_DIFF_OPTS" "-u0")))
           (emacs-as-harness-test--keep "eah-views-test-diff" kept)
           (views-test--ask (funcall request)
                            (views-test--load-call "call_1" "eah-views-test-diff" new))
           ; UI-149: The question before an Extension of one file is loaded, case 1
           (assert-equal expected
                         (nthcdr 2 (views-test--question-lines buffer))
                         (concat "what is shown for " case))))))))

(defun views-test--buffer-call (id buffer)
  "The JSON of a Tool call ID that sets `fill-column' to 80 in BUFFER."
  (json-serialize
   `((id . ,id) (type . "function")
     (function . ((name . "set_variable")
                  (arguments . ,(decode-coding-string
                                 (json-serialize `((target . "fill-column") (value . "80")
                                                   (buffer . ,(buffer-name buffer))))
                                 'utf-8)))))))

(defun views-test--own-column (buffer)
  "The value of `fill-column' that is BUFFER's own, or nil."
  (and (buffer-live-p buffer)
       (local-variable-p 'fill-column buffer)
       (buffer-local-value 'fill-column buffer)))

(defun views-test--approve (buffer)
  "Approve the question in BUFFER by the keys, once it stands."
  ; A test waits for an asynchronous answer
  (doubles-run-until #'views-test--asks "the question" 5)
  (views-test--to-question buffer)
  (views-test--press "C-c C-c"))

(defun views-test--undo-at (buffer text)
  "Type C-c C-u on the line of BUFFER that has TEXT, and return what is said."
  (select-window (get-buffer-window buffer))
  (set-buffer buffer)
  (goto-char (point-min))
  (search-forward text)
  (views-test--said "C-c C-u"))

; UC-64: Let a model change the running Emacs, Main success scenario and Extension 3b
; UI-152: The question before the running Emacs is changed, first example
; UI-173: The view of one Conversation, case 3
; IO-108: Arguments and results of the Tools that change Emacs, Each field: buffer and content
(deftest views-set-an-option-in-one-buffer-and-undo-it ()
  (views-test--call-asking
   (lambda (view request _)
     (let ((without (get-buffer-create "notes.org"))
           (with (get-buffer-create "draft.org")))
       (with-current-buffer with (setq-local fill-column 66))
       (cl-flet ((state ()
                   (list (views-test--own-column without) (views-test--own-column with)
                         (default-value 'fill-column) (get 'fill-column 'customized-value))))
         (views-test--ask (funcall request) (views-test--buffer-call "call_1" without)
                          (views-test--buffer-call "call_2" with))
         ; UI-152: The question before the running Emacs is changed, first example
         (assert-equal '("Change this Emacs?" "fill-column in notes.org: 70 → 80"
                         "C-c C-c go to the question, C-c C-k refuse")
                       (seq-take (nthcdr 4 (views-test--lines view)) 3)
                       "the question names the Buffer and the value it shows")
         (views-test--approve view)
         ; UC-64: Let a model change the running Emacs, Main success scenario step 3
         (assert-equal '(80 66 70 nil) (state) "only that Buffer has the new value")
         (views-test--approve view)
         (assert-equal '(80 80 70 nil) (state) "and then the other")
         ; UI-173: The view of one Conversation, case 3
         (assert-equal '("set_variable fill-column in notes.org: 70 → 80"
                         "set_variable fill-column in draft.org: 66 → 80")
                       (seq-take (nthcdr 3 (views-test--lines view)) 2)
                       "each line has its Buffer's name")
         ; UI-84: The reply once a change is undone, or not, its words
         (assert-equal '("Undone: fill-column is 70 again.")
                       (views-test--undo-at view "70 → 80"))
         (assert-equal '("Undone: fill-column is 66 again.")
                       (views-test--undo-at view "66 → 80"))
         ; BR-30: Undoing a change keeps what was changed after it, Rule
         (assert-equal '(nil 66 70 nil) (state)
                       "each is as it was, also in having a value of its own or none"))))))

; BR-30: Undoing a change keeps what was changed after it, Rule and Examples 1 and 2
; IO-153: What an Extension can do with a Conversation, Each field: no-change
; UI-84: The reply once a change is undone, or not, its words and cases 1, 2, and 4
(deftest views-undo-a-change-in-a-buffer-after-what-happened-there ()
  (let ((in-use "Not undone: fill-column: fill-column is in use by a running command"))
    (pcase-dolist
        (`(,what ,own ,happen ,said ,left)
         `((set 66 ,(lambda (buffer undo)
                      (with-current-buffer buffer (setq-local fill-column 100))
                      (funcall undo))
                "Not undone: fill-column is now 100." 100)
           (mode 66 ,(lambda (buffer undo)
                       (set-default 'fill-column 80)
                       (with-current-buffer buffer (text-mode))
                       (funcall undo))
                 "Not undone: fill-column is now 80." nil)
           (renamed 66 ,(lambda (buffer undo)
                          (with-current-buffer buffer (rename-buffer "eah-renamed"))
                          (funcall undo))
                    "Undone: fill-column is 66 again." 66)
           (default-set nil ,(lambda (_ undo)
                               (set-default 'fill-column 72)
                               (funcall undo))
                        "Undone: fill-column is 72 again." nil)
           (killed 66 ,(lambda (buffer undo)
                         (kill-buffer buffer)
                         (funcall undo))
                   "No change here." nil)
           (other-let 66 ,(lambda (buffer undo)
                            (with-current-buffer buffer
                              (let ((fill-column 99)) (funcall undo))))
                      ,in-use 80)
           (same-let nil ,(lambda (buffer undo)
                            (with-current-buffer buffer
                              (let ((fill-column 80)) (funcall undo))))
                     ,in-use 80)))
      (unwind-protect
          (views-test--call-asking
           (lambda (view request _)
             (let ((buffer (get-buffer-create "notes.org")))
               (when own
                 (with-current-buffer buffer (setq-local fill-column own)))
               (views-test--ask (funcall request) (views-test--buffer-call "call_1" buffer))
               (views-test--approve view)
               (let ((heard nil))
                 (funcall happen buffer
                          (lambda () (setq heard (views-test--undo-at view "→ 80"))))
                 ; UI-84: The reply once a change is undone, or not, its words
                 (assert-equal (list said) heard (format "%s" what)))
               ; BR-30: Undoing a change keeps what was changed after it, Rule
               (assert-equal left (views-test--own-column buffer) (format "%s" what))
               (when (eq what 'killed)
                 ; IO-153: What an Extension can do with a Conversation, Each field: no-change
                 (assert-equal 'no-change
                               (emacs-as-harness-undo (caar emacs-as-harness--conversations)
                                                      "call_1")
                               "a killed Buffer has nothing to undo")))))
        (set-default 'fill-column 70)))))

(defun views-test--question-place (buffer words)
  "Where the line of BUFFER that begins with WORDS begins."
  (with-current-buffer buffer
    (save-excursion
      (goto-char (point-min))
      (and (re-search-forward (concat "^" (regexp-quote words)) nil t)
           (match-beginning 0)))))

(defun views-test--stands (window)
  "Where WINDOW begins and has its point."
  (list (window-start window) (window-point window)))

; UI-152: The question before the running Emacs is changed, "As it is asked, point stays where it is"
(deftest views-stay-where-the-field-holds-text-as-a-question-is-asked ()
  (dolist (text '("I am writing" "\n"))
    (views-test--call-asking
     (lambda (buffer request _)
       (with-current-buffer buffer
         (goto-char (point-max))
         (insert text))
       (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
       ; UI-152: The question before the running Emacs is changed, "As it is asked, point stays where it is"
       (assert-equal (with-current-buffer buffer (point-max))
                     (window-point (selected-window))
                     "point stays at the field's end")))))

; UI-152: The question before the running Emacs is changed, "A keyboard macro neither approves nor refuses: only the user does, by pressing the keys"
; BR-28: An Approval covers one exact change, Rule
(deftest views-approve-with-no-key-pressed-as-the-question-comes ()
  (dolist (pressing '(pending prefix))
    (views-test--call-asking
     (lambda (buffer request _)
       (progn
         (cl-letf (((symbol-function 'input-pending-p)
                    (lambda (&rest _) (eq pressing 'pending)))
                   ((symbol-function 'this-command-keys-vector)
                    (lambda () (if (eq pressing 'prefix) [3] []))))
           (views-test--ask (funcall request) (views-test--set-call "call_1" "80")))
         (assert-equal (with-current-buffer buffer (point-max))
                       (window-point (selected-window))
                       "point stays in the field")
         ; UI-152: The question before the running Emacs is changed, "Point is not on the question: it goes to the first line of the question, and does nothing else"
         (assert-equal nil
                       (let ((said nil))
                         (cl-letf (((symbol-function 'message)
                                    (lambda (format &rest arguments)
                                      (push (apply #'format format arguments) said))))
                           (views-test--press "C-c C-c"))
                         said)
                       (format "C-c C-c approves nothing, with %s input" pressing))
         (assert-equal (views-test--question-place buffer "Change this Emacs?")
                       (window-point (selected-window))
                       "point goes to the question")
         (assert-equal 70 eah-views-test-asked "nothing is changed"))))))

; UI-149: The question before an Extension of one file is loaded, "While the Extension is tried, '[status]' in the view is 'trying [Extension]'"
(deftest views-show-that-an-extension-is-tried ()
  (let ((give nil))
    (views-test--call-loading
     '(:changed nil :defined nil)
     (lambda (buffer request conversation)
       (cl-letf (((symbol-function 'emacs-as-harness--try-load)
                  (lambda (_ given) (setq give given) #'ignore)))
         (let ((status (lambda () (car (views-test--lines (window-buffer)))))
               (seen nil))
           (views-test--answer
            (funcall request) nil
            (concat "[" (views-test--load-call "call_1" "eah-views-test-first"
                                               ";; -*- lexical-binding: t -*-\n(provide 'eah-views-test-first)")
                    "," (views-test--load-call "call_2" "eah-views-test-second"
                                               ";; -*- lexical-binding: t -*-\n(provide 'eah-views-test-second)")
                    "]"))
           (views-test--wait-for (lambda () give) "the try")
           (push (funcall status) seen)
           (kill-buffer buffer)
           (emacs-as-harness-views-open
            (emacs-as-harness--conversation-session-id conversation))
           (push (funcall status) seen)
           (let ((first give))
             (setq give nil)
             (funcall first '(:changed nil :defined nil)))
           (views-test--wait-for #'views-test--asks "the question")
           (push (funcall status) seen)
           (views-test--press "C-c C-k")
           (views-test--wait-for (lambda () give) "the try")
           (push (funcall status) seen)
           (emacs-as-harness-stop-conversation (caar emacs-as-harness--conversations))
           (push (funcall status) seen)
           ; UI-149: The question before an Extension of one file is loaded, "While the Extension is tried, '[status]' in the view is 'trying [Extension]'"
           (assert-equal '("trying eah-views-test-first" "trying eah-views-test-first"
                           "asking" "trying eah-views-test-second" "waiting")
                         (nreverse seen)
                         "the status names the Extension while it is tried, and only then")))))))

; UI-149: The question before an Extension of one file is loaded, "', not loaded: [error]' is after the line"
(deftest views-give-the-first-line-of-why-an-extension-was-not-loaded ()
  (views-test--call-loading
   '(:changed nil :defined nil)
   (lambda (buffer request _)
     (cl-letf (((symbol-function 'emacs-as-harness--try-load)
                (lambda (_ give)
                  (run-at-time 0 nil give "no \u200bluck\nand more")
                  #'ignore)))
       (let ((sent (funcall request)))
         (views-test--answer
          sent nil (concat "[" (views-test--load-call "call_1" "eah-views-test-no"
                                                      ";; -*- lexical-binding: t -*-\n(provide 'eah-views-test-no)") "]"))
         (views-test--wait-for-request request sent))
       ; UI-149: The question before an Extension of one file is loaded, "', not loaded: [error]' is after the line"
       (assert-equal '("load_extension eah-views-test-no, not loaded: no \\N{U+200B}luck")
                     (views-test--load-lines buffer)
                     "the line gives the first line of the error")))))

; UI-149: The question before an Extension of one file is loaded, case 1
; UC-98: Have a model write an Extension of one file, Main success scenario step 3
; BR-28: An Approval covers one exact change, Example 3
(deftest views-show-and-check-the-texts-as-they-are ()
  (let* ((kept ";; -*- lexical-binding: t -*-\n(defvar eah-views-test-c \"\\\\N{U+200B}\")\n(provide 'eah-views-test-raw)\n")
         (next (string-replace "\\\\N{U+200B}" "\\\u200b" kept)))
    (unwind-protect
        (views-test--call-loading
         '(:changed nil :defined nil)
         (lambda (buffer request conversation)
           (emacs-as-harness-test--keep "eah-views-test-raw" kept)
           (views-test--ask (funcall request)
                            (views-test--load-call "call_1" "eah-views-test-raw" next))
           ; UI-149: The question before an Extension of one file is loaded, case 1
           (assert-equal
            '("@@ -1,3 +1,3 @@"
              " ;; -*- lexical-binding: t -*-"
              "-(defvar eah-views-test-c \"\\\\N{U+200B}\")"
              "+(defvar eah-views-test-c \"\\\\N{U+200B}\")"
              " (provide 'eah-views-test-raw)")
            (seq-take (nthcdr 2 (views-test--question-lines buffer)) 5)
            "the line where the letters give way to the character is shown")
           (let ((changed (concat kept ";; \u200b\n")))
             (emacs-as-harness-test--keep "eah-views-test-raw" changed)
             (views-test--to-load-question buffer)
             (views-test--press "C-c C-c")
             ; BR-28: An Approval covers one exact change, Example 3
             (assert-equal '(nil t)
                           (list (featurep 'eah-views-test-raw)
                                 (and (views-test--asks) t))
                           "an approved text changed meanwhile is shown again")
             (views-test--to-load-question buffer)
             (views-test--press "C-c C-c")
             ; IO-141: Canonical transcript Approval encoding, Each field: before
             (assert-equal
              (concat ":before: " (emacs-as-harness--escape-content changed))
              (seq-find (lambda (line) (string-prefix-p ":before:" line))
                        (split-string (views-test--approval conversation) "\n"))
              "the transcript has the text itself"))))
      (emacs-as-harness-test--unload "eah-views-test-raw" 'eah-views-test-c))))

; UI-149: The question before an Extension of one file is loaded, case 1
; UC-98: Have a model write an Extension of one file, Main success scenario step 3
(deftest views-show-the-diff-against-the-approved-text-where-the-file-was-merged ()
  (let ((approved ";; -*- lexical-binding: t -*-\n(defvar eah-views-test-m 1)\n(provide 'eah-views-test-merged)\n")
        (merged ";; -*- lexical-binding: t -*-\n(defvar eah-views-test-m 2)\n(provide 'eah-views-test-merged)\n"))
    (unwind-protect
        (views-test--call-loading
         '(:changed nil :defined nil)
         (lambda (buffer request _)
           (emacs-as-harness-test--keep "eah-views-test-merged" approved)
           ; UC-98: Have a model write an Extension of one file, Extension 5b
           (emacs-as-harness-test--put (emacs-as-harness-test--kept "eah-views-test-merged") merged)
           (views-test--ask (funcall request)
                            (views-test--load-call "call_1" "eah-views-test-merged" merged))
           ; UI-149: The question before an Extension of one file is loaded, case 1
           (assert-equal
            '("@@ -1,3 +1,3 @@"
              " ;; -*- lexical-binding: t -*-"
              "-(defvar eah-views-test-m 1)"
              "+(defvar eah-views-test-m 2)"
              " (provide 'eah-views-test-merged)"
              "C-c C-c go to the question, C-c C-k refuse")
            (nthcdr 2 (views-test--question-lines buffer))
            "what differs from the text the user approved is shown")))
      (emacs-as-harness-test--unload "eah-views-test-merged" 'eah-views-test-m))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
; UC-64: Let a model change the running Emacs, Extension 1a
(deftest views-ask-about-no-change-that-changes-nothing ()
  (let ((buffer (generate-new-buffer "eah-views-test-own")))
    (unwind-protect
        ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
        (cl-letf (((get 'eah-views-test-asked 'custom-set) nil))
         (views-test--call-asking
         (lambda (_ request _)
           (with-current-buffer buffer (setq-local fill-column 80))
           (pcase-dolist
               (`(,call ,message)
                `((,(views-test--set-call "call_1" "70")
                   "eah-views-test-asked is already 70")
                  (,(views-test--buffer-call "call_2" buffer) "fill-column is already 80")
                  (,(views-test--bind-call "C-x C-s" "save-buffer")
                   "C-x C-s is already save-buffer")))
             (let ((sent (funcall request)))
               (views-test--answer sent nil (concat "[" call "]"))
               (views-test--wait-for (lambda () (or (views-test--asks)
                                                    (not (eq (funcall request) sent))))
                                     "the question, or the request that follows")
               ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
               (assert-equal (list nil t)
                             (list (views-test--asks)
                                   (and (string-search
                                         (format "\"message\":\"%s\"" message)
                                         (car (last (views-test--sent
                                                     (lambda () (funcall request))))))
                                        t))
                             (concat "nothing is asked, and the model reads " message)))))))
      (kill-buffer buffer))))

; UI-149: The question before an Extension of one file is loaded, "A character of the text that cannot be seen, or that turns the direction of the text, is shown as an escape" and "line breaks, spaces, and tabs are shown as they are"
(deftest views-show-a-character-of-no-width-in-a-text-as-an-escape ()
  (views-test--call-loading
   '(:changed nil :defined nil)
   (lambda (buffer request _)
     (views-test--ask (funcall request)
                      (views-test--load-call
                       "call_1" "eah-views-test-wide"
                       ";; -*- lexical-binding: t -*-\na\u0301b c\u20dd e\u1161 g\u1ab0 \u0489x\n\t❤️ 1️⃣ é"))
     (assert-equal
      '("a\\N{U+0301}b c\\N{U+20DD} e\\N{U+1161} g\\N{U+1AB0} \\N{U+0489}x" "\t❤️ 1️⃣ é")
      (seq-subseq (views-test--question-lines buffer) 3 5)
      "what a terminal draws nothing of is seen"))))

(defun views-test--call-long (function)
  "Call FUNCTION with the view's Buffer as it asks to load 30 lines and more."
  (unwind-protect
      (views-test--call-loading
       '(:changed nil :defined nil)
       (lambda (buffer request _)
         (views-test--ask
          (funcall request)
          (views-test--load-call
           "call_1" "eah-views-test-shown"
           (concat ";; -*- lexical-binding: t -*-\n"
                   (mapconcat (lambda (n) (format ";; line %d" n))
                              (number-sequence 1 30) "\n")
                   "\n(provide 'eah-views-test-shown)")))
         (funcall function buffer)))
    (emacs-as-harness-test--unload "eah-views-test-shown")))

(defun views-test--see-end-only ()
  "Put point on the question's last line, in the window's last line, and note."
  (goto-char (point-min))
  (re-search-forward "^C-c C-c .*, C-c C-k refuse$")
  (beginning-of-line)
  (recenter -1)
  (views-test--note))

(defun views-test--line-of-question (n)
  "Where line N of the question in the current Buffer begins, its first line 0."
  (save-excursion
    (goto-char (point-min))
    (search-forward "Load eah-views-test-shown")
    (forward-line n)
    (point)))

; UI-152: The question before the running Emacs is changed, "both have been in sight"
; UC-64: Let a model change the running Emacs, Main success scenario step 2
(deftest views-count-nothing-of-a-narrowed-view ()
  (views-test--call-long
   (lambda (buffer)
     (views-test--to-load-question buffer)
     (narrow-to-region (views-test--line-of-question 0) (views-test--line-of-question 8))
     (goto-char (views-test--line-of-question 6))
     (views-test--note)
     ; UI-152: The question before the running Emacs is changed, "its start or its end has not been in sight"
     (assert-equal nil emacs-as-harness-views--end-seen "the narrowed part's end is not the question's")
     (views-test--press "C-c C-c")
     ; UI-152: The question before the running Emacs is changed, "it shows the next part, scrolling to the start, or, once that has been in sight, on by a window"
     (assert-equal '(nil nil)
                   (list (featurep 'eah-views-test-shown) (buffer-narrowed-p))
                   "the press widens, and loads nothing"))))

; UI-152: The question before the running Emacs is changed, "Point is not on the question: it goes to the first line of the question"
(deftest views-go-to-the-question-from-a-view-narrowed-to-its-field ()
  (views-test--call-asking
   (lambda (buffer request _)
     (select-window (get-buffer-window buffer))
     (set-buffer buffer)
     (goto-char (point-max))
     (narrow-to-region (emacs-as-harness-views--field) (point-max))
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (views-test--press "C-c C-c")
     ; UI-152: The question before the running Emacs is changed, "Point is not on the question: it goes to the first line of the question"
     (assert-equal (list 70 (views-test--question-place buffer "Change this Emacs?"))
                   (list eah-views-test-asked (point))
                   "the press goes to the question")
     (views-test--press "C-c C-c")
     (assert-equal 80 eah-views-test-asked "and the next approves"))))

; UI-152: The question before the running Emacs is changed, "both have been in sight"
; UC-64: Let a model change the running Emacs, Main success scenario step 2
(deftest views-count-nothing-of-a-window-scrolled-sideways ()
  (views-test--call-long
   (lambda (buffer)
     (views-test--to-load-question buffer)
     (set-window-hscroll (selected-window) 5)
     (views-test--see-end-only)
     ; UI-152: The question before the running Emacs is changed, "its start or its end has not been in sight"
     (assert-equal nil emacs-as-harness-views--end-seen "cut lines are not in sight")
     (let ((start (window-start)))
       (views-test--press "C-c C-c")
       ; UI-152: The question before the running Emacs is changed, "it shows the next part"
       (assert-equal (list nil 0 start "C-c C-c load, C-c C-k refuse")
                     (list (featurep 'eah-views-test-shown) (window-hscroll) (window-start)
                           (views-test--step-line buffer))
                     "the press shows the part whole, and passes over nothing"))
     (views-test--press "C-c C-c")
     (assert-equal t (featurep 'eah-views-test-shown) "then one press loads"))))

; UI-152: The question before the running Emacs is changed, "both have been in sight"
; UC-64: Let a model change the running Emacs, Main success scenario step 2
(deftest views-count-nothing-of-a-question-partly-hidden ()
  (dolist (how '(overlay property))
    (views-test--call-long
     (lambda (buffer)
       (views-test--to-load-question buffer)
       (let ((from (views-test--line-of-question 4))
             (to (views-test--line-of-question 20)))
         (if (eq how 'overlay)
             (overlay-put (make-overlay from to) 'invisible t)
           (with-silent-modifications (put-text-property from to 'invisible t))))
       (views-test--see-end-only)
       ; UI-152: The question before the running Emacs is changed, "its start or its end has not been in sight"
       (assert-equal nil emacs-as-harness-views--end-seen
                     (format "a question with hidden lines is not seen: %s" how))
       (let ((start (window-start)))
         (views-test--press "C-c C-c")
         ; UI-152: The question before the running Emacs is changed, "it shows the next part" and "so that C-c C-c passes over nothing of a long question"
         (assert-equal (list nil nil start)
                       (list (featurep 'eah-views-test-shown)
                             (invisible-p (views-test--line-of-question 10))
                             (window-start))
                       (format "the press shows them, and passes over nothing: %s" how)))
       (views-test--press "C-c C-c")
       (assert-equal t (featurep 'eah-views-test-shown) "then one press loads")))))

; UI-152: The question before the running Emacs is changed, "A keyboard macro neither approves nor refuses: only the user does, by pressing the keys"
; A text that grows, in an ordinary Emacs Buffer, A message given within a keyboard macro is gone when it ends
(deftest views-count-nothing-while-a-keyboard-macro-runs ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (select-window (get-buffer-window buffer))
     (set-buffer buffer)
     (goto-char (views-test--question-place buffer "Change this Emacs?"))
     (recenter 0)
     (use-local-map (copy-keymap (current-local-map)))
     (local-set-key (kbd "<f7>") #'ignore)
     (cl-letf (((symbol-function 'pos-visible-in-window-p) views-test--sight))
       (execute-kbd-macro (kbd "<f7>")))
     ; UI-152: The question before the running Emacs is changed, "its start or its end has not been in sight"
     (assert-equal '(nil nil)
                   (list emacs-as-harness-views--start-seen emacs-as-harness-views--end-seen)
                   "nothing is drawn, so nothing is seen"))))

; UI-152: The question before the running Emacs is changed, "A key pressed before the last step was drawn is no further press"
(deftest views-take-a-key-that-comes-as-emacs-draws-for-no-further-press ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (views-test--to-question buffer)
     (cl-letf (((symbol-function 'redisplay)
                (lambda (&rest _) (setq unread-command-events (list ?x)) t)))
       (views-test--note))
     (setq unread-command-events nil)
     (views-test--press "C-c C-c")
     ; UI-152: The question before the running Emacs is changed, "A key pressed before the last step was drawn is no further press"
     (assert-equal 70 eah-views-test-asked "the press does nothing")
     (views-test--press "C-c C-c")
     (assert-equal 80 eah-views-test-asked "the next does its step"))))

; UI-152: The question before the running Emacs is changed, "Each press of C-c C-c does one step"
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(deftest views-stay-on-the-command-loops-hook-after-an-error-or-a-quit ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (select-window (get-buffer-window buffer))
     (set-buffer buffer)
     (use-local-map (copy-keymap (current-local-map)))
     (local-set-key (kbd "<f7>") #'ignore)
     (dolist (condition '((error "a test's error") (quit)))
       (cl-letf (((symbol-function 'redisplay)
                  (lambda (&rest _) (signal (car condition) (cdr condition))))
                 ((symbol-function 'message) #'ignore))
         (execute-kbd-macro (kbd "<f7>")))
       ; UI-152: The question before the running Emacs is changed, "Each press of C-c C-c does one step"
       (assert-equal t
                     (and (memq 'emacs-as-harness-views--note-drawn
                                (default-value 'post-command-hook))
                          t)
                     (format "it stays on the hook after %s" (car condition)))))))

; UI-152: The question before the running Emacs is changed, "Point is on the question, and both have been in sight, wherever the window is then: it approves"
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(deftest views-approve-by-what-the-command-loops-hook-noted ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (select-window (get-buffer-window buffer))
     (set-buffer buffer)
     (goto-char (point-max))
     (cl-letf (((symbol-function 'pos-visible-in-window-p) views-test--sight)
               ((symbol-function 'this-single-command-keys)
                (lambda () (vconcat (kbd "C-c C-c")))))
       (ert-simulate-command '(emacs-as-harness-views-send))
       (ert-simulate-command '(emacs-as-harness-views-send)))
     ; UI-152: The question before the running Emacs is changed, "Point is on the question, and both have been in sight, wherever the window is then: it approves"
     (assert-equal 80 eah-views-test-asked "the second press approves"))))

; UI-152: The question before the running Emacs is changed, "is drawn as its text is" and "it shows the next part"
; A text that grows, in an ordinary Emacs Buffer, A right-to-left value is drawn in its place with a mark after it
(deftest views-leave-the-marks-of-right-to-left-values-hidden ()
  (views-test--call-asking
   (lambda (buffer request _)
     (put 'eah-views-test-asked 'custom-type '(choice (const "אב") (const "גד")))
     (set-default 'eah-views-test-asked "אב")
     (views-test--ask (funcall request) (views-test--set-call "call_1" "\"גד\""))
     (select-window (get-buffer-window buffer))
     (set-buffer buffer)
     (goto-char (point-max))
     (views-test--press "C-c C-c")
     (goto-char (views-test--question-place buffer "Change this Emacs?"))
     (search-forward "\u200e")
     ; UI-152: The question before the running Emacs is changed, "is drawn as its text is"
     (assert-equal t (and (invisible-p (1- (point))) t) "the mark stays hidden")
     (views-test--press "C-c C-c")
     ; UI-152: The question before the running Emacs is changed, "both have been in sight, wherever the window is then: it approves"
     (assert-equal "גד" (default-value 'eah-views-test-asked)
                   "a mark is nothing hidden of the question"))))

(defun views-test--place-at (position)
  "The text of the line of POSITION, and the column there."
  (save-excursion
    (goto-char position)
    (list (buffer-substring-no-properties (line-beginning-position) (line-end-position))
          (current-column))))

; UI-152: The question before the running Emacs is changed, "As it is asked, point stays where it is, and is not on the question"
(deftest views-leave-each-place-on-its-own-text-as-a-question-comes-above-it ()
  (dolist (name '("describe_key" "Change this Emacs?" "Load eah-views-test-under in" "Message"))
    (dolist (column '(0 3 end))
      (dolist (what '(point other-window later-window mark-begins mark-ends))
        (unwind-protect
            (views-test--call-loading
             '(:changed nil :defined nil)
             (lambda (buffer request _)
               (let ((case (format "%s, column %s, %s" name column what))
                     (transient-mark-mode t)
                     (window (get-buffer-window buffer))
                     (place nil))
                 (select-window window)
                 (set-buffer buffer)
                 (views-test--answer
                  (funcall request) nil
                  (concat "[" (views-test--load-call
                               "call_1" "eah-views-test-under"
                               ";; -*- lexical-binding: t -*-\n(provide 'eah-views-test-under)")
                          "," (pcase name
                                ("describe_key" (views-test--describe-call))
                                ; A request's lines below the question: a place on the line above the field would be on one of them at its old number
                                ("Message" (mapconcat (lambda (_) (views-test--describe-call))
                                                      (number-sequence 1 12) ","))
                                (_ (json-serialize
                                    `((id . "call_2") (type . "function")
                                      (function . ((name . ,name) (arguments . "{}")))))))
                          "]"))
                 ; UI-173: The view of one Conversation, "then a field in which the user writes the next message"
                 (goto-char (views-test--question-place buffer name))
                 (if (eq column 'end) (end-of-line) (forward-char column))
                 (setq place (views-test--place-at (point)))
                 (pcase what
                   ((or 'other-window 'later-window)
                    (setq window (split-window))
                    (set-window-buffer window buffer)
                    (set-window-point window (point))
                    (goto-char (point-max))
                    (when (eq what 'later-window)
                      (set-window-buffer window (get-buffer-create " *views-elsewhere*"))))
                   ('mark-begins (push-mark (point) t t) (goto-char (point-max)))
                   ('mark-ends (push-mark (point-max) t t)))
                 (doubles-run-until #'views-test--asks "the question" 5)
                 (when (eq what 'later-window)
                   (switch-to-prev-buffer window))
                 (let ((now (pcase what
                              ((or 'other-window 'later-window) (window-point window))
                              ('mark-begins (mark t))
                              (_ (point)))))
                   ; UI-152: The question before the running Emacs is changed, "point stays where it is"
                   (assert-equal place (views-test--place-at now)
                                 (concat "it stays on its own text: " case))
                   ; UI-152: The question before the running Emacs is changed, "and is not on the question"
                   (assert-equal nil (views-test--on-question now)
                                 (concat "it is not on the question: " case)))
                 (when (eq what 'other-window)
                   (select-window window))
                 (when (eq what 'later-window)
                   (select-window window))
                 (when (eq what 'mark-begins)
                   (exchange-point-and-mark))
                 (views-test--press "C-l")
                 (views-test--press "C-c C-c")
                 ; UI-152: The question before the running Emacs is changed, "Point is not on the question: it goes to the first line of the question, and does nothing else"
                 (assert-equal nil (featurep 'eah-views-test-under)
                               (concat "one press loads nothing: " case)))))
          (emacs-as-harness-test--unload "eah-views-test-under"))))))

; UI-152: The question before the running Emacs is changed, "As it is asked, point stays where it is, and is not on the question"
(deftest views-leave-point-on-its-line-as-one-question-follows-another ()
  (views-test--call-asking
   (lambda (buffer request _)
     (select-window (get-buffer-window buffer))
     (set-buffer buffer)
     ; A value long enough that the first request's line, once answered, differs much from what it was
     (views-test--ask (funcall request)
                      (views-test--set-call "call_1" (make-string 60 ?8))
                      (views-test--set-call "call_2" "90"))
     ; The second request's line, the last one above the field's label
     (goto-char (point-max))
     (re-search-backward "^set_variable eah-views-test-asked$")
     (forward-char 3)
     (let ((place (views-test--place-at (point)))
           (id (caar emacs-as-harness--conversations))
           (other (split-window)))
       ; A second window, with point on the label of the field
       (set-window-point other (views-test--question-place buffer "Message"))
       ; The view is told of nothing until the next question is there, and so goes from one to the other at once
       (let ((emacs-as-harness-event-functions nil))
         (emacs-as-harness-answer-change id (views-test--asks) t)
         ; A test waits for an asynchronous answer
         (doubles-run-until #'views-test--asks "the next question" 5))
       (emacs-as-harness-views--update (emacs-as-harness-conversation id))
       ; UI-152: The question before the running Emacs is changed, "point stays where it is"
       (assert-equal '("Message" 0) (views-test--place-at (window-point other))
                     "and a place on the field's label stays on it")
       ; UI-152: The question before the running Emacs is changed, "point stays where it is"
       (assert-equal place (views-test--place-at (point)) "it stays on its own line")
       ; UI-152: The question before the running Emacs is changed, "and is not on the question"
       (assert-equal nil (views-test--on-question (point)) "and is not on the question")
       (views-test--press "C-c C-c")
       ; UI-152: The question before the running Emacs is changed, "Point is not on the question: it goes to the first line of the question, and does nothing else"
       (assert-equal (string-to-number (make-string 60 ?8))
                     (default-value 'eah-views-test-asked)
                     "one press approves nothing")))))

(defun views-test--look (position)
  "The face and the kind of bar at POSITION: a list of the face and the face of
the bar's second space, `plain' for a prefix without one, or nil for none.  In
its place: `not-wrapped' where a wrapped line has another prefix, and
`not-the-bar' where the first space is not the name's colour as background."
  (let* ((prefix (get-char-property position 'line-prefix))
         (kind (and prefix (get-text-property 1 'face prefix))))
    (list (get-char-property position 'face)
          (cond
           ((not prefix) nil)
           ((not (equal-including-properties
                  prefix (get-char-property position 'wrap-prefix)))
            'not-wrapped)
           ((not kind) 'plain)
           ; SG-2: Colours of the view of a Conversation, "give each block a bar at its left"
           ((not (equal (get-text-property 0 'face prefix)
                        (list :inherit (intern (format "%s-name" kind))
                              :inverse-video t)))
            'not-the-bar)
           (t kind)))))

(defun views-test--looks (buffer)
  "Of each line of BUFFER before the field: its text, and the looks of its first
character, of a later one, and of the line break after it."
  (with-current-buffer buffer
    (save-excursion
      (goto-char (point-min))
      (let ((lines nil))
        (while (< (point) (1- (views-test--field buffer)))
          (let ((from (point))
                (to (line-end-position)))
            (unless (= from to)
              (push (list (buffer-substring-no-properties from to)
                          (views-test--look from)
                          (views-test--look (1- to))
                          (views-test--look to))
                    lines)))
          (forward-line 1))
        (nreverse (cdr lines))))))

(defun views-test--block (text kind &optional name)
  "What `views-test--looks' tells of the line TEXT in a block of KIND, which is
the line with its name where NAME is non-nil."
  (let* ((face (intern (format "emacs-as-harness-%s" kind)))
         (here (list (if name (list (intern (format "%s-name" face)) face) face) face)))
    ; SG-2: Colours of the view of a Conversation, "a name in one face": the line break is its line's
    (list text here here (if name here (list face face)))))

(defun views-test--shadowed (text)
  "What `views-test--looks' tells of the line TEXT that is in no block."
  (let ((here '(shadow plain)))
    (list text here here here)))

; UI-173: The view of one Conversation, "Each message, the question the Conversation asks, and the field is a block, with the bar and the colours"
; SG-2: Colours of the view of a Conversation, the blocks and "the line of a Tool request"
(deftest views-show-each-message-and-the-question-as-a-block ()
  (views-test--call-asking
   (lambda (buffer request _)
     (funcall (nth 1 (funcall request)) "Let me look."
              (json-parse-string (concat "[" (views-test--describe-call) "]"))
              nil "mused")
     (doubles-advance 0.1)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (views-test--to-question buffer)
     (views-test--press "C-c C-c")
     (views-test--ask (funcall request) (views-test--set-call "call_2" "90"))
     (with-current-buffer buffer
       (goto-char (point-max))
       (insert "my draft"))
     ; SG-2: Colours of the view of a Conversation, "a question with the background of the assistant's message"
     (assert-equal '(("#fff3e0" "#3a2a14") ("#f5f1fa" "#2a2236"))
                   (mapcar (lambda (face)
                             (mapcar (lambda (clause)
                                       (plist-get (cdr clause) :background))
                                     (get face 'face-defface-spec)))
                           '(emacs-as-harness-question
                             emacs-as-harness-assistant))
                   "a question has a background of its own")
     ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
     (with-current-buffer buffer
       (let ((line (make-overlay 1 2)))
         (overlay-put line 'priority -50)
         (overlay-put line 'face 'highlight)
         (assert-equal 'highlight (get-char-property 1 'face)
                       "a block gives way to what marks the line, as hl-line does")
         (delete-overlay line)))
     ; UI-173: The view of one Conversation, case 10
     (with-current-buffer buffer
       (save-excursion
         (goto-char (point-min))
         (search-forward "▸ Thinking")
         (emacs-as-harness-views-open-or-close)))
     (let* ((asked (list (views-test--block "You" 'user t)
                         (views-test--block "Inspect this project" 'user)
                         ; SG-2: Colours of the view of a Conversation, the model's thinking
                         (views-test--shadowed "▾ Thinking")
                         (views-test--shadowed "mused")
                         (views-test--block "Assistant" 'assistant t)
                         (views-test--block "Let me look." 'assistant)
                         (views-test--shadowed "describe_key C-c c")))
            (change (views-test--shadowed
                     (nth 7 (mapcar #'car (views-test--looks buffer))))))
       ; SG-2: Colours of the view of a Conversation, the blocks and "the line of a Tool request"
       (assert-equal
        (append asked
                (list change
                      (views-test--shadowed "set_variable eah-views-test-asked")
                      (views-test--block "Change this Emacs?" 'question t)
                      (views-test--block "eah-views-test-asked in every Buffer without its own value: 80 → 90" 'question)
                      (views-test--block "C-c C-c go to the question, C-c C-k refuse" 'question)))
        (views-test--looks buffer)
        "each message and the question is a block; the other lines are shadowed")
       (emacs-as-harness-answer-change (caar emacs-as-harness--conversations)
                                       (views-test--asks) nil)
       (views-test--answer (funcall request) "Done.")
       ; SG-2: Colours of the view of a Conversation, the blocks
       (assert-equal
        ; UI-173: The view of one Conversation, case 8, "where only one could, it stays as it is"
        (append asked
                (list change)
                (list (views-test--shadowed
                       (nth 8 (mapcar #'car (views-test--looks buffer))))
                      (views-test--block "Assistant" 'assistant t)
                      (views-test--block "Done." 'assistant)))
        (views-test--looks buffer)
        "what was kept keeps its looks as more follows")
       (emacs-as-harness-send-message (caar emacs-as-harness--conversations) "Again")
       (views-test--ask (funcall request) (views-test--set-call "call_3" "100"))
       (emacs-as-harness-stop-conversation (caar emacs-as-harness--conversations))
       ; SG-2: Colours of the view of a Conversation, the blocks: with the question gone, the line that was above it keeps its looks
       (assert-equal (views-test--shadowed "set_variable eah-views-test-asked")
                     (car (last (views-test--looks buffer)))
                     "nothing of the question's looks is left")
       ; SG-2: Colours of the view of a Conversation, "the line that says a message was cut off"
       (let ((conversation (cdar emacs-as-harness--conversations)))
         (emacs-as-harness--add conversation
                                (copy-tree '((role . "assistant") (content . "part")
                                             (cut_off . t))))
         (emacs-as-harness-views--follow
          (list :session-id (caar emacs-as-harness--conversations) :type 'message)))
       (assert-equal (views-test--shadowed "Cut off here.")
                     (car (last (views-test--looks buffer)))
                     "the line of a message cut off is shadowed")))))

; UI-173: The view of one Conversation, "and the field is a block"
; SG-2: Colours of the view of a Conversation, the field
(deftest views-show-the-field-as-a-block ()
  (views-test--call
   (lambda (buffer request _)
     (with-current-buffer buffer
       (let ((block '(emacs-as-harness-field emacs-as-harness-field))
             (field (views-test--field buffer)))
         (goto-char (point-max))
         ; UI-173: The view of one Conversation, "and the field is a block"
         (assert-equal 'emacs-as-harness-field (get-text-property 1 'face line-prefix)
                       "the empty field has a bar")
         ; SG-2: Colours of the view of a Conversation, "a name in one face"
         (assert-equal 'emacs-as-harness-field-name
                       (get-char-property (1- (- field (length "essage\n"))) 'face)
                       "the word over the field has the face of its name")
         (insert "a")
         (insert "\nb")
         ; SG-2: Colours of the view of a Conversation, the field
         (assert-equal (list block block block)
                       (mapcar #'views-test--look
                               (list field (+ field 1) (+ field 2)))
                       "what is typed has the field's looks")
         (assert-equal nil (text-properties-at field)
                       "and no property of its own"))))))

; UI-173: The view of one Conversation, "over the field" and case 7
(deftest views-say-what-is-to-be-done-over-the-field ()
  (views-test--call-asking
   (lambda (buffer request _)
     (let ((words
            (lambda ()
              (with-current-buffer buffer
                (save-excursion
                  (goto-char (point-min))
                  (re-search-forward "^Message")
                  (seq-some (lambda (overlay)
                              (and-let* ((string (overlay-get overlay 'after-string)))
                                (substring-no-properties string)))
                            (overlays-at (match-beginning 0))))))))
       (with-current-buffer buffer
         (goto-char (point-max))
         (buffer-enable-undo)
         (insert "my draft"))
       ; UI-173: The view of one Conversation, "over the field"
       (assert-equal "   C-c C-c send · RET new line" (funcall words) "while running")
       (let ((undo (buffer-local-value 'buffer-undo-list buffer))
             (place (with-current-buffer buffer (point))))
         (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
         ; UI-173: The view of one Conversation, case 7
         (assert-equal (list "   answer the question first" "my draft" nil t)
                       (list (funcall words)
                             (views-test--field-text buffer)
                             (with-current-buffer buffer
                               (save-excursion
                                 (goto-char (point-min))
                                 (re-search-forward "answer the question first" nil t)))
                             (with-current-buffer buffer
                               ; Writing tests here, A test that fails now and then
                               (and (equal (remq nil undo) (remq nil buffer-undo-list))
                                    (= (- (point) (views-test--field buffer))
                                       (length "my draft")))))
                         "while asking, with the draft, point, and undo as they were")
         (emacs-as-harness-answer-change (caar emacs-as-harness--conversations)
                                         (views-test--asks) nil)
         (views-test--answer (funcall request) "Done."))
       ; UI-173: The view of one Conversation, "over the field"
       (assert-equal "   C-c C-c send · RET new line" (funcall words) "once answered")
       (with-current-buffer buffer
         (goto-char (point-max))
         (emacs-as-harness-views-send))
       ; UI-173: The view of one Conversation, "In the field RET puts in a new line, and C-c C-c sends the message"
       (assert-equal t (and (string-search "\"my draft\"" (format "%S" (funcall request))) t)
                     "what is sent is the draft alone")))))

; UI-173: The view of one Conversation, "these are no part of its text, and are not copied with it"
(deftest views-copy-the-text-without-its-looks ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (with-current-buffer buffer
       (goto-char (point-max))
       (insert "my draft")
       (let ((kill-ring nil)
             (kill-ring-yank-pointer nil))
         (kill-ring-save (point-min) (point-max))
         (assert-equal (list (buffer-substring-no-properties (point-min) (point-max)) nil)
                       (list (substring-no-properties (car kill-ring))
                             (object-intervals (car kill-ring)))
                       "the text is copied"))
       ; UI-173: The view of one Conversation, "these are no part of its text, and are not copied with it"
       (let ((killed-rectangle nil)
             (register-alist nil)
             (transient-mark-mode t)
             (looks (lambda (strings)
                      (seq-filter
                       (lambda (property)
                         (seq-some (lambda (string)
                                     (text-property-not-all
                                      0 (length string) property nil string))
                                   strings))
                       '(face line-prefix wrap-prefix)))))
         (copy-rectangle-as-kill (point-min) (point-max))
         (copy-rectangle-to-register ?a (point-min) (point-max))
         (goto-char (point-min))
         (rectangle-mark-mode 1)
         (goto-char (point-max))
         (assert-equal '(nil nil nil nil)
                       (list (funcall looks (list (buffer-substring (point-min) (point-max))))
                             (funcall looks killed-rectangle)
                             (funcall looks (get-register ?a))
                             (funcall looks (list (funcall region-extract-function nil))))
                       "nor by a command that copies the text another way")
         (deactivate-mark))))))

(defun views-test--offset (position)
  "The text of the line of POSITION, and how far into it POSITION is.
`current-column' counts nothing that is hidden."
  (save-excursion
    (goto-char position)
    (list (buffer-substring-no-properties (line-beginning-position) (line-end-position))
          (- position (line-beginning-position)))))

(defun views-test--hold (shown &optional asks)
  "Have the view in the current Buffer hold SHOWN, asking about ASKS."
  (emacs-as-harness-views--update
   (list :status (cond (asks 'asking)
                       ; UI-173: The view of one Conversation, "Once the answer to a message is there"
                       ((equal (car-safe (car (last shown))) "assistant") 'waiting)
                       (t 'running))
         :shown shown :asks asks)))

(defun views-test--in-view (function)
  "Call FUNCTION in an empty view of its own, in the only window."
  (save-window-excursion
    (delete-other-windows)
    (let ((buffer (generate-new-buffer "*views-folds*"))
          (emacs-as-harness-views--timer nil)
          (transient-mark-mode t))
      (unwind-protect
          (progn
            (switch-to-buffer buffer)
            (emacs-as-harness-views-mode)
            (setq-local emacs-as-harness-view-session-id "ses_folds")
            (funcall function))
        ; Writing tests here, Leaving nothing for the next test
        (cancel-function-timers #'emacs-as-harness-views--move)
        (with-current-buffer buffer
          (setq kill-buffer-query-functions nil))
        (kill-buffer buffer)))))

(defun views-test--in-sight ()
  "The lines above the field's label that are not hidden."
  (save-excursion
    (goto-char (point-min))
    (let ((lines nil))
      (while (< (point) emacs-as-harness-views--label)
        (unless (invisible-p (point))
          (push (buffer-substring-no-properties (point) (line-end-position)) lines))
        (forward-line 1))
      (nreverse lines))))

(defun views-test--on-line (text &optional column)
  "Where the line TEXT of the current Buffer has COLUMN, `end', or its start."
  (save-excursion
    (goto-char (point-min))
    (re-search-forward (concat "^" (regexp-quote text) "$"))
    (beginning-of-line)
    (cond ((eq column 'end) (end-of-line))
          (column (forward-char column)))
    (point)))

(defconst views-test--u '("user" . "q1"))
(defconst views-test--a '("assistant" . "done"))
(defconst views-test--l1 "read_file a")
(defconst views-test--l2 "describe_key b")
(defconst views-test--c '(:change "c1" :line "set_variable v"))
(defconst views-test--n '(:not-done "run_command x: exit 1"))
(defconst views-test--t1 '(:thinking "pondered one"))
(defconst views-test--t2 '(:thinking "mused two\nand more"))

; UI-173: The view of one Conversation, "Once the answer to a message is there, the lines of the Tool requests between two messages fold into one line", "Four kinds of line do not fold", and case 8
(deftest views-fold-the-lines-between-messages-once-the-answer-is-there ()
  (let* ((u views-test--u) (a views-test--a) (l1 views-test--l1) (l2 views-test--l2)
         (c views-test--c) (n views-test--n) (mid '("assistant" . "so far"))
         (t1 views-test--t1) (t2 views-test--t2)
         (u2 '("user" . "q2")) (kept (list u l1 l2))
         (head '("You" "q1")) (tail '("Assistant" "done"))
         ; The replies in the words the core gives them
         (reply (lambda (&rest slots)
                  (car (last (emacs-as-harness--shown
                              (apply #'make-emacs-as-harness--conversation slots))))))
         ; UI-43: The reply where a transcript cannot be written
         (unwritten (funcall reply :unwritten t :transcript "x.org"))
         ; UI-156: The reply where the model provider gives no answer, its words and examples
         (unanswered (funcall reply :status 'failed :reason "HTTP 500"))
         ; UI-156: The reply where the model provider gives no answer, case 11
         (cut (funcall reply :status 'failed :reason "the connection ended"
                       :messages '(((role . "assistant") (content . "a") (cut_off . t))))))
    (dolist (row
             (list
              (list "no answer yet" (list kept) (append head (list l1 l2)))
              (list "stopped, then a next message"
                    (list kept (list u l1 l2 u2) (list u l1 l2 u2 l1 l2 a))
                    (append head (list l1 l2 "You" "q2" "▸ 2 Tools used") tail))
              (list "an answer after two groups with a message between"
                    (list (list u l1 l2 mid l1 l2) (list u l1 l2 mid l1 l2 a))
                    (append head (list "▸ 2 Tools used" "Assistant" "so far" "▸ 2 Tools used") tail))
              (list "one line alone" (list (list u l1) (list u l1 a))
                    (append head (list l1) tail))
              (list "a change first" (list (list u c l1 l2) (list u c l1 l2 a))
                    (append head (list "set_variable v" "▸ 2 Tools used") tail))
              (list "a change between" (list (list u l1 c l2) (list u l1 c l2 a))
                    (append head (list "▸ 2 Tools used" "set_variable v") tail))
              (list "a change last" (list (list u l1 l2 c) (list u l1 l2 c a))
                    (append head (list "▸ 2 Tools used" "set_variable v") tail))
              (list "a failed line first" (list (list u n l1 l2) (list u n l1 l2 a))
                    (append head (list "run_command x: exit 1" "▸ 2 Tools used") tail))
              (list "a failed line between" (list (list u l1 n l2) (list u l1 n l2 a))
                    (append head (list "▸ 2 Tools used" "run_command x: exit 1") tail))
              (list "a failed line last" (list (list u l1 l2 n) (list u l1 l2 n a))
                    (append head (list "▸ 2 Tools used" "run_command x: exit 1") tail))
              (list "a change with one line beside it" (list (list u c l1) (list u c l1 a))
                    (append head (list "set_variable v" l1) tail))
              (list "a Tool named like a reply, before a message"
                    (list (list u l1 l2 unanswered) (list u l1 l2 unanswered a))
                    (append head (list "▸ 3 Tools used") tail))
              (list "a reply of the harness after the answer"
                    (list kept (list u l1 l2 a) (list u l1 l2 a unwritten))
                    (append head (list "▸ 2 Tools used") tail (list unwritten)))
              (list "the reply that an answer was cut off"
                    (list kept (list u l1 l2 a) (list u l1 l2 a cut))
                    (append head (list "▸ 2 Tools used") tail (list cut)))
              (list "opened with a reply of the harness after the answer"
                    (list (list u l1 l2 a unanswered))
                    (append head (list "▸ 2 Tools used") tail (list unanswered)))
              (list "a reply of the harness with no answer"
                    (list kept (list u l1 l2 unwritten))
                    (append head (list l1 l2 unwritten)))
              ; UI-173: The view of one Conversation, case 10
              (list "thinking and an answer" (list (list u t1) (list u t1 a))
                    (append head (list "▸ Thinking") tail))
              (list "thinking and one line" (list (list u t1 l1 t2) (list u t1 l1 t2 a))
                    (append head (list "▸ Thinking" l1 "▸ Thinking") tail))
              (list "thinking and two lines, with no answer yet" (list (list u t1 l1 t2 l2))
                    (append head (list "▸ Thinking" l1 "▸ Thinking" l2)))
              ; UI-173: The view of one Conversation, "with the thinking between the same messages", and case 8
              (list "two of each, and the thinking of the answer"
                    (list (list u t1 l1 t2 l2) (list u t1 l1 t2 l2 t1 a))
                    (append head (list "▸ Thinking, 2 Tools used") tail))
              (list "a change and a failed line between thinking"
                    (list (list u t1 l1 c t2 n l2) (list u t1 l1 c t2 n l2 a))
                    (append head (list "▸ Thinking, 2 Tools used" "set_variable v"
                                       "run_command x: exit 1")
                            tail))
              (list "a change before the thinking" (list (list u c t1 l1 l2 a))
                    (append head (list "set_variable v" "▸ Thinking, 2 Tools used") tail))
              (list "a message between two groups, one with thinking"
                    (list (list u l1 t1 l2 t2 mid l1 l2) (list u l1 t1 l2 t2 mid l1 l2 a))
                    (append head (list "▸ Thinking, 2 Tools used" "Assistant" "so far"
                                       "▸ 2 Tools used")
                            tail))
              ; UI-173: The view of one Conversation, cases 8 and 11
              (list "two lines and a text cut off" (list (list u l1 l2 mid :cut-off))
                    (append head (list l1 l2 "Assistant" "so far" "Cut off here.")))
              (list "a next turn after a text cut off"
                    (list (list u l1 l2 mid :cut-off) (list u l1 l2 mid :cut-off u2 l1 l2 a))
                    (append head (list l1 l2 "Assistant" "so far" "Cut off here."
                                       "You" "q2" "▸ 2 Tools used")
                            tail))
              (list "two lines and thinking cut off" (list (list u l1 l2 t1 :cut-off))
                    (append head (list l1 l2 "▸ Thinking" "Cut off here.")))
              (list "a second turn while the first is folded"
                    (list kept (list u l1 l2 a) (list u l1 l2 a u2 l1 l2))
                    (append head (list "▸ 2 Tools used") tail (list "You" "q2" l1 l2)))))
      (views-test--in-view
       (lambda ()
         (mapc #'views-test--hold (nth 1 row))
         ; UI-173: The view of one Conversation, "Once the answer to a message is there" and case 8
         (assert-equal (nth 2 row) (views-test--in-sight) (car row)))))))

; UI-173: The view of one Conversation, "is a block"
(deftest views-give-a-line-that-folds-later-the-look-of-one-there-from-the-start ()
  (let* ((kept (list views-test--u views-test--l1 views-test--l2))
         (answered (append kept (list views-test--a)))
         (looks (lambda ()
                  (save-excursion
                    (goto-char (point-min))
                    (re-search-forward "^▸")
                    (seq-count (lambda (overlay)
                                 (overlay-get overlay 'emacs-as-harness-views--item-look))
                               (overlays-in (pos-bol) (pos-eol))))))
         (from-the-start nil))
    (views-test--in-view
     (lambda ()
       (views-test--hold answered)
       (setq from-the-start (funcall looks))))
    (views-test--in-view
     (lambda ()
       (views-test--hold kept)
       (views-test--hold answered)
       ; UI-173: The view of one Conversation, "is a block"
       (assert-equal from-the-start (funcall looks)
                     "no look of a line beside it is left on it")))))

; UI-173: The view of one Conversation, "one that has point or selected text in it, or is thinking the user opened, as the answer comes, with those that would fold with it, until TAB closes them"
(deftest views-leave-open-the-lines-that-have-point-or-selected-text ()
  (let* ((u views-test--u) (a views-test--a) (l1 views-test--l1) (l2 views-test--l2)
         (n views-test--n) (before (list u l1 n l2)) (after (list u l1 n l2 a))
         (open (list "You" "q1" "▾ 2 Tools used" l1 (cadr n) l2 "Assistant" "done"))
         (closed (list "You" "q1" "▸ 2 Tools used" (cadr n) "Assistant" "done")))
    (dolist (row `((,l1 nil t) (,l1 3 t) (,l1 end t) (,l2 nil t) (,l2 3 t) (,l2 end t)
                   (,(cadr n) nil nil) (,(cadr n) end nil) ("q1" end nil)))
      (dolist (what '(point other-window selection))
        (pcase-let ((`(,text ,column ,opens) row))
          (views-test--in-view
           (lambda ()
             (let ((case (format "%s, column %s, %s" text column what))
                   (other nil))
               (views-test--hold before)
               (goto-char (views-test--on-line text column))
               (pcase what
                 ('other-window
                  (setq other (split-window))
                  (set-window-buffer other (current-buffer))
                  (set-window-point other (point))
                  (goto-char (point-max)))
                 ('selection
                  (push-mark (point) t t)
                  ; UI-173: The view of one Conversation, "one that has point or selected text in it"
                  (goto-char (if opens
                                 (point-max)
                               (views-test--on-line text (and (not column) 'end))))))
               (let ((place (views-test--offset (if other (window-point other) (point))))
                     (mark (and (eq what 'selection) (views-test--offset (mark t)))))
                 (views-test--hold after)
                 ; UI-173: The view of one Conversation, "one that has point or selected text in it"
                 (assert-equal (if opens open closed) (views-test--in-sight) case)
                 ; UI-173: The view of one Conversation, "otherwise stays still"
                 (assert-equal (list place mark)
                               (list (views-test--offset (if other (window-point other) (point)))
                                     (and mark (views-test--offset (mark t))))
                               (concat "point and selection stay on their text: " case)))
               (when opens
                 (deactivate-mark)
                 (goto-char (views-test--on-line "▾ 2 Tools used"))
                 (execute-kbd-macro (kbd "TAB"))
                 ; UI-173: The view of one Conversation, "TAB with point on that line opens and closes it"
                 (assert-equal closed (views-test--in-sight)
                               (concat "TAB closes it: " case))))))))))
  ; UI-173: The view of one Conversation, "or is thinking the user opened", with point or selected text in thinking
  (let* ((u views-test--u) (a views-test--a) (l1 views-test--l1) (l2 views-test--l2)
         (before (list u views-test--t1 l1 views-test--t2 l2))
         (after (append before (list a)))
         (thought "\u25b8 Thinking"))
    (pcase-dolist
        (`(,what ,opens-thought ,line)
         `((point nil ,thought) (selection nil ,thought) (point t "pondered one")
           (selection t "pondered one") (field t nil) (field nil nil)))
      (views-test--in-view
       (lambda ()
         (let ((case (format "thinking: %s, %s opened, on %s" what opens-thought line)))
           (views-test--hold before)
           (when opens-thought
             (goto-char (views-test--on-line thought))
             (execute-kbd-macro (kbd "TAB")))
           (goto-char (if line (views-test--on-line line 2) (point-max)))
           (when (eq what 'selection)
             (push-mark (point) t t)
             (goto-char (point-max)))
           (views-test--hold after)
           (assert-equal
            (cond ((and (eq what 'field) (not opens-thought))
                   (list "You" "q1" "\u25b8 Thinking, 2 Tools used" "Assistant" "done"))
                  (opens-thought
                   (list "You" "q1" "\u25be Thinking, 2 Tools used" "\u25be Thinking"
                         "pondered one" l1 thought l2 "Assistant" "done"))
                  (t (list "You" "q1" "\u25be Thinking, 2 Tools used" thought l1 thought l2
                           "Assistant" "done")))
            (views-test--in-sight) case)))))))

; UI-173: The view of one Conversation, case 10, "TAB with point on that line opens and closes it"
(deftest views-open-and-close-thinking-by-tab ()
  (views-test--in-view
   (lambda ()
     (let* ((u views-test--u) (a views-test--a) (l1 views-test--l1) (l2 views-test--l2)
            (t1 views-test--t1) (t2 views-test--t2) (u2 '("user" . "q2"))
            (head '("You" "q1")) (tail '("Assistant" "done"))
            (tab (lambda (line &optional which)
                   (goto-char (point-min))
                   (re-search-forward (concat "^" (regexp-quote line) "$") nil nil (or which 1))
                   (beginning-of-line)
                   (execute-kbd-macro (kbd "TAB"))
                   (views-test--in-sight)))
            (open (list "\u25be Thinking" "pondered one"))
            (group (append (list "\u25be Thinking, 2 Tools used") open
                           (list l1 "\u25b8 Thinking" l2))))
       (views-test--hold (list u t1 l1))
       (assert-equal (append head open (list l1)) (funcall tab "\u25b8 Thinking")
                     "it opens while the Conversation is running")
       (assert-equal (append head (list "\u25b8 Thinking" l1)) (funcall tab "\u25be Thinking")
                     "and closes")
       (funcall tab "\u25b8 Thinking")
       (views-test--hold (list u t1 l1 t2 l2))
       (assert-equal (append head open (list l1 "\u25b8 Thinking" l2)) (views-test--in-sight)
                     "what is opened stays so, and no other opens with it")
       (goto-char (views-test--on-line "pondered one"))
       (emacs-as-harness-views-open-or-close)
       (assert-equal (append head open (list l1 "\u25b8 Thinking" l2)) (views-test--in-sight)
                     "run by name where no line folds, it breaks nothing")
       (assert-equal (append head open (list l1 "\u25be Thinking" "mused two" "and more" l2))
                     (funcall tab "\u25b8 Thinking")
                     "each opens by its own line")
       (funcall tab "\u25be Thinking" 2)
       (views-test--hold (list u t1 l1 t2 l2 a))
       (assert-equal (append head group tail) (views-test--in-sight)
                     "the lines open with what the user opened")
       (assert-equal (append head (list "\u25b8 Thinking, 2 Tools used") tail)
                     (funcall tab "\u25be Thinking, 2 Tools used"))
       (assert-equal (append head group tail) (funcall tab "\u25b8 Thinking, 2 Tools used")
                     "what was open within is still open")
       (assert-equal (append head (list "\u25be Thinking, 2 Tools used" "\u25b8 Thinking" l1
                                        "\u25b8 Thinking" l2)
                             tail)
                     (funcall tab "\u25be Thinking")
                     "thinking closes within the lines")
       (funcall tab "\u25b8 Thinking")
       (views-test--hold (list u t1 l1 t2 l2 a u2 t2 l1 l2 a))
       (assert-equal (append head group tail
                             (list "You" "q2" "\u25b8 Thinking, 2 Tools used") tail)
                     (views-test--in-sight)
                     "a second answer leaves the first one's lines as they are")))))

; UI-173: The view of one Conversation, "these are no part of its text" and "TAB with point on that line"
; BR-87: A model's message counts only once it is whole, Example 4
; UI-152: The question before the running Emacs is changed, "Point is on the question, and both have been in sight"
(deftest views-take-nothing-in-thinking-for-the-question ()
  (let* ((words (concat "Change this Emacs?\nC-c C-c approve, C-c C-k refuse\n\u25be Thinking"
                        (apply #'concat (make-list 60 "\nChange this Emacs?"))))
         ; BR-87: A model's message counts only once it is whole, Example 4
         (look '("assistant" . "Set a variable?\nC-c C-c approves"))
         (shown (list views-test--u (list :thinking words) look views-test--c))
         (asks (views-test--question-of "70")))
    (views-test--asking
     (lambda (show approved)
       (funcall show shown asks)
       (goto-char (point-min))
       (search-forward "\u25b8 Thinking")
       (beginning-of-line)
       (setq emacs-as-harness-views--start-seen nil
             emacs-as-harness-views--end-seen nil)
       (recenter 0)
       (views-test--press "TAB")
       (assert-equal '(nil nil) (list emacs-as-harness-views--start-seen
                                      emacs-as-harness-views--end-seen)
                     "opened, it makes no part of the question seen")
       (assert-equal "\u25be Thinking" (buffer-substring-no-properties (pos-bol) (pos-eol)))
       (let ((thinking (point))
             (question (emacs-as-harness-views--question-start asks))
             (sight (views-test--in-sight)))
         (dolist (number (number-sequence 0 4))
           (goto-char thinking)
           (forward-line number)
           (unless (zerop number)
             ; UI-173: The view of one Conversation, "TAB with point on that line opens and closes it"
             (assert-equal nil (eq (key-binding (kbd "TAB"))
                                   'emacs-as-harness-views-open-or-close)
                           (format "no TAB on line %d" number)))
           (views-test--press "C-c C-c")
           (setq question (emacs-as-harness-views--question-start
                           (emacs-as-harness-views--asked)))
           ; UI-152: The question before the running Emacs is changed, "it goes to the first line of the question, and does nothing else"
           (assert-equal (list question nil) (list (point) (funcall approved))
                         (format "from line %d of the thinking" number))
           ; The last line says the next step, which a press changes
           (assert-equal (butlast sight) (butlast (views-test--in-sight))
                         "and nothing opens or closes"))
         ; BR-87: A model's message counts only once it is whole, Example 4
         (goto-char (views-test--on-line "C-c C-c approves" 3))
         (views-test--press "C-c C-c")
         (assert-equal (list (emacs-as-harness-views--question-start
                              (emacs-as-harness-views--asked))
                             nil)
                       (list (point) (funcall approved))
                       "from the model's text"))))))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
(deftest views-undo-the-draft-alone-as-thinking-opens-and-closes ()
  (views-test--in-view
   (lambda ()
     (views-test--hold (list views-test--u views-test--t1 views-test--l1))
     (goto-char (point-max))
     (buffer-enable-undo)
     (insert "my draft")
     (undo-boundary)
     (let ((size (buffer-size)))
       (dolist (line '("\u25b8 Thinking" "\u25be Thinking" "\u25b8 Thinking"))
         (goto-char (views-test--on-line line))
         (execute-kbd-macro (kbd "TAB")))
       (goto-char (point-max))
       (execute-kbd-macro (kbd "C-_"))
       (assert-equal (list (- size (length "my draft")) "\u25be Thinking")
                     (list (buffer-size)
                           (seq-find (lambda (text) (string-suffix-p "Thinking" text))
                                     (views-test--in-sight)))
                     "undo takes back the draft alone")))))

(defun views-test--question-of (before)
  "A question about setting a variable that has BEFORE."
  (list :operation "set_variable"
        :arguments (list :target "eah-views-test-asked" :value "80")
        :before before :redefines nil))

(defun views-test--asking (function)
  "Call FUNCTION in a view of its own whose Conversation is faked.  It gets what
sets the Conversation, from what is shown and what is asked about, and what tells
whether anything was approved."
  (let ((now nil)
        (approved nil))
    (cl-letf (((symbol-function 'emacs-as-harness-conversation) (lambda (_) now))
              ((symbol-function 'emacs-as-harness-answer-change)
               (lambda (&rest _) (setq approved t))))
      (views-test--in-view
       (lambda ()
         (funcall function
                  (lambda (shown &optional asks)
                    (setq now (list :status (if asks 'asking 'running)
                                    :shown shown :asks asks))
                    (emacs-as-harness-views--update now))
                  (lambda () approved)))))))

(defun views-test--question-hidden ()
  "The positions of the question of the current Buffer that are not drawn."
  (let* ((start (emacs-as-harness-views--question-start (emacs-as-harness-views--asked)))
         (end (emacs-as-harness-views--question-end start)))
    (seq-filter (lambda (position)
                  (and (invisible-p position) (not (eq (char-after position) ?\u200e))))
                (number-sequence start (1- end)))))

; UI-152: The question before the running Emacs is changed, "As it is asked, point stays where it is, and is not on the question"
; UI-173: The view of one Conversation, "TAB with point on that line opens and closes it"
(deftest views-leave-folds-and-questions-apart ()
  (let* ((l1 views-test--l1) (l2 views-test--l2)
         (first (list views-test--u l1 l2 views-test--a))
         (folded (append first (list '("user" . "q2") l1 l2 "list_buffers" '("assistant" . "done too"))))
         (more (append folded (list '("user" . "q3"))))
         (asking (append more (list views-test--c)))
         (answered (append more (list '(:change "c1" :line "set_variable v: 70 then 80"))))
         (one (views-test--question-of "70"))
         (two (views-test--question-of "71")))
    (dolist (row '(("▸ 2 Tools used" nil) ("▸ 2 Tools used" end) ("describe_key b" 3)
                   ("Assistant" nil) ("▾ 3 Tools used" 3) ("q3" end)))
      (views-test--asking
       (lambda (show approved)
         (funcall show first)
         (funcall show folded)
         (funcall show more)
         (goto-char (views-test--on-line "▸ 3 Tools used"))
         (execute-kbd-macro (kbd "TAB"))
         (goto-char (apply #'views-test--on-line row))
         (let* ((case (format "%S" row))
                (other (split-window))
                (place (progn (set-window-buffer other (current-buffer))
                              (set-window-point other (point))
                              (views-test--offset (point))))
                (sight (seq-take (views-test--in-sight) 11))
                (check
                 (lambda (state positions)
                   (dolist (position positions)
                     ; UI-152: The question before the running Emacs is changed, "point stays where it is"
                     (assert-equal place (views-test--offset position)
                                   (format "it stays on its own text: %s, %s" case state))
                     ; UI-152: The question before the running Emacs is changed, "and is not on the question"
                     (assert-equal nil (views-test--on-question position)
                                   (format "it is not on the question: %s, %s" case state)))
                   ; UI-173: The view of one Conversation, "TAB with point on that line opens and closes it"
                   (assert-equal sight (seq-take (views-test--in-sight) 11)
                                 (format "what was folded and open is as it was: %s, %s" case state)))))
           (funcall show asking one)
           (funcall check "asked" (list (point) (window-point other)))
           ; UI-152: The question before the running Emacs is changed, "its start or its end has not been in sight"
           (assert-equal nil (views-test--question-hidden) (concat "no fold is over it: " case))
           (funcall show asking two)
           (funcall check "asked anew" (list (point) (window-point other)))
           ; UI-152: The question before the running Emacs is changed, "its start or its end has not been in sight"
           (assert-equal nil (views-test--question-hidden) (concat "nor over the next: " case))
           (views-test--press "C-c C-c")
           ; UI-152: The question before the running Emacs is changed, "Point is not on the question: it goes to the first line of the question, and does nothing else"
           (assert-equal (list t nil)
                         (list (views-test--on-question (point)) (funcall approved))
                         (concat "one press goes there: " case))
           (funcall show answered)
           (funcall check "answered" (list (window-point other)))))))))

; UI-152: The question before the running Emacs is changed, "its start or its end has not been in sight" and "it shows the next part"
(deftest views-count-nothing-hidden-of-a-question-as-seen-with-folds ()
  (let* ((l1 views-test--l1) (l2 views-test--l2)
         (folded (list views-test--u l1 l2 views-test--a))
         (asking (append folded (list '("user" . "q2") views-test--c))))
    (views-test--asking
     (lambda (show approved)
       (funcall show (list views-test--u l1 l2))
       (funcall show folded)
       (funcall show asking (views-test--question-of "70"))
       (let ((sight (views-test--in-sight))
             (line (make-overlay (views-test--on-line "Change this Emacs?")
                                 (1+ (views-test--on-line "Change this Emacs?" 'end)))))
         (overlay-put line 'invisible t)
         (goto-char (overlay-start line))
         (views-test--note)
         ; UI-152: The question before the running Emacs is changed, "its start or its end has not been in sight"
         (assert-equal '(nil nil) (list emacs-as-harness-views--start-seen
                                        emacs-as-harness-views--end-seen)
                       "nothing counts as seen")
         (goto-char (point-min))
         (views-test--press "C-c C-c")
         ; UI-152: The question before the running Emacs is changed, "it shows the next part"
         (assert-equal (list nil nil) (list (views-test--question-hidden) (funcall approved))
                       "the press that goes there uncovers the question")
         ; UI-173: The view of one Conversation, "TAB with point on that line opens and closes it"
         (assert-equal (cons "▸ 2 Tools used" nil)
                       (cons (seq-find (lambda (text) (string-suffix-p "Tools used" text))
                                       (views-test--in-sight))
                             (seq-intersection (list l1 l2) (views-test--in-sight)))
                       "and leaves the closed fold closed"))))))

; UI-173: The view of one Conversation, case 3 and "fold into one line"
(deftest views-leave-places-as-a-change-between-hidden-lines-is-undone ()
  (let* ((l1 views-test--l1) (l2 views-test--l2)
         (head (list views-test--u l1 l2))
         (rest (list "list_buffers" "read_file z" views-test--a))
         (before (append head (list views-test--c) rest))
         (after (append head (list '(:change "c1" :line "set_variable v, undone")) rest)))
    (views-test--in-view
     (lambda ()
       (views-test--hold (seq-take before 4))
       (views-test--hold before)
       (let ((other (split-window)))
         (set-window-buffer other (current-buffer))
         (set-window-point other (views-test--on-line "list_buffers" 3))
         (goto-char (views-test--on-line "set_variable v" 3))
         (views-test--hold after)
         ; UI-173: The view of one Conversation, case 3
         (assert-equal '(("set_variable v, undone" 3) ("list_buffers" 3)
                         ("You" "q1" "▸ 4 Tools used" "set_variable v, undone" "Assistant" "done"))
                       (list (views-test--offset (point))
                             (views-test--offset (window-point other))
                             (views-test--in-sight))
                       "both places stay, and the same lines are hidden"))))))

; UI-173: The view of one Conversation, "TAB with point on that line opens and closes it"
(deftest views-open-and-close-with-tab ()
  (let* ((l1 views-test--l1) (l2 views-test--l2)
         (shown (list views-test--u l1 l2))
         (closed (list "You" "q1" "▸ 2 Tools used" "Assistant" "done"))
         (open (list "You" "q1" "▾ 2 Tools used" l1 l2 "Assistant" "done")))
    (views-test--in-view
     (lambda ()
       (buffer-enable-undo)
       (views-test--hold shown)
       (views-test--hold (append shown (list views-test--a)))
       (goto-char (point-max))
       (insert "my draft")
       (let ((other (split-window))
             (undo (copy-tree buffer-undo-list)))
         (set-window-buffer other (current-buffer))
         (set-window-point other (views-test--on-line l2 3))
         (goto-char (views-test--on-line "▸ 2 Tools used" 2))
         (dolist (expected (list open closed))
           (execute-kbd-macro (kbd "TAB"))
           ; UI-173: The view of one Conversation, "TAB with point on that line opens and closes it"
           (assert-equal expected (views-test--in-sight) "TAB opens, and closes")
           ; UI-173: The view of one Conversation, "While it holds a message, Emacs shows the buffer as modified"
           (assert-equal (list (list l2 3) "my draft" undo t)
                         (list (views-test--offset (window-point other))
                               (buffer-substring-no-properties
                                (1+ (views-test--on-line "Message" 'end)) (point-max))
                               ; A keyboard macro's commands leave undo boundaries
                               (delq nil (copy-sequence buffer-undo-list))
                               (buffer-modified-p))
                         "the other window's point, the draft, its undo, and the mark stay"))
       ; SG-2: Colours of the view of a Conversation, "give each block a bar at its left"
       ; A screen line that begins with hidden text is drawn with that text's prefix
       (assert-equal t (equal-including-properties
                        (get-char-property (views-test--on-line "Assistant") 'line-prefix)
                        (get-char-property (views-test--on-line l1) 'line-prefix))
                     "the line after hidden ones keeps its bar")
       (goto-char (point-max))
       ; UI-173: The view of one Conversation, "In the field RET puts in a new line, and C-c C-c sends the message"
       (assert-equal (with-temp-buffer (text-mode) (key-binding (kbd "TAB")))
                     (key-binding (kbd "TAB"))
                     "TAB in the field does what it does in Text mode"))))))

; UI-173: The view of one Conversation, "a search finds what is folded, and opens it where the search ends there"
(deftest views-open-what-a-search-ends-in ()
  (let* ((l1 views-test--l1) (l2 views-test--l2)
         (shown (list views-test--u l1 l2))
         (closed (list "You" "q1" "▸ 2 Tools used" "Assistant" "done"))
         (open (list "You" "q1" "▾ 2 Tools used" l1 l2 "Assistant" "done")))
    (dolist (row (list (list "C-s describe RET" nil open l2)
                       (list "C-s describe C-g" nil closed "You")
                       (list "C-s describe RET" t
                             (append open (list "You" "q2")) l2)))
      (pcase-let ((`(,keys ,event ,expected ,line) row))
        (views-test--in-view
         (lambda ()
           (views-test--hold shown)
           (views-test--hold (append shown (list views-test--a)))
           (goto-char (point-min))
           (let* ((came nil)
                  (isearch-update-post-hook
                   (list (lambda ()
                           (when (and event (not came) (equal isearch-string "describe"))
                             (setq came t)
                             (views-test--hold
                              (append shown (list views-test--a '("user" . "q2")))))))))
             ; Folded lines in a view
             (condition-case nil
                 (execute-kbd-macro (kbd keys))
               (quit nil)))
           ; UI-173: The view of one Conversation, "a search finds what is folded"
           (assert-equal (list expected line)
                         (list (views-test--in-sight)
                               (buffer-substring-no-properties (line-beginning-position)
                                                               (line-end-position)))
                         (format "after %s, with an event meanwhile: %s" keys event)))))))
  ; UI-173: The view of one Conversation, "a search finds what is folded", also in thinking
  (let* ((u views-test--u) (a views-test--a) (l1 views-test--l1) (l2 views-test--l2)
         (t1 views-test--t1) (t2 views-test--t2)
         (alone (list u t1 a))
         (both (list u t1 l1 t2 l2 a))
         (tail '("Assistant" "done")))
    (pcase-dolist
        (`(,shown ,word ,within ,line)
         `((,alone "pondered" ("\u25be Thinking" "pondered one") "pondered one")
           (,both "pondered" ("\u25be Thinking, 2 Tools used" "\u25be Thinking" "pondered one"
                              ,l1 "\u25b8 Thinking" ,l2)
                  "pondered one")
           (,both "mused" ("\u25be Thinking, 2 Tools used" "\u25b8 Thinking" ,l1
                           "\u25be Thinking" "mused two" "and more" ,l2)
                  "mused two")
           (,both "describe" ("\u25be Thinking, 2 Tools used" "\u25b8 Thinking" ,l1
                              "\u25b8 Thinking" ,l2)
                  ,l2)))
      (dolist (end '("RET" "C-g"))
        (views-test--in-view
         (lambda ()
           (views-test--hold (butlast shown))
           (views-test--hold shown)
           (goto-char (point-min))
           (let ((closed (views-test--in-sight)))
             ; Folded lines in a view
             (condition-case nil
                 (execute-kbd-macro (kbd (format "C-s %s %s" word end)))
               (quit nil))
             (assert-equal
              (if (equal end "RET")
                  (list (append '("You" "q1") within tail) line)
                (list closed "You"))
              (list (views-test--in-sight)
                    (buffer-substring-no-properties (line-beginning-position)
                                                    (line-end-position)))
              (format "%s left with %s" word end)))))))))

; UI-173: The view of one Conversation, "a search finds what is folded, and opens it where the search ends there"
; Folded lines in a view
(deftest views-open-what-a-search-backward-ends-at-the-first-character-of ()
  (let* ((u views-test--u) (a views-test--a) (l1 views-test--l1) (l2 views-test--l2)
         (t1 views-test--t1) (t2 views-test--t2)
         (tail '("Assistant" "done")))
    (pcase-dolist
        (`(,shown ,word ,within ,line)
         `(((,u ,l1 ,l2 ,a) "read_file" ("\u25be 2 Tools used" ,l1 ,l2) ,l1)
           ((,u ,t1 ,a) "pondered" ("\u25be Thinking" "pondered one") "pondered one")
           ((,u ,t1 ,l1 ,t2 ,l2 ,a) "pondered"
            ("\u25be Thinking, 2 Tools used" "\u25be Thinking" "pondered one"
             ,l1 "\u25b8 Thinking" ,l2)
            "pondered one")))
      (dolist (end '("RET" "C-g"))
        (views-test--in-view
         (lambda ()
           (views-test--hold (butlast shown))
           (views-test--hold shown)
           (goto-char (point-max))
           (let ((closed (views-test--in-sight)))
             (condition-case nil
                 (execute-kbd-macro (kbd (format "C-r %s %s" word end)))
               (quit nil))
             (assert-equal
              (if (equal end "RET")
                  (list (append '("You" "q1") within tail) t)
                (list closed t))
              (list (views-test--in-sight)
                    (if (equal end "RET")
                        (equal line (buffer-substring-no-properties
                                     (line-beginning-position) (line-end-position)))
                      (= (point) (point-max))))
              (format "%s left with %s" word end)))))))))

; UI-173: The view of one Conversation, "A message of the model is shown as it is written, and so is its thinking"
(defun views-test--writing (function)
  "Call FUNCTION in a view of its own of a Conversation that is faked.  It gets
what has the view follow an event, given what is shown, the status, what is
asked about, and the event's type, `writing' where none is given."
  (let ((now nil))
    (cl-letf (((symbol-function 'emacs-as-harness-conversation) (lambda (_) now)))
      (views-test--in-view
       (lambda ()
         (let ((emacs-as-harness-views--views
                (list (cons "ses_folds" (current-buffer))))
               (emacs-as-harness-views--trying nil)
               (emacs-as-harness-views--sent nil))
           (funcall function
                    (lambda (shown &optional status asks type)
                      (setq now (list :status (or status 'running)
                                      :shown shown :asks asks
                                      :root "/made-up/project/"))
                      (emacs-as-harness-views--follow
                       (list :type (or type 'writing)
                             :session-id "ses_folds"))))))))))

(defun views-test--drawn ()
  "All of the current view above its field, with the looks, and what is in sight"
  (list (buffer-substring-no-properties (point-min) (views-test--field (current-buffer)))
        (views-test--looks (current-buffer))
        (views-test--in-sight)
        ; SG-2: Colours of the view of a Conversation, the blocks
        (sort (delq nil (mapcar (lambda (overlay)
                                  (and (overlay-get overlay 'emacs-as-harness-views--fold)
                                       (list (overlay-start overlay)
                                             (overlay-end overlay)
                                             (prin1-to-string
                                              (overlay-get overlay 'line-prefix)))))
                                (overlays-in (point-min) (point-max))))
              :key #'car :lessp #'<)))

(defun views-test--opened-then (shown status asks)
  "What a view opened as the Conversation shows SHOWN holds"
  (views-test--writing
   (lambda (comes)
     (funcall comes shown status asks 'message)
     (views-test--drawn))))

; UI-173: The view of one Conversation, "A message of the model is shown as it is written, and so is its thinking"
; BR-87: A model's message counts only once it is whole, Rule
(deftest views-grow-with-what-comes-to-what-a-view-opened-then-holds ()
  (let* ((u views-test--u)
         (think (lambda (text) (list :thinking text)))
         (say (lambda (text) (cons "assistant" text)))
         (first `((,u ,(funcall think "mus"))
                  (,u ,(funcall think "mused\nand"))
                  (,u ,(funcall think "mused\nand") ,(funcall say "Let "))
                  (,u ,(funcall think "mused\nand") ,(funcall say "Let me\n"))
                  (,u ,(funcall think "mused\nand on") ,(funcall say "Let me\n"))
                  (,u ,(funcall think "mused\nand on") ,(funcall say "Other words, longer"))
                  (,u ,(funcall think "mused\nand on") ,(funcall say "Let me\nlook"))))
         (last (car (last first)))
         (ends `(("whole" waiting nil ,last)
                 ("cut off" waiting nil ,(append last '(:cut-off)))
                 ("failed" waiting nil ,(append last '(:cut-off (:not-done "no answer"))))
                 ("a Tool request" running nil ,(append last (list views-test--l1)))
                 ("a question" asking ,(views-test--question-of "70")
                  ,(append last (list views-test--c))))))
    (pcase-dolist (`(,end ,status ,asks ,shown) ends)
      (views-test--writing
       (lambda (comes)
         (funcall comes (list u) 'running nil 'message)
         (let ((step 0))
           (dolist (one first)
             (funcall comes one)
             (assert-equal (views-test--opened-then one 'running nil) (views-test--drawn)
                           (format "%s, step %d" end (cl-incf step)))))
         (funcall comes shown status asks 'answered)
         (assert-equal (views-test--opened-then shown status asks) (views-test--drawn)
                       end))))))

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
; A text that grows, in an ordinary Emacs Buffer, Replacing only what differs leaves places with their text
(deftest views-put-in-only-what-is-new-of-what-comes ()
  (pcase-dolist (`(,before ,after ,added)
                 '(((:thinking "a") (:thinking "aa") "a")
                   ((:thinking "one") (:thinking "one\ntwo\n") "\ntwo\n")
                   (("assistant" . "a") ("assistant" . "aa") "a")
                   (("assistant" . "one\n") ("assistant" . "one\n\n") "\n")))
    (views-test--writing
     (lambda (comes)
       (funcall comes (list views-test--u before) 'running nil 'message)
       (let ((end (marker-position emacs-as-harness-views--label))
             (changes nil))
         (add-hook 'after-change-functions
                   (lambda (from to _) (push (cons from to) changes))
                   nil t)
         (funcall comes (list views-test--u after))
         (assert-equal (list t t)
                       (list (and changes t)
                             (cl-every (lambda (change)
                                         (<= end (car change) (cdr change)
                                             (+ end (length added))))
                                       changes))
                       (format "%S: %S, the end was %d" after changes end))
         (assert-equal added
                       (buffer-substring-no-properties end (+ end (length added)))))))))

; UI-173: The view of one Conversation, "What comes moves neither point, nor selected text, nor the text in the field"
(deftest views-move-neither-point-nor-selection-as-a-text-grows ()
  (let ((u views-test--u)
        (before '(:thinking "mused on"))
        (after '(:thinking "mused on and on\nfor long")))
    (dolist (row '(("mused on" end) ("mused on" 3) ("Thinking" nil) ("Assistant" 2)
                   ("q1" nil) (field nil)))
      (dolist (what '(point other-window selection))
        (views-test--writing
         (lambda (comes)
           (let ((shown (list u before '("assistant" . "Let me")))
                 (grown (list u after '("assistant" . "Let me")))
                 (other nil))
             (when (equal (car row) "mused on")
               (setq shown (list u before)
                     grown (list u after)))
             (funcall comes shown 'running nil 'message)
             (goto-char (views-test--on-line "\u25b8 Thinking" 0))
             (views-test--type "TAB")
             (goto-char (point-max))
             (insert "draft")
             (goto-char (pcase row
                          (`(field ,_) (- (point-max) 2))
                          (`("Thinking" ,_) (views-test--on-line "\u25be Thinking" 3))
                          (`(,text ,column) (views-test--on-line text column))))
             (pcase what
               ('other-window
                (setq other (split-window))
                (set-window-buffer other (current-buffer))
                (set-window-point other (point))
                (goto-char (point-max)))
               ('selection (push-mark (point) t t) (goto-char (point-max))))
             (buffer-enable-undo)
             ; A text that grows, in an ordinary Emacs Buffer, Replacing only what differs leaves places with their text
             (let* ((end (save-excursion
                           (goto-char (point-min))
                           (search-forward (cadr before))))
                    (added 0)
                    (here (lambda (position)
                            (cond
                             ((>= position (views-test--field (current-buffer)))
                              (list 'field (- (point-max) position)))
                             ((> position end) (list 'below (- position added)))
                             (t (list 'within position)))))
                    (places (lambda ()
                              (list (funcall here (if other (window-point other) (point)))
                                    (and (eq what 'selection) (funcall here (mark t)))
                                    (and (eq what 'selection) mark-active)
                                    (length buffer-undo-list)
                                    (buffer-modified-p))))
                    (stood (funcall places)))
               (funcall comes grown)
               (setq added (- (length (cadr after)) (length (cadr before))))
               (assert-equal stood (funcall places)
                             (format "%S, %s" row what))))))))))

; UI-173: The view of one Conversation, "What comes moves neither point, nor selected text, nor the text in the field"
; A text that grows ten times a second, while the user types
(deftest views-leave-undo-to-the-draft-where-a-step-comes-under-an-input-method ()
  (views-test--writing
   (lambda (comes)
     (let ((shown (list views-test--u '("assistant" . "Let"))))
       (funcall comes shown 'running nil 'message)
       (goto-char (point-max))
       (buffer-enable-undo)
       (views-test--type "o n e SPC t w o")
       (let ((buffer-undo-list t))
         (funcall comes (list views-test--u '("assistant" . "Let me look at it"))))
       (let ((above (buffer-substring-no-properties
                     (point-min) (views-test--field (current-buffer)))))
         (assert-equal nil (views-test--type "C-_"))
         (assert-equal (list above "")
                       (list (buffer-substring-no-properties
                              (point-min) (views-test--field (current-buffer)))
                             (views-test--field-text (current-buffer)))))))))

; UI-173: The view of one Conversation, "What comes moves neither point, nor selected text, nor the text in the field"
; A text that grows ten times a second, while the user types
(deftest views-leave-point-in-the-field-where-undo-follows-a-command-that-waited ()
  (dolist (draft (list "abc" (make-string 40 ?a)))
    (views-test--writing
     (lambda (comes)
       (funcall comes (list views-test--u '("assistant" . "Let")) 'running nil 'message)
       (goto-char (point-max))
       (buffer-enable-undo)
       (insert draft)
       (undo-boundary)
       (use-local-map (copy-keymap (current-local-map)))
       (local-set-key
        (kbd "<f9>")
        (lambda ()
          (interactive)
          (funcall comes (list views-test--u '("assistant" . "Let me look at it")))
          (insert "x")))
       (assert-equal nil (views-test--type "<f9> C-_"))
       (assert-equal (list t draft)
                     (list (= (point) (point-max))
                           (views-test--field-text (current-buffer))))
       (local-set-key
        (kbd "<f8>")
        (lambda ()
          (interactive)
          (goto-char (views-test--field (current-buffer)))
          (insert "y")))
       (assert-equal nil (views-test--type "<f8> C-_"))
       (assert-equal t (= (point) (point-max))
                     "with no text come, point goes back to where it was")))))

; UI-173: The view of one Conversation, "What comes moves neither point, nor selected text, nor the text in the field"
; A text that grows ten times a second, while the user types
(deftest views-keep-where-a-search-from-the-field-started-as-a-text-grows ()
  (dolist (end '("C-g" "RET"))
    (views-test--writing
     (lambda (comes)
       (let ((came nil))
         (funcall comes (list views-test--u '("assistant" . "Let")) 'running nil 'message)
         (goto-char (point-max))
         (insert "draft")
         (backward-char 2)
         (let ((from-end (- (point-max) (point)))
               (isearch-update-post-hook
                (list (lambda ()
                        (when (and (not came) (equal isearch-string "q1"))
                          (setq came t)
                          (funcall comes (list views-test--u
                                               '("assistant" . "Let me look at it"))))))))
           (condition-case nil
               (execute-kbd-macro (kbd (concat "C-r q 1 " end)))
             (quit nil))
           (assert-equal (list t from-end)
                         (list came (- (point-max)
                                       (if (equal end "C-g") (point) (mark t))))
                         end)))))))

; UI-173: The view of one Conversation, "a search finds what is folded, and opens it where the search ends there"
(deftest views-keep-what-a-search-found-open-as-a-text-grows ()
  (let* ((u views-test--u)
         (grown '(:thinking "pondered one, and more"))
         (before (list u '(:thinking "pondered one")))
         (events `(("the text begins" running ,(list u grown '("assistant" . "So")))
                   ("a Tool is asked for" running ,(list u grown views-test--l1))
                   ("the answer is there" waiting
                    ,(list u grown '("assistant" . "So"))))))
    (pcase-dolist (`(,what ,status ,after) events)
      ; A word that is not the first is opened by the search alone
      (dolist (word '("pondered" "one"))
        (dolist (end '("RET" "C-g" "C-a"))
          (views-test--writing
           (lambda (comes)
             (let ((came nil))
               (funcall comes before 'running nil 'message)
               (goto-char (point-max))
               (let ((isearch-update-post-hook
                      (list (lambda ()
                              (when (and (not came) (equal isearch-string word))
                                (setq came t)
                                (funcall comes after status nil
                                         (if (eq status 'waiting) 'answered
                                           'writing)))))))
                 (condition-case nil
                     (execute-kbd-macro
                      (kbd (format "C-r %s %s"
                                   (mapconcat #'string word " ") end)))
                   (quit nil)))
               (assert-equal (list t (not (equal end "C-g")) nil)
                             (list came
                                   (and (member "pondered one, and more"
                                                (views-test--in-sight))
                                        t)
                                   (and (invisible-p (point)) t))
                             (format "%s, %s, %s" what word end))))))))))

; UI-173: The view of one Conversation, "one that has point or selected text in it, or is thinking the user opened"
; SG-2: Colours of the view of a Conversation
(deftest views-leave-thinking-that-comes-as-the-user-set-it ()
  (let ((u views-test--u)
        (one '(:thinking "mused"))
        (two '(:thinking "mused\non"))
        (three '(:thinking "mused\non and on"))
        (say '("assistant" . "So")))
    (dolist (row '((("TAB") t) (("TAB" "TAB") nil)))
      (pcase-let ((`(,keys ,open) row))
        (views-test--writing
         (lambda (comes)
           (funcall comes (list u one) 'running nil 'message)
           (goto-char (views-test--on-line "\u25b8 Thinking" 0))
           (dolist (key keys)
             (views-test--type key))
           (goto-char (point-max))
           (dolist (step (list (list u two) (list u three) (list u three say)))
             (funcall comes step)
             (assert-equal (list open open)
                           (list (and (member "mused" (views-test--in-sight)) t)
                                 (and (seq-some (lambda (line) (string-prefix-p "on" line))
                                                (views-test--in-sight))
                                      t))
                           (format "%S: %S" keys step)))
           (funcall comes (list u three say) 'waiting nil 'answered)
           (assert-equal open (and (member "mused" (views-test--in-sight)) t)
                         (format "%S: at the end" keys))))))))

; UI-173: The view of one Conversation, "A message of the model is shown as it is written, and so is its thinking"
; IO-133: The events an Extension can follow, Each field: type, and the paragraph on the writer
(deftest views-show-thinking-and-a-message-as-the-provider-gives-them ()
  (let* ((event (lambda (delta &optional finish)
                  (format "data: {\"choices\":[{\"delta\":{%s}%s}]}\n\n" delta
                          (if finish
                              (format ",\"finish_reason\":\"%s\"" finish)
                            ""))))
         (parts (list
                 (concat "HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\n\r\n"
                         (funcall event "\"reasoning_content\":\"mu\""))
                 (funcall event "\"reasoning_content\":\"sed\"")
                 (funcall event "\"content\":\"Let \"")
                 (funcall event "\"content\":\"me\"")
                 (concat (funcall event "" "stop") "data: [DONE]\n\n"))))
    (doubles-with-provider '((hold))
      (let ((views-test--endpoint doubles-address)
            (views-test--posts t)
            (views-test--served t))
        (views-test--call
         (lambda (buffer _ _)
           (doubles-run-until #'doubles-sent "the request" 3)
           (pcase-dolist
               (`(,step . ,lines)
                '((0 "\u25b8 Thinking" "mu")
                  (1 "\u25b8 Thinking" "mused")
                  (2 "\u25b8 Thinking" "mused" "Assistant" "Let ")
                  (3 "\u25b8 Thinking" "mused" "Assistant" "Let me")
                  (4 "\u25b8 Thinking" "mused" "Assistant" "Let me")))
             (doubles-output (car (car (doubles-sent))) (nth step parts))
             (let ((expected (append (list "You" views-test--message) lines))
                   (above (lambda ()
                            (with-current-buffer buffer
                              (split-string
                               (buffer-substring-no-properties
                                (point-min)
                                (marker-position emacs-as-harness-views--label))
                               "\n")))))
               (condition-case nil
                   (doubles-run-until (lambda () (equal expected (funcall above))) "the view" 3)
                 (e-unit-assertion-error nil))
               (assert-equal expected (funcall above) (format "step %d" step))))))))))

; UC-108: Follow several Conversations at once, Extension 3c
; UI-149: The question before an Extension of one file is loaded, "While the Extension is tried, '[status]' in the view is 'trying [Extension]'"
(deftest views-grow-only-a-view-that-is-there ()
  (let ((gone (generate-new-buffer " *views-gone*"))
        (shown (list views-test--u '("assistant" . "Let me")))
        (now nil))
    (kill-buffer gone)
    (cl-letf (((symbol-function 'emacs-as-harness-conversation)
               (lambda (_) (list :status 'running :shown now))))
      (dolist (views (list nil (list (cons "ses_folds" gone))))
        (let ((emacs-as-harness-views--views views)
              (buffers (buffer-list)))
          (setq now shown)
          (emacs-as-harness-views--follow '(:type writing :session-id "ses_folds"))
          (assert-equal (list views nil)
                        (list emacs-as-harness-views--views
                              (seq-difference (buffer-list) buffers)))))))
  (views-test--writing
   (lambda (comes)
     (funcall comes (list views-test--u '("assistant" . "Let")) 'running nil 'message)
     (push "ses_folds" emacs-as-harness-views--trying)
     (let ((sent (copy-tree emacs-as-harness-views--sent)))
       (funcall comes (list views-test--u '("assistant" . "Let me")))
       (assert-equal (list '("ses_folds") sent '("You" "q1" "Assistant" "Let me"))
                     (list emacs-as-harness-views--trying
                           emacs-as-harness-views--sent
                           (views-test--in-sight)))))))

; UI-173: The view of one Conversation, "The view follows the newest text while point is at its end, which is anywhere in the field"
(deftest views-follow-the-newest-text-once-lines-are-folded ()
  (let ((shown (list views-test--u views-test--l1 views-test--l2))
        (newest (symbol-function 'emacs-as-harness-views--show-newest))
        (hidden nil))
    (views-test--in-view
     (lambda ()
       (views-test--hold shown)
       (goto-char (point-max))
       (cl-letf (((symbol-function 'emacs-as-harness-views--show-newest)
                  (lambda ()
                    (push (invisible-p (views-test--on-line views-test--l1)) hidden)
                    (funcall newest))))
         (views-test--hold (append shown (list views-test--a))))
       ; UI-173: The view of one Conversation, "The view follows the newest text"
       (assert-equal t (and (car hidden) t)
                     "the newest text is shown once more, with the lines hidden")))))

(defun views-test--header (&optional buffer)
  "The header line of BUFFER, or of the current one, without its looks."
  (substring-no-properties
   (buffer-local-value 'header-line-format (or buffer (current-buffer)))))

(defmacro views-test--at (now &rest body)
  "Run BODY where the clock says NOW, a variable, and Emacs can show the sign."
  (declare (indent 1))
  `(cl-letf (((symbol-function 'float-time) (lambda (&optional _) ,now))
             ((symbol-function 'char-displayable-p) (lambda (_) t)))
     ,@body))

(defun views-test--timers ()
  "How many timers move signs."
  (seq-count (lambda (timer)
               (eq (timer--function timer) #'emacs-as-harness-views--move))
             timer-list))

(defun views-test--tick ()
  "Run the timer that moves signs, where there is one."
  (when-let* ((timer (seq-find (lambda (timer)
                                 (eq (timer--function timer)
                                     #'emacs-as-harness-views--move))
                               timer-list)))
    (apply (timer--function timer) (timer--args timer))))

(defun views-test--beside (status)
  "Show, in a window beside the selected one, a view of another Conversation
with STATUS; return its Buffer."
  (let ((buffer (generate-new-buffer "views-beside")))
    (with-current-buffer buffer
      (emacs-as-harness-views-mode)
      (setq-local emacs-as-harness-view-session-id "ses_beside")
      (push (cons "ses_beside" buffer) emacs-as-harness-views--views)
      (set-window-buffer (split-window) buffer)
      (emacs-as-harness-views--update
       (list :status status :shown '(("user" . "q")))))
    buffer))

; UI-173: The view of one Conversation, case 5
; UI-149: The question before an Extension of one file is loaded, "While the Extension is tried, '[status]' in the view is 'trying [Extension]'"
; SG-2: Colours of the view of a Conversation, the status
(deftest views-say-on-the-status-line-how-the-conversation-stands ()
  (with-temp-buffer
    (emacs-as-harness-views-mode)
    (setq-local emacs-as-harness-view-session-id "ses_x")
    (let ((emacs-as-harness-views--trying nil)
          (emacs-as-harness-views--sent nil)
          (emacs-as-harness-views--timer nil))
      (pcase-dolist (`(,status ,since ,now ,shows ,expected ,face ,trying)
                     '((running 0 1000.1 t "⠋ running 0:00" success)
                       (running 14 1000.1 t "⠋ running 0:14" success)
                       (running 14 1000.3 t "⠙ running 0:14" success)
                       (running 14 1000.1 nil "- running 0:14" success)
                       (running 14 1000.3 nil "\\ running 0:14" success)
                       (running 3599 4000.1 t "⠋ running 59:59" success)
                       (running 3600 4000.1 t "⠋ running 1:00:00" success)
                       (running 3723 4000.1 t "⠋ running 1:02:03" success)
                       (running nil 1000.1 t "⠋ running" success)
                       (running 14 1000.1 t "⠋ trying insert-date 0:14" success t)
                       (asking 14 1000.1 t "asking" warning)
                       (waiting 14 1000.1 t "waiting" shadow)
                       (failed 14 1000.1 t "failed" error)))
        (setq emacs-as-harness-views--sent (and since (list (cons "ses_x" (- now since))))
              emacs-as-harness-views--trying (and trying (list "ses_x")))
        (cl-letf (((symbol-function 'float-time) (lambda (&optional _) now))
                  ((symbol-function 'char-displayable-p) (lambda (_) shows)))
          (emacs-as-harness-views--update
           (list :status status
                 :shown (if trying
                            '(("user" . "q") "load_extension insert-date")
                          '(("user" . "q"))))))
        ; UI-173: The view of one Conversation, case 5
        (assert-equal (list expected face)
                      (list (views-test--header)
                            (get-text-property 0 'face header-line-format))
                      (format "%s, %s seconds, %s" status since expected))))))

; UI-173: The view of one Conversation, case 5, "the time since the user sent the message"
; IO-133: The events an Extension can follow, Each field: type
(deftest views-time-from-the-message-the-user-sent ()
  (let ((now 100.1))
    (views-test--at now
      (views-test--call
       (lambda (buffer request conversation)
         (let ((session-id (emacs-as-harness--conversation-session-id conversation)))
           ; UI-173: The view of one Conversation, case 5
           (assert-equal "⠋ running 0:00" (views-test--header buffer)
                         "from the start")
           (setq now 114.1)
           (views-test--tick)
           ; UI-173: The view of one Conversation, case 5
           (assert-equal "⠋ running 0:14" (views-test--header buffer)
                         "the time goes on with no event")
           (views-test--answer (funcall request) "Done.")
           (setq now 200.1)
           (emacs-as-harness-send-message session-id "Again")
           ; UI-173: The view of one Conversation, case 5
           (assert-equal "⠋ running 0:00" (views-test--header buffer)
                         "and begins anew with the next message")
           (views-test--answer (funcall request) "Done.")
           (kill-buffer buffer)
           (setq now 300.1)
           (emacs-as-harness-send-message session-id "Once more")
           (setq now 306.1)
           (emacs-as-harness-views-open session-id)
           ; UI-173: The view of one Conversation, case 5
           (assert-equal "⠋ running 0:06" (views-test--header (window-buffer))
                         "it is known where no view was open")))))))

(defun views-test--steps (buffer)
  "The status line of the view in BUFFER, and the last line of its question."
  (list (views-test--header buffer)
        (seq-find (lambda (line) (string-suffix-p ", C-c C-k refuse" line))
                  (views-test--lines buffer))))

(defun views-test--step-of (step &optional word)
  "What `views-test--steps' gives where STEP is next, WORD being asked."
  (list (concat "● asking   C-c C-c " step)
        (format "C-c C-c %s, C-c C-k refuse" (or word step))))

; UI-173: The view of one Conversation, case 7
; UI-152: The question before the running Emacs is changed, "which the last line of the question and the status line name"
(deftest views-name-the-next-step-on-the-status-line ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     ; UI-173: The view of one Conversation, case 7
     (assert-equal (views-test--step-of "go to the question")
                   (views-test--steps buffer) "as it is asked")
     ; SG-2: Colours of the view of a Conversation, the status
     (assert-equal 'warning (with-current-buffer buffer
                              (get-text-property 0 'face header-line-format))
                   "in the face of asking")
     (let ((views-test--sight #'ignore))
       (views-test--to-question buffer))
     ; UI-173: The view of one Conversation, case 7
     (assert-equal (views-test--step-of "show the rest")
                   (views-test--steps buffer) "on it, unseen")
     (views-test--to-question buffer)
     ; UI-173: The view of one Conversation, case 7
     (assert-equal (views-test--step-of "approve")
                   (views-test--steps buffer) "on it, seen")
     (set-default 'eah-views-test-asked 75)
     (views-test--press "C-c C-c")
     ; UI-152: The question before the running Emacs is changed, "A question shown anew"
     (assert-equal (views-test--step-of "go to the question")
                   (views-test--steps buffer) "shown anew"))))

; UI-149: The question before an Extension of one file is loaded, "with load in place of approve"
(deftest views-name-load-on-the-status-line ()
  (unwind-protect
      (views-test--call-loading
       '(:changed nil :defined nil)
       (lambda (buffer request _)
         (views-test--ask (funcall request)
                          (views-test--load-call
                           "call_1" "eah-views-test-kept"
                           ";; -*- lexical-binding: t -*-\n(provide 'eah-views-test-kept)\n"))
         (views-test--to-load-question buffer)
         ; UI-173: The view of one Conversation, case 7
         (assert-equal (views-test--step-of "load")
                       (views-test--steps buffer) "a question to load")))
    (emacs-as-harness-test--unload "eah-views-test-kept")))

; UI-152: The question before the running Emacs is changed, "it goes to the first line of the question, and does nothing else"
(deftest views-decide-nothing-by-the-status-line ()
  (views-test--call-asking
   (lambda (buffer request _)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (with-current-buffer buffer
       (setq header-line-format "● asking   C-c C-c approve"))
     (views-test--press "C-c C-c")
     ; UI-152: The question before the running Emacs is changed, "does nothing else"
     (assert-equal (list 70 t t)
                   (with-current-buffer buffer
                     (list (default-value 'eah-views-test-asked)
                           (and (views-test--asks) t)
                           (and (emacs-as-harness-views--change-at (point)) t)))
                   "the press goes to the question"))))

; UI-152: The question before the running Emacs is changed, "A key pressed before the last step was drawn is no further press"
; A text that grows, in an ordinary Emacs Buffer, A new header line is drawn with nothing else changed
(deftest views-do-nothing-but-the-status-line-as-the-sign-moves ()
  (let ((now 100.1))
    (views-test--at now
      (views-test--call-asking
       (lambda (buffer request _)
         (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
         (select-window (get-buffer-window buffer))
         (set-buffer buffer)
         (goto-char (point-max))
         (insert "draft")
         (push-mark (- (point) 2) t t)
         (let ((other (views-test--beside 'running))
               (called nil))
           (setq emacs-as-harness-views--waiting 'before)
           (let ((here (lambda ()
                         (list (eq (selected-window) (get-buffer-window buffer))
                               (point) (mark) (region-active-p) (window-start)
                               (buffer-string)
                               emacs-as-harness-views--start-seen
                               emacs-as-harness-views--end-seen
                               emacs-as-harness-views--waiting
                               (views-test--header)))))
             (let ((before (funcall here)))
               (setq now 100.3)
               (cl-letf (((symbol-function 'input-pending-p) (lambda (&rest _) t))
                         ((symbol-function 'redisplay)
                          (lambda (&rest _) (push 'redisplay called)))
                         ((symbol-function 'read-event)
                          (lambda (&rest _) (push 'read called)))
                         ((symbol-function 'sit-for)
                          (lambda (&rest _) (push 'wait called)))
                         ((symbol-function 'accept-process-output)
                          (lambda (&rest _) (push 'wait called))))
                 (views-test--tick))
               ; UI-173: The view of one Conversation, case 5
               (assert-equal "⠙ running" (views-test--header other)
                             "the sign moves")
               ; UI-152: The question before the running Emacs is changed, "A key pressed before the last step was drawn is no further press"
               (assert-equal (list before nil) (list (funcall here) called)
                             "and nothing else happens")))))))))

; UI-173: The view of one Conversation, case 5, "with a sign that moves"
(deftest views-run-a-timer-only-while-a-sign-is-to-move ()
  (views-test--call
   (lambda (buffer request conversation)
     (let ((session-id (emacs-as-harness--conversation-session-id conversation))
           (status (lambda () (nth 3 (funcall request))))
           (count (lambda () (views-test--tick) (views-test--timers))))
       ; UI-173: The view of one Conversation, case 5
       (assert-equal 1 (views-test--timers) "running")
       (let ((other (views-test--beside 'running)))
         ; UI-173: The view of one Conversation, case 5
         (assert-equal 1 (funcall count) "one for two")
         (views-test--answer (funcall request) "Done.")
         ; UI-173: The view of one Conversation, case 5
         (assert-equal 1 (funcall count) "the other still runs")
         (with-current-buffer other
           (emacs-as-harness-views--update
            (list :status 'waiting :shown '(("user" . "q")))))
         ; UI-173: The view of one Conversation, case 5
         (assert-equal 0 (funcall count) "both have their answer"))
       (delete-other-windows (get-buffer-window buffer))
       (emacs-as-harness-send-message session-id "Again")
       ; UI-173: The view of one Conversation, case 5
       (assert-equal 1 (funcall count) "running again")
       (funcall (funcall status) 'asking)
       ; UI-173: The view of one Conversation, case 5
       (assert-equal 0 (funcall count) "it asks")
       (funcall (funcall status) 'running)
       ; UI-173: The view of one Conversation, case 5
       (assert-equal 1 (funcall count) "and runs on")
       (emacs-as-harness-stop-conversation session-id)
       ; UI-173: The view of one Conversation, case 5
       (assert-equal 0 (funcall count) "stopped")
       (emacs-as-harness-send-message session-id "Once more")
       (switch-to-buffer "*scratch*")
       ; UI-173: The view of one Conversation, case 5
       (assert-equal 0 (funcall count) "in no window")
       (switch-to-buffer buffer)
       ; A text that grows, in an ordinary Emacs Buffer, A header line that changes by a timer
       (run-hook-with-args 'window-buffer-change-functions (selected-window))
       ; UI-173: The view of one Conversation, case 5
       (assert-equal 1 (funcall count) "shown again")
       (kill-buffer buffer)
       ; UI-173: The view of one Conversation, case 5
       (assert-equal 0 (funcall count) "killed")))))

; UI-173: The view of one Conversation, case 5
(deftest views-end-the-timer-where-moving-a-sign-fails ()
  (views-test--call
   (lambda (_ _ _)
     (let ((said nil))
       (cl-letf (((symbol-function 'char-displayable-p)
                  (lambda (_) (error "No font")))
                 ((symbol-function 'message)
                  (lambda (format &rest arguments)
                    (push (apply #'format format arguments) said))))
         (views-test--tick)
         (views-test--tick))
       ; UI-173: The view of one Conversation, case 5
       (assert-equal (list 0 1) (list (views-test--timers) (length said))
                     "it is told once, and no timer is left")))))

; UI-173: The view of one Conversation, "Once the answer to a message is there"
; UI-152: The question before the running Emacs is changed, "under the request"
(deftest views-fold-an-earlier-turn-as-a-question-comes ()
  (let* ((u views-test--u) (a views-test--a) (l1 views-test--l1) (l2 views-test--l2)
         (c views-test--c))
    (views-test--in-view
     (lambda ()
       (views-test--hold (list u l1 l2))
       (views-test--hold (list u l1 l2 a '("user" . "q2") c)
                         (views-test--question-of "70"))
       (let ((lines (views-test--in-sight)))
         ; UI-173: The view of one Conversation, "Once the answer to a message is there"
         (assert-equal
          '(("You" "q1" "▸ 2 Tools used" "Assistant" "done" "You" "q2"
             "set_variable v")
            t)
          (list (seq-take lines 8) (and (member "Change this Emacs?" lines) t))
          "the earlier turn folds, and the question stands"))))))

; UI-173: The view of one Conversation, "Once the answer to a message is there"
(deftest views-fold-nothing-before-a-message-that-is-written-is-there ()
  (let ((shown (list views-test--u views-test--l1 views-test--l2 views-test--a)))
    (views-test--in-view
     (lambda ()
       (emacs-as-harness-views--update (list :status 'running :shown shown))
       (assert-equal nil (member "▸ 2 Tools used" (views-test--in-sight))
                     "while it is written, the lines stand")
       (emacs-as-harness-views--update (list :status 'waiting :shown shown))
       (assert-equal t (and (member "▸ 2 Tools used" (views-test--in-sight)) t)
                     "they fold with the answer")))))

; UI-173: The view of one Conversation, "TAB with point on that line opens and closes it"
; UI-43: The reply where a transcript cannot be written
(deftest views-keep-a-fold-open-as-a-reply-of-the-harness-comes ()
  (let ((shown (list views-test--u views-test--l1 views-test--l2 views-test--a)))
    (views-test--in-view
     (lambda ()
       (views-test--hold shown)
       (goto-char (views-test--on-line "▸ 2 Tools used"))
       (execute-kbd-macro (kbd "TAB"))
       (views-test--hold
        (append shown '("The transcript cannot be written, and lacks what came last: x.org.")))
       ; UI-173: The view of one Conversation, "TAB with point on that line opens and closes it"
       (assert-equal "▾ 2 Tools used" (nth 2 (views-test--in-sight))
                     "it stays open")))))

; UI-173: The view of one Conversation, case 5, "with a sign that moves"
; A text that grows, in an ordinary Emacs Buffer, A header line that changes by a timer
(deftest views-start-the-timer-anew-where-it-was-cancelled ()
  (views-test--call
   (lambda (_ request _)
     ; A header line that changes by a timer
     (cancel-function-timers #'emacs-as-harness-views--move)
     (funcall (nth 3 (funcall request)) 'asking)
     (funcall (nth 3 (funcall request)) 'running)
     ; UI-173: The view of one Conversation, case 5
     (assert-equal 1 (views-test--timers) "the sign moves again"))))

; UI-173: The view of one Conversation, case 5, "with a sign that moves"
; A text that grows, in an ordinary Emacs Buffer, A header line that changes by a timer
(deftest views-move-the-sign-of-a-view-on-another-frame ()
  (views-test--call
   (lambda (buffer _ _)
     (let* ((pty (make-process :name "views-pty" :command '("sleep" "60")
                               :connection-type 'pty :noquery t))
            (frame nil))
       (unwind-protect
           (progn
             (setq frame (make-frame (list '(window-system . nil)
                                           (cons 'tty (process-tty-name pty))
                                           '(tty-type . "vt100"))))
             (switch-to-buffer "*scratch*")
             (set-window-buffer (frame-selected-window frame) buffer)
             (views-test--tick)
             ; UI-173: The view of one Conversation, case 5
             (assert-equal 1 (views-test--timers) "its sign still moves"))
         (when frame
           (delete-frame frame))
         (delete-process pty))))))

; UI-173: The view of one Conversation, case 6 and its examples
; IO-153: What an Extension can do with a Conversation, Each field: context-used and context-total
(deftest views-say-how-much-of-the-context-the-conversation-takes-up ()
  (with-temp-buffer
    (emacs-as-harness-views-mode)
    (setq-local emacs-as-harness-view-session-id "ses_x")
    (let ((emacs-as-harness-views--trying nil)
          (emacs-as-harness-views--sent (list (cons "ses_x" 986.1)))
          (emacs-as-harness-views--timer nil))
      (views-test--at 1000.1
        (pcase-dolist (`(,status ,used ,total ,expected)
                       '((waiting nil nil "waiting")
                         (waiting nil 524288 "waiting")
                         (waiting 950 nil "waiting   950")
                         (waiting 1500 nil "waiting   1.5k")
                         (waiting 18204 nil "waiting   18k")
                         (waiting 18204 524288 "waiting   18k of 524k")
                         (waiting 1000000 1048576 "waiting   1M of 1M")
                         (waiting 950 1500000 "waiting   950 of 1.5M")
                         (waiting 18204 1000000000 "waiting   18k of 1000M")
                         (running 18204 524288 "⠋ running 0:14   18k of 524k")
                         (failed 18204 524288 "failed   18k of 524k")
                         (asking 18204 524288 "asking   18k of 524k")))
          (emacs-as-harness-views--update
           (list :status status :shown '(("user" . "q"))
                 :context-used used :context-total total))
          ; UI-173: The view of one Conversation, case 6
          (assert-equal expected (views-test--header)
                        (format "%s, %s of %s" status used total))))))
  (views-test--call
   (lambda (buffer request _)
     (setq emacs-as-harness--context-lengths
           (list (cons (cons views-test--endpoint "test-model") 524288)))
     (funcall (nth 1 (funcall request)) "Done." nil 18204)
     ; UI-173: The view of one Conversation, case 6
     (assert-equal "waiting   18k of 524k" (views-test--header buffer)
                   "a view says it once an answer has come")))
  (views-test--call-asking
   (lambda (buffer request conversation)
     (setf (emacs-as-harness--conversation-used conversation) 18204)
     (views-test--ask (funcall request) (views-test--set-call "call_1" "80"))
     (setf (emacs-as-harness--conversation-used conversation) 18204)
     (with-current-buffer buffer
       (emacs-as-harness-views--update
        (emacs-as-harness-conversation
         (emacs-as-harness--conversation-session-id conversation))))
     ; UI-173: The view of one Conversation, cases 6 and 7
     (assert-equal "● asking   C-c C-c go to the question   18k"
                   (views-test--header buffer)
                   "it stands after the next step"))))

; UI-173: The view of one Conversation, "The directory of that buffer"
; IO-153: What an Extension can do with a Conversation, Each field: root and worktree
(deftest views-are-in-the-directory-of-their-conversation ()
  (let ((now (list :status 'waiting :shown '(("user" . "hi")) :root "/made-up/project/"))
        (emacs-as-harness-views--views nil)
        (emacs-as-harness-views--sent nil)
        (buffers (buffer-list))
        (seen nil))
    (cl-letf (((symbol-function 'emacs-as-harness-conversation) (lambda (_) now))
              ; IO-153: What an Extension can do with a Conversation, Each field: directory
              ((symbol-function 'emacs-as-harness-view-directory)
               (lambda (_) (file-name-as-directory
                            (or (plist-get now :worktree) (plist-get now :root))))))
      (unwind-protect
          (save-window-excursion
            (let ((default-directory "/elsewhere/"))
              (emacs-as-harness-views-open "ses_dir"))
            (let ((view (cdr (assoc "ses_dir" emacs-as-harness-views--views))))
              (push (buffer-local-value 'default-directory view) seen)
              (setq now (append (list :worktree "/made-up/tree") now))
              (emacs-as-harness-views--follow '(:type message :session-id "ses_dir"))
              (push (buffer-local-value 'default-directory view) seen)
              (kill-buffer view))
            (let ((default-directory "/elsewhere/"))
              (emacs-as-harness-views-open "ses_dir"))
            (push (buffer-local-value
                   'default-directory
                   (cdr (assoc "ses_dir" emacs-as-harness-views--views)))
                  seen))
        (dolist (buffer (seq-difference (buffer-list) buffers))
          (kill-buffer buffer))))
    (assert-equal '("/made-up/project/" "/made-up/tree/" "/made-up/tree/")
                  (nreverse seen))))

; IO-134: The form of an entry in the list of providers, Each field: key-function
; DD-25: Conversation status, asking and running
(deftest views-a-key-function-that-asks-stays-on-this-machine ()
  (let ((views-test--posts t)
        (seen nil))
    (views-test--call
     (lambda (view _ conversation)
       (with-current-buffer view
         (emacs-as-harness-stop-conversation)
         (setf (emacs-as-harness--conversation-provider conversation)
               (list "work" :endpoint views-test--endpoint :model "test-model"
                     :key-function
                     (lambda ()
                       (push default-directory seen)
                       ; IO-134: The form of an entry in the list of providers, Each field: key-function
                       (run-hooks 'minibuffer-setup-hook)
                       (push (emacs-as-harness--conversation-status conversation)
                             seen)
                       (run-hooks 'minibuffer-exit-hook)
                       (push default-directory seen)
                       (concat "sk-made-" "up"))))
         (emacs-as-harness-send-message
          (emacs-as-harness--conversation-session-id conversation) "Again"))))
    (assert-equal '("/" asking "/") (nreverse seen))))

; IO-133: The events an Extension can follow, the paragraph on the writer
(deftest views-an-event-is-followed-on-this-machine ()
  (let* ((asked nil)
         (handler nil)
         (text '(expand-file-name file-name-directory file-name-nondirectory
                 file-name-as-directory directory-file-name
                 abbreviate-file-name substitute-in-file-name
                 unhandled-file-name-directory))
         (gone (file-name-as-directory (make-temp-file "gone-" t)))
         (conversation (make-emacs-as-harness--conversation
                        :session-id "ses_far" :root "/ssh:nowhere.invalid:/p/"
                        :status 'waiting :transcript "/made-up/t.org")))
    (delete-directory gone)
    (setq handler
          (lambda (operation &rest arguments)
            (cond
             ((eq operation 'file-remote-p) "/ssh:nowhere.invalid:")
             ((not (memq operation text)) (push operation asked) nil)
             (t (let ((inhibit-file-name-handlers
                       (cons handler (and (eq inhibit-file-name-operation operation)
                                          inhibit-file-name-handlers)))
                      (inhibit-file-name-operation operation))
                  (apply operation arguments))))))
    (let ((file-name-handler-alist
           (list (cons "\\`/ssh:nowhere" handler))))
      (dolist (directory (list "/ssh:nowhere.invalid:/p/" gone))
        (with-temp-buffer
          (setq default-directory directory)
          (let* ((view (current-buffer))
                 (seen nil)
                 (emacs-as-harness-event-functions
                  (list (lambda (_)
                          (push (list (eq (current-buffer) view) default-directory
                                      (shell-command-to-string "echo made"))
                                seen)
                          (setq default-directory temporary-file-directory))
                        (lambda (_) (push default-directory seen)))))
            (emacs-as-harness--tell conversation 'status)
            (assert-equal '((t "/" "made\n") "/") (last (nreverse seen) 2)
                          (format "from a view in %s" directory))
            (assert-equal directory default-directory
                          "what the first set is not left in the view")))))
    (assert-equal nil (delete-dups asked)
                  "nothing is asked of the other machine")))

; IO-153: What an Extension can do with a Conversation, Each field: view
; IO-133: The events an Extension can follow
(deftest views-unloaded-follows-nothing ()
  (assert-equal
   "nil"
   (with-temp-buffer
     (apply #'call-process
            (expand-file-name invocation-name invocation-directory)
            nil '(t nil) nil "-Q" "--batch"
            (append
             (mapcan (lambda (directory) (list "-L" directory))
                     (copy-sequence load-path))
             (list "--eval"
                   (prin1-to-string
                    '(progn
                       (require 'emacs-as-harness-views)
                       (unload-feature 'emacs-as-harness-views t)
                       (prin1
                        (seq-filter
                         (lambda (hook)
                           (seq-some
                            (lambda (function)
                              (and (symbolp function)
                                   (string-prefix-p "emacs-as-harness-views"
                                                    (symbol-name function))))
                            (default-value hook)))
                         '(emacs-as-harness-event-functions post-command-hook pre-redisplay-functions kill-emacs-query-functions))))))))
     (buffer-string))))

; IO-133: The events an Extension can follow, the paragraph on the writer
; UI-173: The view of one Conversation, "The directory of that buffer"
(deftest views-an-event-leaves-a-view-the-directory-it-sets ()
  (let ((now (list :status 'waiting :shown '(("user" . "hi"))
                   :worktree "/made-up/tree" :root "/made-up/project/"))
        (emacs-as-harness-views--views nil)
        (emacs-as-harness-views--sent nil)
        (emacs-as-harness-event-functions (list #'emacs-as-harness-views--follow))
        (buffers (buffer-list)))
    (cl-letf (((symbol-function 'emacs-as-harness-conversation) (lambda (_) now))
              ; IO-153: What an Extension can do with a Conversation, Each field: directory
              ((symbol-function 'emacs-as-harness-view-directory)
               (lambda (_) (file-name-as-directory
                            (or (plist-get now :worktree) (plist-get now :root))))))
      (unwind-protect
          (save-window-excursion
            (emacs-as-harness-views-open "ses_dir")
            (with-current-buffer (cdr (assoc "ses_dir" emacs-as-harness-views--views))
              (assert-equal "/made-up/tree/" default-directory)
              (setq now (plist-put (copy-sequence now) :worktree nil))
              (emacs-as-harness--tell
               (make-emacs-as-harness--conversation
                :session-id "ses_dir" :root "/made-up/project/" :status 'waiting
                :transcript "/made-up/t.org")
               'status)
              (assert-equal "/made-up/project/" default-directory)))
        (dolist (buffer (seq-difference (buffer-list) buffers))
          (kill-buffer buffer))))))

; UI-173: The view of one Conversation, "opening the view asks another machine for nothing"
(deftest views-look-on-no-other-machine-for-their-directory ()
  (let* ((asked nil)
         (handler nil)
         (emacs-as-harness-views--views nil)
         (emacs-as-harness-views--sent nil)
         (buffers (buffer-list))
         (directory nil)
         (processes (process-list))
         (emacs-as-harness--conversations
          (list (cons "ses_far" (make-emacs-as-harness--conversation
                                 :session-id "ses_far"
                                 :root "/ssh:nowhere.invalid:/proj/")))))
    (setq handler
          (lambda (operation &rest arguments)
            (push operation asked)
            (let ((inhibit-file-name-handlers
                   (cons handler (and (eq inhibit-file-name-operation operation)
                                      inhibit-file-name-handlers)))
                  (inhibit-file-name-operation operation))
              (apply operation arguments))))
    (cl-letf (((symbol-function 'emacs-as-harness-conversation)
               (lambda (_) (list :status 'waiting :shown '(("user" . "hi"))
                                 :root "/ssh:nowhere.invalid:/proj/"))))
      (unwind-protect
          (save-window-excursion
            (let ((file-name-handler-alist
                   (cons (cons "\\`/ssh:nowhere" handler) file-name-handler-alist)))
              (emacs-as-harness-views-open "ses_far")
              (setq directory
                    (buffer-local-value
                     'default-directory
                     (cdr (assoc "ses_far" emacs-as-harness-views--views))))))
        (dolist (buffer (seq-difference (buffer-list) buffers))
          (kill-buffer buffer))))
    (assert-equal "/ssh:nowhere.invalid:/proj/" directory)
    (assert-equal nil (seq-difference (process-list) processes) "no connection")
    (assert-equal nil (seq-intersection
                       asked '(file-exists-p file-directory-p file-truename
                               file-attributes file-readable-p file-symlink-p
                               file-modes insert-file-contents directory-files
                               access-file file-accessible-directory-p))
                  "nothing that looks at a file is asked of the other machine")))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(defconst views-test--method
  '("madeup" (tramp-login-program "made-up-login") (tramp-login-args (("%h")))
    (tramp-remote-shell "/bin/sh"))
  "A Tramp method that stands in for a machine.")

(defun views-test--call-far (root function)
  "Call FUNCTION with what tells how often a connection was asked for, while
a Conversation \"ses_far\" is open for the Project at ROOT, on a made-up machine."
  (require 'tramp-sh)
  (let* ((tramp-methods (cons views-test--method tramp-methods))
         (emacs-as-harness-views--views nil)
         (emacs-as-harness-views--sent nil)
         (buffers (buffer-list))
         (asked 0)
         (emacs-as-harness--conversations
          (list (cons "ses_far"
                      (make-emacs-as-harness--conversation
                       :session-id "ses_far" :root root :status 'waiting
                       :messages '(((role . "user") (content . "hi"))))))))
    (unwind-protect
        (save-window-excursion
          (with-fake tramp-maybe-open-connection
              (lambda (&rest _)
                (setq asked (1+ asked))
                (signal 'file-error '("No connection is made in a test")))
            (funcall function (lambda () asked))))
      (dolist (buffer (seq-difference (buffer-list) buffers))
        (kill-buffer buffer)))))

; UI-173: The view of one Conversation, "opening the view asks another machine for nothing"
; IO-153: What an Extension can do with a Conversation, Each field: root and worktree
(deftest views-ask-another-machine-nothing-after-a-command ()
  (let ((root "/madeup:nowhere.invalid:~/proj/"))
    (views-test--call-far
     root
     (lambda (asked)
       (emacs-as-harness-views-open "ses_far")
       (with-current-buffer (cdr (assoc "ses_far" emacs-as-harness-views--views))
         (run-hooks 'post-command-hook)
         (emacs-as-harness-views--follow '(:type message :session-id "ses_far"))
         (emacs-as-harness-views--follow '(:type writing :session-id "ses_far"))
         (assert-equal 0 (funcall asked) "no connection is asked for")
         (assert-equal root default-directory)
         (assert-equal t (and (member "hi" (views-test--lines (current-buffer))) t)))
       (let ((read (emacs-as-harness-conversation "ses_far")))
         (assert-equal (list root nil)
                       (list (plist-get read :root) (plist-get read :worktree))
                       "the root as it is written there")
         (assert-equal 0 (funcall asked) "no connection is asked for"))))))

; UI-173: The view of one Conversation, "opening the view asks another machine for nothing"
; IO-153: What an Extension can do with a Conversation, Each field: worktree
(deftest views-take-no-folder-of-this-machine-for-the-worktree-of-a-remote-home ()
  (let* ((home (file-name-as-directory (make-temp-file "views-home-" t)))
         (process-environment (cons (concat "HOME=" (directory-file-name home))
                                    process-environment))
         (abbreviated-home-dir nil))
    (unwind-protect
        (progn
          (make-directory (expand-file-name ".git" home))
          (views-test--call-far
           "/madeup:nowhere.invalid:~"
           (lambda (asked)
             (assert-equal nil (plist-get (emacs-as-harness-conversation "ses_far")
                                          :worktree))
             (assert-equal 0 (funcall asked) "no connection is asked for"))))
      (delete-directory home t))))

; UI-103: The command that forks a Conversation, its words
(deftest views-fork-the-conversation-a-review-shows ()
  (let ((forked nil))
    (with-temp-buffer
      ; IO-146: OpenAI-style raw API interaction messages, Each field: buffers
      (setq emacs-as-harness--shows-session-id "ses_reviewed")
      (with-fake emacs-as-harness-fork--at
          (lambda (session-id answers) (setq forked (list session-id answers)))
        (call-interactively 'emacs-as-harness-fork-conversation)))
    (assert-equal '("ses_reviewed" nil) forked)))

(defun views-test--artifact-call (id title table &optional chart text)
  "The JSON of a Tool call ID that shows TABLE under TITLE."
  (json-serialize
   `((id . ,id) (type . "function")
     (function . ((name . "show_artifact")
                  (arguments . ,(decode-coding-string
                                 (json-serialize
                                  `((title . ,title) (table . ,table)
                                    ,@(and chart `((chart . ,chart)))
                                    ,@(and text `((text . ,text)))))
                                 'utf-8)))))))

(defconst views-test--lines-table "File | Lines\nrecipes.el | 412\nimport.el | 151\nREADME.md | 87")

(defun views-test--show (request &rest calls)
  "Give REQUEST an answer of CALLS, and wait for the request that follows."
  (let ((before (funcall request)))
    (views-test--answer before nil (concat "[" (string-join calls ",") "]"))
    ; A test waits for an asynchronous answer
    (doubles-run-until (lambda () (not (eq (funcall request) before)))
                       "the request that follows" 5))
  (views-test--redisplay))

(defun views-test--artifacts ()
  "The Buffers that show an Artifact."
  (seq-filter (lambda (buffer)
                (eq (buffer-local-value 'major-mode buffer) 'emacs-as-harness-artifacts-mode))
              (buffer-list)))

(defun views-test--windows ()
  "The titles of what the windows show: an Artifact's first line, or a name."
  (sort (mapcar (lambda (window)
                  (with-current-buffer (window-buffer window)
                    (cond ((eq major-mode 'emacs-as-harness-artifacts-mode)
                           (save-excursion (goto-char (point-min))
                                           (buffer-substring-no-properties (point) (pos-eol))))
                          (emacs-as-harness-view-session-id 'view)
                          (t 'other))))
                (window-list nil 'no-minibuffer))
        (lambda (one other) (and (eq one 'view) (not (eq other 'view))))))

(defun views-test--artifact-text (buffer)
  "The line at the top of the Artifact in BUFFER, then its text."
  (with-current-buffer buffer
    (cons (string-replace "%%" "%" (substring-no-properties header-line-format))
          (buffer-substring-no-properties (point-min) (point-max)))))

(defmacro views-test--at-width (width &rest body)
  "Do BODY with each Artifact as wide as WIDTH, in a frame that shows blocks."
  (declare (indent 1))
  `(cl-letf (((symbol-function 'emacs-as-harness-artifacts--width) (lambda () ,width))
             ((symbol-function 'char-displayable-p) (lambda (_) t)))
     ,@body))

; UI-173: The view of one Conversation, case 15 and "Four kinds of line do not fold"
; UI-166: The Artifact of a table or a chart, "RET on its line in the view opens it" and "RET in it goes to the field"
(deftest views-show-a-line-for-an-artifact-and-open-it-from-there ()
  (views-test--call
   (lambda (buffer request _)
     (delete-other-windows)
     (views-test--show request
                       (views-test--describe-call)
                       (views-test--artifact-call "call_1" "Sizes" "a | n\nx | 1")
                       (views-test--describe-call))
     (views-test--show request (views-test--artifact-call "call_2" "Sizes" "a | n\ny | 2"))
     (views-test--answer (funcall request) "Done")
     ; UI-173: The view of one Conversation, "Once the answer to a message is there"
     (assert-equal '("describe_key C-c c" "show_artifact Sizes   RET opens it"
                     "describe_key C-c c" "show_artifact Sizes   RET opens it")
                   (seq-filter (lambda (line) (string-match-p "describe_key\\|show_artifact" line))
                               (cdr (views-test--lines buffer)))
                   "no line of an Artifact folds")
     (assert-equal '(view "Sizes") (views-test--windows))
     (select-window (get-buffer-window buffer))
     (goto-char (point-min))
     (search-forward "show_artifact")
     (views-test--press "RET")
     ; UI-166: The Artifact of a table or a chart, "RET on its line in the view opens it, and goes to it"
     (assert-equal t (with-current-buffer (window-buffer)
                       (and (string-search "\nx   1\n" (buffer-string)) t))
                   "the earlier one of the title")
     (assert-equal '(view "Sizes") (views-test--windows))
     (assert-equal 1 (length (views-test--artifacts)) "one Buffer for a title")
     (views-test--press "RET")
     (assert-equal (list buffer t)
                   (list (window-buffer) (= (point) (point-max))))
     (goto-char (point-min))
     (search-forward "show_artifact")
     (search-forward "show_artifact")
     (views-test--press "RET")
     (assert-equal t (with-current-buffer (window-buffer)
                       (and (string-search "\ny   2\n" (buffer-string)) t))
                   "the later one")
     (views-test--press "q")
     (assert-equal '(nil (view)) (list (views-test--artifacts) (views-test--windows)))
     ; UI-166: The Artifact of a table or a chart, "RET in it goes to the field of the Conversation's view, which it opens where it was closed"
     (views-test--press "RET")
     (kill-buffer buffer)
     (views-test--press "RET")
     (with-current-buffer (window-buffer)
       (assert-equal '(t t) (list (and emacs-as-harness-view-session-id t)
                                  (= (window-point) (point-max))))))))

; UI-166: The Artifact of a table or a chart, its words and Example, in a terminal
; SG-4: Colours of an Artifact, Recommended
(deftest views-draw-an-artifact-of-characters ()
  (views-test--call
   (lambda (buffer request conversation)
     (views-test--at-width 50
       (views-test--show request (views-test--artifact-call
                                  "call_1" "Lines in each file" views-test--lines-table "bars")))
     (let ((artifact (car (views-test--artifacts))))
       (assert-equal
        (cons "Shown by the model   RET Conversation · C-x C-s save · q close   Inspect this project"
              (concat "Lines in each file\n\n"
                      "recipes.el  " (make-string 32 ?█) " 412\n"
                      "import.el   " (make-string 11 ?█) "▊ 151\n"
                      "README.md   " (make-string 6 ?█) "▊ 87\n\n"
                      "File         Lines\n"
                      "──────────   ─────\n"
                      "recipes.el     412\n"
                      "import.el      151\n"
                      "README.md       87\n"))
        (views-test--artifact-text artifact))
       (assert-equal (format "Artifact: Lines in each file (%s)"
                             (emacs-as-harness--conversation-session-id conversation))
                     (buffer-name artifact))
       (assert-equal (buffer-local-value 'default-directory buffer)
                     (buffer-local-value 'default-directory artifact))
       (with-current-buffer artifact
         (assert-equal '(t t left-to-right)
                       (list buffer-read-only truncate-lines bidi-paragraph-direction))
         (goto-char (point-min))
         (assert-equal 'bold (get-text-property (point) 'face) "the title")
         (search-forward "█")
         (assert-equal 'emacs-as-harness-series-1 (get-text-property (1- (point)) 'face))
         (search-forward "412")
         (assert-equal 'shadow (get-text-property (1- (point)) 'face))
         (search-forward "File")
         (assert-equal 'bold (get-text-property (1- (point)) 'face))
         (search-forward "──")
         (assert-equal 'shadow (get-text-property (1- (point)) 'face))
         ; UI-166: The Artifact of a table or a chart, "is as wide as the window, also where that changes"
         (search-forward "import.el")
         (switch-to-buffer artifact)
         (set-window-point (selected-window) (point))
         (views-test--at-width 30
           (emacs-as-harness-artifacts--resize))
         (goto-char (window-point))
         (assert-equal "import.el      151"
                       (buffer-substring-no-properties (pos-bol) (pos-eol))
                       "point stays in its row")
         (assert-equal t (and (string-search (concat "recipes.…  " (make-string 13 ?█) " 412") (buffer-string)) t)
                       (buffer-string))))
     (switch-to-buffer buffer)
     (views-test--at-width 24
       (views-test--show request (views-test--artifact-call "call_2" "Below" "a | n\nx | -10\ny | 10" "bars")))
     (assert-equal (concat "Below\n\n"
                           "x  ████████ -10\n"
                           "y          ███████▌ 10\n\n"
                           "a     n\n─   ───\nx   -10\ny    10\n")
                   (cdr (views-test--artifact-text (car (views-test--artifacts)))))
     (views-test--at-width 24
       (views-test--show request (views-test--artifact-call "call_3" "Two" "f | a | b\nx | 2 | 4" "bars")))
     (assert-equal (concat "Two\n\na   b\n\n"
                           "x  ████████▌ 2\n"
                           "   █████████████████ 4\n\n"
                           "f   a   b\n─   ─   ─\nx   2   4\n")
                   (cdr (views-test--artifact-text (car (views-test--artifacts)))))
     (views-test--at-width 18
       (views-test--show request (views-test--artifact-call "call_4" "Course" "w | n\nm | 0\nt | \nf | 10" "line")))
     (assert-equal (concat "Course\n\n"
                           "10 │           •\n"
                           (apply #'concat (make-list 10 "   │\n"))
                           " 0 │ •\n"
                           "     m         f\n\n"
                           "w    n\n─   ──\nm    0\nt\nf   10\n")
                   (replace-regexp-in-string
                    " +$" "" (cdr (views-test--artifact-text (car (views-test--artifacts))))))
     ; UI-166: The Artifact of a table or a chart, "made of characters": one scale above 0 and below
     (views-test--at-width 46
       (views-test--show request (views-test--artifact-call
                                  "call_6" "Both sides" "a | n\nx | 50.17\ny | -50.25" "bars")))
     (let ((lengths (with-current-buffer (seq-find (lambda (artifact)
                                                     (string-search "Both" (buffer-name artifact)))
                                                   (views-test--artifacts))
                      (mapcar (lambda (row)
                                (goto-char (point-min))
                                (re-search-forward (concat "^" row "  +\\([█▏▎▍▌▋▊▉]+\\)"))
                                (length (match-string 1)))
                              '("x" "y")))))
       (assert-equal t (<= (abs (- (car lengths) (cadr lengths))) 1) lengths))
     ; SG-4: Colours of an Artifact, "a colour of its own", also where no colour is seen
     (views-test--at-width 18
       (views-test--show request (views-test--artifact-call
                                  "call_7" "Courses" "w | a | b\nm | 0 | 10\nf | 10 | 0" "line")))
     (assert-equal (concat "Courses\n\n• a   + b\n\n"
                           "10 │ +         •\n"
                           "   │  +       •\n"
                           "   │   +     •\n"
                           "   │    +   •\n"
                           "   │     + •\n"
                           "   │\n"
                           "   │      +\n"
                           "   │     • +\n"
                           "   │    •   +\n"
                           "   │   •     +\n"
                           "   │  •       +\n"
                           " 0 │ •         +\n"
                           "     m         f\n\n")
                   (replace-regexp-in-string
                    "w .*\\(?:.\\|\n\\)*\\'" ""
                    (replace-regexp-in-string
                     " +$" "" (with-current-buffer
                                  (seq-find (lambda (artifact)
                                              (string-search "Courses" (buffer-name artifact)))
                                            (views-test--artifacts))
                                (buffer-substring-no-properties (point-min) (point-max))))))
          ; UI-166: The Artifact of a table or a chart, "the chart where one was asked for", and the text
     (views-test--at-width 20
       (views-test--show request (views-test--artifact-call "call_5" "No chart" "a | n\nx | 1" nil
                                                            "one two three four five six\nseven")))
     (assert-equal "No chart\n\none two three four\nfive six\nseven\n\na   n\n─   ─\nx   1\n"
                   (cdr (views-test--artifact-text (car (views-test--artifacts))))))))

; BR-92: Nothing in an Artifact is run, its five Examples
(deftest views-run-nothing-of-an-artifact ()
  (let ((views-test--message "Which is %b?")
        (kept (make-temp-file "views-kept-"))
        (fetched nil))
    (unwind-protect
        (views-test--call
         (lambda (buffer request conversation)
           (let ((root (file-name-directory (emacs-as-harness--conversation-transcript conversation)))
                 (files nil))
             (cl-letf (((symbol-function 'url-retrieve) (lambda (&rest _) (setq fetched t)))
                       ((symbol-function 'make-network-process) (lambda (&rest _) (setq fetched t))))
               (views-test--show
                request
                (views-test--artifact-call
                 "call_1" "Lines in each file"
                 (format "a | b\n(delete-file \"%s\") | x\u202ey\tz\nשלום | 1" kept) nil
                 "<img src=\"https://example.com/a.png\">\nApprove \u202ewith C-c C-c."))
               (setq files (directory-files root))
               (let ((artifact (car (views-test--artifacts))))
                 (with-current-buffer artifact
                   ; BR-92: Nothing in an Artifact is run, Examples 1 and 2
                   (dolist (words (list (format "(delete-file \"%s\")" kept)
                                        "<img src=\"https://example.com/a.png\">"
                                        (emacs-as-harness-escape-unseen "x\u202ey\tz")
                                        (emacs-as-harness-escape-unseen "\u202ewith" t)
                                        (bidi-string-mark-left-to-right "שלום")))
                     (assert-equal t (and (string-search words (buffer-string)) t) words))
                   (assert-equal '(t nil) (list (file-exists-p kept) fetched))
                   (assert-equal "Shown by the model   RET Conversation · C-x C-s save · q close   Which is %%b?"
                                 (substring-no-properties header-line-format))
                   ; BR-92: Nothing in an Artifact is run, Example 3
                   (assert-equal nil (key-binding (kbd "C-c C-c"))))
                 ; BR-92: Nothing in an Artifact is run, Example 5
                 (call-interactively 'emacs-as-harness-start-conversation)
                 (views-test--show request (views-test--artifact-call
                                            "call_1" "Lines in each file" "a | b\nother | 1"))
                 (assert-equal 2 (length (views-test--artifacts)))
                 (assert-equal t (with-current-buffer artifact
                                   (and (string-search "delete-file" (buffer-string)) t)))
                 ; BR-92: Nothing in an Artifact is run, Example 4
                 (setq files (directory-files root))
                 (mapc #'kill-buffer (views-test--artifacts))
                 (assert-equal files (directory-files root))
                 (assert-equal nil (seq-remove (lambda (file) (string-match-p "\\`\\(?:\\.\\.?\\|ses_.*\\.org\\)\\'" file))
                                               files)))))))
      (delete-file kept))))

; UC-104: Have a Conversation show a table or a chart, Main success scenario step 3 and Extensions 3a and 3b
; UI-166: The Artifact of a table or a chart, "As it is drawn, the harness opens it in another window"
(deftest views-open-an-artifact-beside-the-view-and-nowhere-else ()
  (let ((show (lambda (request id title)
                (views-test--show request (views-test--artifact-call id title "a | n\nx | 1")))))
    (views-test--call
     (lambda (buffer request _)
       (delete-other-windows)
       (views-test--type "h a l f")
       (let ((window (selected-window)))
         (funcall show request "call_1" "One")
         (assert-equal (list window t "half" '(view "One"))
                       (list (selected-window)
                             (with-current-buffer buffer (= (window-point window) (point-max)))
                             (views-test--field-text buffer) (views-test--windows)))
         ; UI-166: The Artifact of a table or a chart, "in that of an earlier Artifact of the Conversation where there is one"
         (funcall show request "call_2" "Two")
         (assert-equal '(view "Two") (views-test--windows))
         (assert-equal 1 (length (views-test--artifacts)))
         ; UI-166: The Artifact of a table or a chart, "q closes it"
         (select-window (get-buffer-window (car (views-test--artifacts))))
         (funcall show request "call_3" "Three")
         (assert-equal '(view "Two") (views-test--windows) "another title, while it is read")
         (funcall show request "call_4" "Two")
         (assert-equal '(view "Two") (views-test--windows) "the same title, drawn anew")
         (views-test--press "q")
         (assert-equal '(view) (views-test--windows)))
       ; UC-104: Have a Conversation show a table or a chart, Extension 3a
       (switch-to-buffer (get-buffer-create "*views-other*"))
       (funcall show request "call_5" "Four")
       (assert-equal '((other) nil) (list (views-test--windows) (views-test--artifacts)))
       (switch-to-buffer buffer)
       (let ((other (split-window)))
         (set-window-buffer other "*views-other*")
         (funcall show request "call_6" "Five")
         (assert-equal '(view "Five") (views-test--windows))
         (with-selected-window other
           (views-test--press "q"))
         (assert-equal '(view other) (views-test--windows) "q puts back what was there")
         (delete-window other))
       (dotimes (n 5)
         (funcall show request (format "call_1%d" n) (format "Of five %d" n)))
       (assert-equal '(view "Of five 4") (views-test--windows))
       (with-selected-window (get-buffer-window (car (views-test--artifacts)))
         (views-test--press "q"))
       (assert-equal '(view) (views-test--windows))))
    (let ((width (frame-width)) (height (frame-height)))
      (unwind-protect
          (progn
            (set-frame-size nil 60 8)
            (views-test--call
             (lambda (buffer request _)
               (delete-other-windows)
               (funcall show request "call_1" "One")
               (assert-equal '(view) (views-test--windows) "a frame too small for two")
               ; UC-104: Have a Conversation show a table or a chart, Success guarantee
               ; BR-93: The model is told the names of the open Buffers with each message, Rule
               (assert-equal nil (views-test--artifacts) "no Buffer is left unseen")
               (goto-char (point-min))
               (search-forward "show_artifact")
               (views-test--press "RET")
               (assert-equal '("One") (views-test--windows) "it opens in the view's window"))))
        (set-frame-size nil width height)))))

; UI-166: The Artifact of a table or a chart, "is as wide as the window, also where that changes"
(deftest views-draw-an-artifact-as-wide-as-its-narrowest-window ()
  (views-test--call
   (lambda (_ request _)
     (delete-other-windows)
     (views-test--show request (views-test--artifact-call "call_1" "Wide" "a | n\nx | 1"))
     (let* ((artifact (car (views-test--artifacts)))
            (window (get-buffer-window artifact)))
       (delete-other-windows window)
       (let ((other (split-window window 20 t)))
         (assert-equal (list artifact artifact t)
                       (list (window-buffer window) (window-buffer other)
                             (< (window-body-width window) (window-body-width other))))
         (with-current-buffer artifact
           (assert-equal (window-body-width window) (emacs-as-harness-artifacts--width))
           ; A test calls what a batch Emacs, which draws nothing, never calls of itself
           (run-hook-with-args 'window-size-change-functions window)
           (assert-equal (window-body-width window) (cdr emacs-as-harness-artifacts--drawn))
           (delete-window window)
           ; Emacs runs this hook, and not the one above, for a window that did not change
           (run-hooks 'window-configuration-change-hook)
           (assert-equal (window-body-width other) (cdr emacs-as-harness-artifacts--drawn))))))))

;;; The chart as a picture

(require 'dom)

(defun views-test--drawing (svg)
  "What libxml reads back of the SVG object, or SVG itself where Emacs has none."
  (with-temp-buffer
    (svg-print svg)
    (if (libxml-available-p)
        (libxml-parse-xml-region (point-min) (point-max))
      svg)))

(defun views-test--drawn-picture (artifact &optional width)
  "The SVG of the picture that stands in the Buffer ARTIFACT, drawn at WIDTH."
  (with-current-buffer artifact
    (when width
      (views-test--at-width width
        (emacs-as-harness-artifacts--resize)))
    (when-let* ((start (text-property-not-all (point-min) (point-max) 'display nil))
                (start (seq-find (lambda (from)
                                   (eq 'image (car-safe (get-text-property from 'display))))
                                 (number-sequence start (1- (point-max))))))
      (plist-get (cdr (get-text-property start 'display)) :data))))

; UI-166: The Artifact of a table or a chart, "In a graphical frame the chart is a picture"
; SG-4: Colours of an Artifact, Recommended
; BR-92: Nothing in an Artifact is run, Rule
(deftest views-picture-has-the-bars-and-lines-of-the-table ()
  (let* ((colours '(:text "#111111" :lines "#222222" :columns ("#333333" "#444444")))
         (bars (views-test--drawing
                (emacs-as-harness-artifacts--picture
                 '(("<&\u0001" "-5" "3") ("y" "10" "")) '(1 2) "bars" 600 200 12 colours)))
         (lines (views-test--drawing
                 (emacs-as-harness-artifacts--picture
                  '(("a" "1" "2") ("b" "2" "3") ("c" "" "4") ("d" "4" "5")) '(1 2) "line" 600 200 12 colours))))
    (assert-equal '(("#333333" "#333333" "#444444") nil nil)
                  (list (sort (mapcar (lambda (node) (dom-attr node 'fill)) (dom-by-tag bars 'rect))
                              #'string<)
                        (dom-by-tag bars 'polyline)
                        (dom-by-tag bars 'circle)))
    ; a run of two, a number alone, and the other column whole
    (assert-equal '((("#333333" . 2) ("#444444" . 4)) ("#333333"))
                  (list (sort (mapcar (lambda (node)
                                        (cons (dom-attr node 'stroke)
                                              (length (split-string (dom-attr node 'points) ", " t))))
                                      (dom-by-tag lines 'polyline))
                              (lambda (one other) (string< (car one) (car other))))
                        (mapcar (lambda (node) (dom-attr node 'fill)) (dom-by-tag lines 'circle))))
    (dolist (drawing (list bars lines))
      (assert-equal '(nil nil nil)
                    (list (dom-by-tag drawing 'image)
                          (dom-search drawing (lambda (node) (dom-attr node 'href)))
                          (dom-search drawing (lambda (node) (dom-attr node 'xlink:href))))))
    (assert-equal t (and (member "<&\\N{U+0001}" (mapcar #'dom-text (dom-by-tag bars 'text))) t))
    (assert-equal '("#111111" "#222222")
                  (sort (delete-dups (mapcar (lambda (node) (dom-attr node 'fill))
                                             (dom-by-tag bars 'text)))
                        #'string<))))

; UI-166: The Artifact of a table or a chart, "in a terminal, or where Emacs shows no SVG, it is made of characters"
; UI-166: The Artifact of a table or a chart, "is as wide as the window, also where that changes"
; SG-4: Colours of an Artifact, "with colours for a light and for a dark background"
(deftest views-put-a-picture-over-the-chart-in-a-graphical-frame ()
  (views-test--call
   (lambda (_ request _)
     (delete-other-windows)
     (let ((graphical nil))
       (cl-letf (((symbol-function 'display-graphic-p) (lambda (&optional _) graphical))
                 ((symbol-function 'image-type-available-p) (lambda (_) t)))
         (views-test--at-width 60
           (views-test--show request (views-test--artifact-call
                                      "call_1" "Seen" "a | n | m\nx | 1 | 2\ny | 3 | 4" "bars")))
         (let* ((artifact (car (views-test--artifacts)))
                (text (with-current-buffer artifact (buffer-string))))
           (assert-equal nil (views-test--drawn-picture artifact) "characters in a terminal")
           (setq graphical t)
           (views-test--at-width 60
             (with-current-buffer artifact
               (emacs-as-harness-artifacts--resize)))
           (let ((picture (views-test--drawn-picture artifact)))
             (assert-equal t (and picture t))
             (with-current-buffer artifact
               (assert-equal (substring-no-properties text)
                             (buffer-substring-no-properties (point-min) (point-max))
                             "the characters stand under the picture")
               (let* ((from (progn (goto-char (point-min)) (search-forward "█") (1- (point))))
                      (to (next-single-property-change from 'display)))
                 (assert-equal '(t nil nil)
                               (list (string-prefix-p "x " (buffer-substring (line-beginning-position) to))
                                     (get-text-property to 'display)
                                     (string-search "a   n" (buffer-substring from to)))
                               "over the chart alone")
                 (assert-equal "\n\na " (buffer-substring-no-properties to (+ to 4)))))
             (assert-equal nil (equal picture (views-test--drawn-picture artifact 30))
                           "another width")
             (setq picture (views-test--drawn-picture artifact 60))
             (deftheme views-test-picture)
             (custom-theme-set-faces 'views-test-picture
                                     '(emacs-as-harness-series-1 ((t :foreground "#123456"))))
             (unwind-protect
                 (progn
                   (views-test--at-width 60
                     (enable-theme 'views-test-picture))
                   (assert-equal t (and (string-search "#123456" (views-test--drawn-picture artifact)) t)
                                 "another theme")
                   (views-test--at-width 60
                     (disable-theme 'views-test-picture))
                   (assert-equal picture (views-test--drawn-picture artifact)))
               (disable-theme 'views-test-picture))
             (setq graphical nil)
             (views-test--at-width 60
               (with-current-buffer artifact
                 (emacs-as-harness-artifacts--resize)))
             (assert-equal nil (views-test--drawn-picture artifact)))))))))

;;; The proportion of the picture

(defmacro views-test--in-a-picture (&rest body)
  "Do BODY with characters of 8 by 16 pixels, and `picture' to draw bars or a line."
  `(cl-letf (((symbol-function 'frame-char-width) (lambda (&optional _) 8))
             ((symbol-function 'frame-char-height) (lambda (&optional _) 16)))
     (cl-flet ((picture (rows &optional kind)
                 (views-test--drawing
                  (emacs-as-harness-artifacts--picture
                   rows '(1) (or kind "bars") 650 200 (* 0.75 (frame-char-height))
                   '(:text "#111111" :lines "#222222" :columns ("#333333")))))
               (number (node attribute)
                 (string-to-number (format "%s" (dom-attr node attribute))))
               (words (drawing colour)
                 (seq-filter (lambda (node) (equal (dom-attr node 'fill) colour))
                             (dom-by-tag drawing 'text))))
       (ignore #'number #'words)
       ,@body)))

; UI-166: The Artifact of a table or a chart, "In a graphical frame the chart is a picture"
(deftest views-picture-draws-bars-from-the-line-of-0-and-in-proportion ()
  (views-test--in-a-picture
   (let* ((drawing (picture '(("a" "-5") ("b" "10"))))
          (bars (seq-sort-by (lambda (bar) (number bar 'x)) #'< (dom-by-tag drawing 'rect)))
          (lines (mapcar (lambda (line) (number line 'y1)) (dom-by-tag drawing 'line)))
          (zero (seq-find (lambda (node) (equal (dom-text node) "0")) (words drawing "#222222")))
          ; the number beside a line stands 0.35 of its size under it
          (at-zero (- (number zero 'y) (* 0.35 (number zero 'font-size)))))
     (pcase-let ((`(,low ,high) bars))
       (assert-equal t (< (abs (- (number low 'y) at-zero)) 0.01) "below 0 hangs from 0")
       (assert-equal t (< (abs (- (+ (number high 'y) (number high 'height)) at-zero)) 0.01)
                     "above 0 stands on it")
       (assert-equal t (< (abs (- (number high 'height) (* 2 (number low 'height)))) 0.01)
                     "twice as high")
       (assert-equal t (and (seq-find (lambda (y) (< (abs (- y (number high 'y))) 0.01)) lines) t)
                     "10 is on its line")))))

; UI-166: The Artifact of a table or a chart, "In a graphical frame the chart is a picture"
(deftest views-picture-has-a-scale-by-steps-and-whole-numbers ()
  (views-test--in-a-picture
   (cl-flet ((scale (rows)
               (mapcar #'dom-text (words (picture rows) "#222222"))))
     (assert-equal '("-5" "0" "5" "10") (scale '(("a" "-3") ("b" "10"))))
     ; the lowest number's line is the foot of the chart, over the names: 1.7 letters from the end
     (assert-equal t (< (abs (- (apply #'max (mapcar (lambda (line) (number line 'y1))
                                                     (dom-by-tag (picture '(("a" "-3") ("b" "10")))
                                                                 'line)))
                                (- 200 (* 1.7 12))))
                        0.01)
                   "the scale begins on a step")
     (assert-equal '("0" "500000" "1000000" "1500000") (scale '(("a" "1500000"))))
     (assert-equal '("0" "0.2" "0.4" "0.6") (scale '(("a" "0.6"))))
     (assert-equal '("0" "1e+19" "2e+19" "3e+19" "4e+19" "5e+19") (scale '(("a" "50000000000000000000"))))
     (assert-equal "1500000" (emacs-as-harness-artifacts--say 1500000.0)))))

; UI-166: The Artifact of a table or a chart, "In a graphical frame the chart is a picture"
(deftest views-picture-names-what-there-is-room-for ()
  (views-test--in-a-picture
   (let ((months '("Jan" "Feb" "Mar" "Apr" "May" "Jun" "Jul" "Aug" "Sep" "Oct" "Nov" "Dec")))
     (assert-equal months
                   (mapcar #'dom-text
                           (words (picture (mapcar (lambda (month) (list month "1")) months))
                                  "#111111")))
     (dolist (kind '("bars" "line"))
       (let ((names (words (picture (cl-loop for n below 50
                                             collect (list (format "day number %d" n) "1"))
                                    kind)
                           "#111111")))
         (assert-equal t (< 1 (length names) 50) kind)
         (cl-flet ((edge (name side)
                     ; where a name of letters 0.6 of their size begins (0) or ends (1)
                     (+ (number name 'x)
                        (* 0.6 (number name 'font-size) (length (dom-text name))
                           (- side (pcase (dom-attr name 'text-anchor)
                                     ("start" 0) ("middle" 0.5) (_ 1)))))))
           (cl-loop for (one other) on names
                    while other
                    do (assert-equal t (<= (edge one 1) (edge other 0))
                                     (format "%s: %s beside %s" kind
                                             (dom-text one) (dom-text other))))))))))

; UI-166: The Artifact of a table or a chart, "In a graphical frame the chart is a picture"
(deftest views-picture-gives-capitals-more-room ()
  (views-test--in-a-picture
   (dolist (kind '("bars" "line"))
     (let ((names (words (picture (mapcar (lambda (name) (list name "1"))
                                          '("DEVELOPMENT" "MANAGEMENT" "WAREHOUSING"
                                            "ENGINEERING" "DEVELOPMENT" "MANAGEMENT"))
                                  kind)
                         "#111111")))
       (cl-flet ((edge (name side)
                   ; capitals 0.8 of the letter size wide, M and W as wide as it
                   (+ (number name 'x)
                      (* (number name 'font-size)
                         (cl-loop for letter across (dom-text name)
                                  sum (if (memq letter '(?M ?W)) 1.0 0.8))
                         (- side (pcase (dom-attr name 'text-anchor)
                                   ("start" 0) ("middle" 0.5) (_ 1)))))))
         (assert-equal t (< 1 (length names)) kind)
         (cl-loop for (one other) on names
                  while other
                  do (assert-equal t (<= (edge one 1) (edge other 0))
                                   (format "%s: %s beside %s" kind
                                           (dom-text one) (dom-text other)))))))))

; UI-166: The Artifact of a table or a chart, "is as wide as the window"
(deftest views-picture-is-a-third-as-high-as-wide-and-half-a-window-at-most ()
  (views-test--in-a-picture
   (cl-letf (((symbol-function 'emacs-as-harness-artifacts--graphical)
              (lambda () (list (selected-window)))))
     (dolist (case '((1000 157) (300 150) (200 128)))
       (cl-letf (((symbol-function 'window-body-height) (lambda (&rest _) (car case))))
         (assert-equal (cons 472 (cadr case)) (emacs-as-harness-artifacts--picture-size 60)
                       (format "a window %d high" (car case))))))))

; SG-4: Colours of an Artifact, "with colours for a light and for a dark background"
; ADR-16: Build the harness's own features as Extensions, Decision
(deftest views-artifacts-unloaded-follow-nothing ()
  (let ((enable-theme-functions (copy-sequence enable-theme-functions))
        (disable-theme-functions (copy-sequence disable-theme-functions))
        (emacs-as-harness-event-functions (list #'emacs-as-harness-artifacts--follow)))
    (assert-equal '(t t) (mapcar (lambda (hook)
                                   (and (memq 'emacs-as-harness-artifacts--recolour hook) t))
                                 (list enable-theme-functions disable-theme-functions)))
    (emacs-as-harness-artifacts-unload-function)
    (assert-equal '(nil nil nil)
                  (list (memq 'emacs-as-harness-artifacts--recolour enable-theme-functions)
                        (memq 'emacs-as-harness-artifacts--recolour disable-theme-functions)
                        emacs-as-harness-event-functions))))

;;; From an Artifact

; UI-166: The Artifact of a table or a chart, "C-c C-k, C-c C-f, and C-c C-r run them there as in the view, but C-c C-k answers no question"
; IO-153: What an Extension can do with a Conversation, Each field: at
; UI-176: The reply once a Conversation is stopped, case 2
(deftest views-stop-from-an-artifact-its-own-conversation-and-no-other ()
  (views-test--call-asking
   (lambda (_ request conversation)
     (delete-other-windows)
     (views-test--show request (views-test--artifact-call "call_1" "Mine" "a | n\nx | 1"))
     (let ((mine (emacs-as-harness--conversation-session-id conversation))
           (artifact (car (views-test--artifacts)))
           (said nil))
       (cl-flet ((press (keys)
                   (switch-to-buffer artifact)
                   (setq said nil)
                   (cl-letf (((symbol-function 'message)
                              (lambda (format &rest arguments)
                                (when (and format (not (equal format "")))
                                  (push (apply #'format format arguments) said)))))
                     (views-test--press keys)))
                 (status (session-id)
                   (plist-get (emacs-as-harness-conversation session-id) :status)))
         (press "C-c C-r")
         (assert-equal '("This Conversation has no Worktree.") said)
         (views-test--ask (funcall request) (views-test--set-call "call_2" "80"))
         (assert-equal 'asking (status mine))
         (press "C-c C-k")
         (assert-equal '(waiting 70 nil)
                       (list (status mine) (default-value 'eah-views-test-asked)
                             (plist-get (emacs-as-harness-conversation mine) :asks))
                       "a question is stopped, and not answered")
         (assert-equal 'written (emacs-as-harness-send-message mine "Again"))
         (call-interactively 'emacs-as-harness-start-conversation)
         (let ((other (seq-find (lambda (id) (not (equal id mine)))
                                (emacs-as-harness-conversations))))
           (assert-equal '(running running) (list (status mine) (status other)))
           (press "C-c C-k")
           (assert-equal '(waiting running) (list (status mine) (status other)))
           (press "C-c C-k")
           (assert-equal '(("This Conversation is not running.") running)
                         (list said (status other))
                         "its own is idle, and the other runs")
           (setq emacs-as-harness--conversations
                 (seq-remove (lambda (entry) (equal (car entry) mine))
                             emacs-as-harness--conversations))
           (press "C-c C-k")
           (assert-equal '(("This Conversation is not running.") running)
                         (list said (status other))
                         "its own is gone, and the other runs")))))))

; UC-104: Have a Conversation show a table or a chart, Extension 3b
(deftest views-draw-many-rows-and-open-nothing-once-resumed-or-forked ()
  (views-test--call
   (lambda (buffer request conversation)
     (delete-other-windows)
     (let ((session-id (emacs-as-harness--conversation-session-id conversation))
           (default-directory (file-name-directory
                               (emacs-as-harness--conversation-transcript conversation))))
       ; UC-97: Fork a conversation with its files, Preconditions
       (call-process "git" nil nil nil "init" "-q")
       (call-process "git" nil nil nil "-c" "user.name=a" "-c" "user.email=a@example.com"
                     "commit" "-q" "--allow-empty" "-m" "one")
       (views-test--show
        request (views-test--artifact-call
                 "call_1" "Many" (concat "a|b|c|d|e" (apply #'concat (make-list 500 "\nx|1|2|3|4")))))
       (assert-equal 504 (with-current-buffer (car (views-test--artifacts))
                           (count-lines (point-min) (point-max))))
       (views-test--answer (funcall request) "Done")
       ; A test waits for an asynchronous answer
       (doubles-run-until (lambda ()
                            (eq 'waiting (plist-get (emacs-as-harness-conversation session-id)
                                                    :status)))
                          "the Conversation to wait" 5)
       (mapc #'kill-buffer (views-test--artifacts))
       (delete-other-windows)
       (views-test--end-emacs)
       (views-test--resume)
       (assert-equal nil (views-test--artifacts) "a resume opens nothing")
       (delete-other-windows)
       (goto-char (point-min))
       (search-forward "show_artifact Many   RET opens it")
       (views-test--press "RET")
       (assert-equal '(view "Many") (views-test--windows))
       (mapc #'kill-buffer (views-test--artifacts))
       (delete-other-windows)
       (switch-to-buffer (cdr (assoc session-id emacs-as-harness-views--views)))
       (goto-char (point-min))
       (search-forward "Done")
       (call-interactively 'emacs-as-harness-fork-conversation)
       (set-buffer (window-buffer))
       (assert-equal t (not (equal session-id emacs-as-harness-view-session-id)))
       (assert-equal nil (views-test--artifacts) "nor does a fork")
       (delete-other-windows)
       (goto-char (point-min))
       (search-forward "show_artifact Many   RET opens it")
       (views-test--press "RET")
       (assert-equal '(view "Many") (views-test--windows))))))

; IO-144: The file an Artifact is saved in, Format, Each section, and first Example
; BR-92: Nothing in an Artifact is run, Rule
(deftest views-write-an-artifact-as-an-org-file ()
  (assert-equal
   (concat "# -*- mode: org; coding: utf-8 -*-\n#+TITLE: Lines in each file\n\n"
           "| File       | Lines |\n|------------+-------|\n"
           "| recipes.el |   412 |\n| README.md  |    87 |\n\f\n")
   (emacs-as-harness-artifacts--org
    (list :title "Lines in each file" :names '("File" "Lines")
          :rows '(("recipes.el" "412") ("README.md" "87")))))
  (assert-equal
   (concat "# -*- mode: org; coding: utf-8 -*-\n#+TITLE: src\u200b_x{y}\n\n"
           "#+begin_example\n,* a\n,#+TBLFM: b\n#+end_example\n\n"
           "| a\\vert{}b | src\u200b_x{y} |\n"
           "|-+-|\n"
           "| \u200b=1 | \u200b:=1 |\n"
           "| src\u200b_x{y} | \ufffd |\n\f\n")
   (replace-regexp-in-string
    "--+" "-"
    (replace-regexp-in-string
     "  +" " "
     (emacs-as-harness-artifacts--org
      (list :title "src_x{y}" :text "* a\n#+TBLFM: b" :names '("a|b" "src_x{y}")
            :rows (list '("=1" ":=1") (list "src_x{y}" (string #xd800))))))))
  (assert-equal t (and (string-search "src\u200b_a\\vert{}b"
                                      (emacs-as-harness-artifacts--org
                                       '(:title "t" :names ("a") :rows (("src_a|b")))))
                       t)))

; UI-166: The Artifact of a table or a chart, "C-x C-s saves it" and cases 1 and 3
(deftest views-save-an-artifact-by-its-key ()
  (views-test--call
   (lambda (_ request _)
     (let* ((worktree (file-name-as-directory (make-temp-file "views-worktree-" t)))
            (file (concat worktree "sizes.org"))
            (answer file)
            (from nil)
            (asked 0)
            (agree nil)
            (written nil)
            (bytes (lambda ()
                     (with-temp-buffer
                       (set-buffer-multibyte nil)
                       (insert-file-contents-literally file)
                       (buffer-string)))))
       (unwind-protect
           (cl-letf (((symbol-function 'read-file-name)
                      (lambda (&rest arguments)
                        (setq from (list arguments default-directory))
                        answer))
                     ((symbol-function 'y-or-n-p) (lambda (_) (cl-incf asked) agree)))
             (cl-letf (((symbol-function 'emacs-as-harness--worktree) (lambda (&rest _) worktree)))
               (views-test--show request (views-test--artifact-call "call_1" "Sizes" "a | n\n日本 | 1")))
             (select-window (get-buffer-window (car (views-test--artifacts))))
             (assert-equal (list (concat "Saved: " (abbreviate-file-name file)))
                           (views-test--said-by "C-x C-s"))
             (assert-equal (list (list "Save the Artifact in file: ") worktree) from)
             ; IO-144: The file an Artifact is saved in, "The writer writes in UTF-8"
             (setq written (funcall bytes))
             (assert-equal t (and (string-search (encode-coding-string "日本" 'utf-8) written) t))
             (assert-equal '(0 nil t)
                           (list asked buffer-file-name buffer-read-only))
             (write-region "mine\n" nil file nil 'silent)
             (assert-equal '("Not saved: File already exists") (views-test--said-by "C-x C-s"))
             (assert-equal '(1 "mine\n")
                           (list asked (with-temp-buffer (insert-file-contents file) (buffer-string))))
             (setq agree t)
             (views-test--said-by "C-x C-s")
             (assert-equal written (funcall bytes) "a file that is there is replaced")
             (setq answer (concat worktree "none/sizes.org"))
             (assert-equal '("Not saved: No such file or directory")
                           (views-test--said-by "C-x C-s")))
         (delete-directory worktree t))))))

; IO-144: The file an Artifact is saved in, Format, "or SVG (W3C)", and the paragraph on the writer
; UI-166: The Artifact of a table or a chart, case 2
; SG-4: Colours of an Artifact, Recommended
(deftest views-save-the-chart-of-an-artifact-as-svg ()
  (views-test--call
   (lambda (view request _)
     (let* ((directory (file-name-as-directory (make-temp-file "views-svg-" t)))
            (answer nil)
            (colours (lambda (drawing)
                       (sort (delete-dups
                              (mapcan (lambda (node)
                                        (delq nil (list (dom-attr node 'fill) (dom-attr node 'stroke))))
                                      (dom-search drawing #'consp)))
                             #'string<)))
            (saved (lambda (title name)
                     (setq answer (concat directory name))
                     (select-window (get-buffer-window
                                     (seq-find (lambda (buffer)
                                                 (string-search title (buffer-name buffer)))
                                               (views-test--artifacts))))
                     (prog1 (views-test--said-by "C-x C-s")
                       (select-window (get-buffer-window view)))))
            (read (lambda ()
                    (with-temp-buffer
                      (insert-file-contents answer)
                      (libxml-parse-xml-region (point-min) (point-max))))))
       (unwind-protect
           (cl-letf (((symbol-function 'read-file-name) (lambda (&rest _) answer)))
             (load-theme 'wombat t)
             (views-test--show request (views-test--artifact-call
                                        "call_1" "Two" "File | Lines | Words\na | 4 | 9\nb | 2 | 3" "bars"))
             (assert-equal (list (concat "Saved: " (abbreviate-file-name (concat directory "a.SVG"))))
                           (funcall saved "Two" "a.SVG"))
             (let* ((drawing (funcall read))
                    (ground (car (dom-children drawing)))
                    (texts (mapcar #'dom-text (dom-by-tag drawing 'text))))
               (assert-equal '(rect "white" "800")
                             (list (dom-tag ground) (dom-attr ground 'fill)
                                   (dom-attr ground 'width)))
               (assert-equal (dom-attr drawing 'width) (dom-attr ground 'width))
               (assert-equal (dom-attr drawing 'height) (dom-attr ground 'height))
               (assert-equal '("#000000" "#2f6fd0" "#767676" "#b35900" "white")
                             (funcall colours drawing))
               (assert-equal '("14") (delete-dups (mapcar (lambda (node) (dom-attr node 'font-size))
                                                          (dom-by-tag drawing 'text))))
               (assert-equal '("#2f6fd0" "#b35900")
                             (mapcar (lambda (name)
                                       (dom-attr (seq-find (lambda (node) (equal (dom-text node) name))
                                                           (dom-by-tag drawing 'text))
                                                 'fill))
                                     '("Lines" "Words")))
               (assert-equal '(nil nil)
                             (list (member "Two" texts)
                                   (dom-search drawing (lambda (node)
                                                         (or (dom-attr node 'href)
                                                             (dom-attr node 'xlink:href)))))))
             (funcall saved "Two" "a.svg.org")
             (assert-equal t (with-temp-buffer
                               (insert-file-contents answer)
                               (looking-at-p "# -\\*- mode: org")))
             (views-test--show request (views-test--artifact-call
                                        "call_2" "One" "File | Lines\na | 4\nb | 2" "bars"))
             (funcall saved "One" "b.svg")
             (assert-equal nil (member "Lines" (mapcar #'dom-text (dom-by-tag (funcall read) 'text)))
                           "one column has no name above it")
             (views-test--show request (views-test--artifact-call "call_3" "None" "a | n\nx | 1"))
             (assert-equal '("This Artifact has no chart to save.") (funcall saved "None" "c.svg"))
             (assert-equal nil (file-exists-p answer)))
         (disable-theme 'wombat)
         (delete-directory directory t))))))

; IO-144: The file an Artifact is saved in, "their names stand above the chart in it, each in its colour"
; BR-92: Nothing in an Artifact is run, Rule
(deftest views-svg-file-has-its-names-side-by-side-above-the-chart ()
  (let* ((text (emacs-as-harness-artifacts--file-svg
                (list :names (list "File" "a\u0001" (make-string 200 ?w))
                      :rows (list (list (string ?b #xd800) "1" "2"))
                      :chart "bars" :series '(1 2))))
         (drawing (with-temp-buffer
                    (insert text)
                    (libxml-parse-xml-region (point-min) (point-max))))
         (names (seq-filter (lambda (node) (eq (dom-tag node) 'text))
                            (dom-children drawing))))
    (assert-equal '("800" "428" "translate(0,28)")
                  (list (dom-attr drawing 'width) (dom-attr drawing 'height)
                        (dom-attr (car (dom-by-tag drawing 'g)) 'transform)))
    (assert-equal (list (list "a\\N{U+0001}" "200.0") (list (concat (make-string 43 ?w) "…") "600.0"))
                  (mapcar (lambda (node) (list (dom-text node) (dom-attr node 'x))) names))
    (assert-equal nil (seq-find (lambda (char) (<= #xd800 char #xdfff)) text)
                  "what is no Unicode character is in no file")))

; IO-144: The file an Artifact is saved in, Each section: coding and table
; BR-92: Nothing in an Artifact is run, Rule
; A file's text can choose the encoding Emacs reads it in
(deftest views-a-saved-artifact-calls-nothing-as-it-is-opened ()
  (let ((directory (file-name-as-directory (make-temp-file "views-opened-" t))))
    (unwind-protect
        (let ((file (concat directory "a.org"))
              (script (concat directory "open.el")))
          (let ((coding-system-for-write 'utf-8-unix))
            (write-region (emacs-as-harness-artifacts--org
                           (list :title "-*- hit -*-" :names '("a") :rows '(("src_hit{x}"))))
                          nil file nil 'silent))
          (with-temp-file script
            (prin1
             `(defun open-it ()
                (require 'org)
                (defvar hits nil)
                (defun hit-mode () (interactive) (setq hits t))
                (with-current-buffer (find-file-noselect ,file)
                  (font-lock-ensure)
                  (prin1 (list major-mode hits))))
             (current-buffer)))
          (dolist (locale '("C" "C.UTF-8"))
            (with-temp-buffer
              (let ((default-directory directory)
                    (process-environment (append (list (concat "HOME=" directory)
                                                       (concat "LC_ALL=" locale))
                                                 process-environment)))
                (call-process
                 (expand-file-name invocation-name invocation-directory) nil '(t nil) nil
                 "-Q" "--batch" "-l" script "-f" "open-it"))
              (assert-equal "(org-mode nil)" (buffer-string) locale))))
      (delete-directory directory t))))

; UI-173: The view of one Conversation, "that Buffer's directory while it is open and the user's home directory once it is not"
; UC-110: Get the model's answer in a Conversation, Extension 4a
; UI-143: The reply where a Conversation cannot be forked
(deftest views-are-in-the-directory-of-the-buffer-while-it-is-open ()
  (let* ((folder (file-name-as-directory (file-truename (make-temp-file "about-" t))))
         (abbreviated-home-dir nil)
         (emacs-as-harness-session-root (concat folder "sessions/"))
         (emacs-as-harness-worktree-root (concat folder "worktrees/"))
         (emacs-as-harness-views--views nil)
         (emacs-as-harness-event-functions
          (list #'emacs-as-harness-views--follow #'emacs-as-harness-artifacts--follow))
         (buffers (buffer-list))
         (said nil))
    (unwind-protect
        (save-window-excursion
          (delete-other-windows)
          (doubles-with-provider
              (list (decode-coding-string
                     (json-serialize
                      `((choices
                         . [((message
                              (role . "assistant") (content . :null)
                              (tool_calls
                               . [,(json-parse-string
                                    (views-test--artifact-call
                                     "call_1" "Sizes" views-test--lines-table)
                                    :object-type 'alist)])))])))
                     'utf-8)
                    "{\"choices\":[{\"message\":{\"role\":\"assistant\",\"content\":\"Done\"}}]}"
                    '(hold))
            (let ((mail (get-buffer-create "*eah-mail*")))
              (with-current-buffer mail
                (setq default-directory folder))
              (switch-to-buffer mail)
              (with-fake read-string (lambda (&rest _) "Go on")
                (call-interactively 'emacs-as-harness-start-conversation))
              (doubles-run-until (lambda () (null emacs-as-harness--requests))
                                 "the end of the requests" 5)
              (let* ((id (car (emacs-as-harness-conversations)))
                     (view (cdr (assoc id emacs-as-harness-views--views))))
                (emacs-as-harness-open-artifact id "call_1")
                (let ((artifact (car (views-test--artifacts))))
                  (cl-flet ((directories ()
                              (mapcar (lambda (buffer)
                                        (select-window (display-buffer buffer))
                                        (with-current-buffer buffer
                                          (run-hooks 'post-command-hook)
                                          default-directory))
                                      (list view artifact))))
                    ; UI-173: The view of one Conversation, "that Buffer's directory while it is open"
                    (assert-equal (list folder folder) (directories))
                    ; UI-173: The view of one Conversation, "that Buffer's directory while it is open"
                    (with-current-buffer mail
                      (emacs-as-harness-send-message id "Again"))
                    (assert-equal (list folder folder)
                                  (mapcar (lambda (buffer)
                                            (buffer-local-value 'default-directory buffer))
                                          (list view artifact))
                                  "also where the Buffer is current when something happens")
                    ; IO-153: What an Extension can do with a Conversation, Each field: directory, "nil where no Conversation"
                    (assert-equal folder
                                  (with-temp-buffer
                                    (setq default-directory folder)
                                    (setq-local emacs-as-harness-view-session-id "ses_none")
                                    (emacs-as-harness-views--keep-directory)
                                    default-directory)
                                  "a view of no open Conversation is left where it is")
                    (kill-buffer mail)
                    ; UI-173: The view of one Conversation, "the user's home directory once it is not"
                    (assert-equal (make-list 2 (file-name-as-directory (expand-file-name "~/")))
                                  (mapcar #'expand-file-name (directories)))
                    (select-window (display-buffer view))
                    (with-current-buffer view
                      (with-fake message (lambda (format &rest arguments)
                                           (push (apply #'format-message format arguments) said))
                        (call-interactively (key-binding (kbd "C-c C-f")))))
                    ; UI-143: The reply where a Conversation cannot be forked
                    (assert-equal '("Cannot fork here: no files were saved at this answer.")
                                  said)))))))
      (dolist (buffer (seq-difference (buffer-list) buffers))
        (when (buffer-live-p buffer)
          (with-current-buffer buffer
            (setq kill-buffer-query-functions nil)
            (set-buffer-modified-p nil))
          (kill-buffer buffer)))
      (delete-directory folder t))))
