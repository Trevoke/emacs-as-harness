;;; -*- lexical-binding: t -*-
(require 'e-unit)
(require 'json)
(e-unit-initialize)
(require 'emacs-as-harness)

(defconst start-test--script
  (expand-file-name "raw_api_server.py"
                    (file-name-directory (or load-file-name buffer-file-name))))

(defun start-test--file-string (path)
  (with-temp-buffer
    (insert-file-contents path)
    (buffer-string)))

(defun start-test--wait-for-file (path process)
  (let ((deadline (+ (float-time) 5)))
    (while (and (not (file-exists-p path))
                (< (float-time) deadline))
      (accept-process-output process 0.05))
    (file-exists-p path)))

(defun start-test--json-from-string (string)
  (let ((json-array-type 'list)
        (json-object-type 'alist)
        (json-key-type 'symbol))
    (json-read-from-string string)))

(defun start-test--read-json (path)
  (start-test--json-from-string (start-test--file-string path)))

(defun start-test--invoke (project-root user-message)
  (let* ((port-file (make-temp-name "/tmp/opencode/start-port-"))
         (request-file (make-temp-name "/tmp/opencode/start-request-"))
         (process (start-process "start-test" nil "python3"
                                 start-test--script port-file request-file)))
    (unwind-protect
        (progn
          (start-test--wait-for-file port-file process)
          (let* ((port (start-test--file-string port-file))
                 (emacs-as-harness-provider-endpoint
                  (format "http://127.0.0.1:%s/v1" port))
                 (emacs-as-harness-model "test-model")
                 (emacs-as-harness-session-root "/mock:/sessions/")
                 (session-id (emacs-as-harness--start-conversation
                              user-message project-root)))
            (start-test--wait-for-file request-file process)
            (list session-id (start-test--read-json request-file))))
      (when (process-live-p process)
        (delete-process process))
      (when (file-exists-p port-file)
        (delete-file port-file))
      (when (file-exists-p request-file)
        (delete-file request-file)))))

; UC-23: Inspect a project read-only, Main success scenario step 1
; IO-7: OpenAI-style raw API interaction messages, Each field
; IO-9: Raw API session identifier generation, Each field
; IO-10: Canonical transcript message encoding, Each field
; BR-5: User source state remains unchanged, Example 2
(deftest raw-api-start-with-agents ()
  (assert-equal t (fboundp 'emacs-as-harness--start-conversation))
  (with-mock-fs '(("/project/AGENTS.md" . "system rules\nsecond line")
                  ("/sessions/" . nil)
                  ("/project/file.txt" . "original"))
    (with-temp-buffer
      (insert "buffer original")
      (let* ((result (start-test--invoke "/mock:/project/" "Inspect this project"))
             (session-id (car result))
             (record (cadr result))
             (body (start-test--json-from-string (cdr (assq 'body record))))
             (messages (cdr (assq 'messages body))))
        (assert-equal t (string-prefix-p "ses_" session-id))
        (assert-equal "system rules\nsecond line"
                      (cdr (assq 'content (car messages))))
        (assert-equal "Inspect this project"
                      (cdr (assq 'content (cadr messages))))
        (assert-equal "original"
                      (start-test--file-string "/mock:/project/file.txt"))
        (assert-equal "buffer original" (buffer-string))
        (let ((transcript (start-test--file-string
                           (expand-file-name (concat session-id ".org")
                                             "/mock:/sessions/"))))
          (assert-equal t (and (string-match-p ":role: system" transcript) t))
          (assert-equal t (and (string-match-p ":role: user" transcript) t))
          (assert-equal t (and (string-match-p ":role: assistant" transcript) t))
          (assert-equal t (and (string-match-p "Inspection complete" transcript) t)))))))

; UC-23: Inspect a project read-only, Main success scenario step 1
; IO-7: OpenAI-style raw API interaction messages, Each field
; BR-5: User source state remains unchanged, Example 2
(deftest raw-api-start-without-agents ()
  (assert-equal t (fboundp 'emacs-as-harness--start-conversation))
  (with-mock-fs '(("/project/" . nil) ("/sessions/" . nil))
    (let* ((result (start-test--invoke "/mock:/project/" "Inspect this project"))
           (record (cadr result))
           (body (start-test--json-from-string (cdr (assq 'body record))))
           (messages (cdr (assq 'messages body))))
      (assert-equal 1 (length messages))
      (assert-equal "user" (cdr (assq 'role (car messages))))
      (assert-equal "Inspect this project"
                    (cdr (assq 'content (car messages)))))))
