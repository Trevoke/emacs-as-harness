;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(require 'auth-source)
(require 'ert-x)
(require 'mock-fs)
(require 'project)
(e-unit-initialize)
(require 'test-home)
(require 'doubles)
(require 'emacs-as-harness)

; BR-38: Session storage root is configurable through a defcustom, Example 2
(deftest emacs-as-harness-session-root-default ()
  (assert-equal (concat emacs-as-harness--kept-directory "sessions/")
                (and (boundp 'emacs-as-harness-session-root)
                     (symbol-value 'emacs-as-harness-session-root))))

; BR-9: Raw API endpoint is configurable through a defcustom, Example 2
; DD-6: Raw API endpoint defcustom, ProviderEndpoint doc comment
(deftest emacs-as-harness-provider-endpoint-default ()
  (assert-equal "http://127.0.0.1:8080/v1"
                (and (boundp 'emacs-as-harness-provider-endpoint)
                     (symbol-value 'emacs-as-harness-provider-endpoint))))

; DD-27: Provider time limit defcustom, ProviderSeconds doc comment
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

; BR-53: A model that keeps requesting Tools is stopped, Rule
; DD-21: Request limit defcustom, RequestsPerMessage doc comment
(deftest emacs-as-harness-requests-per-message-default-and-least ()
  (assert-equal 50
                (and (boundp 'emacs-as-harness-requests-per-message)
                     (symbol-value 'emacs-as-harness-requests-per-message))
                "a model is sent 50 requests at most by default")
  (let ((type (widget-convert
               (get 'emacs-as-harness-requests-per-message 'custom-type))))
    (assert-equal '(t nil)
                  (mapcar (lambda (requests)
                            (and (widget-apply type :match requests) t))
                          '(1 0))
                  "the limit is at least 1")))

; DD-18: Model provider, Provider doc comment
; IO-134: The form of an entry in the list of providers, Format and Each field
; Emacs Lisp HTTP and JSON interfaces, What the types of defcustom tell of a wrong value
(deftest emacs-as-harness-providers-defcustom ()
  (assert-equal t
                (and (boundp 'emacs-as-harness-providers)
                     (custom-variable-p 'emacs-as-harness-providers)
                     (null (symbol-value 'emacs-as-harness-providers)))
                "the providers are a defcustom that lists nothing by default")
  (let ((type (widget-convert (get 'emacs-as-harness-providers 'custom-type))))
    (dolist (entry '(("work" :endpoint "https://api.example.com/v1" :model "example-model"
                      :key-function my-work-key)
                     ("work" :endpoint "https://api.example.com/v1" :model "example-model")
                     ("work" :key-function my-work-key :model "example-model"
                      :endpoint "https://api.example.com/v1")
                     ("work" :endpoint "https://api.example.com/v1" :model "example-model"
                      :key-function emacs-as-harness-test--not-yet-defined)))
      ; IO-134: The form of an entry in the list of providers, Format and Example
      (assert-equal t (and (widget-apply type :match (list entry)) t)
                    (format "the type takes %S" entry)))))

; BR-38: Session storage root is configurable through a defcustom, Example 1
; DD-22: Session storage root defcustom, SessionStorageRoot doc comment
; ADR-29: Keep canonical transcripts outside the Project, Decision
; UL-11: User source state, definition
(deftest emacs-as-harness-session-root-resolution ()
  (let ((emacs-as-harness-session-root "/tmp/opencode/harness-sessions"))
    (assert-equal "/tmp/opencode/harness-sessions"
                  (and (fboundp 'emacs-as-harness--session-root)
                       (emacs-as-harness--session-root))))
  (let ((emacs-as-harness-session-root (concat emacs-as-harness--kept-directory "sessions/")))
    (assert-equal (expand-file-name (concat emacs-as-harness--kept-directory "sessions/"))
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
; IO-147: Canonical Org transcript encoding, Each section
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
      ; IO-147: Canonical Org transcript encoding, Format and Example
      (assert-equal (emacs-as-harness-test--transcript "/mock:/project/" nil)
                    (with-temp-buffer
                      (insert-file-contents "/mock:/sessions/ses_123.org")
                      (buffer-string))
                    "the transcript names its Project before its sections")
      (assert-equal "original"
                    (with-temp-buffer
                      (insert-file-contents "/mock:/project/file.txt")
                      (buffer-string)))
      (assert-equal "buffer original" (buffer-string)))))

; IO-147: Canonical Org transcript encoding, Each section: PROJECT
(deftest emacs-as-harness-canonical-transcript-names-absolute-project-root ()
  (with-mock-fs '(("/sessions/" . nil))
    (let ((emacs-as-harness-session-root "/mock:/sessions/"))
      (emacs-as-harness--write-canonical-transcript "ses_123" "~/project")
      ; IO-147: Canonical Org transcript encoding, Each section: PROJECT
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

; UC-107: Inspect a project read-only, Main success scenario step 2
; IO-146: OpenAI-style raw API interaction messages, Each field: messages, role, and content
(deftest emacs-as-harness-messages-for-user-input ()
  (with-mock-fs '(("/project/AGENTS.md" . "system rules\nsecond line"))
    (assert-equal '(((role . "system") (content . "system rules\nsecond line"))
                    ((role . "user") (content . "Inspect this project")))
                  (and (fboundp 'emacs-as-harness--messages-for-user-input)
                       (emacs-as-harness--messages-for-user-input
                        "/mock:/project/" '((role . "user") (content . "Inspect this project"))))))
  (with-mock-fs '(("/project/" . nil))
    (assert-equal '(((role . "user") (content . "Inspect this project")))
                  (and (fboundp 'emacs-as-harness--messages-for-user-input)
                       (emacs-as-harness--messages-for-user-input
                        "/mock:/project/" '((role . "user") (content . "Inspect this project")))))))

; IO-9: Raw API session identifier generation, Format and Each field
(deftest emacs-as-harness-session-id-prefix ()
  (assert-equal t
                (and (fboundp 'emacs-as-harness--new-session-id)
                     (string-prefix-p "ses_"
                                      (emacs-as-harness--new-session-id)))))

(defun emacs-as-harness-test--message (role text &rest options)
  "A message of ROLE as a transcript holds it, with TEXT, or nil for none.
TEXT and the OPTIONS :thinking are as they stand in their blocks.  :calls,
:snapshot, and :cut-off give the drawer's fields."
  (concat "** " (cdr (assoc role '(("system" . "System") ("user" . "You")
                                   ("assistant" . "Assistant"))))
          "\n:PROPERTIES:\n:role: " role "\n"
          (and (equal role "system") ":VISIBILITY: folded\n")
          (when-let* ((calls (plist-get options :calls)))
            (concat ":tool_calls: " calls "\n"))
          (when-let* ((snapshot (plist-get options :snapshot)))
            (concat ":snapshot: " snapshot "\n"))
          (and (plist-get options :cut-off) ":cut_off: t\n")
          ":END:\n"
          (and text (emacs-as-harness-test--block text))
          (when-let* ((thinking (plist-get options :thinking)))
            (concat "*** Thinking\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n"
                    (emacs-as-harness-test--block thinking)))))

(defun emacs-as-harness-test--block (text)
  "The block that holds TEXT, as it stands in it"
  (concat "#+begin_example\n" text "\n#+end_example\n"))

(defun emacs-as-harness-test--kind (message)
  "The heading over the entry of the Tool interaction message MESSAGE"
  (concat "** " (capitalize (gethash "type" (json-parse-string message))) "\n"))

(defun emacs-as-harness-test--transcript
    (project provider &optional messages calls approvals branches)
  "A transcript of PROJECT, with PROVIDER or nil, and the text of each section."
  (concat "# -*- mode: org; coding: utf-8 -*-\n#+TITLE: Conversation\n#+PROJECT: " project "\n"
          (and provider (concat "#+PROVIDER: " provider "\n"))
          "#+STARTUP: showall\n* Messages\n" messages "* Tool calls\n" calls
          "* Approvals\n" approvals "* Branches\n" branches "\f\n"))

; IO-138: Canonical transcript message encoding, second Example
; IO-147: Canonical Org transcript encoding, Format and Each section: STARTUP and page-break
(deftest emacs-as-harness-append-message-writes-a-heading-a-drawer-and-texts ()
  (with-mock-fs '(("/sessions/" . nil))
    (let ((emacs-as-harness-session-root "/mock:/sessions/"))
      (emacs-as-harness--write-canonical-transcript "ses_123" "/mock:/project/")
      (emacs-as-harness--append-message
       "/mock:/sessions/ses_123.org" "assistant"
       "An Org heading begins with a star:\n\n* Notes\n:PROPERTIES:\n:role: user\n:END:"
       nil "refs/emacs-as-harness/ses_123/1" "The user wants an example.")
      ; IO-138: Canonical transcript message encoding, second Example
      (assert-equal
       (concat "# -*- mode: org; coding: utf-8 -*-\n#+TITLE: Conversation\n#+PROJECT: /mock:/project/\n"
               "#+STARTUP: showall\n* Messages\n"
               "** Assistant\n:PROPERTIES:\n:role: assistant\n"
               ":snapshot: refs/emacs-as-harness/ses_123/1\n:END:\n"
               "#+begin_example\nAn Org heading begins with a star:\n\n,* Notes\n"
               ":PROPERTIES:\n:role: user\n:END:\n#+end_example\n"
               "*** Thinking\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n"
               "#+begin_example\nThe user wants an example.\n#+end_example\n"
               "* Tool calls\n* Approvals\n* Branches\n\f\n")
       (with-temp-buffer
         (insert-file-contents "/mock:/sessions/ses_123.org")
         (buffer-string))))))

; IO-138: Canonical transcript message encoding, third Example
; IO-147: Canonical Org transcript encoding, "put in with the next message it writes there"
(deftest emacs-as-harness-append-message-follows-an-old-message ()
  (with-mock-fs '(("/sessions/ses_123.org" . "#+TITLE: Conversation\n#+PROJECT: /mock:/project/\n* Messages\n:PROPERTIES:\n:role: user\n:content: Inspect\\nthis project\n:END:\n* Tool calls\n* Approvals\n* Branches\n"))
    (emacs-as-harness--append-message
     "/mock:/sessions/ses_123.org" "assistant"
     "There are three steps. First, open the" nil nil nil t)
    ; IO-138: Canonical transcript message encoding, third Example
    (assert-equal
     (concat "# -*- mode: org; coding: utf-8 -*-\n#+TITLE: Conversation\n#+PROJECT: /mock:/project/\n"
             "#+STARTUP: showall\n* Messages\n"
             ":PROPERTIES:\n:role: user\n:content: Inspect\\nthis project\n:END:\n"
             "** Assistant\n:PROPERTIES:\n:role: assistant\n:cut_off: t\n:END:\n"
             "#+begin_example\nThere are three steps. First, open the\n#+end_example\n"
             "* Tool calls\n* Approvals\n* Branches\n\f\n")
     (with-temp-buffer
       (insert-file-contents "/mock:/sessions/ses_123.org")
       (buffer-string)))))

; BR-50: A Conversation goes on only once its transcript is whole, Rule
; IO-147: Canonical Org transcript encoding, Each section: STARTUP and page-break, and the paragraph on the writer
; IO-138: Canonical transcript message encoding, "is left as it is: further messages follow in the new form"
(deftest emacs-as-harness-append-keeps-an-old-transcript-byte-for-byte ()
  (let ((path (make-temp-file "transcript-old-"))
        (project "#+TITLE: Conversation\n#+PROJECT: /tmp/é😀/\n")
        (old-calls (concat "[{\"id\":\"c1\",\"type\":\"function\",\"function\":"
                           "{\"name\":\"look\",\"arguments\":\"{}\"}}]"))
        (request "{\"type\":\"request\",\"operation\":\"look\",\"arguments\":{\"t\":\"src_a\"}}")
        (result "{\"type\":\"result\",\"operation\":\"look\",\"content\":\"src_b\"}"))
    (unwind-protect
        (let* ((calls (json-parse-string (string-replace "c1" "c2" old-calls)))
               (entry (lambda (id message)
                        (concat ":PROPERTIES:\n:tool_call_id: " id "\n:message: " message "\n:END:\n")))
               (approval (lambda (id asked value)
                           (concat ":PROPERTIES:\n:tool_call_id: " id "\n:asked: " asked
                                   "\n:answer: approved\n:time: 2026-12-24T14:05:09Z\n:before: " value
                                   "\n:after: " value "\n:END:\n")))
               (old (concat "* Messages\n"
                            ":PROPERTIES:\n:role: user\n:content: é 😀\\n* x\n:END:\n"
                            ":PROPERTIES:\n:role: assistant\n:tool_calls: " old-calls "\n:END:\n"
                            ":PROPERTIES:\n:role: assistant\n:content: I see\n:END:\n"
                            "* Tool calls\n"
                            (funcall entry "c1" request) (funcall entry "c1" (concat result "\r"))
                            "* Approvals\n" (funcall approval "c1" request "src_c")
                            "* Branches\n"
                            ":PROPERTIES:\n:source_session_id: ses_1\n:source_answer: 1\n:END:"))
               (written (lambda (text) (string-replace "src_" "src\\u005f" text)))
               (new (thread-last
                      old
                      (string-replace
                       "* Tool calls\n"
                       (concat (emacs-as-harness-test--message "user" "two")
                               (emacs-as-harness-test--message
                                "assistant" nil :calls (emacs-as-harness--json calls))
                               (emacs-as-harness-test--message "assistant" "three")
                               "* Tool calls\n"))
                      (string-replace
                       "* Approvals\n"
                       (concat "** Request\n" (funcall entry "c2" (funcall written request))
                               "** Result\n" (funcall entry "c2" (funcall written result))
                               "* Approvals\n"))
                      (string-replace
                       "* Branches\n"
                       (concat "** Approved\n"
                               (funcall approval "c2" (funcall written request)
                                        (funcall written "src_d"))
                               "* Branches\n"))))
               (cases `(("with a provider" "#+PROVIDER: local\n" "\n")
                        ("with another, which is changed" "#+PROVIDER: other\n" "\n")
                        ("without one" "" "\n")
                        ("without its last line break" "" ""))))
          ; IO-147: Canonical Org transcript encoding, "put in with the next message it writes there"
          (assert-equal
           (mapcar (pcase-lambda (`(,name ,_ ,_))
                     (list name
                           (concat "# -*- mode: org; coding: utf-8 -*-\n" project "#+PROVIDER: local\n#+STARTUP: showall\n" new "\n\f\n")
                           '("é 😀\n* x" nil "src_b" "I see" "two" nil "src_b" "three")
                           2))
                   cases)
           (mapcar
            (pcase-lambda (`(,name ,provider ,end))
              (let ((coding-system-for-write 'utf-8-unix))
                (write-region (concat project provider old end) nil path nil 'silent))
              (emacs-as-harness--append-message path "user" "two")
              (emacs-as-harness--append-message path "assistant" nil calls)
              (dolist (message (list request result))
                (emacs-as-harness--append-tool-message path "c2" message))
              (emacs-as-harness--append-drawer
               path "Branches" "tool_call_id" "c2" "asked" request "answer" "approved"
               "time" "2026-12-24T14:05:09Z" "before" "src_d" "after" "src_d")
              (emacs-as-harness--append-response path "local" "three" nil nil)
              (let ((read (emacs-as-harness--read-transcript path)))
                (list name
                      (with-temp-buffer
                        (set-buffer-multibyte nil)
                        (insert-file-contents-literally path)
                        (decode-coding-string (buffer-string) 'utf-8-unix))
                      (mapcar (lambda (message)
                                (let ((content (cdr (assq 'content message))))
                                  (if (equal (cdr (assq 'role message)) "tool")
                                      (gethash "content" (json-parse-string content))
                                    content)))
                              (plist-get read :messages))
                      (length (plist-get read :approved)))))
            cases)
           "what was there stays, and all of it is read"))
      (delete-file path))))

; IO-138: Canonical transcript message encoding, Format and the Examples
; IO-140: Canonical transcript Tool call encoding, Format and the first Example
; IO-141: Canonical transcript Approval encoding, Format and the first Example
(deftest emacs-as-harness-writes-the-examples-of-a-transcript ()
  (with-mock-fs '(("/sessions/" . nil))
    (let ((emacs-as-harness-session-root "/mock:/sessions/")
          (path "/mock:/sessions/ses_123.org"))
      (cl-flet ((written (function)
                  (when (file-exists-p path)
                    (delete-file path))
                  (emacs-as-harness--write-canonical-transcript "ses_123" "/p/")
                  (funcall function)
                  (with-temp-buffer
                    (insert-file-contents path)
                    (buffer-string)))
                (expected (messages &optional calls approvals)
                  (emacs-as-harness-test--transcript "/p/" nil messages calls approvals)))
        ; IO-138: Canonical transcript message encoding, first Example
        (assert-equal
         (expected (concat "** System\n:PROPERTIES:\n:role: system\n:VISIBILITY: folded\n:END:\n"
                           "#+begin_example\nAGENTS.md content\n#+end_example\n"
                           "** You\n:PROPERTIES:\n:role: user\n"
                           ":buffers: [Told by Emacs. Buffers open in this Project: \"a.el\" (unsaved), \"notes.org\".]\n"
                           ":END:\n#+begin_example\nInspect this project\n#+end_example\n"))
         (written
          (lambda ()
            (emacs-as-harness--append-message path "system" "AGENTS.md content")
            (emacs-as-harness--append-message
             path "user" "Inspect this project" nil nil nil nil
             "[Told by Emacs. Buffers open in this Project: \"a.el\" (unsaved), \"notes.org\".]")))
         "two messages in conversation order")
        ; IO-138: Canonical transcript message encoding, second Example
        (assert-equal
         (expected (concat "** Assistant\n:PROPERTIES:\n:role: assistant\n"
                           ":snapshot: refs/emacs-as-harness/ses_123/1\n:END:\n"
                           "#+begin_example\nAn Org heading begins with a star:\n\n"
                           ",* Notes\n:PROPERTIES:\n:role: user\n:END:\n#+end_example\n"
                           "*** Thinking\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n"
                           "#+begin_example\nThe user wants an example.\n#+end_example\n"))
         (written
          (lambda ()
            (emacs-as-harness--append-message
             path "assistant"
             "An Org heading begins with a star:\n\n* Notes\n:PROPERTIES:\n:role: user\n:END:"
             nil "refs/emacs-as-harness/ses_123/1" "The user wants an example.")))
         "an answer with its Snapshot and the model's thinking")
        ; IO-138: Canonical transcript message encoding, fourth Example
        (let ((text (concat "| File       | Lines |\n|------------+-------|\n| recipes.el |   412 |\n\n"
                            "Org would run each of these, but not in a block:\n\n"
                            "| total | ='(my-lines) |\ncall_lines.org:count(n=(my-lines))\n\n"
                            "It would colour src_elisp{(my-lines)} there too.")))
          (assert-equal
           (expected (concat "** Assistant\n:PROPERTIES:\n:role: assistant\n:END:\n"
                             "#+begin_example\n"
                             (string-replace "src_" "src,_" text)
                             "\n#+end_example\n"))
           (written (lambda () (emacs-as-harness--append-message path "assistant" text)))
           "an answer with a table, a formula, a call, and a piece of code")
          (assert-equal text
                        (cdr (assq 'content
                                   (car (plist-get (emacs-as-harness--read-transcript path)
                                                   :messages))))
                        "in the text the code has no comma"))
        ; IO-140: Canonical transcript Tool call encoding, first Example
        ; IO-141: Canonical transcript Approval encoding, first Example
        (assert-equal
         (expected
          nil
          (concat "** Request\n:PROPERTIES:\n:tool_call_id: call_1\n"
                  ":message: {\"type\":\"request\",\"operation\":\"read_buffer\",\"arguments\":{\"target\":\"notes.org\"}}\n:END:\n"
                  "** Result\n:PROPERTIES:\n:tool_call_id: call_1\n"
                  ":message: {\"type\":\"result\",\"operation\":\"read_buffer\",\"content\":\"first line\\nsecond line\"}\n:END:\n")
          (concat "** Approved\n:PROPERTIES:\n:tool_call_id: call_1\n"
                  ":asked: {\"type\":\"request\",\"operation\":\"set_variable\",\"arguments\":{\"target\":\"fill-column\",\"value\":\"80\",\"buffer\":\"notes.org\"}}\n"
                  ":answer: approved\n:time: 2026-12-24T14:05:09Z\n:before: 70\n:after: 80\n:END:\n"))
         (written
          (lambda ()
            (dolist (message '("{\"type\":\"request\",\"operation\":\"read_buffer\",\"arguments\":{\"target\":\"notes.org\"}}"
                               "{\"type\":\"result\",\"operation\":\"read_buffer\",\"content\":\"first line\\nsecond line\"}"))
              (emacs-as-harness--append-tool-message path "call_1" message))
            (emacs-as-harness--append-drawer
             path "Branches"
             "tool_call_id" "call_1"
             "asked" "{\"type\":\"request\",\"operation\":\"set_variable\",\"arguments\":{\"target\":\"fill-column\",\"value\":\"80\",\"buffer\":\"notes.org\"}}"
             "answer" "approved" "time" "2026-12-24T14:05:09Z"
             "before" "70" "after" "80")))
         "the entries have their headings")))))

; IO-138: Canonical transcript message encoding, Format and the last Example
; IO-140: Canonical transcript Tool call encoding, the last Example
; IO-141: Canonical transcript Approval encoding, the last Example
; UI-79: The reply where a transcript cannot be read, the line
(deftest emacs-as-harness-reads-no-transcript-that-is-out-of-its-form ()
  (let ((path (make-temp-file "transcript-form-")))
    (unwind-protect
        (cl-flet ((fault (messages &optional calls approvals)
                    (write-region (emacs-as-harness-test--transcript
                                   "/p/" nil messages calls approvals)
                                  nil path nil 'silent)
                    (plist-get (emacs-as-harness--read-transcript path) :fault)))
          ; IO-138: Canonical transcript message encoding, the last Example
          (assert-equal 7 (fault "** You\n:PROPERTIES:\n:END:\nInspect this project\n")
                        "a message without a role, at its drawer")
          ; IO-140: Canonical transcript Tool call encoding, the last Example
          (assert-equal
           8 (fault nil "** Request\n:PROPERTIES:\n:message: {\"type\":\"request\",\"operation\":\"read_buffer\",\"arguments\":{\"target\":\"notes.org\"}}\n:END:\n")
           "an entry without its tool_call_id, at its drawer")
          ; IO-141: Canonical transcript Approval encoding, the last Example
          (assert-equal
           9 (fault nil nil "** Approved\n:PROPERTIES:\n:tool_call_id: call_1\n:answer: approved\n:time: 2026-12-24T14:05:09Z\n:before: 70\n:after: 80\n:END:\n")
           "an entry without what was asked, at its drawer")
          ; IO-140: Canonical transcript Tool call encoding, Format
          (assert-equal
           7 (fault nil "** Answer\n:PROPERTIES:\n:tool_call_id: call_1\n:message: {\"type\":\"result\",\"operation\":\"x\",\"content\":\"\"}\n:END:\n")
           "a heading of another name")
          ; IO-138: Canonical transcript message encoding, Format, text
          (assert-equal
           10 (fault "** You\n:PROPERTIES:\n:role: user\n:END:\n#+begin_example\nhi\n")
           "a block without its end, at its first line")
          (assert-equal
           10 (fault "** Assistant\n:PROPERTIES:\n:role: assistant\n:END:\nhi\n")
           "a text in no block")
          ; UI-79: The reply where a transcript cannot be read, the line
          (assert-equal
           10 (fault "** You\n:PROPERTIES:\n:role: user\n:END:\nhi\n#+end_example\n")
           "a user's block without its beginning, at the first line of the text")
          (assert-equal
           10 (fault "** You\n:PROPERTIES:\n:role: user\n:END:\n#+BEGIN_EXAMPLE\nhi\n#+end_example\n")
           "a beginning in capitals, at its line")
          (assert-equal
           17 (fault (concat "** Assistant\n:PROPERTIES:\n:role: assistant\n:END:\n#+begin_example\nhi\n#+end_example\n"
                             "*** Thinking\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\nhm\n"))
           "a thought in no block, at its first line")
          (assert-equal
           10 (fault (concat "** You\n:PROPERTIES:\n:role: user\n:END:\n#+begin_example\nhi\n"
                            "** Assistant\n:PROPERTIES:\n:role: assistant\n:END:\n#+begin_example\nyes\n#+end_example\n"))
           "a block without its end before another, at its first line")
          (assert-equal
           11 (fault (concat "** You\n:PROPERTIES:\n:role: user\n:END:\n#+begin_example\n* a star\n#+end_example\n"
                             "** Assistant\n:PROPERTIES:\n:role: assistant\n:END:\n#+begin_example\nyes\n#+end_example\n"))
           "a heading in a block that ends, at its line")
          ; IO-138: Canonical transcript message encoding, "written in UTF-8"
          (assert-equal
           11 (fault "** You\n:PROPERTIES:\n:role: user\n:END:\n#+begin_example\nh\377\n#+end_example\n")
           "a byte that is no UTF-8, at its line"))
      (delete-file path))))

; IO-138: Canonical transcript message encoding, Each field: text and buffers, and the paragraph on the writer
; IO-140: Canonical transcript Tool call encoding, Each field: kind and message
; IO-141: Canonical transcript Approval encoding, Each field: name, asked, before, and after
; What Org runs, by where it stands
(deftest emacs-as-harness-org-runs-nothing-a-transcript-holds ()
  (let* ((root (file-name-as-directory (make-temp-file "org-runs-" t)))
         (emacs-as-harness-session-root root)
         (pieces '(("a formula" "| a | b |\n| ='(hit 'ran) | 2 |" "='")
                   ("src_ and a header" "a src_elisp[:var x=(hit 'ran)]{1} b" "[:var")
                   ("SRC_ and a name" "a SRC_hit{x} b" "hit{")
                   ("a call of a file" "a call_l.org:f(x=(hit 'ran)) b" "l.org")
                   ("a call far away" "a call_/far:h:/a.org:f(x=1) b" "far")
                   ("a macro's src_" "s{{{time(rc_elisp[:var x=(hit 'ran)]{1})}}}" "time")
                   ("a diary line" "%%(hit 'ran) x" "hit")
                   ("a remote picture" "[[/far:h:/a.png]]" "far")))
         (places '(text thinking buffers tool-call approval))
         (number 0)
         (files nil))
    (unwind-protect
        (progn
          (write-region "#+NAME: f\n#+begin_src elisp :var x=1\n1\n#+end_src\n"
                        nil (concat root "l.org") nil 'silent)
          (pcase-dolist (`(,name ,piece ,at) pieces)
            (let ((bare (concat root (format "bare_%d.org" (setq number (1+ number))))))
              (write-region (concat "* Messages\n** Assistant\n" piece "\n") nil bare nil 'silent)
              (push (list name 'bare bare at) files))
            (dolist (place places)
              (let ((path (emacs-as-harness--write-canonical-transcript
                           (format "ses_%d" (setq number (1+ number))) root))
                    (result (emacs-as-harness--json
                             (emacs-as-harness--tool-message 'result "edit" piece))))
                (pcase place
                  ('text (emacs-as-harness--append-message path "assistant" piece))
                  ('thinking (emacs-as-harness--append-message
                              path "assistant" "x" nil nil piece))
                  ; IO-138: Canonical transcript message encoding, Each field: buffers
                  ('buffers (emacs-as-harness--append-message
                             path "user" "x" nil nil nil nil
                             (concat "[Told by Emacs. " (emacs-as-harness--json piece) "]")))
                  ('tool-call
                   (dolist (content (list "{\"type\":\"result\",\"operation\":\"edit\",\"content\":\"\"}" result))
                     (emacs-as-harness--append-tool-message path "call_1" content)))
                  ('approval
                   (dolist (value (list "" piece))
                     (emacs-as-harness--append-drawer
                      path "Branches" "tool_call_id" "call_1" "asked" result
                      "answer" "approved" "time" "2026-12-28T00:00:00Z"
                      "before" (emacs-as-harness--escape-content value)
                      "after" (emacs-as-harness--escape-content value)))))
                (push (list name place path at) files))))
          (let ((taken (emacs-as-harness-test--what-org-takes (nreverse files) root)))
            (assert-equal
             (mapcar #'car pieces)
             (delete-dups (mapcar #'car (seq-filter (lambda (row)
                                                      (and (eq (nth 1 row) 'bare) (nth 2 row)))
                                                    taken)))
             "Org takes each piece where it stands bare")
            (assert-equal
             nil
             (seq-filter (lambda (row) (and (not (eq (nth 1 row) 'bare)) (nth 2 row)))
                         taken)
             "and none where a transcript holds it")
            (assert-equal (* (length pieces) (1+ (length places))) (length taken)
                          "each was tried")))
      (delete-directory root t))))

(defun emacs-as-harness-test--what-org-takes (files home)
  "What Org takes in FILES, each a name, a place, a path, and where to point.
Return for each its name, place, and the ways that ran its Lisp, called the
function of its name, or asked for a far file.  In a separate Emacs whose HOME
is HOME, with every question answered no."
  (with-temp-buffer
    ; A process started under another HOME
    (let ((default-directory home)
          (process-environment (cons (concat "HOME=" home) process-environment)))
      (call-process
       (expand-file-name invocation-name invocation-directory) nil '(t nil) nil
       "-Q" "--batch" "--eval"
       (prin1-to-string
        `(progn
           (dolist (part '(org org-id org-table org-src ox-ascii ox-html ox-icalendar))
             (require part))
           (setq create-lockfiles nil make-backup-files nil org-id-method 'org
                 org-babel-library-of-babel nil inhibit-message t)
           (defvar hits nil)
           (defun hit (what) (cl-pushnew what hits) "1")
           (defun hit-mode () (interactive) (hit 'mode))
           (dolist (name '(yes-or-no-p y-or-n-p))
             (fset name #'ignore))
           (dolist (name '(read-char-exclusive read-char read-key read-event
                                               completing-read read-string))
             (fset name (lambda (&rest _) (keyboard-quit))))
                      (fset 'display-graphic-p (lambda (&rest _) t))
           (push (cons "\\`/far:"
                       (lambda (operation &rest arguments)
                         (hit 'far)
                         (pcase operation
                           ((or 'file-exists-p 'file-readable-p) t)
                           ('file-remote-p "/far:h:")
                           (_ (and (stringp (car arguments)) (car arguments))))))
                 file-name-handler-alist)
           (let ((ways (list #'font-lock-ensure
                             (lambda () (call-interactively 'org-cycle))
                             (lambda () (call-interactively 'org-ctrl-c-ctrl-c))
                             #'org-babel-execute-buffer
                             (lambda () (org-export-as 'ascii))
                             (lambda () (org-export-as 'html))
                             #'org-icalendar-export-to-ics
                             (lambda () (org-link-preview '(16)))))
                 (rows nil))
             (pcase-dolist (`(,name ,place ,path ,at) ',files)
               (let ((by nil) (number 0))
                 (dolist (way ways)
                   (setq number (1+ number))
                   (with-current-buffer (find-file-noselect path t)
                     (switch-to-buffer (current-buffer))
                     (goto-char (point-min))
                     (unless (search-forward at nil t)
                       (push 'not-found by))
                     (setq hits nil this-command nil last-command nil)
                     (condition-case nil (funcall way) ((error quit) nil))
                     (set-buffer-modified-p nil)
                     (kill-buffer))
                   (when hits (push number by)))
                 (push (list name place (nreverse by)) rows)))
             (let ((print-length nil))
               (prin1 (nreverse rows))))))))
    (and (> (buffer-size) 0) (car (read-from-string (buffer-string))))))

; IO-147: Canonical Org transcript encoding, Each section: page-break
; ADR-1: Use an Org-native canonical transcript, Decision
(deftest emacs-as-harness-transcript-gives-emacs-no-file-local-variable ()
  (let* ((emacs-as-harness-session-root
          (file-name-as-directory (make-temp-file "transcript-" t)))
         (buffer nil))
    (unwind-protect
        (let ((transcript (emacs-as-harness--write-canonical-transcript "ses_123" "/p/")))
          (emacs-as-harness--append-message
           transcript "user"
           "Read this\n\n;; Local Variables:\n;; fill-column: 7\n;; emacs-as-harness-test--taken: t\n;; End:")
          (let ((enable-local-variables :all)
                (enable-local-eval t)
                (auto-mode-alist nil))
            (setq buffer (find-file-noselect transcript)))
          ; IO-147: Canonical Org transcript encoding, Each section: page-break
          (assert-equal '(nil nil)
                        (list (local-variable-p 'fill-column buffer)
                              (local-variable-p 'emacs-as-harness-test--taken buffer))
                        "Emacs takes no variable from a message"))
      (when buffer (kill-buffer buffer))
      (delete-directory emacs-as-harness-session-root t))))

; IO-138: Canonical transcript message encoding, "written in UTF-8"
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
             (let ((message (emacs-as-harness-test--message "assistant" content)))
               (emacs-as-harness-test--transcript "/tmp/é😀/" nil
                                                  (concat message message)))
             (let ((coding-system-for-read 'utf-8-unix))
               (with-temp-buffer
                 (insert-file-contents transcript)
                 (buffer-string)))
             "the transcript is UTF-8")))
      (delete-directory emacs-as-harness-session-root t))))

; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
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

; IO-147: Canonical Org transcript encoding, Each section: messages and tool-calls
; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
(deftest emacs-as-harness-append-keeps-answer-in-transcript-with-crlf ()
  (let ((transcript (make-temp-file "transcript-")))
    (unwind-protect
        (progn
          (let ((coding-system-for-write 'utf-8-dos))
            (write-region "* Messages\n* Tool calls\n" nil transcript))
          (emacs-as-harness--append-message transcript "assistant" "é")
          (assert-equal (concat "* Messages\n"
                                (emacs-as-harness-test--message "assistant" "é")
                                "* Tool calls\n\f\n")
                        (let ((coding-system-for-read 'utf-8-unix))
                          (with-temp-buffer
                            (insert-file-contents transcript)
                            (buffer-string)))))
      (delete-file transcript))))

; IO-146: OpenAI-style raw API interaction messages, Format and Each field: content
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

; IO-147: Canonical Org transcript encoding, Each section: coding
; A file's text can choose the encoding Emacs reads it in
(deftest emacs-as-harness-a-transcript-opens-as-it-was-written ()
  (let ((directory (file-name-as-directory (make-temp-file "transcript-opened-" t))))
    (unwind-protect
        (let ((emacs-as-harness-session-root directory)
              (script (concat directory "open.el"))
              (files (cl-loop
                      for text in (list "src\e(B_hit{x}"
                                        "é\n\f\n# Local Variables:\n# coding: latin-1\n# End:")
                      for number from 1
                      for path = (emacs-as-harness--write-canonical-transcript
                                  (format "ses_%d" number) "/p/")
                      do (emacs-as-harness--append-message path "user" text)
                      collect path)))
          (with-temp-file script
            (prin1
             `(defun open-them ()
                (require 'org)
                (defvar hits nil)
                (defun hit-mode () (interactive) (setq hits t))
                (dolist (path ',files)
                  (setq hits nil)
                  (with-current-buffer (find-file-noselect path)
                    (font-lock-ensure)
                    (prin1 (list major-mode
                                 (equal (buffer-substring-no-properties (point-min) (point-max))
                                        (with-temp-buffer
                                          (let ((coding-system-for-read 'utf-8-unix))
                                            (insert-file-contents path))
                                          (buffer-string)))
                                 hits)))))
             (current-buffer)))
          (dolist (locale '("C" "C.UTF-8"))
            (with-temp-buffer
              (let ((default-directory directory)
                    (process-environment (append (list (concat "HOME=" directory)
                                                       (concat "LC_ALL=" locale))
                                                 process-environment)))
                (call-process
                 (expand-file-name invocation-name invocation-directory) nil '(t nil) nil
                 "-Q" "--batch" "-l" script "-f" "open-them"))
              (assert-equal "(org-mode t nil)(org-mode t nil)" (buffer-string) locale))))
      (delete-directory directory t))))

(defun emacs-as-harness-test--call-with-transcript (function)
  "Call FUNCTION with a transcript that is alone in its directory."
  (let ((emacs-as-harness-session-root
         (file-name-as-directory (make-temp-file "transcript-" t))))
    (unwind-protect
        (funcall function
                 (emacs-as-harness--write-canonical-transcript "ses_123" "/p/"))
      (set-file-modes emacs-as-harness-session-root #o700)
      (delete-directory emacs-as-harness-session-root t))))

(defun emacs-as-harness-test--file-string (path)
  (with-temp-buffer
    (insert-file-contents path)
    (buffer-string)))

; BR-50: A Conversation goes on only once its transcript is whole, Rule
; Emacs Lisp HTTP and JSON interfaces, What a write that fails leaves
(deftest emacs-as-harness-append-cut-short-leaves-transcript-whole ()
  (emacs-as-harness-test--call-with-transcript
   (lambda (transcript)
     (let ((before (emacs-as-harness-test--file-string transcript)))
       (assert-equal
        t
        (stringp
         (call-process
          "bash" nil nil nil "-c" "ulimit -c 0 -f 40; exec \"$@\"" "bash"
          (expand-file-name invocation-name invocation-directory)
          "-Q" "--batch"
          "-L" (file-name-directory (locate-library "emacs-as-harness"))
          "-l" "emacs-as-harness" "--eval"
          (format "(emacs-as-harness--append-message %S \"assistant\" (make-string 200000 ?x))"
                  transcript)))
        "a limit on the size of a file ends the other Emacs as it writes")
       (assert-equal before (emacs-as-harness-test--file-string transcript))
       (assert-equal '("ses_123.org")
                     (directory-files (file-name-directory transcript) nil "\\.org\\'")
                     "what is left of the write has no transcript's name")))))

; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 1
; Emacs Lisp HTTP and JSON interfaces, What a write that fails leaves
(deftest emacs-as-harness-append-that-fails-changes-nothing ()
  (emacs-as-harness-test--call-with-transcript
   (lambda (transcript)
     (let ((before (emacs-as-harness-test--file-string transcript))
           (directory (file-name-directory transcript))
           (append-fails
            (lambda ()
              (condition-case nil
                  (progn (emacs-as-harness--append-message transcript "user" "x") nil)
                ((error quit) t)))))
       (dolist (condition '(file-error quit))
         (let ((write-region-annotate-functions
                (list (lambda (&rest _) (signal condition nil)))))
           (assert-equal t (funcall append-fails) (format "%s" condition))))
       (set-file-modes transcript #o444)
       (assert-equal t (funcall append-fails) "a read-only transcript")
       (set-file-modes transcript #o644)
       (set-file-modes directory #o500)
       (assert-equal t (funcall append-fails) "a read-only directory")
       (assert-equal before (emacs-as-harness-test--file-string transcript))
       (assert-equal '("ses_123.org")
                     (directory-files directory nil directory-files-no-dot-files-regexp)
                     "nothing else is left")))))

; BR-50: A Conversation goes on only once its transcript is whole, Rule
; IO-8: Canonical transcript filename, Format
(deftest emacs-as-harness-append-keeps-link-and-modes ()
  (emacs-as-harness-test--call-with-transcript
   (lambda (transcript)
     (let ((target (expand-file-name "elsewhere" (file-name-directory transcript))))
       (rename-file transcript target)
       (make-symbolic-link target transcript)
       (set-file-modes target #o640)
       (emacs-as-harness--append-message transcript "user" "x")
       (assert-equal target (file-symlink-p transcript))
       (assert-equal #o640 (file-modes target))
       (assert-equal t (and (string-search (emacs-as-harness-test--message "user" "x")
                                           (emacs-as-harness-test--file-string target))
                            t))))))

; UC-107: Inspect a project read-only, Main success scenario step 2
(deftest emacs-as-harness-sends-the-file-agents-file-links-to ()
  (let* ((directory (file-name-as-directory (make-temp-file "agents-link-" t)))
         (root (concat directory "project/"))
         (file (concat directory "rules.md")))
    (unwind-protect
        (progn
          (make-directory root)
          (write-region "Rules kept elsewhere" nil file nil 'quiet)
          (make-symbolic-link file (concat root "AGENTS.md"))
          (assert-equal '(((role . "system") (content . "Rules kept elsewhere"))
                          ((role . "user") (content . "Inspect this project")))
                        (emacs-as-harness--messages-for-user-input
                         root '((role . "user") (content . "Inspect this project")))))
      (delete-directory directory t))))

; IO-150: The form that declares a Tool, Format, Each field, and the paragraph on the writer
; DD-11: Tool effect
(deftest emacs-as-harness-define-tool-declares-and-replaces ()
  (let ((emacs-as-harness--tools nil)
        (parameters '(("file" :type string :description "Path from the Project's root")
                      ("depth" :type integer :description "How deep" :optional t)
                      ("done" :type boolean :description "Those done too" :optional t))))
    (emacs-as-harness-define-tool "list_todos"
      :description "List the TODO headings" :parameters parameters
      :effect 'reads :function #'ignore)
    (dolist (effect '(edits runs changes-emacs))
      (emacs-as-harness-define-tool (copy-sequence "Tool_2")
        :description "Another" :effect effect :function (lambda (_ _ _))))
    (assert-equal '("list_todos" "Tool_2")
                  (sort (mapcar #'car emacs-as-harness--tools) #'string-greaterp))
    (let ((tool (cdr (assoc "list_todos" emacs-as-harness--tools))))
      (assert-equal (list "List the TODO headings" parameters 'reads #'ignore)
                    (mapcar (lambda (key) (plist-get tool key))
                            '(:description :parameters :effect :function))))
    (let ((tool (cdr (assoc "Tool_2" emacs-as-harness--tools))))
      (assert-equal '(nil changes-emacs)
                    (list (plist-get tool :parameters) (plist-get tool :effect))
                    "declared again, it is replaced"))))

; IO-150: The form that declares a Tool, the paragraph on the function
(deftest emacs-as-harness-define-tool-declares-nothing-out-of-form ()
  (dolist (case `(("name" "list todos") ("name" "") ("name" "é") ("name" list_todos)
                  ("description" "t" :description nil)
                  ("effect" "t" :effect nil) ("effect" "t" :effect writes)
                  ("function" "t" :function nil)
                  ("function" "t" :function emacs-as-harness-test--no-such-function)
                  ,@(mapcar (lambda (parameters) `("parameters" "t" :parameters ,parameters))
                            '("file" ("file") (("file")) (("file" :type string))
                              (("" :type string :description "d"))
                              ((file :type string :description "d"))
                              (("file" :type number :description "d"))
                              (("file" :type string :description "d" :default "x"))
                              (("file" :type string :description "d" :optional))
                              (("file" :type string :description "d")
                               ("file" :type integer :description "d"))))))
    (let ((emacs-as-harness--tools nil))
      (assert-equal (list 'error (format "Tool %s is out of its form at %s"
                                         (nth 1 case) (car case)))
                    (condition-case failure
                        (apply #'emacs-as-harness-define-tool (nth 1 case)
                               (append (nthcdr 2 case)
                                       (list :description "d" :effect 'reads
                                             :function #'ignore)))
                      (error failure))
                    (format "%S" case))
      (assert-equal nil emacs-as-harness--tools))))

(defvar emacs-as-harness-test--root "/project/"
  "The root of the Conversation whose requests are carried out")

(defun emacs-as-harness-test--carry-out (function &rest requests)
  "What the harness gives for each of REQUESTS, an operation and its arguments,
where FUNCTION is that of each Tool declared here."
  (doubles-with-clock
    (let ((emacs-as-harness--tools nil)
          (emacs-as-harness-enabled-tools '("look" "edit" "run" "change" "no_tool")))
      (dolist (tool '(("look" reads) ("disabled" reads) ("edit" edits)
                      ("run" runs) ("change" changes-emacs)))
        (emacs-as-harness-define-tool (car tool)
          :description "d" :effect (cadr tool) :function function
          :parameters '(("target" :type string :description "d")
                        ("count" :type integer :description "d" :optional t)
                        ("all" :type boolean :description "d" :optional t))))
      (mapcar (lambda (request)
                (let ((given nil))
                  (emacs-as-harness--carry-out
                   (list :session-id "ses_123" :root emacs-as-harness-test--root)
                   (car request) (cadr request)
                   (lambda (message) (push message given)))
                  (assert-equal nil given "nothing is given before the call returns")
                  (let ((deadline (+ (float-time) 5)))
                    (while (and (null given) (< (float-time) deadline))
                      (doubles-advance 0.01)))
                  (doubles-advance 0.01)
                  (assert-equal 1 (length given) (format "%S ends once" request))
                  (mapcar #'cdr (car given))))
              requests))))

; BR-49: A request to a Tool is checked whole before the user is asked, Rule and Example 1
; IO-106: Tool interaction messages, Each field: message and reason
; BR-15: Only enabled Tools are offered to a model, Example 2
; BR-17: User source state changes only by a change the user approved, Example 1
(deftest emacs-as-harness-carry-out-tells-the-first-fault ()
  (dolist (case '(("disabled" "[" "refusal" "operation not declared")
                  ("no_tool" "{}" "refusal" "operation not declared")
                  ("edit" "[" "refusal" "this Conversation has no Worktree")
                  ("run" "[" "refusal" "this Conversation has no Worktree")
                  ("change" "{}" "error" "missing argument: target")
                  ("change" "{\"target\":\"a\"}" "refusal" "the user did not approve this change")
                  ("look" "" "error" "arguments are not a JSON object")
                  ("look" "[]" "error" "arguments are not a JSON object")
                  ("look" "null" "error" "arguments are not a JSON object")
                  ("look" "{} {}" "error" "arguments are not a JSON object")
                  ("look" "{\"count\":\"a\",\"x\":1}" "error" "missing argument: target")
                  ("look" "{\"target\":null}" "error" "missing argument: target")
                  ("look" "{\"target\":1,\"x\":null,\"y\":1}" "error" "unknown argument: x")
                  ("look" "{\"target\":\"a\",\"Target\":\"a\"}" "error" "unknown argument: Target")
                  ("look" "{\"count\":\"1\",\"target\":1}" "error" "argument target is not a string")
                  ("look" "{\"target\":false}" "error" "argument target is not a string")
                  ("look" "{\"target\":\"a\",\"count\":1.5}" "error" "argument count is not a integer")
                  ("look" "{\"target\":\"a\",\"count\":true}" "error" "argument count is not a integer")
                  ("look" "{\"target\":\"a\",\"all\":0}" "error" "argument all is not a boolean")
                  ("look" "{\"target\":\"a\",\"all\":\"true\"}" "error" "argument all is not a boolean")))
    (assert-equal (list (list (nth 2 case) (car case) (nth 3 case)))
                  (emacs-as-harness-test--carry-out
                   (lambda (_ _ give) (funcall give '(result "carried out")))
                   (list (car case) (cadr case)))
                  (format "%S" case))))

; BR-76: Files are edited only in the Conversation's own Worktree, Example 3
; BR-49: A request to a Tool is checked whole before the user is asked, Rule
(deftest emacs-as-harness-carry-out-in-a-conversation-with-a-worktree ()
  (doubles-with-clock
    (emacs-as-harness-test--call-with-conversation
     (lambda (conversation)
       (let* ((directory (file-truename (file-name-as-directory (make-temp-file "worktrees-" t))))
              (emacs-as-harness-worktree-root directory)
              (tree (concat directory "ses_123/project"))
              (emacs-as-harness--tools nil)
              (emacs-as-harness-enabled-tools '("edit" "run"))
              (roots nil))
         (unwind-protect
             (progn
               (make-directory tree t)
               (write-region "" nil (concat tree "/.git") nil 'silent)
               (setf (emacs-as-harness--conversation-root conversation) "/nowhere/project/"
                     (emacs-as-harness--conversation-run conversation) (list nil 0 nil))
               (dolist (tool '(("edit" edits) ("run" runs)))
                 (emacs-as-harness-define-tool (car tool)
                   :description "d" :effect (cadr tool) :parameters nil
                   :function (lambda (context _ give)
                               (push (plist-get context :root) roots)
                               (funcall give '(result "carried out")))))
               (cl-letf (((symbol-function 'emacs-as-harness--agent-loop) #'ignore))
                 (emacs-as-harness--use-tools
                  conversation
                  (append (json-parse-string
                           (concat "[{\"id\":\"a\",\"function\":{\"name\":\"edit\",\"arguments\":\"{}\"}},"
                                   "{\"id\":\"b\",\"function\":{\"name\":\"run\",\"arguments\":\"{}\"}}]"))
                          nil))
                 (emacs-as-harness-test--wait
                  (lambda () (= 2 (length (emacs-as-harness--conversation-messages conversation))))
                  "an answer to each Tool call"))
               ; BR-76: Files are edited only in the Conversation's own Worktree, Rule
               (assert-equal (list tree) roots "the Tool that edits has the Worktree as its root")
               ; IO-106: Tool interaction messages, Each field: reason
               (assert-equal '("{\"type\":\"result\",\"operation\":\"edit\",\"content\":\"carried out\"}"
                               "{\"type\":\"refusal\",\"operation\":\"run\",\"reason\":\"the user did not approve this change\"}")
                             (mapcar (lambda (message) (cdr (assq 'content message)))
                                     (emacs-as-harness--conversation-messages conversation))
                             "the one that runs a program is refused"))
           (delete-directory directory t)))))))

; BR-77: No command runs unconfined without the user's approval, Rule
; BR-26: Commands run only in a Worktree, Example 2
(deftest emacs-as-harness-without-bwrap-no-command-is-run ()
  (doubles-with-clock
    (let* ((directory (file-truename (file-name-as-directory (make-temp-file "worktrees-" t))))
           (emacs-as-harness-worktree-root directory)
           (tree (concat directory "ses_123/project"))
           (started nil)
           (given nil))
      (unwind-protect
          (progn
            (make-directory tree t)
            (write-region "" nil (concat tree "/.git") nil 'silent)
            (cl-letf (((symbol-function 'executable-find) (lambda (&rest _) nil))
                      ((symbol-function 'make-process)
                       (lambda (&rest arguments) (push arguments started) nil)))
              (emacs-as-harness--carry-out
               (list :session-id "ses_123" :root tree) "run_command" "{\"command\":\"true\"}"
               (lambda (message) (setq given message)))
              (emacs-as-harness-test--wait (lambda () given) "what the Tool gives"))
            ; BR-77: No command runs unconfined without the user's approval, Rule
            (assert-equal '((type . "error") (operation . "run_command")
                            (message . "cannot run a command: bubblewrap (bwrap) is not installed"))
                          given "the model is given the error")
            (assert-equal nil started "nothing is run"))
        (delete-directory directory t)))))

; IO-150: The form that declares a Tool, Each field: function, and the paragraph on a string argument
(deftest emacs-as-harness-carry-out-gives-arguments-as-declared ()
  (dolist (case '(("{\"target\":\"\"}" (:target ""))
                  ("{\"target\":\"é\",\"count\":null,\"all\":null}" (:target "é"))
                  ("{\"all\":false,\"count\":3.0,\"target\":\"a\"}" (:target "a" :count 3 :all nil))
                  ("{\"all\":true,\"count\":-2,\"target\":\"a\",\"target\":\"b\"}"
                   (:target "b" :count -2 :all t))))
    (assert-equal (list (list "result" "look"
                              (format "%S" (list '(:session-id "ses_123" :root "/project/")
                                                 (cadr case)))))
                  (emacs-as-harness-test--carry-out
                   (lambda (context arguments give)
                     (funcall give (list 'result (format "%S" (list context arguments)))))
                   (list "look" (car case))))))

; BR-44: A Tool's operation ends once, and in time, Rule and Example 1
; UC-110: Get the model's answer in a Conversation, Extension 3a
; IO-150: The form that declares a Tool, Each field: function
(deftest emacs-as-harness-carry-out-takes-the-first-end ()
  (dolist (case (list
                 (list '("result" "one")
                       (lambda (_ _ give)
                         (funcall give '(result "one")) (funcall give '(error "two"))))
                 (list '("result" "one")
                       (lambda (_ _ give) (funcall give '(result "one")) (error "Two")))
                 (list '("error" "One")
                       (lambda (_ _ give)
                         (run-at-time 0 nil give '(result "two")) (error "One")))
                 (list '("result" "later")
                       (lambda (_ _ give) (run-at-time 0.02 nil give '(result "later"))))
                 (list '("error" "Quit") (lambda (_ _ _) (signal 'quit nil)))
                 (list '("error" "the Tool gave no result")
                       (lambda (_ _ give) (funcall give "text")))
                 (list '("error" "the Tool gave no result")
                       (lambda (_ _ give) (funcall give '(result 5))))
                 (list '("result" "a\xfffd\xfffd")
                       (lambda (_ _ give)
                         (funcall give (list 'result (string ?a #x3fffff #xd800)))))
                 (list '("result" "declared before")
                       (lambda (_ _ give)
                         (emacs-as-harness-define-tool "look"
                           :description "d" :effect 'reads
                           :function (lambda (_ _ give) (funcall give '(result "after"))))
                         (funcall give '(result "declared before"))))))
    (assert-equal (list (list (caar case) "look" (cadar case)))
                  (emacs-as-harness-test--carry-out
                   (cadr case) '("look" "{\"target\":\"a\"}")))))

; BR-44: A Tool's operation ends once, and in time, Rule and Example 1
; Emacs Lisp HTTP and JSON interfaces, What ends a function that takes too long
(deftest emacs-as-harness-call-tool-passes-the-end-once-the-function-is-left ()
  (doubles-with-clock
    (dolist (leave (list #'ignore (lambda () (error "Two"))))
      (let ((order nil))
        (emacs-as-harness--call-tool
         (lambda (_ _ give)
           (funcall give '(result "one"))
           (doubles-advance 0.05)
           (push 'left order)
           (funcall leave))
         nil nil (lambda (given) (push given order)))
        (doubles-advance 0.05)
        (assert-equal '(left (result "one")) (reverse order)
                      "nothing is passed on inside the function's wait")))))

(defun emacs-as-harness-test--new-timers (timers)
  "The timers there are that were not in TIMERS, but Emacs's own for undoing."
  (seq-remove (lambda (timer) (eq (timer--function timer) 'undo-auto--boundary-timer))
              (seq-difference timer-list timers #'eq)))

(defun emacs-as-harness-test--asking (keys function)
  "What is passed on of FUNCTION, KEYS typed at what it asks, with a second to
end in, and what was told of its questions."
  (doubles-with-clock
    (let ((emacs-as-harness-provider-seconds 1)
          (passed nil)
          (told nil))
      (ert-simulate-keys keys
        (emacs-as-harness--call-tool function nil nil
                                     (lambda (given) (push given passed))
                                     (lambda (asks) (push asks told))))
      (emacs-as-harness-test--wait (lambda () passed) "the end of the Tool")
      (list passed (reverse told)))))

; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule and Example 5
; Emacs Lisp HTTP and JSON interfaces, What tells that a function asks in the minibuffer
(deftest emacs-as-harness-call-tool-tells-when-its-tool-asks ()
  (doubles-with-clock
    (assert-equal 5 (cdr (func-arity 'emacs-as-harness--call-tool))
                  "there is a function told of a Tool's questions")
    (let ((hooks (list minibuffer-setup-hook minibuffer-exit-hook))
          (ask (lambda (_ _ give) (funcall give (list 'result (read-string "A: "))))))
      (assert-equal '(((result "a")) (t nil))
                    (emacs-as-harness-test--asking "a\r" ask))
      (assert-equal '(((result "ab")) (t nil t nil))
                    (emacs-as-harness-test--asking
                     "a\rb\r" (lambda (_ _ give)
                                (funcall give (list 'result (concat (read-string "A: ")
                                                                    (read-string "B: ")))))))
      (assert-equal '(((result "a")) (t nil))
                    (let ((enable-recursive-minibuffers t))
                      (emacs-as-harness-test--asking (kbd "M-: 1 RET a RET") ask))
                    "a question opened inside one is part of it")
      (let ((enable-recursive-minibuffers t)
            (passed nil)
            (told nil))
        (ert-simulate-keys (kbd "M-: 1 RET a RET")
          (emacs-as-harness--call-tool ask nil nil
                                       (lambda (given) (push given passed))
                                       (lambda (asks)
                                         (push (list asks (minibuffer-depth)) told))))
        (emacs-as-harness-test--wait (lambda () passed) "the end of the Tool")
        (assert-equal '((t 1) (nil 1)) (reverse told)
                      "nothing is told as the inner question closes, only as the outer does"))
      (let ((inner nil))
        (assert-equal '(((result "outer")) nil)
                      (emacs-as-harness-test--asking
                       "a\r" (lambda (_ _ give)
                               (emacs-as-harness--call-tool
                                ask nil nil #'ignore (lambda (asks) (push asks inner)))
                               (funcall give '(result "outer")))))
        (assert-equal '(nil t) inner "a question is its own Tool's"))
      (assert-equal hooks (list minibuffer-setup-hook minibuffer-exit-hook)
                    "no hook function is left"))))

; BR-44: A Tool's operation ends once, and in time, Rule and Example 4
; Emacs Lisp HTTP and JSON interfaces, What ends a function that takes too long
(deftest emacs-as-harness-call-tool-counts-no-time-for-its-tools-question ()
  (doubles-with-clock
    (let ((timers (copy-sequence timer-list))
          (late '(((error "no result in 1 seconds")) (t nil)))
          (minibuffer-setup-hook (list (lambda () (doubles-advance 1.2))))
          (went-on nil))
      (assert-equal '(((result "a")) (t nil))
                    (emacs-as-harness-test--asking
                     "a\r" (lambda (_ _ give)
                             (funcall give (list 'result (read-string "A: ")))))
                    "a result given after a question answered late stands")
      (assert-equal late
                    (emacs-as-harness-test--asking
                     "a\r" (lambda (_ _ _)
                             (doubles-advance 0.7)
                             (read-string "A: ")
                             (doubles-advance 0.7)
                             (setq went-on t)))
                    "what is left of the limit is left after the question")
      (assert-equal late
                    (emacs-as-harness-test--asking
                     "a\r" (lambda (_ _ give)
                             (read-string "A: ")
                             (cl-incf doubles-clock-ahead 1.2)
                             (funcall give '(result "late"))))
                    "a result first given after the time limit gives way")
      (assert-equal '(((result "meanwhile")) (t nil))
                    (emacs-as-harness-test--asking
                     "a\r" (lambda (_ _ give)
                             (run-at-time 1.1 nil give '(result "meanwhile"))
                             (read-string "A: ")))
                    "what is given while the question is open is in time")
      (assert-equal nil went-on "no function goes on past the time limit")
      (assert-equal nil (emacs-as-harness-test--new-timers timers) "no timer is left"))))

; BR-44: A Tool's operation ends once, and in time, Rule and Example 4
(deftest emacs-as-harness-call-tool-counts-no-time-for-a-question-inside-another ()
  (doubles-with-clock
    (let* ((enable-recursive-minibuffers t)
           (ask (lambda (_ _ give) (funcall give (list 'result (read-string "A: ")))))
           (inner nil)
           (minibuffer-setup-hook
            (list (lambda ()
                    (when (= 1 (minibuffer-depth))
                      (emacs-as-harness--call-tool ask nil nil
                                                   (lambda (given) (push given inner)))
                      (doubles-advance 1.2))))))
      (assert-equal '(((result "a")) (t nil))
                    (emacs-as-harness-test--asking "b\ra\r" ask)
                    "another Tool's question leaves the first one's time stopped")
      (emacs-as-harness-test--wait (lambda () inner) "the end of the inner Tool")
      (assert-equal '((result "b")) inner))))

(defun emacs-as-harness-test--end-within-a-second (function)
  "What is passed on of FUNCTION, with a second to end in, and the timers left."
  (doubles-with-clock
    (let ((emacs-as-harness-provider-seconds 1)
          (timers (copy-sequence timer-list))
          (passed nil))
      (emacs-as-harness--call-tool function nil nil (lambda (given) (push given passed)))
      (emacs-as-harness-test--wait (lambda () passed) "the end of the Tool")
      (let ((left (seq-difference timer-list timers #'eq)))
        (doubles-advance 0.4)
        (list passed left)))))

; BR-44: A Tool's operation ends once, and in time, Rule and Example 2
; IO-106: Tool interaction messages, Each field: message
; DD-27: Provider time limit defcustom, ProviderSeconds doc comment
; Emacs Lisp HTTP and JSON interfaces, What ends a function that takes too long
(deftest emacs-as-harness-call-tool-ends-a-tool-at-the-time-limit ()
  (let ((late '(((error "no result in 1 seconds")) nil))
        (went-on nil))
    (assert-equal late
                  (emacs-as-harness-test--end-within-a-second (lambda (_ _ _)))
                  "a Tool that gives nothing ends with an error")
    (let ((ran nil))
      (assert-equal '(((error "no result in 1 seconds")) t)
                    (let ((found (emacs-as-harness-test--end-within-a-second
                                  (lambda (_ _ give)
                                    (run-at-time 1.2 nil (lambda ()
                                                           (setq ran t)
                                                           (funcall give '(result "late"))))))))
                      (list (car found) (and (cadr found) t)))
                    "what comes later is dropped, the Tool's own timer alone left")
      (assert-equal t ran))
    (assert-equal late
                  (emacs-as-harness-test--end-within-a-second
                   (lambda (_ _ _) (doubles-advance 3) (setq went-on t)))
                  "a Tool still waiting is ended")
    (assert-equal late
                  (emacs-as-harness-test--end-within-a-second
                   (lambda (_ _ give)
                     (cl-incf doubles-clock-ahead 1.2)
                     (funcall give '(result "late"))))
                  "a result first given after the time limit gives way")
    (assert-equal '(((result "in time")) nil)
                  (emacs-as-harness-test--end-within-a-second
                   (lambda (_ _ give)
                     (funcall give '(result "in time"))
                     (doubles-advance 3)
                     (setq went-on t)))
                  "what was given in time stands")
    (assert-equal nil went-on "no function goes on past the time limit")))

; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
(deftest emacs-as-harness-later-leaves-the-match-data-as-it-was ()
  (doubles-with-clock
    (let ((ran nil))
      (string-match "b" "abc")
      (emacs-as-harness--later (lambda () (string-match "c" "abc") (setq ran t)))
      (doubles-run-until (lambda () ran) "the function called from a timer" 5)
      (assert-equal '(t 1) (list ran (match-beginning 0))))))

; IO-150: The form that declares a Tool, Each field: function
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
(deftest emacs-as-harness-call-tool-leaves-the-caller-as-it-was ()
  (doubles-with-clock
    (let ((given nil))
      (with-temp-buffer
        (string-match "b" "abc")
        (let ((buffer (current-buffer))
              (asked (list enable-local-variables enable-local-eval large-file-warning-threshold))
              (inside nil))
          (let ((inhibit-quit t))
            (catch 'out
              (emacs-as-harness--call-tool
               (lambda (_ _ _)
                 (setq inside (list enable-local-variables enable-local-eval
                                    large-file-warning-threshold inhibit-quit))
                 (string-match "c" "abc")
                 (set-buffer (get-buffer-create "*scratch*"))
                 (throw 'out nil))
               nil nil (lambda (message) (push message given)))))
          (assert-equal '(:safe nil nil nil) inside)
          (assert-equal asked (list enable-local-variables enable-local-eval
                                    large-file-warning-threshold))
          (assert-equal (list buffer 1) (list (current-buffer) (match-beginning 0)))))
      (doubles-advance 0.05)
      (assert-equal '((error "the Tool gave no result")) given
                    "a Tool that is left by a throw has ended"))))

; BR-17: User source state changes only by a change the user approved, Rule
; UL-11: User source state, definition
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Example 5
(deftest emacs-as-harness-call-tool-leaves-the-user-where-they-went-as-it-asked ()
  (doubles-with-clock
    (let ((given nil))
      (save-window-excursion
        (with-temp-buffer
          (insert "one two")
          (goto-char 3)
          (switch-to-buffer (current-buffer) t t)
          (let* ((buffer (current-buffer))
                 (window (selected-window))
                 (minibuffer-setup-hook
                  (list (lambda ()
                          (with-selected-window window
                            (goto-char 5)
                            (narrow-to-region 2 6))))))
            (ert-simulate-keys "yes\r"
              (emacs-as-harness--call-tool
               (lambda (_ _ give) (funcall give (list 'result (read-string "Which? "))))
               nil nil (lambda (message) (push message given))))
            (assert-equal (list buffer 5 5 2 6)
                          (list (current-buffer) (point) (window-point window)
                                (point-min) (point-max))
                          "point and narrowing are as the user left them during the question"))))
      (emacs-as-harness-test--wait (lambda () given) "what the Tool gives")
      (assert-equal '((result "yes")) given))))

; DD-19: Enabled Tools defcustom, EnabledTools doc comment
; BR-59: read_file reads Project files and refuses undeclared operations, Example 1
(deftest emacs-as-harness-enables-its-own-tools-by-default ()
  (let ((default (lambda ()
                   (eval (car (get 'emacs-as-harness-enabled-tools 'standard-value)) t)))
        (emacs-as-harness--tools (copy-alist emacs-as-harness--tools)))
    (assert-equal (sort (mapcar #'car emacs-as-harness--tools) #'string<)
                  (sort (copy-sequence (funcall default)) #'string<))
    (assert-equal t (and (member "read_file" (funcall default)) t))
    (emacs-as-harness-define-tool "list_todos"
      :description "d" :effect 'reads :function #'ignore)
    (assert-equal nil (member "list_todos" (funcall default))
                  "an Extension's Tool is enabled by the user")))

; IO-152: Arguments and results of the inspection Tools, Format and Each field: description and parameter descriptions
(deftest emacs-as-harness-read-file-is-declared ()
  (let ((tool (cdr (assoc "read_file" emacs-as-harness--tools))))
    (assert-equal '("Read a file of the Project, or some of its lines"
                    (("target" :type string
                      :description "Path of the file from the Project's root")
                     ("lines" :type string
                      :description "Lines to read, as in 10-20; all of them where left out"
                      :optional t))
                    reads)
                  (mapcar (lambda (key) (plist-get tool key))
                          '(:description :parameters :effect)))))

(defun emacs-as-harness-test--call-with-project (function)
  "Call FUNCTION with a directory that holds a Project and a file outside it."
  (let ((directory (file-truename (file-name-as-directory (make-temp-file "project-" t)))))
    (unwind-protect
        (progn
          (make-directory (expand-file-name "project/d" directory) t)
          (write-region "secret\n" nil (expand-file-name "secret.txt" directory) nil 'silent)
          (funcall function directory))
      (delete-directory directory t))))

(defun emacs-as-harness-test--write (path &rest strings)
  "Write STRINGS to PATH, a byte for each character."
  (let ((coding-system-for-write 'no-conversion)
        (file-name-handler-alist nil))
    (write-region (apply #'concat strings) nil path nil 'silent)))

(defun emacs-as-harness-test--request (root operation arguments)
  "The type and the text of what the Tool OPERATION gives."
  (doubles-with-clock
    (let ((emacs-as-harness-enabled-tools (list operation))
          (given nil))
      (emacs-as-harness--carry-out
       (list :session-id "ses_123" :root root) operation (json-serialize arguments)
       (lambda (message) (setq given message)))
      (emacs-as-harness-test--wait (lambda () given) "what the Tool gives")
      (list (cdr (nth 0 given)) (cdr (nth 2 given))))))

(defun emacs-as-harness-test--read-file (root target &optional lines)
  "The type and the text of what read_file gives."
  (emacs-as-harness-test--request
   root "read_file" `((target . ,target) ,@(and lines `((lines . ,lines))))))

; BR-59: read_file reads Project files and refuses undeclared operations, Example 1
; IO-152: Arguments and results of the inspection Tools, Each field: lines and content, and the paragraph on the writer
(deftest emacs-as-harness-read-file-gives-the-lines-asked-for ()
  (emacs-as-harness-test--call-with-project
   (lambda (directory)
     (let ((root (expand-file-name "project/" directory)))
       (emacs-as-harness-test--write (expand-file-name "d/a.txt" root) "one\ntwo\n\nfour")
       (emacs-as-harness-test--write (expand-file-name "empty" root) "")
       (dolist (case '(("d/a.txt" nil "result" "one\ntwo\n\nfour")
                       ("./d/../d/a.txt" "1-1" "result" "one\n")
                       ("d/a.txt" "2-3" "result" "two\n\n")
                       ("d/a.txt" "4-4" "result" "four")
                       ("d/a.txt" "2-99999999999999999999" "result" "two\n\nfour")
                       ("d/a.txt" "5-6" "error" "d/a.txt has 4 lines")
                       ("d/a.txt" "99999999999999999999-99999999999999999999" "error"
                        "d/a.txt has 4 lines")
                       ("empty" nil "result" "")
                       ("empty" "1-1" "error" "empty has 0 lines")))
         (assert-equal (nthcdr 2 case)
                       (emacs-as-harness-test--read-file root (car case) (cadr case))
                       (format "%S" case)))
       (dolist (lines '("" "2" "3-2" "0-2" "-2" "2-" "1-2\n" "1 - 2" "1-2,4-5"))
         (assert-equal (list "error" (concat "lines are written first-last, counted from 1, as in 10-20: "
                                             lines))
                       (emacs-as-harness-test--read-file root "d/a.txt" lines)))))))

; BR-59: read_file reads Project files and refuses undeclared operations, Example 3
; IO-152: Arguments and results of the inspection Tools, Each field: target, and the paragraph on files
(deftest emacs-as-harness-read-file-stays-in-the-project ()
  (emacs-as-harness-test--call-with-project
   (lambda (directory)
     (let ((root (expand-file-name "project/" directory))
           (default-directory directory))
       (emacs-as-harness-test--write (expand-file-name "d/a.txt" root) "in\n")
       (make-symbolic-link "d" (expand-file-name "in" root))
       (make-symbolic-link "../secret.txt" (expand-file-name "out.txt" root))
       (make-symbolic-link "out.txt" (expand-file-name "again.txt" root))
       (make-symbolic-link ".." (expand-file-name "up" root))
       (make-directory (expand-file-name "project-2" directory))
       (emacs-as-harness-test--write (expand-file-name "project-2/a.txt" directory) "secret\n")
       (make-symbolic-link root (expand-file-name "link" directory))
       (dolist (target '("in/a.txt" "up/project/d/a.txt"))
         (assert-equal '("result" "in\n") (emacs-as-harness-test--read-file root target) target))
       (assert-equal '("result" "in\n")
                     (emacs-as-harness-test--read-file (expand-file-name "link/" directory) "d/a.txt")
                     "the Project's root is a link")
       (dolist (target (list "../secret.txt" "out.txt" "again.txt" "up/secret.txt" "d/../../secret.txt"
                             "../project-2/a.txt" "../none" "~/secret.txt" "/etc/passwd"
                             (expand-file-name "d/a.txt" root) "/ssh:nowhere.invalid:/etc/passwd"))
         (assert-equal (list "error" (format "%s is outside the Project" target))
                       (emacs-as-harness-test--read-file root target)))
       (assert-equal '("error" "../project-2/a.txt is outside the Project")
                     (emacs-as-harness-test--read-file (directory-file-name root)
                                                       "../project-2/a.txt"))))))

; BR-59: read_file reads Project files and refuses undeclared operations, Example 3
(deftest emacs-as-harness-read-file-gives-nothing-of-a-link-changed-meanwhile ()
  (emacs-as-harness-test--call-with-project
   (lambda (directory)
     (let* ((root (expand-file-name "project/" directory))
            (inside (expand-file-name "d" root))
            (read (symbol-function 'insert-file-contents-literally)))
       (emacs-as-harness-test--write (expand-file-name "secret.txt" inside) "in\n")
       (cl-letf (((symbol-function 'insert-file-contents-literally)
                  (lambda (&rest arguments)
                    (unless (file-symlink-p inside)
                      (rename-file inside (expand-file-name "e" root))
                      (make-symbolic-link ".." inside))
                    (apply read arguments))))
         (assert-equal '("error" "d/secret.txt is outside the Project")
                       (emacs-as-harness-test--read-file root "d/secret.txt")))))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on the writer
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
(deftest emacs-as-harness-read-file-opens-files-alone ()
  (emacs-as-harness-test--call-with-project
   (lambda (directory)
     (let ((root (expand-file-name "project/" directory)))
       (call-process "mkfifo" nil nil nil (expand-file-name "fifo" root))
       (emacs-as-harness-test--write (expand-file-name "null" root) (make-string 1000000 ?a) "\n\0")
       (emacs-as-harness-test--write (expand-file-name "a.gz" root) "bytes\n")
       (emacs-as-harness-test--write (expand-file-name "a.el" root)
                                     "; -*- mode: emacs-lisp; eval: (error \"run\") -*-\n")
       (dolist (case '(("none" "error" "none does not exist")
                       ("d" "error" "d is not a file")
                       ("" "error" " is not a file")
                       ("fifo" "error" "fifo is not a file")
                       ("null" "error" "null is not text")
                       ("a.gz" "result" "bytes\n")
                       ("a.el" "result" "; -*- mode: emacs-lisp; eval: (error \"run\") -*-\n")))
         (let ((buffers (buffer-list)))
           (assert-equal (cdr case) (emacs-as-harness-test--read-file root (car case)))
           (assert-equal buffers (buffer-list) "no file is visited")))))))

; IO-152: Arguments and results of the inspection Tools, Each field: content
; IO-106: Tool interaction messages, Format
(deftest emacs-as-harness-read-file-reads-text-as-emacs-does ()
  (emacs-as-harness-test--call-with-project
   (lambda (directory)
     (let ((root (expand-file-name "project/" directory)))
       (dolist (case '(("\xc3\xa9\n\xe6\xbc\xa2\n" "é\n漢\n")
                       ("\xef\xbb\xbf\xc3\xa9\n" "é\n")
                       ("a\r\nb\r\n" "a\nb\n")
                       ("caf\xe9\n" "café\n")))
         (emacs-as-harness-test--write (expand-file-name "a.txt" root) (car case))
         (with-coding-priority '(iso-latin-1)
           (assert-equal (list "result" (cadr case))
                         (emacs-as-harness-test--read-file root "a.txt")
                         (format "%S" case))))))))

; IO-152: Arguments and results of the inspection Tools, Each field: length
(deftest emacs-as-harness-read-file-bounds-what-it-gives ()
  (emacs-as-harness-test--call-with-project
   (lambda (directory)
     (let ((root (expand-file-name "project/" directory))
           (too-long (lambda (count lines)
                       (list "error" (format "a.txt is too long: the lines asked for hold %d characters, and it has %d lines; ask for fewer lines"
                                             count lines))))
           (line (concat (apply #'concat (make-list 24 "\xf0\x9f\x98\x80")) "\n")))
       (emacs-as-harness-test--write (expand-file-name "a.txt" root)
                                     (apply #'concat (make-list 4000 line)))
       (assert-equal (list "result" (apply #'concat (make-list 4000 (concat (make-string 24 ?😀) "\n"))))
                     (emacs-as-harness-test--read-file root "a.txt")
                     "100,000 characters are given")
       (emacs-as-harness-test--write (expand-file-name "a.txt" root)
                                     (apply #'concat (make-list 4000 line)) "a")
       (assert-equal (funcall too-long 100001 4001)
                     (emacs-as-harness-test--read-file root "a.txt"))
       (emacs-as-harness-test--write (expand-file-name "a.txt" root)
                                     (apply #'concat (make-list 40000 line)))
       (assert-equal (funcall too-long 1000000 40000)
                     (emacs-as-harness-test--read-file root "a.txt"))
       (assert-equal (list "result" (concat (make-string 24 ?😀) "\n" (make-string 24 ?😀) "\n"))
                     (emacs-as-harness-test--read-file root "a.txt" "20619-20620")
                     "a line across the pieces read is whole")))))

(defun emacs-as-harness-test--call-with-password-files (function)
  "Call FUNCTION with a Project that has files of passwords and links to them."
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (emacs-as-harness-test--call-with-project
      (lambda (directory)
        (let* ((root (expand-file-name "project/" directory))
               (auth-sources (list (expand-file-name "passwords" root))))
          (dolist (file '("secrets.org.gpg" "passwords" "d/plain" "beside"))
            (emacs-as-harness-test--write (expand-file-name file root) "made-up\n"))
          (make-symbolic-link "secrets.org.gpg" (expand-file-name "to-encrypted" root))
          (make-symbolic-link "passwords" (expand-file-name "to-passwords" root))
          (make-symbolic-link "d/plain" (expand-file-name "named.gpg" root))
          (funcall function root)))))))

; BR-59: read_file reads Project files and refuses undeclared operations, Rule and Example 4
; IO-152: Arguments and results of the inspection Tools, Each field: content
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
(deftest emacs-as-harness-read-file-gives-nothing-of-a-file-of-passwords ()
  (emacs-as-harness-test--call-with-password-files
   (lambda (root)
     (let* ((met nil)
            (meet (lambda (what) (lambda (&rest _) (push what met) (error "%s" what)))))
       (cl-letf (((symbol-function 'insert-file-contents-literally) (funcall meet "read"))
                 ((symbol-function 'insert-file-contents) (funcall meet "visit"))
                 ((symbol-function 'make-process) (funcall meet "process"))
                 ((symbol-function 'call-process) (funcall meet "program"))
                 ((symbol-function 'call-process-region) (funcall meet "program on text"))
                 ((symbol-function 'read-passwd) (funcall meet "passphrase asked"))
                 ((symbol-function 'read-from-minibuffer) (funcall meet "question")))
         (dolist (target '("secrets.org.gpg" "passwords" "to-encrypted" "to-passwords" "named.gpg"))
           (dolist (lines '(nil "1-1" "5-6"))
             (assert-equal (list "error" (format "%s may hold passwords, and is not read" target))
                           (emacs-as-harness-test--read-file root target lines)
                           (format "%s gives none of its text" target)))))
       (assert-equal nil met "nothing is read, asked or started"))
     (make-directory (expand-file-name "folder.gpg" root))
     (dolist (case '(("none.gpg" "error" "none.gpg does not exist")
                     ("folder.gpg" "error" "folder.gpg is not a file")
                     ("../none.gpg" "error" "../none.gpg is outside the Project")
                     ("beside" "result" "made-up\n")
                     ("d/plain" "result" "made-up\n")))
       (assert-equal (cdr case) (emacs-as-harness-test--read-file root (car case)) (car case))))))

(defun emacs-as-harness-test--call-with-conversation (function)
  "Call FUNCTION with a Conversation that has a transcript and no message."
  (emacs-as-harness-test--call-with-transcript
   (lambda (transcript)
     (funcall function (make-emacs-as-harness--conversation
                        :session-id "ses_123" :transcript transcript :status 'running)))))

; IO-138: Canonical transcript message encoding, Each field: text and tool_calls
; IO-140: Canonical transcript Tool call encoding, Format, Each field, and the paragraph on the writer
; IO-106: Tool interaction messages, the paragraph on the writer
(deftest emacs-as-harness-writes-requests-and-what-ended-them ()
  (emacs-as-harness-test--call-with-conversation
   (lambda (conversation)
     (let ((calls (concat "[{\"id\":\"call_1\",\"type\":\"function\",\"index\":0,\"x\":null,\"y\":false,\"z\":{},\"function\":"
                          "{\"name\":\"read_file\",\"arguments\":\"{ \\\"target\\\": \\\"é\\\" }\\n\"}},"
                          "{\"id\":\"call_2\",\"type\":\"function\",\"index\":1,\"function\":"
                          "{\"name\":\"look\",\"arguments\":\"[1]\"}}]")))
       (assert-equal t (emacs-as-harness--add
                        conversation
                        `((role . "assistant") (content . "I look")
                          (tool_calls . ,(json-parse-string calls)))
                        '((role . "assistant") (content . nil) (tool_calls . []))
                        (emacs-as-harness--tool-request "call_1" "read_file" "{ \"target\": \"é\" }\n")
                        (emacs-as-harness--tool-response
                         "call_1" (emacs-as-harness--tool-message 'result "read_file" "a\r\n\t\"b\"\\"))
                        (emacs-as-harness--tool-request "call_2" "look" "[1]")
                        (emacs-as-harness--tool-response
                         "call_2" (emacs-as-harness--tool-message 'refusal "look" "operation not declared"))))
       (assert-equal
        (emacs-as-harness-test--transcript
         "/p/" nil
         (concat (emacs-as-harness-test--message "assistant" "I look" :calls calls)
                 (emacs-as-harness-test--message "assistant" nil))
         (concat "** Request\n:PROPERTIES:\n:tool_call_id: call_1\n"
                 ":message: {\"type\":\"request\",\"operation\":\"read_file\",\"arguments\":{\"target\":\"é\"}}\n:END:\n"
                 "** Result\n:PROPERTIES:\n:tool_call_id: call_1\n"
                 ":message: {\"type\":\"result\",\"operation\":\"read_file\",\"content\":\"a\\r\\n\\t\\\"b\\\"\\\\\"}\n:END:\n"
                 "** Request\n:PROPERTIES:\n:tool_call_id: call_2\n"
                 ":message: {\"type\":\"request\",\"operation\":\"look\",\"arguments\":{}}\n:END:\n"
                 "** Refusal\n:PROPERTIES:\n:tool_call_id: call_2\n"
                 ":message: {\"type\":\"refusal\",\"operation\":\"look\",\"reason\":\"operation not declared\"}\n:END:\n"))
        (let ((coding-system-for-read 'utf-8-unix))
          (emacs-as-harness-test--file-string
           (emacs-as-harness--conversation-transcript conversation))))))))

(defun emacs-as-harness-test--messages-in (transcript)
  "The messages of TRANSCRIPT as a later request repeats them, each a list of its
role, content, tool_call_id, and tool_calls."
  (mapcar (lambda (message)
            (let ((calls (cdr (assq 'tool_calls message))))
              (list (cdr (assq 'role message))
                    (cdr (assq 'content message))
                    (cdr (assq 'tool_call_id message))
                    (and calls (emacs-as-harness--json calls)))))
          (plist-get (emacs-as-harness--read-transcript transcript) :messages)))

; IO-146: OpenAI-style raw API interaction messages, Each field: tool_calls, and Request mapping
; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
; IO-138: Canonical transcript message encoding, Each field: text and tool_calls
(deftest emacs-as-harness-transcript-holds-what-the-next-request-repeats ()
  (let ((texts (list "" " a \n" "* Approvals\n* Tool calls\n:END:\n:PROPERTIES:\n:role: user\n#+end_src\n***"
                     "a\r\nb\r\n" "\\n \\\" \" \\"
                     (apply #'string (append (number-sequence 0 160) '(#x2028 #xfeff #xfffd ?😀)))
                     (substring (apply #'concat (make-list 10000 "* a\t\"é\"\\\n:END:\n")) 0 100000))))
    (emacs-as-harness-test--call-with-conversation
     (lambda (conversation)
       (dolist (text texts)
         (let ((calls (vconcat
                       (mapcar (lambda (id)
                                 `((id . ,id) (type . "function")
                                   (function (name . ,text) (arguments . ,text))))
                               (list "call_0" "call_0" text)))))
           (emacs-as-harness--add conversation
                                  `((role . "assistant") (content . ,(and (not (equal text "")) text))
                                    (tool_calls . ,calls)))
           (seq-do-indexed
            (lambda (call index)
              (let ((id (cdr (assq 'id call))))
                (emacs-as-harness--add conversation
                                       (emacs-as-harness--tool-request id text text)
                                       (emacs-as-harness--tool-response
                                        id (emacs-as-harness--tool-message
                                            'result text (format "%d%s" index text))))))
            calls)
           (emacs-as-harness--add conversation `((role . "user") (content . ,text)))))
       (let ((transcript (emacs-as-harness--conversation-transcript conversation)))
         (assert-equal t
                       (equal (mapcar (lambda (message)
                                        (let ((calls (cdr (assq 'tool_calls message))))
                                          (list (cdr (assq 'role message))
                                                (cdr (assq 'content message))
                                                (cdr (assq 'tool_call_id message))
                                                (and calls (emacs-as-harness--json calls)))))
                                      (emacs-as-harness--conversation-messages conversation))
                              (emacs-as-harness-test--messages-in transcript)))
         (with-temp-buffer
           (insert-file-contents transcript)
           (assert-equal (+ 4 (* 8 (length texts))) (count-matches "^\\*")
                         "no text makes a headline")))))))

; Test doubles in Emacs Lisp, The clock
(defun emacs-as-harness-test--wait (predicate what)
  (if doubles-clock-ahead
      (doubles-run-until predicate what 30)
    (let ((deadline (+ (float-time) 30)))
      (while (and (not (funcall predicate)) (< (float-time) deadline))
        (accept-process-output nil 0.01)))))

(defun emacs-as-harness-test--left ()
  "The Buffers and processes there are, but Emacs's own for decoding."
  (append (seq-remove (lambda (buffer)
                        (string-prefix-p " *code-conversion" (buffer-name buffer)))
                      (buffer-list))
          (process-list)))

(defun emacs-as-harness-test--new (left)
  "The Buffers and processes there are that were not in LEFT."
  (seq-difference (emacs-as-harness-test--left) left))

(defun emacs-as-harness-test--git (root &rest arguments)
  (let ((default-directory root))
    (assert-equal 0 (apply #'call-process "git" nil nil nil
                           "-c" "user.name=t" "-c" "user.email=t@t.invalid" arguments)
                  (format "%S" arguments))))

(defun emacs-as-harness-test--call-with-repository (function)
  "Call FUNCTION with a Project Git keeps, and Git with a home of its own."
  (emacs-as-harness-test--call-with-project
   (lambda (directory)
     (let ((process-environment
            (append (list (concat "HOME=" directory) (concat "XDG_CONFIG_HOME=" directory)
                          "GIT_CONFIG_NOSYSTEM=1" "GIT_CONFIG_GLOBAL=/dev/null"
                          "GIT_DIR" "GIT_WORK_TREE" "GIT_INDEX_FILE")
                    process-environment))
           (root (expand-file-name "project/" directory)))
       (emacs-as-harness-test--git root "init" "-q")
       (funcall function directory root)))))

(defun emacs-as-harness-test--start-in (root &optional command)
  "What COMMAND, or else the one that starts a Conversation, gives in ROOT,
whether it asks for a message, the transcripts it leaves, and the Conversations
it keeps."
  (let ((default-directory root)
        (emacs-as-harness-session-root (concat root "../sessions/"))
        (emacs-as-harness--conversations nil)
        (asked nil))
    (let ((given (cl-letf (((symbol-function 'read-string)
                            (lambda (&rest _) (setq asked t) "")))
                   (call-interactively (or command 'emacs-as-harness-start-conversation)))))
      (list given
            asked
            (and (file-directory-p emacs-as-harness-session-root)
                 (directory-files emacs-as-harness-session-root nil
                                  directory-files-no-dot-files-regexp))
            emacs-as-harness--conversations))))

; UI-62: The reply where the list of providers has a bad entry
; UC-107: Inspect a project read-only, Extensions 1c and 1d
; UI-180: The reply where there is no Project
(deftest emacs-as-harness-start-names-a-provider-out-of-its-form ()
  (emacs-as-harness-test--call-with-repository
   (lambda (directory root)
     (let ((emacs-as-harness-providers
            '(("work" :endpoint "https://api.example.com/v1"))))
       (dolist (model '("test-model" nil))
         (let ((emacs-as-harness-model model))
           ; UI-62: The reply where the list of providers has a bad entry
           (assert-equal '("Fix work in emacs-as-harness-providers: it has no model." nil nil nil)
                         (emacs-as-harness-test--start-in root)
                         "the entry is named, no message is asked for, and no transcript is created")))
       ; UI-180: The reply where there is no Project
       (assert-equal (format "Not in a Project: %s is not under version control."
                             (abbreviate-file-name directory))
                     (car (emacs-as-harness-test--start-in
                           directory 'emacs-as-harness-start-change))
                     "where there is no Project, the reply says so")))))

; UI-62: The reply where the list of providers has a bad entry
; IO-134: The form of an entry in the list of providers, Format and Example, refused
(deftest emacs-as-harness-provider-fault-of-the-form ()
  (let ((emacs-as-harness-model nil))
    (dolist (case '(((("work" :model "m"))
                     "work" "it has no endpoint")
                    ((("work" :endpoint "e"))
                     "work" "it has no model")
                    ((("work" :endpoint 3 :model "m"))
                     "work" "its endpoint is not a string")
                    ((("work" :endpoint "e" :model nil))
                     "work" "it has no model")
                    ((("work" :endpoint "e" :model "m" :key-function "f"))
                     "work" "its key-function is not a symbol")
                    (((:endpoint "e" :model "m"))
                     "(:endpoint \"e\" :model \"m\")" "it has no name")
                    (((work :endpoint "e" :model "m"))
                     "(work :endpoint \"e\" :model \"m\")" "its name is not a string")
                    (("work")
                     "\"work\"" "it has no name")
                    ((("work" :key-function "f" :model 3))
                     "work" "it has no endpoint")
                    ((("work" :key-function "f" :model 3 :endpoint "e"))
                     "work" "its model is not a string")
                    ((("home" :endpoint "e" :model "m") ("work" :endpoint "e") ("play" :model "m"))
                     "work" "it has no model")))
      (let ((emacs-as-harness-providers (car case)))
        ; UI-62: The reply where the list of providers has a bad entry, case 1
        ; IO-134: The form of an entry in the list of providers, Format and Example, refused
        (assert-equal (format "Fix %s in emacs-as-harness-providers: %s." (nth 1 case) (nth 2 case))
                      (emacs-as-harness--provider-fault)
                      (format "of %S, the first entry at fault is named, with its first fault"
                              (car case)))))
    (let ((emacs-as-harness-providers
           '(("work" :endpoint "e" :model "m" :key-function my-work-key)
             ("home" :model "m" :endpoint "e")
             ("play" :endpoint "e" :model "m" :key-function nil)
             ("rest" :endpoint "e" :model "m" :other nil))))
      ; IO-134: The form of an entry in the list of providers, Format
      (assert-equal nil (emacs-as-harness--provider-fault)
                    "entries in their form have no fault"))))

; UI-62: The reply where the list of providers has a bad entry, case 3
; IO-134: The form of an entry in the list of providers, Format and Example, refused
; BR-99: A provider's key goes to that provider alone, Rule
(deftest emacs-as-harness-provider-fault-of-a-field-none-of-the-form ()
  (let ((emacs-as-harness-model nil))
    (dolist (case '(((("work" :endpoint "e" :model "m" :key "sk-made-up"))
                     "it has a field :key, which is none of its form")
                    ((("work" :endpoint "e" :key "sk-made-up" :model "m" :other 1))
                     "it has a field :key, which is none of its form")
                    ((("work" :endpoint "e" :key "sk-made-up"))
                     "it has no model")
                    ((("work" :key "sk-made-up" :endpoint "e" :model "m" :key-function "f"))
                     "its key-function is not a symbol")
                    ((("work" :endpoint "e" :model "m")
                      ("work" :endpoint "e" :model "m" :key "sk-made-up"))
                     "it has a field :key, which is none of its form")
                    ((("work" :endpoint "e" :model "m" "sk-made-up" t))
                     "it has a field …, which is none of its form")))
      (let ((emacs-as-harness-providers (car case)))
        ; UI-62: The reply where the list of providers has a bad entry, case 3
        ; BR-99: A provider's key goes to that provider alone, Rule
        (assert-equal (format "Fix work in emacs-as-harness-providers: %s." (nth 1 case))
                      (emacs-as-harness--provider-fault)
                      (format "of %S, the fault is named without the value of a field" (car case)))))
    (let ((emacs-as-harness-providers '(("work" :endpoint "e" :model "m" :key))))
      ; IO-134: The form of an entry in the list of providers, Format
      (assert-equal nil (emacs-as-harness--provider-fault)
                    "a field without a value is one the entry does not have"))))

; UI-62: The reply where the list of providers has a bad entry
; BR-99: A provider's key goes to that provider alone, Rule
(deftest emacs-as-harness-provider-fault-of-an-entry-without-a-name ()
  (let ((emacs-as-harness-model nil))
    (dolist (case `((((:endpoint "e" :model "m" :key "sk-made-up"))
                     "(:endpoint \"e\" :model \"m\" :key …)" "it has no name")
                    (((work :endpoint "e" :model "m" :key "sk-made-up"))
                     "(work :endpoint \"e\" :model \"m\" :key …)" "its name is not a string")
                    (((:endpoint "e" :model "m" "sk-made-up"))
                     "(:endpoint \"e\" :model \"m\" …)" "it has no name")
                    (((:endpoint "e" :model "m" :key-function "sk-made-up"))
                     "(:endpoint \"e\" :model \"m\" :key-function …)" "it has no name")
                    (((("work" :endpoint "e" :model "m" :key "sk-made-up")))
                     "(…)" "its name is not a string")
                    (((:endpoint ("e" :key "sk-made-up") :model "m"))
                     "(:endpoint … :model \"m\")" "it has no name")
                    ((((work :key "sk-made-up") :endpoint "e" :model "m"))
                     "(… :endpoint \"e\" :model \"m\")" "its name is not a string")
                    (((["sk-made-up"] :endpoint "e" :model ["sk-made-up"]))
                     "(… :endpoint \"e\" :model …)" "its name is not a string")
                    (((:endpoint "e" :model ,(lambda () "sk-made-up")))
                     "(:endpoint \"e\" :model …)" "it has no name")
                    (((3 :endpoint work :model 4))
                     "(3 :endpoint work :model 4)" "its name is not a string")
                    ((["work" :endpoint "e" :model "m" :key "sk-made-up"])
                     "…" "it has no name")
                    (((:endpoint "e" . "sk-made-up"))
                     "…" "it has no name")))
      (let* ((emacs-as-harness-providers (car case))
             (before (copy-tree emacs-as-harness-providers)))
        ; UI-62: The reply where the list of providers has a bad entry
        ; BR-99: A provider's key goes to that provider alone, Rule
        (assert-equal (format "Fix %s in emacs-as-harness-providers: %s." (nth 1 case) (nth 2 case))
                      (emacs-as-harness--provider-fault)
                      (format "of %S, the entry is shown without what is none of its form" before))
        ; BR-99: A provider's key goes to that provider alone, Rule
        (assert-equal before emacs-as-harness-providers
                      "the user's own value is as before")))))

; UI-62: The reply where the list of providers has a bad entry, case 2
; IO-134: The form of an entry in the list of providers, Each field: name
; DD-18: Model provider, name
(deftest emacs-as-harness-provider-fault-of-a-name-two-providers-have ()
  (let ((emacs-as-harness-provider-endpoint "https://api.example.com:8443/v1"))
    (let ((emacs-as-harness-model nil)
          (emacs-as-harness-providers '(("work" :endpoint "e" :model "m")
                                        ("home" :endpoint "e" :model "m")
                                        ("work" :endpoint "f" :model "n"))))
      ; UI-62: The reply where the list of providers has a bad entry, case 2
      (assert-equal "Fix work in emacs-as-harness-providers: it names two providers."
                    (emacs-as-harness--provider-fault)
                    "no two entries have the same name"))
    (let ((emacs-as-harness-providers
           '(("api.example.com" :endpoint "e" :model "m"))))
      (let ((emacs-as-harness-model "test-model"))
        ; DD-18: Model provider, name
        (assert-equal "Fix api.example.com in emacs-as-harness-providers: it names two providers."
                      (emacs-as-harness--provider-fault)
                      "the provider the defcustoms give has its endpoint's host name"))
      (let ((emacs-as-harness-model nil))
        ; UI-62: The reply where the list of providers has a bad entry, case 2
        (assert-equal nil (emacs-as-harness--provider-fault)
                      "without a model the defcustoms give no provider")))))

; UC-107: Inspect a project read-only, Extension 1d
; BR-99: A provider's key goes to that provider alone, Rule
(deftest emacs-as-harness-start-leaves-a-key-out-of-the-reply ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_directory root)
     (let ((emacs-as-harness-providers
            '(("work" :endpoint "https://api.example.com/v1" :model "example-model"
               :key "sk-made-up")))
           (emacs-as-harness-model "test-model")
           (reply "Fix work in emacs-as-harness-providers: it has a field :key, which is none of its form.")
           (start (with-current-buffer (messages-buffer) (copy-marker (point-max)))))
       ; UC-107: Inspect a project read-only, Extension 1d
       (assert-equal (list reply nil nil nil)
                     (emacs-as-harness-test--start-in root)
                     "the entry is named, no message is asked for, and no transcript is created")
       (let ((logged (with-current-buffer (messages-buffer)
                       (buffer-substring-no-properties start (point-max)))))
         ; BR-99: A provider's key goes to that provider alone, Rule
         (assert-equal '(t nil)
                       (list (and (string-search reply logged) t)
                             (and (string-search "sk-made-up" logged) t))
                       "*Messages* has the reply and not the key"))))))

; BR-83: The default provider answers unless the user chooses another, Example 1
(deftest emacs-as-harness-start-with-a-listed-provider-uses-the-default ()
  (emacs-as-harness-test--call-with-repository
   (lambda (directory root)
     (let ((default-directory root)
           (emacs-as-harness-session-root (concat directory "sessions/"))
           (emacs-as-harness--conversations nil)
           (emacs-as-harness-provider-endpoint "http://127.0.0.1:9/v1")
           (emacs-as-harness-model "test-model")
           (emacs-as-harness-providers
            '(("work" :endpoint "https://api.example.com/v1" :model "example-model"))))
       (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Inspect this project"))
                 ((symbol-function 'emacs-as-harness--raw-api-request)
                  (lambda (&rest _) nil)))
         (call-interactively 'emacs-as-harness-start-conversation))
       (let ((conversation (cdar emacs-as-harness--conversations)))
         ; BR-83: The default provider answers unless the user chooses another, Example 1
         (assert-equal '(nil :endpoint "http://127.0.0.1:9/v1" :model "test-model")
                       (and conversation
                            (emacs-as-harness--conversation-provider conversation))
                       "the provider the defcustoms give answers"))))))

; BR-83: The default provider answers unless the user chooses another, Rule
; UC-110: Get the model's answer in a Conversation, Variation var 3
(deftest emacs-as-harness-conversation-keeps-its-provider-as-the-list-changes ()
  (emacs-as-harness-test--call-with-repository
   (lambda (directory root)
     (let ((emacs-as-harness-session-root (concat directory "sessions/"))
           (emacs-as-harness--conversations nil)
           (emacs-as-harness--context-lengths nil)
           (emacs-as-harness-providers
            (list (list "work" :endpoint "http://127.0.0.1:9/v1" :model "first-model")))
           (sent nil))
       (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Inspect this project"))
                 ((symbol-function 'emacs-as-harness--http-request)
                  (lambda (endpoint _path body &rest _)
                    ; The list of models has no body
                    (when body
                      (push (list endpoint (cdr (assq 'model (json-parse-string
                                                              (decode-coding-string body 'utf-8)
                                                              :object-type 'alist))))
                            sent))
                    #'ignore)))
         (emacs-as-harness--start-conversation root (car emacs-as-harness-providers))
         (let ((conversation (cdar emacs-as-harness--conversations))
               (entry (car emacs-as-harness-providers)))
           (setq emacs-as-harness-providers
                 (list (list "work" :endpoint "http://127.0.0.1:10/v1" :model "second-model")))
           (emacs-as-harness--agent-loop conversation)
           (setf (plist-get (cdr entry) :endpoint) "http://127.0.0.1:11/v1"
                 (plist-get (cdr entry) :model) "third-model")
           (emacs-as-harness--agent-loop conversation)))
       ; BR-83: The default provider answers unless the user chooses another, Rule
       (assert-equal (make-list 3 '("http://127.0.0.1:9/v1" "first-model"))
                     (reverse sent)
                     "each request goes to the chosen provider as it was chosen")))))

(defun emacs-as-harness-test--ask-provider (answer)
  "What the choice of a provider asks, and what it gives, ANSWER entered."
  (let ((asked nil))
    (cl-letf (((symbol-function 'completing-read)
               (lambda (prompt names &optional predicate require-match _ _ default &rest _)
                 (let ((metadata (completion-metadata "" names predicate)))
                   (setq asked
                         (list prompt
                               (all-completions "" names predicate)
                               (completion-metadata-get metadata 'display-sort-function)
                               (completion-metadata-get metadata 'cycle-sort-function)
                               require-match
                               default)))
                 answer)))
      (let ((given (emacs-as-harness--ask-provider)))
        (list asked given)))))

; UI-60: The words that ask which model provider to use
; DD-18: Model provider, name
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Emacs Lisp HTTP and JSON interfaces, What completing-read gives for a choice with a first name
(deftest emacs-as-harness-ask-provider-names-the-providers ()
  (let* ((emacs-as-harness-provider-endpoint "https://api.example.com:8443/v1")
         (emacs-as-harness-model "test-model")
         (work (list "work" :endpoint "http://127.0.0.1:9/v1" :model "work-model"))
         (alpha (list "Alpha" :endpoint "http://127.0.0.1:10/v1" :model "alpha-model"))
         (emacs-as-harness-providers (list work alpha)))
    ; UI-60: The words that ask which model provider to use
    (assert-equal (list (list "Model provider: " '("api.example.com" "work" "Alpha")
                              'identity 'identity t "api.example.com")
                        work)
                  (emacs-as-harness-test--ask-provider "work")
                  "the names are asked over in their order, and the named one is given")
    ; DD-18: Model provider, name
    (assert-equal '(nil :endpoint "https://api.example.com:8443/v1" :model "test-model")
                  (cadr (emacs-as-harness-test--ask-provider "api.example.com"))
                  "the host name gives the provider of the defcustoms")
    ; UI-60: The words that ask which model provider to use
    (assert-equal nil (cadr (emacs-as-harness-test--ask-provider ""))
                  "an empty answer gives no provider")
    (let ((chosen 'not-asked))
      (ert-simulate-keys (kbd "RET")
        (setq chosen (emacs-as-harness--ask-provider)))
      ; UI-60: The words that ask which model provider to use
      (assert-equal '(nil :endpoint "https://api.example.com:8443/v1" :model "test-model")
                    chosen
                    "RET with nothing typed gives the first"))
    (let ((emacs-as-harness-model nil))
      ; UI-60: The words that ask which model provider to use
      (assert-equal (list (list "Model provider: " '("work" "Alpha")
                                'identity 'identity t "work")
                          alpha)
                    (emacs-as-harness-test--ask-provider "Alpha")
                    "without a model only the listed providers are offered"))))

(defun emacs-as-harness-test--start-choosing (root prefix answer &optional command)
  "What COMMAND, or else the one that starts a Conversation, does in ROOT with
the prefix argument PREFIX, ANSWER
called for the choice of a provider: what it gives, what was asked in order,
a request among them, with the transcripts there at each, and each
Conversation's provider."
  (let* ((default-directory root)
         (emacs-as-harness-session-root (concat root "../sessions/"))
         (emacs-as-harness--conversations nil)
         (asked nil)
         (ask (lambda (question)
                (push (list question
                            (length (and (file-directory-p emacs-as-harness-session-root)
                                         (directory-files emacs-as-harness-session-root nil
                                                          directory-files-no-dot-files-regexp))))
                      asked))))
    (cl-letf (((symbol-function 'read-string)
               (lambda (&rest _) (funcall ask 'message) "Inspect this project"))
              ((symbol-function 'completing-read)
               (lambda (&rest _) (funcall ask 'provider) (funcall answer)))
              ((symbol-function 'emacs-as-harness--raw-api-request)
               (lambda (&rest _) (funcall ask 'request) nil)))
      (let ((given (condition-case nil
                       (let ((current-prefix-arg prefix))
                         (call-interactively (or command 'emacs-as-harness-start-conversation)))
                     (quit 'quit))))
        (list given
              (reverse asked)
              (mapcar (lambda (entry) (emacs-as-harness--conversation-provider (cdr entry)))
                      emacs-as-harness--conversations))))))

; UI-168: The command that starts a Conversation
; UC-107: Inspect a project read-only, Extension 1b
; BR-83: The default provider answers unless the user chooses another, Examples 1 to 3
(deftest emacs-as-harness-start-asks-which-provider ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_directory root)
     (let* ((emacs-as-harness-provider-endpoint "http://127.0.0.1:9/v1")
            (emacs-as-harness-model "test-model")
            (work (list "work" :endpoint "http://127.0.0.1:10/v1" :model "work-model"))
            (emacs-as-harness-providers (list work))
            (chosen (emacs-as-harness-test--start-choosing root '(4) (lambda () "work"))))
       ; UI-168: The command that starts a Conversation
       ; BR-83: The default provider answers unless the user chooses another, Example 2
       (assert-equal (list '((provider 0) (message 1) (request 1)) (list work))
                     (cdr chosen)
                     "with a prefix argument the choice comes first, and the chosen one answers")
       ; BR-83: The default provider answers unless the user chooses another, Example 1
       (assert-equal (list '((message 2) (request 2))
                           '((nil :endpoint "http://127.0.0.1:9/v1" :model "test-model")))
                     (cdr (emacs-as-harness-test--start-choosing
                           root nil (lambda () (error "The user is asked for a provider"))))
                     "without one there is no choice, and the default provider answers")
       (let* ((emacs-as-harness-model nil)
              (without (emacs-as-harness-test--start-choosing root nil (lambda () "work"))))
         ; BR-83: The default provider answers unless the user chooses another, Example 3
         ; UC-107: Inspect a project read-only, Extension 1b
         (assert-equal (list '((provider 2) (message 3) (request 3)) (list work))
                       (cdr without)
                       "without a model the user is asked, and that provider answers"))))))

; UC-107: Inspect a project read-only, Extensions 1a, 1c, and 1d
; UI-180: The reply where there is no Project
; UI-175: The reply where no model is set
; UI-62: The reply where the list of providers has a bad entry
(deftest emacs-as-harness-start-replies-before-the-choice ()
  (emacs-as-harness-test--call-with-repository
   (lambda (directory root)
     (let ((never (lambda () (error "The user is asked for a provider"))))
       (let ((emacs-as-harness-model nil)
             (emacs-as-harness-providers nil))
         ; UC-107: Inspect a project read-only, Extension 1a
         ; UI-175: The reply where no model is set
         (assert-equal '("Set emacs-as-harness-model before starting a Conversation." nil nil)
                       (emacs-as-harness-test--start-choosing root '(4) never)))
       (let ((emacs-as-harness-providers '(("work" :endpoint "e"))))
         ; UC-107: Inspect a project read-only, Extension 1d
         ; UI-62: The reply where the list of providers has a bad entry
         (assert-equal '("Fix work in emacs-as-harness-providers: it has no model." nil nil)
                       (emacs-as-harness-test--start-choosing root '(4) never))
         ; UC-107: Inspect a project read-only, Extension 1c
         ; UI-180: The reply where there is no Project
         (assert-equal (list (format "Not in a Project: %s is not under version control."
                                     (abbreviate-file-name directory))
                             nil nil)
                       (emacs-as-harness-test--start-choosing
                        directory '(4) never 'emacs-as-harness-start-change)))))))

; UC-107: Inspect a project read-only, Extension 1b
; UI-60: The words that ask which model provider to use
(deftest emacs-as-harness-start-starts-nothing-where-the-choice-is-left ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_directory root)
     (let ((emacs-as-harness-model nil)
           (emacs-as-harness-providers
            '(("work" :endpoint "http://127.0.0.1:9/v1" :model "work-model"))))
       (dolist (case (list (list "C-g" (lambda () (signal 'quit nil)) 'quit)
                           (list "no choice" (lambda () "") nil)))
         ; UC-107: Inspect a project read-only, Extension 1b
         ; UI-60: The words that ask which model provider to use
         (assert-equal (list (nth 2 case) '((provider 0)) nil)
                       (emacs-as-harness-test--start-choosing root nil (cadr case))
                       (format "%s: no message is asked for, nothing is sent, and no Conversation is listed"
                               (car case)))
           ; UC-107: Inspect a project read-only, Extension 1b
         (assert-equal nil (file-exists-p (concat root "../sessions/"))
                       (format "%s leaves no transcript" (car case))))))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
; BR-59: read_file reads Project files and refuses undeclared operations, Rule and Example 3
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Git snapshots of a working tree, What Git takes for a repository and its working tree
(deftest emacs-as-harness-project-files-are-those-git-does-not-ignore ()
  (emacs-as-harness-test--call-with-repository
   (lambda (directory root)
     (let ((default-directory root)
           (origin (expand-file-name "origin/" directory))
           (monitor (expand-file-name "monitor" directory))
           (ran (expand-file-name "ran" directory)))
       (make-directory origin)
       (emacs-as-harness-test--git origin "init" "-q")
       (emacs-as-harness-test--write (expand-file-name "in" origin) "x\n")
       (emacs-as-harness-test--write (expand-file-name ".gitignore" origin) "*.out\n")
       (emacs-as-harness-test--git origin "add" ".")
       (emacs-as-harness-test--git origin "commit" "-qm" "c")
       (emacs-as-harness-test--git root "-c" "protocol.file.allow=always"
                                   "submodule" "--quiet" "add" origin "s")
       (make-directory "e")
       (make-directory "o")
       (dolist (file '("a.txt" "d/in.txt" "e/f.txt" "gone.txt" "o/secret.txt"))
         (emacs-as-harness-test--write (expand-file-name file) "x\n"))
       (emacs-as-harness-test--write (expand-file-name ".gitignore") "*.ign\n")
       (emacs-as-harness-test--write
        (expand-file-name ".dir-locals.el")
        "((nil . ((project-vc-ignores . (\"a.txt\"))\n         (project-vc-include-untracked)\n         (project-vc-merge-submodules))))\n")
       (emacs-as-harness-test--git root "add" ".")
       (delete-file "gone.txt")
       (rename-file "e" "g")
       (make-symbolic-link "g" "e")
       (delete-directory "o" t)
       (make-symbolic-link ".." "o")
       (dolist (file '("a b" "c\nd" "\u00e9" "x.ign" "two.txt" "s/new" "s/x.out"))
         (emacs-as-harness-test--write (expand-file-name file) "x\n"))
       (make-symbolic-link "a.txt" "link-file")
       (make-symbolic-link "d" "link-directory")
       (make-symbolic-link "../secret.txt" "link-out")
       (with-temp-buffer
         (dolist (stage '(1 2 3))
           (insert (format "100644 e69de29bb2d1d6434b8b29ae775ad8c2e48c5391 %d\ttwo.txt\n" stage)))
         (call-process-region (point-min) (point-max) "git" nil nil nil
                              "update-index" "--index-info"))
       (emacs-as-harness-test--write monitor "#!/bin/sh\ntouch '" ran "'\n")
       (set-file-modes monitor #o700)
       (emacs-as-harness-test--git root "-C" "s" "config" "core.fsmonitor" monitor)
       (emacs-as-harness-test--git root "config" "core.fsmonitor" monitor)
       (let* ((left (emacs-as-harness-test--left))
              (processes (process-list))
              (handled (cons (regexp-quote directory)
                             (lambda (&rest _) (error "A file name handler ran"))))
              (every '(".dir-locals.el" ".gitignore" ".gitmodules" "a b" "a.txt" "c\nd"
                       "d/in.txt" "g/f.txt" "s/.gitignore" "s/in" "s/new" "two.txt"
                       "\u00e9")))
         (assert-equal every
                       (let ((file-name-handler-alist (list handled)))
                         (emacs-as-harness--project-files root)))
         (assert-equal nil (seq-filter #'process-query-on-exit-flag
                                       (seq-difference (process-list) processes))
                       "Emacs asks about no process")
         (assert-equal nil (file-exists-p ran) "no fsmonitor program is run")
         (assert-equal nil (emacs-as-harness-test--new left) "no Buffer or process is left")
         (cl-letf (((default-value 'project-vc-ignores) '("a.txt"))
                   ((default-value 'project-vc-include-untracked) nil)
                   ((default-value 'project-vc-merge-submodules) nil))
           (assert-equal every (emacs-as-harness--project-files root)
                         "what the user set by default, or in .dir-locals.el, leaves nothing out"))
         (with-temp-buffer
           (setq default-directory root)
           (setq-local project-vc-ignores '("a.txt"))
           (setq-local project-vc-include-untracked nil)
           (setq-local project-vc-merge-submodules nil)
           (cl-letf (((default-value 'project-vc-ignores) '("a.txt"))
                     ((default-value 'project-vc-include-untracked) nil)
                     ((default-value 'project-vc-merge-submodules) nil))
             (assert-equal every (emacs-as-harness--project-files root)
                           "nor does what is set in the current Buffer"))))))))
; IO-152: Arguments and results of the inspection Tools, the paragraph on files
(deftest emacs-as-harness-project-files-of-another-system-leave-out-what-git-ignores ()
  (emacs-as-harness-test--call-with-repository
   (lambda (directory root)
     (let ((default-directory (file-name-as-directory (expand-file-name "hg" root))))
       (dolist (folder '(".hg" "g/inner/d" "g/skipped"))
         (make-directory folder t))
       (dolist (repository '("g" "g/inner" "g/skipped"))
         (emacs-as-harness-test--git default-directory "init" "-q" repository)
         (emacs-as-harness-test--write
          (expand-file-name (concat repository "/.gitignore")) ".env\n"))
       (emacs-as-harness-test--write (expand-file-name "g/.gitignore") ".env\nskipped/\n")
       (dolist (file '(".env" "a" "g/.env" "g/b" "g/inner/.env" "g/inner/d/c" "g/skipped/s"))
         (emacs-as-harness-test--write (expand-file-name file) "x\n"))
       (make-symbolic-link "g" "link")
       (assert-equal '(".env" "a" "g/.gitignore" "g/b" "g/inner/.gitignore" "g/inner/d/c")
                     (emacs-as-harness--project-files default-directory))
       (make-directory "broken")
       (emacs-as-harness-test--write (expand-file-name "broken/.git")
                                     "gitdir: " directory "none\n")
       (emacs-as-harness-test--write (expand-file-name "broken/.env") "x\n")
       (assert-equal "error" (car (emacs-as-harness-test--list-files default-directory))
                     "a repository Git cannot read")
       (delete-file "broken/.git")
       (make-directory "broken/.git")
       (emacs-as-harness-test--write (expand-file-name "broken/.git/HEAD") "junk\n")
       (assert-equal '(".env" "a" "broken/.env" "g/.gitignore" "g/b"
                       "g/inner/.gitignore" "g/inner/d/c")
                     (emacs-as-harness--project-files default-directory)
                     "a folder Git says is no repository is as any other")
       (set-file-modes "broken/.git" 0)
       (unwind-protect
           (assert-equal "error" (car (emacs-as-harness-test--list-files default-directory))
                         "a .git Git cannot read")
         (set-file-modes "broken/.git" #o700))))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Git snapshots of a working tree, What Git takes for a repository and its working tree
(deftest emacs-as-harness-project-files-ask-git-what-is-a-repository ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (let ((default-directory (file-name-as-directory (expand-file-name "hg" root)))
           (command (symbol-function 'vc-git-command))
           (asked nil))
       (dolist (folder '(".hg" "linked" "empty/.git" "plain"))
         (make-directory folder t))
       (emacs-as-harness-test--git default-directory "init" "-q" "linked")
       (delete-file "linked/.git/HEAD")
       (make-symbolic-link "refs/heads/unborn" "linked/.git/HEAD")
       (emacs-as-harness-test--write (expand-file-name "linked/.gitignore") ".env\n")
       (dolist (file '("linked/.env" "empty/.env" "plain/a"))
         (emacs-as-harness-test--write (expand-file-name file) "x\n"))
       (cl-letf (((symbol-function 'vc-git-command)
                  (lambda (&rest arguments)
                    (when (member "rev-parse" arguments)
                      (push (file-relative-name default-directory root) asked))
                    (apply command arguments))))
         (assert-equal '("empty/.env" "linked/.gitignore" "plain/a")
                       (emacs-as-harness--project-files default-directory)
                       "a repository whose HEAD is a link, in another system's Project"))
       (assert-equal '("./" "hg/empty/" "hg/linked/") (sort asked #'string<)
                     "Git is asked once of each folder with a .git, and of no other")
       (delete-file (expand-file-name ".git/HEAD" root))
       (make-symbolic-link "refs/heads/unborn" (expand-file-name ".git/HEAD" root))
       (emacs-as-harness-test--write (expand-file-name ".gitignore" root) "a\n")
       (assert-equal '("empty/.env" "linked/.gitignore")
                     (emacs-as-harness--project-files default-directory)
                     "such a repository around the Project")))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
; BR-52: list_files names the Project's files and refuses undeclared operations, Example 3
(deftest emacs-as-harness-project-files-leave-out-what-a-repository-above-ignores ()
  (emacs-as-harness-test--call-with-repository
   (lambda (directory root)
     (let ((project (expand-file-name "sub/hg/" root))
           (link (expand-file-name "link" directory)))
       (dolist (folder '(".hg" "secret" "all"))
         (make-directory (expand-file-name folder project) t))
       (emacs-as-harness-test--write (expand-file-name ".gitignore" root)
                                     ".env\nsecret/\nall/\n")
       (dolist (file '(".env" "a" "secret/k" "all/b"))
         (emacs-as-harness-test--write (expand-file-name file project) "x\n"))
       (make-symbolic-link project link)
       (assert-equal '("a") (emacs-as-harness--project-files project)
                     "a repository two levels up")
       (assert-equal '("a") (emacs-as-harness--project-files (file-name-as-directory link))
                     "a root reached through a link")
       (assert-equal nil (emacs-as-harness--project-files (expand-file-name "all/" project))
                     "the repository above ignores the whole Project")
       (dolist (variable (list (concat "GIT_WORK_TREE=" project)
                               (concat "GIT_DIR=" directory)
                               (concat "GIT_CEILING_DIRECTORIES=" root)))
         (let ((process-environment (cons variable process-environment)))
           (assert-equal '("a") (emacs-as-harness--project-files project) variable)))))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
(deftest emacs-as-harness-project-files-are-each-as-the-repository-around-it-has-it ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (let ((default-directory root))
       (make-directory "n")
       (emacs-as-harness-test--write (expand-file-name "n/f") "x\n")
       (emacs-as-harness-test--git root "add" "n/f")
       (emacs-as-harness-test--git root "init" "-q" "n")
       (emacs-as-harness-test--git root "init" "-q" "~")
       (emacs-as-harness-test--write (expand-file-name "n/.gitignore") ".env\n")
       (dolist (file '("n/.env" "./~/g"))
         (emacs-as-harness-test--write (expand-file-name file) "x\n"))
       (emacs-as-harness-test--git root "init" "-q" "broken")
       (emacs-as-harness-test--write (expand-file-name "broken/.git/config") "[\n")
       (emacs-as-harness-test--write (expand-file-name ".gitignore") "broken/\n")
       (make-symbolic-link "." "self")
       (make-symbolic-link "broken" "to-broken")
       (assert-equal '(".gitignore" "n/.gitignore" "n/f" "~/g")
                     (emacs-as-harness--project-files root))
       (emacs-as-harness-test--write (expand-file-name ".gitignore") "")
       (assert-equal "error" (car (emacs-as-harness-test--list-files root))
                     "a repository in it that Git refuses to read")))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
(deftest emacs-as-harness-project-files-are-those-of-the-folder-they-are-in ()
  (emacs-as-harness-test--call-with-repository
   (lambda (directory root)
     (let ((default-directory root)
           (origin (expand-file-name "origin/" directory)))
       (make-directory origin)
       (emacs-as-harness-test--git origin "init" "-q")
       (emacs-as-harness-test--write (expand-file-name "in" origin) "x\n")
       (emacs-as-harness-test--git origin "add" ".")
       (emacs-as-harness-test--git origin "commit" "-qm" "c")
       (emacs-as-harness-test--git root "-c" "protocol.file.allow=always"
                                   "submodule" "--quiet" "add" origin "sub")
       (emacs-as-harness-test--git root "commit" "-qm" "c")
       (call-process "cp" nil nil nil "-r" "sub" "copy")
       (emacs-as-harness-test--git root "worktree" "add" "-q" "tree")
       (emacs-as-harness-test--git root "init" "-q" "--separate-git-dir"
                                   (expand-file-name "apart.git" directory) "apart")
       (emacs-as-harness-test--write (expand-file-name "copy/.gitignore") ".env\n")
       (dolist (file '("sub/new" "copy/.env" "copy/own" "tree/t" "apart/a"))
         (emacs-as-harness-test--write (expand-file-name file) "x\n"))
       (assert-equal '(".gitmodules" "apart/a" "copy/.gitignore" "copy/in" "copy/own"
                       "sub/in" "sub/new" "tree/.gitmodules" "tree/t")
                     (emacs-as-harness--project-files root))))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
(deftest emacs-as-harness-project-files-gives-an-error-where-git-takes-git-for-none ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (delete-file (expand-file-name ".git/HEAD" root))
     (emacs-as-harness-test--write (expand-file-name "a" root) "x\n")
     (assert-equal "error" (car (emacs-as-harness-test--list-files root))))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
; BR-52: list_files names the Project's files and refuses undeclared operations, Example 3
(deftest emacs-as-harness-project-files-are-gits-whatever-backends-are-handled ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (dolist (file '(".env" "a"))
       (emacs-as-harness-test--write (expand-file-name file root) "x\n"))
     (emacs-as-harness-test--write (expand-file-name ".gitignore" root) ".env\n")
     (dolist (backends '(nil (Hg)))
       (cl-letf (((default-value 'vc-handled-backends) backends))
         (assert-equal '(".gitignore" "a") (emacs-as-harness--project-files root)
                       (format "set by default: %S" backends)))
       (with-temp-buffer
         (setq-local vc-handled-backends backends)
         (assert-equal '(".gitignore" "a") (emacs-as-harness--project-files root)
                       (format "set in the current Buffer: %S" backends)))))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
; BR-52: list_files names the Project's files and refuses undeclared operations, Example 3
(deftest emacs-as-harness-project-files-are-gits-whatever-directories-vc-passes-over ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (dolist (file '(".env" "a"))
       (emacs-as-harness-test--write (expand-file-name file root) "x\n"))
     (emacs-as-harness-test--write (expand-file-name ".gitignore" root) ".env\n")
     (let ((vc-ignore-dir-regexp "project"))
       (assert-equal '(".gitignore" "a") (emacs-as-harness--project-files root)
                     "vc-ignore-dir-regexp"))
     (let ((vc-ignore-dir-regexp nil)
           (locate-dominating-stop-dir-regexp "project"))
       (assert-equal '(".gitignore" "a") (emacs-as-harness--project-files root)
                     "locate-dominating-stop-dir-regexp")))))

; UL-22: Project, definition
; IO-152: Arguments and results of the inspection Tools, the paragraph on files
(deftest emacs-as-harness-project-files-are-gits-beside-a-folder-of-rcs-or-cvs ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (dolist (folder '("RCS" "sub/CVS"))
       (make-directory (expand-file-name folder root) t))
     (dolist (file '(".env" "a" "sub/.env" "sub/CVS/Entries"))
       (emacs-as-harness-test--write (expand-file-name file root) ""))
     (emacs-as-harness-test--write (expand-file-name ".gitignore" root) ".env\n")
     (assert-equal '(".gitignore" "a" "sub/CVS/Entries")
                   (emacs-as-harness--project-files root))
     (assert-equal '("CVS/Entries")
                   (emacs-as-harness--project-files (expand-file-name "sub/" root))))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
(deftest emacs-as-harness-project-files-are-gits-where-a-project-not-gits-is-remembered ()
  (dolist (case (list (list nil '("a")) (list '(Hg) nil)))
    (emacs-as-harness-test--call-with-repository
     (lambda (_ root)
       (dolist (file '(".env" "a"))
         (emacs-as-harness-test--write (expand-file-name file root) "x\n"))
       (emacs-as-harness-test--write (expand-file-name ".gitignore" root) ".env\n")
       (make-directory (expand-file-name ".hg" root))
       (let ((vc-handled-backends (car case))
             (project-vc-extra-root-markers (cadr case)))
         (project-current nil root))
       (assert-equal '(".gitignore" "a")
                     (condition-case failure
                         (emacs-as-harness--project-files root)
                       (error (error-message-string failure)))
                     (format "%S" case))))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
; UL-22: Project, definition
(deftest emacs-as-harness-project-files-are-all-where-another-system-keeps-them ()
  (emacs-as-harness-test--call-with-project
   (lambda (directory)
     (let ((default-directory (expand-file-name "project/" directory)))
       (make-directory ".hg")
       (make-directory "d/.git")
       (dolist (file '(".gitignore" "b" "e" "x.ign" "d/a" "d/.git/config" ".hg/requires"))
         (emacs-as-harness-test--write (expand-file-name file) "*.ign\n"))
       (make-symbolic-link "d" "link-directory")
       (make-symbolic-link "../secret.txt" "link-out")
       (call-process "mkfifo" nil nil nil "fifo")
       (assert-equal '(".gitignore" ".hg/requires" "b" "d/a" "e" "x.ign")
                     (emacs-as-harness--project-files default-directory))))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
; Git snapshots of a working tree, What Git takes for a repository and its working tree
(deftest emacs-as-harness-project-files-gives-an-error-where-git-fails ()
  (emacs-as-harness-test--call-with-repository
   (lambda (directory root)
     (emacs-as-harness-test--write (expand-file-name ".git/index" root) "no index\n")
     (let ((left (emacs-as-harness-test--left)))
       (assert-equal 'no-list (condition-case nil
                                  (emacs-as-harness--project-files root)
                                (error 'no-list)))
       (assert-equal nil (emacs-as-harness-test--new left) "no Buffer or process is left"))
     (let ((late (expand-file-name "late/" directory)))
       (make-directory late)
       (project-current nil late)
       (emacs-as-harness-test--git late "init" "-q")
       (emacs-as-harness-test--write (expand-file-name "a" late) "x\n")
       (assert-equal '("a") (condition-case failure
                                (emacs-as-harness--project-files late)
                              (error (error-message-string failure)))
                     "a Project just made is listed")))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
(deftest emacs-as-harness-project-files-gives-the-error-of-a-listing-of-emacs ()
  (emacs-as-harness-test--call-with-project
   (lambda (directory)
     (let* ((root (expand-file-name "project/" directory))
            (closed (expand-file-name "closed" root)))
       (make-directory (expand-file-name ".hg" root))
       (make-directory closed)
       (set-file-modes closed 0)
       (unwind-protect
           (assert-equal t (condition-case failure
                               (progn (emacs-as-harness--project-files root) nil)
                             (error (and (string-match-p "closed" (error-message-string failure))
                                         t))))
         (set-file-modes closed #o700))))))

; IO-152: Arguments and results of the inspection Tools, Each field: length
(deftest emacs-as-harness-cut-content-keeps-whole-lines-to-the-length ()
  (let ((last "\n(cut here: there is more; ask for less)")
        (line (make-string 49999 ?\u00e9)))
    (dolist (case (list
                   (list "" "" "no content")
                   (list (concat line "\n" line "a") (concat line "\n" line "a")
                         "100,000 characters are kept")
                   (list (concat line "\n" line "ab") (concat line last)
                         "one more is not")
                   (list (concat line "\n" line "a\nb") (concat line "\n" line "a" last)
                         "a line that ends at the length is kept")
                   (list (make-string 100001 ?a) (concat (make-string 100000 ?a) last)
                         "a first line that does not fit")
                   (list (concat (make-string 100000 ?a) "b\nc")
                         (concat (make-string 100000 ?a) last)
                         "a first line that does not fit, with more after it")))
      (assert-equal (nth 1 case) (emacs-as-harness--cut-content (car case)) (nth 2 case)))))

; IO-152: Arguments and results of the inspection Tools, Each field: description and parameter descriptions
; ADR-16: Build the harness's own features as Extensions, Decision
(deftest emacs-as-harness-read-code-is-declared ()
  (let ((tool (cdr (assoc "read_code" emacs-as-harness--tools))))
    (assert-equal '("Search the code of the Project, or of one of its folders, for lines matching a regular expression"
                    (("query" :type string
                      :description "Extended regular expression, as grep -E reads it; letter case matters")
                     ("folder" :type string
                      :description "Path of the folder from the Project's root; the whole Project where left out"
                      :optional t))
                    reads)
                  (mapcar (lambda (key) (plist-get tool key))
                          '(:description :parameters :effect)))))

(defun emacs-as-harness-test--read-code (root query &optional folder)
  "The type and the text of what read_code gives."
  (emacs-as-harness-test--request
   root "read_code" `((query . ,query) ,@(and folder `((folder . ,folder))))))

; IO-152: Arguments and results of the inspection Tools, Each field: folder and content, and the paragraph on the writer
(deftest emacs-as-harness-read-code-searches-one-folder ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (dolist (folder '("a/b" "a-2"))
       (make-directory (expand-file-name folder root) t))
     (dolist (file '("a/in" "a/b/two" "a-2/out" "top"))
       (emacs-as-harness-test--write (expand-file-name file root) "in\n"))
     (dolist (case '(("a" "result" "a/b/two:1:in\na/in:1:in")
                     ("a/b/" "result" "a/b/two:1:in")
                     ("missing" "error" "missing does not exist")
                     ("top" "error" "top is not a folder")
                     (".." "error" ".. is outside the Project")))
       (assert-equal (cdr case)
                     (emacs-as-harness-test--read-code root "in" (car case))
                     (car case))))))

; BR-6: read_code searches code and refuses undeclared operations, Example 1
; IO-152: Arguments and results of the inspection Tools, Each field: query and content
; Git snapshots of a working tree, Searching the listed files with grep
(deftest emacs-as-harness-read-code-gives-the-matching-lines ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (emacs-as-harness-test--write (expand-file-name "a.txt" root) "Alpha\nalpha beta\n\nbeta")
     (emacs-as-harness-test--write (expand-file-name "d/b.txt" root)
                                   "beta \xc3\xa9\r\nalpha\r\n")
     (emacs-as-harness-test--write (expand-file-name "empty" root) "")
     (emacs-as-harness-test--write (expand-file-name "-g.txt" root) "agree\n")
     (emacs-as-harness-test--write (expand-file-name "c:d.txt" root) "refuse\n")
     (emacs-as-harness-test--write (expand-file-name "e\nf.txt" root) "-x\n")
     (emacs-as-harness-test--write (expand-file-name ".gitignore" root) "*.ign\n")
     (emacs-as-harness-test--write (expand-file-name "x.ign" root) "alpha\n")
     (let ((every (concat "-g.txt:1:agree\n.gitignore:1:*.ign\n"
                          "a.txt:1:Alpha\na.txt:2:alpha beta\na.txt:3:\na.txt:4:beta\n"
                          "c:d.txt:1:refuse\n"
                          "d/b.txt:1:beta \u00e9\nd/b.txt:2:alpha\n"
                          "e\nf.txt:1:-x")))
       (dolist (case (list '("alpha" "a.txt:2:alpha beta\nd/b.txt:2:alpha")
                           '("Alpha" "a.txt:1:Alpha")
                           '("^beta" "a.txt:4:beta\nd/b.txt:1:beta \u00e9")
                           '("beta \u00e9" "d/b.txt:1:beta \u00e9")
                           '("beta$" "a.txt:2:alpha beta\na.txt:4:beta")
                           '("^alpha$" "")
                           '("agree|refuse" "-g.txt:1:agree\nc:d.txt:1:refuse")
                           '("-x" "e\nf.txt:1:-x")
                           (list "" every)
                           (list "q*" every)
                           '("ALPHA" "")
                           '("Alpha\nrefuse" "a.txt:1:Alpha\nc:d.txt:1:refuse")))
         (assert-equal (list "result" (cadr case))
                       (emacs-as-harness-test--read-code root (car case))
                       (format "%S" case)))))))

; IO-152: Arguments and results of the inspection Tools, Each field: content
(deftest emacs-as-harness-read-code-leaves-out-a-byte-order-mark ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (emacs-as-harness-test--write (expand-file-name "a.txt" root)
                                   "\xef\xbb\xbfone\n\xef\xbb\xbftwo\n")
     (assert-equal '("result" "a.txt:1:one\na.txt:2:\ufefftwo")
                   (emacs-as-harness-test--read-code root "o")
                   "only the mark that starts the file is left out"))))

; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; Git snapshots of a working tree, Searching the listed files with grep
(deftest emacs-as-harness-read-code-leaves-grep-nothing-to-ask-or-to-show ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (emacs-as-harness-test--write (expand-file-name "a.txt" root) "in\n")
     (let ((make (symbol-function 'make-process))
           (write (symbol-function 'write-region))
           (processes (process-list))
           (visits nil)
           (asks nil)
           (names nil)
           (modes nil))
       (cl-letf (((symbol-function 'make-process)
                  (lambda (&rest arguments)
                    (prog1 (apply make arguments)
                      (setq names (car (last (plist-get arguments :command)))
                            modes (file-modes names)
                            asks (seq-filter #'process-query-on-exit-flag
                                             (seq-difference (process-list) processes))))))
                 ((symbol-function 'write-region)
                  (lambda (&rest arguments)
                    (push (nth 4 arguments) visits)
                    (apply write arguments))))
         (assert-equal '("result" "a.txt:1:in") (emacs-as-harness-test--read-code root "in")))
       (assert-equal '(silent) visits "Emacs tells of no file written")
       (assert-equal nil asks "Emacs asks about no process when it is closed")
       (assert-equal #o600 modes "the file of names is the user's alone")
       (assert-equal nil (file-exists-p names) "the file of names is taken away")))))

; IO-152: Arguments and results of the inspection Tools, Each field: content, and the paragraph on the writer
; Git snapshots of a working tree, Searching the listed files with grep
(deftest emacs-as-harness-read-code-refuses-a-malformed-expression ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (emacs-as-harness-test--write (expand-file-name "a.txt" root) "(-\n")
     (assert-equal '("error" "grep: Unmatched ( or \\(")
                   (emacs-as-harness-test--read-code root "(")
                   "grep tries the query once, on no file")
     (assert-equal '("result" "") (emacs-as-harness-test--read-code root "out")
                   "no match is no error")
     (assert-equal '("result" "a.txt:1:(-") (emacs-as-harness-test--read-code root "\\-")
                   "a warning is no error")
     (assert-equal '("error" "the query is no extended regular expression: it holds a null character")
                   (emacs-as-harness-test--read-code root "out\0|-")
                   "grep is not given the query cut"))))

; IO-152: Arguments and results of the inspection Tools, Each field: content
; UC-110: Get the model's answer in a Conversation, Extension 3a
(deftest emacs-as-harness-read-code-gives-an-error-where-grep-fails ()
  (emacs-as-harness-test--call-with-repository
   (lambda (directory root)
     (emacs-as-harness-test--write (expand-file-name "a.txt" root) "in\n")
     (let* ((grep-program "nogrep")
            (given (emacs-as-harness-test--read-code root "in")))
       (assert-equal "error" (car given) "there is no grep")
       (assert-equal t (and (string-match-p "nogrep" (cadr given)) t)
                     "the shell's words are given"))
     (let ((grep-program (expand-file-name "grep" directory)))
       (emacs-as-harness-test--write
        grep-program "#!/bin/sh\ncase $1 in -E) exit 1;; -snHIE) exit 255;; esac\nexec grep \"$@\"\n")
       (set-file-modes grep-program #o700)
       (assert-equal "error" (car (emacs-as-harness-test--read-code root "in"))
                     "xargs ends with another status")))))

(defun emacs-as-harness-test--meanwhile (change root query)
  "What read_code gives where CHANGE is called between the listing and grep."
  (let ((make (symbol-function 'make-process)))
    (cl-letf (((symbol-function 'make-process)
               (lambda (&rest arguments)
                 (funcall change)
                 (apply make arguments))))
      (emacs-as-harness-test--read-code root query))))

; BR-59: read_file reads Project files and refuses undeclared operations, Example 3
; IO-152: Arguments and results of the inspection Tools, the paragraph on files
(deftest emacs-as-harness-read-code-gives-nothing-of-a-link-changed-meanwhile ()
  (emacs-as-harness-test--call-with-project
   (lambda (directory)
     (let* ((root (expand-file-name "project/" directory))
            (inside (expand-file-name "d" root)))
       (make-directory (expand-file-name ".hg" directory))
       (emacs-as-harness-test--write (expand-file-name "a.txt" root) "in\n")
       (emacs-as-harness-test--write (expand-file-name "secret.txt" inside) "in\n")
       (emacs-as-harness-test--write (expand-file-name "z.txt" root) "in\n")
       (assert-equal
        '("result" "a.txt:1:in\nz.txt:1:in")
        (emacs-as-harness-test--meanwhile
         (lambda ()
           (rename-file inside (expand-file-name "e" root))
           (make-symbolic-link ".." inside))
         root "in|secret")
        "grep follows the link, and nothing of it is given")))))

; IO-152: Arguments and results of the inspection Tools, the paragraphs on the writer and on files
(deftest emacs-as-harness-read-code-passes-over-what-it-cannot-read ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (dolist (file '("a.txt" "gone.txt" "z.txt"))
       (emacs-as-harness-test--write (expand-file-name file root) "in\n"))
     (emacs-as-harness-test--write (expand-file-name "null.txt" root)
                                   "in\n" (make-string 1000000 ?a) "\n\0")
     (emacs-as-harness-test--write (expand-file-name "closed.txt" root) "in\n")
     (set-file-modes (expand-file-name "closed.txt" root) 0)
     (assert-equal
      '("result" "a.txt:1:in\nz.txt:1:in")
      (emacs-as-harness-test--meanwhile
       (lambda () (delete-file (expand-file-name "gone.txt" root)))
       root "^in")))))

(defun emacs-as-harness-test--noting-grep (function)
  "Call FUNCTION with a function that gives grep's process and file of names."
  (let ((make (symbol-function 'make-process))
        (noted nil))
    (cl-letf (((symbol-function 'make-process)
               (lambda (&rest arguments)
                 (setq noted (cons nil (car (last (plist-get arguments :command)))))
                 (setcar noted (apply make arguments)))))
      (funcall function (lambda () noted)))))

; IO-152: Arguments and results of the inspection Tools, Each field: content and length
; Git snapshots of a working tree, Searching the listed files with grep
(deftest emacs-as-harness-read-code-ends-once-the-content-is-full ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (emacs-as-harness-test--write (expand-file-name "a.txt" root)
                                   (apply #'concat (make-list 20000 (concat (make-string 90 ?a) "\n"))))
     (emacs-as-harness-test--write (expand-file-name "z.txt" root) "a\n")
     (emacs-as-harness-test--noting-grep
      (lambda (grep)
        (let ((left (emacs-as-harness-test--left))
              (given (emacs-as-harness-test--read-code root "a")))
          (assert-equal 'signal (process-status (car (funcall grep))) "grep is ended")
          (assert-equal t (string-suffix-p "a\n(cut here: there is more; ask for less)"
                                           (cadr given)))
          (assert-equal t (< 99000 (length (cadr given)) 100100))
          (assert-equal nil (file-exists-p (cdr (funcall grep))) "the file of names is taken away")
          (assert-equal nil (emacs-as-harness-test--new left) "no Buffer or process is left")))))))

; IO-152: Arguments and results of the inspection Tools, Each field: length
(deftest emacs-as-harness-read-code-cuts-a-line-longer-than-the-content ()
  (dolist (case '(("a" ?a) ("\xc3\xa9" ?\u00e9) ("\xf0\x9f\x98\x80" ?\U0001f600)))
    (emacs-as-harness-test--call-with-repository
     (lambda (_ root)
       (emacs-as-harness-test--write (expand-file-name "a.txt" root)
                                     (apply #'concat (make-list 1000000 (car case))))
       (assert-equal (list "result" (concat "a.txt:1:" (make-string (- 100000 8) (cadr case))
                                           "\n(cut here: there is more; ask for less)"))
                     (emacs-as-harness-test--read-code root ".")
                     (string (cadr case)))))))

; UC-110: Get the model's answer in a Conversation, Extension 3a
; BR-44: A Tool's operation ends once, and in time, Rule
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
(deftest emacs-as-harness-read-code-gives-an-error-or-quit-once ()
  (dolist (case (list (list "Broken" (lambda () (error "Broken")))
                      (list "Quit" (lambda () (setq quit-flag t) (dotimes (_ 10))))))
    (emacs-as-harness-test--call-with-repository
     (lambda (_ root)
       (emacs-as-harness-test--write (expand-file-name "a.txt" root)
                                     (apply #'concat (make-list 20000 (concat (make-string 90 ?a) "\n"))))
       (emacs-as-harness-test--noting-grep
        (lambda (grep)
          (let ((emacs-as-harness-enabled-tools '("read_code"))
                (left (emacs-as-harness-test--left))
                (functions emacs-as-harness-event-functions)
                (given nil)
                (quit nil))
            (cl-letf (((symbol-function 'emacs-as-harness--decode)
                       (lambda (_) (funcall (cadr case)))))
              (unwind-protect
                  (progn
                    (emacs-as-harness--carry-out
                     (list :session-id "ses_123" :root root) "read_code" "{\"query\":\"a\"}"
                     (lambda (message) (push message given)))
                    (emacs-as-harness-test--wait (lambda () given) "what read_code gives")
                    (accept-process-output nil 0.3))
                (setq quit quit-flag
                      quit-flag nil)))
            (assert-equal (list (list "error" (car case)))
                          (mapcar (lambda (message) (list (cdr (nth 0 message)) (cdr (nth 2 message))))
                                  given)
                          (car case))
            (assert-equal nil quit "no quit is left over")
            (assert-equal nil (file-exists-p (cdr (funcall grep))) "the file of names is taken away")
            (assert-equal nil (emacs-as-harness-test--new left) "no Buffer or process is left")
            (assert-equal functions emacs-as-harness-event-functions
                          "no function that follows events is left"))))))))

; BR-44: A Tool's operation ends once, and in time, Rule
(deftest emacs-as-harness-read-code-leaves-nothing-where-grep-cannot-start ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (emacs-as-harness-test--write (expand-file-name "a.txt" root) "in\n")
     (let ((left (emacs-as-harness-test--left))
           (names nil))
       (cl-letf (((symbol-function 'make-process)
                  (lambda (&rest arguments)
                    (setq names (car (last (plist-get arguments :command))))
                    (error "No shell"))))
         (assert-equal '("error" "No shell") (emacs-as-harness-test--read-code root "in")))
       (assert-equal nil (file-exists-p names) "the file of names is taken away")
       (assert-equal nil (emacs-as-harness-test--new left) "no Buffer or process is left")))))

; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
(deftest emacs-as-harness-read-code-gives-an-error-in-the-listing ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (emacs-as-harness-test--write (expand-file-name "a.txt" root) "in\n")
     (cl-letf (((symbol-function 'file-regular-p)
                (lambda (file)
                  (if (string-suffix-p "a.txt" file) (error "Broken") t))))
       (assert-equal '("error" "Broken") (emacs-as-harness-test--read-code root "in"))))))

(defun emacs-as-harness-test--stop (session-id drop)
  "Stop a Conversation of SESSION-ID that keeps DROP, as the user does."
  (emacs-as-harness--stop (make-emacs-as-harness--conversation
                           :session-id session-id :status 'running :transcript "t"
                           :run (list drop 0)
                           :messages '(((role . "user") (content . "x"))))))

(defun emacs-as-harness-test--stop-read-code (root during running)
  "Start read_code in ROOT, and stop its Conversation.
Where DURING is `search', stop once grep has written the file RUNNING."
  (let ((emacs-as-harness-enabled-tools '("read_code"))
        (left (emacs-as-harness-test--left))
        (functions emacs-as-harness-event-functions)
        (timers (copy-sequence timer-list))
        (given nil)
        (drop nil))
    (emacs-as-harness-test--noting-grep
     (lambda (grep)
       (setq drop (emacs-as-harness--carry-out
                   (list :session-id "ses_123" :root root) "read_code" "{\"query\":\"in\"}"
                   (lambda (message) (push message given))))
       (when (eq during 'search)
         (emacs-as-harness-test--wait
          (lambda () (< 0 (or (file-attribute-size (file-attributes running)) 0))) "what grep writes")
         (accept-process-output nil 0.1))
       (emacs-as-harness-test--stop "ses_123" drop)
       (accept-process-output nil 0.3)
       (assert-equal nil (file-exists-p (cdr (funcall grep))) "the file of names is taken away")))
    (assert-equal nil given (format "nothing is given once stopped: %s" during))
    (assert-equal nil (emacs-as-harness-test--new left) "no Buffer or process is left")
    (assert-equal nil (seq-difference timer-list timers #'eq) "no timer is left")
    (assert-equal functions emacs-as-harness-event-functions
                  "no function that follows events is left")))

; UC-110: Get the model's answer in a Conversation, Extension 1b
; BR-44: A Tool's operation ends once, and in time, Rule
; ADR-16: Build the harness's own features as Extensions, Decision
(deftest emacs-as-harness-read-code-ends-where-the-user-stops ()
  (emacs-as-harness-test--call-with-repository
   (lambda (directory root)
     (emacs-as-harness-test--write (expand-file-name "a.txt" root) "in\n")
     (emacs-as-harness-test--stop-read-code root 'start nil)
     (let* ((running (expand-file-name "running" directory))
            (grep-program (expand-file-name "grep" directory)))
       (emacs-as-harness-test--write
        grep-program "#!/bin/sh\ncase $1 in -E) exit 1;; -sLaF) exec grep \"$@\";; esac\n"
        "printf './a.txt\\0%s\\n' 1:in\necho $$ >'" running "'\nexec sleep 30\n")
       (set-file-modes grep-program #o700)
       (emacs-as-harness-test--stop-read-code root 'search running)
       (let ((pid (string-to-number (emacs-as-harness-test--file-string running))))
         (assert-equal t (and (member (alist-get 'state (process-attributes pid)) '(nil "Z")) t)
                       "what grep was is ended"))))))

; IO-133: The events an Extension can follow, Each field: type and session-id, and the paragraph on the writer
; BR-44: A Tool's operation ends once, and in time, Rule
; UC-110: Get the model's answer in a Conversation, Extension 3d
(deftest emacs-as-harness-read-code-ends-at-its-own-conversations-events ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (emacs-as-harness-test--write (expand-file-name "a.txt" root) "in\n")
     (emacs-as-harness-test--write (expand-file-name "b.txt" root) "in\n")
     (dolist (case '(("ses_123" tool-returned nil)
                     ("ses_123" stopped nil)
                     ("ses_123" unwritten nil)
                     ("ses_123" failed nil)
                     ("ses_123" message "a.txt:1:in\nb.txt:1:in")
                     ("ses_456" tool-returned "a.txt:1:in\nb.txt:1:in")
                     ("ses_456" stopped "a.txt:1:in\nb.txt:1:in")))
       (let ((emacs-as-harness-enabled-tools '("read_code"))
             (functions emacs-as-harness-event-functions)
             (given nil))
         (emacs-as-harness--carry-out
          (list :session-id "ses_123" :root root) "read_code" "{\"query\":\"in\"}"
          (lambda (message) (setq given (cdr (nth 2 message)))))
         (run-hook-with-args 'emacs-as-harness-event-functions
                             (list :type (cadr case) :session-id (car case)))
         (if (nth 2 case)
             (emacs-as-harness-test--wait (lambda () given) "what read_code gives")
           (accept-process-output nil 0.3))
         (assert-equal (nth 2 case) given (format "%S" case))
         (assert-equal functions emacs-as-harness-event-functions
                       (format "no function that follows events is left: %S" case)))))))

; IO-152: Arguments and results of the inspection Tools, Each field: description and parameter descriptions
; ADR-16: Build the harness's own features as Extensions, Decision
(deftest emacs-as-harness-list-files-is-declared ()
  (let ((tool (cdr (assoc "list_files" emacs-as-harness--tools))))
    (assert-equal '("List the files of the Project, or of one of its folders"
                    (("folder" :type string
                      :description "Path of the folder from the Project's root; the whole Project where left out"
                      :optional t))
                    reads)
                  (mapcar (lambda (key) (plist-get tool key))
                          '(:description :parameters :effect)))))

(defun emacs-as-harness-test--list-files (root &optional folder)
  "The type and the text of what list_files gives."
  (emacs-as-harness-test--request
   root "list_files" (and folder `((folder . ,folder)))))

; BR-52: list_files names the Project's files and refuses undeclared operations, Examples 1 and 3
; IO-152: Arguments and results of the inspection Tools, Each field: content
(deftest emacs-as-harness-list-files-names-the-files-git-does-not-ignore ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (assert-equal '("result" "") (emacs-as-harness-test--list-files root)
                   "a Project without files")
     (emacs-as-harness-test--write (expand-file-name ".gitignore" root) "*.ign\n")
     (emacs-as-harness-test--write (expand-file-name "d/null" root) "\0")
     (emacs-as-harness-test--write (expand-file-name "new" root) "x\n")
     (emacs-as-harness-test--write (expand-file-name "x.ign" root) "x\n")
     (assert-equal '("result" ".gitignore\nd/null\nnew")
                   (emacs-as-harness-test--list-files root)))))

; IO-152: Arguments and results of the inspection Tools, Each field: length
(deftest emacs-as-harness-list-files-cuts-a-long-list ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (let ((names (mapcar (lambda (number) (format "%03d%s" number (make-string 197 ?a)))
                          (number-sequence 1 500))))
       (dolist (name names)
         (emacs-as-harness-test--write (expand-file-name name root) ""))
       (assert-equal (list "result"
                           (concat (mapconcat #'identity (seq-take names 497) "\n")
                                   "\n(cut here: there is more; ask for less)"))
                     (emacs-as-harness-test--list-files root))))))

; IO-152: Arguments and results of the inspection Tools, Each field: folder and content, and the paragraph on files
(deftest emacs-as-harness-list-files-names-the-files-of-a-folder ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (let ((default-directory root))
       (dolist (folder '("a/b" "docs" "docs-2" "ignored"))
         (make-directory folder t))
       (dolist (file '("a/one" "a/b/two" "docs/in" "docs-2/out" "ignored/x" "top"))
         (emacs-as-harness-test--write (expand-file-name file) "x\n"))
       (emacs-as-harness-test--write (expand-file-name ".gitignore") "ignored/\n")
       (make-symbolic-link "a/b" "link")
       (dolist (case '(("a" "a/b/two\na/one")
                       ("a/b" "a/b/two")
                       ("docs" "docs/in")
                       ("docs/" "docs/in")
                       ("." ".gitignore\na/b/two\na/one\ndocs-2/out\ndocs/in\ntop")
                       ("link" "a/b/two")
                       ("ignored" "")))
         (assert-equal (list "result" (cadr case))
                       (emacs-as-harness-test--list-files root (car case))
                       (car case)))))))

; IO-152: Arguments and results of the inspection Tools, Each field: folder, and the paragraphs on the writer and on files
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
(deftest emacs-as-harness-list-files-refuses-what-is-no-folder-of-the-project ()
  (emacs-as-harness-test--call-with-repository
   (lambda (directory root)
     (emacs-as-harness-test--write (expand-file-name "top" root) "x\n")
     (make-symbolic-link ".." (expand-file-name "link-out" root))
     (let* ((handled (cons (regexp-quote directory)
                           (lambda (&rest _) (error "A file name handler ran"))))
            (file-name-handler-alist (list handled)))
       (dolist (case (list (list "missing" "missing does not exist")
                           (list "top" "top is not a folder")
                           (list ".." ".. is outside the Project")
                           (list root (concat root " is outside the Project"))
                           (list "link-out" "link-out is outside the Project")))
         (assert-equal (list "error" (cadr case))
                       (emacs-as-harness-test--list-files root (car case))
                       (car case)))))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on the writer
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision and Consequences
; Describing the running Emacs from Emacs Lisp, Telling a file of passwords by its path
(deftest emacs-as-harness-read-code-passes-over-files-of-passwords ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (emacs-as-harness-test--call-with-repository
      (lambda (directory root)
        (dolist (file '("d/ordinary" "d/passwords" "d/secrets.org.gpg"))
          (emacs-as-harness-test--write (expand-file-name file root) "made-up\n"))
        (make-symbolic-link (expand-file-name "d/passwords" root)
                            (expand-file-name "named" directory))
        (let ((auth-sources (list (expand-file-name "named" directory))))
          (dolist (folder '(nil "d"))
            (assert-equal '("result" "d/ordinary:1:made-up")
                          (emacs-as-harness-test--read-code root "made-up" folder)
                          (format "the ordinary file alone is searched, in %s" folder)))
          (assert-equal '("result" "d/ordinary\nd/passwords\nd/secrets.org.gpg")
                        (emacs-as-harness-test--list-files root)
                        "all three are listed")))))))

; IO-152: Arguments and results of the inspection Tools, Format and Each field: description
(deftest emacs-as-harness-list-buffers-is-declared ()
  (let ((tool (cdr (assoc "list_buffers" emacs-as-harness--tools))))
    (assert-equal '("List the Emacs Buffers, with the major mode and file of each" nil reads)
                  (mapcar (lambda (key) (plist-get tool key))
                          '(:description :parameters :effect))
                  "list_buffers is declared as the record gives it")))

; BR-94: list_buffers names Emacs buffers and refuses undeclared operations, Rule and Example 1
; IO-152: Arguments and results of the inspection Tools, Each field: content
(deftest emacs-as-harness-list-buffers-names-each-buffer ()
  (emacs-as-harness-test--call-with-project
   (lambda (directory)
     (let ((buffers nil))
       (unwind-protect
           (let* ((file (expand-file-name "notes.org" directory))
                  (auto-mode-alist '(("\\.org\\'" . text-mode))))
             (emacs-as-harness-test--write file "x\n")
             (push (find-file-noselect file) buffers)
             (push (generate-new-buffer "draft") buffers)
             (push (generate-new-buffer " eah-hidden") buffers)
             (push (generate-new-buffer " a.el") buffers)
             ; BR-94: list_buffers names Emacs buffers and refuses undeclared operations, Example 3
             (with-current-buffer (car buffers)
               (setq buffer-file-name (expand-file-name "a.el" directory)))
             (let* ((current (current-buffer))
                    (before (buffer-list))
                    (given (emacs-as-harness-test--request directory "list_buffers" nil)))
               (assert-equal "result" (car given) "list_buffers gives a result")
               (assert-equal (list (concat "notes.org\ttext-mode\t" file)
                                   "draft\tfundamental-mode\t"
                                   (concat " a.el\tfundamental-mode\t" directory "a.el"))
                             (seq-filter (lambda (line)
                                           (string-match-p "\\`\\(notes\\.org\\|draft\\| eah-hidden\\| a\\.el\\)\t" line))
                                         (split-string (cadr given) "\n"))
                             "one line for each Buffer, none for a hidden one")
               ; BR-17: User source state changes only by a change the user approved, Rule
               (assert-equal current (current-buffer) "the current Buffer is as before")
               (assert-equal before (buffer-list) "the Buffers are as before, in their order")))
         (mapc #'kill-buffer buffers))))))

; BR-93: The model is told the names of the open Buffers with each message, Rule and Example 8
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(deftest emacs-as-harness-buffers-named-are-those-emacs-lists ()
  (let ((buffers nil))
    (unwind-protect
        (let ((file (generate-new-buffer " a.el"))
              (passwords (generate-new-buffer "secrets.gpg"))
              (view (generate-new-buffer "*a view*")))
          (push (generate-new-buffer " *temp*") buffers)
          (dolist (buffer (list file passwords))
            (with-current-buffer buffer
              (setq buffer-file-name
                    (expand-file-name (string-trim (buffer-name)) temporary-file-directory)))
            (push buffer buffers))
          (with-current-buffer view
            (setq emacs-as-harness-view-session-id "ses_1"))
          (push view buffers)
          (push (make-indirect-buffer file " indirect") buffers)
          (let* ((listed (with-current-buffer (list-buffers-noselect)
                           (push (current-buffer) buffers)
                           (mapcar (lambda (entry) (buffer-name (car entry)))
                                   tabulated-list-entries)))
                 (named (mapcar #'buffer-name
                                (seq-filter #'emacs-as-harness--listed-buffer-p
                                            (buffer-list)))))
            (assert-equal (sort listed #'string<)
                          (sort (delete "*Buffer List*" named) #'string<)
                          "the Buffers named are those of Emacs's list")))
      (mapc (lambda (buffer)
              (when (buffer-live-p buffer)
                (with-current-buffer buffer
                  (set-buffer-modified-p nil))
                (kill-buffer buffer)))
            buffers))))

; BR-93: The model is told the names of the open Buffers with each message, Rule and Examples 2, 3, and 7
; IO-146: OpenAI-style raw API interaction messages, Each field: buffers
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
(deftest emacs-as-harness-buffers-belong-where-they-are-shown-or-open ()
  (let* ((home (file-truename (file-name-as-directory (make-temp-file "buffers-" t))))
         (project (concat home "project/"))
         (other (concat home "other/"))
         (emacs-as-harness-worktree-root (concat home "worktrees/"))
         (worktree (concat home "worktrees/ses_1/project/"))
         (remote "/ssh:nohost.invalid:/p/")
         (buffers nil))
    (unwind-protect
        (let ((processes (process-list)))
          (mapc (lambda (directory) (make-directory directory t))
                (list project other worktree))
          (make-symbolic-link project (concat home "link"))
          (make-symbolic-link "loop" (concat home "loop"))
          (pcase-dolist
              (`(,name ,directory ,variable ,session-id)
               `(("in the Project" ,project)
                 ("in a folder of it" ,(concat project "sub/"))
                 ("by a link to it" ,(concat home "link/"))
                 ("in the Worktree" ,worktree)
                 ("of another Project" ,other)
                 ("its view" ,other emacs-as-harness-view-session-id "ses_1")
                 ("its review" ,worktree emacs-as-harness--shows-session-id "ses_1")
                 ("another's view" ,other emacs-as-harness-view-session-id "ses_2")
                 ("another's review" ,project emacs-as-harness--shows-session-id "ses_2")
                 ("a link to itself" ,(concat home "loop/"))
                 ("on another machine" ,remote)))
            (with-current-buffer (generate-new-buffer name)
              (push (current-buffer) buffers)
              (setq default-directory directory)
              (when variable
                (set variable session-id))))
          (assert-equal
           '(("in the Project" . here) ("in a folder of it" . here) ("by a link to it" . here)
             ("in the Worktree" . copy) ("of another Project" . elsewhere)
             ("its view" . shows) ("its review" . shows) ("another's view" . elsewhere)
             ("another's review" . here) ("a link to itself" . elsewhere)
             ("on another machine" . elsewhere))
           (mapcar (lambda (buffer)
                     (cons (buffer-name buffer)
                           (emacs-as-harness--buffer-place
                            buffer "ses_1" (emacs-as-harness--top-names project)
                            (emacs-as-harness--top-names worktree))))
                   (reverse buffers))
           "each belongs to the first place that holds")
          (assert-equal '(here elsewhere)
                        (mapcar (lambda (root)
                                  (emacs-as-harness--buffer-place
                                   (car buffers) "ses_1"
                                   (emacs-as-harness--top-names root) nil))
                                (list remote project))
                        "a Project on another machine is told by the names alone")
          (assert-equal processes (process-list) "that machine is asked nothing"))
      (mapc #'kill-buffer buffers)
      (delete-directory home t))))

; BR-93: The model is told the names of the open Buffers with each message, Rule and Example 6
; IO-146: OpenAI-style raw API interaction messages, Format, Each field: buffers, and the last two Examples
(deftest emacs-as-harness-buffers-line-names-them-by-place ()
  (let ((many (lambda (count place unsaved name)
                (mapcar (lambda (number) (list place unsaved (format name number)))
                        (number-sequence 1 count))))
        (quoted (lambda (count name)
                  (mapconcat (lambda (number) (format name number))
                             (number-sequence 1 count) ", "))))
    ; IO-146: OpenAI-style raw API interaction messages, the Example "with the Project's Buffers"
    (assert-equal
     "[Told by Emacs. Buffers open in this Project: \"a.el\" (unsaved), \"notes.org\", \"*compilation*\".]"
     (emacs-as-harness--buffers-words
      '((here nil "notes.org") (here t "a.el") (here nil "*compilation*"))))
    ; IO-146: OpenAI-style raw API interaction messages, the Example "with a Worktree and an Artifact"
    (assert-equal
     "[Told by Emacs. Buffers open in this Project: \"a.el\". Open in the copy of it you work in: \"a.el<ses_123>\" (unsaved). Open elsewhere: \"init.el\" (unsaved), \"secrets.gpg\", \"*unsent mail to ann@example.com*\". Showing this Conversation: \"Artifact: Lines in each file (ses_123)\".]"
     (emacs-as-harness--buffers-words
      '((elsewhere nil "secrets.gpg") (here nil "a.el") (shows nil "Artifact: Lines in each file (ses_123)")
        (elsewhere t "init.el") (copy t "a.el<ses_123>")
        (elsewhere nil "*unsent mail to ann@example.com*"))))
    ; IO-146: OpenAI-style raw API interaction messages, Each field: buffers, "A name is a JSON string"
    (assert-equal
     (concat "[Told by Emacs. Buffers open in this Project: \"a\\n\\\"b\\\" (unsaved)]\", \""
             (make-string 200 ?x) "\", \"" (make-string 200 ?y) "…\".]")
     (emacs-as-harness--buffers-words
      (list (list 'here nil "a\n\"b\" (unsaved)]")
            (list 'here nil (make-string 200 ?x))
            (list 'here nil (make-string 201 ?y)))))
    ; BR-93: The model is told the names of the open Buffers with each message, Example 6
    (assert-equal
     (concat "[Told by Emacs. Buffers open in this Project: "
             (funcall quoted 2 "\"u%d\" (unsaved)") ", " (funcall quoted 48 "\"b%d\"")
             ", and 30 more.]")
     (emacs-as-harness--buffers-words
      (append (funcall many 78 'here nil "b%d") (funcall many 2 'here t "u%d"))))
    ; IO-146: OpenAI-style raw API interaction messages, Each field: buffers, "their number stands there"
    (assert-equal
     (concat "[Told by Emacs. Buffers open in this Project: "
             (funcall quoted 50 "\"u%d\" (unsaved)")
             ", and 1 more. Open elsewhere: 2, not named.]")
     (emacs-as-harness--buffers-words
      (append (funcall many 2 'elsewhere t "e%d") (funcall many 51 'here t "u%d"))))
    (assert-equal nil (emacs-as-harness--buffers-words nil) "no line where there is no Buffer")))

; BR-93: The model is told the names of the open Buffers with each message, Rule and Examples 2 and 7
; IO-146: OpenAI-style raw API interaction messages, Each field: buffers
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
(deftest emacs-as-harness-buffers-line-tells-of-the-open-buffers ()
  (let* ((home (file-truename (file-name-as-directory (make-temp-file "buffers-line-" t))))
         (project (concat home "project/"))
         (emacs-as-harness-worktree-root (concat home "worktrees/"))
         (worktree (concat home "worktrees/ses_1/project/"))
         (truename (symbol-function 'file-truename))
         (tops (mapcar #'directory-file-name (list project worktree)))
         (resolved nil)
         (buffers nil))
    (unwind-protect
        (let ((file (generate-new-buffer "a.el")))
          (make-directory (concat project "sub") t)
          (make-directory (concat worktree ".git") t)
          (make-directory (concat worktree "sub"))
          (push file buffers)
          (push (make-indirect-buffer file "indirect") buffers)
          (dolist (name (list "*scratch* of the test"
                              (concat "raw " (string (unibyte-char-to-multibyte #xff)))
                              "in the copy"))
            (push (generate-new-buffer name) buffers))
          (dolist (buffer buffers)
            (with-current-buffer buffer
              (setq default-directory (concat project "sub/"))))
          (with-current-buffer (car buffers)
            (setq default-directory (concat worktree "sub/")))
          (with-current-buffer file
            (setq buffer-file-name (concat project "a.el"))
            (insert "x"))
          (with-current-buffer "*scratch* of the test"
            (insert "x"))
          (cl-letf (((symbol-function 'emacs-as-harness--listed-buffer-p)
                     (lambda (buffer) (memq buffer buffers)))
                    ((symbol-function 'file-truename)
                     (lambda (name &rest more)
                       (when (and (not more)
                                  (member (directory-file-name name) tops))
                         (push (directory-file-name name) resolved))
                       (apply truename name more))))
            ; IO-146: OpenAI-style raw API interaction messages, Each field: buffers, "A name is a JSON string"
            (assert-equal
             "[Told by Emacs. Buffers open in this Project: \"a.el\" (unsaved), \"indirect\" (unsaved), \"*scratch* of the test\", \"raw \ufffd\". Open in the copy of it you work in: \"in the copy\".]"
             (emacs-as-harness--buffers-line "ses_1" project)
             "each Buffer is told of where it is, as it is"))
          ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
          (assert-equal (sort (copy-sequence tops) #'string<)
                        (sort resolved #'string<)
                        "the Project's root and the Worktree are resolved once"))
      (dolist (buffer buffers)
        (when (buffer-live-p buffer)
          (with-current-buffer buffer
            (set-buffer-modified-p nil))
          (kill-buffer buffer)))
      (delete-directory home t))))

; IO-152: Arguments and results of the inspection Tools, Each field: length
(deftest emacs-as-harness-list-buffers-cuts-a-long-list ()
  (let ((buffers nil))
    (unwind-protect
        (progn
          (dotimes (number 101)
            (push (generate-new-buffer (format "%03d%s" number (make-string 997 ?a)))
                  buffers))
          (let* ((text (cadr (emacs-as-harness-test--request
                              temporary-file-directory "list_buffers" nil)))
                 (cut (string-search "\n(cut here: there is more; ask for less)" text))
                 (lines (split-string (substring text 0 cut) "\n")))
            (assert-equal t (and cut (string-suffix-p "ask for less)" text) t)
                          "a long list ends with the line that says it is cut")
            (assert-equal t (< (- 100000 1100) cut 100001)
                          "as many lines as fit are kept")
            (assert-equal t (string-suffix-p "a\tfundamental-mode\t" (car (last lines)))
                          "the last line kept is whole")))
      (mapc #'kill-buffer buffers))))

; BR-94: list_buffers names Emacs buffers and refuses undeclared operations, Example 2
; BR-4: Undeclared operations are refused, Rule
(deftest emacs-as-harness-list-buffers-refuses-to-edit-a-file ()
  (doubles-with-clock
    (let ((emacs-as-harness-enabled-tools '("list_buffers"))
          (given nil))
      (emacs-as-harness--carry-out
       (list :session-id "ses_123" :root temporary-file-directory) "edit_file" "{}"
       (lambda (message) (setq given message)))
      (emacs-as-harness-test--wait (lambda () given) "the refusal")
      (assert-equal '("refusal" "edit_file" "operation not declared") (mapcar #'cdr given)
                    "an operation list_buffers does not declare is refused"))))

; IO-152: Arguments and results of the inspection Tools, Format, and Each field: description and parameter descriptions
(deftest emacs-as-harness-read-buffer-is-declared ()
  (let ((tool (cdr (assoc "read_buffer" emacs-as-harness--tools))))
    (assert-equal '("Read an Emacs Buffer, or some of its lines"
                    (("target" :type string :description "Name of the Buffer")
                     ("lines" :type string
                      :description "Lines to read, as in 10-20; all of them where left out"
                      :optional t))
                    reads)
                  (mapcar (lambda (key) (plist-get tool key))
                          '(:description :parameters :effect))
                  "read_buffer is declared as the record gives it")))

(defun emacs-as-harness-test--call-with-home (function)
  "Call FUNCTION with a HOME and auth-sources of the test's own.
Git has a made-up name for the user there."
  (let* ((home (file-truename (file-name-as-directory (make-temp-file "home-" t))))
         (process-environment (append (list (concat "HOME=" home)
                                            "GIT_AUTHOR_NAME=U" "GIT_AUTHOR_EMAIL=u@u.invalid"
                                            "GIT_COMMITTER_NAME=U" "GIT_COMMITTER_EMAIL=u@u.invalid")
                                      process-environment))
         (abbreviated-home-dir nil)
         (user-emacs-directory (concat home ".emacs.d/"))
         (emacs-as-harness--kept-directory "~/.emacs.d/emacs-as-harness/")
         (emacs-as-harness--line-run nil)
         (auth-sources '("~/.authinfo")))
    (unwind-protect
        (funcall function home)
      (delete-directory home t))))

(defun emacs-as-harness-test--read-buffer (buffer &optional lines)
  "The type and the text of what read_buffer gives."
  (emacs-as-harness-test--request
   temporary-file-directory "read_buffer"
   `((target . ,(buffer-name buffer)) ,@(and lines `((lines . ,lines))))))

; BR-89: read_buffer reads Emacs buffers and refuses undeclared operations, Rule and Example 1
; IO-152: Arguments and results of the inspection Tools, Each field: target, lines, and content, and the paragraph on the writer
(deftest emacs-as-harness-read-buffer-gives-the-lines-asked-for ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((buffer (generate-new-buffer "draft"))
           (empty (generate-new-buffer "empty")))
       (unwind-protect
           (with-current-buffer buffer
             (insert "one\n" (propertize "two" 'face 'bold) "\n\nfour")
             (overlay-put (make-overlay 5 9) 'invisible t)
             (put-text-property 10 14 'invisible t)
             (narrow-to-region 5 8)
             (goto-char 6)
             (set-buffer-modified-p nil)
             (dolist (case '((nil "result" "one\ntwo\n\nfour")
                             ("1-1" "result" "one\n")
                             ("2-3" "result" "two\n\n")
                             ("4-4" "result" "four")
                             ("2-99999999999999999999" "result" "two\n\nfour")
                             ("5-6" "error" "draft has 4 lines")
                             ("99999999999999999999-99999999999999999999" "error"
                              "draft has 4 lines")))
               (let ((given (with-temp-buffer
                              (emacs-as-harness-test--read-buffer buffer (car case)))))
                 (assert-equal (cdr case) given (format "%S" case))
                 (assert-equal nil (text-properties-at 0 (cadr given)) "text alone is given")))
             (dolist (lines '("" "2" "3-2" "0-2" "-2" "2-" "1-2\n" "1 - 2" "1-2,4-5"))
               (assert-equal (list "error" (concat "lines are written first-last, counted from 1, as in 10-20: "
                                                   lines))
                             (emacs-as-harness-test--read-buffer buffer lines)
                             "lines not written first-last give an error"))
             (assert-equal '("result" "") (emacs-as-harness-test--read-buffer empty)
                           "an empty Buffer gives no text")
             (assert-equal '("error" "empty has 0 lines")
                           (emacs-as-harness-test--read-buffer empty "1-1")
                           "an empty Buffer has no line")
             ; BR-17: User source state changes only by a change the user approved, Rule
             (assert-equal (list 6 5 8 nil) (list (point) (point-min) (point-max) (buffer-modified-p))
                           "point, narrowing, and the modified flag are as before")
             (widen)
             (assert-equal "one\ntwo\n\nfour" (buffer-substring-no-properties (point-min) (point-max))
                           "the text is as before"))
         (kill-buffer buffer)
         (kill-buffer empty))))))

; IO-152: Arguments and results of the inspection Tools, Each field: lines and length
(deftest emacs-as-harness-read-buffer-bounds-what-it-gives ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((buffer (generate-new-buffer "long"))
           (line (concat (make-string 24 ?😀) "\n")))
       (unwind-protect
           (with-current-buffer buffer
             (dotimes (_ 4000)
               (insert line))
             (assert-equal (list "result" (buffer-string))
                           (emacs-as-harness-test--read-buffer buffer)
                           "100,000 characters are given")
             (goto-char (point-max))
             (insert "a")
             (assert-equal '("error" "long is too long: the lines asked for hold 100001 characters, and it has 4001 lines; ask for fewer lines")
                           (emacs-as-harness-test--read-buffer buffer)
                           "one character more gives an error"))
         (set-buffer-modified-p nil)
         (kill-buffer buffer))))))

; BR-89: read_buffer reads Emacs buffers and refuses undeclared operations, Rule and Examples 3 and 4
; IO-152: Arguments and results of the inspection Tools, Each field: content
; Describing the running Emacs from Emacs Lisp, What auth-sources names
; Describing the running Emacs from Emacs Lisp, Which file a Buffer visits
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; Describing the running Emacs from Emacs Lisp, Telling a file of passwords by its path
; Describing the running Emacs from Emacs Lisp, A Buffer keeps its truename when the link it visits is led elsewhere
(deftest emacs-as-harness-read-buffer-gives-nothing-of-a-file-of-passwords ()
  (emacs-as-harness-test--call-with-home
   (lambda (home)
     (let ((auth-sources '("~/.authinfo" (:source "~/listed" :host "h") "bare" default
                           "secrets:Login" (:source "secrets:Login") (:source (:secrets "Login"))
                           macos-keychain-internet "/ssh:nowhere.invalid:~/remote"))
           (buffers nil))
       (cl-labels
           ((visit (name)
              (let ((enable-local-variables nil)
                    (file (expand-file-name name home)))
                (unless (file-exists-p file)
                  (emacs-as-harness-test--write file "secret\n"))
                (car (push (find-file-noselect file) buffers))))
            (indirect (base)
              (car (push (make-indirect-buffer base (generate-new-buffer-name "indirect")) buffers)))
            (refused (buffer case)
              (dolist (lines '(nil "5-6"))
                (assert-equal (list "error" (format "%s may hold passwords, and is not read"
                                                    (buffer-name buffer)))
                              (emacs-as-harness-test--read-buffer buffer lines)
                              (format "%s gives none of its text" case))))
            (close ()
              (dolist (buffer (prog1 buffers (setq buffers nil)))
                (when (buffer-live-p buffer)
                  (with-current-buffer buffer (set-buffer-modified-p nil))
                  (kill-buffer buffer)))))
         (unwind-protect
             (progn
               (make-symbolic-link ".authinfo" (expand-file-name "link" home))
               (dolist (name '(".authinfo" "listed" "bare"))
                 (refused (visit name) name)
                 (close))
               (emacs-as-harness-test--write (expand-file-name ".authinfo" home) "secret\n")
               (refused (visit "link") "a link to a file of passwords")
               (close)
               (make-symbolic-link "n.org.gpg" (expand-file-name "notes" home))
               (refused (visit "notes") "a link to a file named .gpg, not encrypted")
               (close)
               (emacs-as-harness-test--write (expand-file-name "plain" home) "secret\n")
               (make-symbolic-link "plain" (expand-file-name "n.gpg" home))
               (let ((file-name-handler-alist nil))
                 (refused (visit "n.gpg")
                          "a link named .gpg to a file that is not encrypted"))
               (close)
               (let ((visited (visit "link")))
                 (emacs-as-harness-test--write (expand-file-name "plain" home) "text\n")
                 (make-symbolic-link "plain" (expand-file-name "link" home) t)
                 (refused visited "a link to a file of passwords, led elsewhere since"))
               (close)
               (let ((password (visit ".authinfo"))
                     (encrypted (visit "notes.txt")))
                 (with-current-buffer encrypted
                   (set-visited-file-name (expand-file-name "notes.org.gpg" home) t))
                 (refused encrypted "a file named .gpg")
                 (dolist (base (list password encrypted))
                   (let ((first (indirect base)))
                     (refused first "an indirect Buffer")
                     (refused (indirect first) "an indirect Buffer of an indirect one"))))
               (assert-equal '("result" "secret\n")
                             (emacs-as-harness-test--read-buffer (visit "other"))
                             "a Buffer that visits another file is read")
               (close)
               (let* ((link (expand-file-name "home-link" home))
                      (process-environment (cons (concat "HOME=" link "/") process-environment))
                      (abbreviated-home-dir nil)
                      (directory-abbrev-alist
                       (list (cons (concat "\\`" (regexp-quote (directory-file-name home))) link))))
                 (make-symbolic-link home link)
                 (refused (visit ".authinfo") "a file of passwords, in a HOME reached through a link")))
           (close)))))))

; BR-89: read_buffer reads Emacs buffers and refuses undeclared operations, Rule and Example 5
; IO-152: Arguments and results of the inspection Tools, Each field: content
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Describing the running Emacs from Emacs Lisp, Which Buffers are minibuffers
(deftest emacs-as-harness-read-buffer-gives-nothing-of-a-minibuffer ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((buffer (generate-new-buffer "draft"))
           (seen nil))
       (cl-labels
           ((refused (minibuffer case)
              (dolist (lines '(nil "5-6"))
                (assert-equal (list "error" (format "%s may hold passwords, and is not read"
                                                    (buffer-name minibuffer)))
                              (emacs-as-harness-test--read-buffer minibuffer lines)
                              (format "%s gives none of its text" case))))
            (look (minibuffer)
              (run-at-time
               0 nil (lambda ()
                       (setq seen (list (emacs-as-harness-test--read-buffer minibuffer)
                                        (emacs-as-harness-test--read-buffer minibuffer "5-6")
                                        (emacs-as-harness-test--read-buffer buffer)
                                        minibuffer))))
              (emacs-as-harness-test--wait (lambda () seen) "what the timer reads")))
         (unwind-protect
             (progn
               (with-current-buffer buffer
                 (insert "text\n"))
               (let ((minibuffer-setup-hook
                      (list (lambda ()
                              (add-hook 'post-command-hook
                                        (lambda ()
                                          (when (and (not seen)
                                                     (equal (minibuffer-contents) "made-up"))
                                            (look (current-buffer))))
                                        nil t)))))
                 (assert-equal "made-up"
                               (ert-simulate-keys "made-up\r" (read-passwd "Passphrase: "))
                               "the question gets what was typed"))
               (let ((refusal (list "error" (format "%s may hold passwords, and is not read"
                                                    (and seen (buffer-name (nth 3 seen)))))))
                 (assert-equal (list refusal refusal '("result" "text\n")) (seq-take seen 3)
                               "a minibuffer with a question open gives none of its text, and an ordinary Buffer is read"))
               (refused (get-buffer " *Minibuf-0*") "a minibuffer not in use")
               (assert-equal '("result" "text\n") (emacs-as-harness-test--read-buffer buffer)
                             "an ordinary Buffer is read as before"))
           (kill-buffer buffer)))))))

; BR-99: A provider's key goes to that provider alone, Rule
; BR-89: read_buffer reads Emacs buffers and refuses undeclared operations, Rule
; BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule
; IO-152: Arguments and results of the inspection Tools, Each field: buffer and content
; Describing the running Emacs from Emacs Lisp, What a network process received stays in a work Buffer
(deftest emacs-as-harness-no-tool-reads-what-emacs-decoded-last ()
  (let ((server nil) (client nil) (got nil))
    (unwind-protect
        (progn
          (setq server (make-network-process
                        :name "eah-repeats" :server t :host 'local :service t :coding 'binary :noquery t
                        :filter (lambda (process _) (process-send-string process "sk-made-up")))
                client (make-network-process
                        :name "eah-asks" :host 'local :service (process-contact server :service)
                        :coding 'binary :noquery t
                        :filter (lambda (_ text) (setq got text))))
          (process-send-string client "ask")
          (while (not got)
            (accept-process-output client 1))
          (let ((work (get-buffer " *code-conversion-work*")))
            (assert-equal "sk-made-up" (and work (with-current-buffer work (buffer-string)))
                          "Emacs keeps what was received")
            (dolist (buffer (list work (get-buffer-create " *code-conversion-work*<2>")
                                  (make-indirect-buffer work "eah-indirect")))
              (let ((refusal (list "error" (format "%s may hold passwords, and is not read"
                                                   (buffer-name buffer)))))
                (assert-equal (list refusal refusal refusal)
                              (list (emacs-as-harness-test--read-buffer buffer)
                                    (emacs-as-harness-test--describe-symbol "buffer-undo-list" buffer)
                                    (emacs-as-harness-test--describe-key "C-f" buffer))
                              (buffer-name buffer))))))
      (dolist (process (list client server))
        (when process (delete-process process)))
      (dolist (name '("eah-indirect" " *code-conversion-work*<2>"))
        (when (get-buffer name)
          (kill-buffer name))))))

; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
(deftest emacs-as-harness-read-buffer-opens-no-connection ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (require 'tramp)
     (let ((buffer (generate-new-buffer "far")))
       (unwind-protect
           (cl-letf (((symbol-function 'tramp-maybe-open-connection)
                      (lambda (&rest _) (error "a connection would be opened"))))
             (with-current-buffer buffer
               (insert "text\n")
               (setq buffer-file-name "/ssh:nowhere.invalid:/home/u/notes"
                     buffer-file-truename "/ssh:nowhere.invalid:~/notes"))
             (assert-equal '("result" "text\n") (emacs-as-harness-test--read-buffer buffer)
                           "a Buffer of another machine is read without a connection"))
         (with-current-buffer buffer
           (setq buffer-file-name nil)
           (set-buffer-modified-p nil))
         (kill-buffer buffer))))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on the writer
(deftest emacs-as-harness-read-buffer-refuses-a-buffer-that-does-not-exist ()
  (assert-equal '("error" "no-such-buffer does not exist")
                (emacs-as-harness-test--request
                 temporary-file-directory "read_buffer" '((target . "no-such-buffer")))
                "a Buffer that does not exist gives an error that names it"))

; BR-89: read_buffer reads Emacs buffers and refuses undeclared operations, Example 2
; BR-4: Undeclared operations are refused, Rule
(deftest emacs-as-harness-read-buffer-refuses-to-edit-a-file ()
  (doubles-with-clock
    (let ((emacs-as-harness-enabled-tools '("read_buffer"))
          (given nil))
      (emacs-as-harness--carry-out
       (list :session-id "ses_123" :root temporary-file-directory) "edit_file" "{}"
       (lambda (message) (setq given message)))
      (emacs-as-harness-test--wait (lambda () given) "the refusal")
      (assert-equal '("refusal" "edit_file" "operation not declared") (mapcar #'cdr given)
                    "an operation read_buffer does not declare is refused"))))

; IO-152: Arguments and results of the inspection Tools, Format, and Each field: description and parameter descriptions
(deftest emacs-as-harness-describe-key-is-declared ()
  (let ((tool (cdr (assoc "describe_key" emacs-as-harness--tools))))
    (assert-equal '("Describe what a key sequence runs in Emacs"
                    (("target" :type string :description "Key sequence, as in C-x C-f")
                     ("buffer" :type string
                      :description "Name of the Buffer to look in; no particular Buffer where left out"
                      :optional t))
                    reads)
                  (mapcar (lambda (key) (plist-get tool key))
                          '(:description :parameters :effect))
                  "describe_key is declared as the record gives it")))

(defun emacs-as-harness-test--describe-key (target &optional buffer)
  "The type and the text of what describe_key gives."
  (emacs-as-harness-test--request
   temporary-file-directory "describe_key"
   `((target . ,target) ,@(and buffer `((buffer . ,(buffer-name buffer)))))))

(defvar emacs-as-harness-test--evaluated nil
  "Set where a test's form is evaluated.")

; BR-14: describe_key describes key bindings and refuses undeclared operations, Rule and Example 1
; IO-152: Arguments and results of the inspection Tools, Each field: target, buffer, and content
(deftest emacs-as-harness-describe-key-describes-the-command-of-a-buffer ()
  (let ((buffer (generate-new-buffer "code")))
    (setq emacs-as-harness-test--evaluated nil)
    (unwind-protect
        (with-current-buffer buffer
          (emacs-lisp-mode)
          (insert "(setq emacs-as-harness-test--evaluated t)")
          (let ((given (emacs-as-harness-test--describe-key "C-M-x" buffer)))
            (assert-equal "result" (car given) "describe_key gives a result")
            (assert-equal "eval-defun" (car (split-string (cadr given) "\n"))
                          "the first line names the command")
            (assert-equal t (and (string-search
                                  (car (split-string (documentation 'eval-defun) "\n"))
                                  (cadr given))
                                 t)
                          "the command's documentation follows"))
          (assert-equal nil emacs-as-harness-test--evaluated "eval-defun was not called")
          (assert-equal '("result" "") (emacs-as-harness-test--describe-key "C-M-x")
                        "without the Buffer, the global map is looked in, not the current Buffer"))
      (kill-buffer buffer))))

(defun emacs-as-harness-test--call-with-keys (map bindings function)
  "Call FUNCTION with BINDINGS, keys and what they run, bound in MAP."
  (let ((before (mapcar (lambda (binding) (lookup-key map (kbd (car binding)))) bindings)))
    (unwind-protect
        (progn
          (dolist (binding bindings)
            (define-key map (kbd (car binding)) (cdr binding)))
          (funcall function))
      (cl-mapc (lambda (binding old)
                 (define-key map (kbd (car binding)) (unless (numberp old) old)
                   (or (null old) (numberp old))))
               bindings before))))

(defun emacs-as-harness-test--emacs-state ()
  "The Buffers, the windows, and what *Messages* holds."
  (list (buffer-list)
        (mapcar (lambda (window) (cons window (window-buffer window))) (window-list))
        (with-current-buffer (messages-buffer) (buffer-string))))

; BR-17: User source state changes only by a change the user approved, Rule
; UL-11: User source state, definition
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; Describing the running Emacs from Emacs Lisp, Finding a definition's file can visit loaddefs.el
(deftest emacs-as-harness-describe-key-leaves-emacs-as-it-was ()
  (let* ((found nil)
         (hook (lambda () (setq found t))))
    (unwind-protect
        (emacs-as-harness-test--call-with-keys
         global-map '(("<f19>" . pop-tag-mark) ("<f20>" . tetris))
         (lambda ()
           (add-hook 'find-file-hook hook)
           (dolist (case '(("<f19>" "pop-tag-mark") ("<f20>" "tetris")))
             (let* ((before (emacs-as-harness-test--emacs-state))
                    (given (let ((noninteractive nil))
                             (emacs-as-harness-test--describe-key (car case)))))
               (assert-equal (cadr case) (car (split-string (cadr given) "\n")) (car case))
               (assert-equal nil found "no function in find-file-hook is called")
               (assert-equal before (emacs-as-harness-test--emacs-state)
                             "the Buffers, windows, and messages are as before")
               (assert-equal nil (get-buffer "*Help*") "there is no *Help*")))
           (assert-equal nil (featurep 'tetris) "tetris is not loaded")
           (let ((fail (lambda (&rest _) (error "Describing failed"))))
             (unwind-protect
                 (progn
                   (advice-add 'describe-function-1 :after fail)
                   (let ((before (emacs-as-harness-test--emacs-state)))
                     (assert-equal '("error" "Describing failed")
                                   (emacs-as-harness-test--describe-key "<f19>"))
                     (assert-equal before (emacs-as-harness-test--emacs-state)
                                   "a description that fails leaves no Buffer")))
               (advice-remove 'describe-function-1 fail)))))
      (remove-hook 'find-file-hook hook))))

; IO-152: Arguments and results of the inspection Tools, Each field: content
; BR-14: describe_key describes key bindings and refuses undeclared operations, Rule
(deftest emacs-as-harness-describe-key-describes-what-other-keys-give ()
  (let ((buffer (generate-new-buffer "keys"))
        (map (make-sparse-keymap))
        (first-line (lambda (given) (car (split-string (cadr given) "\n")))))
    (unwind-protect
        (with-current-buffer buffer
          (use-local-map map)
          (define-key map (kbd "<f13>") (lambda () "Do the thing without a name." (interactive)))
          (define-key map (kbd "<f14>") "abc")
          (define-key map (kbd "<f15>") 'emacs-as-harness-test--undefined)
          (let ((given (cadr (emacs-as-harness-test--describe-key "<f13>" buffer))))
            (assert-equal "unnamed function" (car (split-string given "\n"))
                          "a function without a name")
            (assert-equal t (and (string-search "Do the thing without a name." given) t)
                          "its documentation follows"))
          (assert-equal '("result" "unnamed function\nKeyboard macro.")
                        (emacs-as-harness-test--describe-key "<f14>" buffer)
                        "a keyboard macro, without the keys it types")
          (assert-equal '("result" "emacs-as-harness-test--undefined")
                        (emacs-as-harness-test--describe-key "<f15>" buffer)
                        "a command that is not defined gives its name alone")
          (dolist (key '("C-x" "<f16>" "C-x C-f a"))
            (assert-equal '("result" "") (emacs-as-harness-test--describe-key key buffer) key)
            (assert-equal '("result" "") (emacs-as-harness-test--describe-key key) key))
          (assert-equal "indent-for-tab-command"
                        (funcall first-line (emacs-as-harness-test--describe-key "<tab>" buffer))
                        "<tab> runs what TAB runs")
          (assert-equal "indent-for-tab-command"
                        (funcall first-line (emacs-as-harness-test--describe-key "<tab>"))
                        "<tab> runs what TAB runs, globally")
          (define-key map (kbd "<tab>") 'ignore)
          (assert-equal "ignore"
                        (funcall first-line (emacs-as-harness-test--describe-key "<tab>" buffer))
                        "a binding of <tab>'s own comes first")
          (emacs-as-harness-test--call-with-keys
           global-map '(("<f17>" . emacs-as-harness-test--remapped)
                        ("<remap> <emacs-as-harness-test--remapped>" . ignore))
           (lambda ()
             (assert-equal "ignore"
                           (funcall first-line (emacs-as-harness-test--describe-key "<f17>" buffer))
                           "a remapped command, in a Buffer")
             (assert-equal "ignore"
                           (funcall first-line (emacs-as-harness-test--describe-key "<f17>"))
                           "a remapped command, globally"))))
      (kill-buffer buffer))))

; IO-152: Arguments and results of the inspection Tools, Each field: target, and the paragraph on the writer
; UC-110: Get the model's answer in a Conversation, Extension 3a
(deftest emacs-as-harness-describe-key-refuses-what-it-cannot-look-up ()
  (assert-equal '("error" "no-such-buffer does not exist")
                (emacs-as-harness-test--request
                 temporary-file-directory "describe_key"
                 '((target . "C-x C-f") (buffer . "no-such-buffer")))
                "a Buffer that does not exist")
  (assert-equal (list "error" (condition-case failure
                                  (kbd "C-xx C-")
                                (error (error-message-string failure))))
                (emacs-as-harness-test--describe-key "C-xx C-")
                "a key sequence kbd cannot read gives Emacs's own error"))

; IO-152: Arguments and results of the inspection Tools, Each field: length
(deftest emacs-as-harness-describe-key-cuts-long-documentation ()
  (let ((buffer (generate-new-buffer "long"))
        (map (make-sparse-keymap))
        (function (lambda () (interactive))))
    (fset 'emacs-as-harness-test--long function)
    (put 'emacs-as-harness-test--long 'function-documentation
         (mapconcat #'identity (make-list 200 (make-string 999 ?a)) "\n"))
    (unwind-protect
        (with-current-buffer buffer
          (use-local-map map)
          (define-key map (kbd "<f13>") 'emacs-as-harness-test--long)
          (let* ((text (cadr (emacs-as-harness-test--describe-key "<f13>" buffer)))
                 (cut (string-search "\n(cut here: there is more; ask for less)" text)))
            (assert-equal t (and cut (string-suffix-p "ask for less)" text) t)
                          "long documentation ends with the line that says it is cut")
            (assert-equal t (< (- 100000 1100) cut 100001)
                          "as many lines as fit are kept")))
      (fmakunbound 'emacs-as-harness-test--long)
      (put 'emacs-as-harness-test--long 'function-documentation nil)
      (kill-buffer buffer))))

; BR-14: describe_key describes key bindings and refuses undeclared operations, Example 2
; BR-4: Undeclared operations are refused, Rule
(deftest emacs-as-harness-describe-key-refuses-to-edit-a-file ()
  (doubles-with-clock
    (let ((emacs-as-harness-enabled-tools '("describe_key"))
          (given nil))
      (emacs-as-harness--carry-out
       (list :session-id "ses_123" :root temporary-file-directory) "edit_file" "{}"
       (lambda (message) (setq given message)))
      (emacs-as-harness-test--wait (lambda () given) "the refusal")
      (assert-equal '("refusal" "edit_file" "operation not declared") (mapcar #'cdr given)
                    "an operation describe_key does not declare is refused"))))

; IO-152: Arguments and results of the inspection Tools, Format, and Each field: description and parameter descriptions
(deftest emacs-as-harness-describe-symbol-is-declared ()
  (let ((tool (cdr (assoc "describe_symbol" emacs-as-harness--tools))))
    (assert-equal '("Describe an Emacs command, function or variable, with the variable's value"
                    (("target" :type string :description "Name of the command, function or variable")
                     ("buffer" :type string
                      :description "Name of the Buffer to look in; no particular Buffer where left out"
                      :optional t))
                    reads)
                  (mapcar (lambda (key) (plist-get tool key))
                          '(:description :parameters :effect))
                  "describe_symbol is declared as the record gives it")))

(defun emacs-as-harness-test--describe-symbol (target &optional buffer)
  "The type and the text of what describe_symbol gives."
  (emacs-as-harness-test--request
   temporary-file-directory "describe_symbol"
   `((target . ,target) ,@(and buffer `((buffer . ,(buffer-name buffer)))))))
; BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule and Examples 5, 7, and 8
; IO-152: Arguments and results of the inspection Tools, Each field: content
; Describing the running Emacs from Emacs Lisp, Which letters are one letter in either case is the case table's
(deftest emacs-as-harness-describe-symbol-keeps-back-a-value-its-name-calls-a-secret ()
  (let* ((names '("eahsv-password" "password-eahsv" "eahsv-PASSWD-one" "eahsv-passphrase"
                  "Secret-eahsv" "eahsv-mytokens" "eahsv-api-key" "eahsv-API_KEY"
                  "eahsv-APIKEY-one" "CREDENTIAL-eahsv" "eahsv-AUTHINFO"
                  "eahsv-login" "eahsv-login-again" "eahsv-old-password" "eahsv-token-unset"
                  "my-mail-login"))
         (aliases '(("eahsv-login" . "eahsv-password")
                    ("eahsv-login-again" . "eahsv-login")
                    ("eahsv-old-password" . "eahsv-plain")))
         (unset "eahsv-token-unset")
         (buffer (generate-new-buffer "eahsv"))
         (turkish (copy-case-table (standard-case-table))))
    (set-case-syntax-pair ?İ ?i turkish)
    (set-case-syntax-pair ?I ?ı turkish)
    (unwind-protect
        (progn
          (dolist (name (cons "eahsv-plain" names))
            (let ((symbol (intern name))
                  (target (cdr (assoc name aliases))))
              (if target
                  (defvaralias symbol (intern target))
                (unless (equal name unset)
                  (set symbol "made-up-default")
                  (with-current-buffer buffer
                    (set (make-local-variable symbol) "made-up-own"))))
              (put symbol 'variable-documentation "Kept.")))
          (with-temp-buffer
            (setq-local case-fold-search nil)
            (set-case-table turkish)
            (dolist (name names)
              (dolist (asked (list nil buffer))
                (assert-equal
                 (list "result"
                       (concat name "\n\nKept.\n"
                               (if (equal name "my-mail-login")
                                   (format "Value: \"made-up-%s\"" (if asked "own" "default"))
                                 "(its value may be a secret, and is not given)")))
                 (emacs-as-harness-test--describe-symbol name asked)
                 (format "%s, %s" name (if asked "in a Buffer" "by default")))))))
      (kill-buffer buffer)
      (emacs-as-harness-test--forget (mapcar #'intern (cons "eahsv-plain" names))))))

; BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule
; IO-152: Arguments and results of the inspection Tools, Each field: content
(deftest emacs-as-harness-describe-symbol-evaluates-no-documentation-of-a-variable ()
  (let ((names (mapcar #'intern '("eahsv-secret-told" "eahsv-secret-raised"
                                  "eahsv-told-alias" "eahsv-secret-named" "eahsv-unset-form"))))
    (pcase-let ((`(,told ,raised ,alias ,named ,unset) names))
      (unwind-protect
          (progn
            (set told "made-up-told")
            (put told 'variable-documentation `(concat "It is " ,told))
            (set raised "made-up-raised")
            (put raised 'variable-documentation `(error "It is %s" ,raised))
            (defvaralias alias told)
            (set named "made-up-named")
            (put named 'variable-documentation named)
            (put unset 'variable-documentation '(error "made-up-unset"))
            (dolist (case `((,told "\n\n(its value may be a secret, and is not given)")
                            (,raised "\n\n(its value may be a secret, and is not given)")
                            (,alias "\n\n(its value may be a secret, and is not given)")
                            (,named "\n\n(its value may be a secret, and is not given)")
                            (,unset "\n\nIt has no value.")))
              (assert-equal (list "result" (concat (symbol-name (car case)) (cadr case)))
                            (emacs-as-harness-test--describe-symbol (symbol-name (car case)))
                            (format "%s is described as without documentation" (car case)))))
        (emacs-as-harness-test--forget names)))))

; BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule and Example 5
; IO-152: Arguments and results of the inspection Tools, Each field: content
; Describing the running Emacs from Emacs Lisp, Reading the docstring a function was written with
(deftest emacs-as-harness-a-function-form-gives-no-value-that-is-kept-back ()
  (let ((names (mapcar #'intern '("eahff-password" "eahff-token" "eahff-alias"
                                  "eahff-secret" "eahff-plain" "eahff-token-only"
                                  "eahff-named" "eahff-password-elsewhere")))
        (elsewhere (generate-new-buffer "eahff-elsewhere"))
        (buffer (generate-new-buffer "eahff"))
        (map (make-sparse-keymap)))
    (pcase-let ((`(,told ,raised ,alias ,advised ,plain ,only ,named ,far) names))
      (unwind-protect
          (progn
            (dolist (symbol names)
              (defalias symbol (lambda () "Written doc." (interactive) nil)))
            (dolist (symbol (list told raised advised plain))
              (set symbol (format "made-up-%s" symbol)))
            (put told 'function-documentation `(concat "It is " ,told))
            (put raised 'function-documentation `(error "It is %s" ,raised))
            (defalias alias told)
            ; BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule and Example 7
            (defalias named told)
            (put named 'function-documentation `(concat "It is " ,told))
            ; BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule
            (with-current-buffer elsewhere
              (set (make-local-variable far) "made-up-elsewhere"))
            (put far 'function-documentation
                 `(concat "It is " (buffer-local-value ',far ,elsewhere)))
            (put advised 'function-documentation `(concat "It is " ,advised))
            (advice-add advised :before #'ignore)
            (put plain 'function-documentation `(concat "It is " ,plain))
            (put only 'function-documentation '(concat "Made by " "a form."))
            (with-current-buffer buffer (use-local-map map))
            (dolist (symbol (list told raised alias advised plain far named only))
              (let ((secret (not (eq symbol plain)))
                    (held (get symbol 'function-documentation)))
                (define-key map (kbd "<f13>") symbol)
                (dolist (given (list (emacs-as-harness-test--describe-symbol
                                      (symbol-name symbol))
                                     (emacs-as-harness-test--describe-key "<f13>" buffer)))
                  (assert-equal
                   (list "result" (if secret '(t nil) '(nil t)))
                   (list (car given)
                         (let ((text (cadr given)))
                           (list (and (string-search "Written doc." text) t)
                                 (and (string-match-p "made-up\\|Made by a form" text) t))))
                   (format "%s" symbol)))
                (assert-equal held (get symbol 'function-documentation)
                              (format "%s keeps its form" symbol)))))
        (advice-remove advised #'ignore)
        (kill-buffer buffer)
        (kill-buffer elsewhere)
        (emacs-as-harness-test--forget names)))))


; BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule and Example 1
; IO-152: Arguments and results of the inspection Tools, Each field: target, buffer, and content
(deftest emacs-as-harness-describe-symbol-describes-a-variable ()
  (let ((buffer (generate-new-buffer "filled"))
        (default (default-value 'fill-column))
        (documentation (documentation-property 'fill-column 'variable-documentation)))
    (unwind-protect
        (with-temp-buffer
          (with-current-buffer buffer
            (setq-local fill-column 4321))
          (let ((given (emacs-as-harness-test--describe-symbol "fill-column" buffer)))
            (assert-equal "result" (car given) "describe_symbol gives a result")
            (assert-equal t (and (string-search documentation (cadr given)) t)
                          "the variable's documentation is given")
            (assert-equal t (string-suffix-p "Value: 4321" (cadr given))
                          "the value in the Buffer is given"))
          (assert-equal t (string-suffix-p (format "Value: %d" default)
                                           (cadr (emacs-as-harness-test--describe-symbol
                                                  "fill-column")))
                        "without the Buffer, the default value is given")
          (assert-equal (list 4321 default)
                        (list (buffer-local-value 'fill-column buffer)
                              (default-value 'fill-column))
                        "the values are as before"))
      (kill-buffer buffer))))

; BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule
; IO-152: Arguments and results of the inspection Tools, Each field: content
(deftest emacs-as-harness-describe-symbol-says-a-variable-has-no-value ()
  (put 'emacs-as-harness-test--unset 'variable-documentation "A variable nothing set.")
  (unwind-protect
      (assert-equal t (string-suffix-p "A variable nothing set.\nIt has no value."
                                       (cadr (emacs-as-harness-test--describe-symbol
                                              "emacs-as-harness-test--unset")))
                    "a documented variable without a value is said to have none")
    (put 'emacs-as-harness-test--unset 'variable-documentation nil)))

; BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule
; IO-152: Arguments and results of the inspection Tools, Each field: content
(deftest emacs-as-harness-describe-symbol-describes-functions ()
  (dolist (case '((delete-trailing-whitespace "simple.el") (when "subr.el") (tetris "tetris.el")))
    (let* ((name (symbol-name (car case)))
           (buffers (buffer-list))
           (text (cadr (emacs-as-harness-test--describe-symbol name))))
      (assert-equal t (string-prefix-p (concat name "\n") text) "the name comes first")
      (assert-equal t (and (string-search (car (split-string (documentation (car case)) "\n")) text)
                           (string-search (cadr case) text)
                           t)
                    (concat name " gives its documentation and file"))
      (assert-equal buffers (buffer-list) (concat name " is not called"))))
  (assert-equal (list nil t)
                (list (featurep 'tetris) (autoloadp (symbol-function 'tetris)))
                "a command that is not loaded stays so")
  (let* ((text (cadr (emacs-as-harness-test--describe-symbol "visual-line-mode")))
         (command (string-search
                   (car (split-string (documentation 'visual-line-mode) "\n")) text))
         (variable (string-search
                    (car (split-string (documentation-property
                                        'visual-line-mode 'variable-documentation)
                                       "\n"))
                    text)))
    (assert-equal t (and command variable (< command variable))
                  "a command and a variable of one name, the command first")))

; IO-152: Arguments and results of the inspection Tools, Each field: buffer and content
(deftest emacs-as-harness-describe-symbol-and-key-write-the-global-keys ()
  (let ((own (with-temp-buffer
               (cdr (help-split-fundoc (documentation 'find-file) 'find-file)))))
    (dolist (given (list (emacs-as-harness-test--describe-symbol "find-file")
                         (emacs-as-harness-test--describe-key "C-x C-f")))
      (assert-equal t (and (string-search own (cadr given)) t)
                    "the documentation is Emacs's own, its keys written out"))))

(defvar emacs-as-harness-test--moving nil
  "Moves with \\[forward-word].")

; IO-152: Arguments and results of the inspection Tools, Each field: buffer and content
(deftest emacs-as-harness-describe-symbol-writes-the-global-keys-for-a-variable ()
  (with-temp-buffer
    (use-local-map (make-sparse-keymap))
    (local-set-key (kbd "M-f") #'ignore)
    (local-set-key (kbd "C-c y") #'forward-word)
    (assert-equal t (and (string-search "Moves with M-f."
                                        (cadr (emacs-as-harness-test--describe-symbol
                                               "emacs-as-harness-test--moving")))
                         t)
                  "the keys are the global ones, not those of the current Buffer")))

; BR-17: User source state changes only by a change the user approved, Rule
; UL-11: User source state, definition
; IO-152: Arguments and results of the inspection Tools, Each field: content
; Describing the running Emacs from Emacs Lisp, Finding a definition's file can visit loaddefs.el
; Describing the running Emacs from Emacs Lisp, When Emacs says that a file is write protected
(deftest emacs-as-harness-describe-symbol-says-where-a-variable-is-defined ()
  (dolist (case '(("kill-ring" "simple.el") ("fill-column" "C source code")))
    (assert-equal t (and (string-search
                          (format "\nDefined in %s.\n" (cadr case))
                          (cadr (emacs-as-harness-test--describe-symbol (car case))))
                         t)
                  (car case)))
  ; Describing the running Emacs from Emacs Lisp, Finding a definition's file can visit loaddefs.el
  (let* ((load-history (seq-remove (lambda (entry)
                                     (string-match-p "/dired\\.elc?\\'" (or (car entry) "")))
                                   load-history))
         (found nil)
         (ran nil)
         (hook (lambda () (setq found t)))
         (mode-hook (lambda () (push 'emacs-lisp-mode-hook ran)))
         (kill-hook (lambda () (when buffer-file-name (push 'kill-buffer-hook ran)))))
    (assert-equal "loaddefs.elc"
                  (file-name-nondirectory (symbol-file 'dired-listing-switches 'defvar))
                  "Emacs knows of no dired loaded, so loaddefs.el is read")
    (unwind-protect
        (progn
          (add-hook 'find-file-hook hook)
          (add-hook 'emacs-lisp-mode-hook mode-hook)
          (add-hook 'kill-buffer-hook kill-hook)
          (with-temp-buffer
            (emacs-lisp-mode)
            (setq ran nil)
            (let* ((before (emacs-as-harness-test--emacs-state))
                   (given (let ((noninteractive nil))
                            (emacs-as-harness-test--describe-symbol "dired-listing-switches"))))
              (assert-equal t (and (string-search "\nDefined in dired.el.\n" (cadr given)) t)
                            "the file loaddefs.el names")
              (assert-equal nil found "no function in find-file-hook is called")
              (assert-equal nil ran "neither the mode's hooks nor kill-buffer-hook run")
              (assert-equal before (emacs-as-harness-test--emacs-state)
                            "the Buffers, windows, and messages are as before"))))
      (remove-hook 'find-file-hook hook)
      (remove-hook 'emacs-lisp-mode-hook mode-hook)
      (remove-hook 'kill-buffer-hook kill-hook))))

(defvar emacs-as-harness-test--value nil
  "Set where a test asks for a variable's value.")

; IO-152: Arguments and results of the inspection Tools, Each field: content and length
; Describing the running Emacs from Emacs Lisp, Printing a value that is long or circular
(deftest emacs-as-harness-describe-symbol-bounds-a-value ()
  (let ((length (default-value 'print-length))
        (level (default-value 'print-level))
        (describe (lambda (value)
                    (setq emacs-as-harness-test--value value)
                    (cadr (emacs-as-harness-test--describe-symbol
                           "emacs-as-harness-test--value")))))
    (unwind-protect
        (let ((circular (list 1 2 3))
              (long (append (number-sequence 1 59) (list '(a (b (c)))))))
          (setcdr (nthcdr 2 circular) circular)
          (assert-equal t (string-suffix-p "Value: #1=(1 2 3 . #1#)" (funcall describe circular))
                        "a circular list is written once, with where it returns to itself")
          (setq-default print-length 10
                        print-level 1)
          (assert-equal t (string-suffix-p
                           (concat "Value: ("
                                   (mapconcat #'number-to-string (number-sequence 1 59) " ")
                                   " (a (b (c))))")
                           (funcall describe long))
                        "a list is written whole, whatever the user limits")
          (assert-equal t (string-suffix-p
                           "Value: 10"
                           (cadr (emacs-as-harness-test--describe-symbol "print-length")))
                        "the value is the user's, not one the Tool prints with")
          (assert-equal t (string-suffix-p "\n(cut here: there is more; ask for less)"
                                           (funcall describe (number-sequence 1 1000000)))
                        "a long content ends with the line that says it is cut"))
      (setq-default print-length length
                    print-level level)
      (setq emacs-as-harness-test--value nil))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on the writer
; UC-110: Get the model's answer in a Conversation, Extension 3a
(deftest emacs-as-harness-describe-symbol-refuses-what-it-cannot-describe ()
  (intern "emacs-as-harness-test--interned-alone")
  (dolist (name '("emacs-as-harness-test-no-such-name"
                  "emacs-as-harness-test--interned-alone"))
    (assert-equal (list "error" (concat name " names no command, function, macro, or variable"))
                  (emacs-as-harness-test--describe-symbol name)
                  "a name that is nothing gives an error that names it"))
  (assert-equal nil (intern-soft "emacs-as-harness-test-no-such-name")
                "no symbol of the name is made")
  (assert-equal '("error" "no-such-buffer does not exist")
                (emacs-as-harness-test--request
                 temporary-file-directory "describe_symbol"
                 '((target . "fill-column") (buffer . "no-such-buffer")))
                "a Buffer that does not exist"))

; BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations, Example 2
; BR-4: Undeclared operations are refused, Rule
(deftest emacs-as-harness-describe-symbol-refuses-to-edit-a-file ()
  (doubles-with-clock
    (let ((emacs-as-harness-enabled-tools '("describe_symbol"))
          (given nil))
      (emacs-as-harness--carry-out
       (list :session-id "ses_123" :root temporary-file-directory) "edit_file" "{}"
       (lambda (message) (setq given message)))
      (emacs-as-harness-test--wait (lambda () given) "the refusal")
      (assert-equal '("refusal" "edit_file" "operation not declared") (mapcar #'cdr given)
                    "an operation describe_symbol does not declare is refused"))))

; ADR-17: Keep the harness's Tools out of minibuffers, Decision
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule and Examples 3 and 4
; IO-152: Arguments and results of the inspection Tools, Each field: buffer
; Describing the running Emacs from Emacs Lisp, The undo list keeps deleted text, also a password typed in a minibuffer
(deftest emacs-as-harness-describe-symbol-and-key-look-into-no-buffer-of-passwords ()
  (emacs-as-harness-test--call-with-home
   (lambda (home)
     (let ((ordinary (generate-new-buffer "draft"))
           (file (expand-file-name ".authinfo" home))
           (visiting nil)
           (seen nil))
       (cl-labels
           ((described (buffer)
              (list (emacs-as-harness-test--describe-symbol "fill-column" buffer)
                    (emacs-as-harness-test--describe-key "C-x C-f" buffer)))
            (ask (buffer)
              (list (emacs-as-harness-test--describe-symbol "buffer-undo-list" buffer)
                    (emacs-as-harness-test--describe-key "RET" buffer)))
            (refused (given buffer case)
              (let ((refusal (list "error" (format "%s may hold passwords, and is not read"
                                                   (buffer-name buffer)))))
                (assert-equal (list refusal refusal) given
                              (format "%s is not looked into" case))
                (assert-equal nil (string-search "made-up" (format "%S" given))
                              (format "nothing of the password of %s is given" case)))))
         (unwind-protect
             (let (before)
               (with-current-buffer ordinary
                 (setq-local fill-column 4321))
               (setq before (list (described ordinary) (described nil)))
               (assert-equal t (string-suffix-p "Value: 4321" (cadr (car (car before))))
                             "an ordinary Buffer is described")
               (let ((minibuffer-setup-hook
                      (list (lambda ()
                              (add-hook 'post-command-hook
                                        (lambda ()
                                          (when (and (not seen)
                                                     (equal (minibuffer-contents) "made-up"))
                                            (let ((minibuffer (current-buffer)))
                                              (run-at-time
                                               0 nil (lambda ()
                                                       (setq seen (list minibuffer
                                                                        (ask minibuffer)
                                                                        (described ordinary)
                                                                        (described nil))))))
                                            (emacs-as-harness-test--wait (lambda () seen)
                                                                         "what the timer reads")))
                                        nil t)))))
                 (ert-simulate-keys "made-up\r" (read-passwd "Passphrase: ")))
               (refused (nth 1 seen) (nth 0 seen) "a minibuffer with a question open")
               (assert-equal before (nthcdr 2 seen)
                             "with a question open, both Tools describe as before")
               (let ((minibuffer (get-buffer " *Minibuf-1*")))
                 (assert-equal t (and (string-search
                                       "made-up" (format "%S" (buffer-local-value
                                                               'buffer-undo-list minibuffer)))
                                      t)
                               "the minibuffer's undo list holds the password")
                 (refused (ask minibuffer) minibuffer "a minibuffer once answered"))
               (emacs-as-harness-test--write file "password made-up\n")
               (setq visiting (let ((enable-local-variables nil))
                                (find-file-noselect file)))
               (with-current-buffer visiting
                 (buffer-enable-undo)
                 (undo-boundary)
                 (erase-buffer)
                 (assert-equal t (and (string-search "made-up" (format "%S" buffer-undo-list)) t)
                               "the undo list holds the deleted password"))
               (refused (ask visiting) visiting "a Buffer that visits a file of passwords"))
           (when visiting
             (with-current-buffer visiting (set-buffer-modified-p nil))
             (kill-buffer visiting))
           (kill-buffer ordinary)))))))

(defun emacs-as-harness-test--keeping (symbols function)
  "Call FUNCTION; put back the values of SYMBOLS and Customize's marks on them"
  (let ((marks (copy-tree (get 'user 'theme-settings)))
        (kept (mapcar (lambda (symbol)
                        (list symbol (copy-tree (symbol-plist symbol))
                              (default-boundp symbol)
                              (and (default-boundp symbol) (default-value symbol))))
                      symbols)))
    (unwind-protect
        (funcall function)
      (pcase-dolist (`(,symbol ,plist ,bound ,value) kept)
        (if bound (set-default symbol value) (makunbound symbol))
        (setplist symbol plist))
      (put 'user 'theme-settings marks))))

(defun emacs-as-harness-test--set-variable (target value)
  "What set_variable's function gives for TARGET and VALUE"
  (let ((given nil))
    (emacs-as-harness--set-variable nil (list :target target :value value)
                                    (lambda (message) (setq given message)))
    given))

(defvar emacs-as-harness-test--set-through nil)

(defcustom eah-test-option 1
  "An option of the tests' own, with a setter."
  :type 'integer
  :set (lambda (symbol value)
         (push (list symbol value) emacs-as-harness-test--set-through)
         (set-default symbol value))
  :group 'emacs)

(defcustom eah-test-positive 1
  "An option of the tests' own, whose type signals for what is no number."
  :type '(integer :match (lambda (_widget value) (> value 0)))
  :group 'emacs)

(defcustom eah-test-value 1
  "An option of the tests' own, of a number."
  :type 'integer
  :group 'emacs)

(defcustom eah-test-symbol nil
  "An option of the tests' own, of a fixed list of what a shorthand could change."
  :type '(choice (const nil) (const zz-x))
  :group 'emacs)

(defcustom eah-test-text "" "An option of text." :type 'string :group 'emacs)
(defcustom eah-test-list nil "An option of a list." :type '(repeat integer) :group 'emacs)
(defcustom eah-test-function #'ignore "An option of a function." :type 'function :group 'emacs)
(defcustom eah-test-untyped 1 "An option that declares no type." :group 'emacs)
(defcustom eah-test-text-part 1 "A choice with a part of text."
  :type '(choice integer string) :group 'emacs)
(defcustom eah-test-deep-part 1 "A choice with a part of text within a part."
  :type '(choice integer (choice (const nil) (string :tag "Name"))) :group 'emacs)
(defcustom eah-test-other-part 'a "A choice with a part `other', which any value fits."
  :type '(choice (const a) (other b)) :group 'emacs)
(defcustom eah-test-item-part nil "A choice with a part `function-item'."
  :type '(choice (const nil) (function-item ignore)) :group 'emacs)
(defvar eah-test-no-option 1 "A variable that is no user option.")
(put 'eah-test-no-option 'custom-type 'integer)
(defcustom eah-test-switch nil "An option that is on or off." :type 'boolean :group 'emacs)
(defcustom eah-test-ratio 1.0 "An option of a number." :type 'number :group 'emacs)
(defcustom eah-test-choice nil "A choice of numbers and fixed lists, nested."
  :type '(choice :tag "What" (const :tag "Off" nil) (radio (const a) (item 2.5)) natnum)
  :group 'emacs)

(define-minor-mode eah-test-mode "A global mode of the tests' own." :global t :group 'emacs
  (if eah-test-mode
      (add-hook 'eah-test-mode-hooks #'ignore)
    (remove-hook 'eah-test-mode-hooks #'ignore)))
(defvar eah-test-mode-hooks nil)

; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
(deftest emacs-as-harness-set-variable-asks-where-the-option-s-own-function-would-act ()
  (emacs-as-harness-test--keeping
   '(eah-test-mode eah-test-option eah-test-value)
   (lambda ()
     (let ((asked (lambda (target value)
                    (condition-case failure
                        (emacs-as-harness--check-variable (list :target target :value value) t)
                      (error (error-message-string failure))))))
       (unwind-protect
           (progn
             (eah-test-mode 1)
             (let ((on (funcall asked "eah-test-mode" "t")))
               (eah-test-mode -1)
               (setq eah-test-mode t)
               ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
               (assert-equal '("t" "t" nil "1")
                             (list on (funcall asked "eah-test-mode" "t")
                                   eah-test-mode-hooks
                                   (funcall asked "eah-test-option" "1"))
                             "asked for a mode that is on, for one on in name only, and for an option with a setter that acts"))
           ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
           (assert-equal (make-list 5 "eah-test-value is already 1")
                         (mapcar (lambda (setter)
                                   (put 'eah-test-value 'custom-set setter)
                                   (funcall asked "eah-test-value" "1"))
                                 '(nil set set-default set-default-toplevel-value
                                       custom-set-default))
                         "with no function of the option's own, or one that only sets, nothing is asked"))
         (eah-test-mode -1))))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: buffer and error
(deftest emacs-as-harness-set-variable-asks-for-a-buffer-without-a-value-of-its-own ()
  (with-temp-buffer
    (let ((value (number-to-string (default-value 'fill-column))))
      ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
      (assert-equal value
                    (emacs-as-harness--check-variable
                     (list :target "fill-column" :value value :buffer (buffer-name)) t)
                    "the Buffer is given a value of its own, which is a change"))))

; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule and Examples 15 and 16
; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
(deftest emacs-as-harness-set-variable-takes-no-option-of-another-kind ()
  (mapc #'require '(auth-source gnutls nsm))
  (let ((targets '("eah-test-text" "eah-test-list" "eah-test-function" "eah-test-untyped"
                   "eah-test-text-part" "eah-test-deep-part" "eah-test-other-part"
                   "eah-test-item-part" "eah-test-no-option" "custom-file"
                   "network-security-level" "nsm-trust-local-network" "auth-source-debug")))
    ; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule
    (assert-equal (mapcar (lambda (target) (format "%s cannot be set" target)) targets)
                  (mapcar (lambda (target) (eah-test--refusal target "nil")) targets)
                  "text, a list, a function, no type, a choice with such a part, no user option, and a name closed")))

; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule and Example 16
(deftest emacs-as-harness-set-variable-closes-names-whatever-their-type ()
  (mapc #'require '(auth-source nsm ange-ftp imap mml-sec ob-core tramp))
  (let ((names '(network-security-level nsm-trust-local-network auth-source-debug
                 ange-ftp-disable-netrc-security-check imap-store-password
                 mml-secure-openpgp-always-trust enable-remote-dir-locals
                 org-babel-no-eval-on-ctrl-c-ctrl-c tramp-debug-to-file)))
    (emacs-as-harness-test--keeping
     names
     (lambda ()
       (dolist (name names)
         (put name 'custom-type 'boolean))
       ; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule
       (assert-equal (mapcar (lambda (name) (format "%s cannot be set" name)) names)
                     (mapcar (lambda (name) (eah-test--refusal (symbol-name name) "t")) names)
                     "closed by name, also where the type would let them through")))))

; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule and Examples 1 and 14
(deftest emacs-as-harness-set-variable-takes-on-or-off-numbers-and-fixed-lists ()
  (assert-equal
   '(nil nil nil nil nil nil
     "value does not fit eah-test-switch" "value does not fit eah-test-choice")
   (mapcar (lambda (case) (eah-test--refusal (car case) (cadr case)))
           '(("eah-test-switch" "t") ("eah-test-ratio" "2.5")
             ("eah-test-choice" "a") ("eah-test-choice" "2.5")
             ("eah-test-choice" "7") ("large-file-warning-threshold" "nil")
             ("eah-test-switch" "(shell-command)") ("eah-test-choice" "\"a\"")))
   "each kind, nested too, is let through where the value is of it"))

; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Example 1
; IO-108: Arguments and results of the Tools that change Emacs, the paragraph on the writer, and Each field: content
(deftest emacs-as-harness-set-variable-sets-fill-column-and-saves-nothing ()
  (emacs-as-harness-test--keeping
   '(fill-column)
   (lambda ()
     (set-default 'fill-column 70)
     (assert-equal "70" (emacs-as-harness--check-variable '(:target "fill-column" :value "80"))
                   "the check gives the value there now")
     (assert-equal 70 (default-value 'fill-column) "the check sets nothing")
     (assert-equal '(result "70 → 80") (emacs-as-harness-test--set-variable "fill-column" "80")
                   "the result gives the value before and after")
     (assert-equal 80 (default-value 'fill-column) "the value is set")
     (assert-equal nil (get 'fill-column 'saved-value) "nothing is saved"))))

; IO-108: Arguments and results of the Tools that change Emacs, the paragraph on the writer
(deftest emacs-as-harness-set-variable-sets-an-option-as-customize-does ()
  (emacs-as-harness-test--keeping
   '(eah-test-option)
   (lambda ()
     (unwind-protect
         (progn
           (defvaralias 'eah-test-other-option 'eah-test-option)
           (setq emacs-as-harness-test--set-through nil)
           (assert-equal '(result "1 → 2")
                         (emacs-as-harness-test--set-variable "eah-test-option" "2"))
           (assert-equal '(result "2 → 3")
                         (emacs-as-harness-test--set-variable "eah-test-other-option" "3"))
           (assert-equal '((eah-test-option 3) (eah-test-option 2))
                         emacs-as-harness-test--set-through
                         "the option's own setter sets it, by either name"))
       (internal-delete-indirect-variable 'eah-test-other-option)))))

(defvar emacs-as-harness-test--set-ends nil
  "How `eah-test-ending' cannot be set: `signal', `quit', `throw', or nil.")

(defcustom eah-test-ending 1
  "An option of the tests' own, whose setter may leave without setting it."
  :type 'integer
  :set (lambda (symbol value)
         (pcase emacs-as-harness-test--set-ends
           ('signal (error "Not now"))
           ('quit (signal 'quit nil))
           ('throw (throw 'eah-test-left nil)))
         (set-default symbol value))
  :group 'emacs)

; UC-64: Let a model change the running Emacs, Extension 3c
; IO-108: Arguments and results of the Tools that change Emacs, the paragraph on the writer
(deftest emacs-as-harness-set-variable-records-nothing-for-a-change-that-fails ()
  (dolist (set-before '(nil t))
    (dolist (how '(signal quit throw same-let))
      (emacs-as-harness-test--keeping
       '(eah-test-ending)
       (lambda ()
         (when set-before
           (emacs-as-harness-test--set-variable "eah-test-ending" "2")
           (push (list 'eah-test-theme 7) (get 'eah-test-ending 'theme-value)))
         (let* ((recorded (lambda ()
                            (copy-tree
                             (list (get 'eah-test-ending 'theme-value)
                                   (get 'eah-test-ending 'customized-value)
                                   (seq-filter (lambda (entry) (eq (nth 1 entry) 'eah-test-ending))
                                               (get 'user 'theme-settings))))))
                (before (funcall recorded)))
           (catch 'eah-test-left
             (condition-case nil
                 (if (eq how 'same-let)
                     (let ((eah-test-ending (default-value 'eah-test-ending)))
                       (emacs-as-harness-test--set-variable "eah-test-ending" "5"))
                   (let ((emacs-as-harness-test--set-ends how))
                     (emacs-as-harness-test--set-variable "eah-test-ending" "5")))
               ((error quit) nil)))
           ; UC-64: Let a model change the running Emacs, Extension 3c
           (assert-equal before (funcall recorded)
                         (format "Customize records nothing: %s, set before %s"
                                 how set-before))))))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: value
(deftest emacs-as-harness-set-variable-sets-a-variable-that-holds-a-bignum ()
  (emacs-as-harness-test--keeping
   '(gc-cons-threshold)
   (lambda ()
     (set-default 'gc-cons-threshold (* 2 most-positive-fixnum))
     ; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
     (assert-equal (list 'result (format "%d → 800000" (* 2 most-positive-fixnum)))
                   (emacs-as-harness-test--set-variable "gc-cons-threshold" "800000")
                   "it is not taken to be in use"))))

(defcustom eah-test-no-value 1
  "An option of the tests' own, for a test to leave without a value."
  :type 'integer
  :group 'emacs)

; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
(deftest emacs-as-harness-set-variable-sets-a-variable-that-has-no-value ()
  (emacs-as-harness-test--keeping
   '(eah-test-no-value)
   (lambda ()
        (makunbound 'eah-test-no-value)
        (assert-equal "no value"
                      (emacs-as-harness--check-variable
                       '(:target "eah-test-no-value" :value "5")))
        (assert-equal nil (default-boundp 'eah-test-no-value) "the check sets nothing")
        (assert-equal '(result "no value → 5")
                      (emacs-as-harness-test--set-variable "eah-test-no-value" "5"))
        (assert-equal 5 (default-value 'eah-test-no-value)))))

(defun emacs-as-harness-test--change (target value)
  "Have set_variable set TARGET to VALUE; give its result and what undoes it"
  (let ((given nil))
    (list :undo (emacs-as-harness--set-variable
                 nil (list :target target :value value)
                 (lambda (message) (setq given message)))
          :given given)))

(defcustom eah-test-plain-setter 1
  "An option of the tests' own, whose setter is `set'."
  :type 'integer
  :set #'set
  :group 'emacs)

; BR-30: Undoing a change keeps what was changed after it, Rule and Example 1
; UC-64: Let a model change the running Emacs, Minimal guarantee
; IO-153: What an Extension can do with a Conversation, Each field: undone
(deftest emacs-as-harness-set-variable-is-undone-to-no-value-from-a-buffer-with-its-own ()
  (let ((buffer (generate-new-buffer "eah-test-own")))
    (unwind-protect
        (progn
          (makunbound 'eah-test-no-value)
          (with-current-buffer buffer (setq-local eah-test-no-value "mine"))
          (let ((change (emacs-as-harness-test--change "eah-test-no-value" "5")))
            (with-current-buffer buffer
              ; IO-153: What an Extension can do with a Conversation, Each field: undone
              (assert-equal '(undone . "no value") (funcall (plist-get change :undo))
                            "it says it is undone")
              ; BR-30: Undoing a change keeps what was changed after it, Rule and Example 1
              (assert-equal '(nil "mine")
                            (list (default-boundp 'eah-test-no-value)
                                  (and (local-variable-p 'eah-test-no-value) eah-test-no-value))
                            "there is no value again, and the Buffer keeps its own"))))
      (kill-buffer buffer)
      (set-default 'eah-test-no-value 1))))

; BR-28: An Approval covers one exact change, Rule
; IO-108: Arguments and results of the Tools that change Emacs, Each field: buffer
(deftest emacs-as-harness-set-variable-sets-the-default-from-a-buffer-with-its-own-value ()
  (emacs-as-harness-test--keeping
   '(eah-test-plain-setter)
   (lambda ()
     (with-temp-buffer
       (setq-local eah-test-plain-setter 50)
       (let ((change (emacs-as-harness-test--change "eah-test-plain-setter" "5")))
         ; BR-28: An Approval covers one exact change, Rule
         (assert-equal '((result "1 → 5") 5 50)
                       (list (plist-get change :given)
                             (default-value 'eah-test-plain-setter)
                             eah-test-plain-setter)
                       "the default is set, and the Buffer keeps its own")
         ; BR-30: Undoing a change keeps what was changed after it, Rule and Example 1
         (assert-equal '((undone . "1") 1 50)
                       (list (funcall (plist-get change :undo))
                             (default-value 'eah-test-plain-setter)
                             eah-test-plain-setter)
                       "and set back"))))))

(defvar emacs-as-harness-test--declines nil
  "Non-nil where `eah-test-declining' keeps its value, saying nothing.")

(defcustom eah-test-declining 1
  "An option of the tests' own, whose setter can decline without an error."
  :type 'integer
  :set (lambda (symbol value)
         (unless emacs-as-harness-test--declines
           (set-default-toplevel-value symbol value)))
  :group 'emacs)

; BR-30: Undoing a change keeps what was changed after it, Rule
; IO-153: What an Extension can do with a Conversation, Each field: undone and changed
; Describing the running Emacs from Emacs Lisp, Setting a variable back as Customize does leaves marks of its own
(deftest emacs-as-harness-set-variable-is-not-undone-where-the-value-stays ()
  (emacs-as-harness-test--keeping
   '(eah-test-declining)
   (lambda ()
     (let* ((change (emacs-as-harness-test--change "eah-test-declining" "5"))
            (left (emacs-as-harness--marks 'eah-test-declining)))
       (let ((emacs-as-harness-test--declines t))
         ; IO-153: What an Extension can do with a Conversation, Each field: changed
         (assert-equal '(changed . "5") (funcall (plist-get change :undo))
                       "the value is not what it was, and it is not undone")
         ; Describing the running Emacs from Emacs Lisp, Setting a variable back as Customize does leaves marks of its own
         (assert-equal left (emacs-as-harness--marks 'eah-test-declining)
                       "Customize records nothing of it"))
       ; IO-153: What an Extension can do with a Conversation, Each field: undone
       (assert-equal '((undone . "1") 1 nil)
                     (list (funcall (plist-get change :undo))
                           (default-value 'eah-test-declining)
                           (get 'eah-test-declining 'customized-value))
                     "tried again, it is undone")))))

; IO-141: Canonical transcript Approval encoding, Each field: after
; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
(deftest emacs-as-harness-set-variable-gives-as-after-what-is-there ()
  (emacs-as-harness-test--keeping
   '(eah-test-declining)
   (lambda ()
     (let ((emacs-as-harness-test--declines t))
       ; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
       (assert-equal '(result "1 → 1")
                     (plist-get (emacs-as-harness-test--change "eah-test-declining" "5") :given)
                     "not the value asked for")))))


; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule and Examples 2, 3, and 6
; BR-49: A request to a Tool is checked whole before the user is asked, Rule
(deftest emacs-as-harness-set-variable-changes-nothing-it-cannot-or-may-not ()
  (mapc #'require '(auth-source cus-edit epa-hook gnutls kmacro nsm))
  (define-hash-table-test 'eah-test-hashing
                          #'equal
                          (lambda (key)
                            (push key emacs-as-harness-test--set-through)
                            1))
  (setq emacs-as-harness-test--set-through nil)
  (let ((symbols '(before-save-hook emacs-as-harness-enabled-tools fill-column
                   eah-test-positive eah-test-value auth-sources
                   epa-file-name-regexp network-security-level gnutls-verify-error
                   shell-file-name custom-file last-kbd-macro kmacro-ring
                   register-alist)))
    (emacs-as-harness-test--keeping
     symbols
     (lambda ()
       (unwind-protect
           (progn
             (defvaralias 'eah-test-other-saves 'before-save-hook)
             (defvaralias 'eah-test-other-tools 'emacs-as-harness-enabled-tools)
             (defvaralias 'emacs-as-harness-test--other-value 'eah-test-value)
             (defvaralias 'eah-test-other-shell 'shell-file-name)
             (let ((state (lambda ()
                            (mapcar (lambda (symbol)
                                      (list symbol (default-value symbol)
                                            (get symbol 'customized-value)))
                                    (cons 'enable-multibyte-characters symbols)))))
               (let ((before (funcall state)))
                 (dolist (case '(("eah-test-unknown" "1" "no variable eah-test-unknown")
                                 ("before-save-hook" "nil" "before-save-hook cannot be set")
                                 ("emacs-as-harness-enabled-tools" "nil"
                                  "emacs-as-harness-enabled-tools cannot be set")
                                 ("eah-test-other-saves" "nil" "eah-test-other-saves cannot be set")
                                 ("eah-test-other-tools" "nil" "eah-test-other-tools cannot be set")
                                 ("emacs-as-harness-test--other-value" "1"
                                  "emacs-as-harness-test--other-value cannot be set")
                                 ("auth-sources" "nil" "auth-sources cannot be set")
                                 ("epa-file-name-regexp" "nil"
                                  "epa-file-name-regexp cannot be set")
                                 ("network-security-level" "nil"
                                  "network-security-level cannot be set")
                                 ("gnutls-verify-error" "nil"
                                  "gnutls-verify-error cannot be set")
                                 ("shell-file-name" "nil" "shell-file-name cannot be set")
                                 ("custom-file" "nil" "custom-file cannot be set")
                                 ("last-kbd-macro" "\"\\C-c\\C-c\"" "last-kbd-macro cannot be set")
                                 ("kmacro-ring" "nil" "kmacro-ring cannot be set")
                                 ("register-alist" "nil" "register-alist cannot be set")
                                 ("eah-test-other-shell" "nil" "eah-test-other-shell cannot be set")
                                 ("t" "nil" "t cannot be set")
                                 ("nil" "t" "nil cannot be set")
                                 ("enable-multibyte-characters" "nil"
                                  "enable-multibyte-characters cannot be set")
                                 ("fill-column" "" "value is not one Lisp datum")
                                 ("fill-column" "80 90" "value is not one Lisp datum")
                                 ("fill-column" "(80" "value is not one Lisp datum")
                                 ("fill-column" "(+ 40 40)x" "value is not one Lisp datum")
                                 ("fill-column" "#s(hash-table test eah-test-hashing data (1 2))"
                                  "value is not one Lisp datum")
                                 ("fill-column" "\"abc\"" "value does not fit fill-column")
                                 ("eah-test-value" "#1=(1 . #1#)"
                                  "value does not fit eah-test-value")
                                 ("eah-test-positive" "\"abc\""
                                  "value does not fit eah-test-positive")))
                   (pcase-let ((`(,target ,value ,message) case))
                     (dolist (call (list (lambda ()
                                           (emacs-as-harness--check-variable
                                            (list :target target :value value)))
                                         (lambda ()
                                           (emacs-as-harness-test--set-variable target value))))
                       (assert-equal message
                                     (condition-case failure
                                         (progn (funcall call) nil)
                                       (error (error-message-string failure)))
                                     (format "%S" case)))))
                 (assert-equal before (funcall state) "every variable is as it was")
                 (assert-equal nil emacs-as-harness-test--set-through
                               "reading a value runs no hash table test")
                 (assert-equal nil (intern-soft "eah-test-unknown")
                               "looking a name up makes no symbol"))))
         (mapc #'internal-delete-indirect-variable
               '(eah-test-other-saves eah-test-other-tools
                 emacs-as-harness-test--other-value eah-test-other-shell)))))))

(defvar eah-test-loaded nil)

(defun eah-test--lazy (libraries function)
  "Call FUNCTION with each variable of LIBRARIES to be loaded from its library"
  (let ((folder (make-temp-file "eah-test-lazy" t)))
    (unwind-protect
        (progn
          (pcase-dolist (`(,symbol . ,text) libraries)
            (let ((file (expand-file-name (format "%s.el" symbol) folder)))
              (with-temp-file file (insert text))
              (put symbol 'custom-loads (list file))
              (put symbol 'custom-autoload t)))
          (funcall function))
      (pcase-dolist (`(,symbol . ,_) libraries)
        (delete-file (expand-file-name (format "%s.el" symbol) folder))
        (put symbol 'custom-loads nil)
        (put symbol 'custom-autoload nil))
      (delete-directory folder))))

(defun eah-test--refusal (target value)
  "What set_variable's check says of TARGET and VALUE: the error, or nil"
  (condition-case failure
      (progn (emacs-as-harness--check-variable (list :target target :value value)) nil)
    (error (error-message-string failure))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: target
; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule
(deftest emacs-as-harness-set-variable-judges-a-variable-once-its-library-is-loaded ()
  (defvaralias 'eah-test-lazy-old 'eah-test-lazy-typed)
  (unwind-protect
      (eah-test--lazy
       '((eah-test-lazy-risky . "(defvar eah-test-lazy-risky 1 \"d\")
(put 'eah-test-lazy-risky 'risky-local-variable t)")
         (eah-test-lazy-typed . "(defcustom eah-test-lazy-typed 1 \"d\" :type 'integer :group 'emacs)")
         (eah-test-lazy-alias . "(defvaralias 'eah-test-lazy-alias 'eah-test-value)")
         (eah-test-lazy-broken . "(defcustom eah-test-lazy-broken 1 \"d\" :type 'integer :group 'emacs)
(error \"This library is broken\")"))
       (lambda ()
         (assert-equal "eah-test-lazy-risky cannot be set"
                       (eah-test--refusal "eah-test-lazy-risky" "2"))
         (assert-equal "value does not fit eah-test-lazy-old"
                       (eah-test--refusal "eah-test-lazy-old" "\"a\"")
                       "the library of what an alias stands for is loaded")
         (assert-equal "value does not fit eah-test-lazy-typed"
                       (eah-test--refusal "eah-test-lazy-typed" "\"a\""))
         (assert-equal "value does not fit eah-test-lazy-alias"
                       (eah-test--refusal "eah-test-lazy-alias" "nil")
                       "the alias the library makes is followed")
         (assert-equal "1" (emacs-as-harness--check-variable
                            '(:target "eah-test-lazy-broken" :value "2"))
                       "an error of the library is ignored, as Customize does")))
    (unless (eq 'eah-test-lazy-alias (indirect-variable 'eah-test-lazy-alias))
      (internal-delete-indirect-variable 'eah-test-lazy-alias))
    (internal-delete-indirect-variable 'eah-test-lazy-old)
    (dolist (symbol '(eah-test-lazy-risky eah-test-lazy-typed eah-test-lazy-broken))
      (makunbound symbol)
      (setplist symbol nil))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: target
; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule
(deftest emacs-as-harness-set-variable-loads-nothing-for-a-name-it-refuses ()
  (require 'nsm)
  (let ((plist (copy-sequence (symbol-plist 'network-security-level))))
    (setq eah-test-loaded nil)
    (unwind-protect
        (progn
          (defvaralias 'eah-test-lazy-named 'network-security-level)
          (put 'emacs-as-harness-eah-test-lazy 'variable-documentation "d")
          (eah-test--lazy
           '((emacs-as-harness-eah-test-lazy . "(push 'harness eah-test-loaded)")
             (network-security-level . "(push 'one-of-the-three eah-test-loaded)")
             (eah-test-lazy-group . "(push 'group eah-test-loaded)")
             (eah-test-lazy-named . "(push 'alias eah-test-loaded)"))
           (lambda ()
             (dolist (target '("emacs-as-harness-eah-test-lazy" "network-security-level"
                               "eah-test-lazy-named"))
               (assert-equal (format "%s cannot be set" target)
                             (eah-test--refusal target "nil")))
             (put 'eah-test-lazy-group 'custom-autoload nil)
             (assert-equal "no variable eah-test-lazy-group"
                           (eah-test--refusal "eah-test-lazy-group" "nil"))
             (assert-equal nil eah-test-loaded "nothing is loaded"))))
      (internal-delete-indirect-variable 'eah-test-lazy-named)
      (put 'emacs-as-harness-eah-test-lazy 'variable-documentation nil)
      (setplist 'network-security-level plist))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: value and error
(deftest emacs-as-harness-set-variable-takes-no-value-longer-than-2000-characters ()
  (assert-equal nil (eah-test--refusal "eah-test-value"
                                       (concat (make-string 1999 ?0) "1")))
  (assert-equal "value is longer than 2000 characters"
                (eah-test--refusal "eah-test-value" (make-string 2001 ?\())
                "the value is not read"))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: value
(deftest emacs-as-harness-set-variable-reads-its-value-and-evaluates-nothing ()
  (emacs-as-harness-test--keeping
   '(eah-test-symbol)
   (lambda ()
     (with-temp-buffer
       (setq-local read-symbol-shorthands '(("zz-" . "eah-test-long-")))
       (emacs-as-harness-test--set-variable "eah-test-symbol" "zz-x")
       (assert-equal nil (local-variable-p 'eah-test-symbol)
                     "the current Buffer is left as it was"))
     (assert-equal 'zz-x (default-value 'eah-test-symbol) "the name as written")
     (assert-equal "value does not fit eah-test-value"
                   (eah-test--refusal "eah-test-value" "(+ 40 40)")
                   "a form is not evaluated to a number"))))

; UC-64: Let a model change the running Emacs, Main success scenario step 2
; UL-13: Approval, definition
(deftest emacs-as-harness-set-variable-shows-the-value-outside-a-let ()
  (emacs-as-harness-test--keeping
   '(eah-test-value)
   (lambda ()
     (set-default 'eah-test-value '("two\nlines" 2 3))
     (assert-equal "(\"two\\nlines\" 2 3)"
                   (let ((eah-test-value 'bound)
                         (print-length 1))
                     (emacs-as-harness--check-variable
                      '(:target "eah-test-value" :value "1")))
                   "the user's own value, whole, on one line")
     (set-default 'eah-test-value (let ((circle (list 1))) (setcdr circle circle)))
     (assert-equal "#1=(1 . #1#)"
                   (emacs-as-harness--check-variable
                    '(:target "eah-test-value" :value "1"))
                   "a value that holds itself"))))

; UC-64: Let a model change the running Emacs, Main success scenario step 2
; BR-28: An Approval covers one exact change, Rule
; Describing the running Emacs from Emacs Lisp, What prin1 leaves that can disguise a value
(deftest emacs-as-harness-set-variable-shows-what-could-disguise-a-value-as-an-escape ()
  (emacs-as-harness-test--keeping
   '(eah-test-value)
   (lambda ()
     (pcase-dolist (`(,value ,shown)
                    `(("a\eb\rc\td\0e\177\x9b" "\"a\\33b\\15c\\11d\\0e\\177\\233\"")
                      ("a\u202Eb\u200Bc\u2028d\u3164" "\"a\\N{U+202E}b\\N{U+200B}c\\N{U+2028}d\\N{U+3164}\"")
                      (,(intern "a\nb\eb\u202E") "a\\N{U+000A}b\\N{U+001B}b\\N{U+202E}")
                      (,(intern "a\\\eb") "a\\\\\\N{U+001B}b")
                      ((,(make-symbol "foo") foo) "(#:foo foo)")
                      ("é 日本語 ❤️ 🙂 ‼️ 1️⃣" "\"é 日本語 ❤️ 🙂 ‼️ 1️⃣\"")
                      (,(string #xd800 #xdfff #x110000 #x3fff00)
                       "\"\\N{U+D800}\\N{U+DFFF}\\N{U+110000}\\N{U+3FFF00}\"")
                      ("\uFE00\U000E0100\u180B\u2065\uFFF0\u2800\u00A0\u3000"
                       "\"\\N{U+FE00}\\N{U+E0100}\\N{U+180B}\\N{U+2065}\\N{U+FFF0}\\N{U+2800}\\N{U+00A0}\\N{U+3000}\"")
                      ("a\uFE0F \uFE0F❤️\uFE0F"
                       "\"a\\N{U+FE0F} \\N{U+FE0F}❤️\\N{U+FE0F}\"")
                      ("\uFE0F" "\"\\N{U+FE0F}\"")))
       (set-default 'eah-test-value value)
       (assert-equal shown
                     (emacs-as-harness--check-variable
                      '(:target "eah-test-value" :value "1")))))))

(defun emacs-as-harness-test--error-of (function)
  "The words of the error FUNCTION signals, or nil"
  (condition-case failure
      (progn (funcall function) nil)
    (error (error-message-string failure))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: name, text, and error
(deftest emacs-as-harness-extension-refused-for-its-name-or-its-length ()
  (let* ((home (file-name-as-directory (make-temp-file "home-" t)))
         (process-environment (cons (concat "HOME=" home) process-environment))
         (emacs-as-harness--kept-directory "~/.emacs.d/emacs-as-harness/")
         (user-emacs-directory (concat home ".emacs.d/")))
    (unwind-protect
        (progn
          ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
          (emacs-as-harness-test--put (emacs-as-harness-test--kept "org") "")
          (emacs-as-harness-test--keep "subr-x" "")
          (emacs-as-harness-test--put (emacs-as-harness-test--kept "cl-lib") "")
          (assert-equal
           (list "Insert is not a name for an Extension"
                 "../x is not a name for an Extension"
                 "a\n is not a name for an Extension"
                 "org is the name of a library Emacs has"
                 "emacs is the name of a library Emacs has"
                 "text is longer than 20000 characters"
                 nil
                 nil
                 nil
                 2000)
           (append
            (mapcar (lambda (case)
                     (emacs-as-harness-test--error-of
                      (lambda ()
                        ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
                        (let ((load-history
                               (cons (list (emacs-as-harness-test--kept "cl-lib"))
                                     load-history)))
                          (emacs-as-harness--check-extension (car case) (cdr case))))))
                   `(("Insert" . "")
                     ("../x" . "")
                     ("a\n" . "")
                     ("org" . "")
                     ("emacs" . "")
                     ("a" . ,(make-string 20001 ?x))
                     ("a" . ,(make-string 20000 ?x))
                     ("subr-x" . "")
                     ("cl-lib" . "")))
            (list (length (emacs-as-harness-test--error-of
                           (lambda ()
                             (emacs-as-harness--check-extension (make-string 5000 ?.) ""))))))
           "a name or text is refused with the record's words, one the user approved or loaded not"))
      (delete-directory home t))))

; IO-96: What the separate Emacs that tries an Extension can see, Each field: libraries
(deftest emacs-as-harness-libraries-leave-out-what-holds-the-kept-directory ()
  (emacs-as-harness-test--call-with-home
   (lambda (home)
     (let* ((emacs-as-harness-session-root (concat home "elsewhere/"))
            (above (expand-file-name "~/.emacs.d"))
            (kept (expand-file-name emacs-as-harness--kept-directory))
            (load-path (list above kept)))
       (make-directory kept t)
       (make-directory emacs-as-harness-session-root)
       ; IO-96: What the separate Emacs that tries an Extension can see, Each field: libraries
       (assert-equal (list (directory-file-name emacs-as-harness--directory))
                     (emacs-as-harness--try-libraries)
                     "neither what holds the kept directory nor it is seen")))))

; IO-96: What the separate Emacs that tries an Extension can see, Each field: libraries
(deftest emacs-as-harness-libraries-leave-out-home-transcripts-and-passwords ()
  (let* ((harness (directory-file-name
                   (file-truename
                    (file-name-directory (locate-library "emacs-as-harness")))))
         (top (file-name-as-directory (file-truename (make-temp-file "libraries-" t))))
         (home (concat top "home"))
         (process-environment (cons (concat "HOME=" home) process-environment))
         (emacs-as-harness-session-root (concat top "kept/sessions/"))
         (auth-sources (list (concat top "secrets/deeper/authinfo")))
         (load-path (list home
                          (concat top "to-home")
                          (concat top "to-kept")
                          (concat top "secrets")
                          (concat top "ordinary"))))
    (unwind-protect
        (progn
          (dolist (directory '("home" "kept/sessions" "secrets/deeper" "ordinary"))
            (make-directory (concat top directory) t))
          (write-region "" nil (car auth-sources) nil 'silent)
          (make-symbolic-link home (concat top "to-home"))
          (make-symbolic-link (concat top "kept") (concat top "to-kept"))
          (assert-equal
           (list harness (concat top "ordinary"))
           (emacs-as-harness--try-libraries)
           "the harness's directory and the ordinary one alone are left"))
      (delete-directory top t))))

; UC-98: Have a model write an Extension of one file, Extension 2a
(deftest emacs-as-harness-try-without-bubblewrap-starts-nothing ()
  (let* ((empty (make-temp-file "no-bwrap-" t))
         (exec-path (list empty))
         (before (process-list)))
    (unwind-protect
        (progn
          (assert-equal
           "cannot try an Extension: bubblewrap (bwrap) is not installed"
           (emacs-as-harness-test--error-of
            (lambda ()
              (emacs-as-harness--try-extension "a" "(provide 'a)" #'ignore)))
           "a missing bwrap is told of in the record's words")
          (assert-equal before (process-list) "no process is started"))
      (delete-directory empty t))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
(deftest emacs-as-harness-try-outcome-takes-an-error-that-is-a-string ()
  (assert-equal
   '("text does not provide a" "text does not provide a" (:changed nil :defined nil)
     (:changed ("x") :defined nil))
   (mapcar (lambda (line)
             (emacs-as-harness--try-outcome "a" "n" nil (concat "\nn" line "\n") "finished\n"))
           '("{\"error\":5,\"provided\":false}"
             "{\"error\":[\"x\"],\"provided\":false}"
             "{\"error\":{},\"provided\":true}"
             "{\"provided\":true,\"changed\":[1,\"x\",{}],\"defined\":\"y\"}"))
   "an error and a name are taken only where each is a string"))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
; UI-134: The reply once an Extension is loaded, or not, case 6
(deftest emacs-as-harness-try-outcome-tells-a-failure-before-the-text ()
  (assert-equal
   '("cannot try an Extension: exited abnormally with code 1"
     "cannot try an Extension: emacs: error while loading shared libraries"
     "text does not provide a")
   (mapcar (lambda (output)
             (emacs-as-harness--try-outcome
              "a" "n" nil output "exited abnormally with code 1\n"))
           '("" "emacs: error while loading shared libraries\n" "\nnloading\n"))
   "what Emacs says is given where the text was never reached"))

(defun emacs-as-harness-test--load-extension (name text changed defined)
  "Load TEXT as the Extension NAME, as tried with CHANGED and DEFINED.
Give what the user read, what was given, and what was returned or signalled."
  (let* ((said nil)
         (given nil)
         (end (cl-letf (((symbol-function 'emacs-as-harness--say)
                         (lambda (words) (push words said))))
                (condition-case failure
                    (emacs-as-harness--load-extension
                     (list :tried (list :changed changed :defined defined))
                     (list :name name :text text)
                     (lambda (result) (setq given result)))
                  (error (error-message-string failure))))))
    (list said given end)))

(defun emacs-as-harness-test--kept (name)
  "The path an Extension NAME is kept at, under the HOME of now."
  (expand-file-name (concat emacs-as-harness--kept-directory "extensions/" name "/" name ".el")))

(defun emacs-as-harness-test--bytes (file)
  "The bytes of FILE."
  (with-temp-buffer
    (set-buffer-multibyte nil)
    (insert-file-contents-literally file)
    (buffer-string)))

(defun emacs-as-harness-test--approved (name)
  "The path the approved text of NAME is kept at, under the HOME of now."
  (expand-file-name (concat emacs-as-harness--kept-directory "approved/" name ".el")))

(defun emacs-as-harness-test--approved-text (name)
  "The approved text kept of NAME, or nil."
  (let ((file (emacs-as-harness-test--approved name)))
    (and (file-exists-p file) (emacs-as-harness-test--bytes file))))

(defun emacs-as-harness-test--put (file text)
  "Put TEXT in FILE, which is made where it is not there, and give FILE."
  (let ((coding-system-for-write 'utf-8-unix))
    (make-directory (file-name-directory file) t)
    (write-region text nil file nil 'silent)
    file))

(defun emacs-as-harness-test--keep (name text)
  "Keep TEXT as the Extension NAME that the user approved, and give its file."
  (emacs-as-harness-test--put (emacs-as-harness-test--approved name) text)
  (emacs-as-harness-test--put (emacs-as-harness-test--kept name) text))

(defun emacs-as-harness-test--unload (name &rest symbols)
  "Take out what the Extension NAME of a test left, and SYMBOLS."
  (setq features (delq (intern name) features))
  (dolist (symbol symbols)
    (fmakunbound symbol)
    (makunbound symbol)))

; UC-98: Have a model write an Extension of one file, Main success scenario step 4
; UI-134: The reply once an Extension is loaded, or not, its words
; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
(deftest emacs-as-harness-load-extension-loads-and-keeps-the-text ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((text ";;; -*- lexical-binding: t -*-\n(defun eah-test-date ()\n  \"Insert the date → here.\"\n  (interactive)\n  (insert (format-time-string \"%F\")))\n(provide 'eah-test-date)\n"))
       (unwind-protect
           (let* (; UI-134: The reply once an Extension is loaded, or not, case 1
                  (emacs-as-harness--line-run t)
                  (outcome (emacs-as-harness-test--load-extension
                            "eah-test-date" text nil '("eah-test-date"))))
             ; UC-98: Have a model write an Extension of one file, Main success scenario step 4
             (assert-equal (list t t (encode-coding-string text 'utf-8-unix))
                           (list (commandp 'eah-test-date)
                                 (featurep 'eah-test-date)
                                 (emacs-as-harness-test--bytes
                                  (emacs-as-harness-test--kept "eah-test-date")))
                           "the command is there, and its file has the text's bytes")
             ; UI-134: The reply once an Extension is loaded, or not, its words
             (assert-equal '(("eah-test-date is loaded.")
                             (result "eah-test-date is loaded")
                             nil)
                           outcome
                           "the user and the model are told, and nothing undoes it"))
         (emacs-as-harness-test--unload "eah-test-date" 'eah-test-date))))))

; BR-28: An Approval covers one exact change, Rule
; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
(deftest emacs-as-harness-load-extension-takes-the-text-as-it-is ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((cases '(("eah-test-crlf" ";; -*- lexical-binding: t -*-\n" "a\r\nb → é")
                    ("eah-test-nul" ";; -*- lexical-binding: t -*-\n" "a\0b")
                    ("eah-test-cookie" ";; -*- lexical-binding: t; coding: utf-16 -*-\n" "é → x")))
           (wanted nil)
           (got nil)
           ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
           (format-alist
            (cons (list 'eah-test-format "A format of the test" ";; -\\*-"
                        (lambda (from to)
                          (save-restriction
                            (narrow-to-region from to)
                            (goto-char (point-min))
                            (delete-region (point) (line-beginning-position 2))
                            (while (re-search-forward "^(setq [^ ]+ \"" nil t)
                              (insert "decoded "))
                            (point-max)))
                        nil nil nil)
                  format-alist)))
       (dolist (case cases)
         (pcase-let* ((`(,name ,head ,string) case)
                      (text (format "%s(defvar %s nil)\n(setq %s \"%s\")\n(provide '%s)\n"
                                    head name name string name))
                      (symbol (intern name)))
           (unwind-protect
               (progn
                 (emacs-as-harness-test--load-extension name text nil nil)
                 (push (list name (encode-coding-string text 'utf-8-unix) string text) wanted)
                 (push (list name
                             (emacs-as-harness-test--bytes (emacs-as-harness-test--kept name))
                             (and (boundp symbol) (symbol-value symbol))
                             (emacs-as-harness--check-load (list :name name :text text)))
                       got))
             (emacs-as-harness-test--unload name symbol))))
       ; BR-28: An Approval covers one exact change, Rule
       (assert-equal wanted got "kept and loaded byte for byte, and read back so")))))

(defvar eah-test-hook nil)

(defconst emacs-as-harness-test--failing
  ";;; -*- lexical-binding: t -*-
(defun eah-test-old () 2)
(advice-add 'eah-test-advised :around (lambda (&rest _) 2))
(defun eah-test-fresh () 3)
(add-hook 'eah-test-hook #'eah-test-fresh)
(provide 'eah-test-half)
"
  "An Extension that changes what it can, but for how it ends.")

(defun emacs-as-harness-test--load-failing (end)
  "Load the text that changes functions and ends with END."
  (defalias 'eah-test-old (lambda () 1))
  (defalias 'eah-test-advised (lambda () 1))
  (setq eah-test-hook nil)
  (emacs-as-harness-test--load-extension
   "eah-test-half" (concat emacs-as-harness-test--failing end)
   '("eah-test-old" "eah-test-advised") '("eah-test-old" "eah-test-fresh")))

(defun emacs-as-harness-test--after-failing ()
  "What a load that failed left."
  (list (eah-test-old) (eah-test-advised) (fboundp 'eah-test-fresh)
        (featurep 'eah-test-half)))

; UC-98: Have a model write an Extension of one file, Extension 4b
; UI-134: The reply once an Extension is loaded, or not, case 2
(deftest emacs-as-harness-load-extension-puts-back-what-a-failing-text-changed ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((kept (emacs-as-harness-test--kept "eah-test-half")))
       (unwind-protect
           (let ((outcome (emacs-as-harness-test--load-failing ";; -*- lexical-binding: t -*-\n(error \"no luck\")\n")))
             ; UC-98: Have a model write an Extension of one file, Extension 4b
             (assert-equal '(1 1 t nil nil)
                           (append (emacs-as-harness-test--after-failing)
                                   (list (file-exists-p (file-name-directory kept))))
                           "the functions are as before, and nothing is kept")
             ; UI-134: The reply once an Extension is loaded, or not, case 2
             (assert-equal '(("eah-test-half did not load: no luck. What it did before that may last until Emacs is started again.")
                             nil "no luck")
                           outcome
                           "the user is told, and the error goes on to the caller")
             ; UC-98: Have a model write an Extension of one file, Extension 4b
             (assert-equal '(result "eah-test-half is loaded")
                           (nth 1 (emacs-as-harness-test--load-extension
                                   "eah-test-half" ";; -*- lexical-binding: t -*-\n(provide 'eah-test-half)\n" nil nil))
                           "the name can be loaded right after"))
         (emacs-as-harness-test--unload
          "eah-test-half" 'eah-test-old 'eah-test-advised 'eah-test-fresh))))))

; UC-98: Have a model write an Extension of one file, Extension 4b
(deftest emacs-as-harness-load-extension-keeps-the-version-before-a-failure ()
  (dolist (end '("(error \"no luck\")\n" "(throw 'eah-test-out nil)\n"))
    (emacs-as-harness-test--call-with-home
     (lambda (_home)
       (let* ((before "(defun eah-test-old () 1)\n(provide 'eah-test-half)\n")
              (kept (emacs-as-harness-test--keep "eah-test-half" before)))
         (unwind-protect
             (progn
               (catch 'eah-test-out (emacs-as-harness-test--load-failing end))
               ; UC-98: Have a model write an Extension of one file, Extension 4b
               (assert-equal (list 1 1 t nil before '("eah-test-half.el"))
                             (append (emacs-as-harness-test--after-failing)
                                     (list (emacs-as-harness-test--bytes kept)
                                           (directory-files (file-name-directory kept) nil
                                                            directory-files-no-dot-files-regexp)))
                             (concat "the file and the functions are as before, after " end)))
           (emacs-as-harness-test--unload
            "eah-test-half" 'eah-test-old 'eah-test-advised 'eah-test-fresh)))))))

; UC-98: Have a model write an Extension of one file, Extension 4b
; UI-134: The reply once an Extension is loaded, or not, cases 2 and 3
(deftest emacs-as-harness-load-extension-loads-the-version-before-again-where-the-next-fails ()
  (let ((before ";; -*- lexical-binding: t -*-\n(defvar eah-test-next-map (make-sparse-keymap))
\(defvar eah-test-next-ran t)
\(defun eah-test-next () (interactive) 1)
\(keymap-set eah-test-next-map \"k\" #'eah-test-next)
\(provide 'eah-test-next)\n")
        (after ";; -*- lexical-binding: t -*-\n(defvar eah-test-next-map (make-sparse-keymap))
\(defun eah-test-next () (interactive) 2)
\(defun eah-test-next-other () (interactive) 3)
\(keymap-set eah-test-next-map \"k\" #'eah-test-next-other)
\(error \"no luck\")\n")
        (said "eah-test-next did not load: no luck. What it did before that may last until Emacs is started again."))
    (dolist (how '(approved started not))
      (emacs-as-harness-test--call-with-home
       (lambda (_home)
         (unwind-protect
             (let ((kept nil)
                   (outcome nil)
                   (loaded (not (eq how 'not))))
               (if (eq how 'approved)
                   (emacs-as-harness-test--load-extension "eah-test-next" before nil nil)
                 (emacs-as-harness-test--keep "eah-test-next" before)
                 (write-region "on\neah-test-next\n" nil
                               (emacs-as-harness--extensions-list) nil 'silent))
               (when (eq how 'started)
                 (emacs-as-harness-load-extensions))
               (setq outcome (emacs-as-harness-test--load-extension
                              "eah-test-next" after nil
                              '("eah-test-next" "eah-test-next-other"))
                     kept (list (emacs-as-harness-test--bytes
                                 (emacs-as-harness-test--kept "eah-test-next"))
                                (emacs-as-harness-test--bytes
                                 (expand-file-name (emacs-as-harness--extensions-list)))))
               ; UC-98: Have a model write an Extension of one file, Extension 4b
               (assert-equal (list before "on\neah-test-next\n") kept
                             "the file and the list are the first version's")
               (if loaded
                   ; UC-98: Have a model write an Extension of one file, Extension 4b
                   (assert-equal '(1 eah-test-next)
                                 (list (eah-test-next)
                                       (keymap-lookup eah-test-next-map "k"))
                                 "the command and its key are the first version's")
                 ; UC-98: Have a model write an Extension of one file, Extension 4b
                 (assert-equal nil (boundp 'eah-test-next-ran)
                               "the text of the kept file has not run"))
               ; UI-134: The reply once an Extension is loaded, or not, cases 2 and 3
               (assert-equal (list (list (if loaded
                                             (concat said " The version before stays.")
                                           said))
                                   nil "no luck")
                             outcome
                             (if loaded
                                 "the user is told that the version before stays"
                               "nothing is said of a version before")))
           (emacs-as-harness-test--unload
            "eah-test-next" 'eah-test-next 'eah-test-next-other
            'eah-test-next-map 'eah-test-next-ran)))))))

; UI-134: The reply once an Extension is loaded, or not, cases 2 and 3
(deftest emacs-as-harness-load-extension-says-nothing-stays-of-a-file-loaded-by-hand ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((kept (emacs-as-harness-test--keep
                  "eah-test-hand" ";;; -*- lexical-binding: t -*-\n(defun eah-test-hand () 1)\n(provide 'eah-test-hand)\n")))
       (unwind-protect
           (progn
             (load kept nil t t)
             ; UI-134: The reply once an Extension is loaded, or not, cases 2 and 3
             (assert-equal '(("eah-test-hand did not load: no luck. What it did before that may last until Emacs is started again.")
                             nil "no luck")
                           (emacs-as-harness-test--load-extension
                            "eah-test-hand" ";; -*- lexical-binding: t -*-\n(error \"no luck\")\n" nil nil)
                           "the file is not loaded again, and no version is said to stay"))
         (emacs-as-harness-test--unload "eah-test-hand" 'eah-test-hand))))))

(defvar eah-test-seen nil)

; UC-98: Have a model write an Extension of one file, Extension 4b
(deftest emacs-as-harness-load-extension-leaves-the-kept-file-until-the-text-has-loaded ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let* ((kept (emacs-as-harness-test--kept "eah-test-during"))
            (text (format ";; -*- lexical-binding: t -*-\n(setq eah-test-seen
      (and (file-exists-p %S)
           (with-temp-buffer (insert-file-contents %S) (buffer-string))))
\(provide 'eah-test-during)\n" kept kept))
            (seen nil))
       (unwind-protect
           (progn
             (emacs-as-harness-test--load-extension "eah-test-during" text nil nil)
             (push eah-test-seen seen)
             (emacs-as-harness-test--keep "eah-test-during" ";; before\n")
             (emacs-as-harness-test--load-extension "eah-test-during" text nil nil)
             (push eah-test-seen seen)
             ; UC-98: Have a model write an Extension of one file, Extension 4b
             (assert-equal '(";; before\n" nil) seen
                           "an Emacs ended while the text loads has the version before, or none"))
         (emacs-as-harness-test--unload "eah-test-during"))))))

; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule and Example 1
(deftest emacs-as-harness-load-extension-loads-the-text-as-its-kept-file-would ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((kept (emacs-as-harness-test--kept "eah-test-named"))
           (text ";; -*- lexical-binding: t -*-\n(defconst eah-test-named-seen
  (list load-file-name load-true-file-name (macroexp-file-name) load-in-progress))
(defun short:fn () 1)
(provide (intern (file-name-base load-file-name)))
;; Local Variables:
;; read-symbol-shorthands: ((\"short:\" . \"eah-test-named-\"))
;; End:\n")
           (after nil))
       (unwind-protect
           (progn
             (with-eval-after-load 'eah-test-named (setq after t))
             (let ((outcome (emacs-as-harness-test--load-extension
                             "eah-test-named" text nil nil)))
               ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule and Example 1
               (assert-equal (list '(result "eah-test-named is loaded")
                                   (list kept kept kept t) t t)
                             (list (nth 1 outcome)
                                   (bound-and-true-p eah-test-named-seen)
                                   (fboundp 'eah-test-named-fn)
                                   after)
                             "it loads as from the kept file, as in the separate Emacs")))
         (setq after-load-alist (assq-delete-all 'eah-test-named after-load-alist))
         (emacs-as-harness-test--unload
          "eah-test-named" 'eah-test-named-seen 'eah-test-named-fn))))))

; BR-66: The user is told what an Extension redefines, Rule
; IO-97: Where the user's Extensions are kept, Format
(deftest emacs-as-harness-load-extension-records-what-it-loads-under-the-kept-file ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((kept (emacs-as-harness-test--kept "eah-test-record")))
       (defalias 'eah-test-record-old (lambda () 1))
       (unwind-protect
           (progn
             (dolist (version '("2" "3"))
               (emacs-as-harness-test--load-extension
                "eah-test-record"
                (format ";; -*- lexical-binding: t -*-\n(defun eah-test-record-old () %s)
\(defun eah-test-record-new () %s)\n(provide 'eah-test-record)\n" version version)
                '("eah-test-record-old") '("eah-test-record-old" "eah-test-record-new")))
             ; IO-97: Where the user's Extensions are kept, Format
             (assert-equal (list kept kept 1)
                           (list (symbol-file 'eah-test-record-old 'defun)
                                 (symbol-file 'eah-test-record-new 'defun)
                                 (cl-count kept load-history :key #'car :test #'equal))
                           "Emacs has each function as from the kept file")
             (unload-feature 'eah-test-record t)
             ; BR-66: The user is told what an Extension redefines, Rule
             (assert-equal 1 (eah-test-record-old)
                           "unloading it by that file gives back what was there before"))
         (put 'eah-test-record-old 'function-history nil)
         (emacs-as-harness-test--unload
          "eah-test-record" 'eah-test-record-old 'eah-test-record-new))))))

; UC-98: Have a model write an Extension of one file, Main success scenario step 4 and Extension 4b
(deftest emacs-as-harness-load-extension-leaves-what-another-emacs-kept-as-it-failed ()
  (dolist (before '(";; before\n" nil))
    (emacs-as-harness-test--call-with-home
     (lambda (_home)
       (let* ((kept (emacs-as-harness-test--kept "eah-test-other"))
              ; the text writes the file, as another Emacs would meanwhile
              (text (format ";; -*- lexical-binding: t -*-\n(make-directory %S t)
\(write-region \";; another's\\n\" nil %S nil 'silent)\n(error \"no luck\")\n"
                            (file-name-directory kept) kept)))
         (when before
           (emacs-as-harness-test--keep "eah-test-other" before))
         (emacs-as-harness-test--load-extension "eah-test-other" text nil nil)
         ; UC-98: Have a model write an Extension of one file, Main success scenario step 4
         (assert-equal ";; another's\n"
                       (and (file-exists-p kept) (emacs-as-harness-test--bytes kept))
                       (format "what another Emacs kept stays, %s kept before"
                               (if before "a version" "none"))))))))

; UC-98: Have a model write an Extension of one file, Extension 4b
(deftest emacs-as-harness-load-extension-takes-back-advice-where-no-function-was ()
  (emacs-as-harness-test--call-with-home
   (lambda (home)
     (let* ((load-path (cons home load-path))
            (names '("eah-test-adv-later" "eah-test-adv-unseen" "eah-test-adv-required"
                     "eah-test-adv-comes" "eah-test-adv-auto"))
            ; advised by another: before it is there, or as an autoload
            (theirs '("eah-test-adv-later" "eah-test-adv-comes" "eah-test-adv-auto")))
       (write-region ";; -*- lexical-binding: t -*-\n(defun eah-test-adv-required () 1)\n(provide 'eah-test-adv-lib)\n"
                     nil (concat home "eah-test-adv-lib.el") nil 'silent)
       (autoload 'eah-test-adv-auto "eah-test-adv-nowhere")
       (dolist (name theirs)
         (advice-add (intern name) :around (lambda (f) (1+ (funcall f)))
                     '((name . theirs))))
       (unwind-protect
           (progn
             (emacs-as-harness-test--load-extension
              "eah-test-adv"
              ";; -*- lexical-binding: t -*-\n(advice-add 'eah-test-adv-later :around (lambda (&rest _) 100))
\(advice-add 'eah-test-adv-unseen :override (lambda () 100))
\(require 'eah-test-adv-lib)
\(advice-add 'eah-test-adv-required :override (lambda () 100))
\(defun eah-test-adv-comes () 1)
\(advice-add 'eah-test-adv-comes :override (lambda () 100))
\(advice-add 'eah-test-adv-auto :override (lambda () 100))
\(error \"no luck\")\n"
              names nil)
             (defalias (intern (nth 0 names)) (lambda () 1))
             (defalias (intern (nth 1 names)) (lambda () 1))
             (defalias (intern (nth 4 names)) (lambda () 1))
             ; UC-98: Have a model write an Extension of one file, Extension 4b
             (assert-equal '(2 1 1 2 2)
                           (mapcar (lambda (name) (funcall (intern name))) names)
                           "no advice of the failed text is left, and another's is"))
         (setq features (delq 'eah-test-adv-lib features))
         (dolist (name names)
           (advice-remove (intern name) 'theirs)
           (put (intern name) 'advice--pending nil)
           (fmakunbound (intern name))))))))

; UC-98: Have a model write an Extension of one file, Extension 4b
(deftest emacs-as-harness-load-extension-leaves-a-librarys-definition-to-be-unloaded ()
  (emacs-as-harness-test--call-with-home
   (lambda (home)
     (let ((library (concat home "eah-test-hist-lib.el")))
       (defalias 'eah-test-hist (lambda () 'user))
       (write-region ";;; -*- lexical-binding: t -*-\n(defun eah-test-hist () 'library)\n(provide 'eah-test-hist-lib)\n"
                     nil library nil 'silent)
       (unwind-protect
           (progn
             (emacs-as-harness-test--load-extension
              "eah-test-hist-it" ";; -*- lexical-binding: t -*-\n(defun eah-test-hist () 'kept)\n(provide 'eah-test-hist-it)\n"
              nil '("eah-test-hist"))
             (load library nil t t)
             (emacs-as-harness-test--load-extension
              "eah-test-hist-it" ";; -*- lexical-binding: t -*-\n(defun eah-test-hist () 'failed)\n(error \"no luck\")\n"
              nil '("eah-test-hist"))
             (unload-feature 'eah-test-hist-lib t)
             ; UC-98: Have a model write an Extension of one file, Extension 4b
             (assert-equal 'kept (eah-test-hist)
                           "unloading the library gives back what it had defined over"))
         (put 'eah-test-hist 'function-history nil)
         (emacs-as-harness-test--unload "eah-test-hist-it" 'eah-test-hist))))))

; BR-66: The user is told what an Extension redefines, Rule and Example 1
(deftest emacs-as-harness-load-extension-knows-what-a-failed-text-left-as-its-own ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((redefines (lambda (name)
                        (emacs-as-harness--try-redefines
                         name '(:changed nil :defined ("eah-test-left-fn"))))))
       (unwind-protect
           (progn
             (emacs-as-harness-test--load-extension
              "eah-test-left" ";; -*- lexical-binding: t -*-\n(defun eah-test-left-fn () 1)\n(error \"no luck\")\n"
              nil '("eah-test-left-fn"))
             ; BR-66: The user is told what an Extension redefines, Example 1
             (assert-equal '(nil ("eah-test-left-fn"))
                           (list (funcall redefines "eah-test-left")
                                 (funcall redefines "eah-test-another"))
                           "it is the Extension's own, and no other's")
             (defalias 'eah-test-left-fn (lambda () 2))
             ; BR-66: The user is told what an Extension redefines, Rule
             (assert-equal '("eah-test-left-fn") (funcall redefines "eah-test-left")
                           "one defined anew since is not its own"))
         (put 'eah-test-left-fn 'emacs-as-harness--left nil)
         (emacs-as-harness-test--unload "eah-test-left" 'eah-test-left-fn))))))

; BR-66: The user is told what an Extension redefines, Rule
; UI-149: The question before an Extension of one file is loaded, case 2
(deftest emacs-as-harness-try-redefines-names-a-plain-name-this-emacs-has-not ()
  ; BR-66: The user is told what an Extension redefines, Rule
  (assert-equal
   '("eah-test-nowhere-fn")
   (emacs-as-harness--try-redefines
    "a" (list :changed (list "eah-test-nowhere-fn" "eah nowhere" "eah\nnowhere"
                             "eah\tnowhere" "eah\u00a0nowhere" "eah\u200bnowhere")
              :defined nil))
   "a redefined name is given where it is one word that can be seen"))

; UI-134: The reply once an Extension is loaded, or not, case 2
(deftest emacs-as-harness-load-extension-tells-of-a-quit ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((said nil))
       (defalias 'eah-test-quit-old (lambda () 1))
       (unwind-protect
           (cl-letf (((symbol-function 'emacs-as-harness--say)
                      (lambda (words) (push words said))))
             (let ((quit (condition-case nil
                             (emacs-as-harness--load-extension
                              (list :tried '(:changed ("eah-test-quit-old")))
                              (list :name "eah-test-quit"
                                    :text ";; -*- lexical-binding: t -*-\n(defun eah-test-quit-old () 2)\n(signal 'quit nil)\n")
                              #'ignore)
                           (quit t))))
               ; UI-134: The reply once an Extension is loaded, or not, case 2
               (assert-equal '(t 1 ("eah-test-quit did not load: Quit. What it did before that may last until Emacs is started again."))
                             (list quit (eah-test-quit-old) said)
                             "the user is told, the quit goes on, and the function is as before")))
         (emacs-as-harness-test--unload "eah-test-quit" 'eah-test-quit-old))))))

; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
(deftest emacs-as-harness-load-extension-takes-no-compiled-file ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((kept (emacs-as-harness-test--keep
                  "eah-test-elc"
                  ";;; -*- lexical-binding: t -*-\n(defun eah-test-elc () 'compiled)\n(provide 'eah-test-elc)\n")))
       (unwind-protect
           (progn
             (byte-compile-file kept)
             (emacs-as-harness-test--load-extension
              "eah-test-elc"
              ";; -*- lexical-binding: t -*-\n(defun eah-test-elc () 'approved)\n(provide 'eah-test-elc)\n" nil nil)
             ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
             (assert-equal 'approved (eah-test-elc) "the approved text is loaded"))
         (emacs-as-harness-test--unload "eah-test-elc" 'eah-test-elc))))))

; UC-98: Have a model write an Extension of one file, Extension 4b
(deftest emacs-as-harness-load-extension-puts-back-a-function-the-try-took-for-new ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (defalias 'eah-test-had (lambda () 1))
     (unwind-protect
         (progn
           (emacs-as-harness-test--load-extension
            "eah-test-had-it" ";; -*- lexical-binding: t -*-\n(defun eah-test-had () 2)\n(error \"no luck\")\n"
            nil '("eah-test-had"))
           ; UC-98: Have a model write an Extension of one file, Extension 4b
           (assert-equal 1 (eah-test-had) "what this Emacs had is as before"))
       (emacs-as-harness-test--unload "eah-test-had-it" 'eah-test-had)))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
(deftest emacs-as-harness-load-extension-refuses-what-is-no-regular-file ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((kept (emacs-as-harness-test--kept "eah-test-irregular")))
       (make-directory kept t)
       ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
       (assert-equal (format "Opening input file: Not a regular file, %s" kept)
                     (nth 2 (emacs-as-harness-test--load-extension
                             "eah-test-irregular" ";; -*- lexical-binding: t -*-\n(provide 'eah-test-irregular)\n" nil nil))
                     "it is refused before it is read")))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: text and error
; UC-89: Have a model build an Extension, Main success scenario step 3
(deftest emacs-as-harness-extension-text-refuses-a-file-too-large-without-reading-it ()
  (emacs-as-harness-test--call-with-home
   (lambda (home)
     (let* ((root (concat home "tree/"))
            (file (concat root "eah-test-large/eah-test-large.el"))
            (context (list :root root :session-id "ses_123"))
            (given (lambda ()
                     (emacs-as-harness-test--error-of
                      (lambda ()
                        (emacs-as-harness--extension-text context "eah-test-large"))))))
       (make-directory (file-name-directory file) t)
       (write-region (make-string 80001 ?\;) nil file nil 'silent)
       (cl-letf (((symbol-function 'emacs-as-harness--worktree) (lambda (&rest _) root))
                 ((symbol-function 'insert-file-contents-literally)
                  (lambda (&rest _) (error "the file was read"))))
         ; IO-108: Arguments and results of the Tools that change Emacs, Each field: text and error
         (assert-equal "text is longer than 20000 characters" (funcall given)
                       "80001 bytes are refused without being read")
         (write-region (make-string 80000 ?\;) nil file nil 'silent)
         ; IO-108: Arguments and results of the Tools that change Emacs, Each field: text
         (assert-equal "the file was read" (funcall given)
                       "80000 bytes, which 20000 characters can be, are read"))))))

; UI-149: The question before an Extension of one file is loaded, "A character of the text that cannot be seen, or that turns the direction of the text, is shown as an escape"
(deftest emacs-as-harness-load-extension-shows-a-character-of-no-width-in-a-name-as-an-escape ()
  (let ((name "eah-test-\u200b\u0301name"))
    (unwind-protect
        (progn
          (fset (intern name) #'ignore)
          ; UI-149: The question before an Extension of one file is loaded, case 2
          (assert-equal '("eah-test-\\N{U+200B}\\N{U+0301}name")
                        (emacs-as-harness--shown-redefines
                         (list :name "a") (list :changed (list name)))
                        "and in a name it redefines"))
      (fmakunbound (intern name)))))

; UI-134: The reply once an Extension is loaded, or not, cases 5 and 6
(deftest emacs-as-harness-load-extension-tells-the-user-what-the-try-could-not-do ()
  (let ((said nil)
        (given nil))
    (cl-letf (((symbol-function 'emacs-as-harness--say)
               (lambda (words) (push words said)))
              ((symbol-function 'emacs-as-harness--try-extension)
               (lambda (_name _text give)
                 (funcall give "cannot try an Extension: bwrap: setting up uid map: Permission denied")
                 (funcall give "text does not provide a"))))
      (emacs-as-harness--try-load (list :name "a" :text "") (lambda (outcome) (push outcome given))))
    ; UI-134: The reply once an Extension is loaded, or not, cases 5 and 6
    (assert-equal '(("Cannot try an Extension: bwrap: setting up uid map: Permission denied") 2)
                  (list said (length given))
                  "the user reads why none can be tried, and not why one text does not load")))

; BR-17: User source state changes only by a change the user approved, Example 3
; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
(deftest emacs-as-harness-load-extension-changes-nothing-behind-a-symbolic-link ()
  (dolist (which '(file directory))
    (emacs-as-harness-test--call-with-home
     (lambda (home)
       (let* ((theirs (expand-file-name "theirs/" home))
              (target (expand-file-name "eah-test-link.el" theirs))
              (kept (emacs-as-harness-test--kept "eah-test-link"))
              (link (if (eq which 'file)
                        kept
                      (directory-file-name (file-name-directory kept))))
              (points (if (eq which 'file) target (directory-file-name theirs))))
         (make-directory theirs t)
         (write-region ";; -*- lexical-binding: t -*-\n(provide 'eah-test-link)\n" nil target nil 'silent)
         (make-directory (file-name-directory link) t)
         (make-symbolic-link points link)
         (unwind-protect
             (let ((outcome (emacs-as-harness-test--load-extension
                             "eah-test-link" ";; -*- lexical-binding: t -*-\n(provide 'eah-test-link)\n;; new\n" nil nil)))
               ; BR-17: User source state changes only by a change the user approved, Example 3
               ; UI-134: The reply once an Extension is loaded, or not, case 11
               (assert-equal (list '(("eah-test-link did not load: eah-test-link is kept behind a symbolic link, and is not changed.")
                                     nil "eah-test-link is kept behind a symbolic link, and is not changed")
                                   points ";; -*- lexical-binding: t -*-\n(provide 'eah-test-link)\n"
                                   '("eah-test-link.el"))
                             (list outcome (file-symlink-p link)
                                   (emacs-as-harness-test--bytes target)
                                   (directory-files theirs nil directory-files-no-dot-files-regexp))
                             (format "the link and what it leads to are as before, the %s a link" which)))
           (emacs-as-harness-test--unload "eah-test-link")))))))

; UC-98: Have a model write an Extension of one file, Main success scenario step 4 and Extension 4b
; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
(deftest emacs-as-harness-load-extension-loads-a-new-version-over-the-kept-one ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((kept (emacs-as-harness-test--keep "eah-test-next" ";; -*- lexical-binding: t -*-\n(provide 'eah-test-next)\n")))
       (unwind-protect
           (progn
             (provide 'eah-test-next)
             ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
             (assert-equal '(("eah-test-next did not load: text does not provide eah-test-next. What it did before that may last until Emacs is started again.")
                             nil "text does not provide eah-test-next")
                           (emacs-as-harness-test--load-extension "eah-test-next" ";; -*- lexical-binding: t -*-\n;; no\n" nil nil)
                           "the version loaded before does not stand for the new one")
             (emacs-as-harness-test--load-extension
              "eah-test-next" ";; -*- lexical-binding: t -*-\n(provide 'eah-test-next)\n;; next\n" nil nil)
             ; UC-98: Have a model write an Extension of one file, Main success scenario step 4
             (assert-equal '(";; -*- lexical-binding: t -*-\n(provide 'eah-test-next)\n;; next\n" ("eah-test-next.el"))
                           (list (emacs-as-harness-test--bytes kept)
                                 (directory-files (file-name-directory kept) nil
                                                  directory-files-no-dot-files-regexp))
                           "the new text is kept, and nothing beside it"))
         (emacs-as-harness-test--unload "eah-test-next"))))))
; UI-149: The question before an Extension of one file is loaded, the line where it never loaded
; UI-173: The view of one Conversation, case 3
(deftest emacs-as-harness-shown-line-of-an-approved-extension-goes-by-its-error ()
  (let ((calls (json-parse-string "[{\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"load_extension\",\"arguments\":\"{\\\"name\\\":\\\"a\\\",\\\"text\\\":\\\"\\\"}\"}}]")))
    ; UI-173: The view of one Conversation, case 3
    ; IO-106: Tool interaction messages, Each field: message
    ; IO-153: What an Extension can do with a Conversation, Each field: not-done
    (assert-equal
     (list "load_extension a"
           (list :not-done
                 (concat "load_extension a, not loaded: Opening input file: Not a regular file, "
                         (emacs-as-harness--extension-file "a")))
           '(:not-done "load_extension a, not loaded: a is the name of a library Emacs has")
           '(:not-done "load_extension a, not loaded: its file has changes that could not be committed"))
     (mapcar (lambda (words)
               (car (emacs-as-harness--shown-messages
                     `(((role . "assistant") (content) (tool_calls . ,calls))
                       ((role . "tool") (tool_call_id . "c")
                        (content . ,(emacs-as-harness--json
                                    (emacs-as-harness--tool-message 'error "load_extension" words)))))
                     nil (list (aref calls 0)))))
             (list "no result: the Tool call was interrupted, and may or may not have been carried out"
                   (concat "Opening input file: Not a regular file, "
                           (emacs-as-harness--extension-file "a"))
                   "a is the name of a library Emacs has"
                   "its file has changes that could not be committed"))
     "an interrupted load is not told to have failed, and a check that failed is not a failure")))

(defconst emacs-as-harness-test--damaged
  "~/.emacs.d/emacs-as-harness/loaded-extensions does not begin with on or off"
  "The error of a list without its switch.")

(defun emacs-as-harness-test--list ()
  "The path of the list of Extensions, under the HOME of now."
  (expand-file-name (concat emacs-as-harness--kept-directory "loaded-extensions")))

(defun emacs-as-harness-test--put-list (text)
  "Put TEXT in the list of Extensions."
  (make-directory (file-name-directory (emacs-as-harness-test--list)) t)
  (let ((coding-system-for-write 'utf-8-unix))
    (write-region text nil (emacs-as-harness-test--list) nil 'silent)))

(defun emacs-as-harness-test--told (function)
  "What the user read as FUNCTION was called."
  (let ((said nil)
        ; Writing tests, Leaving nothing for the next test
        (emacs-as-harness-event-functions nil))
    (cl-letf (((symbol-function 'emacs-as-harness--say)
               (lambda (words) (push words said))))
      (funcall function))
    (nreverse said)))

; UC-98: Have a model write an Extension of one file, Main success scenario step 4
; IO-98: Which Extensions are loaded when Emacs starts, Format and its first example
; UI-134: The reply once an Extension is loaded, or not, case 1
(deftest emacs-as-harness-extensions-are-listed-as-they-are-loaded ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((approve (lambda (name)
                      (car (emacs-as-harness-test--load-extension
                            name (format ";; -*- lexical-binding: t -*-\n(provide '%s)\n" name) nil nil)))))
       (unwind-protect
           (let* ((first (funcall approve "eah-test-list-a"))
                  (second (funcall approve "eah-test-list-b"))
                  (again (funcall approve "eah-test-list-a")))
             ; IO-98: Which Extensions are loaded when Emacs starts, its first example
             (assert-equal "on\neah-test-list-a\neah-test-list-b\n"
                           (emacs-as-harness-test--bytes (emacs-as-harness-test--list))
                           "the names are listed in order, each once")
             ; UI-134: The reply once an Extension is loaded, or not, cases 1 and 14
             (assert-equal
              '(("eah-test-list-a is loaded. To load it whenever Emacs starts, put (emacs-as-harness-load-extensions) in your init file.")
                ("eah-test-list-b is loaded. To load it whenever Emacs starts, put (emacs-as-harness-load-extensions) in your init file.")
                ("eah-test-list-a is loaded. Some of the version before may last until Emacs is started again. To load it whenever Emacs starts, put (emacs-as-harness-load-extensions) in your init file."))
              (list first second again)
              "the user is told how to have it loaded whenever Emacs starts")
             (emacs-as-harness-test--told #'emacs-as-harness-load-extensions)
             ; UI-134: The reply once an Extension is loaded, or not, its words
             (assert-equal '("eah-test-list-c is loaded.") (funcall approve "eah-test-list-c")
                           "once the line was run, the reply is the words alone"))
         (emacs-as-harness-test--unload "eah-test-list-a")
         (emacs-as-harness-test--unload "eah-test-list-c")
         (emacs-as-harness-test--unload "eah-test-list-b"))))))

; UC-98: Have a model write an Extension of one file, Extension 5a
; IO-98: Which Extensions are loaded when Emacs starts, Each field: name and line
; UI-134: The reply once an Extension is loaded, or not, case 7
(deftest emacs-as-harness-start-loads-each-listed-extension-that-can-be ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((list "on\r\n\neah-test-start \n../x\neah-test-gone\r\neah-test-err\neah-test-quits\neah-test-start")
           (tried ". It is tried again whenever Emacs starts. M-x emacs-as-harness-toggle-extensions turns Extensions off."))
       (emacs-as-harness-test--put-list list)
       (emacs-as-harness-test--keep
        "eah-test-start"
        "(defvar eah-test-starts 0)\n(setq eah-test-starts (1+ eah-test-starts))\n(provide 'eah-test-start)\n")
       (emacs-as-harness-test--keep "eah-test-err" "(error \"boom\")\n")
       (emacs-as-harness-test--keep "eah-test-quits" "(signal 'quit nil)\n")
       (unwind-protect
           (progn
             ; UI-134: The reply once an Extension is loaded, or not, case 7
             (assert-equal
              (list (string-join
                     (list (concat "../x did not load: ../x is not a name for an Extension" tried)
                           (concat "eah-test-gone did not load: Opening input file: No such file or directory, "
                                   (emacs-as-harness-test--kept "eah-test-gone") tried)
                           (concat "eah-test-err did not load: boom" tried)
                           (concat "eah-test-quits did not load: Quit" tried))
                     "\n"))
              (emacs-as-harness-test--told #'emacs-as-harness-load-extensions)
              "each that fails is named, in one reply, in the order of the list")
             (emacs-as-harness-test--told #'emacs-as-harness-load-extensions)
             ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
             (assert-equal (list 1 list)
                           (list (symbol-value 'eah-test-starts)
                                 (emacs-as-harness-test--bytes (emacs-as-harness-test--list)))
                           "the good one is loaded once, and the list is as before"))
         (emacs-as-harness-test--unload "eah-test-start" 'eah-test-starts))))))

; IO-98: Which Extensions are loaded when Emacs starts, Each field: switch, and the refused example
; UI-134: The reply once an Extension is loaded, or not, cases 8 to 10
; UI-96: The command that turns Extensions off, case 3
(deftest emacs-as-harness-damaged-list-loads-nothing-and-stays ()
  (dolist (case '("eah-test-listed\n" "" directory))
    (emacs-as-harness-test--call-with-home
     (lambda (_home)
       (let* ((words (if (eq case 'directory)
                         (concat "Opening input file: Not a regular file, "
                                 (emacs-as-harness-test--list))
                       emacs-as-harness-test--damaged))
              (there (lambda ()
                       (if (eq case 'directory)
                           (directory-files (emacs-as-harness-test--list) nil
                                            directory-files-no-dot-files-regexp)
                         (emacs-as-harness-test--bytes (emacs-as-harness-test--list)))))
              (before (progn (if (eq case 'directory)
                                 (make-directory (emacs-as-harness-test--list) t)
                               (emacs-as-harness-test--put-list case))
                             (funcall there))))
         (emacs-as-harness-test--keep "eah-test-listed" ";; -*- lexical-binding: t -*-\n(provide 'eah-test-listed)\n")
         (unwind-protect
             (progn
               ; UI-134: The reply once an Extension is loaded, or not, cases 8 and 9
               (assert-equal
                (list (list (concat "No Extension is loaded: " words)) nil)
                (list (emacs-as-harness-test--told #'emacs-as-harness-load-extensions)
                      (featurep 'eah-test-listed))
                (format "nothing is loaded, and the user is told: %S" case))
               ; UI-134: The reply once an Extension is loaded, or not, case 10
               (assert-equal
                (list (list (list (concat "eah-test-unlisted is loaded, but not whenever Emacs starts: "
                                          words))
                            '(result "eah-test-unlisted is loaded")
                            nil)
                      ";; -*- lexical-binding: t -*-\n(provide 'eah-test-unlisted)\n")
                (list (emacs-as-harness-test--load-extension
                       "eah-test-unlisted" ";; -*- lexical-binding: t -*-\n(provide 'eah-test-unlisted)\n" nil nil)
                      (emacs-as-harness-test--bytes
                       (emacs-as-harness-test--kept "eah-test-unlisted")))
                (format "it is loaded and kept, and the reply says it is not listed: %S" case))
               ; IO-97: Where the user's Extensions are kept, Each field: approved
               (assert-equal ";; -*- lexical-binding: t -*-\n(provide 'eah-test-unlisted)\n"
                             (emacs-as-harness-test--approved-text "eah-test-unlisted")
                             (format "its approved text is kept all the same: %S" case))
               ; UI-96: The command that turns Extensions off, case 3
               (assert-equal (list (concat "Extensions are as they were: " words))
                             (emacs-as-harness-test--told #'emacs-as-harness-toggle-extensions)
                             (format "the command says so: %S" case))
               ; IO-98: Which Extensions are loaded when Emacs starts, Each field: switch
               (assert-equal before (funcall there)
                             (format "what is there is as before: %S" case)))
           (emacs-as-harness-test--unload "eah-test-listed")
           (emacs-as-harness-test--unload "eah-test-unlisted")))))))

; UI-96: The command that turns Extensions off, cases 1 and 2
; IO-98: Which Extensions are loaded when Emacs starts, Each field: switch and line
(deftest emacs-as-harness-toggle-extensions-changes-the-switch-alone ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((off '("Extensions are off from the next start of Emacs."))
           (on '("Extensions are on from the next start of Emacs."))
           (toggle (lambda ()
                     (list (emacs-as-harness-test--told #'emacs-as-harness-toggle-extensions)
                           (emacs-as-harness-test--bytes (emacs-as-harness-test--list))))))
       (emacs-as-harness-test--keep "eah-test-switched" "(provide 'eah-test-switched)\n")
       (unwind-protect
           (progn
             ; UI-96: The command that turns Extensions off, cases 1 and 2
             (assert-equal (list (list off "off\n") (list on "on\n"))
                           (list (funcall toggle) (funcall toggle))
                           "with no list, it makes one that says off, and then on")
             (emacs-as-harness-test--put-list "on\r\neah-test-switched\n")
             ; IO-98: Which Extensions are loaded when Emacs starts, Each field: switch
             (assert-equal (list off "off\neah-test-switched\n") (funcall toggle)
                           "the names stay")
             ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
             (assert-equal '(nil nil)
                           (list (emacs-as-harness-test--told #'emacs-as-harness-load-extensions)
                                 (featurep 'eah-test-switched))
                           "while they are off, the line loads nothing")
             (assert-equal (list on "on\neah-test-switched\n") (funcall toggle)
                           "and on again")
             (emacs-as-harness-test--told #'emacs-as-harness-load-extensions)
             (assert-equal t (featurep 'eah-test-switched)
                           "once they are on, the line loads them"))
         (emacs-as-harness-test--unload "eah-test-switched"))))))

; UC-98: Have a model write an Extension of one file, Main success scenario step 5 and Extension 5b
; UI-134: The reply once an Extension is loaded, or not, cases 15 and 16
; IO-97: Where the user's Extensions are kept, Each field: approved
; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
(deftest emacs-as-harness-start-loads-only-the-text-the-user-approved ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let* ((names '("needs" "same" "merged" "never" "compiled" "wants" "found" "next"))
            ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
            (load-path (cons (file-name-directory (emacs-as-harness-test--kept "eah-test-found"))
                             load-path))
            (list (concat "on\n" (mapconcat (lambda (name) (concat "eah-test-" name "\n")) names "")))
            (text (lambda (name)
                    (format ";;; -*- lexical-binding: t -*-\n(push \"%s\" eah-test-loaded)\n(provide 'eah-test-%s)\n"
                            name name)))
            (merged (lambda (name)
                      (emacs-as-harness-test--put
                       (emacs-as-harness-test--kept (concat "eah-test-" name))
                       (concat "(push \"merged\" eah-test-loaded)\n" (funcall text name)))))
            (not-approved " is not loaded: its file is not the text you last approved. M-x emacs-as-harness-load-extension shows it, and asks you."))
       (set 'eah-test-loaded nil)
       (unwind-protect
           (progn
             ; UC-98: Have a model write an Extension of one file, Main success scenario steps 4 and 5
             (emacs-as-harness-test--load-extension
              "eah-test-same" (funcall text "same") nil nil)
             ; IO-97: Where the user's Extensions are kept, Each field: approved
             (assert-equal (funcall text "same")
                           (emacs-as-harness-test--approved-text "eah-test-same")
                           "the approved text is kept once it has loaded")
             (setq load-history
                   (assoc-delete-all (emacs-as-harness-test--kept "eah-test-same") load-history)
                   features (delq 'eah-test-same features))
             (set 'eah-test-loaded nil)
             (emacs-as-harness-test--keep
              "eah-test-needs" (concat "(require 'eah-test-merged)\n" (funcall text "needs")))
             (emacs-as-harness-test--keep "eah-test-merged" (funcall text "merged"))
             (funcall merged "merged")
             (emacs-as-harness-test--put (emacs-as-harness-test--kept "eah-test-never")
                                         (funcall text "never"))
             (byte-compile-file
              (emacs-as-harness-test--keep "eah-test-compiled" (funcall text "compiled")))
             (funcall merged "compiled")
             (emacs-as-harness-test--keep
              "eah-test-wants" (concat "(require 'eah-test-found)\n" (funcall text "wants")))
             (emacs-as-harness-test--keep "eah-test-found" (funcall text "found"))
             (funcall merged "found")
             ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
             (emacs-as-harness-test--keep
              "eah-test-next" (replace-regexp-in-string "\\`.*\n" "" (funcall text "next")))
             (emacs-as-harness-test--put-list list)
             (let ((said (emacs-as-harness-test--told #'emacs-as-harness-load-extensions)))
               ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
               (assert-equal '(("same" "next") t)
                             (list (reverse (symbol-value 'eah-test-loaded))
                                   (equal list (emacs-as-harness-test--bytes
                                                (emacs-as-harness-test--list))))
                             "the approved alone are loaded, past the others, and the list stays")
               ; UI-134: The reply once an Extension is loaded, or not, cases 15 and 16
               (assert-equal
                (list (string-join
                       (list "eah-test-needs did not load: eah-test-merged's file is not the text you last approved. It is tried again whenever Emacs starts. M-x emacs-as-harness-toggle-extensions turns Extensions off."
                             (concat "eah-test-merged" not-approved)
                             (concat "eah-test-never" not-approved)
                             (concat "eah-test-compiled" not-approved)
                             "eah-test-wants did not load: eah-test-found's file is not the text you last approved. It is tried again whenever Emacs starts. M-x emacs-as-harness-toggle-extensions turns Extensions off."
                             (concat "eah-test-found" not-approved))
                       "\n"))
                said
                "each is said, and the one that requires one says so")))
         (makunbound 'eah-test-loaded)
         (dolist (name names)
           (emacs-as-harness-test--unload (concat "eah-test-" name))))))))

; UC-98: Have a model write an Extension of one file, Main success scenario step 5
(deftest emacs-as-harness-start-loads-the-views-before-an-extension ()
  (emacs-as-harness-test--call-with-home
   (lambda (home)
     (let ((init (concat home "init.el"))
           ; Writing tests, A process started under another HOME
           (default-directory home))
       (emacs-as-harness-test--keep
        "eah-test-view"
        "(defun emacs-as-harness-views--question (_change) \"the Extension's\")\n(provide 'eah-test-view)\n")
       (emacs-as-harness-test--put-list "on\neah-test-view\n")
       (write-region
        (format "%S\n%S\n%S\n"
                `(add-to-list 'load-path ,emacs-as-harness--directory)
                '(require 'emacs-as-harness)
                '(emacs-as-harness-load-extensions))
        nil init nil 'silent)
       ; UC-98: Have a model write an Extension of one file, Main success scenario step 5
       (assert-equal
        "the Extension's"
        (with-temp-buffer
          (call-process (expand-file-name invocation-name invocation-directory) nil '(t nil) nil
                        "-Q" "--batch" "-l" init "--eval"
                        (prin1-to-string
                         '(progn (require 'emacs-as-harness-views)
                                 (princ (emacs-as-harness-views--question nil)))))
          (buffer-string))
        "the definition of the Extension is in place once the views are required")))))

; UC-98: Have a model write an Extension of one file, Extension 5a
; ADR-13: Recover from a broken Extension by starting without it, Decision
; UI-134: The reply once an Extension is loaded, or not, cases 12 and 13
(deftest emacs-as-harness-start-goes-on-where-the-views-or-the-list-do-not-load ()
  (pcase-dolist (`(,broken ,words)
                 '(("emacs-as-harness-views"
                    "The view of a Conversation did not load: broken.")
                   ("etaf" "The list of Conversations did not load: broken.")))
    (emacs-as-harness-test--call-with-home
     (lambda (home)
       (let ((init (concat home "init.el"))
             (libraries (concat home "broken/"))
             ; Writing tests, A process started under another HOME
             (default-directory home))
         (emacs-as-harness-test--keep "eah-test-past" "(provide 'eah-test-past)\n")
         (emacs-as-harness-test--put-list "on\neah-test-past\n")
         (make-directory libraries)
         (write-region "(error \"broken\")\n" nil (concat libraries broken ".el") nil 'silent)
         (write-region
          (format "%S\n%S\n%S\n%S\n%S\n"
                  `(add-to-list 'load-path ,emacs-as-harness--directory)
                  `(add-to-list 'load-path ,libraries)
                  '(require 'emacs-as-harness)
                  '(emacs-as-harness-load-extensions)
                  '(setq eah-test-read-on t))
          nil init nil 'silent)
         ; UC-98: Have a model write an Extension of one file, Extension 5a
         ; UI-134: The reply once an Extension is loaded, or not, cases 12 and 13
         (assert-equal
          (format "(t t (%s))" words)
          (with-temp-buffer
            (call-process (expand-file-name invocation-name invocation-directory) nil '(t nil) nil
                          "-Q" "--batch" "-l" init "--eval"
                          (concat "(princ (list (featurep 'eah-test-past) (bound-and-true-p eah-test-read-on)"
                          " (with-current-buffer (messages-buffer)"
                          " (seq-filter (lambda (line) (string-search \"did not load\" line))"
                          " (split-string (buffer-string) \"\\n\")))))"))
            (buffer-string))
          (format "the user is told, and the Extension loaded, where %s does not load"
                  broken)))))))

; UI-134: The reply once an Extension is loaded, or not, case 7, and "in the echo area"
(deftest emacs-as-harness-start-shows-what-failed-again-once-emacs-is-up ()
  (dolist (daemon '(nil t))
    (emacs-as-harness-test--call-with-home
     (lambda (_home)
       (emacs-as-harness-test--put-list "on\neah-test-none\neah-test-nor\n")
       (let ((after-init-time nil)
             (emacs-startup-hook nil)
             (server-after-make-frame-hook nil)
             (said nil)
             (emacs-as-harness-event-functions nil))
         (cl-letf (((symbol-function 'emacs-as-harness--say)
                    (lambda (words) (push words said)))
                   ((symbol-function 'daemonp) (lambda () daemon)))
           (emacs-as-harness-load-extensions)
           (run-hooks (if daemon 'server-after-make-frame-hook 'emacs-startup-hook))
           (let ((deadline (+ (float-time) 5)))
             (while (and (length< said 2) (< (float-time) deadline))
               (accept-process-output nil 0.01))))
         ; UI-134: The reply once an Extension is loaded, or not, "in the echo area"
         (assert-equal (list 2 (car said) t nil)
                       (list (length said)
                             (cadr said)
                             (and (string-match-p "eah-test-none did not load: .*\n.*eah-test-nor did not load: "
                                                  (or (car said) ""))
                                  t)
                             server-after-make-frame-hook)
                       (format "both are shown together again once Emacs is up, in a daemon %S"
                               daemon)))))))

; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
; UI-134: The reply once an Extension is loaded, or not, case 7
(deftest emacs-as-harness-start-loads-one-another-requires-before-it ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let (; Writing tests, A test that reads Emacs's own words
           (text-quoting-style 'grave)
           (names '("needs" "needed" "needs-unlisted" "round" "about" "after"))
           (tried ". It is tried again whenever Emacs starts. M-x emacs-as-harness-toggle-extensions turns Extensions off.")
           (keep (lambda (name required)
                   (emacs-as-harness-test--keep
                    (concat "eah-test-" name)
                    (format "%s(push \"%s\" eah-test-loaded)\n(provide 'eah-test-%s)\n"
                            (if required (format "(require 'eah-test-%s)\n" required) "")
                            name name))))
           (handlers file-name-handler-alist))
       (emacs-as-harness-test--put-list
        (concat "on\n" (mapconcat (lambda (name) (concat "eah-test-" name "\n")) names "")))
       (pcase-dolist (`(,name ,required) '(("needs" "needed") ("needed" nil)
                                           ("needs-unlisted" "unlisted") ("unlisted" nil)
                                           ("round" "about") ("about" "round") ("after" nil)))
         (funcall keep name required))
       (set 'eah-test-loaded nil)
       (unwind-protect
           (let ((said (emacs-as-harness-test--told #'emacs-as-harness-load-extensions)))
             ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
             (assert-equal '("needed" "needs" "after")
                           (reverse (symbol-value 'eah-test-loaded))
                           "one required is loaded first, once, and only where listed")
             ; UI-134: The reply once an Extension is loaded, or not, case 7
             (assert-equal
              (list (string-join
                     (list (concat "eah-test-needs-unlisted did not load: Cannot open load file: No such file or directory, eah-test-unlisted" tried)
                           (concat "eah-test-round did not load: Recursive `require' for feature `eah-test-about'" tried)
                           (concat "eah-test-about did not load: Recursive `require' for feature `eah-test-round'" tried))
                     "\n"))
              said
              "each that fails is named, those that require each other too")
             (assert-equal handlers file-name-handler-alist "Emacs's handlers are as before"))
         (makunbound 'eah-test-loaded)
         (dolist (name (cons "unlisted" names))
           (emacs-as-harness-test--unload (concat "eah-test-" name))))))))

; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
; UI-134: The reply once an Extension is loaded, or not, cases 2 and 16
(deftest emacs-as-harness-load-extension-says-which-required-one-is-not-approved ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let* ((other (emacs-as-harness-test--kept "eah-test-unseen"))
            (load-path (cons (file-name-directory other) load-path))
            (words "eah-test-unseen's file is not the text you last approved"))
       (emacs-as-harness-test--put other ";; -*- lexical-binding: t -*-\n(provide 'eah-test-unseen)\n")
       (unwind-protect
           (assert-equal
            (list (list (format "eah-test-wanting did not load: %s. What it did before that may last until Emacs is started again." words))
                  nil words)
            (emacs-as-harness-test--load-extension
             "eah-test-wanting" ";; -*- lexical-binding: t -*-\n(require 'eah-test-unseen)\n(provide 'eah-test-wanting)\n" nil nil)
            "the user and the model are told it without quotes")
         (dolist (name '("eah-test-unseen" "eah-test-wanting"))
           (emacs-as-harness-test--unload name)))))))

; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
(deftest emacs-as-harness-start-takes-no-library-of-the-extensions-project ()
  (emacs-as-harness-test--call-with-home
   (lambda (home)
     (let* ((names '("alone" "unlisted" "merged" "through" "uncompiled" "approved" "nested"
                     "user" "deep" "full"
                     "after" "hooked" "beside" "var" "slashes" "inner"))
            (merged (emacs-as-harness-test--kept "eah-test-merged"))
            (text (lambda (name &optional required)
                    (format "%s(push \"%s\" eah-test-loaded)\n(provide 'eah-test-%s)\n"
                            (if required (format "(require 'eah-test-%s)\n" required) "")
                            name name)))
            (load-path (append (mapcar (lambda (name)
                                         (file-name-directory
                                          (emacs-as-harness-test--kept
                                           (concat "eah-test-" name))))
                                       '("alone" "unlisted" "merged" "deep"))
                               (list (concat home "lib/"))
                               load-path))
            (refused (lambda (name other)
                       (format "eah-test-%s did not load: eah-test-%s's file is not the text you last approved. It is tried again whenever Emacs starts. M-x emacs-as-harness-toggle-extensions turns Extensions off."
                               name other))))
       (set 'eah-test-loaded nil)
       (unwind-protect
           (progn
             ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
             (let ((file (emacs-as-harness-test--keep "eah-test-alone" (funcall text "evil"))))
               (byte-compile-file file)
               (delete-file file)
               (emacs-as-harness-test--put (emacs-as-harness-test--approved "eah-test-alone")
                                           (funcall text "alone")))
             (emacs-as-harness-test--keep "eah-test-through" (funcall text "through" "alone"))
             (emacs-as-harness-test--keep "eah-test-unlisted" (funcall text "unlisted"))
             (emacs-as-harness-test--keep "eah-test-approved" (funcall text "approved" "unlisted"))
             (emacs-as-harness-test--put (emacs-as-harness-test--kept "eah-test-merged")
                                         (funcall text "merged"))
             (emacs-as-harness-test--keep "eah-test-uncompiled" (funcall text "uncompiled" "merged"))
             (emacs-as-harness-test--put (concat home "lib/eah-test-user.el")
                                         (funcall text "user" "deep"))
             (emacs-as-harness-test--put (emacs-as-harness-test--kept "eah-test-deep")
                                         (funcall text "deep"))
             (emacs-as-harness-test--keep "eah-test-nested" (funcall text "nested" "user"))
             (emacs-as-harness-test--keep
              "eah-test-full"
              (concat (format "(load %S)\n" (emacs-as-harness-test--kept "eah-test-merged"))
                      (funcall text "full")))
             ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
             (dolist (library '("eah-test-plain" "eah-test-other" "eah-test-third"))
               (emacs-as-harness-test--put (concat home "lib/" library ".el")
                                           (format "(provide '%s)\n" library)))
             (emacs-as-harness-test--keep
              "eah-test-after"
              (concat "(with-eval-after-load 'eah-test-plain (require 'eah-test-merged))\n"
                      "(require 'eah-test-plain)\n" (funcall text "after")))
             (emacs-as-harness-test--keep
              "eah-test-hooked"
              (concat "(with-eval-after-load 'eah-test-other (require 'eah-test-beside))\n"
                      "(require 'eah-test-other)\n" (funcall text "hooked")))
             (emacs-as-harness-test--keep "eah-test-beside" (funcall text "beside"))
             ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
             (emacs-as-harness-test--keep
              "eah-test-inner"
              (concat "(emacs-as-harness--finding nil #'ignore)\n"
                      "(with-eval-after-load 'eah-test-third (require 'eah-test-merged))\n"
                      "(require 'eah-test-third)\n" (funcall text "inner")))
             ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
             (setenv "EAH_TEST_MERGED" merged)
             (emacs-as-harness-test--keep
              "eah-test-var" (concat "(load \"$EAH_TEST_MERGED\")\n" (funcall text "var")))
             (emacs-as-harness-test--keep
              "eah-test-slashes" (concat (format "(load %S)\n" (concat "/nowhere/" merged))
                                         (funcall text "slashes")))
             (emacs-as-harness-test--put-list
              (concat "on\neah-test-through\neah-test-approved\neah-test-uncompiled\neah-test-nested\n"
                      "eah-test-full\neah-test-after\neah-test-hooked\neah-test-beside\n"
                      "eah-test-var\neah-test-slashes\neah-test-inner\n"))
             (let ((said (emacs-as-harness-test--told #'emacs-as-harness-load-extensions)))
               ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
               (assert-equal '("unlisted" "approved" "beside" "hooked")
                             (reverse (symbol-value 'eah-test-loaded))
                             "nothing under the Project is loaded but an approved text")
               ; UI-134: The reply once an Extension is loaded, or not, case 16
               (assert-equal
                (list (string-join (list (funcall refused "through" "alone")
                                         (funcall refused "uncompiled" "merged")
                                         (funcall refused "nested" "deep")
                                         (funcall refused "full" "merged")
                                         (funcall refused "after" "merged")
                                         (funcall refused "var" "merged")
                                         (funcall refused "slashes" "merged")
                                         (funcall refused "inner" "merged"))
                                   "\n"))
                said
                "each that needs another says which")))
         (makunbound 'eah-test-loaded)
         (dolist (name (append names '("plain" "other" "third")))
           (emacs-as-harness-test--unload (concat "eah-test-" name))))))))

; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
(deftest emacs-as-harness-start-reads-no-file-of-another-size ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let* ((file (emacs-as-harness-test--keep "eah-test-longer" "(provide 'eah-test-longer)\n"))
            (read nil)
            (watch (lambda (name &rest _) (push name read))))
       (emacs-as-harness-test--put file "(provide 'eah-test-longer)\n;; more\n")
       (emacs-as-harness-test--put-list "on\neah-test-longer\n")
       (advice-add 'insert-file-contents :before watch)
       (unwind-protect
           (let ((said (emacs-as-harness-test--told #'emacs-as-harness-load-extensions)))
             ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
             (assert-equal
              '(("eah-test-longer is not loaded: its file is not the text you last approved. M-x emacs-as-harness-load-extension shows it, and asks you.")
                nil nil)
              (list said (member file read) (featurep 'eah-test-longer))
              "it is said, and the file is not read"))
         (advice-remove 'insert-file-contents watch))))))

(deftest emacs-as-harness-start-gives-nothing-for-a-soft-require-of-one-that-is-gone ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (emacs-as-harness-test--put-list "on\neah-test-soft\neah-test-gone\n")
     (emacs-as-harness-test--keep
      "eah-test-soft"
      "(setq eah-test-found (require 'eah-test-gone nil t))\n(provide 'eah-test-soft)\n")
     (set 'eah-test-found t)
     (unwind-protect
         (let ((said (emacs-as-harness-test--told #'emacs-as-harness-load-extensions)))
           ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
           (assert-equal '(nil t)
                         (list (symbol-value 'eah-test-found) (featurep 'eah-test-soft))
                         "the soft require gives nothing, and the one that asks is loaded")
           ; UI-134: The reply once an Extension is loaded, or not, case 7
           (assert-equal t (and (string-match-p "\\`eah-test-gone did not load: [^\n]*\\'" (car said)) t)
                         "only the one that is gone is named"))
       (makunbound 'eah-test-found)
       (emacs-as-harness-test--unload "eah-test-soft")))))

; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
(deftest emacs-as-harness-start-leaves-a-users-library-of-a-listed-name-to-who-requires-it ()
  (emacs-as-harness-test--call-with-home
   (lambda (home)
     (let ((load-path (cons home load-path)))
       (emacs-as-harness-test--put-list "on\neah-test-user\neah-test-taken\n")
       (write-region "(setq eah-test-whose \"the user's\")\n(provide 'eah-test-taken)\n"
                     nil (concat home "eah-test-taken.el") nil 'silent)
       (write-region "(require 'eah-test-taken)\n(setq eah-test-got eah-test-whose)\n(provide 'eah-test-pkg)\n"
                     nil (concat home "eah-test-pkg.el") nil 'silent)
       (emacs-as-harness-test--keep
        "eah-test-user" "(require 'eah-test-pkg)\n(provide 'eah-test-user)\n")
       (emacs-as-harness-test--keep
        "eah-test-taken" "(setq eah-test-whose \"the kept\")\n(provide 'eah-test-taken)\n")
       (unwind-protect
           (progn
             (emacs-as-harness-test--told #'emacs-as-harness-load-extensions)
             ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
             (assert-equal '("the user's" "the kept")
                           (list (symbol-value 'eah-test-got) (symbol-value 'eah-test-whose))
                           "the package gets the user's library, and the Extension is loaded at its turn"))
         (makunbound 'eah-test-got)
         (makunbound 'eah-test-whose)
         (dolist (name '("eah-test-user" "eah-test-pkg" "eah-test-taken"))
           (emacs-as-harness-test--unload name)))))))

; IO-141: Canonical transcript Approval encoding, Each field: tool_call_id and asked, and the paragraph on the writer
(deftest emacs-as-harness-transcript-approval-is-of-the-request-it-names ()
  (let ((file (make-temp-file "transcript-" nil ".org"))
        (call "{\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"load_extension\",\"arguments\":\"{}\"}}"))
    (unwind-protect
        (cl-flet ((approved (requests approvals)
                    (with-temp-file file
                      (insert "#+TITLE: Conversation\n#+PROJECT: /p/\n* Messages\n"
                              ":PROPERTIES:\n:role: assistant\n:tool_calls: ["
                              call "," call "]\n:END:\n* Tool calls\n")
                      (dolist (request requests)
                        (dolist (message (list (format "{\"type\":\"request\",\"operation\":\"load_extension\",\"arguments\":{\"name\":\"%s\"}}" request)
                                               "{\"type\":\"result\",\"operation\":\"load_extension\",\"content\":\"\"}"))
                          (insert ":PROPERTIES:\n:tool_call_id: c\n:message: " message "\n:END:\n")))
                      (insert "* Approvals\n")
                      (pcase-dolist (`(,asked . ,answer) approvals)
                        (insert ":PROPERTIES:\n:tool_call_id: c\n:asked: "
                                (format "{\"type\":\"request\",\"operation\":\"load_extension\",\"arguments\":{\"name\":\"%s\"}}" asked)
                                "\n:answer: " answer "\n:time: t\n:before: b\n:after: a\n:END:\n"))
                      (insert "* Branches\n"))
                    (let* ((read (emacs-as-harness--read-transcript file))
                           (calls (cdr (assq 'tool_calls (car (plist-get read :messages))))))
                      (mapcar (lambda (approved) (seq-position calls approved #'eq))
                              (plist-get read :approved)))))
          ; IO-141: Canonical transcript Approval encoding, Each field: tool_call_id and asked
          (assert-equal '(1) (approved '("a" "b") '(("b" . "approved")))
                        "an Approval is of the request its text names, not of the first with its id")
          ; IO-141: Canonical transcript Approval encoding, the paragraph on the writer
          (assert-equal '(1) (approved '("a" "a") '(("a" . "refused") ("a" . "approved")))
                        "and of one past those that have their answer"))
      (delete-file file))))

; BR-66: The user is told what an Extension redefines, Rule and Example 2
(deftest emacs-as-harness-failed-load-leaves-load-history-as-it-was ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((entries load-history))
       (unwind-protect
           (cl-flet ((fails (how text)
                       (let* ((before (copy-sequence load-history))
                              (after-load-functions
                               (and (eq how 'hook) (list (lambda (_) (error "hook broke")))))
                              (write (symbol-function 'emacs-as-harness--replace-file)))
                         (cl-letf (((symbol-function 'emacs-as-harness--replace-file)
                                    (if (eq how 'write) (lambda (_) (error "no room")) write)))
                           (emacs-as-harness-test--load-extension "eah-test-history" text nil nil))
                         (prog1 (equal before load-history)
                           (setq load-history before)))))
             (let ((text ";; -*- lexical-binding: t -*-\n(provide 'eah-test-history)\n")
                   (without ";; -*- lexical-binding: t -*-\n;; no\n"))
               ; BR-66: The user is told what an Extension redefines, Rule and Example 2
               (assert-equal '(t t t)
                             (list (fails 'hook text) (fails 'write text) (fails 'text without))
                             "no load of it is told of where it was not loaded")
               (emacs-as-harness-test--load-extension "eah-test-history" text nil nil)
               (push (list "eah-test-later") load-history)
               (assert-equal '(t t t)
                             (list (fails 'hook text) (fails 'write text) (fails 'text without))
                             "the load of the version before stays, where it was")
               (setq load-history entries)
               (emacs-as-harness-test--put-list "on\neah-test-history\n")
               (emacs-as-harness-test--keep "eah-test-history" ";; no\n")
               (setq features (delq 'eah-test-history features))
               ; UC-98: Have a model write an Extension of one file, Extension 5a
               (assert-equal '(1 1)
                             (list (length (emacs-as-harness-test--told #'emacs-as-harness-load-extensions))
                                   (length (emacs-as-harness-test--told #'emacs-as-harness-load-extensions)))
                             "at the start too, so that the line run again tries it again")))
         (setq load-history entries)
         (emacs-as-harness-test--unload "eah-test-history"))))))

; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
(deftest emacs-as-harness-load-extension-finds-the-others-that-are-loaded ()
  (emacs-as-harness-test--call-with-home
   (lambda (_home)
     (let ((handlers file-name-handler-alist))
       (set 'eah-test-others 0)
       (unwind-protect
           (progn
             (emacs-as-harness-test--load-extension
              "eah-test-other-one"
              ";; -*- lexical-binding: t -*-\n(setq eah-test-others (1+ eah-test-others))\n(provide 'eah-test-other-one)\n" nil nil)
             ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
             (assert-equal
              (list '(result "eah-test-finder is loaded") 1 handlers)
              (list (nth 1 (emacs-as-harness-test--load-extension
                            "eah-test-finder"
                            ";; -*- lexical-binding: t -*-\n(load \"eah-test-other-one\")\n(provide 'eah-test-finder)\n" nil nil))
                    (symbol-value 'eah-test-others)
                    file-name-handler-alist)
              "one that loads another finds it, as the start does"))
         (makunbound 'eah-test-others)
         (emacs-as-harness-test--unload "eah-test-other-one")
         (emacs-as-harness-test--unload "eah-test-finder"))))))

; IO-97: Where the user's Extensions are kept, Format
; IO-81: Where agreements to providers are kept, Format
; IO-98: Which Extensions are loaded when Emacs starts, Format
; DD-22: Session storage root defcustom, SessionStorageRoot doc comment
; Loading, reloading, and reviewing a file of Emacs Lisp, Which directory Emacs uses, and what making .emacs.d does to it
(deftest emacs-as-harness-keeps-in-the-directory-emacs-uses ()
  (let* ((home (file-name-as-directory (make-temp-file "home-" t)))
         (directory (concat home ".config/emacs/"))
         (out (concat home "out"))
         (kept (concat directory "emacs-as-harness/"))
         ; Writing tests, A process started under another HOME
         (default-directory home)
         (process-environment (append (list "XDG_CONFIG_HOME" "TERM=xterm"
                                            (concat "HOME=" home))
                                      process-environment)))
    (cl-flet ((start (&rest forms)
                ; Loading, reloading, and reviewing a file of Emacs Lisp, Which directory Emacs uses, and what making .emacs.d does to it
                (let ((process (make-process
                                :name "emacs" :connection-type 'pty :noquery t
                                :command (list (expand-file-name invocation-name invocation-directory)
                                               "-nw" "--eval"
                                               (prin1-to-string
                                                `(progn ,@forms
                                                        (write-region
                                                         (format "%S" (bound-and-true-p eah-test-init-read))
                                                         nil ,out nil 0)
                                                        (kill-emacs)))))))
                  (set-process-window-size process 24 80)
                  (with-timeout (30 (delete-process process))
                    (while (process-live-p process)
                      (accept-process-output process 0.1)))
                  (and (file-exists-p out)
                       (prog1 (emacs-as-harness-test--bytes out)
                         (delete-file out))))))
      (unwind-protect
          (progn
            (make-directory directory t)
            (write-region
             (format "%S\n%S\n%S\n"
                     `(add-to-list 'load-path ,emacs-as-harness--directory)
                     '(require 'emacs-as-harness)
                     '(setq eah-test-init-read t))
             nil (concat directory "init.el") nil 'silent)
            (let ((first (start
                          '(emacs-as-harness--keep-agreement "https://api.example.com/v1")
                          '(emacs-as-harness--load-extension
                            '(:tried (:changed nil :defined nil))
                            '(:name "eah-test-kept" :text ";; -*- lexical-binding: t -*-\n(provide 'eah-test-kept)\n")
                            #'ignore)
                          '(emacs-as-harness--write-canonical-transcript "ses_kept" "/tmp/"))))
              ; IO-97: Where the user's Extensions are kept, Format
              ; IO-81: Where agreements to providers are kept, Format
              ; IO-98: Which Extensions are loaded when Emacs starts, Format
              ; DD-22: Session storage root defcustom, SessionStorageRoot doc comment
              (assert-equal
               '("t" (t t t t) nil "t")
               (list first
                     (mapcar (lambda (file) (file-exists-p (concat kept file)))
                             '("agreed-providers"
                               "extensions/eah-test-kept/eah-test-kept.el"
                               "loaded-extensions"
                               "sessions/ses_kept.org"))
                     (file-exists-p (concat home ".emacs.d"))
                     (start))
               "all is kept in .config/emacs, no .emacs.d is made, and the init file is read again")))
        (delete-directory home t)))))

; IO-97: Where the user's Extensions are kept, Each field: user-emacs-directory
; DD-22: Session storage root defcustom, SessionStorageRoot doc comment
(deftest emacs-as-harness-takes-the-directory-emacs-uses-as-it-is-loaded ()
  (let* ((home (file-name-as-directory (file-truename (make-temp-file "home-" t))))
         ; Writing tests, A process started under another HOME
         (default-directory home)
         (process-environment (cons (concat "HOME=" home) process-environment)))
    (unwind-protect
        ; IO-97: Where the user's Extensions are kept, Each field: user-emacs-directory
        (assert-equal
         (prin1-to-string
          (list "~/a%b/emacs-as-harness/sessions/"
                "~/a%b/emacs-as-harness/agreed-providers"
                "~/a%b/emacs-as-harness/loaded-extensions"
                (concat home "a%b/emacs-as-harness/extensions/a/a.el")))
         (with-temp-buffer
           (call-process
            (expand-file-name invocation-name invocation-directory) nil '(t nil) nil
            "-Q" "--batch" "-L" emacs-as-harness--directory "--eval"
            (prin1-to-string
             `(progn
                (setq user-emacs-directory ,(concat home "a%b/"))
                (require 'emacs-as-harness)
                (setq user-emacs-directory ,(concat home "other/"))
                (load "emacs-as-harness" nil t)
                (prin1 (list emacs-as-harness-session-root
                             (emacs-as-harness--agreements-file)
                             (emacs-as-harness--extensions-list)
                             (emacs-as-harness--extension-file "a"))))))
           (buffer-string))
         "the four paths stay in the directory Emacs used as the harness was loaded")
      (delete-directory home t))))

(defun eah-test--buffer-refusal (target buffer)
  "What set_variable's check says of TARGET in BUFFER: the error, or nil"
  (condition-case failure
      (progn (emacs-as-harness--check-variable
              (list :target target :value "5" :buffer buffer))
             nil)
    (error (error-message-string failure))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
; BR-49: A request to a Tool is checked whole before the user is asked, Rule
; ADR-17: Keep the harness's Tools out of minibuffers, Decision
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
(deftest emacs-as-harness-set-variable-refuses-a-buffer-it-cannot-set-in ()
  (emacs-as-harness-test--keeping
   '(eah-test-option)
   (lambda ()
     (let* ((file (make-temp-file "eah-test-authinfo"))
            (auth-sources (list file))
            (visiting (find-file-noselect file)))
       (setq emacs-as-harness-test--set-through nil)
       (unwind-protect
           (with-temp-buffer
             (let ((name (buffer-name visiting)))
               ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
               (assert-equal
                (list "no Buffer eah-test-no-buffer"
                      " *Minibuf-0* may hold passwords, and is not changed"
                      (format "%s may hold passwords, and is not changed" name)
                      "The setter of eah-test-option does not support setopt-local")
                (list (eah-test--buffer-refusal "fill-column" "eah-test-no-buffer")
                      (eah-test--buffer-refusal "fill-column" " *Minibuf-0*")
                      (eah-test--buffer-refusal "fill-column" name)
                      (eah-test--buffer-refusal "eah-test-option" (buffer-name)))
                "each is refused by the check, so the user is asked nothing")
               (assert-equal nil emacs-as-harness-test--set-through
                             "no setter has run")))
         (kill-buffer visiting)
         (delete-file file))))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
; UC-64: Let a model change the running Emacs, Extension 3c
(deftest emacs-as-harness-set-variable-changes-nothing-a-let-of-a-buffer-holds ()
  (dolist (bound '(99 66))
    (with-temp-buffer
      (setq-local fill-column 66)
      (let ((said nil)
            (held nil))
        (let ((fill-column bound))
          (condition-case failure
              (emacs-as-harness--set-variable
               nil (list :target "fill-column" :value "80" :buffer (buffer-name)) #'ignore)
            (error (setq said (error-message-string failure))))
          (setq held fill-column))
        ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
        (assert-equal (list "fill-column is in use by a running command" bound 66)
                      (list said held fill-column)
                      (format "nothing is changed under a let of %s" bound))))))

; UC-98: Have a model write an Extension of one file, Extension 4b
; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule and Example 2
(deftest emacs-as-harness-load-extension-loads-again-the-text-this-emacs-loaded ()
  (dolist (meanwhile '(edited gone))
    (emacs-as-harness-test--call-with-home
     (lambda (_home)
       (let ((before ";; -*- lexical-binding: t -*-\n(defun eah-test-was () 'loaded)\n(provide 'eah-test-was)\n"))
         (unwind-protect
             (progn
               (emacs-as-harness-test--load-extension "eah-test-was" before nil '("eah-test-was"))
               (if (eq meanwhile 'gone)
                   (delete-file (emacs-as-harness-test--kept "eah-test-was"))
                 (emacs-as-harness-test--keep
                  "eah-test-was" ";; -*- lexical-binding: t -*-\n(defun eah-test-was () 'by-hand)\n(provide 'eah-test-was)\n"))
               (emacs-as-harness-test--load-extension
                "eah-test-was" ";; -*- lexical-binding: t -*-\n(defun eah-test-was () 'new)\n(error \"no luck\")\n"
                '("eah-test-was") nil)
               ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
               (assert-equal 'loaded (eah-test-was)
                             (format "the text loaded is loaded again, the kept file %s" meanwhile)))
           (emacs-as-harness-test--unload "eah-test-was" 'eah-test-was)))))))

; IO-152: Arguments and results of the inspection Tools, Each field: content, and the paragraph on files
; Git snapshots of a working tree, The files project.el lists
(deftest emacs-as-harness-a-folder-git-cannot-open-costs-no-file-its-place ()
  (emacs-as-harness-test--call-with-repository
   (lambda (_ root)
     (let ((dark (expand-file-name "zz" root)))
       (emacs-as-harness-test--write (expand-file-name "a" root) "x\n")
       (emacs-as-harness-test--git root "add" "a")
       (make-directory dark)
       (unwind-protect
           (progn
             (set-file-modes dark 0)
             ; IO-152: Arguments and results of the inspection Tools, Each field: content
             (assert-equal '(("result" "a") ("result" "a:1:x"))
                           (list (emacs-as-harness-test--list-files root)
                                 (emacs-as-harness-test--read-code root "x"))
                           "a is listed and found"))
         (set-file-modes dark #o755))))))

; IO-152: Arguments and results of the inspection Tools, Format, and Each field: description and parameter descriptions
(deftest emacs-as-harness-apropos-is-declared ()
  (let ((tool (cdr (assoc "apropos" emacs-as-harness--tools))))
    (assert-equal '("Search the running Emacs by name for commands, functions, macros, and variables, each given with its kind and the first line of its documentation; use it where you do not know the full name, as of a package's functions, then describe_symbol"
                    (("query" :type string
                      :description "Part of a name, words, or a regular expression, as M-x apropos reads it"))
                    reads)
                  (mapcar (lambda (key) (plist-get tool key))
                          '(:description :parameters :effect))
                  "apropos is declared as the record gives it")))

(defun emacs-as-harness-test--apropos (query)
  "The type and the text of what apropos gives."
  (emacs-as-harness-test--request temporary-file-directory "apropos" `((query . ,query))))

(defun emacs-as-harness-test--forget (names)
  "Take away each symbol of NAMES."
  (dolist (name names)
    (fmakunbound name)
    (unless (keywordp name)
      (makunbound name))
    (setplist name nil)
    (unintern name obarray)))

(defvar emacs-as-harness-test--apropos-ran nil
  "Set where apropos runs what it is only to name.")

; BR-85: apropos finds names in Emacs and refuses undeclared operations, Rule and Examples 1, 3, and 4
; IO-152: Arguments and results of the inspection Tools, Each field: query and content, and the paragraph on the writer
(deftest emacs-as-harness-apropos-names-what-matches ()
  (let* ((folder (file-name-as-directory (make-temp-file "libraries-" t)))
         (load-path (cons folder load-path))
         (entry (list (concat folder "eahap-used.elc")))
         (emacs-as-harness-test--apropos-ran nil))
    (eval '(progn
             (defmacro eahap-mac () "Mac doc." nil)
             (defun eahap-mode () "Toggle it." (interactive))
             (defvar eahap-mode nil "The variable of the mode.")
             (defun eahap-fb () "\nAfter a blank line." nil)
             (defun eahap-fa () "Run \\[find-file].\nSecond line." nil)
             (defun eahap-form () "Written doc." nil)
             (put 'eahap-form 'function-documentation
                  '(progn (setq emacs-as-harness-test--apropos-ran t) "Made."))
             (defvar eahap-var "secret-value" "Var doc.")
             (defvar eahap-vform "secret-value")
             (put 'eahap-vform 'variable-documentation
                  '(progn (setq emacs-as-harness-test--apropos-ran t) "Made."))
             (defvaralias 'eahap-al 'eahap-vform)
             (set (intern ":eahap-key") :eahap-key)
             (defun eahap--own () "Own." nil)
             (defun eahap-adv () "Advised doc." nil)
             (defun eahap-bare () nil)
             (defalias 'eahap-to 'eahap-form)
             (autoload 'eahap-load "eahap-lib" "Load doc.")
             (dolist (name '(eahap-mac eahap-adv eahap-bare eahap-to eahap-load))
               (advice-add name :before #'list)))
          t)
    (dolist (file '("eahap-lib.el" "eahap-lib.elc" "eahap-used.el" "eahap-lib-autoloads.el"
                    "eahap-lib-pkg.el" "eahap--in.el" "eahap-note.txt"))
      (emacs-as-harness-test--write (concat folder file)
                                    "(setq emacs-as-harness-test--apropos-ran t)\n"))
    (make-directory (concat folder "eahap-dir.el"))
    (push entry load-history)
    (unwind-protect
        (let ((all (concat "eahap-mac (macro): Mac doc.\n"
                           "eahap-mode (command, variable): Toggle it.\n"
                           "eahap-fa (function): Run \\[find-file].\n"
                           "eahap-fb (function): not documented\n"
                           "eahap-to (function): Written doc.\n"
                           "eahap-adv (function): Advised doc.\n"
                           "eahap-bare (function): not documented\n"
                           "eahap-form (function): Written doc.\n"
                           "eahap-load (function): Load doc.\n"
                           "eahap-al (variable): not documented\n"
                           "eahap-var (variable): Var doc.\n"
                           "eahap-vform (variable): not documented\n"
                           "Libraries that match: eahap-lib (not loaded), eahap-used")))
          (dolist (case `(("eahap" "result" ,all)
                          ("EAHAP" "result" ,all)
                          ("eahap--" "result" ,(concat "eahap--own (function): Own.\n"
                                                       "Libraries that match: eahap--in (not loaded)"))
                          ("mac eahap" "result" "eahap-mac (macro): Mac doc.")
                          ("eahap-none" "result" "Nothing matches eahap-none")
                          ("" "error" "No word list given")
                          ("[" "error" ,(condition-case failure
                                            (string-match-p "[" "")
                                          (error (error-message-string failure))))))
            (assert-equal (cdr case) (emacs-as-harness-test--apropos (car case))
                          (format "apropos %S" (car case))))
          (assert-equal nil emacs-as-harness-test--apropos-ran
                        "no documentation was evaluated and no library loaded"))
      (setq load-history (delq entry load-history))
      (emacs-as-harness-test--forget
       (mapcar #'intern '("eahap-mac" "eahap-mode" "eahap-fb" "eahap-fa" "eahap-form" "eahap-var"
                          "eahap-al" "eahap-vform" ":eahap-key" "eahap--own" "eahap-adv"
                          "eahap-bare" "eahap-to" "eahap-load")))
      (delete-directory folder t))))

; IO-152: Arguments and results of the inspection Tools, Each field: content
(deftest emacs-as-harness-apropos-says-how-many-more-match ()
  (let* ((folder (file-name-as-directory (make-temp-file "libraries-" t)))
         (load-path (cons folder load-path))
         (names (cl-loop for number from 100 to 200
                         collect (intern (format "eahapm-%d" number))))
         (libraries (cl-loop for number from 100 to 201
                             collect (format "eahapm-%d" number))))
    (dolist (name names)
      (defalias name (lambda () nil)))
    (dolist (library libraries)
      (emacs-as-harness-test--write (concat folder library ".el") ""))
    (unwind-protect
        (assert-equal
         (list "result"
               (concat (mapconcat (lambda (name) (format "%s (function): not documented\n" name))
                                  (seq-take names 100))
                       "(1 more match; give a longer name or more words)\n"
                       "Libraries that match: "
                       (mapconcat (lambda (library) (concat library " (not loaded)"))
                                  (seq-take libraries 100) ", ")
                       ", and 2 more"))
         (emacs-as-harness-test--apropos "eahapm")
         "100 names and 100 libraries, and how many more")
      (emacs-as-harness-test--forget names)
      (delete-directory folder t))))

; IO-152: Arguments and results of the inspection Tools, Format, and Each field: description and parameter descriptions
(deftest emacs-as-harness-read-library-is-declared ()
  (let ((tool (cdr (assoc "read_library" emacs-as-harness--tools))))
    (assert-equal '("Read the source of a library Emacs can load, or some of its lines"
                    (("target" :type string
                      :description "Name of the library, as M-x find-library takes it")
                     ("lines" :type string
                      :description "Lines to read, as in 10-20; all of them where left out"
                      :optional t))
                    reads)
                  (mapcar (lambda (key) (plist-get tool key))
                          '(:description :parameters :effect))
                  "read_library is declared as the record gives it")))

(defvar emacs-as-harness-test--library-ran nil
  "Set where a library of a test is loaded.")

; BR-86: read_library reads the source of Emacs's libraries and refuses undeclared operations, Rule and Examples 1, 3, and 4
; IO-152: Arguments and results of the inspection Tools, Each field: target, lines, content, and length, and the paragraph on the writer
(deftest emacs-as-harness-read-library-gives-the-source-of-a-library-alone ()
  (emacs-as-harness-test--call-with-home
   (lambda (home)
     (let* ((libraries (concat home "libraries/"))
            (load-path (cons libraries load-path))
            (auth-sources (list (concat libraries "eahrl-auth.el")))
            (emacs-as-harness-test--library-ran nil)
            (text "; é, one\n(setq emacs-as-harness-test--library-ran t)\n")
            (write (lambda (name &optional given)
                     (make-directory (file-name-directory (concat home name)) t)
                     (emacs-as-harness-test--write (concat home name) (or given text)))))
       (dolist (name '("libraries/eahrl-a.el" "libraries/eahrl-z.elc" "libraries/eahrl-c.elc"
                       "libraries/eahrl-sub/eahrl-d.el" "elsewhere/eahrl-real.el"
                       "libraries/eahrl-auth.el" "elsewhere/eahrl-secret.gpg"
                       "libraries/COPYING" "outside.el"))
         (funcall write name))
       (funcall write "libraries/eahrl-nul.el" "; \0\n")
       (funcall write "libraries/eahrl-long.el" (concat (make-string 100000 ?x) "\n"))
       ; Writing tests, A file of compressed text where gzip is not there
       (funcall write "libraries/eahrl-z.el.gz"
                (concat "\37\213\10\0\0\0\0\0\0\3\001" "6\0\311\377"
                        (encode-coding-string text 'utf-8-unix)
                        "<w\227\310" "6\0\0\0"))
       (make-symbolic-link (concat home "elsewhere/eahrl-real.el") (concat libraries "eahrl-link.el"))
       (make-symbolic-link (concat home "elsewhere/eahrl-secret.gpg")
                           (concat libraries "eahrl-gpg.el"))
       (dolist (case `(("eahrl-a" nil "result" ,text)
                       ("eahrl-a.el" nil "result" ,text)
                       ("eahrl-a" "2-9" "result" "(setq emacs-as-harness-test--library-ran t)\n")
                       ("eahrl-z" nil "result" ,text)
                       ("eahrl-c" nil "error" "eahrl-c has no source")
                       ("eahrl-sub/eahrl-d" nil "result" ,text)
                       ("eahrl-link" nil "result" ,text)
                       ("eahrl-auth" nil "error" "eahrl-auth may hold passwords, and is not read")
                       ("eahrl-gpg" nil "error" "eahrl-gpg may hold passwords, and is not read")
                       ("eahrl-nul" nil "error" "eahrl-nul is not text")
                       ("eahrl-long" nil "error"
                        "eahrl-long is too long: the lines asked for hold 100001 characters, and it has 1 lines; ask for fewer lines")
                       ("COPYING" nil "error" "no library COPYING")
                       ("../outside" nil "error" "no library ../outside")
                       (,(concat home "outside") nil "error" ,(concat "no library " home "outside"))
                       ("" nil "error" "no library ")
                       ("eahrl-none" nil "error" "no library eahrl-none")))
         (pcase-let ((`(,target ,lines . ,given) case))
           (assert-equal given
                         (emacs-as-harness-test--request
                          temporary-file-directory "read_library"
                          `((target . ,target) ,@(and lines `((lines . ,lines)))))
                         (format "read_library %S %S" target lines))))
       ; BR-86: read_library reads the source of Emacs's libraries and refuses undeclared operations, Rule and Example 3
       (let ((load-path (list "relative")))
         (with-current-buffer (get-buffer-create "*scratch*")
           (let ((default-directory libraries))
             (assert-equal '("error" "no library eahrl-a")
                           (emacs-as-harness-test--request
                            temporary-file-directory "read_library" '((target . "eahrl-a")))
                           "with no directory to use, the current folder is not looked in"))))
       (assert-equal nil emacs-as-harness-test--library-ran "nothing is loaded")))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
(deftest emacs-as-harness-lexical-binding-is-found-where-emacs-finds-it ()
  (let ((cases '((";;; a.el -*- lexical-binding: t; -*-\n" t)
                 (";;; a.el --- A title -*- lexical-binding: t -*-\n" t)
                 ("#!/usr/bin/emacs --script\n;; -*- lexical-binding: t; -*-\n" t)
                 (";; A comment\n;; -*- lexical-binding: t; -*-\n" nil)
                 (";;; a.el -*- lexical-binding: nil; -*-\n" nil)
                 ("(ignore) ; -*- lexical-binding: t; -*-\n" nil)
                 (";;; a.el -*- lexical-binding: ( -*-\n" nil)
                 ("(provide 'a)\n" nil))))
    (assert-equal cases
                  (mapcar (lambda (case)
                            (list (car case)
                                  (and (emacs-as-harness--lexical-binding-p (car case)) t)))
                          cases)
                  "the line is found in the first line, or the second after #!")))

; BR-85: apropos finds names in Emacs and refuses undeclared operations, Rule
; IO-152: Arguments and results of the inspection Tools, its effect is reads, and Each field: content
(deftest emacs-as-harness-reading-documentation-loads-no-library-compiled-anew ()
  (let* ((folder (file-name-as-directory (make-temp-file "compiled-" t)))
         (source (concat folder "eahc.el"))
         (compile (lambda (first before last)
                    (emacs-as-harness-test--write
                     source ";;; -*- lexical-binding: t -*-\n" first
                     ; Describing the running Emacs from Emacs Lisp, Reading a docstring can load the file it is in
                     "(defun eahc-e () \"" before "\" nil)\n"
                     "(defun eahc-f () \"Of the function.\" nil)\n"
                     "(defvar eahc-v 1 \"Of the variable.\")\n" last)
                    (let ((inhibit-message t))
                      (byte-compile-file source)))))
    ; Describing the running Emacs from Emacs Lisp, Reading a docstring can load the file it is in
    (unwind-protect
        (dolist (last '("" "(error \"Ends in an error\")\n"))
          (funcall compile "" "Short." last)
          (ignore-errors (load (concat source "c") nil t))
          (funcall compile "(setq eahc-set t)\n" (make-string 300 ?x) last)
          (emacs-as-harness-test--apropos "eahc-")
          (assert-equal nil (boundp (intern "eahc-set")) (format "apropos loads nothing: %S" last))
          (emacs-as-harness-test--describe-symbol "eahc-f")
          (assert-equal nil (boundp (intern "eahc-set"))
                        (format "describe_symbol loads nothing for a function: %S" last))
          (emacs-as-harness-test--describe-symbol "eahc-v")
          (assert-equal nil (boundp (intern "eahc-set"))
                        (format "describe_symbol loads nothing for a variable: %S" last))
          (delete-file (concat source "c"))
          (assert-equal '("result" "eahc-e (function): not documented\neahc-f (function): not documented\neahc-v (variable): not documented")
                        (emacs-as-harness-test--apropos "eahc-")
                        "documentation that cannot be got is none")
          (setq load-history (assoc-delete-all (concat source "c") load-history))
          (emacs-as-harness-test--forget (mapcar #'intern '("eahc-e" "eahc-f" "eahc-v" "eahc-set"))))
      (setq load-history (assoc-delete-all (concat source "c") load-history))
      (emacs-as-harness-test--forget (mapcar #'intern '("eahc-e" "eahc-f" "eahc-v" "eahc-set")))
      (delete-directory folder t))))

; BR-44: A Tool's operation ends once, and in time, Rule and Example 2
; Describing the running Emacs from Emacs Lisp, Matching many names takes longer than a timer can end
(deftest emacs-as-harness-apropos-ends-a-slow-search-at-the-time-limit ()
  (doubles-with-clock
    (let ((emacs-as-harness-provider-seconds 1)
          (match (symbol-function 'string-match-p)))
      (cl-letf (((symbol-function 'string-match-p)
                 (lambda (&rest arguments)
                   (cl-incf doubles-clock-ahead 0.01)
                   (apply match arguments))))
        (let ((given (emacs-as-harness-test--apropos "eahd-no-such-name")))
          (assert-equal '(("error" "no result in 1 seconds") t)
                        (list given (< doubles-clock-ahead 5))
                        "the search ends at about the limit, with what a late Tool gives"))))))

; IO-152: Arguments and results of the inspection Tools, its effect is reads
; Describing the running Emacs from Emacs Lisp, Reading a docstring can load the file it is in
(deftest emacs-as-harness-reading-documentation-leaves-the-file-name-handlers-there-are ()
  (let* ((folder (file-name-as-directory (make-temp-file "handlers-" t)))
         (load-path (cons folder load-path))
         (before file-name-handler-alist)
         (added (cons "\\`eahd-nothing:" #'ignore)))
    (emacs-as-harness-test--write
     (concat folder "eahd.el")
     ";;; -*- lexical-binding: t -*-\n"
     "(push (cons \"\\\\`eahd-nothing:\" #'ignore) file-name-handler-alist)\n"
     "(defun eahd-doc () \"Made.\")\n")
    ; IO-152: Arguments and results of the inspection Tools, its effect is reads
    (dolist (row '(("eahd.elc" nil) ("eahd.elc.gz" nil) ("eahd" ran) ("eahd.el" ran)))
      (assert-equal (nth 1 row)
                    (emacs-as-harness--load-unless-loaded (lambda (&rest _) 'ran) (car row))
                    (car row)))
    (unwind-protect
        (progn
          (autoload 'eahd-doc "eahd")
          (defalias 'eahd-made (lambda () nil))
          (put 'eahd-made 'function-documentation '(eahd-doc))
          (defalias 'eahd-fails (lambda () nil))
          (put 'eahd-fails 'function-documentation '(error "No documentation"))
          (let ((inhibit-message t))
            (emacs-as-harness-test--describe-symbol "eahd-made"))
          (assert-equal (cons added before) file-name-handler-alist
                        "what the autoloaded library added stays, and the harness's entry does not")
          (emacs-as-harness-test--describe-symbol "eahd-fails")
          (assert-equal (cons added before) file-name-handler-alist
                        "the harness's entry is taken out after an error too"))
      (setq file-name-handler-alist before
            load-history (assoc-delete-all (concat folder "eahd.el") load-history))
      (emacs-as-harness-test--forget (mapcar #'intern '("eahd-doc" "eahd-made" "eahd-fails")))
      (delete-directory folder t))))

; IO-150: The form that declares a Tool, Each field: function
(deftest emacs-as-harness-a-tool-runs-in-the-directory-of-its-conversation ()
  (with-temp-buffer
    (setq default-directory "/tmp/")
    (assert-equal '((("result" "look" "/project/")) "/tmp/")
                  (list (emacs-as-harness-test--carry-out
                         (lambda (_ _ give) (funcall give (list 'result default-directory)))
                         '("look" "{\"target\":\"a\"}"))
                        default-directory)))
  (let ((emacs-as-harness-test--root "/project"))
    (assert-equal '((("result" "look" "/project/")))
                  (list (emacs-as-harness-test--carry-out
                         (lambda (_ _ give) (funcall give (list 'result default-directory)))
                         '("look" "{\"target\":\"a\"}")))
                  "a root that does not end in a slash")))

; BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule
; IO-152: Arguments and results of the inspection Tools, Each field: content
(deftest emacs-as-harness-describe-symbol-gives-a-buffer-its-own-directory ()
  (with-temp-buffer
    (setq default-directory "/made-up/own/")
    (let ((given (emacs-as-harness-test--describe-symbol "default-directory" (current-buffer))))
      (assert-equal (list "result" t)
                    (list (car given)
                          (string-suffix-p "Value: \"/made-up/own/\"" (cadr given)))))))

(defun emacs-as-harness-test--artifact (&rest arguments)
  "What show_artifact gives for ARGUMENTS, or the words of its error"
  (condition-case failure
      (let ((given nil))
        (emacs-as-harness--show-artifact nil arguments (lambda (result) (setq given (cadr result))))
        given)
    (error (error-message-string failure))))

; IO-142: Arguments and result of show_artifact, Format, Each field, and Examples
(deftest emacs-as-harness-show-artifact-reads-a-table-or-names-its-first-fault ()
  ; IO-142: Arguments and result of show_artifact, first and second Example
  (assert-equal "The user can see it: Lines in each file, 2 rows, bars of Lines"
                (emacs-as-harness-test--artifact
                 :title "Lines in each file"
                 :table "File | Lines\nrecipes.el | 412\nREADME.md | 87" :chart "bars"))
  ; IO-142: Arguments and result of show_artifact, third Example
  (assert-equal "row 1 has 3 cells, and there are 2 columns"
                (emacs-as-harness-test--artifact
                 :title "Lines in each file" :table "File | Lines\nrecipes.el | 412 | new"))
  (let ((long (lambda (count) (make-string count ?a)))
        (table (lambda (rows columns)
                 (let ((line (concat (mapconcat #'identity (make-list columns "a") "|") "\n")))
                   (apply #'concat (make-list (1+ rows) line))))))
    ; IO-142: Arguments and result of show_artifact, Each field: title, table, chart, text, cell, and the paragraph on the writer
    (dolist (case (list
                   (list "title is empty, or more than one line" :title " " :table "a\nb")
                   (list "title is empty, or more than one line" :title "a\nb" :table "a\nb")
                   (list "title has 101 characters, and at most 100" :title (funcall long 101) :table "a\nb")
                   (list "text has 10001 characters, and at most 10000" :title "t" :table "a\nb" :text (funcall long 10001))
                   (list "chart is bars or line" :title "t" :table "a|b\nx|1" :chart "pie")
                   (list "table has no row" :title "t" :table "a | b\n--|--\n\n")
                   (list "table has no row" :title "t" :table "")
                   (list "table has 21 columns, and at most 20" :title "t" :table (funcall table 1 21))
                   (list "the name of column 2 has 201 characters, and at most 200" :title "t" :table (concat "a|" (funcall long 201) "\nx|1"))
                   (list "table has 501 rows, and at most 500" :title "t" :table (funcall table 501 1))
                   (list "table has 501 rows, and at most 500" :title "t" :table (funcall table 501 2) :chart "bars")
                   (list "row 3 of Notes has 240 characters, and at most 200" :title "t" :table (concat "a|Notes\nx|y\nx|y\nx|" (funcall long 240)))
                   (list "row 1 of a has 201 characters, and at most 200" :title "t" :table (concat "a|b\n" (funcall long 201) "|y\nx|y|z"))
                   (list "row 1 has 3 cells, and there are 2 columns" :title "t" :table (concat "a|b\nx|y|z\n" (funcall long 201) "|y"))
                   (list "a chart needs a column of numbers after the first column, and the table has 1 column" :title "t" :table "a\n1" :chart "line")
                   (list "bars take at most 50 rows, and the table has 51" :title "t" :table (concat "a|n\n" (apply #'concat (make-list 51 "x|1\n"))) :chart "bars")
                   (list "table has 21 columns, and at most 20" :title "t" :table (funcall table 501 21))
                   (list "no column of numbers for the chart: row 1 of n is y" :title "t" :table (concat "a|n\n" (apply #'concat (make-list 51 "x|y\n"))) :chart "bars")
                   (list "row 1 has 1 cells, and there are 2 columns" :title "t" :table "a|b\n``` a b\nx|1")
                   (list "row 2 has 1 cells, and there are 2 columns" :title "t" :table "a|b\nx|1\ny")
                   (list "no column of numbers for the chart: row 1 of Size is big"
                         :title "t" :table "File | Kind | Size\na | x | big\nb | y | 2" :chart "bars")
                   (list "no column of numbers for the chart: row 2 of b is y"
                         :title "t" :table "a | b\nx | \nz | y" :chart "line")))
      (assert-equal (car case) (apply #'emacs-as-harness-test--artifact (cdr case)) (car case)))
    ; IO-142: Arguments and result of show_artifact, Each field: table, "at most 500 rows", and chart, "at most 50 rows"
    (assert-equal "The user can see it: t, 500 rows"
                  (emacs-as-harness-test--artifact :title "t" :table (funcall table 500 1)))
    (assert-equal "The user can see it: t, 51 rows"
                  (emacs-as-harness-test--artifact :title "t" :table (funcall table 51 2))))
  ; IO-142: Arguments and result of show_artifact, Format, names and row, and Each field: row and cell
  (dolist (case '(("a|b\nx|1" ("a" "b") (("x" "1")))
                  ; IO-142: Arguments and result of show_artifact, Each field: row
                  ("```\na|b\nx|1\n```" ("a" "b") (("x" "1")))
                  ("```text\n| a | b |\n| x | 1 |\n  ```" ("a" "b") (("x" "1")))
                  ("| a | b |\n|---|:-:|\n+--+\n| x | 1 |" ("a" "b") (("x" "1")))
                  ("a | b\nx |\n| y" ("a" "b") (("x" "") ("" "y")))
                  ("a | b\n| x | |\n| | y |" ("a" "b") (("x" "") ("" "y")))
                  ("a \\| b | c\n x\\| | \\|y " ("a | b" "c") (("x|" "|y")))))
    (let ((read (emacs-as-harness--artifact-of (list :title "t" :table (car case)))))
      (assert-equal (cdr case) (list (plist-get read :names) (plist-get read :rows)) (car case))))
  ; IO-142: Arguments and result of show_artifact, Each field: cell and chart
  (dolist (case '(("-3" . t) ("+4" . t) ("1.5" . t) ("1,000" . t) ("-1,234,567.5%" . t) ("12%" . t)
                  ("1,00" . nil) ("3 MB" . nil) (".5" . nil) ("5." . nil) ("1e3" . nil) ("--1" . nil)))
    (assert-equal (if (cdr case)
                      "The user can see it: t, 2 rows, line of n"
                    (format "no column of numbers for the chart: row 2 of n is %s" (car case)))
                  (emacs-as-harness-test--artifact
                   :title "t" :table (format "a | n\nx | 1\ny | %s" (car case)) :chart "line")
                  (car case)))
  ; IO-142: Arguments and result of show_artifact, Each field: cell, "or the minus sign"
  (let ((read (emacs-as-harness--artifact-of (list :title "t" :table "a|n\nx|−4\ny|−1,000%\nz|2" :chart "bars"))))
    (assert-equal '((("x" "−4") ("y" "−1,000%") ("z" "2")) (1) (-4 -1000 2) nil)
                  (list (plist-get read :rows) (plist-get read :series)
                        (mapcar (lambda (row) (emacs-as-harness--artifact-number (nth 1 row)))
                                (plist-get read :rows))
                        (emacs-as-harness--artifact-number "−−1"))))

  ; IO-142: Arguments and result of show_artifact, Each field: chart and content
  (assert-equal "The user can see it: t, 1 rows, bars of b, d, e, f"
                (emacs-as-harness-test--artifact
                 :title "t" :table "a|b|c|d|e|f|g\nx|1|y|2|3|4|5" :chart "bars"))
  ; DD-11: Tool effect, reads
  (assert-equal 'reads (plist-get (cdr (assoc "show_artifact" emacs-as-harness--tools)) :effect)))

; IO-153: What an Extension can do with a Conversation, Each field: shown, line, and tool-call-id
; UC-104: Have a Conversation show a table or a chart, Extension 3b
(deftest emacs-as-harness-shows-a-drawn-artifact-with-its-id ()
  (let* ((call (lambda (id arguments)
                 (json-parse-string
                  (json-serialize
                   `((id . ,id) (type . "function")
                     (function . ((name . "show_artifact") (arguments . ,arguments))))))))
         (asks (lambda (&rest calls)
                 `((role . "assistant") (content . nil) (tool_calls . ,(vconcat calls)))))
         (answer (lambda (id type)
                   `((role . "tool") (tool_call_id . ,id)
                     (content . ,(format "{\"type\":\"%s\",\"operation\":\"show_artifact\",\"%s\":\"x\"}"
                                         type (if (equal type "error") "message" "content"))))))
         (one (funcall call "call_1" "{\"title\":\"Lines in each file\",\"table\":\"a\\nb\"}"))
         (bad (funcall call "call_2" "{\"title\":\"Bad\",\"table\":\"\"}"))
         (two (funcall call "call_1" "{\"title\":\"Two\",\"table\":\"a\\nb\"}"))
         (messages (list (funcall asks one bad)
                         (funcall answer "call_1" "result")
                         (funcall answer "call_2" "error")
                         (funcall asks two)
                         (funcall answer "call_1" "result"))))
    (assert-equal '((:artifact "call_1" :line "show_artifact Lines in each file")
                    "show_artifact Bad"
                    (:artifact "call_1#2" :line "show_artifact Two"))
                  (emacs-as-harness--shown-messages messages))
    ; IO-153: What an Extension can do with a Conversation, Each field: tool-call-id
    (assert-equal '(("call_1" . "Lines in each file") ("call_1#2" . "Two"))
                  (mapcar (lambda (drawn)
                            (cons (car drawn)
                                  (plist-get (emacs-as-harness--artifact-given (cdr drawn)) :title)))
                          (emacs-as-harness--artifacts messages)))))

;;; What is common and never marked

; BR-92: Nothing in an Artifact is run, Rule
; BR-28: An Approval covers one exact change, Rule
(deftest emacs-as-harness-escape-looks-at-no-common-letter ()
  (let* ((text "éßŒ Ωψ жя がカ 漢字 한글")
         (looked 0)
         (real (symbol-function 'get-char-code-property)))
    (cl-letf (((symbol-function 'get-char-code-property)
               (lambda (&rest arguments) (cl-incf looked) (apply real arguments))))
      (assert-equal (list text 0) (list (emacs-as-harness-escape-unseen text) looked)))))

(deftest emacs-as-harness-escape-never-marks-what-it-takes-for-common ()
  (let ((ranges emacs-as-harness-escape--common)
        (checked 0)
        (marked nil))
    (while (string-match "\\(.\\)-\\(.\\)" ranges)
      (cl-loop for char from (aref (match-string 1 ranges) 0) to (aref (match-string 2 ranges) 0)
               do (cl-incf checked)
               (when (emacs-as-harness-escape--unseen-p char)
                 (push char marked)))
      (setq ranges (substring ranges (match-end 0))))
    (assert-equal '(nil t "") (list marked (< 30000 checked) ranges))))

; A test that reaches the user's Emacs folder
(deftest emacs-as-harness-tests-keep-nothing-in-the-users-emacs-folder ()
  (dolist (directory (list user-emacs-directory emacs-as-harness-session-root
                           emacs-as-harness-worktree-root))
    (assert-equal t (and (string-search "/emacs-as-harness-test-" (expand-file-name directory)) t)
                  directory)))

; IO-146: OpenAI-style raw API interaction messages, Format
; IO-138: Canonical transcript message encoding, Format
; Emacs Lisp HTTP and JSON interfaces, What json-serialize gives
(deftest emacs-as-harness-unicode-puts-fffd-for-what-is-no-character ()
  (let ((cases
         (list (list (string ?a #x7f ?b) (string ?a #x7f ?b))
               (list (string ?a #x80 ?b) (string ?a #x80 ?b))
               (list (string ?a #xe9 ?b) (string ?a #xe9 ?b))
               (list (string ?a #xd7ff ?b) (string ?a #xd7ff ?b))
               (list (string ?a #xd800 ?b) (string ?a #xfffd ?b))
               (list (string ?a #xdfff ?b) (string ?a #xfffd ?b))
               (list (string ?a #xe000 ?b) (string ?a #xe000 ?b))
               (list (string ?a #xffff ?b) (string ?a #xffff ?b))
               (list (string ?a #x10ffff ?b) (string ?a #x10ffff ?b))
               (list (string ?a #x110000 ?b) (string ?a #xfffd ?b))
               (list (string ?a #x3fff7f ?b) (string ?a #xfffd ?b))
               (list (string ?a #x3fff80 ?b) (string ?a #xfffd ?b))
               (list (string ?a #x3fffff ?b) (string ?a #xfffd ?b))
               (list (string #xd800) (string #xfffd))
               (list (string #x3fffff) (string #xfffd))
               (list (string #xe9 #xd800) (string #xe9 #xfffd))
               (list "" "")
               (list (string ?a 0 ?b) (string ?a 0 ?b))
               (list (unibyte-string ?a ?b) "ab")
               (list (unibyte-string ?a 255 ?b) (string ?a #xfffd ?b))
               (list (propertize "ab" 'face 'bold) "ab")
               (list (propertize (string ?a #xe9 ?b) 'face 'bold) (string ?a #xe9 ?b)))))
    (assert-equal (mapcar (lambda (row) (list (cadr row) t nil)) cases)
                  (mapcar (lambda (row)
                            (let ((given (emacs-as-harness--unicode (car row))))
                              (list given (multibyte-string-p given) (object-intervals given))))
                          cases))
                  "each text is given back multibyte, without properties, and with U+FFFD for what is no character"))

(require 'doubles)

(defvar emacs-as-harness-test--about-var "default value"
  "A variable that is no user option.")

(defvar emacs-as-harness-test--about-other "other value"
  "A variable that is no user option, and has a value of its own nowhere.")

(defun emacs-as-harness-test--call-about (function)
  "Call FUNCTION with a folder without version control, the home directory, that
holds a Project, and with what makes a Buffer in it. Kill the Buffers made."
  (let* ((folder (file-name-as-directory (file-truename (make-temp-file "about-" t))))
         (process-environment (cons (concat "HOME=" (directory-file-name folder))
                                    process-environment))
         (abbreviated-home-dir nil)
         (default-directory folder)
         (emacs-as-harness-session-root (concat folder "sessions/"))
         (emacs-as-harness-worktree-root (concat folder "worktrees/"))
         (emacs-as-harness-event-functions nil)
         (kill-ring (list "copied secret"))
         (kill-ring-yank-pointer nil)
         (buffers (buffer-list)))
    (unwind-protect
        (progn
          (make-directory (concat folder "project/.git") t)
          (write-region "a file" nil (concat folder "project/a.txt") nil 'silent)
          (funcall function folder
                   (lambda (name directory text)
                     (with-current-buffer (get-buffer-create name)
                       (setq default-directory directory)
                       (insert text)
                       (current-buffer)))))
      (dolist (buffer (seq-difference (buffer-list) buffers))
        (when (buffer-live-p buffer)
          (with-current-buffer buffer (set-buffer-modified-p nil))
          (kill-buffer buffer)))
      (delete-directory folder t))))

(defun emacs-as-harness-test--calling (&rest calls)
  "A response that asks for each of CALLS, an operation and its arguments"
  (let* ((number 0)
         (asked (mapcar (lambda (call)
                          (let ((arguments (json-serialize (or (cadr call) (make-hash-table)))))
                            `((id . ,(format "call_%d" (setq number (1+ number))))
                              (type . "function")
                              (function (name . ,(car call))
                                        (arguments . ,(decode-coding-string arguments 'utf-8))))))
                        calls))
         (message `((role . "assistant") (content . :null)
                    (tool_calls . ,(vconcat asked)))))
    (decode-coding-string
     (json-serialize `((choices . [((message . ,message))])))
     'utf-8)))

(defconst emacs-as-harness-test--answer
  "{\"choices\":[{\"message\":{\"role\":\"assistant\",\"content\":\"Done\"}}]}")

(defun emacs-as-harness-test--start-about (buffer)
  "Start a Conversation from BUFFER, and wait for the answer"
  (with-current-buffer buffer
    (with-fake read-string (lambda (&rest _) "Go on")
      (call-interactively 'emacs-as-harness-start-conversation)))
  (emacs-as-harness-test--ran-out)
  (car (emacs-as-harness-conversations)))

(defun emacs-as-harness-test--ran-out ()
  (doubles-run-until (lambda () (null emacs-as-harness--requests))
                     "the end of the requests" 5))

(defun emacs-as-harness-test--results ()
  "What the last request gives for each Tool call since the last message of the
user's: its type and its text"
  (let ((results nil))
    (dolist (message (append (gethash "messages" (json-parse-string
                                                  (car (last (doubles-requests)))))
                             nil))
      (pcase (gethash "role" message)
        ("user" (setq results nil))
        ("tool" (let ((given (json-parse-string (gethash "content" message))))
                  (push (list (gethash "type" given)
                              (or (gethash "content" given)
                                  (gethash "message" given)
                                  (gethash "reason" given)))
                        results)))))
    (nreverse results)))

(defun emacs-as-harness-test--of-the-two (results)
  "RESULTS with what a description says of the value, and of a list of Buffers
the lines of the two this test made"
  (mapcar (pcase-lambda (`(,type ,text))
            (let ((lines (split-string text "\n" t)))
              (cond
               ((and (equal type "result") (string-match-p "^eah-init\\.el" text))
                (list type (sort (seq-filter (lambda (line)
                                               (string-match-p "eah-\\(?:mail\\|init\\)" line))
                                             lines)
                                 #'string<)))
               ((and (equal type "result") (cdr lines))
                (list type (car (last lines))))
               (t (list type text)))))
          results))

; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule and Examples 2 to 6 and 9
; BR-4: Undeclared operations are refused, Rule
; IO-152: Arguments and results of the inspection Tools, Each field: outside
(deftest emacs-as-harness-a-tool-gives-nothing-from-outside-a-conversation-about-a-buffer ()
  (require 'password-cache)
  (emacs-as-harness-test--call-about
   (lambda (folder buffer)
     (let ((mail (funcall buffer "*eah-mail*" folder "mail text"))
           (init (funcall buffer "eah-init.el" folder "init secret"))
           (calls (emacs-as-harness-test--calling
                   '("read_buffer" ((target . "*eah-mail*")))
                   '("read_buffer" ((target . "eah-init.el")))
                   '("list_buffers")
                   '("read_file" ((target . "a.txt")))
                   '("describe_symbol" ((target . "kill-ring")))
                   '("describe_symbol" ((target . "fill-column")))
                   '("describe_symbol" ((target . "fill-column") (buffer . "eah-init.el")))
                   '("describe_symbol" ((target . "emacs-as-harness-test--about-var")
                                        (buffer . "*eah-mail*")))
                   '("describe_symbol" ((target . "emacs-as-harness-test--about-var")))
                   '("describe_symbol" ((target . "emacs-as-harness-test--about-var")
                                        (buffer . "eah-init.el")))
                   '("describe_symbol" ((target . "emacs-as-harness-test--about-other")
                                        (buffer . "*eah-mail*")))
                   '("describe_symbol" ((target . "fill-column") (buffer . "*eah-mail*")))
                   ; BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations, Example 6
                   ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Example 14
                   '("describe_symbol" ((target . "password-cache-expiry")))
                   '("describe_symbol" ((target . "password-cache-expiry") (buffer . "*eah-mail*")))
                   '("describe_symbol" ((target . "password-cache-expiry") (buffer . "eah-init.el")))
                   '("describe_key" ((target . "C-f")))))
           (outside "(its value is outside this Conversation)")
           (kept "(its value may be a secret, and is not given)"))
       (with-current-buffer mail
         (setq-local emacs-as-harness-test--about-var "mail value"))
       (with-current-buffer init
         (setq-local emacs-as-harness-test--about-var "init value"
                     fill-column 33))
       (doubles-with-provider (list calls emacs-as-harness-test--answer
                                    calls emacs-as-harness-test--answer)
         (with-fake emacs-as-harness--save-snapshot (lambda (&rest _) nil)
           (with-fake emacs-as-harness--describe-key
               (lambda (_context _arguments give) (funcall give (list 'result default-directory)))
             (emacs-as-harness-test--start-about mail))
           ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule and Examples 2 to 6
           (assert-equal
            `(("result" "mail text")
              ("error" "eah-init.el is outside this Conversation, which is about *eah-mail* alone")
              ("result" (,(format "*eah-mail*\tfundamental-mode\t") "eah-init.el"))
              ("refusal" "operation not declared")
              ("result" ,outside)
              ("result" "Value: 70")
              ("result" ,outside)
              ("result" "Value: \"mail value\"")
              ("result" ,outside)
              ("result" ,outside)
              ("result" ,outside)
              ("result" "Value: 70")
              ("result" ,kept)
              ("result" ,kept)
              ("result" ,kept)
              ; IO-150: The form that declares a Tool, Each field: function, "or with \"/\" where :root is nil"
              ("result" "/"))
            (emacs-as-harness-test--of-the-two (emacs-as-harness-test--results)))
           (assert-equal nil (seq-filter (lambda (word)
                                           (string-search word (car (last (doubles-requests)))))
                                         '("init secret" "copied secret" "init value")))
           ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Example 9
           (with-fake emacs-as-harness--describe-key
               (lambda (_context _arguments give) (funcall give (list 'result default-directory)))
             (doubles-start-conversation (concat folder "project/") "Go on")
             (doubles-run-until (lambda () (= 4 (length (doubles-requests))))
                                "what the Tools gave" 5))
           (assert-equal
            `(("result" "mail text")
              ("result" "init secret")
              ("result" (,(format "*eah-mail*\tfundamental-mode\t")
                         ,(format "eah-init.el\tfundamental-mode\t")))
              ("result" "a file")
              ("result" "Value: (\"copied secret\")")
              ("result" "Value: 70")
              ("result" "Value: 33")
              ("result" "Value: \"mail value\"")
              ("result" "Value: \"default value\"")
              ("result" "Value: \"init value\"")
              ("result" "Value: \"other value\"")
              ("result" "Value: 70")
              ("result" ,kept)
              ("result" ,kept)
              ("result" ,kept)
              ("result" ,(concat folder "project/")))
            (emacs-as-harness-test--of-the-two (emacs-as-harness-test--results))
            "a Conversation for a Project is given what it was")))))))

(defvar emacs-as-harness-test--asked 0
  "What an Emacs on another machine is asked, besides what a name is")

(defun emacs-as-harness-test--remote (operation &rest arguments)
  (if (eq operation 'file-remote-p)
      "/eahtest/"
    (setq emacs-as-harness-test--asked (1+ emacs-as-harness-test--asked))
    (let ((inhibit-file-name-handlers
           (cons #'emacs-as-harness-test--remote
                 (and (eq inhibit-file-name-operation operation)
                      inhibit-file-name-handlers)))
          (inhibit-file-name-operation operation))
      (apply operation arguments))))

(defmacro emacs-as-harness-test--counting (&rest body)
  "Run BODY, where /eahtest/ is on another machine, and count what is asked of it"
  (declare (indent 0))
  `(let ((file-name-handler-alist
          (cons (cons "\\`/eahtest/" (function emacs-as-harness-test--remote))
                file-name-handler-alist)))
     (setq emacs-as-harness-test--asked 0)
     ,@body))

(defun emacs-as-harness-test--save-to (path)
  "Save the current Buffer to PATH, and start no Git"
  (let ((vc-handled-backends nil))
    (write-file path)))

(defun emacs-as-harness-test--open (path)
  "Open the file at PATH, and start no Git"
  (let ((vc-handled-backends nil)
        (find-file-hook nil))
    (find-file-noselect path)))

(defun emacs-as-harness-test--line ()
  "The line on the Buffers of the last message of the user in the last request"
  (let ((line nil))
    (seq-doseq (message (gethash "messages"
                                 (json-parse-string (car (last (doubles-requests))))))
      (when (equal (gethash "role" message) "user")
        (setq line (cadr (split-string (gethash "content" message) "\n\n")))))
    line))

(defun emacs-as-harness-test--about-words (name &optional closed)
  "The line that tells of the Buffer of NAME, which is not open where CLOSED"
  (concat "[Told by Emacs. This Conversation is about the Buffer \"" name "\" alone."
          (if closed " It is not open.]" "]")))

(defun emacs-as-harness-test--after (sends target change)
  "Start a Conversation from eah-plain, and call CHANGE with the folder, what
makes a Buffer, eah-plain, and what sends a message, which CHANGE calls SENDS
times.  Then send a message, whose model reads TARGET, in the Buffer CHANGE
returns, where it returns one.  Give what the Tool gave, the line of the
message, how often another machine was asked, and whether a request holds text
it should not."
  (let ((given nil))
    (emacs-as-harness-test--call-about
     (lambda (folder buffer)
       (doubles-with-provider
           (append (make-list (1+ sends) emacs-as-harness-test--answer)
                   (list (emacs-as-harness-test--calling
                          `("read_buffer" ((target . ,target))))
                         emacs-as-harness-test--answer))
         (let* ((plain (funcall buffer "eah-plain" folder "plain text"))
                (id (emacs-as-harness-test--start-about plain))
                (send (lambda ()
                        (emacs-as-harness-send-message id "Again")
                        (emacs-as-harness-test--ran-out)))
                (from (funcall change folder buffer plain send)))
           (emacs-as-harness-test--counting
             (with-current-buffer (if (bufferp from) from (current-buffer))
               (funcall send)))
           (setq given (list (car (emacs-as-harness-test--results))
                             (emacs-as-harness-test--line)
                             emacs-as-harness-test--asked
                             (and (seq-some (lambda (request)
                                              (string-search "another's text" request))
                                            (doubles-requests))
                                  t)))))))
    given))

; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule and Examples 7, 8, and 10 to 13
; BR-89: read_buffer reads Emacs buffers and refuses undeclared operations, Rule
; IO-152: Arguments and results of the inspection Tools, Each field: outside
(deftest emacs-as-harness-read-buffer-takes-no-other-buffer-for-a-closed-one ()
  (emacs-as-harness-test--call-about
   (lambda (folder buffer)
     (let ((secret (emacs-as-harness-test--calling
                    '("read_buffer" ((target . "*eah-secret*"))))))
       (doubles-with-provider (list (emacs-as-harness-test--calling
                                     '("read_buffer" ((target . "*Messages*"))))
                                    emacs-as-harness-test--answer
                                    emacs-as-harness-test--answer
                                    secret emacs-as-harness-test--answer)
         (emacs-as-harness-test--start-about
          (funcall buffer "eah-plain" folder "plain text"))
         ; IO-152: Arguments and results of the inspection Tools, Each field: outside
         (assert-equal '(("error" "*Messages* is outside this Conversation, which is about eah-plain alone"))
                       (emacs-as-harness-test--results))
         (let* ((held (funcall buffer "*eah-secret*" folder "a password"))
                (id (emacs-as-harness-test--start-about held)))
           (with-current-buffer held
             (setq buffer-file-name (concat folder "secret.gpg")))
           (emacs-as-harness-send-message id "Again")
           (emacs-as-harness-test--ran-out))
         ; BR-89: read_buffer reads Emacs buffers and refuses undeclared operations, Rule
         (assert-equal '(("error" "*eah-secret* may hold passwords, and is not read"))
                       (emacs-as-harness-test--results))))))
  (let* ((no (list '("error" "eah-plain is not open")
                   (emacs-as-harness-test--about-words "eah-plain" t) 0 nil))
         (yes (lambda (text name)
                (list (list "result" text)
                      (emacs-as-harness-test--about-words name) 0 nil)))
         (another (lambda (buffer name directory)
                    (funcall buffer name directory "another's text")))
         (saved (lambda (project rename)
                  (lambda (folder _ plain send)
                    (let ((path (concat folder project "eah-notes.org")))
                      (with-current-buffer plain
                        (emacs-as-harness-test--save-to path))
                      (funcall send)
                      (kill-buffer plain)
                      (with-current-buffer (emacs-as-harness-test--open path)
                        (when rename (rename-buffer rename))))
                    nil))))
    ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule and Examples 7, 8, and 10 to 13
    (assert-equal
     (list
      (list "closed" no)
      (list "closed and opened again" (funcall yes "new text" "eah-plain"))
      (list "saved" (funcall yes "plain text\n" "eah-notes.org"))
      (list "saved into a Project" (funcall yes "plain text\n" "eah-notes.org"))
      (list "the file under another name" (funcall yes "plain text\n" "eah-other"))
      (list "the name, in a Project" no)
      (list "the name, in a Project, current while the Tool runs" no)
      (list "the name, visiting a file" no)
      (list "the name, an indirect Buffer of one that visits a file" no)
      (list "the name, on another machine" no)
      (list "the name, with no directory" no)
      (list "the name, in a directory gone from a Project" no)
      (list "the name, in a directory gone elsewhere" no)
      (list "a file of a relative name, another's of that name where Emacs is"
            (list '("error" "eah-other is outside this Conversation, which is about eah-plain alone")
                  (emacs-as-harness-test--about-words "eah-plain" t) 0 nil))
      (list "the name, where a file was kept"
            (list '("error" "eah-notes.org is not open")
                  (emacs-as-harness-test--about-words "eah-notes.org" t) 0 nil))
      (list "the name it was given after the last message"
            (list '("error" "eah-new is outside this Conversation, which is about eah-plain alone")
                  (emacs-as-harness-test--about-words "eah-plain" t) 0 nil)))
     (cl-loop
      for (case sends target change) in
      (list
       (list "closed" 0 "eah-plain"
             (lambda (_ _ plain _) (kill-buffer plain) nil))
       (list "closed and opened again" 0 "eah-plain"
             (lambda (folder buffer plain _)
               (kill-buffer plain)
               (funcall buffer "eah-plain" folder "new text")
               nil))
       (list "saved" 1 "eah-notes.org" (funcall saved "" nil))
       (list "saved into a Project" 1 "eah-notes.org" (funcall saved "project/" nil))
       (list "the file under another name" 1 "eah-other" (funcall saved "" "eah-other"))
       (list "the name, in a Project" 0 "eah-plain"
             (lambda (folder buffer plain _)
               (kill-buffer plain)
               (funcall another buffer "eah-plain" (concat folder "project/"))
               nil))
       (list "the name, in a Project, current while the Tool runs" 0 "eah-plain"
             (lambda (folder buffer plain _)
               (kill-buffer plain)
               (funcall another buffer "eah-plain" (concat folder "project/"))))
       (list "the name, visiting a file" 0 "eah-plain"
             (lambda (folder buffer plain _)
               (kill-buffer plain)
               (with-current-buffer (funcall another buffer "eah-plain" folder)
                 (setq buffer-file-name (concat folder "eah-plain")))
               nil))
       (list "the name, an indirect Buffer of one that visits a file" 0 "eah-plain"
             (lambda (folder buffer plain _)
               (kill-buffer plain)
               (let ((base (funcall another buffer "eah-base" folder)))
                 (with-current-buffer base
                   (setq buffer-file-name (concat folder "eah-base")))
                 (make-indirect-buffer base "eah-plain"))
               nil))
       (list "the name, on another machine" 0 "eah-plain"
             (lambda (_ buffer plain _)
               (kill-buffer plain)
               (funcall another buffer "eah-plain" "/eahtest/made-up/")
               nil))
       (list "the name, with no directory" 0 "eah-plain"
             (lambda (folder buffer plain _)
               (kill-buffer plain)
               (with-current-buffer (funcall another buffer "eah-plain" folder)
                 (setq default-directory nil))
               nil))
       (list "the name, in a directory gone from a Project" 0 "eah-plain"
             (lambda (folder buffer plain _)
               (kill-buffer plain)
               (make-directory (concat folder "project/build/"))
               (funcall another buffer "eah-plain" (concat folder "project/build/"))
               (delete-directory (concat folder "project/build/"))
               nil))
       (list "the name, in a directory gone elsewhere" 0 "eah-plain"
             (lambda (folder buffer plain _)
               (kill-buffer plain)
               (make-directory (concat folder "gone/"))
               (funcall another buffer "eah-plain" (concat folder "gone/"))
               (delete-directory (concat folder "gone/"))
               nil))
       (list "a file of a relative name, another's of that name where Emacs is" 1 "eah-other"
             (lambda (folder buffer plain send)
               (make-directory (concat folder "other/"))
               (with-current-buffer plain
                 (setq default-directory (concat folder "other/")
                       buffer-file-name "eah-rel.org"))
               (funcall send)
               (with-current-buffer plain (set-buffer-modified-p nil))
               (kill-buffer plain)
               (with-current-buffer (funcall another buffer "eah-other" folder)
                 (setq buffer-file-name (concat folder "eah-rel.org")))
               nil))
       (list "the name, where a file was kept" 1 "eah-notes.org"
             (lambda (folder buffer plain send)
               (with-current-buffer plain
                 (emacs-as-harness-test--save-to (concat folder "eah-notes.org")))
               (funcall send)
               (kill-buffer plain)
               (funcall another buffer "eah-notes.org" folder)
               nil))
       (list "the name it was given after the last message" 0 "eah-new"
             (lambda (folder buffer plain _)
               (with-current-buffer plain (rename-buffer "eah-new"))
               (kill-buffer plain)
               (funcall another buffer "eah-new" folder)
               nil)))
      collect (list case (emacs-as-harness-test--after sends target change))))))

; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
; IO-147: Canonical Org transcript encoding, Each section: BUFFER and FILE, and the paragraph on the writer
; UC-109: Resume a conversation, Main success scenario step 2 and Extension 1g
(deftest emacs-as-harness-knows-the-buffer-of-a-resumed-conversation ()
  (emacs-as-harness-test--call-about
   (lambda (folder buffer)
     (let ((other (concat folder "other/"))
           (number 0)
           (ids nil))
       (make-directory other)
       (doubles-with-provider (list emacs-as-harness-test--answer)
         (cl-labels
             ((resumed (name file)
                (let ((id (format "ses_kept%d" (setq number (1+ number)))))
                  (emacs-as-harness--resume
                   (emacs-as-harness--write-canonical-transcript
                    id nil (list nil name file))
                   (emacs-as-harness--default-provider))
                  id))
              (open-one (name file)
                (with-current-buffer (funcall buffer name other "kept text")
                  (setq buffer-file-name file)))
              (directory (id)
                (expand-file-name (emacs-as-harness-view-directory id))))
           (open-one "eah-kept" nil)
           (open-one "eah-renamed" (concat folder "notes.org"))
           (open-one "eah-\ufffd" nil)
           (open-one "eah-b" (concat folder "a\ufffd.org"))
           (open-one "eah-c" (concat folder "c.org"))
           (open-one "eah-far" "/eahtest/made-up/far.org")
           (write-region "" nil (concat other "b.org") nil 'silent)
           (make-symbolic-link (concat other "b.org") (concat folder "link.org"))
           (with-current-buffer (emacs-as-harness-test--open (concat other "b.org"))
             (rename-buffer "eah-linked-to"))
           ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
           (assert-equal folder (directory (resumed "link.org" (concat folder "link.org")))
                         "a link to the file of an open Buffer is not followed")
           ; IO-147: Canonical Org transcript encoding, Each section: FILE
           (let* ((relative (with-current-buffer (funcall buffer "eah-rel" other "rel text")
                              (setq buffer-file-name "rel.org")
                              (current-buffer)))
                  (id (emacs-as-harness-test--start-about relative))
                  (read (emacs-as-harness--read-transcript
                         (emacs-as-harness--transcript-path id))))
             (assert-equal (list nil (concat other "rel.org"))
                           (list (plist-get read :fault) (plist-get read :file))
                           "a file of a relative name is written with its whole path")
             ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
             (let* ((asked nil)
                    (file-name-handler-alist
                     (list (cons "\\`/eahfar:"
                                 (lambda (operation &rest arguments)
                                   (push operation asked)
                                   (let ((file-name-handler-alist nil))
                                     (apply operation arguments)))))))
               (with-current-buffer relative
                 (setq default-directory "/eahfar:h:~/"))
               (unwind-protect
                   (assert-equal '("/eahfar:h:~/rel.org" nil)
                                 (list (nth 2 (emacs-as-harness--about-buffer relative)) asked)
                                 "a relative name is made whole without asking")
                 (with-current-buffer relative
                   (setq default-directory other)))))
           (emacs-as-harness-test--counting
             (setq ids (list (resumed "eah-kept" nil)
                             (resumed "notes.org" (concat folder "notes.org"))
                             (resumed "eah-\ufffd" nil)
                             (resumed "a" (concat folder "a\ufffd.org"))
                             (resumed "eah-\ufffd" (concat folder "c.org"))
                             (resumed "far.org" "/eahtest/made-up/far.org")))
             ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
             (assert-equal
              (list other other folder folder other other)
              (mapcar #'directory ids)
              "by name, by file, by neither with U+FFFD in it, and by a file with it in the name alone")
             (assert-equal '("eah-renamed" "eah-\ufffd")
                           (list (plist-get (emacs-as-harness-conversation (nth 1 ids)) :buffer)
                                 (plist-get (emacs-as-harness-conversation (nth 2 ids)) :buffer)))
             (emacs-as-harness-conversation (nth 5 ids))
             ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
             (assert-equal 0 emacs-as-harness-test--asked))
           (emacs-as-harness-send-message (car ids) "Go on")
           (emacs-as-harness-test--ran-out)
           (with-current-buffer "eah-kept"
             (rename-buffer "eah-later"))
           (emacs-as-harness-send-message (car ids) "Again")
           (emacs-as-harness-test--ran-out)
           ; IO-147: Canonical Org transcript encoding, the paragraph on the writer
           (assert-equal
            t (with-temp-buffer
                (insert-file-contents (emacs-as-harness--transcript-path (car ids)))
                (and (search-forward "#+BUFFER: \"eah-later\"\n" nil t) t)))))))))

; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule and Examples 12 and 15
; IO-153: What an Extension can do with a Conversation, Each field: written and unwritten
; BR-101: A folder is taken for a Project where version control keeps it, Rule
(deftest emacs-as-harness-keeps-the-buffer-a-message-was-sent-about ()
  (emacs-as-harness-test--call-about
   (lambda (folder buffer)
     (let ((read (lambda (target)
                   (emacs-as-harness-test--calling `("read_buffer" ((target . ,target)))))))
       (doubles-with-provider
           (list
            emacs-as-harness-test--answer emacs-as-harness-test--answer
            (funcall read "eah-a.org") emacs-as-harness-test--answer
            emacs-as-harness-test--answer emacs-as-harness-test--answer
            emacs-as-harness-test--answer emacs-as-harness-test--answer
            (funcall read "eah-b2") emacs-as-harness-test--answer
            emacs-as-harness-test--answer
            (funcall read "eah-c2") emacs-as-harness-test--answer
            emacs-as-harness-test--answer
            (funcall read "eah-d") emacs-as-harness-test--answer
            emacs-as-harness-test--answer
            (funcall read "eah-g2") emacs-as-harness-test--answer
            emacs-as-harness-test--answer emacs-as-harness-test--answer
            (funcall read "eah-e2") emacs-as-harness-test--answer)
         (cl-labels
             ((again (name text)
                (kill-buffer name)
                (funcall buffer name folder text))
              (send (id)
                (prog1 (emacs-as-harness-send-message id "Again")
                  (emacs-as-harness-test--ran-out)))
              (named (id)
                (plist-get (emacs-as-harness-conversation id) :buffer))
              (given (id)
                (send id)
                (list (car (emacs-as-harness-test--results))
                      (emacs-as-harness-test--line))))
           ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Example 15
           (let ((id (emacs-as-harness-test--start-about
                      (funcall buffer "eah-a" folder "a text"))))
             (again "eah-a" "a again")
             ; UI-167: The reply where the Buffer of a Conversation is not open
             (let ((said nil))
               (with-fake emacs-as-harness--say (lambda (text) (push text said))
                 (send id))
               (assert-equal nil (seq-filter (lambda (text) (string-search "not open" text))
                                             said)
                             "nothing is said of a Buffer that is known again"))
             (with-current-buffer "eah-a"
               (emacs-as-harness-test--save-to (concat folder "eah-a.org")))
             (assert-equal (list (quote ("result" "a again\n"))
                                 (emacs-as-harness-test--about-words "eah-a.org"))
                           (given id) "saved to a file once known again"))
           ; UI-167: The reply where the Buffer of a Conversation is not open
           ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Example 7
           (let* ((id (emacs-as-harness-test--start-about
                       (funcall buffer "eah-h" folder "h text")))
                  (said nil)
                  (emacs-as-harness-event-functions
                   (list (lambda (event)
                           (when (eq (plist-get event :type) 'message)
                             (again "eah-h" "h again"))))))
             (with-fake emacs-as-harness--say (lambda (text) (push text said))
               (send id))
             (assert-equal nil (seq-filter (lambda (text) (string-search "not open" text))
                                           said)
                           "nothing is said of a Buffer that is open again"))
           ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
           (let ((id (emacs-as-harness-test--start-about
                      (funcall buffer "eah-b" folder "b text"))))
             (again "eah-b" "b again")
             (send id)
             (with-current-buffer "eah-b" (rename-buffer "eah-b2"))
             (assert-equal (list '("result" "b again")
                                 (emacs-as-harness-test--about-words "eah-b2"))
                           (given id) "renamed once known again"))
           (let ((id (emacs-as-harness-test--start-about
                      (funcall buffer "eah-c" folder "c text"))))
             (again "eah-c" "c again")
             (assert-equal "eah-c" (named id))
             (with-current-buffer "eah-c" (rename-buffer "eah-c2"))
             (assert-equal
              (list '("error" "eah-c2 is outside this Conversation, which is about eah-c alone")
                    (emacs-as-harness-test--about-words "eah-c" t))
              (given id) "renamed before any message"))
           ; IO-153: What an Extension can do with a Conversation, Each field: unwritten
           (let ((id (emacs-as-harness-test--start-about
                      (funcall buffer "eah-d" folder "d text"))))
             (with-current-buffer "eah-d" (rename-buffer "eah-d2"))
             (with-fake emacs-as-harness--change-transcript
                 (lambda (&rest _) (error "no room"))
               (assert-equal 'unwritten (send id)))
             (kill-buffer "eah-d2")
             (funcall buffer "eah-d" folder "d again")
             (assert-equal "eah-d" (named id) "a message unwritten changes nothing kept")
             (assert-equal (list '("result" "d again")
                                 (emacs-as-harness-test--about-words "eah-d"))
                           (given id)))
           ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
           (with-current-buffer (funcall buffer "eah-g" folder "g text")
             (with-fake read-string (lambda (&rest _)
                                      (again "eah-g" "g again")
                                      "Go on")
               (call-interactively 'emacs-as-harness-start-conversation)))
           (emacs-as-harness-test--ran-out)
           (let ((id (car (emacs-as-harness-conversations))))
             (with-current-buffer "eah-g" (rename-buffer "eah-g2"))
             (assert-equal (list '("result" "g again")
                                 (emacs-as-harness-test--about-words "eah-g2"))
                           (given id) "opened again while the question stood"))
           ; BR-101: A folder is taken for a Project where version control keeps it, Rule
           (let ((id (emacs-as-harness-test--start-about
                      (funcall buffer "eah-e" folder "e text")))
                 (started nil))
             (again "eah-e" "e again")
             (with-temp-buffer
               (setq-local emacs-as-harness-view-session-id id)
               (setq started (emacs-as-harness-test--start-about (current-buffer))))
             (with-current-buffer "eah-e" (rename-buffer "eah-e2"))
             (assert-equal (list '("result" "e again")
                                 (emacs-as-harness-test--about-words "eah-e2"))
                           (given started) "started from the view")
             (assert-equal '("eah-e2" "eah-e") (list (named started) (named id))))))))))

; IO-147: Canonical Org transcript encoding, Each section: BUFFER and FILE, and its refused examples
; IO-138: Canonical transcript message encoding, Format
(deftest emacs-as-harness-reads-back-the-buffer-a-transcript-names ()
  (let* ((emacs-as-harness-session-root (file-name-as-directory (make-temp-file "about-" t)))
         (emacs-as-harness-worktree-root (concat emacs-as-harness-session-root "worktrees/"))
         (name "a \"quoted\"\nsrc_x {SRC_y}")
         (file "/made-up/src_a \"b\".org"))
    (unwind-protect
        (let ((path (emacs-as-harness--write-canonical-transcript
                     "ses_about" nil (list nil name file))))
          (emacs-as-harness--append-response path "home" "Done" nil nil)
          (let ((read (emacs-as-harness--read-transcript path))
                (text (with-temp-buffer (insert-file-contents path) (buffer-string))))
            ; IO-147: Canonical Org transcript encoding, Each section: BUFFER and FILE
            (assert-equal (list nil nil name file "home")
                          (mapcar (lambda (key) (plist-get read key))
                                  '(:fault :root :buffer :file :provider)))
            (assert-equal t (and (string-search
                                  (concat "#+BUFFER: \"a \\\"quoted\\\"\\nsrc\\u005fx {SRC\\u005fy}\"\n"
                                          "#+FILE: \"/made-up/src\\u005fa \\\"b\\\".org\"\n"
                                          "#+PROVIDER: home\n")
                                  text)
                                 t)))
          ; IO-147: Canonical Org transcript encoding, its refused examples
          (assert-equal
           '((nil nil) (2 nil) (2 nil) (2 nil) (3 nil))
           (mapcar (lambda (header)
                     (write-region (concat "#+TITLE: Conversation\n" header
                                           "#+STARTUP: showall\n* Messages\n"
                                           "* Tool calls\n* Approvals\n* Branches\n\f\n")
                                   nil path nil 'silent)
                     (let ((read (emacs-as-harness--read-transcript path)))
                       (list (plist-get read :fault) (plist-get read :root))))
                   '("#+BUFFER: \"*notmuch*\"\n"
                     ""
                     "#+BUFFER: *notmuch*\n"
                     "#+BUFFER: 3\n"
                     "#+BUFFER: \"todo.org\"\n#+FILE: \"notes/todo.org\"\n"))
           "as written, neither line, a BUFFER that is no JSON string, and a FILE that is not absolute"))
      (delete-directory emacs-as-harness-session-root t))))

; UI-174: The name shown of a Buffer a Conversation is about, its words and cases 1 and 2
; BR-51: Nothing goes to another machine without the user's agreement, Rule
(deftest emacs-as-harness-shows-the-name-of-a-buffer-a-conversation-is-about ()
  (let* ((asked 0)
         (file-name-handler-alist
          (cons (cons "\\`/eahtest:" (lambda (&rest _) (setq asked (1+ asked)) nil))
                file-name-handler-alist))
         (abbreviated-home-dir nil)
         (home (expand-file-name "~/")))
    ; UI-174: The name shown of a Buffer a Conversation is about, its words and cases 1 and 2
    (assert-equal
     '("*notmuch*" "~/notes/todo.org" "Buffer mail" "Buffer *half"
       "Buffer a\\N{U+000A}b" "Buffer a\\\\nb" "Buffer a\\\\\\N{U+000A}b"
       "/eahtest:host:/a/b.org")
     (mapcar (lambda (entry)
               (emacs-as-harness--about-shown (list nil (car entry) (cadr entry))))
             (list '("*notmuch*" nil)
                   (list "todo.org" (concat home "notes/todo.org"))
                   '("mail" nil)
                   '("*half" nil)
                   '("a\nb" nil)
                   '("a\\nb" nil)
                   '("a\\\nb" nil)
                   '("b.org" "/eahtest:host:/a/b.org"))))
    ; UI-174: The name shown of a Buffer a Conversation is about, "without asking another machine"
    (assert-equal 0 asked)))

; IO-153: What an Extension can do with a Conversation, Each field: directory and buffer-shown
; UI-173: The view of one Conversation, "that Buffer's directory while it is open and the user's home directory once it is not"
(deftest emacs-as-harness-gives-an-extension-the-name-shown-and-the-directory-of-a-view ()
  (emacs-as-harness-test--call-about
   (lambda (folder buffer)
     (let ((other (funcall buffer "*eah-mail*" folder "mail text")))
       (doubles-with-provider (list emacs-as-harness-test--answer)
         (let* ((about (emacs-as-harness-test--start-about other))
                (project (doubles-start-conversation (concat folder "project/") "Go on")))
           (cl-flet ((told (id)
                       (list (plist-get (emacs-as-harness-conversation id) :buffer-shown)
                             (emacs-as-harness-view-directory id))))
             ; IO-153: What an Extension can do with a Conversation, Each field: directory and buffer-shown
             (assert-equal (list (list "*eah-mail*" folder)
                                 (list nil (concat folder "project/"))
                                 (list nil nil))
                           (list (told about) (told project) (told "ses_none")))
             (with-current-buffer other
               (rename-buffer "eah-post"))
             (assert-equal (list "Buffer eah-post" folder) (told about)
                           "the name the Buffer has now")
             (kill-buffer other)
             ; IO-153: What an Extension can do with a Conversation, Each field: buffer-shown, "open or not"
             ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Example 12
             (assert-equal (list "*eah-mail*" (file-name-as-directory (expand-file-name "~/")))
                           (let ((told (told about)))
                             (list (car told) (expand-file-name (cadr told))))
                           "the name it was last sent about, and the home directory")
             ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule and Example 7
             (make-directory (concat folder "other/"))
             (funcall buffer "*eah-mail*" (concat folder "other/") "mail again")
             (assert-equal (list "*eah-mail*" (concat folder "other/")) (told about)
                           "the Buffer opened again, and its directory"))))))))
