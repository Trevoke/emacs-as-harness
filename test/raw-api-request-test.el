;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(require 'json)
(e-unit-initialize)
(require 'emacs-as-harness)

(defconst raw-api-test--directory
  (file-name-directory (or load-file-name buffer-file-name)))

(defun raw-api-test--file-string (path)
  (with-temp-buffer
    (insert-file-contents path)
    (buffer-string)))

(defun raw-api-test--wait-for-file (path process)
  (let ((deadline (+ (float-time) 5)))
    (while (and (not (file-exists-p path))
                (< (float-time) deadline))
      (accept-process-output process 0.05))
    (file-exists-p path)))

(defun raw-api-test--json-from-string (string)
  (let ((json-array-type 'list)
        (json-object-type 'alist)
        (json-key-type 'symbol))
    (json-read-from-string string)))

(defun raw-api-test--read-json (path)
  (raw-api-test--json-from-string (raw-api-test--file-string path)))

(defun raw-api-test--wait-until (predicate seconds)
  (let ((deadline (+ (float-time) seconds)))
    (while (and (not (funcall predicate)) (< (float-time) deadline))
      (accept-process-output nil 0.02))
    (and (funcall predicate) t)))

(defun raw-api-test--request-buffers ()
  (seq-filter (lambda (buffer) (string-prefix-p " *http" (buffer-name buffer)))
              (buffer-list)))

(defun raw-api-test--ask (server-args &optional observe endpoint)
  "Ends, the server's record of the request, and what OBSERVE returned."
  (let* ((script (expand-file-name "raw_api_server.py" raw-api-test--directory))
         (port-file (make-temp-name "/tmp/opencode/raw-api-port-"))
         (request-file (make-temp-name "/tmp/opencode/raw-api-request-"))
         (server (apply #'start-process "raw-api-test" nil "python3"
                        script port-file request-file server-args))
         (processes (process-list))
         (timers (copy-sequence timer-list))
         (ends nil))
    (unwind-protect
        (progn
          (assert-equal t (raw-api-test--wait-for-file port-file server))
          (let ((emacs-as-harness-provider-endpoint
                 (or endpoint
                     (format "http://127.0.0.1:%s/v1"
                             (raw-api-test--file-string port-file))))
                (emacs-as-harness-model "test-model"))
            (emacs-as-harness--raw-api-request
             '(((role . "user") (content . "Inspect this project")))
             (lambda (content) (push (list 'answer content) ends))
             (lambda (reason) (push (list 'no-answer reason) ends)))
            (assert-equal nil ends "nothing has come when the request returns")
            (raw-api-test--wait-until (lambda () ends) 5)
            (let ((observed (and observe (funcall observe request-file))))
              (assert-equal nil (seq-difference (process-list) processes)
                            "the request leaves no process")
              (assert-equal nil (raw-api-test--request-buffers)
                            "the request leaves no buffer")
              (assert-equal nil (seq-remove (lambda (timer) (symbolp (timer--function timer)))
                                            (seq-difference timer-list timers))
                            "the request leaves no timer")
              (list ends
                    (and (file-exists-p request-file)
                         (raw-api-test--read-json request-file))
                    observed))))
      (when (process-live-p server) (delete-process server))
      (dolist (file (list port-file request-file
                          (concat request-file ".replied")))
        (when (file-exists-p file) (delete-file file))))))

; IO-22: OpenAI-style raw API interaction messages, Format and Each field
; ADR-5: Send provider requests asynchronously, Decision
; BR-9: Raw API endpoint is configurable through a defcustom, Rule
; BR-10: Raw API model is configurable through a defcustom, Rule
; Emacs Lisp HTTP and JSON interfaces, Established facts
(deftest raw-api-request ()
  (assert-equal t (fboundp 'emacs-as-harness--raw-api-request))
  (let* ((result (raw-api-test--ask nil))
         (ends (car result))
         (record (cadr result)))
    (assert-equal '((answer "Inspection complete")) ends "the request ends once, with the content")
    (assert-equal "/v1/chat/completions" (cdr (assq 'path record)))
    (assert-equal "application/json" (cdr (assq 'content_type record)))
    (assert-equal nil (cdr (assq 'authorization record)) "the request has no Authorization header")
    (let ((body (raw-api-test--json-from-string (cdr (assq 'body record)))))
      (assert-equal "test-model" (cdr (assq 'model body)))
      (assert-equal "Inspect this project"
                    (cdr (assq 'content (car (cdr (assq 'messages body)))))))))

; IO-22: OpenAI-style raw API interaction messages, Each field: content
(deftest raw-api-request-gives-null-content ()
  (assert-equal '((answer nil))
                (car (raw-api-test--ask
                      '("body" "{\"id\":\"chatcmpl-test\",\"choices\":[{\"message\":{\"role\":\"assistant\",\"content\":null}}]}")))
                "the request ends once, with null content"))

; UI-29: The reply where the model provider gives no answer, second case
; IO-22: OpenAI-style raw API interaction messages, Each field: key
(deftest raw-api-request-gives-http-error ()
  (dolist (case '(("500") ("404") ("401")
                  ("401" "WWW-Authenticate" "Basic realm=\"x\"")
                  ("401" "WWW-Authenticate" "Bearer")))
    (let ((result (raw-api-test--ask (cons "status" case))))
      (assert-equal (list (list 'no-answer (concat "HTTP " (car case))))
                    (car result)
                    (format "the request ends once, with the status: %S" case))
      (assert-equal 1 (cdr (assq 'requests (cadr result)))
                    (format "the server got exactly one request: %S" case)))))

; BR-35: Nothing goes to another machine without the user's agreement, Rule
; UI-29: The reply where the model provider gives no answer, second case
(deftest raw-api-request-follows-no-redirect ()
  (dolist (code '("302" "307"))
    (let ((result (raw-api-test--ask (list "status" code "Location" "/elsewhere"))))
      (assert-equal (list (list 'no-answer (concat "HTTP " code)))
                    (car result)
                    (format "the request ends once, with the status %s" code))
      (assert-equal 1 (cdr (assq 'requests (cadr result)))
                    (format "the server got exactly one request: %s" code))
      (assert-equal "/v1/chat/completions" (cdr (assq 'path (cadr result)))))))

; UI-29: The reply where the model provider gives no answer, third case
; IO-22: OpenAI-style raw API interaction messages, Format
(deftest raw-api-request-gives-unreadable-answer ()
  (dolist (server-args '(("body" "hello")
                         ("body" "{\"choices\":[]}")
                         ("body" "{\"choices\":[{\"message\":{\"content\":7}}]}")
                         ("close")
                         ("cut")))
    (assert-equal '((no-answer "unreadable answer"))
                  (car (raw-api-test--ask server-args))
                  (format "the request ends once, unreadable: %S" server-args))))

; UI-29: The reply where the model provider gives no answer, first case
(deftest raw-api-request-tells-provider-cannot-be-reached ()
  (dolist (endpoint '("http://127.0.0.1:1/v1" "http://no-such-host.invalid/v1"))
    (assert-equal (list (list 'no-answer (concat "cannot reach " endpoint)))
                  (car (raw-api-test--ask nil nil endpoint))
                  (format "the request ends once, unreachable: %s" endpoint))))

; UC-39: Get the model's answer in a Conversation, Extension 1a
; DD-17: Provider time limit defcustom, ProviderSeconds doc comment
; UI-29: The reply where the model provider gives no answer, fourth case
(deftest raw-api-request-drops-reply-after-time-limit ()
  (let* ((emacs-as-harness-provider-seconds 1)
         (result (raw-api-test--ask
                  '("hold" "2")
                  (lambda (request-file)
                    (assert-equal t (raw-api-test--wait-until
                                     (lambda () (file-exists-p (concat request-file ".replied")))
                                     5)
                                  "the server replied")
                    (raw-api-test--wait-until #'ignore 0.3)))))
    (assert-equal '((no-answer "no answer in 1 seconds")) (car result)
                  "the request ends once, at the time limit, and the late reply is dropped")))

; DD-17: Provider time limit defcustom, ProviderSeconds doc comment
(deftest raw-api-request-ends-once ()
  (let* ((emacs-as-harness-provider-seconds 1)
         (result (raw-api-test--ask
                  nil (lambda (_) (raw-api-test--wait-until #'ignore 1.5)))))
    (assert-equal '((answer "Inspection complete")) (car result)
                  "the request ends once, though the time limit has passed")))

; BR-17: User source state changes only by a change the user approved, Rule
; UL-11: User source state, definition
(deftest raw-api-request-keeps-current-buffer-and-point ()
  (let ((buffer (generate-new-buffer "user-buffer")))
    (unwind-protect
        (with-current-buffer buffer
          (insert "user text")
          (goto-char 3)
          (dolist (case '((nil 600) (("status" "500") 600) (("hold" "3") 1)))
            (let ((emacs-as-harness-provider-seconds (cadr case)))
              (raw-api-test--ask (car case)))
            (assert-equal t (eq buffer (current-buffer))
                          (format "the current buffer is as it was: %S" case))
            (assert-equal "user text" (buffer-string)
                          (format "the buffer's text is as it was: %S" case))
            (assert-equal 3 (point) (format "point is as it was: %S" case))))
      (when (buffer-live-p buffer) (kill-buffer buffer)))))

; BR-35: Nothing goes to another machine without the user's agreement, Example 1
(deftest raw-api-request-uses-no-proxy ()
  (let ((url-proxy-services '(("http" . "127.0.0.1:1"))))
    (assert-equal '((answer "Inspection complete"))
                  (car (raw-api-test--ask nil))
                  "the answer comes from the endpoint")))

(defun raw-api-test--stored-credentials (&rest _)
  "Basic stored")

; IO-22: OpenAI-style raw API interaction messages, Each field: key
(deftest raw-api-request-sends-no-stored-credentials ()
  (url-do-setup)
  (let* ((url-registered-auth-schemes
          (list (cons "basic" (cons #'raw-api-test--stored-credentials 4))))
         (record (cadr (raw-api-test--ask nil))))
    (assert-equal "/v1/chat/completions" (cdr (assq 'path record))
                  "the server got the request")
    (assert-equal nil (cdr (assq 'authorization record))
                  "the request has no Authorization header")))
