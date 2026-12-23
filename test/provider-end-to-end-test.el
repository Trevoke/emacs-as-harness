;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(require 'url)
(e-unit-initialize)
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

(defconst provider-test--model
  (and (not (equal provider-test--endpoint "")) (provider-test--first-model)))

(if (not provider-test--model)
    (message "Skipped provider-end-to-end-test.el: %s"
             (if (equal provider-test--endpoint "")
                 "EMACS_AS_HARNESS_TEST_ENDPOINT is not set"
               "the server EMACS_AS_HARNESS_TEST_ENDPOINT names gave no model"))

  ; IO-22: OpenAI-style raw API interaction messages, Format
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
              (dotimes (_ 2)
                (emacs-as-harness--raw-api-request
                 '(((role . "user") (content . "This is a test. Reply with one word.")))
                 (lambda (content _) (push (provider-test--text-p content) ends))
                 (lambda (reason) (push reason ends)))))
            (provider-test--wait-until (lambda () (cdr ends)))
            (assert-equal '(t t) ends "each request gets text"))
        (delete-directory home t))))

  ; UC-52: Get the model's answer in a Conversation, Main success scenario steps 1 and 4
  ; IO-45: Canonical transcript message encoding, Format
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
            (assert-equal t (and (string-match-p
                                  ":role: user\n:content: This is a test. Reply with one word: é\n:END:\n:PROPERTIES:\n:role: assistant\n:content: .+\n:END:\n\\* Tool calls\n"
                                  text)
                                 t)
                          "the transcript holds the user's message, then an answer"))
        (delete-directory root t)))))
