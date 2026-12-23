;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(require 'mock-fs)
(e-unit-initialize)
(require 'emacs-as-harness)

; BR-38: Session storage root is configurable through a defcustom, Example 2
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

; DD-17: Provider time limit defcustom, ProviderSeconds doc comment
(deftest emacs-as-harness-provider-seconds-default ()
  (assert-equal 600
                (and (boundp 'emacs-as-harness-provider-seconds)
                     (symbol-value 'emacs-as-harness-provider-seconds))
                "the time limit is 600 seconds by default"))

; BR-10: Raw API model is configurable through a defcustom, Example 2
; DD-7: Raw API model defcustom, ProviderModel doc comment
(deftest emacs-as-harness-model-has-no-default ()
  (assert-equal t
                (and (boundp 'emacs-as-harness-model)
                     (null (symbol-value 'emacs-as-harness-model)))))

; BR-38: Session storage root is configurable through a defcustom, Example 1
; DD-4: Session storage root defcustom, SessionStorageRoot doc comment
; ADR-2: Keep canonical transcripts outside the Project, Decision
; UL-11: User source state, definition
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

; BR-17: User source state changes only by a change the user approved, Rule and Example 2
; UL-11: User source state, definition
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

; IO-8: Canonical transcript filename, Example
; IO-16: Canonical Org transcript encoding, Each section
; BR-17: User source state changes only by a change the user approved, Example 2
(deftest emacs-as-harness-canonical-transcript-writer ()
  (with-mock-fs '(("/sessions/" . nil) ("/project/file.txt" . "original"))
    (with-temp-buffer
      (insert "buffer original")
      (let ((emacs-as-harness-session-root "/mock:/sessions/"))
        (assert-equal "/mock:/sessions/ses_123.org"
                      (and (fboundp 'emacs-as-harness--write-canonical-transcript)
                           (emacs-as-harness--write-canonical-transcript
                            "ses_123" "/mock:/project/"))))
      ; IO-16: Canonical Org transcript encoding, Format and Example
      (assert-equal "#+TITLE: Conversation\n#+PROJECT: /mock:/project/\n* Messages\n* Tool calls\n* Approvals\n* Branches\n"
                    (with-temp-buffer
                      (insert-file-contents "/mock:/sessions/ses_123.org")
                      (buffer-string))
                    "the transcript names its Project before its sections")
      (assert-equal "original"
                    (with-temp-buffer
                      (insert-file-contents "/mock:/project/file.txt")
                      (buffer-string)))
      (assert-equal "buffer original" (buffer-string)))))

; IO-16: Canonical Org transcript encoding, Each section: PROJECT
(deftest emacs-as-harness-canonical-transcript-names-absolute-project-root ()
  (with-mock-fs '(("/sessions/" . nil))
    (let ((emacs-as-harness-session-root "/mock:/sessions/"))
      (emacs-as-harness--write-canonical-transcript "ses_123" "~/project")
      ; IO-16: Canonical Org transcript encoding, Each section: PROJECT
      (assert-equal t
                    (with-temp-buffer
                      (insert-file-contents "/mock:/sessions/ses_123.org")
                      (and (re-search-forward
                            (concat "^#\\+PROJECT: "
                                    (regexp-quote (expand-file-name "~/project/"))
                                    "$")
                            nil t)
                           t))
                    "PROJECT is the absolute path of the Project's root"))))

; UC-42: Inspect a project read-only, Main success scenario step 2
; IO-22: OpenAI-style raw API interaction messages, Each field: messages, role, and content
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

; IO-45: Canonical transcript message encoding, Format and Each field
; IO-16: Canonical Org transcript encoding, Each section: messages
(deftest emacs-as-harness-append-message ()
  (with-mock-fs '(("/sessions/" . nil))
    (let ((emacs-as-harness-session-root "/mock:/sessions/"))
      (emacs-as-harness--write-canonical-transcript "ses_123" "/mock:/project/")
      (assert-equal t
                    (and (fboundp 'emacs-as-harness--append-message)
                         (emacs-as-harness--append-message
                          "/mock:/sessions/ses_123.org" "user" "Inspect\n\"this\"")
                         t))
      (assert-equal "#+TITLE: Conversation\n#+PROJECT: /mock:/project/\n* Messages\n:PROPERTIES:\n:role: user\n:content: Inspect\\n\\\"this\\\"\n:END:\n* Tool calls\n* Approvals\n* Branches\n"
                    (with-temp-buffer
                      (insert-file-contents "/mock:/sessions/ses_123.org")
                      (buffer-string))))))

; IO-45: Canonical transcript message encoding, Each field: content
(deftest emacs-as-harness-append-message-escapes-backslash ()
  (with-mock-fs '(("/sessions/" . nil))
    (let ((emacs-as-harness-session-root "/mock:/sessions/"))
      (emacs-as-harness--write-canonical-transcript "ses_123" "/mock:/project/")
      (emacs-as-harness--append-message "/mock:/sessions/ses_123.org" "user" "C:\\new\n\"dir\"")
      (assert-equal "#+TITLE: Conversation\n#+PROJECT: /mock:/project/\n* Messages\n:PROPERTIES:\n:role: user\n:content: C:\\\\new\\n\\\"dir\\\"\n:END:\n* Tool calls\n* Approvals\n* Branches\n"
                    (with-temp-buffer
                      (insert-file-contents "/mock:/sessions/ses_123.org")
                      (buffer-string))))))

; IO-45: Canonical transcript message encoding, writer paragraph
; IO-16: Canonical Org transcript encoding, Each section: messages
(deftest emacs-as-harness-append-message-keeps-conversation-order ()
  (with-mock-fs '(("/sessions/" . nil))
    (let ((emacs-as-harness-session-root "/mock:/sessions/"))
      (emacs-as-harness--write-canonical-transcript "ses_123" "/mock:/project/")
      (emacs-as-harness--append-message "/mock:/sessions/ses_123.org" "system" "first")
      (emacs-as-harness--append-message "/mock:/sessions/ses_123.org" "user" "see * Tool calls")
      (emacs-as-harness--append-message "/mock:/sessions/ses_123.org" "assistant" "third")
      (assert-equal "#+TITLE: Conversation\n#+PROJECT: /mock:/project/\n* Messages\n:PROPERTIES:\n:role: system\n:content: first\n:END:\n:PROPERTIES:\n:role: user\n:content: see * Tool calls\n:END:\n:PROPERTIES:\n:role: assistant\n:content: third\n:END:\n* Tool calls\n* Approvals\n* Branches\n"
                    (with-temp-buffer
                      (insert-file-contents "/mock:/sessions/ses_123.org")
                      (buffer-string))))))

; IO-45: Canonical transcript message encoding, Each field: content
; IO-22: OpenAI-style raw API interaction messages, Each field: content
(deftest emacs-as-harness-append-message-leaves-out-null-content ()
  (with-mock-fs '(("/sessions/" . nil))
    (let ((emacs-as-harness-session-root "/mock:/sessions/"))
      (emacs-as-harness--write-canonical-transcript "ses_123" "/mock:/project/")
      (emacs-as-harness--append-message "/mock:/sessions/ses_123.org" "user" "")
      (emacs-as-harness--append-message "/mock:/sessions/ses_123.org" "assistant" nil)
      (assert-equal "#+TITLE: Conversation\n#+PROJECT: /mock:/project/\n* Messages\n:PROPERTIES:\n:role: user\n:content: \n:END:\n:PROPERTIES:\n:role: assistant\n:END:\n* Tool calls\n* Approvals\n* Branches\n"
                    (with-temp-buffer
                      (insert-file-contents "/mock:/sessions/ses_123.org")
                      (buffer-string))))))

; IO-45: Canonical transcript message encoding, Format
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Example 3
(deftest emacs-as-harness-transcript-is-utf-8 ()
  (let* ((emacs-as-harness-session-root
          (file-name-as-directory (make-temp-file "transcript-" t)))
         (questions 0)
         (content "é — 😀"))
    (unwind-protect
        (cl-letf (((default-value 'buffer-file-coding-system) 'latin-1)
                  ((symbol-function 'select-safe-coding-system)
                   (lambda (&rest _) (setq questions (1+ questions)) 'latin-1)))
          (let* ((coding-system-for-read 'latin-1)
                 (transcript (emacs-as-harness--write-canonical-transcript
                              "ses_123" "/tmp/é😀/")))
            (dotimes (_ 2)
              (emacs-as-harness--append-message transcript "assistant" content))
            (assert-equal 0 questions "Emacs asks for no coding system")
            (assert-equal
             (let ((drawer (concat ":PROPERTIES:\n:role: assistant\n:content: "
                                   content "\n:END:\n")))
               (concat "#+TITLE: Conversation\n#+PROJECT: /tmp/é😀/\n* Messages\n"
                       drawer drawer "* Tool calls\n* Approvals\n* Branches\n"))
             (let ((coding-system-for-read 'utf-8-unix))
               (with-temp-buffer
                 (insert-file-contents transcript)
                 (buffer-string)))
             "the transcript is UTF-8")))
      (delete-directory emacs-as-harness-session-root t))))

; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; UC-48: Get the model's answer in a Conversation, Main success scenario step 4
(deftest emacs-as-harness-append-asks-nothing-about-open-transcript ()
  (let* ((emacs-as-harness-session-root
          (file-name-as-directory (make-temp-file "transcript-" t)))
         (transcript (emacs-as-harness--write-canonical-transcript "ses_123" "/p/"))
         (lock (expand-file-name ".#ses_123.org" (file-name-directory transcript)))
         (buffer (find-file-noselect transcript))
         (create-lockfiles t)
         (questions nil))
    (unwind-protect
        (cl-letf (((symbol-function 'userlock--ask-user-about-supersession-threat)
                   (lambda (&rest _) (push 'changed questions)))
                  ((symbol-function 'ask-user-about-lock)
                   (lambda (&rest _) (push 'locked questions) t)))
          (dotimes (_ 2)
            (emacs-as-harness--append-message transcript "assistant" "x"))
          (make-symbolic-link "someone@elsewhere.1:1" lock)
          (emacs-as-harness--append-message transcript "assistant" "x")
          (assert-equal nil questions "Emacs asks nothing about the transcript")
          (assert-equal "someone@elsewhere.1:1" (file-symlink-p lock)
                        "the other Emacs's lock is left alone")
          (assert-equal 3 (with-temp-buffer
                            (insert-file-contents transcript)
                            (count-matches "^:role: assistant$"))
                        "each message is appended"))
      (kill-buffer buffer)
      (delete-directory emacs-as-harness-session-root t))))

; IO-16: Canonical Org transcript encoding, Each section: messages and tool-calls
; UC-48: Get the model's answer in a Conversation, Main success scenario step 4
(deftest emacs-as-harness-append-keeps-answer-in-transcript-with-crlf ()
  (let ((transcript (make-temp-file "transcript-")))
    (unwind-protect
        (progn
          (let ((coding-system-for-write 'utf-8-dos))
            (write-region "* Messages\n* Tool calls\n" nil transcript))
          (emacs-as-harness--append-message transcript "assistant" "é")
          (assert-equal "* Messages\n:PROPERTIES:\n:role: assistant\n:content: é\n:END:\n* Tool calls\n"
                        (let ((coding-system-for-read 'utf-8-unix))
                          (with-temp-buffer
                            (insert-file-contents transcript)
                            (buffer-string)))))
      (delete-file transcript))))

; IO-22: OpenAI-style raw API interaction messages, Format and Each field: content
(deftest emacs-as-harness-sends-agents-file-as-it-reads ()
  (let* ((root (file-name-as-directory (make-temp-file "project-" t)))
         (file (expand-file-name "AGENTS.md" root)))
    (unwind-protect
        (with-coding-priority '(iso-latin-1)
          (dolist (coding '(utf-8-unix utf-8-with-signature-unix iso-latin-1-unix))
            (let ((coding-system-for-write coding))
              (write-region "café olé" nil file))
            (assert-equal "café olé"
                          (cdr (assq 'content
                                     (car (emacs-as-harness--messages-for-user-input
                                           root "x"))))
                          (format "%s" coding))))
      (delete-directory root t))))

; HTTP clients for Emacs, What asks the user about a connection
(deftest emacs-as-harness-unload-takes-advice-away ()
  (assert-equal
   "nil"
   (with-temp-buffer
     (call-process (expand-file-name invocation-name invocation-directory)
                   nil '(t nil) nil "-Q" "--batch"
                   "-L" (file-name-directory (locate-library "emacs-as-harness"))
                   "--eval"
                   (prin1-to-string
                    '(progn
                       (require 'emacs-as-harness)
                       (unload-feature 'emacs-as-harness t)
                       (prin1 (advice-member-p 'emacs-as-harness--verify-connection
                                               'nsm-verify-connection)))))
     (buffer-string))))
