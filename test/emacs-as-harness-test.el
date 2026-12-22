;;; -*- lexical-binding: t -*-
(require 'e-unit)
(require 'mock-fs)
(e-unit-initialize)
(require 'emacs-as-harness)

; BR-8: Session storage root is configurable through a defcustom, Example 2
(deftest emacs-as-harness-session-root-default ()
  (assert-equal "~/.emacs.d/emacs-as-harness/sessions/"
                (and (boundp 'emacs-as-harness-session-root)
                     (symbol-value 'emacs-as-harness-session-root))))

; BR-9: Raw API endpoint is configurable through a defcustom, Example 2
; DD-6: Raw API endpoint defcustom, ProviderEndpoint doc comment
(deftest emacs-as-harness-provider-endpoint-default ()
  (assert-equal "http://127.0.0.1:8080/v1"
                (and (boundp 'emacs-as-harness-provider-endpoint)
                     (symbol-value 'emacs-as-harness-provider-endpoint))))

; BR-10: Raw API model is configurable through a defcustom, Example 2
; DD-7: Raw API model defcustom, ProviderModel doc comment
(deftest emacs-as-harness-model-has-no-default ()
  (assert-equal t
                (and (boundp 'emacs-as-harness-model)
                     (null (symbol-value 'emacs-as-harness-model)))))

; BR-8: Session storage root is configurable through a defcustom, Example 1
; DD-4: Session storage root defcustom, SessionStorageRoot doc comment
; ADR-2: Keep canonical transcripts outside the Project, Decision
; UL-6: User source state, definition
(deftest emacs-as-harness-session-root-resolution ()
  (let ((emacs-as-harness-session-root "/tmp/opencode/harness-sessions"))
    (assert-equal "/tmp/opencode/harness-sessions"
                  (and (fboundp 'emacs-as-harness--session-root)
                       (emacs-as-harness--session-root))))
  (let ((emacs-as-harness-session-root "~/.emacs.d/emacs-as-harness/sessions/"))
    (assert-equal (expand-file-name "~/.emacs.d/emacs-as-harness/sessions/")
                  (and (fboundp 'emacs-as-harness--session-root)
                       (emacs-as-harness--session-root))))
  (assert-equal t
                (and (fboundp 'emacs-as-harness--session-root)
                     (not (file-in-directory-p
                           (emacs-as-harness--session-root)
                           default-directory)))))

; BR-9: Raw API endpoint is configurable through a defcustom, Example 1
; BR-10: Raw API model is configurable through a defcustom, Example 1
(deftest emacs-as-harness-raw-api-configuration ()
  (let ((emacs-as-harness-provider-endpoint "http://127.0.0.1:9999/v1")
        (emacs-as-harness-model "test-model"))
    (assert-equal "http://127.0.0.1:9999/v1"
                  (and (boundp 'emacs-as-harness-provider-endpoint)
                       (custom-variable-p 'emacs-as-harness-provider-endpoint)
                       (symbol-value 'emacs-as-harness-provider-endpoint)))
    (assert-equal "test-model"
                  (and (boundp 'emacs-as-harness-model)
                       (custom-variable-p 'emacs-as-harness-model)
                       (symbol-value 'emacs-as-harness-model)))))

; BR-5: User source state remains unchanged, Rule and Example 2
; UL-6: User source state, definition
(deftest emacs-as-harness-user-source-state-unchanged ()
  (with-mock-fs '(("/project/file.txt" . "original"))
    (with-temp-buffer
      (insert "buffer original")
      (let ((emacs-as-harness-session-root "/tmp/opencode/harness-sessions"))
        (assert-equal t
                      (and (fboundp 'emacs-as-harness--session-root)
                           (progn (emacs-as-harness--session-root) t))))
      (assert-equal "original"
                    (with-temp-buffer
                      (insert-file-contents "/mock:/project/file.txt")
                      (buffer-string)))
      (assert-equal "buffer original" (buffer-string)))))

; ADR-3: Realize the harness in Emacs Lisp, Decision
(deftest emacs-as-harness-customization-group ()
  (assert-equal t (and (get 'emacs-as-harness 'group-documentation) t)))

; IO-8: Canonical transcript filename, Example
; IO-4: Canonical Org transcript encoding, Each section
; BR-5: User source state remains unchanged, Example 2
(deftest emacs-as-harness-canonical-transcript-writer ()
  (with-mock-fs '(("/sessions/" . nil) ("/project/file.txt" . "original"))
    (with-temp-buffer
      (insert "buffer original")
      (let ((emacs-as-harness-session-root "/mock:/sessions/"))
        (assert-equal "/mock:/sessions/ses_123.org"
                      (and (fboundp 'emacs-as-harness--write-canonical-transcript)
                           (emacs-as-harness--write-canonical-transcript "ses_123"))))
      (assert-equal "#+TITLE: Conversation\n* Messages\n* Tool calls\n* Approvals\n* Branches\n"
                    (with-temp-buffer
                      (insert-file-contents "/mock:/sessions/ses_123.org")
                      (buffer-string)))
      (assert-equal "original"
                    (with-temp-buffer
                      (insert-file-contents "/mock:/project/file.txt")
                      (buffer-string)))
      (assert-equal "buffer original" (buffer-string)))))

; UC-25: Inspect a project read-only, Main success scenario step 1
; IO-13: OpenAI-style raw API interaction messages, Each field: messages, role, and content
(deftest emacs-as-harness-messages-for-user-input ()
  (with-mock-fs '(("/project/AGENTS.md" . "system rules\nsecond line"))
    (assert-equal '(((role . "system") (content . "system rules\nsecond line"))
                    ((role . "user") (content . "Inspect this project")))
                  (and (fboundp 'emacs-as-harness--messages-for-user-input)
                       (emacs-as-harness--messages-for-user-input
                        "/mock:/project/" "Inspect this project"))))
  (with-mock-fs '(("/project/" . nil))
    (assert-equal '(((role . "user") (content . "Inspect this project")))
                  (and (fboundp 'emacs-as-harness--messages-for-user-input)
                       (emacs-as-harness--messages-for-user-input
                        "/mock:/project/" "Inspect this project")))))

; IO-9: Raw API session identifier generation, Format and Each field
(deftest emacs-as-harness-session-id-prefix ()
  (assert-equal t
                (and (fboundp 'emacs-as-harness--new-session-id)
                     (string-prefix-p "ses_"
                                      (emacs-as-harness--new-session-id)))))

; IO-11: Canonical transcript message encoding, Format and Each field
; IO-4: Canonical Org transcript encoding, Section messages
(deftest emacs-as-harness-append-message ()
  (with-mock-fs '(("/sessions/" . nil))
    (let ((emacs-as-harness-session-root "/mock:/sessions/"))
      (emacs-as-harness--write-canonical-transcript "ses_123")
      (assert-equal t
                    (and (fboundp 'emacs-as-harness--append-message)
                         (emacs-as-harness--append-message
                          "ses_123" "user" "Inspect\n\"this\"")
                         t))
      (assert-equal "#+TITLE: Conversation\n* Messages\n:PROPERTIES:\n:role: user\n:content: Inspect\\n\\\"this\\\"\n:END:\n* Tool calls\n* Approvals\n* Branches\n"
                    (with-temp-buffer
                      (insert-file-contents "/mock:/sessions/ses_123.org")
                      (buffer-string))))))

; IO-11: Canonical transcript message encoding, Each field: content
(deftest emacs-as-harness-append-message-escapes-backslash ()
  (with-mock-fs '(("/sessions/" . nil))
    (let ((emacs-as-harness-session-root "/mock:/sessions/"))
      (emacs-as-harness--write-canonical-transcript "ses_123")
      (emacs-as-harness--append-message "ses_123" "user" "C:\\new\n\"dir\"")
      (assert-equal "#+TITLE: Conversation\n* Messages\n:PROPERTIES:\n:role: user\n:content: C:\\\\new\\n\\\"dir\\\"\n:END:\n* Tool calls\n* Approvals\n* Branches\n"
                    (with-temp-buffer
                      (insert-file-contents "/mock:/sessions/ses_123.org")
                      (buffer-string))))))

; IO-11: Canonical transcript message encoding, writer paragraph
; IO-4: Canonical Org transcript encoding, Section messages
(deftest emacs-as-harness-append-message-keeps-conversation-order ()
  (with-mock-fs '(("/sessions/" . nil))
    (let ((emacs-as-harness-session-root "/mock:/sessions/"))
      (emacs-as-harness--write-canonical-transcript "ses_123")
      (emacs-as-harness--append-message "ses_123" "system" "first")
      (emacs-as-harness--append-message "ses_123" "user" "see * Tool calls")
      (emacs-as-harness--append-message "ses_123" "assistant" "third")
      (assert-equal "#+TITLE: Conversation\n* Messages\n:PROPERTIES:\n:role: system\n:content: first\n:END:\n:PROPERTIES:\n:role: user\n:content: see * Tool calls\n:END:\n:PROPERTIES:\n:role: assistant\n:content: third\n:END:\n* Tool calls\n* Approvals\n* Branches\n"
                    (with-temp-buffer
                      (insert-file-contents "/mock:/sessions/ses_123.org")
                      (buffer-string))))))

; IO-11: Canonical transcript message encoding, Each field: content
; IO-13: OpenAI-style raw API interaction messages, Each field: content
(deftest emacs-as-harness-append-message-leaves-out-null-content ()
  (with-mock-fs '(("/sessions/" . nil))
    (let ((emacs-as-harness-session-root "/mock:/sessions/"))
      (emacs-as-harness--write-canonical-transcript "ses_123")
      (emacs-as-harness--append-message "ses_123" "user" "")
      (emacs-as-harness--append-message "ses_123" "assistant" nil)
      (assert-equal "#+TITLE: Conversation\n* Messages\n:PROPERTIES:\n:role: user\n:content: \n:END:\n:PROPERTIES:\n:role: assistant\n:END:\n* Tool calls\n* Approvals\n* Branches\n"
                    (with-temp-buffer
                      (insert-file-contents "/mock:/sessions/ses_123.org")
                      (buffer-string))))))
