;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(require 'json)
(e-unit-initialize)
(require 'emacs-as-harness)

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

; IO-22: OpenAI-style raw API interaction messages, Format and Each field
; BR-9: Raw API endpoint is configurable through a defcustom, Rule
; BR-10: Raw API model is configurable through a defcustom, Rule
; Emacs Lisp HTTP and JSON interfaces, Established facts
(deftest raw-api-request ()
  (assert-equal t (fboundp 'emacs-as-harness--raw-api-request))
  (let* ((test-dir (file-name-directory (or load-file-name buffer-file-name)))
         (server-script (expand-file-name "raw_api_server.py" test-dir))
         (port-file (make-temp-name "/tmp/opencode/raw-api-port-"))
         (request-file (make-temp-name "/tmp/opencode/raw-api-request-"))
         (process (start-process "raw-api-test" nil "python3"
                                 server-script port-file request-file)))
    (unwind-protect
        (progn
          (assert-equal t (raw-api-test--wait-for-file port-file process))
          (let* ((port (raw-api-test--file-string port-file))
                 (emacs-as-harness-provider-endpoint
                  (format "http://127.0.0.1:%s/v1" port))
                 (emacs-as-harness-model "test-model"))
            (assert-equal "Inspection complete"
                          (emacs-as-harness--raw-api-request
                           '(((role . "user") (content . "Inspect this project")))))
            (assert-equal t (raw-api-test--wait-for-file request-file process))
            (let* ((record (raw-api-test--read-json request-file))
                   (body (raw-api-test--json-from-string
                          (cdr (assq 'body record)))))
              (assert-equal "/v1/chat/completions" (cdr (assq 'path record)))
              (assert-equal "application/json" (cdr (assq 'content_type record)))
              (assert-equal "test-model" (cdr (assq 'model body)))
              (assert-equal "Inspect this project"
                            (cdr (assq 'content
                                       (car (cdr (assq 'messages body)))))))))
      (when (process-live-p process)
        (delete-process process))
      (when (file-exists-p port-file)
        (delete-file port-file))
      (when (file-exists-p request-file)
        (delete-file request-file)))))

; BR-17: User source state changes only by a change the user approved, Rule
; UL-11: User source state, definition
; Emacs Lisp HTTP and JSON interfaces, Established facts
(deftest raw-api-request-without-response-buffer-keeps-current-buffer ()
  (let ((buffer (generate-new-buffer "user-buffer")))
    (unwind-protect
        (progn
          (cl-letf (((symbol-function 'url-retrieve-synchronously)
                     (lambda (&rest _) nil)))
            (with-current-buffer buffer
              (ignore-errors
                (emacs-as-harness--raw-api-request
                 '(((role . "user") (content . "Inspect this project")))))))
          (assert-equal t (buffer-live-p buffer)))
      (when (buffer-live-p buffer) (kill-buffer buffer)))))
