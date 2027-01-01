;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(require 'ert-x)
(require 'url)
(e-unit-initialize)
(require 'test-home)
(require 'emacs-as-harness)

(defconst provider-test--endpoint
  (or (getenv "EMACS_AS_HARNESS_TEST_ENDPOINT") ""))

(defun provider-test--first-model ()
  "The first model the server names, or nil where it does not answer."
  (condition-case nil
      (with-current-buffer (url-retrieve-synchronously
                            (concat provider-test--endpoint "/models") t t 5)
        (goto-char (point-min))
        (re-search-forward "\r?\n\r?\n")
        (cdr (assq 'id (car (cdr (assq 'data (json-parse-buffer
                                              :object-type 'alist
                                              :array-type 'list)))))))
    (error nil)))

(defun provider-test--wait-until (predicate)
  (let ((deadline (+ (float-time) 65)))
    (while (and (not (funcall predicate)) (< (float-time) deadline))
      (accept-process-output nil 0.02))))

(defun provider-test--text-p (content)
  (and (stringp content) (not (equal content ""))))

(defun provider-test--messages (path)
  "The messages of the transcript at PATH, or nil where it is not read."
  (plist-get (emacs-as-harness--read-transcript path) :messages))

(defun provider-test--answer-p (message)
  "Whether MESSAGE is an answer with text of the model's own."
  (and (equal (cdr (assq 'role message)) "assistant")
       (not (assq 'tool_calls message))
       (provider-test--text-p (cdr (assq 'content message)))
       ; IO-146: OpenAI-style raw API interaction messages, Each field: content
       (not (equal (cdr (assq 'content message)) emacs-as-harness--no-text))))

(defconst provider-test--model
  (and (not (equal provider-test--endpoint "")) (provider-test--first-model)))

(if (not provider-test--model)
    (message "Skipped provider-end-to-end-test.el: %s"
             (if (equal provider-test--endpoint "")
                 "EMACS_AS_HARNESS_TEST_ENDPOINT is not set"
               "the server EMACS_AS_HARNESS_TEST_ENDPOINT names gave no model"))

  ; IO-146: OpenAI-style raw API interaction messages, Format
  ; ADR-5: Send provider requests asynchronously, Consequences
  (deftest provider-answers-two-requests-at-once ()
    (let* ((home (make-temp-file "provider-test-" t))
           (process-environment (cons (concat "HOME=" home) process-environment))
           (emacs-as-harness-provider-endpoint provider-test--endpoint)
           (emacs-as-harness-model provider-test--model)
           (emacs-as-harness-provider-seconds 60)
           (ends nil))
      (unwind-protect
          (progn
            (cl-letf (((symbol-function 'yes-or-no-p) (lambda (_) t)))
              ; DD-26: Streaming defcustom
              (dolist (streaming '(t nil))
                (let ((emacs-as-harness-streaming streaming))
                  (emacs-as-harness--raw-api-request
                   '(((role . "user") (content . "This is a test. Reply with one word.")))
                   (lambda (content &rest _) (push (provider-test--text-p content) ends))
                   (lambda (reason &rest _) (push reason ends))))))
            (provider-test--wait-until (lambda () (cdr ends)))
            (assert-equal '(t t) ends "each request gets text"))
        (delete-directory home t))))

  ; UC-110: Get the model's answer in a Conversation, Main success scenario steps 1 and 4
  ; IO-138: Canonical transcript message encoding, Format
  (deftest provider-answers-in-the-transcript ()
    (let* ((root (file-name-as-directory (make-temp-file "provider-test-" t)))
           (process-environment (cons (concat "HOME=" root) process-environment))
           (emacs-as-harness-session-root (concat root "sessions/"))
           (emacs-as-harness-provider-endpoint provider-test--endpoint)
           (emacs-as-harness-model provider-test--model)
           (emacs-as-harness-provider-seconds 60)
           (text nil))
      (unwind-protect
          (let ((transcript
                 (concat emacs-as-harness-session-root
                         (cl-letf (((symbol-function 'read-string)
                                    (lambda (&rest _) "This is a test. Reply with one word: é"))
                                   ((symbol-function 'yes-or-no-p) (lambda (_) t)))
                           (emacs-as-harness--start-conversation root))
                         ".org")))
            (provider-test--wait-until
             (lambda ()
               (with-temp-buffer
                 (insert-file-contents transcript)
                 (setq text (buffer-string)))
               (string-match-p ":role: assistant" text)))
            ; IO-138: Canonical transcript message encoding, Format
            (let ((messages (provider-test--messages transcript)))
              (assert-equal '(("user" . "This is a test. Reply with one word: é") t)
                            (list (cons (cdr (assq 'role (car messages)))
                                        (cdr (assq 'content (car messages))))
                                  (and (length= messages 2)
                                       (provider-test--answer-p (cadr messages))
                                       t))
                            "the transcript holds the user's message, then an answer"))
            ; IO-146: OpenAI-style raw API interaction messages, Each field: usage
            ; IO-153: What an Extension can do with a Conversation, Each field: context-used
            (let ((used (lambda ()
                          (plist-get (emacs-as-harness-conversation (file-name-base transcript))
                                     :context-used))))
              (provider-test--wait-until used)
              (assert-equal t (and (funcall used) (< 0 (funcall used)) t)
                            "the server says how much of the context it takes up")))
        (delete-directory root t))))

  ; UC-107: Inspect a project read-only, Extension 1b
  ; UC-110: Get the model's answer in a Conversation, Variation var 3
  ; BR-51: Nothing goes to another machine without the user's agreement, Rule
  (deftest provider-chosen-from-the-list-answers ()
    (let* ((root (file-name-as-directory (make-temp-file "provider-test-" t)))
           (process-environment (cons (concat "HOME=" root) process-environment))
           (abbreviated-home-dir nil)
           (default-directory root)
           (emacs-as-harness-session-root (concat root "sessions/"))
           (emacs-as-harness-provider-endpoint "http://127.0.0.1:9/v1")
           (emacs-as-harness-model nil)
           (emacs-as-harness-providers
            (list (list "zorbel" :endpoint provider-test--endpoint
                        :model provider-test--model)))
           (emacs-as-harness-provider-seconds 60)
           (emacs-as-harness--conversations nil)
           (text nil))
      (unwind-protect
          (progn
            (make-directory (concat root ".git"))
            (let ((transcript
                   (concat emacs-as-harness-session-root
                           (cl-letf (((symbol-function 'read-string)
                                      (lambda (&rest _) "This is a test. Reply with one word: é"))
                                     ((symbol-function 'yes-or-no-p) (lambda (_) t)))
                             (ert-simulate-keys (kbd "zorbel RET")
                               (call-interactively 'emacs-as-harness-start-conversation)))
                           ".org")))
              (provider-test--wait-until
               (lambda ()
                 (with-temp-buffer
                   (insert-file-contents transcript)
                   (setq text (buffer-string)))
                 (string-match-p ":role: assistant" text)))
            ; IO-138: Canonical transcript message encoding, Format
            (let ((messages (provider-test--messages transcript)))
              (assert-equal '(("user" . "This is a test. Reply with one word: é") t)
                            (list (cons (cdr (assq 'role (car messages)))
                                        (cdr (assq 'content (car messages))))
                                  (and (length= messages 2)
                                       (provider-test--answer-p (cadr messages))
                                       t))
                            "the transcript holds the user's message, then an answer"))))
        (delete-directory root t))))

  ; IO-153: What an Extension can do with a Conversation, Format and Each field: written
  ; IO-153: What an Extension can do with a Conversation, Each field: thinking and shown
  ; IO-138: Canonical transcript message encoding, Each field: thinking
  ; IO-146: OpenAI-style raw API interaction messages, Each field: reasoning_content, "kept and shown, and never sent"
  ; UC-108: Follow several Conversations at once, Main success scenario steps 3 and 4
  ; Local Emacs test tool notes, A real server for the end-to-end tests
  (deftest provider-answers-a-further-message ()
    (let* ((root (file-name-as-directory (make-temp-file "provider-test-" t)))
           (process-environment (cons (concat "HOME=" root) process-environment))
           (emacs-as-harness-session-root (concat root "sessions/"))
           (emacs-as-harness-provider-endpoint provider-test--endpoint)
           (emacs-as-harness-model provider-test--model)
           (emacs-as-harness-provider-seconds 60)
           (emacs-as-harness-enabled-tools nil)
           (emacs-as-harness--conversations nil)
           (events nil)
           (emacs-as-harness-event-functions
            (list (lambda (event) (push (plist-get event :type) events))))
           (ended (lambda () (or (memq 'answered events) (memq 'failed events))))
           (given nil)
           (shown nil)
           (written nil)
           (bodies nil)
           (send (symbol-function 'emacs-as-harness--http-request)))
      (unwind-protect
          (cl-letf (((symbol-function 'yes-or-no-p) (lambda (_) t))
                    ((symbol-function 'emacs-as-harness--http-request)
                     (lambda (endpoint path body &rest more)
                       (when (equal path "/chat/completions")
                         (push body bodies))
                       (apply send endpoint path body more))))
            (let ((session-id
                   (cl-letf (((symbol-function 'read-string)
                              (lambda (&rest _)
                                "This is a test. The word is florbix. Reply with OK.")))
                     (emacs-as-harness--start-conversation root))))
              (provider-test--wait-until ended)
              (setq events nil
                    given (emacs-as-harness-send-message
                           session-id
                           "Which word did I give you? Reply with that word alone."))
              (provider-test--wait-until ended)
              (let ((conversation (emacs-as-harness-conversation session-id)))
                (setq shown (plist-get conversation :shown))
                (setq written
                      (delq nil (mapcar (lambda (message) (cdr (assq 'thinking message)))
                                        (provider-test--messages
                                         (plist-get conversation :transcript)))))))
            ; IO-153: What an Extension can do with a Conversation, Each field: written
            (assert-equal 'written given "the further message is sent")
            ; UC-108: Follow several Conversations at once, Main success scenario step 4
            ; IO-153: What an Extension can do with a Conversation, Each field: thinking, before its message
            (assert-equal '("user" "assistant" "user" "assistant")
                          (cl-loop for (item next) on shown
                                   unless (and (eq (car item) :thinking)
                                               (equal (car next) "assistant"))
                                   collect (car item))
                          "each message is answered")
            ; IO-138: Canonical transcript message encoding, Each field: thinking
            (assert-equal (cl-loop for (item) on shown
                                   when (eq (car item) :thinking)
                                   collect (emacs-as-harness--unicode (cadr item)))
                          written
                          "the transcript has what thinking came")
            ; IO-146: OpenAI-style raw API interaction messages, Each field: reasoning_content
            (assert-equal '(("content" "role") ("content" "role") ("content" "role"))
                          (cl-loop for message across
                                   (gethash "messages"
                                            (json-parse-string
                                             (decode-coding-string (car bodies) 'utf-8)))
                                   unless (equal (gethash "role" message) "system")
                                   collect (sort (hash-table-keys message) #'string<))
                          "the further request has none of it")
            ; UC-108: Follow several Conversations at once, Main success scenario step 4
            (assert-equal t (let ((case-fold-search t))
                              (and (string-match-p "florbix" (or (cdr (car (last shown))) "")) t))
                          "the answer has the word of the first message"))
        (delete-directory root t))))

  ; BR-59: read_file reads Project files and refuses undeclared operations, Example 1
  ; UC-110: Get the model's answer in a Conversation, Main success scenario steps 1 to 4
  ; Local Emacs test tool notes, A real server for the end-to-end tests
  (deftest provider-reads-a-file-and-answers ()
    (let* ((root (file-name-as-directory (make-temp-file "provider-test-" t)))
           (process-environment (cons (concat "HOME=" root) process-environment))
           (emacs-as-harness-session-root (concat root "sessions/"))
           (emacs-as-harness-provider-endpoint provider-test--endpoint)
           (emacs-as-harness-model provider-test--model)
           (emacs-as-harness-provider-seconds 60)
           (emacs-as-harness--conversations nil)
           (events nil)
           (emacs-as-harness-event-functions
            (list (lambda (event) (push (plist-get event :type) events))))
           (transcript nil)
           (text nil))
      (unwind-protect
          (progn
            (write-region "The word is florbix.\n" nil (concat root "word.txt") nil 'silent)
            (let ((session-id
                   (cl-letf (((symbol-function 'read-string)
                              (lambda (&rest _)
                                "Read the file word.txt of this project with the read_file tool, and tell me the word it names."))
                             ((symbol-function 'yes-or-no-p) (lambda (_) t)))
                     (prog1 (emacs-as-harness--start-conversation root)
                       (provider-test--wait-until
                        (lambda () (or (memq 'answered events) (memq 'failed events))))))))
              (setq transcript (concat emacs-as-harness-session-root session-id ".org"))
              (with-temp-buffer
                (insert-file-contents transcript)
                (setq text (buffer-string))))
            (assert-equal t (and (memq 'answered (memq 'tool-returned (reverse events))) t)
                          "an answer comes after a result")
            (assert-equal t (and (string-match-p
                                  ":message: {\"type\":\"result\",\"operation\":\"read_file\",\"content\":\".*florbix.*\"}"
                                  text)
                                 t)
                          "the transcript has a result of read_file that holds the word")
            ; IO-138: Canonical transcript message encoding, Format
            (assert-equal t (and (provider-test--answer-p
                                  (car (last (provider-test--messages transcript))))
                                 t)
                          "the last message is an answer"))
        (delete-directory root t))))

  ; IO-142: Arguments and result of show_artifact, Format
  ; UC-104: Have a Conversation show a table or a chart, Main success scenario steps 1 to 3
  ; Local Emacs test tool notes, A real server for the end-to-end tests
  (deftest provider-draws-a-chart-of-given-numbers ()
    (let* ((root (file-name-as-directory (make-temp-file "provider-test-" t)))
           (process-environment (cons (concat "HOME=" root) process-environment))
           (emacs-as-harness-session-root (concat root "sessions/"))
           (emacs-as-harness-provider-endpoint provider-test--endpoint)
           (emacs-as-harness-model provider-test--model)
           (emacs-as-harness-provider-seconds 60)
           (emacs-as-harness-enabled-tools '("show_artifact"))
           (emacs-as-harness--conversations nil)
           (events nil)
           (emacs-as-harness-event-functions
            (list (lambda (event) (push (plist-get event :type) events)))))
      (unwind-protect
          (let ((session-id
                 (cl-letf (((symbol-function 'read-string)
                            (lambda (&rest _)
                              "Show me a bar chart of these numbers, with the show_artifact tool: apples 3, pears 5, plums 8."))
                           ((symbol-function 'yes-or-no-p) (lambda (_) t)))
                   (prog1 (emacs-as-harness--start-conversation root)
                     (provider-test--wait-until
                      (lambda () (or (memq 'answered events) (memq 'failed events))))))))
            (with-temp-buffer
              (insert-file-contents (concat emacs-as-harness-session-root session-id ".org"))
              (assert-equal t (and (re-search-forward
                                    ":message: {\"type\":\"result\",\"operation\":\"show_artifact\",\"content\":\"The user can see it: .*, 3 rows, bars of "
                                    nil t)
                                   t)
                            "a chart of the three numbers was drawn")))
        (delete-directory root t))))

  ; BR-94: list_buffers names Emacs buffers and refuses undeclared operations, Example 1
  ; BR-89: read_buffer reads Emacs buffers and refuses undeclared operations, Example 1
  ; UC-110: Get the model's answer in a Conversation, Main success scenario steps 1 to 4
  ; Local Emacs test tool notes, A real server for the end-to-end tests
  (deftest provider-reads-a-buffer-and-answers ()
    (let* ((user-home (file-name-as-directory (file-truename "~")))
           (harness (file-name-directory (locate-library "emacs-as-harness")))
           (root (file-name-as-directory (make-temp-file "provider-test-" t)))
           (process-environment (cons (concat "HOME=" root) process-environment))
           (auth-sources nil)
           (emacs-as-harness-session-root (concat root "sessions/"))
           (emacs-as-harness-provider-endpoint provider-test--endpoint)
           (emacs-as-harness-model provider-test--model)
           (emacs-as-harness-provider-seconds 60)
           (emacs-as-harness-enabled-tools '("list_buffers" "read_buffer"))
           (emacs-as-harness--conversations nil)
           (events nil)
           (emacs-as-harness-event-functions
            (list (lambda (event) (push (plist-get event :type) events))))
           (buffer (generate-new-buffer "zorbel-notes"))
           (transcript nil)
           (text nil))
      (unwind-protect
          (progn
            (assert-equal t noninteractive "the Emacs is a batch one, with no Buffer of the user's")
            (assert-equal nil (seq-filter (lambda (file)
                                            (and file
                                                 (file-in-directory-p file user-home)
                                                 (not (file-in-directory-p file harness))))
                                          (mapcar #'buffer-file-name (buffer-list)))
                          "no Buffer visits a file in the user's home but the harness's own")
            (with-current-buffer buffer
              (insert "The word is quandrel.\n"))
            (let ((session-id
                   (cl-letf (((symbol-function 'read-string)
                              (lambda (&rest _)
                                "List the Emacs Buffers with the list_buffers tool, then read the one named zorbel-notes with the read_buffer tool, and tell me the word it names."))
                             ((symbol-function 'yes-or-no-p) (lambda (_) t)))
                     (prog1 (emacs-as-harness--start-conversation root)
                       (provider-test--wait-until
                        (lambda () (or (memq 'answered events) (memq 'failed events))))))))
              (setq transcript (concat emacs-as-harness-session-root session-id ".org"))
              (with-temp-buffer
                (insert-file-contents transcript)
                (setq text (buffer-string))))
            (assert-equal t (and (string-match
                                  ":message: {\"type\":\"result\",\"operation\":\"list_buffers\",\"content\":\".*zorbel-notes.*\"}"
                                  text)
                                 (string-match-p
                                  ":message: {\"type\":\"result\",\"operation\":\"read_buffer\",\"content\":\".*quandrel.*\"}"
                                  text (match-end 0))
                                 t)
                          "a result of list_buffers names the Buffer, then one of read_buffer holds the word")
            ; IO-138: Canonical transcript message encoding, Format
            (assert-equal t (and (provider-test--answer-p
                                  (car (last (provider-test--messages transcript))))
                                 t)
                          "the last message is an answer"))
        (kill-buffer buffer)
        (delete-directory root t)))))
