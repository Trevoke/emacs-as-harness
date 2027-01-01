;;; emacs-as-harness.el --- Conversations with a language model in Emacs -*- lexical-binding: t -*-

;; Copyright (C) 2026 Aldric Giacomoni

; ADR-33: Ship the harness as one Emacs package, from its own repository, Decision
; ADR-31: Show the list of Conversations and other panels with ETAF, apart from the core, Consequences
;; Author: Aldric Giacomoni
;; Version: 0.1.0
;; Package-Requires: ((emacs "31.1") (etaf "0.3.27"))
;; Keywords: tools, convenience
;; URL: https://github.com/Trevoke/emacs-as-harness

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; A language model works inside the Emacs you have open: it reads your
;; Buffers and files, edits in a Git worktree of its own, and can extend
;; Emacs itself once you have read the code and approved it.
;;
;; Start with M-x emacs-as-harness-start-conversation.  How to set your
;; server, and what the model can see, is at the URL above.

;;; Code:

; Emacs Lisp HTTP and JSON interfaces, Established facts
; HTTP clients for Emacs, What checks the certificate of a connection
(require 'cl-lib)
(require 'gnutls)
(require 'json)
(require 'nsm)
(require 'vc)
(require 'vc-git)
(require 'emacs-as-harness-escape)
; IO-138: Canonical transcript message encoding, Each field: text
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Reading an Org transcript back in Emacs, Org's own commas in a text
(autoload 'org-escape-code-in-string "org-src")
; ADR-3: Realize the harness in Emacs Lisp, Decision
(defgroup emacs-as-harness nil
  "Emacs harness"
  :group 'emacs)

; IO-154: Where the user's Extensions are kept, Each field: user-emacs-directory
; DD-22: Session storage root defcustom, SessionStorageRoot doc comment
(defvar emacs-as-harness--kept-directory
  (abbreviate-file-name (expand-file-name "emacs-as-harness/" user-emacs-directory))
  "The directory of what the harness keeps")

; DD-23: Worktree root defcustom, WorktreeRoot doc comment
(defcustom emacs-as-harness-worktree-root (concat emacs-as-harness--kept-directory "worktrees/")
  "Worktree root"
  :type 'directory
  :group 'emacs-as-harness)

; BR-38: Session storage root is configurable through a defcustom, Rule
; DD-22: Session storage root defcustom, SessionStorageRoot doc comment
(defcustom emacs-as-harness-session-root (concat emacs-as-harness--kept-directory "sessions/")
  "Session storage root"
  :type 'directory
  :group 'emacs-as-harness)

; BR-9: Raw API endpoint is configurable through a defcustom, Rule
; DD-6: Raw API endpoint defcustom, ProviderEndpoint doc comment
(defcustom emacs-as-harness-provider-endpoint "http://127.0.0.1:8080/v1"
  "Raw API endpoint"
  :type 'string
  :group 'emacs-as-harness)

; BR-10: Raw API model is configurable through a defcustom, Rule
; DD-7: Raw API model defcustom, ProviderModel doc comment
(defcustom emacs-as-harness-model nil
  "Raw API model"
  :type 'string
  :group 'emacs-as-harness)

; DD-18: Model provider, Provider doc comment
; IO-134: The form of an entry in the list of providers, Format and Each field
; Emacs Lisp HTTP and JSON interfaces, What the types of defcustom tell of a wrong value
(defcustom emacs-as-harness-providers nil
  "Model providers"
  :type '(repeat (cons string (plist :options ((:endpoint string)
                                               (:model string)
                                               (:key-function symbol)))))
  :group 'emacs-as-harness)

; DD-27: Provider time limit defcustom
; BR-44: A Tool's operation ends once, and in time, Rule
(defcustom emacs-as-harness-provider-seconds 600
  "How many seconds to wait while nothing comes of a provider's response.
A Tool's operation has as long, and nothing starts that time again."
  :type 'natnum
  :group 'emacs-as-harness)

; DD-26: Streaming defcustom
; IO-146: OpenAI-style raw API interaction messages, Each field: stream
(defcustom emacs-as-harness-streaming t
  "Whether to ask a model provider to send its response in pieces.
It holds for every provider alike.  Turn it off for one that refuses to be
asked."
  :type 'boolean
  :group 'emacs-as-harness)

; DD-24: Command settings
(defcustom emacs-as-harness-command-seconds 600
  "How long a command may run"
  :type 'natnum
  :group 'emacs-as-harness)

; DD-24: Command settings
(defcustom emacs-as-harness-command-output 100000
  "How many bytes of a command's output are kept"
  :type 'natnum
  :group 'emacs-as-harness)

; DD-24: Command settings
(defcustom emacs-as-harness-command-environment '("PATH" "LANG" "TERM")
  "The names of the environment variables a command is given"
  :type '(repeat string)
  :group 'emacs-as-harness)

; DD-24: Command settings
(defcustom emacs-as-harness-command-readable nil
  "Directories a command can read besides its Worktree and the system's programs"
  :type '(repeat directory)
  :group 'emacs-as-harness)

; BR-53: A model that keeps requesting Tools is stopped, Rule
; DD-21: Request limit defcustom, RequestsPerMessage doc comment
(defcustom emacs-as-harness-requests-per-message 50
  "Request limit"
  :type '(integer :match (lambda (_ value) (and (integerp value) (< 0 value))))
  :group 'emacs-as-harness)

; DD-22: Session storage root defcustom, SessionStorageRoot doc comment
; ADR-29: Keep canonical transcripts outside the Project, Decision
(defun emacs-as-harness--session-root ()
  "Session storage root"
  (expand-file-name emacs-as-harness-session-root))

; IO-8: Canonical transcript filename, Format and Each field
(defun emacs-as-harness--transcript-path (session-id)
  "Canonical transcript path"
  (expand-file-name (concat session-id ".org") (emacs-as-harness--session-root)))

; IO-8: Canonical transcript filename, Format and Each field
; UC-107: Inspect a project read-only, Extension 1e
; IO-147: Canonical Org transcript encoding, Format and Each section: coding
; A file's text can choose the encoding Emacs reads it in
(defconst emacs-as-harness--coding-line "# -*- mode: org; coding: utf-8 -*-"
  "The first line of a transcript")

; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; IO-147: Canonical Org transcript encoding, Format and Each section
; ADR-1: Use an Org-native canonical transcript, Decision
; BR-17: User source state changes only by a change the user approved, Example 2
; Emacs Lisp HTTP and JSON interfaces, The version control root is given abbreviated
; IO-147: Canonical Org transcript encoding, Each section: BUFFER and FILE
(defun emacs-as-harness--write-canonical-transcript (session-id project-root &optional about)
  "Canonical Org transcript, of the Project at PROJECT-ROOT, or ABOUT a Buffer"
  (let* ((root (emacs-as-harness--session-root))
         (path (emacs-as-harness--transcript-path session-id))
         ; IO-138: Canonical transcript message encoding, "written in UTF-8 with LF"
         (coding-system-for-write 'utf-8-unix))
    (make-directory root t)
    ; IO-8: Canonical transcript filename, Format
    ; Emacs Lisp HTTP and JSON interfaces, What a write that fails leaves
    ; Emacs Lisp HTTP and JSON interfaces, What tells that a file is there to be written over
    (when (file-regular-p path)
      (signal 'file-already-exists (list "File exists" path)))
    (let ((written nil))
      ; UC-107: Inspect a project read-only, Extension 1e
      ; Emacs Lisp HTTP and JSON interfaces, How making a file in a directory fails
      (unwind-protect
          (progn
            (with-temp-file path
              (insert emacs-as-harness--coding-line "\n"
                      "#+TITLE: Conversation\n")
              (if about
                  (emacs-as-harness--insert-about (cdr about))
                (insert "#+PROJECT: "
                        (file-name-as-directory (expand-file-name project-root))
                        "\n"))
              (insert "#+STARTUP: showall\n"
                      "* Messages\n"
                      "* Tool calls\n"
                      "* Approvals\n"
                      "* Branches\n"
                      "\f\n"))
            (setq written t))
        (unless written
          (ignore-errors (delete-file path)))))
    path))

; IO-147: Canonical Org transcript encoding, Each section: BUFFER and FILE
; What Org runs, by where it stands
(defun emacs-as-harness--header-string (text)
  "TEXT as a BUFFER or FILE line of a transcript holds it"
  (replace-regexp-in-string
   "\\([sS][rR][cC]\\)_" "\\1\\\\u005f"
   (emacs-as-harness--json (emacs-as-harness--unicode text)) t))

; IO-147: Canonical Org transcript encoding, Each section: BUFFER and FILE
(defun emacs-as-harness--insert-about (kept)
  "Insert at point the lines that name KEPT, the name and the file of a Buffer"
  (pcase-let ((`(,name ,file) kept))
    (insert "#+BUFFER: " (emacs-as-harness--header-string name) "\n")
    (when file
      (insert "#+FILE: " (emacs-as-harness--header-string file) "\n"))))

; IO-147: Canonical Org transcript encoding, the paragraph on the writer
; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 5
(defun emacs-as-harness--put-about (kept)
  "In the transcript in the Buffer, have BUFFER and FILE name KEPT"
  (goto-char (point-min))
  (when (re-search-forward "^#\\+BUFFER: .*\n\\(?:#\\+FILE: .*\n\\)?" nil t)
    (replace-match "")
    (emacs-as-harness--insert-about kept)))

; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
; IO-147: Canonical Org transcript encoding, Each section: FILE
; IO-153: What an Extension can do with a Conversation, Each field: file
; Emacs Lisp HTTP and JSON interfaces, A setq under a let of a Buffer's variable changes the bound value
(defun emacs-as-harness--about-buffer (buffer)
  "What a Conversation about BUFFER keeps of it: it, its name, and its file"
  (list buffer
        (buffer-name buffer)
        (when-let* ((file (buffer-file-name buffer)))
          (if (file-name-absolute-p file)
              file
            (let ((file-name-handler-alist nil))
              (expand-file-name
               file (or (buffer-local-toplevel-value 'default-directory buffer)
                        "/")))))))

(defvar emacs-as-harness--in-no-project nil
  "Of each directory already asked about, whether it is in no Project")

; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule and Example 10
; BR-101: A folder is taken for a Project where version control keeps it, Rule
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; Emacs Lisp HTTP and JSON interfaces, A setq under a let of a Buffer's variable changes the bound value
; Emacs Lisp HTTP and JSON interfaces, The version control root of a directory that is not there
(defun emacs-as-harness--in-no-project-p (buffer)
  "Whether BUFFER is in no Project, as far as can be told without another machine"
  (with-current-buffer buffer
    (let ((directory (buffer-local-toplevel-value 'default-directory buffer)))
      (cl-flet ((ask ()
                  (if (and directory
                           (not (file-remote-p directory))
                           (file-directory-p directory)
                           (let ((default-directory directory))
                             (not (emacs-as-harness--project-root))))
                      'none
                    'some)))
        (eq 'none (if emacs-as-harness--in-no-project
                      (with-memoization
                          (gethash directory emacs-as-harness--in-no-project)
                        (ask))
                    (ask)))))))

; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule and Examples 7, 8, and 10 to 13
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness--known-again (name file)
  "The open Buffer that is known by FILE, or where that is nil by NAME, or nil"
  (if file
      (let ((file-name-handler-alist nil))
        (get-file-buffer file))
    (when-let* ((buffer (get-buffer name))
                ((not (buffer-file-name buffer)))
                ((not (when-let* ((base (buffer-base-buffer buffer)))
                        (buffer-file-name base))))
                ((emacs-as-harness--in-no-project-p buffer)))
      buffer)))

; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule and Examples 7, 8, and 15
; IO-147: Canonical Org transcript encoding, Each section: BUFFER and FILE
(defun emacs-as-harness--about-now (about)
  "ABOUT, with the Buffer it is about now, and its name and file, where open"
  (pcase-let* ((`(,own ,name ,file) about)
               (buffer (cond ((buffer-live-p own) own)
                             ((and (not own) (string-search "\ufffd" (or file name)))
                              nil)
                             (t (emacs-as-harness--known-again name file)))))
    (if buffer (emacs-as-harness--about-buffer buffer) about)))

; UI-174: The name shown of a Buffer a Conversation is about, "The name of a remote file is made without asking another machine"
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness--about-shown (about)
  "The name of the Buffer of ABOUT, as the user is shown it"
  (pcase-let* ((`(,_ ,name ,file) about)
               (file-name-handler-alist nil)
               (shown (cond (file (abbreviate-file-name file))
                            ((and (string-prefix-p "*" name) (string-suffix-p "*" name)) name)
                            (t (concat "Buffer " name)))))
    (mapconcat #'emacs-as-harness-escape-unseen (split-string shown "\\\\") "\\\\")))

; UI-173: The view of one Conversation, "that Buffer's directory while it is open and the user's home directory once it is not"
(defun emacs-as-harness--about-directory (about)
  "The directory of a Buffer that shows a Conversation ABOUT a Buffer"
  (file-name-as-directory
   (if (buffer-live-p (car about))
       ; Emacs Lisp HTTP and JSON interfaces, A setq under a let of a Buffer's variable changes the bound value
       (buffer-local-toplevel-value 'default-directory (car about))
     "~/")))

; IO-146: OpenAI-style raw API interaction messages, Format and Each field: buffers
; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Examples 1 and 8
(defun emacs-as-harness--about-line (about)
  "The line that names the one Buffer of ABOUT"
  (pcase-let* ((`(,buffer ,name ,_) (emacs-as-harness--about-now about))
               (open (buffer-live-p buffer))
               (base (and open (or (buffer-base-buffer buffer) buffer))))
    (concat "[Told by Emacs. This Conversation is about the Buffer "
            (emacs-as-harness--buffer-words name)
            (and open (buffer-file-name base) (buffer-modified-p base) " (unsaved)")
            " alone."
            (and (not open) " It is not open.")
            "]")))

; UI-167: The reply where the Buffer of a Conversation is not open
; UC-111: Ask about a Buffer, Extension 2b
; UC-110: Get the model's answer in a Conversation, Extension 1c
(defun emacs-as-harness--say-not-open (conversation about)
  "Say that the Buffer of ABOUT is not open, where it is not.
Called as the run of CONVERSATION has started: nothing is said where no request
is under way, and so the message is not sent."
  (when-let* ((about)
              ((car (emacs-as-harness--conversation-run conversation)))
              (now (emacs-as-harness--about-now about))
              ((not (buffer-live-p (car now)))))
    (emacs-as-harness--say
     (format "%s is not open; the model cannot read it."
             (emacs-as-harness--about-shown now)))))

; BR-93: The model is told the names of the open Buffers with each message, Rule and Example 8
; BR-94: list_buffers names Emacs buffers and refuses undeclared operations, Rule and Example 3
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Describing the running Emacs from Emacs Lisp, Listing Buffers
(defun emacs-as-harness--listed-buffer-p (buffer)
  "Whether Emacs's own list of Buffers shows BUFFER"
  (or (not (string-prefix-p " " (buffer-name buffer)))
      (buffer-file-name buffer)))

; IO-146: OpenAI-style raw API interaction messages, Each field: buffers
(defvar-local emacs-as-harness--shows-session-id nil
  "The session_id of the Conversation this Buffer shows, where it is no view.")

; BR-93: The model is told the names of the open Buffers with each message, Rule and Example 7
; IO-153: What an Extension can do with a Conversation, Each field: view
(defun emacs-as-harness--buffer-conversation (buffer)
  "The session_id of the Conversation BUFFER shows, or nil"
  (or (buffer-local-value 'emacs-as-harness-view-session-id buffer)
      (buffer-local-value 'emacs-as-harness--shows-session-id buffer)))

; BR-93: The model is told the names of the open Buffers with each message, Rule and Examples 2, 3, and 7
; IO-146: OpenAI-style raw API interaction messages, Each field: buffers
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
(defun emacs-as-harness--buffer-place (buffer session-id root worktree)
  "Where BUFFER belongs for the Conversation of SESSION-ID.
ROOT is its Project's, and WORKTREE its Worktree's directory or nil, each as
`emacs-as-harness--top-names' gives it.
Return `shows', `copy', `here', or `elsewhere'."
  (cond
   ((equal (emacs-as-harness--buffer-conversation buffer) session-id) 'shows)
   ((and worktree (emacs-as-harness--directory-in-p
                   (buffer-local-value 'default-directory buffer) worktree))
    'copy)
   ((emacs-as-harness--directory-in-p
     (buffer-local-value 'default-directory buffer) root)
    'here)
   (t 'elsewhere)))

; IO-146: OpenAI-style raw API interaction messages, Each field: buffers
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
(defun emacs-as-harness--top-names (top)
  "The directory TOP as others are compared with it.
A cons of its name and its name with links followed, the latter nil where TOP
is remote.  Nil where TOP cannot be followed."
  (ignore-errors
    (let* ((remote (file-remote-p top))
           (name (if remote top (emacs-as-harness--plain-name top)))
           (file-name-handler-alist nil))
      (cons (file-name-as-directory (expand-file-name name))
            (and (not remote)
                 (emacs-as-harness--true-directory name))))))

; IO-146: OpenAI-style raw API interaction messages, Each field: buffers
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
(defun emacs-as-harness--directory-in-p (directory top)
  "Whether DIRECTORY is in TOP, with links followed where neither is remote.
TOP is as `emacs-as-harness--top-names' gives it."
  (and top
       (ignore-errors
         (let* ((follow (and (cdr top) (not (file-remote-p directory))))
                (file-name-handler-alist nil))
           (string-prefix-p
            (if follow (cdr top) (car top))
            (if follow
                (emacs-as-harness--true-directory directory)
              (file-name-as-directory (expand-file-name directory))))))))

; BR-93: The model is told the names of the open Buffers with each message, Rule and Example 6
; IO-146: OpenAI-style raw API interaction messages, Format and Each field: buffers
(defun emacs-as-harness--buffers-words (buffers)
  "The line that names BUFFERS, or nil where there is none.
BUFFERS are in the order they were used, each a list of its place, whether it
has unsaved changes, and its name."
  (let* ((ranked (sort (copy-sequence buffers)
                       :key (lambda (buffer)
                              (+ (if (eq (car buffer) 'elsewhere) 2 0)
                                 (if (nth 1 buffer) 0 1)))))
         (named (seq-take ranked 50))
         (parts
          (mapcar
           (pcase-lambda (`(,place . ,words))
             (let* ((is-there (lambda (buffer) (eq (car buffer) place)))
                    (those (seq-filter is-there named))
                    (more (- (seq-count is-there ranked) (length those))))
               (when (or those (> more 0))
                 (concat
                  " " words ": "
                  (mapconcat (lambda (buffer)
                               (concat (emacs-as-harness--buffer-words (nth 2 buffer))
                                       (and (nth 1 buffer) " (unsaved)")))
                             those ", ")
                  (cond ((= more 0) "")
                        (those (format ", and %d more" more))
                        (t (format "%d, not named" more)))
                  "."))))
           '((here . "Buffers open in this Project")
             (copy . "Open in the copy of it you work in")
             (elsewhere . "Open elsewhere")
             (shows . "Showing this Conversation")))))
    (when buffers
      (concat "[Told by Emacs." (apply #'concat parts) "]"))))

; IO-146: OpenAI-style raw API interaction messages, Each field: buffers, "A name is a JSON string"
; Emacs Lisp HTTP and JSON interfaces, What json-serialize gives
(defun emacs-as-harness--buffer-words (name)
  "NAME of a Buffer as the line has it"
  (emacs-as-harness--json
   (emacs-as-harness--unicode
    (if (length> name 200)
        (concat (substring name 0 200) "…")
      name))))

; BR-93: The model is told the names of the open Buffers with each message, Rule
; IO-146: OpenAI-style raw API interaction messages, Each field: buffers
(defun emacs-as-harness--buffers-line (session-id root)
  "The line that names the open Buffers to the Conversation of SESSION-ID.
ROOT is its Project's.  Nil where no Buffer is open."
  (let* ((worktree (emacs-as-harness--worktree session-id root))
         (worktree (and worktree (emacs-as-harness--top-names worktree)))
         (project (emacs-as-harness--top-names root)))
    (emacs-as-harness--buffers-words
     (mapcar (lambda (buffer)
               (let ((base (or (buffer-base-buffer buffer) buffer)))
                 (list (emacs-as-harness--buffer-place buffer session-id project worktree)
                       (and (buffer-file-name base) (buffer-modified-p base) t)
                       (buffer-name buffer))))
             (seq-filter #'emacs-as-harness--listed-buffer-p (buffer-list))))))

; UC-110: Get the model's answer in a Conversation, Main success scenario step 1
; IO-146: OpenAI-style raw API interaction messages, Each field: content and buffers
(defun emacs-as-harness--user-message (session-id root text &optional about)
  "The user's message TEXT to the Conversation of SESSION-ID, as it is sent now.
ROOT is its Project's, or nil where it is ABOUT a Buffer."
  (let* ((now (and about (emacs-as-harness--about-now about)))
         (line (if about
                   (emacs-as-harness--about-line now)
                 (emacs-as-harness--buffers-line session-id root))))
    `((role . "user") (content . ,text)
      ,@(and line `((buffers . ,line)))
      ; IO-147: Canonical Org transcript encoding, the paragraph on the writer
      ,@(and (buffer-live-p (car now)) `((about . ,(cdr now)))))))

; UC-107: Inspect a project read-only, Main success scenario step 2
; IO-146: OpenAI-style raw API interaction messages, Each field: messages, role, and content
; UC-111: Ask about a Buffer, Main success scenario step 2
(defun emacs-as-harness--messages-for-user-input (project-root user-message)
  "The messages that open with USER-MESSAGE, the user's, in PROJECT-ROOT or none"
  (let ((agents-file (and project-root (expand-file-name "AGENTS.md" project-root))))
    (append
     (when (and agents-file (file-exists-p agents-file))
       (with-temp-buffer
         (with-coding-priority '(utf-8)
           (insert-file-contents agents-file))
         (list (list (cons 'role "system") (cons 'content (buffer-string))))))
     (list user-message))))

; IO-9: Raw API session identifier generation, Format and Each field
(defun emacs-as-harness--new-session-id ()
  "Session identifier"
  (make-temp-name "ses_"))

; IO-140: Canonical transcript Tool call encoding, Each field
; IO-141: Canonical transcript Approval encoding, Each field: before and after
; Emacs Lisp HTTP and JSON interfaces, Established facts
(defun emacs-as-harness--escape-content (content)
  "Escaped content of a drawer's field"
  (substring (json-encode (emacs-as-harness--unicode content)) 1 -1))

; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 1
; IO-8: Canonical transcript filename, Format
; Emacs Lisp HTTP and JSON interfaces, What a write that fails leaves
(defun emacs-as-harness--replace-file (path)
  "Replace file"
  (let* ((file (file-truename path))
         (new (make-temp-file (concat file ".")))
         (write-region-inhibit-fsync nil))
    (unwind-protect
        (progn
          (when-let* ((modes (file-modes file)))
            (set-file-modes new modes))
          (write-region (point-min) (point-max) new nil 'silent)
          (rename-file new file t))
      (ignore-errors (delete-file new)))))

; IO-146: OpenAI-style raw API interaction messages, Each field: content and tool_calls
; IO-140: Canonical transcript Tool call encoding, Each field: message
; IO-138: Canonical transcript message encoding, Each field: tool_calls
; Emacs Lisp HTTP and JSON interfaces, What json-serialize gives
(defun emacs-as-harness--json (value)
  "JSON on a single line"
  (decode-coding-string (json-serialize value) 'utf-8))

; Emacs Lisp HTTP and JSON interfaces, What json-serialize gives
; Emacs Lisp HTTP and JSON interfaces, A regular expression over a wide range is slow to compile
(defun emacs-as-harness--unicode (text)
  "TEXT, what is no Unicode character as U+FFFD"
  (let ((plain (string-to-multibyte (substring-no-properties text)))
        (case-fold-search nil))
    (if (string-match-p "[^[:ascii:]]" plain)
        (replace-regexp-in-string "[\xd800-\xdfff\x110000-\x3fff7f\x3fff80-\x3fffff]" "\xfffd"
                                  plain)
      plain)))

; IO-146: OpenAI-style raw API interaction messages, Each field: content
; IO-138: Canonical transcript message encoding, Each field: content
(defconst emacs-as-harness--no-text "(The model wrote no text.)"
  "The text of an answer that has none")

; IO-146: OpenAI-style raw API interaction messages, Format and Each field: content
; IO-138: Canonical transcript message encoding, Each field: snapshot
; IO-146: OpenAI-style raw API interaction messages, Each field: reasoning_content, "kept and shown, and never sent"
; IO-138: Canonical transcript message encoding, Each field: cut_off
(defun emacs-as-harness--sent-message (message)
  "MESSAGE, as json-serialize takes it"
  (mapcar (lambda (field)
            (if (eq (car field) 'content)
                (cons 'content
                      (if (cdr field)
                          (emacs-as-harness--unicode
                           ; IO-146: OpenAI-style raw API interaction messages, Each field: content and buffers
                           (if-let* ((line (cdr (assq 'buffers message))))
                               (concat (cdr field) "\n\n" line)
                             (cdr field)))
                        :null))
              field))
          ; IO-138: Canonical transcript message encoding, Each field: snapshot
          ; IO-147: Canonical Org transcript encoding, Each section: FILE
          (seq-reduce (lambda (rest name) (assq-delete-all name rest))
                      '(snapshot thinking cut_off buffers about)
                      (copy-sequence message))))

; IO-147: Canonical Org transcript encoding, Each section
; IO-27: Canonical transcript fork encoding, Format
(defun emacs-as-harness--insert-drawer (next &rest fields)
  "Insert a drawer of FIELDS at the end of the section before NEXT
NEXT nil is for the last section."
  (emacs-as-harness--goto-section-end next)
  (apply #'emacs-as-harness--insert-drawer-here fields))

; IO-147: Canonical Org transcript encoding, Format and Each section: page-break
(defun emacs-as-harness--goto-section-end (next)
  "Move to before the section NEXT, or for the last section, NEXT nil,
to before the page break"
  (if (not next)
      (progn
        (goto-char (point-max))
        (search-backward "\f\n" (max (point-min) (- (point-max) 2)) t))
    (goto-char (point-min))
    (re-search-forward (format "^\\* %s$" next))
    (beginning-of-line)))

; IO-140: Canonical transcript Tool call encoding, Format
; IO-138: Canonical transcript message encoding, Format
(defun emacs-as-harness--insert-drawer-here (&rest fields)
  "Insert a drawer of FIELDS at point"
  (insert ":PROPERTIES:\n")
  (cl-loop for (name value) on fields by #'cddr
           ; IO-140: Canonical transcript Tool call encoding, Each field: message
           ; IO-141: Canonical transcript Approval encoding, Each field: asked, before, and after
           ; What Org runs, by where it stands
           when value do (insert ":" name ": "
                                 (replace-regexp-in-string
                                  "\\([sS][rR][cC]\\)_" "\\1\\\\u005f" value t)
                                 "\n"))
  (insert ":END:\n"))

; IO-147: Canonical Org transcript encoding, Each section: tool-calls and approvals
(defun emacs-as-harness--append-drawer (transcript next &rest fields)
  "Append an entry with a drawer of FIELDS to the section before NEXT"
  (emacs-as-harness--change-transcript
   transcript
   (lambda ()
     (emacs-as-harness--goto-section-end next)
     (apply #'emacs-as-harness--insert-entry-here fields))))

; IO-140: Canonical transcript Tool call encoding, Format and Each field: kind
; IO-141: Canonical transcript Approval encoding, Format and Each field: name
(defun emacs-as-harness--insert-entry-here (&rest fields)
  "Insert at point the entry whose drawer has FIELDS, with its heading"
  (insert "** "
          (capitalize (or (plist-get fields "answer" #'equal)
                          (gethash "type" (json-parse-string
                                           (plist-get fields "message" #'equal)))))
          "\n")
  (apply #'emacs-as-harness--insert-drawer-here fields))

; BR-50: A Conversation goes on only once its transcript is whole, Rule
; IO-147: Canonical Org transcript encoding, Each section
(defun emacs-as-harness--change-transcript (transcript change)
  "Call CHANGE in a Buffer that holds TRANSCRIPT, and write it back in one write"
  ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule and Example 3
  ; Emacs Lisp HTTP and JSON interfaces, What asks the user about a file another holds
  (let ((coding-system-for-read 'utf-8)
        (coding-system-for-write 'utf-8-unix))
    (with-temp-buffer
      (insert-file-contents transcript)
      (funcall change)
      (emacs-as-harness--replace-file transcript)))
  transcript)

; IO-149: Conversation export and provider-session references, the paragraph on the writer
; DD-18: Model provider, name
(defun emacs-as-harness--provider-name (provider)
  "The name of PROVIDER, or nil where it has none and its endpoint no host"
  (or (car provider)
      (plist-get (ignore-errors
                   (emacs-as-harness--endpoint-address (plist-get (cdr provider) :endpoint)))
                 :host)))

; IO-147: Canonical Org transcript encoding, Each section: PROVIDER
(defun emacs-as-harness--line-name (name)
  "NAME where a line of a transcript can hold it, else nil"
  (and name
       (string-match-p "[^ \t]" name)
       (not (string-match-p "[\n\r]" name))
       name))

; IO-147: Canonical Org transcript encoding, Format and Each section: PROVIDER
(defun emacs-as-harness--put-provider (name)
  "In the transcript in the Buffer, have the PROVIDER line name NAME, or none"
  (goto-char (point-min))
  ; IO-147: Canonical Org transcript encoding, Each section: BUFFER and FILE
  (when (re-search-forward "^#\\+\\(?:PROJECT\\|BUFFER\\): .*\n\\(?:#\\+FILE: .*\n\\)?" nil t)
    (when (looking-at "#\\+PROVIDER: .*\n")
      (replace-match ""))
    (when name
      (insert "#+PROVIDER: " name "\n"))))

; IO-147: Canonical Org transcript encoding, Each section: coding, STARTUP, and page-break, and the paragraph on the writer
(defun emacs-as-harness--complete-transcript ()
  "Put the first line, STARTUP, and the page break in the Buffer's transcript
where it lacks them"
  (goto-char (point-min))
  (when (looking-at-p "#\\+TITLE:")
    (insert emacs-as-harness--coding-line "\n"))
  (goto-char (point-min))
  (when (re-search-forward
         "\\`.*\n.*\n.*\n\\(?:#\\+PROVIDER: .*\n\\)?\\(\\)\\* Messages$" nil t)
    (goto-char (match-beginning 1))
    (insert "#+STARTUP: showall\n"))
  (goto-char (point-max))
  (unless (search-backward "\f\n" (max (point-min) (- (point-max) 2)) t)
    (unless (bolp)
      (insert "\n"))
    (insert "\f\n")))

; IO-138: Canonical transcript message encoding, Format, text, and Each field: text
; Reading an Org transcript back in Emacs, Org's own commas in a text
; What Org runs, by where it stands
(defun emacs-as-harness--insert-text (text)
  "Insert the block that holds TEXT of a message, or its thinking, at point"
  (insert "#+begin_example\n"
          (emacs-as-harness--map-src-commas
           (org-escape-code-in-string (emacs-as-harness--unicode text))
           (lambda (_) (insert ",")))
          "\n#+end_example\n"))

; IO-138: Canonical transcript message encoding, Format and Each field
(defun emacs-as-harness--insert-message-here
    (role content tool-calls snapshot &optional thinking cut-off buffers)
  "Insert a message at point"
  ; IO-138: Canonical transcript message encoding, Each field: name
  (insert "** " (pcase role ("system" "System") ("user" "You") (_ "Assistant")) "\n")
  (emacs-as-harness--insert-drawer-here
   "role" role
   ; IO-138: Canonical transcript message encoding, Each field: VISIBILITY
   "VISIBILITY" (and (equal role "system") "folded")
   ; IO-138: Canonical transcript message encoding, Each field: buffers
   "buffers" buffers
   "tool_calls" (and (length> tool-calls 0) (emacs-as-harness--json tool-calls))
   "snapshot" snapshot
   ; IO-138: Canonical transcript message encoding, Each field: cut_off
   "cut_off" (and cut-off "t"))
  ; IO-138: Canonical transcript message encoding, Each field: content and text
  (when content
    (emacs-as-harness--insert-text content))
  ; IO-138: Canonical transcript message encoding, Format, thought, and Each field: thinking
  (when thinking
    (insert "*** Thinking\n")
    ; IO-138: Canonical transcript message encoding, Each field: VISIBILITY
    (emacs-as-harness--insert-drawer-here "VISIBILITY" "folded")
    (emacs-as-harness--insert-text thinking)))

; IO-147: Canonical Org transcript encoding, Each section: messages, and the paragraph on the writer
(defun emacs-as-harness--insert-message (&rest message)
  "Insert MESSAGE at the end of the section Messages"
  (emacs-as-harness--complete-transcript)
  (emacs-as-harness--goto-section-end "Tool calls")
  (apply #'emacs-as-harness--insert-message-here message))

; IO-138: Canonical transcript message encoding, Format and the paragraph on the writer
(defun emacs-as-harness--append-message
    (transcript role content
                &optional tool-calls snapshot thinking cut-off buffers about)
  "Append message, and where ABOUT is given name it as the Buffer"
  (emacs-as-harness--change-transcript
   transcript
   (lambda ()
     ; IO-147: Canonical Org transcript encoding, the paragraph on the writer
     (when about
       (emacs-as-harness--put-about about))
     (emacs-as-harness--insert-message
      role content tool-calls snapshot thinking cut-off buffers))))

; IO-147: Canonical Org transcript encoding, Each section: PROVIDER
(defun emacs-as-harness--append-response
    (transcript name content tool-calls snapshot &optional thinking)
  "Append the model's message, and name NAME as the provider, in one write"
  (emacs-as-harness--change-transcript
   transcript
   (lambda ()
     (emacs-as-harness--put-provider name)
     (emacs-as-harness--insert-message "assistant" content tool-calls snapshot thinking))))

; IO-140: Canonical transcript Tool call encoding, Format and Each field
(defun emacs-as-harness--tool-fields (tool-call-id message)
  "The fields of the drawer of a Tool interaction message"
  (list "tool_call_id" (emacs-as-harness--escape-content tool-call-id)
        "message" message))

; IO-140: Canonical transcript Tool call encoding, Format
(defun emacs-as-harness--append-tool-message (transcript tool-call-id message)
  "Append Tool interaction message"
  (apply #'emacs-as-harness--append-drawer
         transcript "Approvals"
         (emacs-as-harness--tool-fields tool-call-id message)))

; IO-138: Canonical transcript message encoding, Format, old-message, and Each field: content
; IO-140: Canonical transcript Tool call encoding, Each field
(defun emacs-as-harness--unescape-content (content)
  "Unescaped message content"
  (json-parse-string (concat "\"" content "\"")))

; IO-106: Tool interaction messages, Format and Each field
(defun emacs-as-harness--read-tool-message (line)
  "The Tool interaction message LINE holds; signal an error where it is none"
  (let ((message (json-parse-string line)))
    (unless (and (stringp (gethash "operation" message))
                 (pcase (gethash "type" message)
                   ("request" (hash-table-p (gethash "arguments" message)))
                   ("result" (stringp (gethash "content" message)))
                   ("error" (stringp (gethash "message" message)))
                   ("refusal" (stringp (gethash "reason" message)))))
      (error "No Tool interaction message"))
    message))

; IO-146: OpenAI-style raw API interaction messages, Each field: tool_calls
; IO-138: Canonical transcript message encoding, Each field: tool_calls
(defun emacs-as-harness--read-tool-calls (line)
  "The Tool calls LINE holds; signal an error where it holds none"
  (let ((calls (json-parse-string line)))
    (unless (and (vectorp calls) (length> calls 0)
                 (seq-every-p #'emacs-as-harness--tool-call-p calls))
      (error "No Tool calls"))
    calls))

; UI-79: The reply where a transcript cannot be read, the line, and case 1
(defun emacs-as-harness--read-fault (position)
  "Throw `fault' with the line of POSITION, or with none where it is nil"
  (throw 'fault (list :fault (and position (line-number-at-pos position)))))

; IO-138: Canonical transcript message encoding, Format and Each field
; IO-140: Canonical transcript Tool call encoding, Format and Each field
(defun emacs-as-harness--read-drawer (names)
  "Read the drawer that begins at point, whose fields are among NAMES, in order
Return for each field, the last first, its name, value, and position."
  (let ((at (point))
        (fields nil))
    (forward-line)
    (while (and (not (looking-at-p ":END:$"))
                (looking-at ":\\([A-Za-z_]+\\):\\(?: \\(.*\\)\\)?$"))
      (unless (setq names (member (match-string 1) names))
        (emacs-as-harness--read-fault (point)))
      ; IO-140: Canonical transcript Tool call encoding, Each field: message
      ; IO-141: Canonical transcript Approval encoding, Each field: asked, before, and after
      ; What Org runs, by where it stands
      (push (list (pop names)
                  (let ((value (or (match-string-no-properties 2) "")))
                    (save-match-data
                      (replace-regexp-in-string
                       "\\([sS][rR][cC]\\)\\\\u005f" "\\1_" value t)))
                  (point))
            fields)
      (forward-line))
    ; UI-79: The reply where a transcript cannot be read, the line
    (unless (looking-at-p ":END:$")
      (emacs-as-harness--read-fault
       (if (or (eobp) (looking-at-p "\\*\\|:PROPERTIES:$")) at (point))))
    (forward-line)
    fields))

; UI-79: The reply where a transcript cannot be read, the line
(defun emacs-as-harness--read-field (field parse)
  "FIELD's value as PARSE reads it, or nil without FIELD"
  (when field
    (condition-case nil
        (funcall parse (nth 1 field))
      (error (emacs-as-harness--read-fault (nth 2 field))))))

; IO-138: Canonical transcript message encoding, Each field: text
; What Org runs, by where it stands
(defun emacs-as-harness--map-src-commas (text change)
  "Return TEXT with CHANGE called at each place of a comma after a src.
CHANGE is called with point at the place, and whether a comma is there.  The
place is that before the _ where a name and then [ or { follow."
  (with-temp-buffer
    (insert text)
    (let ((case-fold-search t)
          (places nil))
      (goto-char (point-min))
      (while (re-search-forward "[[{]" nil t)
        (let ((after (point))
              (last (- (point) 2)))
          (backward-char)
          (skip-chars-backward "^ \t\n[{")
          (while (and (< (point) last) (re-search-forward "src\\(,*\\)_" last t))
            (push (cons (1- (point)) (< (match-beginning 1) (match-end 1)))
                  places))
          (goto-char after)))
      (pcase-dolist (`(,place . ,some) places)
        (goto-char place)
        (funcall change some)))
    (buffer-string)))

; IO-138: Canonical transcript message encoding, Each field: text
; Reading an Org transcript back in Emacs, Org's own commas in a text
(defun emacs-as-harness--unescape-text (text)
  "TEXT of a message without the commas the writer put in"
  (emacs-as-harness--map-src-commas
   (replace-regexp-in-string
    "^\\([ \t]*\\),\\(,*\\(?:\\*\\|#\\+\\)\\)" "\\1\\2" text)
   (lambda (some)
     (when some
       (delete-char -1)))))

; IO-138: Canonical transcript message encoding, "written in UTF-8"
; Reading an Org transcript back in Emacs, A search for the characters that are no Unicode
(defconst emacs-as-harness--unicode-syntax
  (let ((table (make-char-table 'syntax-table (string-to-syntax "w"))))
    (modify-syntax-entry '(#xd800 . #xdfff) "." table)
    (modify-syntax-entry '(#x110000 . #x3fffff) "." table)
    table)
  "A syntax table in which a word is of the characters of Unicode alone")

; IO-138: Canonical transcript message encoding, Format, text, and Each field: text
; UI-79: The reply where a transcript cannot be read, the line
(defun emacs-as-harness--read-text ()
  "Read the block of a text that begins at point, or return nil where none does"
  (let ((case-fold-search nil)
        (begin (point)))
    (when (looking-at-p "#\\+begin_example$")
      (forward-line)
      (let ((start (point)))
        (unless (and (re-search-forward "^#\\+end_example$" nil t)
                     (< start (match-beginning 0)))
          (emacs-as-harness--read-fault begin))
        (let ((end (1- (match-beginning 0))))
          (forward-line)
          ; IO-138: Canonical transcript message encoding, Format, escaped-text
          (save-excursion
            (goto-char start)
            (when (re-search-forward "^[ \t]*\\(?:\\*\\|#\\+\\)" end t)
              (let ((line (match-beginning 0)))
                ; UI-79: The reply where a transcript cannot be read, the line
                (goto-char start)
                (emacs-as-harness--read-fault
                 (if (re-search-forward "^#\\+begin_example$" end t) begin line)))))
          ; IO-138: Canonical transcript message encoding, "written in UTF-8"
          (save-excursion
            (goto-char start)
            (with-syntax-table emacs-as-harness--unicode-syntax
              (skip-syntax-forward "w" end))
            (when (< (point) end)
              (emacs-as-harness--read-fault (point))))
          (emacs-as-harness--unescape-text
           (buffer-substring-no-properties start end)))))))

; IO-138: Canonical transcript message encoding, Format and Example, refused
(defun emacs-as-harness--read-own-drawer (heading names)
  "Read the drawer under the heading at HEADING, point being at the line below it
Its fields are among NAMES.  Return its position and its fields."
  (unless (looking-at-p ":PROPERTIES:$")
    (emacs-as-harness--read-fault
     (if (looking-at-p "[ \t]+:PROPERTIES:") (point) heading)))
  (let* ((at (point))
         (fields (emacs-as-harness--read-drawer names))
         (visibility (assoc "VISIBILITY" fields)))
    ; IO-138: Canonical transcript message encoding, Each field: VISIBILITY
    (when (and visibility (not (equal (cadr visibility) "folded")))
      (emacs-as-harness--read-fault (nth 2 visibility)))
    (cons at fields)))

; UC-109: Resume a conversation, Main success scenario step 2 and Extension 2a
; IO-138: Canonical transcript message encoding, Format and Each field
; IO-146: OpenAI-style raw API interaction messages, Each field: role, content, and tool_calls
; Reading an Org transcript back in Emacs, org-element cannot parse a long first drawer
(defun emacs-as-harness--read-message ()
  "Read the message at point, in either form, and return it after its position
Throw `fault' where it is out of its form."
  (let ((case-fold-search nil)
        (at (point))
        (fields nil)
        (content nil)
        (thinking nil)
        (thinking-at nil)
        (headed (looking-at-p "\\*\\* ")))
    (if (not headed)
        ; IO-138: Canonical transcript message encoding, Format, old-message, and Each field: content and thinking
        (setq fields (emacs-as-harness--read-drawer
                      '("role" "thinking" "content" "tool_calls" "snapshot" "cut_off"))
              content (emacs-as-harness--read-field
                       (assoc "content" fields) #'emacs-as-harness--unescape-content)
              thinking (emacs-as-harness--read-field
                        (assoc "thinking" fields) #'emacs-as-harness--unescape-content)
              thinking-at (nth 2 (assoc "thinking" fields)))
      ; IO-138: Canonical transcript message encoding, Format and Each field: name, "the harness goes by role"
      (forward-line)
      (pcase-let ((`(,drawer-at . ,drawer)
                   (emacs-as-harness--read-own-drawer
                    at '("role" "VISIBILITY" "buffers" "tool_calls" "snapshot" "cut_off"))))
        (setq at drawer-at
              fields drawer
              content (emacs-as-harness--read-text)))
      ; IO-138: Canonical transcript message encoding, Format, thought
      (when (looking-at-p "\\*\\*\\* Thinking$")
        (setq thinking-at (point))
        (forward-line)
        (pcase-let ((`(,drawer-at . ,drawer)
                     (emacs-as-harness--read-own-drawer thinking-at '("VISIBILITY"))))
          (unless drawer
            (emacs-as-harness--read-fault drawer-at)))
        (unless (setq thinking (emacs-as-harness--read-text))
          ; UI-79: The reply where a transcript cannot be read, the line
          (emacs-as-harness--read-fault
           (if (looking-at-p "\\*\\|\f$") thinking-at (point))))))
    (let ((role (cadr (assoc "role" fields)))
          (calls (emacs-as-harness--read-field
                  (assoc "tool_calls" fields) #'emacs-as-harness--read-tool-calls))
          (snapshot (cadr (assoc "snapshot" fields)))
          ; IO-138: Canonical transcript message encoding, Each field: buffers
          (buffers (cadr (assoc "buffers" fields)))
          ; IO-138: Canonical transcript message encoding, Each field: cut_off
          (cut-off (assoc "cut_off" fields)))
      (unless (member role '("system" "user" "assistant"))
        (emacs-as-harness--read-fault (or (nth 2 (assoc "role" fields)) at)))
      ; IO-138: Canonical transcript message encoding, Format and Each field: buffers
      (when (and buffers (not (equal role "user")))
        (emacs-as-harness--read-fault (nth 2 (assoc "buffers" fields))))
      (unless (equal role "assistant")
        (when thinking
          (emacs-as-harness--read-fault thinking-at))
        (when calls
          (emacs-as-harness--read-fault (nth 2 (assoc "tool_calls" fields))))
        (unless content
          ; UI-79: The reply where a transcript cannot be read, the line
          (emacs-as-harness--read-fault
           (if (and headed (not (or (eobp) (looking-at-p "\\*\\|\f$"))))
               (point)
             at))))
      ; IO-138: Canonical transcript message encoding, Each field: cut_off
      ; UI-79: The reply where a transcript cannot be read, case 1
      (when cut-off
        (unless (and (equal role "assistant") (equal (cadr cut-off) "t"))
          (emacs-as-harness--read-fault (nth 2 cut-off)))
        (dolist (name '("tool_calls" "snapshot"))
          (when-let* ((field (assoc name fields)))
            (emacs-as-harness--read-fault (nth 2 field)))))
      ; IO-138: Canonical transcript message encoding, Format and Each field: text
      (unless (or (not headed) (eobp) (looking-at-p "\\*\\|\f$"))
        (emacs-as-harness--read-fault (point)))
      ; IO-138: Canonical transcript message encoding, Each field: content and text
      (cons at `((role . ,role)
                 (content
                  . ,(or content
                         (and (equal role "assistant")
                              (not calls) (not cut-off)
                              emacs-as-harness--no-text)))
                 ,@(and buffers `((buffers . ,buffers)))
                 ,@(and thinking `((thinking . ,thinking)))
                 ,@(and calls `((tool_calls . ,calls)))
                 ,@(and snapshot `((snapshot . ,snapshot)))
                 ,@(and cut-off (list (cons 'cut_off t))))))))

; UI-181: The words that ask which Conversation to resume, "Where the first message cannot be read"
; IO-138: Canonical transcript message encoding, Each field: text, "Whatever else it holds"
(defun emacs-as-harness--first-user-text ()
  "The content of the user's first message of the transcript in the Buffer
Nil where there is none, or a message up to it is out of its form."
  (let ((found
         (catch 'fault
           (let ((case-fold-search nil)
                 (first nil))
             (goto-char (point-min))
             (when (re-search-forward "^\\* Messages$" nil t)
               (forward-line)
               (while (and (not first) (looking-at-p ":PROPERTIES:$\\|\\*\\* "))
                 (let ((message (cdr (emacs-as-harness--read-message))))
                   (when (equal (cdr (assq 'role message)) "user")
                     (setq first (cdr (assq 'content message)))))))
             first))))
    (and (stringp found) found)))

; IO-147: Canonical Org transcript encoding, Each section: BUFFER and FILE, and its refused examples
; IO-138: Canonical transcript message encoding, Format
(defun emacs-as-harness--read-header (key)
  "What the line of KEY at point holds as a JSON string, or nil"
  (when (looking-at (concat "#\\+" key ": \\(.*\\)$"))
    (let ((value (ignore-errors (json-parse-string (match-string-no-properties 1)))))
      (and (stringp value) value))))

; UC-109: Resume a conversation, Main success scenario step 2 and Extension 2a
; UI-79: The reply where a transcript cannot be read, the line, and case 1
; IO-147: Canonical Org transcript encoding, Format and Each section
; IO-138: Canonical transcript message encoding, Format and Each field
; IO-140: Canonical transcript Tool call encoding, Format, Each field, and the paragraph on the writer
; IO-141: Canonical transcript Approval encoding, Format and Example, refused
; IO-27: Canonical transcript fork encoding, Format, Each field, and Example, refused
; IO-146: OpenAI-style raw API interaction messages, Each field: role, content, tool_calls, and tool_call_id
; BR-54: Every Tool call has an answer before the model is sent more, Rule
; IO-147: Canonical Org transcript encoding, Format and Each section: PROVIDER
; UC-109: Resume a conversation, Main success scenario step 2
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Reading an Org transcript back in Emacs, org-element cannot parse a long first drawer
(defun emacs-as-harness--read-transcript (path)
  "What the transcript at PATH holds, or the line at fault.
Return (:root ROOT :buffer BUFFER :file FILE :provider NAME :messages MESSAGES
:requested N :approved CALLS :fork FORK).  ROOT is nil where it is about a
Buffer, whose name is BUFFER and whose file is FILE.  NAME is that of the provider that last
responded, or nil.  N counts the calls of the last assistant message that
requested Tools whose request is there, CALLS are the calls of MESSAGES the
user approved, and FORK is (SOURCE . ANSWER) for a fork, nil otherwise.  Return
\(:fault LINE), with nil for LINE where no line is at fault."
  (condition-case nil
      (catch 'fault
        (with-temp-buffer
          (let ((coding-system-for-read 'utf-8))
            (insert-file-contents path))
          (let ((case-fold-search nil)
                (root nil) (about nil) (file nil)
                (provider nil) (messages nil) (entries nil) (requested 0)
                (approvals nil) (asked nil) (approved nil) (fork nil))
            (cl-labels
                ((fault (position)
                   (emacs-as-harness--read-fault position))
                 (parsed (field parse)
                   (emacs-as-harness--read-field field parse))
                 (drawer (names)
                   (emacs-as-harness--read-drawer names)))
              ; IO-147: Canonical Org transcript encoding, Format and Each section: coding
              (when (looking-at-p (concat (regexp-quote emacs-as-harness--coding-line) "$"))
                (forward-line))
              (unless (looking-at-p "#\\+TITLE: Conversation$")
                (fault (and (not (eobp)) (point))))
              (forward-line)
              ; IO-147: Canonical Org transcript encoding, Each section: BUFFER and FILE, and its refused examples
              (if (looking-at-p "#\\+BUFFER:")
                  (progn
                    (unless (setq about (emacs-as-harness--read-header "BUFFER"))
                      (fault (point)))
                    (forward-line)
                    (when (looking-at-p "#\\+FILE:")
                      (unless (and (setq file (emacs-as-harness--read-header "FILE"))
                                   (file-name-absolute-p file))
                        (fault (point)))
                      (forward-line)))
                (unless (looking-at "#\\+PROJECT: \\(.*\\)$")
                  (fault (and (not (eobp)) (not (looking-at-p "\\* Messages$")) (point))))
                (unless (file-name-absolute-p (setq root (match-string-no-properties 1)))
                  (fault (point)))
                (forward-line))
              ; IO-147: Canonical Org transcript encoding, Format and Each section: PROVIDER
              (when (looking-at-p "#\\+PROVIDER:")
                (unless (and (looking-at "#\\+PROVIDER: \\(.*\\)$")
                             (setq provider (emacs-as-harness--line-name
                                             (match-string-no-properties 1))))
                  (fault (point)))
                (forward-line))
              ; IO-147: Canonical Org transcript encoding, Format and Each section: STARTUP
              (when (looking-at-p "#\\+STARTUP: showall$")
                (forward-line))
              (pcase-dolist
                  (`(,heading ,headings ,names ,read)
                   (list
                    (list
                     "Messages" nil nil
                     (lambda ()
                       (push (emacs-as-harness--read-message) messages)))
                    (list
                     "Tool calls" "\\*\\* \\(Request\\|Result\\|Refusal\\|Error\\)$"
                     '("tool_call_id" "message")
                     (lambda (at fields)
                       (let ((id (parsed (assoc "tool_call_id" fields)
                                         #'emacs-as-harness--unescape-content))
                             (message (parsed (assoc "message" fields)
                                              #'emacs-as-harness--read-tool-message)))
                         (unless (and id message)
                           (fault at))
                         (push (list at id message (cadr (assoc "message" fields)))
                               entries))))
                    (list
                     "Approvals" "\\*\\* \\(Approved\\|Refused\\)$"
                     '("tool_call_id" "asked" "answer" "time" "before" "after")
                     (lambda (at fields)
                       (unless (length= fields 6)
                         (fault at))
                       (push (mapcar (lambda (name) (cadr (assoc name fields)))
                                     '("tool_call_id" "asked" "answer"))
                             approvals)))
                    ; IO-27: Canonical transcript fork encoding, Format, Each field, and Example, refused
                    (list
                     "Branches" nil '("source_session_id" "source_answer")
                     (lambda (at fields)
                       (let ((source (assoc "source_session_id" fields))
                             (answer (assoc "source_answer" fields)))
                         (unless (and source answer (not fork))
                           (fault at))
                         (when (string-empty-p (cadr source))
                           (fault (nth 2 source)))
                         (unless (string-match-p "\\`[1-9][0-9]*\\'" (cadr answer))
                           (fault (nth 2 answer)))
                         (setq fork (cons (cadr source)
                                          (string-to-number (cadr answer)))))))))
                (unless (looking-at-p (concat "\\* " heading "$"))
                  ; UI-79: The reply where a transcript cannot be read, case 1
                  ; IO-147: Canonical Org transcript encoding, Format and Each section: page-break
                  (fault (and (not (looking-at-p "\\(?:\f\n\\)?\\'"))
                              (not (and (looking-at-p "\\* \\(Tool calls\\|Approvals\\|Branches\\)$")
                                        (not (save-excursion
                                               (re-search-forward
                                                (concat "^\\* " heading "$") nil t)))))
                              (point))))
                (forward-line)
                ; IO-138: Canonical transcript message encoding, Format
                ; IO-140: Canonical transcript Tool call encoding, Format and Each field: kind
                ; IO-141: Canonical transcript Approval encoding, Format and Each field: name
                (if names
                    (while (or (looking-at-p ":PROPERTIES:$")
                               (and headings (looking-at-p headings)))
                      (if (looking-at-p ":")
                          (funcall read (point) (drawer names))
                        (let ((at (point)))
                          (forward-line)
                          (pcase-let ((`(,drawer-at . ,fields)
                                       (emacs-as-harness--read-own-drawer at names)))
                            (funcall read drawer-at fields)))))
                  (while (looking-at-p ":PROPERTIES:$\\|\\*\\* ")
                    (funcall read))))
              ; IO-147: Canonical Org transcript encoding, Format and Each section: page-break
              (when (looking-at-p "\f\n\\'")
                (goto-char (point-max)))
              (unless (eobp)
                (fault (point)))
                (setq entries (nreverse entries))
                ; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
                (let ((left (nreverse messages))
                      (read nil))
                  (while left
                    (pcase-let ((`(,at . ,message) (pop left)))
                      (push message read)
                      (when-let* ((calls (cdr (assq 'tool_calls message))))
                        (setq requested 0)
                        (seq-doseq (call calls)
                          (let ((id (gethash "id" call))
                                (operation (gethash "name" (gethash "function" call))))
                            (cl-flet ((take (request)
                                        (when entries
                                          (pcase-let ((`(,entry-at ,entry-id ,entry ,text)
                                                       (pop entries)))
                                            (unless (and (equal entry-id id)
                                                         (equal (gethash "operation" entry) operation)
                                                         (eq request (equal (gethash "type" entry)
                                                                            "request")))
                                              (fault entry-at))
                                            text))))
                              (if-let* ((request (take t)))
                                  (progn
                                    (push (list (emacs-as-harness--escape-content id) request call)
                                          asked)
                                    (cl-incf requested)
                                    (if-let* ((text (take nil)))
                                        (push `((role . "tool") (tool_call_id . ,id) (content . ,text))
                                              read)
                                      (when left
                                        (fault at))))
                                (when left
                                  (fault at)))))))))
                  (when entries
                    (fault (car (car entries))))
                  ; IO-141: Canonical transcript Approval encoding, Each field: tool_call_id, asked, and answer, and the paragraph on the writer
                  (let ((calls (nreverse asked)))
                    (pcase-dolist (`(,id ,request ,answer) (nreverse approvals))
                      (when-let* ((found (cl-member-if (lambda (call)
                                                         (and (equal (car call) id)
                                                              (equal (cadr call) request)))
                                                       calls)))
                        (when (equal answer "approved")
                          (push (nth 2 (car found)) approved))
                        (setq calls (cdr found)))))
                  (nconc (list :root (and root (emacs-as-harness--plain-name root)) :buffer about :file file
                                :provider provider :messages (nreverse read)
                                :requested requested :approved approved)
                         (and fork (list :fork fork))))))))
    (error (list :fault nil))))

; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision
; IO-146: OpenAI-style raw API interaction messages, Each field: endpoint
(defun emacs-as-harness--endpoint-address (endpoint)
  "Endpoint address"
  (let ((case-fold-search t))
    (when (string-match "\\`http\\(s\\)?://\\(\\[[0-9a-f:.]+]\\|[a-z0-9._-]+\\)\\(?::\\([0-9]+\\)\\)?\\(/[!-~]*\\)?\\'"
                        endpoint)
      (let* ((tls (match-string 1 endpoint))
             (host (match-string 2 endpoint))
             (port (match-string 3 endpoint))
             (path (or (match-string 4 endpoint) ""))
             (number (if port (string-to-number port) (if tls 443 80))))
        (when (<= 1 number 65535)
          (list :tls (and tls t)
                :host (string-trim host "\\[" "]")
                :port number
                :host-header (if port (concat host ":" port) host)
                :path (string-trim-right path "/")))))))

; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
; HTTP clients for Emacs, What ends an HTTP response
(defun emacs-as-harness--response-start (lines)
  "Status code, and what is read next"
  (let* ((values (lambda (name)
                   (mapcan (lambda (line)
                             (when (string-match (concat "\\`" name ":\\(.*\\)\\'") line)
                               (split-string (downcase (match-string 1 line)) "," t "[ \t]+")))
                           (cdr lines))))
         (codings (funcall values "transfer-encoding"))
         (lengths (delete-dups (funcall values "content-length")))
         (status (and (string-match "\\`HTTP/1\\.[0-9] \\([0-9][0-9][0-9]\\)\\(?: \\|\\'\\)"
                                    (car lines))
                      (string-to-number (match-string 1 (car lines))))))
    (cons status
          (cond
           ((null status) 'unreadable)
           ((and (<= 100 status 199) (/= status 101)) '(head))
           ((memq status '(101 204 304)) 'unreadable)
           (codings (if (equal codings '("chunked")) '(size) 'unreadable))
           ((null lengths) '(all))
           ((and (null (cdr lengths)) (string-match-p "\\`[0-9]+\\'" (car lengths)))
            (list 'data (string-to-number (car lengths))))
           (t 'unreadable)))))

; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
; UI-156: The reply where the model provider gives no answer, cases 2 and 4
; HTTP clients for Emacs, What ends an HTTP response
; IO-125: OpenAI-style raw API response in pieces, Format, and "The message is whole once a finish_reason or [DONE] has come"
; IO-146: OpenAI-style raw API interaction messages, Each field: stream, "is read as one that was not asked"
; BR-87: A model's message counts only once it is whole, Rule
(defun emacs-as-harness--response-reader (&optional pieces)
  "Response reader.
PIECES, a reader of pieces, is given the body of a response in pieces as it
comes."
  (let ((part '(head)) (chunked nil) (lines nil) (kept nil) (unread "") (status nil)
        (streaming nil))
    (lambda (bytes)
      (let* ((case-fold-search t)
             (late (eq bytes 'late))
             (input (concat unread (unless late bytes)))
             (position 0)
             (outcome nil)
             (more t)
             (body (lambda ()
                     (if streaming
                         (funcall pieces nil)
                       (apply #'concat (nreverse kept)))))
             (take (lambda (count)
                     (let ((bytes (substring input position (+ position count))))
                       (if streaming
                           (setq outcome (funcall pieces bytes))
                         (push bytes kept)))
                     (setq position (+ position count))))
             (broken (lambda (otherwise)
                       (or (and streaming (funcall pieces 'whole)) otherwise)))
             (line (lambda ()
                     (let ((end (string-search "\n" input position)))
                       (if end
                           (prog1 (string-trim-right (substring input position end) "\r")
                             (setq position (1+ end)))
                         (setq more nil))))))
        (while (and more (not outcome))
          (pcase part
            ('(head)
             (when-let* ((text (funcall line)))
               (if (not (equal text ""))
                   (push text lines)
                 (pcase-let* ((head (or (nreverse lines) '("")))
                              (`(,code . ,start) (emacs-as-harness--response-start head)))
                   (setq lines nil
                         streaming
                         (and pieces code (<= 200 code 299)
                              (seq-some
                               (lambda (line)
                                 (string-match-p
                                  "\\`content-type:[ \t]*text/event-stream[ \t]*\\(?:;\\|\\'\\)"
                                  line))
                               head)))
                   (unless (or (null code) (<= 200 code 299) (equal start '(head)))
                     (setq status code))
                   (if (consp start)
                       (setq part start chunked (equal start '(size)))
                     (setq outcome start))))))
            ('(size)
             (when-let* ((text (funcall line)))
               (if (not (string-match "\\`\\([0-9a-f]+\\)[ \t]*\\(?:;.*\\)?\\'" text))
                   (setq outcome (funcall broken 'unreadable))
                 (let ((size (string-to-number (match-string 1 text) 16)))
                   (if (= size 0)
                       (setq outcome (funcall body))
                     (setq part (list 'data size)))))))
            ('(data-end)
             (when-let* ((text (funcall line)))
               (if (equal text "")
                   (setq part '(size))
                 (setq outcome (funcall broken 'unreadable)))))
            (`(data ,left)
             (let ((count (min left (- (length input) position))))
               (funcall take count)
               (cond ((< count left) (setq part (list 'data (- left count)) more nil))
                     (chunked (setq part '(data-end)))
                     (t (setq outcome (funcall body))))))
            ('(all)
             (funcall take (- (length input) position))
             (setq more nil))))
        (setq unread (substring input position))
        (when (and (not outcome) (or late (null bytes)))
          (setq outcome (cond (late (funcall broken 'late))
                              ((equal part '(head)) 'unreadable)
                              ((or streaming (equal part '(all))) (funcall body))
                              (t 'unreadable))))
        (if (and status outcome)
            (if (stringp outcome) (cons status outcome) status)
          outcome)))))

; IO-146: OpenAI-style raw API interaction messages, Format and Each field: tool_calls
(defun emacs-as-harness--tool-call-p (call)
  "Tool call"
  (and (hash-table-p call)
       (stringp (gethash "id" call))
       (let ((function (gethash "function" call)))
         (and (hash-table-p function)
              (stringp (gethash "name" function))
              (stringp (gethash "arguments" function))))))

; IO-146: OpenAI-style raw API interaction messages, "A field of a response that may be left out may also be null"
; IO-125: OpenAI-style raw API response in pieces, "Any field may be null, and then counts as left out"
(defun emacs-as-harness--field (object name predicate)
  "The field NAME of OBJECT, which PREDICATE takes, or nil where it is left out
or null"
  (let ((value (gethash name object)))
    (unless (memq value '(nil :null))
      (unless (funcall predicate value)
        (error "A field is out of its form"))
      value)))

; IO-146: OpenAI-style raw API interaction messages, Each field: content and refusal
; IO-125: OpenAI-style raw API response in pieces, Each field: content and refusal
(defun emacs-as-harness--message-text (message)
  "The text of MESSAGE, or of a piece of one, or nil where it has none"
  (let ((content (emacs-as-harness--field message "content" #'stringp))
        (refusal (gethash "refusal" message)))
    (if (stringp refusal) (concat content refusal) content)))

; IO-146: OpenAI-style raw API interaction messages, Each field: reasoning_content
; IO-125: OpenAI-style raw API response in pieces, Each field: reasoning_content
(defun emacs-as-harness--thinking (message)
  "The thinking of MESSAGE, or of a piece of one, or nil where it has none"
  (seq-some (lambda (name)
              (let ((given (gethash name message)))
                (and (stringp given) (not (string-empty-p given)) given)))
            '("reasoning_content" "reasoning")))

; IO-146: OpenAI-style raw API interaction messages, Each field: usage
; IO-125: OpenAI-style raw API response in pieces, Each field: usage
(defun emacs-as-harness--usage-tokens (response)
  "The tokens RESPONSE, or a piece of one, says it takes, or nil"
  (let ((usage (gethash "usage" response)))
    (and (hash-table-p usage)
         (emacs-as-harness--tokens (gethash "total_tokens" usage)))))

; IO-146: OpenAI-style raw API interaction messages, Each field: error
; IO-125: OpenAI-style raw API response in pieces, Each field: error
(defun emacs-as-harness--response-error (response)
  "What RESPONSE, or a piece of one, has as its error, or nil"
  (or (emacs-as-harness--field response "error" #'always)
      (let ((choices (gethash "choices" response)))
        (and (vectorp choices)
             (length> choices 0)
             (hash-table-p (aref choices 0))
             (emacs-as-harness--field (aref choices 0) "error" #'always)))))

; IO-146: OpenAI-style raw API interaction messages, Each field: finish_reason
; IO-125: OpenAI-style raw API response in pieces, Each field: finish_reason
(defun emacs-as-harness--finish (reason part)
  "What the finish_reason REASON makes of a message, PART non-nil where it has
text or a part of a Tool request: `broke-off', `out-of-tokens', `whole', or nil
where it says nothing"
  (cond ((member reason '(nil "")) nil)
        ((member reason '("error" "network_error" "abort" "aborted"
                          "server_interrupted" "insufficient_system_resource"))
         'broke-off)
        ((and part (equal reason "length")) 'out-of-tokens)
        (t 'whole)))

; IO-146: OpenAI-style raw API interaction messages, Each field: content and finish_reason
(defun emacs-as-harness--part-p (text calls)
  "Whether TEXT is more than blanks, or CALLS, a sequence, hold a Tool request"
  (not (and (string-blank-p (or text "")) (seq-empty-p calls))))

; IO-146: OpenAI-style raw API interaction messages, Each field: choices, content, tool_calls, finish_reason, and error
; UI-156: The reply where the model provider gives no answer, cases 3, 11, and 12
; Emacs Lisp HTTP and JSON interfaces, What json-serialize gives
(defun emacs-as-harness--response-content (body)
  "Response content, Tool calls, total tokens, and thinking.
Where the message is cut off, then `error', `broke-off', or `out-of-tokens',
its Tool calls as they came.  Nil where BODY has no message."
  (condition-case nil
      (let* ((response (json-parse-string (decode-coding-string body 'utf-8)))
             (choice (aref (gethash "choices" response) 0))
             (message (gethash "message" choice))
             (content (emacs-as-harness--message-text message))
             (calls (or (emacs-as-harness--field message "tool_calls" #'vectorp) []))
             (finish (emacs-as-harness--finish
                      (emacs-as-harness--field choice "finish_reason" #'stringp)
                      (emacs-as-harness--part-p content calls)))
             (cut (cond ((emacs-as-harness--response-error response) 'error)
                        ((memq finish '(broke-off out-of-tokens)) finish))))
        (when (or cut (seq-every-p #'emacs-as-harness--tool-call-p calls))
          (unless cut
            (ignore (json-serialize `((messages . [((tool_calls . ,calls))])))))
          (append (list content
                        (and (length> calls 0) calls)
                        (emacs-as-harness--usage-tokens response)
                        (emacs-as-harness--thinking message))
                  (and cut (list cut)))))
    (error nil)))

; IO-118: OpenAI-style raw API list of models, Each field: context_length
; IO-146: OpenAI-style raw API interaction messages, Each field: usage
(defun emacs-as-harness--tokens (number)
  "NUMBER where it is a number of tokens, an integer above 0, or nil"
  (and (integerp number) (< 0 number) number))

; IO-125: OpenAI-style raw API response in pieces, Each field: index, id, type, name, and arguments
(defun emacs-as-harness--piece-call (calls piece)
  "CALLS with PIECE, a call-piece, taken into them.
Each call is a vector of its index, id, type, name, and parts of its arguments,
the last first, and they stand in the order of their index."
  (let* ((index (emacs-as-harness--field piece "index" #'integerp))
         (id (emacs-as-harness--field piece "id" #'stringp))
         (type (emacs-as-harness--field piece "type" #'stringp))
         (function (or (emacs-as-harness--field piece "function" #'hash-table-p)
                       (make-hash-table)))
         (name (emacs-as-harness--field function "name" #'stringp))
         (arguments (emacs-as-harness--field function "arguments" #'stringp))
         (call nil))
    ; IO-125: OpenAI-style raw API response in pieces, Each field: id and name
    (when (equal id "") (setq id nil))
    (when (equal name "") (setq name nil))
    (setq call (cond (index (seq-find (lambda (call) (eql (aref call 0) index))
                                      (reverse calls)))
                     ((not id) (or (car (last calls))
                                   (error "A piece goes on with no call")))))
    ; IO-125: OpenAI-style raw API response in pieces, Each field: index
    (when (and call index id name (aref call 1) (not (equal id (aref call 1))))
      (setq call nil))
    (unless call
      (setq call (vector (or index
                             (if calls (1+ (aref (car (last calls)) 0)) 0))
                         nil nil nil nil)
            calls (sort (append calls (list call))
                        :key (lambda (call) (aref call 0)))))
    (unless (aref call 1) (aset call 1 id))
    (unless (aref call 2) (aset call 2 type))
    (unless (aref call 3) (aset call 3 name))
    (when arguments (push arguments (aref call 4)))
    calls))

; IO-125: OpenAI-style raw API response in pieces, Each field: type
; IO-146: OpenAI-style raw API interaction messages, Each field: tool_calls
(defun emacs-as-harness--piece-calls (calls)
  "CALLS, of `emacs-as-harness--piece-call', as `json-parse-string' gives them"
  (mapcar (lambda (call)
            (let ((table (make-hash-table :test #'equal))
                  (function (make-hash-table :test #'equal)))
              (when (aref call 1)
                (puthash "id" (aref call 1) table))
              (puthash "type" (or (aref call 2) "function") table)
              (when (aref call 3)
                (puthash "name" (aref call 3) function))
              (puthash "arguments" (apply #'concat (reverse (aref call 4))) function)
              (puthash "function" function table)
              table))
          calls))

; IO-125: OpenAI-style raw API response in pieces, "A line, or the data of an event, of more than 16 MiB"
; HTTP clients for Emacs, How long a large response takes
(defvar emacs-as-harness--piece-bytes (* 16 1024 1024)
  "How many bytes a line, or the data of an event, of a response in pieces has
at most")

; IO-125: OpenAI-style raw API response in pieces, Format and Each field
; BR-87: A model's message counts only once it is whole, Rule
; BR-99: A provider's key goes to that provider alone, Rule and Example 3
; HTTP clients for Emacs, How a model server sends a response in pieces
; HTTP clients for Emacs, How long a large response takes
; HTTP clients for Emacs, Where a key shows that a response repeats
(defun emacs-as-harness--piece-reader (&optional more)
  "A reader of one response in pieces, as an uninterned symbol.
Given bytes, it gives nil while more is to come, or how the response ended:
`whole', `out-of-tokens', `broke-off', `cut-off', `unreadable', or
(error . TEXT), TEXT the JSON the provider sent.  Given nil, the response has
ended.  Given `message', it gives what has come, as
`emacs-as-harness--response-content' does, given `text', its text and its
thinking alone, given `whole', how the message is
settled: `whole', `out-of-tokens', or nil while it is not, and given
`requested', whether a part of a Tool request has come.
TEXT may repeat the key: whoever takes it holds it as this reader is held,
closed over by name alone, and takes the key out before anyone is told.
MORE, where given, is called each time text or thinking has been added."
  (let ((name (make-symbol "reader"))
        (parts nil) (size 0) (data nil) (data-size 0) (first t) (cr nil)
        (text nil) (thinking nil) (calls nil) (tokens nil)
        (settled nil) (ended nil))
    (cl-labels
        ((complete ()
           (if (seq-every-p #'emacs-as-harness--tool-call-p
                            (emacs-as-harness--piece-calls calls))
               (setq settled 'whole)
             (setq ended 'unreadable)))
         (delta (delta)
           (let ((content (emacs-as-harness--message-text delta))
                 (thought (emacs-as-harness--thinking delta)))
             (when (and content (not (equal content "")))
               (push content text))
             (when thought
               (push thought thinking))
             ; IO-133: The events an Extension can follow, Each field: type
             (when (and more (or thought (and content (not (equal content "")))))
               (funcall more))
             (seq-doseq (piece (emacs-as-harness--field delta "tool_calls" #'vectorp))
               (setq calls (emacs-as-harness--piece-call calls piece)))))
         (event (event-data)
           (if (equal event-data "[DONE]")
               (progn (unless settled (complete))
                      (unless ended (setq ended settled)))
             (let* ((json (decode-coding-string event-data 'utf-8))
                    (piece (json-parse-string json))
                    (failed (emacs-as-harness--response-error piece)))
               (setq tokens (or (emacs-as-harness--usage-tokens piece) tokens))
               (unless settled
                 ; IO-125: OpenAI-style raw API response in pieces, Each field: error, "The response ends with it"
                 (condition-case fault
                   (let* ((choices (emacs-as-harness--field piece "choices" #'vectorp))
                          (change (and (length> choices 0) (aref choices 0)))
                          (delta (and change (emacs-as-harness--field
                                              change "delta" #'hash-table-p))))
                     (when delta
                       (delta delta))
                     (when (and change (not failed))
                       ; IO-125: OpenAI-style raw API response in pieces, Each field: finish_reason
                       (let ((reason (emacs-as-harness--field change "finish_reason" #'stringp)))
                         (pcase (emacs-as-harness--finish
                                 reason
                                 ; HTTP clients for Emacs, How a model server sends a response in pieces
                                 (and (equal reason "length")
                                      (emacs-as-harness--part-p
                                       (apply #'concat (reverse text)) calls)))
                           ('whole (complete))
                           ('out-of-tokens (setq settled 'out-of-tokens))
                           ('broke-off (setq ended 'broke-off))))))
                   (error (unless failed
                            (signal (car fault) (cdr fault))))))
               ; IO-125: OpenAI-style raw API response in pieces, Each field: error
               (when failed
                 (setq ended (or settled (cons 'error json)))))))
         (fault ()
           (setq ended (or settled 'unreadable)))
         (keep (part)
           (push part parts)
           ; IO-125: OpenAI-style raw API response in pieces, "A line, or the data of an event, of more than 16 MiB"
           (when (> (cl-incf size (length part)) emacs-as-harness--piece-bytes)
             (fault)))
         (joined ()
           ; Emacs Lisp HTTP and JSON interfaces, What a copy of a list leaves shared
           (when (cdr text)
             (setq text (list (apply #'concat (reverse text)))))
           (when (cdr thinking)
             (setq thinking (list (apply #'concat (reverse thinking))))))
         (line ()
           (let ((line (apply #'concat (nreverse parts))))
             (setq parts nil
                   size 0)
             ; IO-125: OpenAI-style raw API response in pieces, Each field: event
             (when first
               (setq first nil
                     line (string-remove-prefix "\xef\xbb\xbf" line)))
             (cond
              ((equal line "")
               (when data
                 (let ((joined (string-join (nreverse data) "\n")))
                   (setq data nil
                         data-size 0)
                   ; BR-99: A provider's key goes to that provider alone, Rule
                   (condition-case nil
                       (event joined)
                     (error (fault))))))
              ((or (equal line "data") (string-prefix-p "data:" line))
               (let ((value (substring line (cond ((equal line "data") 4)
                                                  ((string-prefix-p "data: " line) 6)
                                                  (t 5)))))
                 (cl-incf data-size (+ (length value) (if data 1 0)))
                 (push value data)
                 (when (> data-size emacs-as-harness--piece-bytes)
                   (fault)))))))
         (take (input)
           (let ((start (if (and cr (eq (aref input 0) ?\n)) 1 0))
                 (end nil))
             (setq cr nil)
             (while (and (not ended)
                         (setq end (string-match-p "[\r\n]" input start)))
               (keep (substring input start end))
               (unless ended
                 (line))
               (setq start (1+ end))
               (when (eq (aref input end) ?\r)
                 (cond ((= start (length input)) (setq cr t))
                       ((eq (aref input start) ?\n) (setq start (1+ start))))))
             (when (and (not ended) (< start (length input)))
               (keep (substring input start))))))
      (fset
       name
       (lambda (input)
         (pcase input
           ('message
            (joined)
            (list (car text)
                  (and calls
                       ; BR-87: A model's message counts only once it is whole, Rule
                       (not (eq settled 'out-of-tokens))
                       (vconcat (emacs-as-harness--piece-calls calls)))
                  tokens
                  (car thinking)))
           ('text (joined) (list (car text) (car thinking)))
           ('whole settled)
           ('requested (and calls t))
           (_
            (cond
             (ended)
             ((equal input "") nil)
             (input (take input) ended)
             (t (setq ended (or settled 'cut-off))))))))
    name)))

; IO-118: OpenAI-style raw API list of models, "again with a later message only where no response came"
; BR-99: A provider's key goes to that provider alone, Rule and Example 3
(defvar emacs-as-harness--context-lengths nil
  "How many tokens the context of a model holds, by its endpoint and model.
It is nil where a response did not say, and `asked' while none has come.")

; IO-118: OpenAI-style raw API list of models, Each field: context_length
; HTTP clients for Emacs, How long a large response takes
(defvar emacs-as-harness--list-bytes (* 4 1024 1024)
  "How many bytes of a response to the list of models are read")

; IO-118: OpenAI-style raw API list of models, Format and Each field: id and context_length
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness--context-length (body model)
  "How many tokens the context of MODEL holds, as the list BODY says, or nil"
  (ignore-errors
    (emacs-as-harness--tokens
     (gethash "context_length"
              (seq-find
               (lambda (entry)
                 (and (hash-table-p entry)
                      (equal (gethash "id" entry) model)))
               (gethash "data" (json-parse-string
                                (decode-coding-string body 'utf-8))))))))

; IO-123: OpenAI-style raw API error response, Format, Each field: message, and the paragraph on the writer
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Emacs Lisp HTTP and JSON interfaces, What json-parse-string refuses
(defun emacs-as-harness--error-message (body)
  "Error message"
  (ignore-errors
    (let* ((failure (emacs-as-harness--response-error
                     (json-parse-string (decode-coding-string body 'utf-8))))
           (message (if (hash-table-p failure) (gethash "message" failure) failure)))
      (and (stringp message) message))))

; UI-70: The notice that a Conversation has its answer, or gets none
; UI-156: The reply where the model provider gives no answer, case 2
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness--first-line (text length)
  "First line of TEXT that is not blank, cut to LENGTH"
  (when-let* ((line (seq-find (lambda (line) (not (equal line "")))
                              ; Describing the running Emacs from Emacs Lisp, Trimming blanks from the end of a string takes time with the square of their run
                              (mapcar (lambda (line)
                                        (reverse (string-trim-left
                                                  (reverse (string-trim-left line)))))
                                      (string-lines text)))))
    (if (length> line length) (concat (string-limit line length) "…") line)))

; BR-99: A provider's key goes to that provider alone, Rule and Example 2
; UI-156: The reply where the model provider gives no answer, cases 2 and 10
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness--without-key (text key)
  "TEXT with [key] wherever it holds the held KEY"
  (if key (string-replace (symbol-value key) "[key]" text) text))

; UC-110: Get the model's answer in a Conversation, Extension 3d
; UI-156: The reply where the model provider gives no answer, case 10
; BR-99: A provider's key goes to that provider alone, Rule
; Emacs Lisp HTTP and JSON interfaces, What an error made of another error's text says
(defun emacs-as-harness--failing-without-key (fail key)
  "FAIL, handed each error without the held KEY"
  (if (not (and fail key))
      fail
    (lambda (failure)
      (funcall fail (list 'error (emacs-as-harness--without-key
                                  (error-message-string failure) key))))))

; UI-156: The reply where the model provider gives no answer, cases 2 and 12
; IO-123: OpenAI-style raw API error response, Each field: message
; BR-99: A provider's key goes to that provider alone, Rule and Example 2
(defun emacs-as-harness--provider-words (body key)
  "What the response BODY says is wrong, as a reason tells it, or nil"
  (when-let* ((message (and body (emacs-as-harness--error-message body))))
    (emacs-as-harness--first-line (emacs-as-harness--without-key message key) 200)))

; UI-156: The reply where the model provider gives no answer, case 2
(defun emacs-as-harness--http-error (status &optional body key)
  "Reason for an HTTP error"
  (if-let* ((line (emacs-as-harness--provider-words body key)))
      (format "HTTP %d: %s" status line)
    (format "HTTP %d" status)))

; BR-42: What the user settled in Emacs about secure connections holds for the harness, Rule
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule and Examples 1 and 2
; UI-156: The reply where the model provider gives no answer, cases 7 and 8
; HTTP clients for Emacs, What asks the user about a connection
(defun emacs-as-harness--verify-connection (verify process host port &rest arguments)
  "Verify connection"
  (if (not (process-get process 'emacs-as-harness))
      (apply verify process host port arguments)
    (process-put process 'emacs-as-harness 'insecure)
    (condition-case nil
        (let* ((nsm-noninteractive t)
               (status (gnutls-peer-status process))
               (settings (nsm-host-settings (nsm-id host port))))
          (if (or (null (plist-get status :warnings))
                  (and (nsm-warnings-ok-p status settings)
                       (member (nsm-fingerprint status)
                               (plist-get settings :fingerprints))))
              (when (apply verify process host port arguments)
                (process-put process 'emacs-as-harness 'unreachable)
                process)
            (process-put process 'emacs-as-harness 'untrusted)
            nil))
      ((error quit) nil))))

(advice-add 'nsm-verify-connection :around #'emacs-as-harness--verify-connection)

; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision
(defvar emacs-as-harness--requests nil
  "Functions that end the requests and operations under way")

; IO-133: The events an Extension can follow, the paragraph on the writer
; HTTP clients for Emacs, What a chain of timers leaves the user
(defvar emacs-as-harness--writing nil
  "The Conversations more has come of and that are not told of, first first.
Each is (CONVERSATION RUN REQUESTS), the run and its count of requests as the
first of it came.")

; IO-133: The events an Extension can follow, the paragraph on the writer
; HTTP clients for Emacs, What a chain of timers leaves the user
(defvar emacs-as-harness--writing-timer nil
  "The timer that tells of what has come, or nil where none is set")

(defvar emacs-as-harness--vc-advice)

; BR-42: What the user settled in Emacs about secure connections holds for the harness, Rule and Example 3
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision and Consequences
; HTTP clients for Emacs, What asks the user about a connection
; BR-44: A Tool's operation ends once, and in time, Rule
; BR-77: No command runs unconfined without the user's approval, Rule
(defun emacs-as-harness-unload-function ()
  "Unload"
  (mapc #'funcall emacs-as-harness--requests)
  (remove-hook 'kill-emacs-hook #'emacs-as-harness--quit)
  ; IO-133: The events an Extension can follow, the paragraph on the writer
  (when emacs-as-harness--writing-timer
    (cancel-timer emacs-as-harness--writing-timer))
  (setq emacs-as-harness--writing nil
        emacs-as-harness--writing-timer nil)
  (advice-remove 'nsm-verify-connection #'emacs-as-harness--verify-connection)
  (pcase-dolist (`(,function . ,around) emacs-as-harness--vc-advice)
    (advice-remove function around))
  nil)

; UC-110: Get the model's answer in a Conversation, Extension 3d
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
(defvar emacs-as-harness--failure nil
  "What ends the Conversation worked for")

; UC-110: Get the model's answer in a Conversation, Extension 3d
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
(defun emacs-as-harness--guarded (function)
  "FUNCTION, its error handed to what ends the Conversation"
  (let ((fail emacs-as-harness--failure))
    (if (not fail)
        function
      (lambda (&rest arguments)
        (let ((emacs-as-harness--failure fail))
          (condition-case failure
              (apply function arguments)
            ((error quit) (funcall fail failure))))))))

; UC-110: Get the model's answer in a Conversation, Main success scenario step 1
; IO-118: OpenAI-style raw API list of models, Format, Each field: key, and the paragraph on when it is sent
; UI-156: The reply where the model provider gives no answer
; BR-99: A provider's key goes to that provider alone, Rule and Example 3
(defun emacs-as-harness--ask-context-length (provider key)
  "Ask PROVIDER, with the held KEY, how much its model's context holds.
Ask nothing where a 2xx response came to that question, or one is still to come.
Nothing waits for it, and nothing is said where it fails."
  (let* ((endpoint (plist-get (cdr provider) :endpoint))
         (model (plist-get (cdr provider) :model))
         (known (cons endpoint model))
         (forget (lambda ()
                   (setq emacs-as-harness--context-lengths
                         (assoc-delete-all known emacs-as-harness--context-lengths))))
         (stop nil)
         ; UI-156: The reply where the model provider gives no answer: an error
         ; here fails no Conversation
         ; IO-118: OpenAI-style raw API list of models, "again with a later message only where no response came"
         ; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
         (emacs-as-harness--failure (lambda (_)
                                      (when stop (funcall stop))
                                      (funcall forget))))
    (unless (assoc known emacs-as-harness--context-lengths)
      (push (cons known 'asked) emacs-as-harness--context-lengths)
      (setq stop
            (emacs-as-harness--http-request
             endpoint "/models" nil emacs-as-harness-provider-seconds
             (lambda (outcome)
               (funcall forget)
               ; IO-118: OpenAI-style raw API list of models, "only where no response came, or one with a status other than 2xx"
               (when (stringp outcome)
                 (push (cons known (emacs-as-harness--context-length outcome model))
                       emacs-as-harness--context-lengths)))
             key emacs-as-harness--list-bytes)))))

; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision and Consequences
; ADR-5: Send provider requests asynchronously, Decision
; DD-27: Provider time limit defcustom, ProviderSeconds doc comment
; HTTP clients for Emacs, A request over a connection of its own
; HTTP clients for Emacs, What asks the user about a connection
; HTTP clients for Emacs, An encrypted connection sometimes never opens
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
; UC-110: Get the model's answer in a Conversation, Extensions 1b and 3d
; UC-110: Get the model's answer in a Conversation, Main success scenario step 1
; IO-146: OpenAI-style raw API interaction messages, Format, Each field: key, and the paragraph on the Authorization header
; BR-99: A provider's key goes to that provider alone, Rule and Examples 1 and 3
; HTTP clients for Emacs, Where a key shows that is put into a request as it is sent
(defun emacs-as-harness--http-request
    (endpoint path body seconds on-end &optional key limit pieces)
  "HTTP POST of BODY, or GET where BODY is nil.
Where more than LIMIT bytes come, end with an empty body."
  ; BR-99: A provider's key goes to that provider alone, Rule and Example 3
  ; HTTP clients for Emacs, Where a key shows that a response repeats
  ; What has come of the response can repeat the key, and a timer is written
  ; with what its function closed over: the reader is closed over by name alone,
  ; and what came is held as the key is
  (let* ((reader (let ((name (make-symbol "reader")))
                   (fset name (emacs-as-harness--response-reader pieces))
                   name))
         (process nil)
         (timers nil)
         (deadline nil)
         (opened nil)
         (ended nil)
         (size 0)
         (disconnect (lambda ()
                       (when process
                         (set-process-filter process #'ignore)
                         ; HTTP clients for Emacs, Deleting a connection that is still opening can hang Emacs
                         (let* ((connection process)
                                (look nil)
                                (opening (lambda ()
                                           (and (eq (process-status connection) 'connect)
                                                (not (gnutls-peer-status connection)))))
                                (close (lambda ()
                                         (when look (cancel-timer look))
                                         (set-process-sentinel connection #'ignore)
                                         (delete-process connection))))
                           (if (not (funcall opening))
                               (funcall close)
                             (set-process-sentinel connection (lambda (&rest _)
                                                                (funcall close)))
                             (setq look (run-at-time 1 1 (lambda ()
                                                           (unless (funcall opening)
                                                             (funcall close))))))))))
         (stop (lambda ()
                 (mapc #'cancel-timer timers)
                 (unless ended
                   (setq ended t)
                   (funcall disconnect))))
         (end (lambda (outcome)
                (unless ended
                  (funcall stop)
                  (let ((came (make-symbol "outcome")))
                    (set came outcome)
                    (setq timers
                          (list (run-at-time
                                 0 nil
                                 (emacs-as-harness--guarded
                                  (lambda ()
                                    (setq emacs-as-harness--requests
                                          (delq stop emacs-as-harness--requests))
                                    (save-match-data
                                      (funcall on-end (symbol-value came))))))))))))
         (closed (lambda ()
                   (funcall end (if opened
                                    (funcall reader nil)
                                  (process-get process 'emacs-as-harness))))))
    (push stop emacs-as-harness--requests)
    (condition-case nil
        (let* ((address (or (emacs-as-harness--endpoint-address endpoint)
                            (error "No address")))
               (host (plist-get address :host))
               ; IO-118: OpenAI-style raw API list of models, Format
               (head (concat (if body "POST " "GET ")
                             (plist-get address :path) path " HTTP/1.1\r\n"
                             "Host: " (plist-get address :host-header) "\r\n"
                             (when body
                               (format (concat "Content-Type: application/json\r\n"
                                               "Content-Length: %d\r\n")
                                       (length body)))
                             "Accept-Encoding: identity\r\n"
                             "Connection: close\r\n"))
               (connect
                (lambda ()
                  (setq process
                        (make-network-process
                         :name "emacs-as-harness"
                         :host host
                         :service (plist-get address :port)
                         :nowait t
                         :noquery t
                         :coding 'binary
                         :plist (list 'emacs-as-harness 'unreachable)
                         :tls-parameters
                         (when (plist-get address :tls)
                           (let ((gnutls-verify-error nil))
                             (cons 'gnutls-x509pki
                                   (gnutls-boot-parameters :type 'gnutls-x509pki
                                                           :hostname host))))
                         :filter (emacs-as-harness--guarded
                                  (lambda (_ bytes)
                                    ; DD-27: Provider time limit defcustom, "anything that comes starts the time again"
                                    ; HTTP clients for Emacs, A time limit that starts again
                                    (cancel-timer deadline)
                                    (timer-set-time deadline (time-add nil seconds))
                                    (timer-activate deadline)
                                    ; IO-118: OpenAI-style raw API list of models, Each field: context_length
                                    (setq size (+ size (length bytes)))
                                    (when-let* ((outcome
                                                 (if (and limit (< limit size))
                                                     ""
                                                   (funcall reader bytes))))
                                      (funcall end outcome))))
                         :sentinel
                         (emacs-as-harness--guarded
                          (lambda (process _)
                            (cond
                             ((not (eq (process-status process) 'open)) (funcall closed))
                             ((not opened)
                              (setq opened t)
                              (condition-case nil
                                  (process-send-string
                                   process
                                   (concat head
                                           (and key (concat "Authorization: Bearer "
                                                            (symbol-value key) "\r\n"))
                                           "\r\n" body))
                                (error (funcall closed))))))))))))
          (funcall connect)
          (setq timers
                (list (setq deadline
                            (run-at-time seconds nil
                                         (emacs-as-harness--guarded
                                          (lambda ()
                                            (when (eq (process-status process) 'failed)
                                              (funcall closed))
                                            (funcall end (funcall reader 'late))))))
                      (run-at-time 1 1 (emacs-as-harness--guarded
                                        (lambda ()
                                          (pcase (process-status process)
                                            ('failed (funcall closed))
                                            ('connect
                                             (when (gnutls-peer-status process)
                                               (funcall disconnect)
                                               (condition-case nil
                                                   (funcall connect)
                                                 (error (funcall closed))))))))))))
      (error (funcall end 'unreachable)))
    (lambda ()
      (funcall stop)
      (setq emacs-as-harness--requests
            (delq stop emacs-as-harness--requests)))))

; BR-51: Nothing goes to another machine without the user's agreement, Example 1
(defun emacs-as-harness--this-machine-p (host)
  "This machine"
  (or (member (downcase host) '("localhost" "::1"))
      (string-match-p "\\`127\\(?:\\.\\(?:25[0-5]\\|2[0-4][0-9]\\|1[0-9][0-9]\\|[1-9]?[0-9]\\)\\)\\{3\\}\\'"
                      host)))

; UI-165: The question before a provider on another machine is used, its words and cases 1 and 2
; BR-51: Nothing goes to another machine without the user's agreement, Example 2
(defun emacs-as-harness--agree-p (name address)
  "Agree"
  (let ((use-dialog-box nil))
    (condition-case nil
        (yes-or-no-p
         (concat (if name
                     (concat name " is on " (plist-get address :host) ". ")
                   (concat (plist-get address :host) " is another machine. "))
                 "It is told the name of every Buffer, and can be sent any Buffer, variable, library, or Project file. "
                 (unless (plist-get address :tls) "The connection is not encrypted. ")
                 "Use it? "))
      ((error quit) nil))))

; UI-48: The reply where an agreement to a provider cannot be kept
(defvar emacs-as-harness--not-kept nil
  "Reply that an agreement is not kept")

; UI-48: The reply where an agreement to a provider cannot be kept
(defun emacs-as-harness--say (text)
  "Say, below the reply that an agreement is not kept where it still shows"
  (let ((shown (current-message)))
    (message "%s" text)
    (when (and shown emacs-as-harness--not-kept
               (string-prefix-p emacs-as-harness--not-kept shown))
      (let ((message-log-max nil))
        (message "%s\n%s" shown text)))))

; IO-81: Where agreements to providers are kept, Format
(defun emacs-as-harness--agreements-file ()
  "The file of the agreements"
  (concat emacs-as-harness--kept-directory "agreed-providers"))

; IO-81: Where agreements to providers are kept, Format and Each field
; BR-51: Nothing goes to another machine without the user's agreement, Rule and Examples 3, 4, and 7
(defun emacs-as-harness--agreed ()
  "Agreed endpoints, or nil where they cannot be read"
  (condition-case nil
      (with-temp-buffer
        (let ((coding-system-for-read 'utf-8-unix))
          (insert-file-contents (emacs-as-harness--agreements-file)))
        (split-string (buffer-string) "\r?\n"))
    (file-missing (list ""))
    (error nil)))

; IO-81: Where agreements to providers are kept, Format and the paragraph on the writer
; UC-110: Get the model's answer in a Conversation, Extension 1c
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; Emacs Lisp HTTP and JSON interfaces, What asks the user about a file another holds
(defun emacs-as-harness--keep-agreement (endpoint)
  "Keep agreement"
  (unless (member endpoint (emacs-as-harness--agreed))
    (let ((coding-system-for-read 'utf-8-unix)
          (coding-system-for-write 'utf-8-unix)
          (file (file-truename (emacs-as-harness--agreements-file))))
      (make-directory (file-name-directory file) t)
      (with-temp-buffer
        (when (file-exists-p file)
          (insert-file-contents file))
        (goto-char (point-max))
        (unless (bolp) (insert "\n"))
        (insert endpoint "\n")
        (emacs-as-harness--replace-file file)))))

; BR-51: Nothing goes to another machine without the user's agreement, Rule and Example 8
(defvar emacs-as-harness--held nil
  "Agreed endpoints not kept, each with whether the file could be read")

; BR-51: Nothing goes to another machine without the user's agreement, Rule and Example 8
; UI-48: The reply where an agreement to a provider cannot be kept
; UC-110: Get the model's answer in a Conversation, Extension 1c
(defun emacs-as-harness--hold-agreement (endpoint host)
  "Hold agreement"
  (push (cons endpoint (and (emacs-as-harness--agreed) t)) emacs-as-harness--held)
  (setq emacs-as-harness--not-kept
        (format "Your agreement to %s is not kept: %s cannot be written."
                host (emacs-as-harness--agreements-file)))
  (emacs-as-harness--say emacs-as-harness--not-kept))

; BR-51: Nothing goes to another machine without the user's agreement, Rule and Examples 1 to 4, 7, and 8
; IO-81: Where agreements to providers are kept, the paragraph on the writer
(defun emacs-as-harness--agreed-p (endpoint)
  "Agreed"
  (let ((agreed (emacs-as-harness--agreed))
        (held (assoc endpoint emacs-as-harness--held)))
    (cond ((member endpoint agreed)
           (setq emacs-as-harness--held (delq held emacs-as-harness--held))
           t)
          ((and held agreed (not (cdr held)))
           (setq emacs-as-harness--held (delq held emacs-as-harness--held))
           nil)
          (held t))))

; BR-51: Nothing goes to another machine without the user's agreement, Rule and Examples 1 to 4, 7, and 8
; UC-110: Get the model's answer in a Conversation, Extension 1c
; DD-25: Conversation status, asking
(defun emacs-as-harness--may-use-p (endpoint name on-status)
  "May use"
  (when-let* ((address (ignore-errors (emacs-as-harness--endpoint-address endpoint)))
              (host (plist-get address :host)))
    (or (emacs-as-harness--this-machine-p host)
        (emacs-as-harness--agreed-p endpoint)
        (progn
          ; UC-110: Get the model's answer in a Conversation, Extension 1b
          (when (and (funcall on-status 'asking)
                     (emacs-as-harness--agree-p name address))
            (setq emacs-as-harness--held
                  (assoc-delete-all endpoint emacs-as-harness--held))
            (condition-case nil
                (emacs-as-harness--keep-agreement endpoint)
              (error (emacs-as-harness--hold-agreement endpoint host)))
            t)))))

; DD-18: Model provider, Provider doc comment
; IO-134: The form of an entry in the list of providers, Format
; BR-83: The default provider answers unless the user chooses another, Rule and Example 4
(defun emacs-as-harness--default-provider ()
  "The provider the defcustoms give, with nil for its name"
  (list nil
        :endpoint emacs-as-harness-provider-endpoint
        :model emacs-as-harness-model))

; IO-134: The form of an entry in the list of providers, Each field: key-function
; DD-18: Model provider, keyFunction
; BR-99: A provider's key goes to that provider alone, Rule
; UI-156: The reply where the model provider gives no answer, case 6
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule and Example 6
; BR-17: User source state changes only by a change the user approved, Rule
; DD-25: Conversation status, asking and running
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Example 4
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Emacs Lisp HTTP and JSON interfaces, What tells that a function asks in the minibuffer
; Emacs Lisp HTTP and JSON interfaces, What Emacs writes of a key that is held
; Emacs Lisp HTTP and JSON interfaces, Whether a key is multibyte
; Emacs Lisp HTTP and JSON interfaces, What leaves a function called from a timer or a process filter
(defun emacs-as-harness--provider-key (provider &optional on-status)
  "PROVIDER's key, held as the value of an uninterned symbol, or nil"
  (condition-case nil
      (save-current-buffer
        (save-match-data
          (let ((key (let ((inhibit-quit nil)
                           (debug-on-error nil)
                           (debug-on-signal nil)
                           (debug-on-quit nil))
                       (emacs-as-harness--noting-questions
                        (lambda (asks)
                          (when on-status
                            (funcall on-status (if asks 'asking 'running))))
                        ; IO-134: The form of an entry in the list of providers, Each field: key-function
                        ; Emacs Lisp HTTP and JSON interfaces, A shell command goes to the machine the default directory is on
                        ; Emacs Lisp HTTP and JSON interfaces, A setq under a let of a Buffer's variable changes the bound value
                        (lambda ()
                          (with-temp-buffer
                            (setq default-directory "/")
                            (funcall (plist-get (cdr provider) :key-function))))))))
            (when (stringp key)
              (let ((key (string-trim key)))
                (when (string-match-p "\\`[!-~]+\\'" key)
                  (let ((held (make-symbol "key")))
                    (set held (encode-coding-string key 'us-ascii))
                    held)))))))
    ((error quit) nil)))

; IO-138: Canonical transcript message encoding, Each field: cut_off
; BR-87: A model's message counts only once it is whole, Rule
(defun emacs-as-harness--came-p (content thinking requested)
  "Whether anything came: CONTENT, THINKING, or a part of a Tool request"
  (or (not (equal (or content "") "")) thinking requested))

; IO-138: Canonical transcript message encoding, Each field: text, thinking, and cut_off
; BR-87: A model's message counts only once it is whole, Rule and Examples 1 to 3
(defun emacs-as-harness--cut-off-message (content thinking)
  "The message cut off that came as CONTENT and THINKING"
  `((role . "assistant") (content . ,(and (not (equal content "")) content))
    ,@(and thinking `((thinking . ,thinking)))
    (cut_off . t)))

; IO-146: OpenAI-style raw API interaction messages, Each field: content
(defun emacs-as-harness--answer-message (content thinking &optional snapshot)
  "The answer of CONTENT and THINKING, with the Snapshot SNAPSHOT"
  `((role . "assistant")
    (content . ,(if (string-blank-p (or content ""))
                    emacs-as-harness--no-text
                  content))
    ,@(and thinking `((thinking . ,thinking)))
    ,@(and snapshot `((snapshot . ,snapshot)))))

; UC-110: Get the model's answer in a Conversation, Extensions 1e and 4a
; BR-87: A model's message counts only once it is whole, Rule and Example 1
(defun emacs-as-harness--come (pieces)
  "The one message PIECES holds as it stands, or nil where nothing has come.
It is an answer where it is whole and requests no Tool, and else cut off."
  (pcase-let ((`(,content ,thinking) (funcall pieces 'text))
              (requested (funcall pieces 'requested)))
    (cond ((and (eq (funcall pieces 'whole) 'whole) (not requested))
           (emacs-as-harness--answer-message content thinking))
          ((emacs-as-harness--came-p content thinking requested)
           (emacs-as-harness--cut-off-message content thinking)))))

; UC-110: Get the model's answer in a Conversation, Extensions 1a, 1c, and 1e
; UI-156: The reply where the model provider gives no answer, its reasons and cases 11 to 13
; IO-146: OpenAI-style raw API interaction messages, Each field: finish_reason, error, and usage
; IO-125: OpenAI-style raw API response in pieces, "The message is whole once a finish_reason or [DONE] has come"
; BR-87: A model's message counts only once it is whole, Rule and Example 1
; BR-99: A provider's key goes to that provider alone, Rule and Example 2
(defun emacs-as-harness--conclude
    (outcome pieces key endpoint seconds on-answer on-no-answer)
  "Hand the message of an ended request to ON-ANSWER, or why there is none to
ON-NO-ANSWER, with what came of the message and its tokens where part of it
did.  OUTCOME is how the request ended, and PIECES its reader of pieces."
  (let* ((body (and (stringp outcome) outcome))
         (given (if body
                    (emacs-as-harness--response-content body)
                  (funcall pieces 'message)))
         (how (cond (body (if given (nth 4 given) 'unreadable))
                    ((eq outcome 'whole) nil)
                    ((eq (car-safe outcome) 'error) 'error)
                    (t outcome))))
    (if (not how)
        (apply on-answer (take 4 given))
      (pcase-let* ((`(,content ,calls ,tokens ,thinking) given)
                   (came (emacs-as-harness--came-p
                          content thinking
                          (if body calls (funcall pieces 'requested))))
                   (words (and (memq how '(error unreadable))
                               (emacs-as-harness--provider-words
                                (or body
                                    (and (consp outcome)
                                         (encode-coding-string (cdr outcome) 'utf-8)))
                                key)))
                   (reason
                    (pcase how
                      ((pred integerp) (emacs-as-harness--http-error how))
                      (`(,status . ,text) (emacs-as-harness--http-error status text key))
                      ('broke-off "the provider broke it off")
                      ('out-of-tokens "the model ran out of tokens")
                      ('cut-off (if came "the connection ended" "unreadable answer"))
                      ('late (format (if came
                                         "nothing came for %d seconds"
                                       "no answer in %d seconds")
                                     seconds))
                      ('unreachable (format "cannot reach %s" endpoint))
                      ('untrusted "untrusted certificate")
                      ('insecure "insecure connection")
                      (_ (or words "unreadable answer")))))
        (if came
            (funcall on-no-answer
                     reason
                     (emacs-as-harness--cut-off-message content thinking)
                     tokens)
          (funcall on-no-answer reason))))))

; DD-25: Conversation status, waiting
; BR-99: A provider's key goes to that provider alone, Rule and Examples 1 and 2
; UC-110: Get the model's answer in a Conversation, Extension 3d
; UC-110: Get the model's answer in a Conversation, Main success scenario step 1
; UC-110: Get the model's answer in a Conversation, Extensions 1a and 1c
; UI-156: The reply where the model provider gives no answer, cases 1 to 8
; IO-134: The form of an entry in the list of providers, Each field: key-function
; IO-146: OpenAI-style raw API interaction messages, Format and Each field
; BR-9: Raw API endpoint is configurable through a defcustom, Rule
; BR-10: Raw API model is configurable through a defcustom, Rule
; BR-83: The default provider answers unless the user chooses another, Rule and Example 4
; BR-51: Nothing goes to another machine without the user's agreement, Rule and Examples 1 and 2
; DD-18: Model provider, name
; DD-25: Conversation status, asking and running
; UC-110: Get the model's answer in a Conversation, Extension 1b
(defun emacs-as-harness--raw-api-request
    (messages on-answer on-no-answer &optional on-status provider first on-more alone)
  "Raw API request.
FIRST is non-nil where it is the first request for a message.  ON-MORE, where
given, is called each time more has come of the model's message in pieces.
ALONE is non-nil in a Conversation about a Buffer."
  (let* ((provider (or provider (emacs-as-harness--default-provider)))
         (endpoint (plist-get (cdr provider) :endpoint))
         (seconds emacs-as-harness-provider-seconds)
         (tools (emacs-as-harness--offered-tools alone))
         (body (encode-coding-string
                (emacs-as-harness--json
                 `((model . ,(plist-get (cdr provider) :model))
                   ; IO-146: OpenAI-style raw API interaction messages, "not at all where no text came"
                   ; BR-87: A model's message counts only once it is whole, Examples 2 and 3
                   (messages
                    . ,(vconcat
                        (mapcar #'emacs-as-harness--sent-message
                                (seq-remove
                                 (lambda (message)
                                   (and (assq 'cut_off message)
                                        (not (emacs-as-harness--text-shown-p message))))
                                 messages))))
                   ,@(when tools (list (cons 'tools (vconcat tools))))
                   ; IO-146: OpenAI-style raw API interaction messages, Each field: stream
                   ,@(when emacs-as-harness-streaming
                       '((stream . t) (stream_options (include_usage . t))))))
                'utf-8))
         (address (ignore-errors (emacs-as-harness--endpoint-address endpoint)))
         (on-status (or on-status #'identity))
         (key nil))
    (if (and address (not (emacs-as-harness--may-use-p endpoint (car provider) on-status)))
        (funcall on-no-answer
                 (format "you did not agree to use %s"
                         (emacs-as-harness--provider-name provider)))
      (when (funcall on-status 'running)
        (if (and (plist-get (cdr provider) :key-function)
                 (not (setq key (emacs-as-harness--provider-key provider on-status))))
            (funcall on-no-answer (format "no key for %s" (car provider)))
          (when (funcall on-status 'running)
            (let ((emacs-as-harness--failure
                   (emacs-as-harness--failing-without-key emacs-as-harness--failure key))
                  (pieces (emacs-as-harness--piece-reader on-more)))
              (funcall
               (emacs-as-harness--guarded
                (lambda ()
                  ; IO-118: OpenAI-style raw API list of models, "never before that message may be sent"
                  ; BR-51: Nothing goes to another machine without the user's agreement, Rule
                  (let ((end (emacs-as-harness--http-request
                              endpoint "/chat/completions" body seconds
                              (lambda (outcome)
                                (emacs-as-harness--conclude
                                 outcome pieces key endpoint seconds
                                 on-answer on-no-answer))
                              key nil pieces)))
                    (when first
                      (emacs-as-harness--ask-context-length provider key))
                    ; UC-110: Get the model's answer in a Conversation, Extensions 1e and 4a
                    (lambda (&optional asked)
                      (if asked
                          (emacs-as-harness--come pieces)
                        (funcall end))))))))))))))

; BR-74: A file in a Worktree belongs to the Project the Worktree is of, Rule
; IO-93: Where a Worktree and its branch are, Format and Each field
(defun emacs-as-harness--worktree-project (directory)
  "The root of the Project whose Worktree DIRECTORY is in, or nil"
  (unless (file-remote-p directory)
    (pcase-let* ((`(,_ ,session-id ,name . ,_) (emacs-as-harness--in-worktrees directory))
                 (root (and name (emacs-as-harness--project-of session-id))))
      (and root
           (equal name (file-name-nondirectory (directory-file-name root)))
           root))))

; UL-22: Project, definition
; BR-74: A file in a Worktree belongs to the Project the Worktree is of, Rule
; Emacs Lisp HTTP and JSON interfaces, Version control root
; Emacs Lisp HTTP and JSON interfaces, The version control root is given abbreviated
; UI-180: The reply where there is no Project
; Emacs Lisp HTTP and JSON interfaces, The version control root of a directory that is not there
(defun emacs-as-harness--project-root ()
  "Project root, or nil; a directory that is gone is in no Project"
  (or (emacs-as-harness--worktree-project default-directory)
      (when-let* ((default-directory (emacs-as-harness--plain-name default-directory))
                  ((or (file-remote-p default-directory)
                       (file-directory-p default-directory)
                       (and buffer-file-name (eql (visited-file-modtime) -1))))
                  (backend (vc-responsible-backend default-directory t)))
        (vc-call-backend backend 'root default-directory))))

(declare-function emacs-as-harness--call-with-git "emacs-as-harness-tools" (root function))
(declare-function emacs-as-harness--password-files "emacs-as-harness-tools" (&optional paths))
(declare-function emacs-as-harness--password-file-p "emacs-as-harness-tools"
                  (path passwords &optional true))

; ADR-10: Let the harness, not a model's command, write to Git, Decision
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Git snapshots of a working tree, What an inherited variable makes Git write to
; Git snapshots of a working tree, What Git takes for a repository and its working tree
; UI-182: The review of a Worktree's changes, its words
; Git snapshots of a working tree, Git writes why it locks a worktree it is making in the user's language
(defun emacs-as-harness--call-as-git (root environment function)
  "Call FUNCTION with Git set to work on ROOT, with ENVIRONMENT before Emacs's."
  (emacs-as-harness--call-with-git
   root
   (lambda ()
     (let ((process-environment
            (append environment
                    (list "GIT_DIR" "GIT_WORK_TREE" "GIT_INDEX_FILE" "GIT_COMMON_DIR"
                          "GIT_OBJECT_DIRECTORY" "GIT_NAMESPACE" "GIT_CONFIG_PARAMETERS"
                          (concat "GIT_CEILING_DIRECTORIES="
                                  (file-name-directory
                                   (directory-file-name (file-truename default-directory)))))
                    ; UI-104: The reply where a Worktree cannot be made, its words
                    (append '("LC_MESSAGES=C"
                              ; UC-94: Remove a Worktree, Extension 2a
                              "LANGUAGE=C")
                            process-environment)))
           (coding-system-for-read (or coding-system-for-read vc-git-log-output-coding-system))
           (coding-system-for-write vc-git-commits-coding-system))
       (funcall function)))))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
(defvar emacs-as-harness--filters-as-set nil
  "Non-nil where Git is given the filters as they are set")

; ADR-10: Let the harness, not a model's command, write to Git, Decision
; Git snapshots of a working tree, A merge goes on where Emacs is killed
(defun emacs-as-harness--run-git (root environment &rest arguments)
  "Run Git with ARGUMENTS in ROOT, with ENVIRONMENT before Emacs's own.
Return its status, what it said, and, where it failed, what it said of that."
  ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
  (let ((emacs-as-harness--filters-as-set
         (or emacs-as-harness--filters-as-set (equal (car arguments) "config"))))
    (emacs-as-harness--call-as-git
     root environment
     (lambda ()
       (let ((format-alist nil)
             (after-insert-file-functions nil)
             (files (make-temp-file "emacs-as-harness-git-" t)))
         (unwind-protect
             (let* ((out (expand-file-name "out" files))
                    (err (expand-file-name "err" files))
                    (status (apply #'process-file vc-git-program nil (list (list :file out) err) nil
                                   "--no-pager" arguments)))
               (insert-file-contents out)
               (let ((output (buffer-string)))
                 (erase-buffer)
                 (unless (eql 0 status)
                   (insert-file-contents err))
                 (list status output (buffer-string))))
           (delete-directory files t)))))))

; UI-104: The reply where a Worktree cannot be made, its words
; UI-120: The reply to a merge, case 3
(defun emacs-as-harness--git-words (output errors)
  "The line of OUTPUT or ERRORS that says why Git failed, or all they say"
  (let ((said (concat output errors)))
    (if (string-match "^\\(?:fatal\\|error\\): .*" said)
        (match-string 0 said)
      (string-trim said))))

; ADR-10: Let the harness, not a model's command, write to Git, Decision
(defun emacs-as-harness--git (root environment &rest arguments)
  "What Git says to ARGUMENTS in ROOT, with ENVIRONMENT before Emacs's own.
Signal an error with Git's words where it fails."
  (pcase-let ((`(,status ,output ,errors)
               (apply #'emacs-as-harness--run-git root environment arguments)))
    (if (eql 0 status)
        output
      (error "%s" (emacs-as-harness--git-words output errors)))))

(defun emacs-as-harness--git-id (said)
  "The object id in SAID, or an error with what Git says"
  (if (string-match "^\\(?:[0-9a-f]\\{64\\}\\|[0-9a-f]\\{40\\}\\)$" said)
      (match-string 0 said)
    (error "%s" (string-trim said))))

; Git snapshots of a working tree, Finding what a Worktree was last merged at
; Git snapshots of a working tree, A file named as a revision stops Git
(defun emacs-as-harness--last-own-commit (directory revision &rest options)
  "The newest commit of the harness's own from REVISION in DIRECTORY, or nil.
OPTIONS are those of git rev-list."
  (let ((found (apply #'emacs-as-harness--git directory nil
                      "rev-list" "-1" "--first-parent"
                      "--committer=^emacs-as-harness <emacs-as-harness>"
                      (append options (list revision "--")))))
    (unless (string-blank-p found)
      (emacs-as-harness--git-id found))))

; IO-25: Where a Snapshot is kept, the paragraph on the writer
(defun emacs-as-harness--head (directory)
  "The commit checked out in DIRECTORY, or nil"
  (ignore-errors
    (emacs-as-harness--git-id
     (emacs-as-harness--git directory nil "rev-parse" "-q" "--verify" "HEAD"))))

; UL-18: Snapshot, definition
(defvar emacs-as-harness--large-file 50000000
  "The bytes above which a new file is left out")

; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Windows and messages in Emacs, A temporary file made with a text is told of, and file names are taken apart by their handlers
(defun emacs-as-harness--auto-save-file-p (name)
  "Whether NAME is that of an auto-save file of Emacs's"
  (let (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
        (file-name-handler-alist nil))
    (auto-save-file-name-p (file-name-nondirectory name))))

; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Rule
(defun emacs-as-harness--lock-file-p (directory name)
  "Whether NAME of DIRECTORY is a lock file of Emacs's"
  (let (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
        (file-name-handler-alist nil))
    (and (string-prefix-p ".#" (file-name-nondirectory name))
         (file-symlink-p (concat (file-name-as-directory directory) name)))))

; UL-18: Snapshot, definition
; IO-93: Where a Worktree and its branch are, the paragraph on the writer
; Git snapshots of a working tree, What a Snapshot costs
; Git snapshots of a working tree, What leaving a new file out of a tree takes
(defun emacs-as-harness--new-files (directory environment)
  "The files of DIRECTORY neither committed, staged, nor ignored"
  (let ((head (emacs-as-harness--head directory)))
    (split-string (apply #'emacs-as-harness--git directory environment
                         "ls-files" "-o" "--exclude-standard" "-z"
                         (and head (list (concat "--with-tree=" head))))
                  "\0" t)))

; UL-18: Snapshot, definition
; IO-93: Where a Worktree and its branch are, the paragraph on the writer
(defun emacs-as-harness--large-files (directory files)
  "Those of FILES of DIRECTORY that are over the limit"
  (let (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
        (file-name-handler-alist nil))
    (seq-filter
     (lambda (name)
       (when-let* ((attributes (file-attributes
                                (concat (file-name-as-directory directory) name))))
         (and (not (eq t (file-attribute-type attributes)))
              (> (file-attribute-size attributes) emacs-as-harness--large-file))))
     files)))

; UL-18: Snapshot, definition
; IO-8: Canonical transcript filename, Format
; IO-9: Raw API session identifier generation, Format and Each field: prefix
; IO-93: Where a Worktree and its branch are, Format
; DD-22: Session storage root defcustom, SessionStorageRoot doc comment
; DD-23: Worktree root defcustom, WorktreeRoot doc comment
(defun emacs-as-harness--own-files (directory files)
  "Those of FILES of DIRECTORY that are the harness's sessions and Worktrees"
  (let* (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
         (file-name-handler-alist nil)
         (case-fold-search nil)
         (top (file-name-as-directory (file-truename directory)))
         (kept (cl-loop for (root . name)
                        in `((,(emacs-as-harness--session-root)
                              . "\\`ses_[[:alnum:]]+\\.org\\(\\.[[:alnum:]]\\{6\\}\\)?\\'")
                             (,emacs-as-harness-worktree-root
                              . "\\`ses_[[:alnum:]]+/"))
                        for true = (file-name-as-directory
                                    (file-truename (expand-file-name root)))
                        ; IO-93: Where a Worktree and its branch are, the paragraph on the writer
                        when (string-prefix-p top true)
                        collect (cons true name))))
    (seq-filter
     (lambda (file)
       (let ((path (concat top file)))
         (seq-some (pcase-lambda (`(,root . ,name))
                     (and (string-prefix-p root path)
                          (string-match-p name (substring path (length root)))))
                   kept)))
     files)))

; UL-18: Snapshot, definition
; UC-36: Let a model run a project's commands, Minimal guarantee
; BR-76: Files are edited only in the Conversation's own Worktree, Rule
; Git snapshots of a working tree, A repository a model writes runs its commands
; Git snapshots of a working tree, What shows a repository where Git had a file
; Git snapshots of a working tree, A repository made in a folder Git has files of
(defun emacs-as-harness--repositories-made (directory environment new)
  "The folders of DIRECTORY, a Worktree, that are Git repositories of their own.
NEW are its files neither committed, staged, nor ignored.  Return what is left
out of a tree, the repositories among it that a review names, and the folders
that hold files of the index and are repositories, which are not left out."
  (let* (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
         (file-name-handler-alist nil)
         (top (file-name-as-directory directory))
         (holds-git (lambda (folder)
                      (let ((path (concat top folder)))
                        (and (file-attributes (concat path "/.git"))
                             (not (file-symlink-p path))))))
         (tracked nil)
         (gitlinks nil)
         ; UI-182: The review of a Worktree's changes, case 21
         (folders (make-hash-table :test #'equal))
         (looked (make-hash-table :test #'equal))
         (made nil)
         (bare nil)
         (within nil))
    (dolist (entry (split-string (emacs-as-harness--git
                                  directory environment "ls-files" "-s" "-z")
                                 "\0" t))
      (let ((path (substring entry (1+ (string-search "\t" entry)))))
        (push path tracked)
        (when (string-prefix-p "160000 " entry)
          (push path gitlinks))
        ; UI-182: The review of a Worktree's changes, case 21
        (let ((below path)
              (folder nil))
          (while (setq folder (file-name-directory below))
            (push (car (split-string (substring path (length folder)) "/"))
                  (gethash folder folders))
            (setq below (directory-file-name folder))))))
    (dolist (file new)
      (if (string-suffix-p "/" file)
          (push (directory-file-name file) made))
      (let ((folder (file-name-directory (directory-file-name file))))
        (while folder
          (unless (gethash folder looked)
            (puthash folder t looked)
            (when (and (emacs-as-harness--repository-marks-p
                        (directory-files (concat top folder)))
                       (not (gethash folder folders)))
              (push (directory-file-name folder) made)))
          (setq folder (file-name-directory (directory-file-name folder))))))
    ; UI-182: The review of a Worktree's changes, case 21
    ; Git snapshots of a working tree, A repository made in a folder Git has files of
    (maphash
     (lambda (folder held)
       (let* ((path (concat top folder))
              (bare-one
               (and (file-attributes (concat path "HEAD"))
                    ; BR-76: Files are edited only in the Conversation's own Worktree, Rule
                    (emacs-as-harness--repository-marks-p (directory-files path))
                    ; UI-182: The review of a Worktree's changes, case 21
                    ; Git snapshots of a working tree, A repository that only a merge puts together
                    (not (emacs-as-harness--repository-marks-p held t)))))
         (when (and (or bare-one (file-attributes (concat path ".git")))
                    (equal (file-truename (directory-file-name path))
                           (concat (file-name-as-directory (file-truename top))
                                   (directory-file-name folder))))
           (push (directory-file-name folder) within)
           (when bare-one
             ; UL-18: Snapshot, definition
             ; UI-182: The review of a Worktree's changes, case 21, "not merged"
             (dolist (file new)
               (when (and (string-prefix-p folder file)
                          (member-ignore-case
                           (car (split-string (substring file (length folder)) "/"))
                           '("HEAD" "objects" "refs" "commondir")))
                 (push file bare)))))))
     folders)
    ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
    ; Git snapshots of a working tree, What Git's calls do that matters to filters
    (setq made (nconc made (seq-filter holds-git tracked)))
    (list (delete-dups (append gitlinks bare made))
          ; UL-18: Snapshot, definition
          ; UI-182: The review of a Worktree's changes, case 10
          ; Git snapshots of a working tree, Sorting a list that append made sorts another's cells
          (sort (copy-sequence (delete-dups (append (seq-filter holds-git gitlinks) made)))
                #'string<)
          ; UI-182: The review of a Worktree's changes, cases 21 and 22
          (sort within #'string<))))

; UL-18: Snapshot, definition
; Git snapshots of a working tree, What leaving a new file out of a tree takes
(defun emacs-as-harness--leaving-out (temporary files)
  "The arguments of git add that leave out FILES, listed in TEMPORARY"
  (when files
    (let ((list (expand-file-name "left-out" temporary))
          (coding-system-for-write vc-git-commits-coding-system))
      (write-region (concat ".\0"
                            (mapconcat (lambda (name)
                                         (concat ":(exclude,top,literal)" name "\0"))
                                       files ""))
                    nil list nil 'silent)
      (list (concat "--pathspec-from-file=" list) "--pathspec-file-nul"))))

; Confined commands and a separate Emacs, How Emacs reads the name of a folder it starts a program in
(defun emacs-as-harness--unquoted-name (name)
  "The local NAME with no quoting of Emacs's, and with single slashes"
  (let ((plain name))
    (while (string-prefix-p "/:" plain)
      (setq plain (substring plain 2)))
    (replace-regexp-in-string
     "/+" "/"
     (cond ((equal plain "") "/")
           ((or (equal plain name) (string-match-p "\\`[/~]" plain)) plain)
           (t (concat (or (file-symlink-p "/proc/self/cwd") command-line-default-directory)
                      "/" plain))))))

; UL-22: Project, definition
; BR-51: Nothing goes to another machine without the user's agreement, Rule
; Confined commands and a separate Emacs, How Emacs reads the name of a folder it starts a program in
(defun emacs-as-harness--plain-name (name)
  "NAME, a file's or a directory's, as the harness spells it, its links kept.
One on another machine, or in the home directory by its ~, stays so."
  (if (file-remote-p name)
      name
    (let* ((plain (emacs-as-harness--unquoted-name name))
           (plain (if (string-prefix-p "~" name)
                      plain
                    (let ((file-name-handler-alist nil))
                      (expand-file-name plain)))))
      (if (file-remote-p plain) (concat "/:" plain) plain))))

; BR-51: Nothing goes to another machine without the user's agreement, Rule
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; Confined commands and a separate Emacs, How Emacs reads the name of a folder it starts a program in
(defun emacs-as-harness--true-name (name)
  "The local NAME with every link followed, and no other machine asked"
  (let ((file-name-handler-alist nil)
        (default-directory (emacs-as-harness--unquoted-name default-directory)))
    (emacs-as-harness--unquoted-name
     (file-truename (expand-file-name (emacs-as-harness--unquoted-name name))))))

; BR-51: Nothing goes to another machine without the user's agreement, Rule
(defun emacs-as-harness--true-directory (name)
  "The local directory NAME with every link followed, and no other machine asked"
  (file-name-as-directory (emacs-as-harness--true-name name)))

; BR-77: No command runs unconfined without the user's approval, Rule
; Confined commands and a separate Emacs, How Emacs reads the name of a folder it starts a program in
(defun emacs-as-harness--file-identity (name)
  "What tells the file NAME from every other, whatever it is called, or nil"
  (let ((file-name-handler-alist nil))
    (file-attribute-file-identifier (ignore-errors (file-attributes name)))))

; IO-93: Where a Worktree and its branch are, Format
; BR-77: No command runs unconfined without the user's approval, Rule
; Confined commands and a separate Emacs, How Emacs reads the name of a folder it starts a program in
(defun emacs-as-harness--in-worktrees (name &optional as-named)
  "Where among the Worktrees NAME is: their directory, and the names from there.
Nil where it is not among them.  AS-NAMED goes up by the names, its links not
followed."
  (let* ((local (lambda (name) (or (file-remote-p name 'localname) name)))
         (default-directory (emacs-as-harness--unquoted-name (funcall local default-directory)))
         (name (emacs-as-harness--unquoted-name (funcall local name)))
         (file-name-handler-alist nil)
         (kept (emacs-as-harness--true-directory emacs-as-harness-worktree-root))
         (identity (emacs-as-harness--file-identity kept))
         (place (or (and (not as-named) (ignore-errors (emacs-as-harness--true-name name)))
                    (expand-file-name name)))
         (names nil))
    (when identity
      (while (and place
                  (not (equal kept (file-name-as-directory place)))
                  (not (equal identity (emacs-as-harness--file-identity
                                        (file-name-as-directory place)))))
        (let* ((place-itself (directory-file-name place))
               (above (file-name-directory place-itself)))
          (push (file-name-nondirectory place-itself) names)
          (setq place (and (not (equal above place)) above))))
      (and place (cons kept names)))))

; IO-93: Where a Worktree and its branch are, Format
(defun emacs-as-harness--worktree-kept-p (directory)
  "Is DIRECTORY where the harness keeps Worktrees"
  (and (emacs-as-harness--in-worktrees directory) t))

; IO-93: Where a Worktree and its branch are, Format
(defun emacs-as-harness--worktree-top (directory)
  "The Worktree that DIRECTORY is in, or nil"
  (pcase (emacs-as-harness--in-worktrees directory)
    (`(,kept ,session-id ,name . ,_) (concat kept session-id "/" name "/"))))

; BR-77: No command runs unconfined without the user's approval, Rule
(defun emacs-as-harness--program (name)
  "The whole name of the program NAME, looked for from no Worktree"
  (let ((file-name-handler-alist nil)
        (default-directory "/")
        (exec-path (default-value 'exec-path)))
    (or (executable-find name)
        (signal 'file-missing (list "Searching for program" "No such file or directory" name)))))

; UC-36: Let a model run a project's commands, Main success scenario step 2
; IO-106: Tool interaction messages, Each field: message
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Confined commands and a separate Emacs, A named pipe holds a listing of Git's
(defun emacs-as-harness--refuse-pipes (directory)
  "Signal an error where DIRECTORY, a Worktree, may hold a named pipe.
That is where `find' names one, or a folder that can be entered and not listed,
or fails."
  (when (emacs-as-harness--worktree-kept-p directory)
    (let ((failed (make-temp-file "emacs-as-harness-find-")))
      (unwind-protect
          (with-temp-buffer
            (let* (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
                   (file-name-handler-alist nil)
                   (format-alist nil)
                   (after-insert-file-functions nil)
                   (coding-system-for-read
                    (or file-name-coding-system default-file-name-coding-system))
                   (top (file-name-as-directory (file-truename directory)))
                   (status (let (; BR-77: No command runs unconfined without the user's approval, Rule
                                 (default-directory "/")
                                 (exec-path (default-value 'exec-path)))
                             ; UC-36: Let a model run a project's commands, Main success scenario step 2
                             ; Confined commands and a separate Emacs, A named pipe holds a listing of Git's
                             (process-file find-program nil (list t failed) nil
                                           top "-ignore_readdir_race"
                                           "-type" "d" "!" "-executable" "-prune" "-o"
                                           "(" "-type" "p" "-o" "-type" "d" "!" "-readable" ")"
                                           "-print0" "-quit")))
                   (found (car (split-string (buffer-string) "\0" t))))
              ; UI-120: The reply to a merge, case 2
              ; UI-182: The review of a Worktree's changes, "A character of the diff that cannot be seen, or that turns the direction of the text, is shown by its number"
              ; IO-152: Arguments and results of the inspection Tools, Each field: folder
              (when found
                (error (if (file-directory-p found)
                           "%s cannot be listed, and may hold a named pipe, which Git would wait for"
                         "%s is a named pipe, which Git would wait for")
                       (emacs-as-harness-escape-unseen (substring found (length top)))))
              ; UC-36: Let a model run a project's commands, Main success scenario step 2
              ; Confined commands and a separate Emacs, A named pipe holds a listing of Git's
              (unless (eql 0 status)
                (erase-buffer)
                (insert-file-contents failed)
                (error "%s" (emacs-as-harness-escape-unseen (string-trim (buffer-string)))))))
        (delete-file failed)))))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 6
; UI-182: The review of a Worktree's changes, case 12
(defun emacs-as-harness--refuse-differing (directory)
  "Signal an error where DIRECTORY, a Worktree, is marked for its filters"
  (let (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
        (file-name-handler-alist nil)
        (mark (emacs-as-harness--differs-mark directory)))
    (when (file-exists-p mark)
      (with-temp-buffer
        (let ((coding-system-for-read 'utf-8-unix)
              (format-alist nil)
              (after-insert-file-functions nil))
          (insert-file-contents mark))
        (error "the Project's filters give other text confined for %s"
               (emacs-as-harness--first-five (split-string (buffer-string) "\0" t)))))))

; UL-18: Snapshot, definition
; BR-18: Saving a Snapshot changes nothing the user has, Rule
; UI-182: The review of a Worktree's changes, "uncommitted changes included"
; Git snapshots of a working tree, A file marked assume-unchanged or skip-worktree is left out of a tree
(defun emacs-as-harness--unmark (directory environment)
  "Take the marks that hide a change off the copy of the index of DIRECTORY.
ENVIRONMENT names that copy.  A file marked assume-unchanged is seen again,
also where it is gone, and one marked skip-worktree where it is there."
  (when-let* ((marked (let ((case-fold-search nil))
                        (seq-filter
                         (lambda (entry) (string-match-p "\\`[a-zS]" entry))
                         (split-string (emacs-as-harness--git
                                        directory environment "ls-files" "-v" "-z")
                                       "\0" t)))))
    (dolist (files (seq-partition
                    (let ((case-fold-search nil))
                      (seq-keep (lambda (entry)
                                  (and (string-match-p "\\`[a-z]" entry)
                                       (substring entry 2)))
                                marked))
                    1000))
      (apply #'emacs-as-harness--git directory environment
             "update-index" "--no-assume-unchanged" "--" files))
    (pcase-let ((`(,status ,output ,errors)
                 (emacs-as-harness--run-git
                  directory environment
                  "-c" "core.sparseCheckout=true"
                  "-c" "sparse.expectFilesOutsideOfPatterns=false"
                  "update-index" "-q" "--really-refresh")))
      (unless (memql status '(0 1))
        (error "%s" (emacs-as-harness--git-words output errors))))))

; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
; ADR-10: Let the harness, not a model's command, write to Git, Decision
; BR-18: Saving a Snapshot changes nothing the user has, Rule
; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 1
; Git snapshots of a working tree, A snapshot leaves the working tree, index and branch alone
; Git snapshots of a working tree, A copy of the index keeps its time
(defun emacs-as-harness--prepare-tree (directory)
  "Copy the index of DIRECTORY, to write a tree of its files as they are.
Return the directory of the copy, which the caller deletes, the environment
that names the copy, the arguments of git add, the new files too large to be
added, the repositories to name as left out, those to name in folders of the
Project, and, for a Worktree whose Git settings name filters, those settings."
  ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
  (when (emacs-as-harness--worktree-kept-p directory)
    (emacs-as-harness--refuse-differing directory))
  (let* (; Confined commands and a separate Emacs, A temporary directory reached by a link, inside bubblewrap
         (temporary (file-truename (make-temp-file "emacs-as-harness-index-" t)))
         (copy (expand-file-name "index" temporary))
         (environment (list (concat "GIT_INDEX_FILE=" copy)))
         (prepared nil))
    (unwind-protect
        (let ((index (expand-file-name
                      (car (last (split-string (emacs-as-harness--git
                                                directory nil "rev-parse" "--git-path" "index")
                                               "\n" t)))
                      directory)))
          (when (file-exists-p index)
            (copy-file index copy nil t))
          ; UC-36: Let a model run a project's commands, Main success scenario step 2
          ; UC-110: Get the model's answer in a Conversation, Extension 4a
          (emacs-as-harness--refuse-pipes directory)
          ; UL-18: Snapshot, definition
          (emacs-as-harness--unmark directory environment)
          ; UL-18: Snapshot, definition
          ; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Rule and Examples 1, 5, and 6
          ; UC-90: Change a project in a Worktree, Main success scenario step 1
          ; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
          ; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
          (pcase-let* ((new (emacs-as-harness--new-files directory environment))
                       (own (append
                             (emacs-as-harness--own-files directory new)
                             (seq-filter
                              (lambda (name)
                                (or (emacs-as-harness--auto-save-file-p name)
                                    (emacs-as-harness--lock-file-p directory name)))
                              new)))
                       (large (seq-difference
                               (emacs-as-harness--large-files directory new) own))
                       ; UL-18: Snapshot, definition
                       ; IO-93: Where a Worktree and its branch are, Format
                       ; UI-182: The review of a Worktree's changes, cases 10 and 21
                       (`(,left-out ,made ,within)
                        (and (emacs-as-harness--worktree-kept-p directory)
                             (emacs-as-harness--repositories-made directory environment new))))
            (setq prepared
                  (list temporary environment
                        ; UC-90: Change a project in a Worktree, Main success scenario step 1
                        (append '("add" "-A" "--sparse")
                                (emacs-as-harness--leaving-out
                                 temporary (append own large left-out)))
                        large made within
                        (and (emacs-as-harness--worktree-kept-p directory)
                             (emacs-as-harness--filter-settings directory))))))
      (unless prepared
        (ignore-errors (delete-directory temporary t))))))

(declare-function emacs-as-harness--filter-settings "emacs-as-harness-tools" (tree))
(declare-function emacs-as-harness--filter "emacs-as-harness-tools"
                  (tree settings directory writes script arguments))
(declare-function emacs-as-harness--await "emacs-as-harness-tools" (start))
(declare-function emacs-as-harness--common-git "emacs-as-harness-tools" (tree))
(declare-function emacs-as-harness--start-filtering "emacs-as-harness-tools"
                  (tree settings directory writes script arguments give))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Examples 2 to 4
; Confined commands and a separate Emacs, git add with a repository's filters, inside bubblewrap
(defconst emacs-as-harness--tree-script
  "set -e
w=${GIT_INDEX_FILE%/*}
\"$0\" \"$@\"
tree=$(\"$0\" write-tree)
echo \"$tree\" >\"$w/tree\"
echo \"$tree\" | \"$0\" pack-objects -q --revs --local --missing=allow-any --stdout >\"$w/pack\""
  "Script that writes a tree, its name and its new objects beside the index")

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
(defun emacs-as-harness--left-by (temporary name)
  "The file NAME that a confined script left in TEMPORARY"
  (let ((file (expand-file-name name temporary))
        (file-name-handler-alist nil))
    (unless (and (not (file-symlink-p file)) (file-regular-p file))
      (error "the filters left no %s" name))
    file))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 8
; BR-77: No command runs unconfined without the user's approval, Rule
; Confined commands and a separate Emacs, git-lfs's store, read inside bubblewrap and only added to
(defconst emacs-as-harness--bring-script
  "set -e
cd /
if [ -L \"${2%/*}\" ] || [ -L \"$2\" ]; then
  echo 'the filters left no lfs/objects' >&2; exit 1
fi
if [ -d \"$2\" ]; then (
  cd \"$2\"
  for f in ??/??/*; do
    if [ -L \"${f%%/*}\" ] || [ -L \"${f%/*}\" ]; then
      echo \"the filters left no lfs/objects/$f\" >&2; exit 1
    fi
    n=${f##*/}
    if [ -f \"$f\" ] && [ ! -L \"$f\" ] && [ ! -e \"$3/$f\" ] &&
       [ \"$f\" = \"$(echo \"$n\" | sed 's,^\\(..\\)\\(..\\).*,\\1/\\2/&,')\" ] &&
       [ \"$(sha256sum <\"$f\")\" = \"$n  -\" ]; then
      mkdir -p \"$3/${f%/*}\"
      cp \"$f\" \"$3/$f.$$\"
      mv \"$3/$f.$$\" \"$3/$f\"
    fi
  done
) fi
exec \"$0\" --git-dir=\"$4\" unpack-objects -q --strict <\"$1\""
  "Script that adds to git-lfs's store, then brings the objects of a pack over")

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
; BR-18: Saving a Snapshot changes nothing the user has, Rule
; ADR-5: Send provider requests asynchronously, Decision
; Confined commands and a separate Emacs, git add with a repository's filters, inside bubblewrap
(defun emacs-as-harness--bring (directory temporary give)
  "Bring the new objects a confined script left in TEMPORARY into DIRECTORY.
Call GIVE once, with the tree it left, or with (REASON) where the objects are
refused.  Return a function that ends it without calling GIVE."
  (let* (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
         (file-name-handler-alist nil)
         ; Confined commands and a separate Emacs, What a confined script leaves, and bringing it over
         (tree (emacs-as-harness--git-id
                (with-temp-buffer
                  (insert-file-contents-literally
                   (emacs-as-harness--left-by temporary "tree") nil 0 100)
                  (buffer-string))))
         (pack (emacs-as-harness--left-by temporary "pack"))
         (git (emacs-as-harness--common-git directory))
         (said "")
         (process
          (emacs-as-harness--call-as-git
           directory nil
           (lambda ()
             (make-process
              :name "emacs-as-harness-objects" :connection-type 'pipe :noquery t
              :command (list "/bin/sh" "-c" emacs-as-harness--bring-script
                             vc-git-program pack
                             (expand-file-name "lfs/objects" temporary)
                             (expand-file-name "lfs/objects" git) git)
              :filter (lambda (_ words) (setq said (concat said words)))
              :sentinel (emacs-as-harness--guarded
                         (lambda (ended _)
                           (unless (process-live-p ended)
                             (funcall give
                                      (if (eql 0 (process-exit-status ended))
                                          tree
                                        (list (emacs-as-harness--git-words said ""))))))))))))
    (lambda ()
      (set-process-sentinel process #'ignore)
      (delete-process process))))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
; ADR-5: Send provider requests asynchronously, Decision
; UC-110: Get the model's answer in a Conversation, Extension 4a
(defun emacs-as-harness--start-tree (directory filters temporary add give)
  "Write a tree of the files of DIRECTORY confined, and bring it over.
FILTERS are its settings, TEMPORARY holds the copy of its index, and ADD are
the arguments of git add.  Call GIVE once, with the tree, or with (REASON) where
there is none.  Return a function that ends it without calling GIVE."
  (let ((stop nil))
    (setq stop
          (emacs-as-harness--start-filtering
           directory filters temporary nil emacs-as-harness--tree-script add
           (lambda (reason)
             (if reason
                 (funcall give (list reason))
               (condition-case failure
                   (setq stop (emacs-as-harness--bring directory temporary give))
                 (error (funcall give (list (error-message-string failure)))))))))
    (lambda () (funcall stop))))

; Git snapshots of a working tree, A snapshot leaves the working tree, index and branch alone
(defun emacs-as-harness--finish-tree (directory environment)
  "The tree of the index ENVIRONMENT names, written in DIRECTORY"
  (emacs-as-harness--git-id
   (emacs-as-harness--git directory environment "write-tree")))

; ADR-10: Let the harness, not a model's command, write to Git, Decision
; BR-18: Saving a Snapshot changes nothing the user has, Rule
; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3 and Extension 1a
(defun emacs-as-harness--write-tree (directory &optional left-out)
  "Write a tree of the files of DIRECTORY as they are, and return it.
No file, index, branch, or stash is changed.  LEFT-OUT, where given, is called
with the new files that are too large to be in it, the repositories that are
left out of it, and the folders of the Project that a command made
repositories."
  ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 3
  (when-let* ((root (emacs-as-harness--unchecked directory))
              (reason (emacs-as-harness--check root directory nil "HEAD")))
    (error "%s" reason))
  (pcase-let ((`(,temporary ,environment ,add ,large ,made ,within ,filters)
               (emacs-as-harness--prepare-tree directory)))
    (unwind-protect
        (let ((given nil))
          (if filters
              (setq given (emacs-as-harness--await
                           (lambda (give)
                             (emacs-as-harness--start-tree
                              directory filters temporary add give))))
            (apply #'emacs-as-harness--git directory environment add))
          (when (consp given)
            (error "%s" (car given)))
          (when left-out
            (funcall left-out large made within))
          (or given (emacs-as-harness--finish-tree directory environment)))
      (ignore-errors (delete-directory temporary t)))))

; ADR-10: Let the harness, not a model's command, write to Git, Decision
; Git snapshots of a working tree, A Worktree that begins with a commit of the files as they are
(defun emacs-as-harness--commit-tree (directory tree parent)
  "Commit TREE over PARENT in DIRECTORY by the harness, and return the commit.
PARENT is nil for none.  No file, index, branch, or stash is changed."
  (emacs-as-harness--git-id
   (apply #'emacs-as-harness--git directory
          '("GIT_AUTHOR_NAME=emacs-as-harness"
            "GIT_AUTHOR_EMAIL=emacs-as-harness"
            "GIT_COMMITTER_NAME=emacs-as-harness"
            "GIT_COMMITTER_EMAIL=emacs-as-harness")
          "commit-tree" tree "-m" "The files as they were"
          (and parent (list "-p" parent)))))

; UC-90: Change a project in a Worktree, Main success scenario step 1 and Minimal guarantee
; IO-93: Where a Worktree and its branch are
; ADR-10: Let the harness, not a model's command, write to Git, Decision
; Git snapshots of a working tree, A Worktree that begins with a commit of the files as they are
(defun emacs-as-harness--commit-files (directory &optional left-out)
  "Commit the files of DIRECTORY as they are, and return the commit.
No file, index, branch, or stash is changed.  LEFT-OUT is as for
`emacs-as-harness--write-tree'."
  (let ((tree (emacs-as-harness--write-tree directory left-out)))
    (emacs-as-harness--commit-tree directory tree (emacs-as-harness--head directory))))

; UC-110: Get the model's answer in a Conversation, Extension 4a
(defvar emacs-as-harness--snapshot-seconds 10
  "The seconds a Snapshot may take")

; ADR-24: Keep Snapshots as Git commits in the Project's repository, Decision
; IO-25: Where a Snapshot is kept, Format and the paragraph on the writer
; BR-18: Saving a Snapshot changes nothing the user has, Rule
(defun emacs-as-harness--keep-tree (directory tree ref)
  "Commit TREE of DIRECTORY, and keep it under REF.  Return REF."
  (emacs-as-harness--git
   directory nil "update-ref" ref
   (emacs-as-harness--commit-tree directory tree (emacs-as-harness--head directory)))
  ref)

; UC-110: Get the model's answer in a Conversation, Main success scenario step 4 and Extension 4a
; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Examples 3 and 4
; ADR-24: Keep Snapshots as Git commits in the Project's repository, Decision
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Git snapshots of a working tree, What a Snapshot costs
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
(defun emacs-as-harness--save-snapshot (directory ref give)
  "Save a Snapshot of the files of DIRECTORY under REF, without waiting for Git.
Call GIVE once, with REF, or with nil where it cannot be saved.  Where GIVE is
still to be called, return a function that ends the saving without calling it."
  ; BR-80: A Project's Git filters run confined on a Worktree's files, Example 3
  ; ADR-5: Send provider requests asynchronously, Decision
  (if-let* ((prepared (ignore-errors
                        (and (not (emacs-as-harness--unchecked directory))
                             (emacs-as-harness--prepare-tree directory)))))
      (pcase-let ((`(,temporary ,environment ,add ,_ ,_ ,_ ,filters) prepared)
                  (stop nil)
                  (timer nil))
        (cl-labels ((end ()
                      ; BR-18: Saving a Snapshot changes nothing the user has, Rule
                      (remove-hook 'kill-emacs-hook #'end)
                      (when timer
                        (cancel-timer timer))
                      (when stop
                        (funcall stop))
                      (ignore-errors (delete-directory temporary t)))
                    (done (saved)
                      (end)
                      (funcall give saved))
                    (keep (tree)
                      (ignore-errors
                        (emacs-as-harness--keep-tree directory (funcall tree) ref)))
                    (add-unconfined ()
                      (let ((process
                             (emacs-as-harness--call-as-git
                              directory environment
                              (lambda ()
                                (make-process
                                 :name "emacs-as-harness-snapshot"
                                 :command (append (list vc-git-program "--no-pager") add)
                                 :connection-type 'pipe
                                 :noquery t
                                 :filter #'ignore
                                 :sentinel
                                 (lambda (ended _)
                                   (unless (process-live-p ended)
                                     (done (and (eql 0 (process-exit-status ended))
                                                (keep (lambda ()
                                                        (emacs-as-harness--finish-tree
                                                         directory environment))))))))))))
                        (lambda ()
                          (set-process-sentinel process #'ignore)
                          (delete-process process))))
                    (add-confined ()
                      (emacs-as-harness--start-tree
                       directory filters temporary add
                       (lambda (given)
                         (done (and (stringp given) (keep (lambda () given))))))))
          (if (ignore-errors
                (setq stop (if filters (add-confined) (add-unconfined))))
              (progn
                ; BR-18: Saving a Snapshot changes nothing the user has, Rule
                (add-hook 'kill-emacs-hook #'end)
                (setq timer (run-at-time emacs-as-harness--snapshot-seconds nil #'done nil))
                #'end)
            (done nil)
            nil)))
    (funcall give nil)
    nil))

; IO-93: Where a Worktree and its branch are, Format and Each field
; DD-23: Worktree root defcustom, WorktreeRoot doc comment
(defun emacs-as-harness--worktree-directory (session-id root)
  "Where the Worktree of SESSION-ID and the Project at ROOT is, or would be"
  ; UI-173: The view of one Conversation, "opening the view asks another machine for nothing"
  (let ((name (file-name-nondirectory
               (directory-file-name
                (if (file-remote-p root) root (expand-file-name root)))))
        (parent (expand-file-name session-id
                                  (expand-file-name emacs-as-harness-worktree-root))))
    ; IO-93: Where a Worktree and its branch are, Format
    (if (string-prefix-p "~" name)
        (concat (file-name-as-directory parent) name)
      (expand-file-name name parent))))

; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule
; IO-93: Where a Worktree and its branch are, Format
(defun emacs-as-harness--worktree (session-id root)
  "The directory of the Worktree of SESSION-ID and the Project at ROOT, or nil"
  (when root
    (let ((directory (emacs-as-harness--worktree-directory session-id root)))
      (and (file-exists-p (expand-file-name ".git" directory))
           directory))))

; UC-90: Change a project in a Worktree, Extensions 1a and 2a
; UC-94: Remove a Worktree, Success guarantee
; BR-69: A Worktree's branch goes with it once merged, Rule
; Git snapshots of a working tree, What an interrupted git worktree add leaves
; Git snapshots of a working tree, The user's filters on the files of another Worktree
(defun emacs-as-harness--remove-worktree (session-id root)
  "Take away the Worktree of SESSION-ID and the Project at ROOT.
Its branch goes with it, and the directory named for SESSION-ID where empty."
  (let ((inhibit-quit t)
        (directory (emacs-as-harness--worktree-directory session-id root)))
    (ignore-errors
      (emacs-as-harness--git root nil "worktree" "remove" "--force" "--force" directory))
    (ignore-errors
      (emacs-as-harness--git root nil "branch" "-D" (concat "harness/" session-id)))
    (ignore-errors
      (delete-directory (file-name-directory directory)))))

; UL-18: Snapshot, definition
; Git snapshots of a working tree, A snapshot's files as uncommitted changes of a new Worktree
; Git snapshots of a working tree, A file named as a revision stops Git
(defun emacs-as-harness--add-back (directory snapshot)
  "Put in the index of DIRECTORY what SNAPSHOT adds that git add would not.
That is what Git ignores, what is over the limit, a repository of its own, and
a lock or auto-save file of Emacs's, which the source of a fork tracked."
  (let* ((added (split-string (emacs-as-harness--git
                               directory nil "diff-tree" "-r" "--no-renames" "--diff-filter=A"
                               "-z" "HEAD" snapshot "--")
                              "\0" t))
         (left (append
                (split-string (emacs-as-harness--git
                               directory nil "ls-files" "-o" "-i" "--exclude-standard" "-z")
                              "\0" t)
                (emacs-as-harness--large-files
                 directory (cl-loop for (_ name) on added by #'cddr collect name)))))
    (cl-loop for (entry name) on added by #'cddr
             do (pcase-let ((`(,_ ,mode ,_ ,id . ,_) (split-string entry " ")))
                  (when (or (equal mode "160000") (member name left)
                            ; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Rule and Example 6
                            ; UL-18: Snapshot, definition
                            ; UC-97: Fork a conversation with its files, Main success scenario step 2
                            (emacs-as-harness--auto-save-file-p name)
                            (emacs-as-harness--lock-file-p directory name))
                    ; UC-97: Fork a conversation with its files, Success guarantee and Main success scenario step 2
                    (emacs-as-harness--git directory nil "update-index" "--add" "--replace"
                                           "--cacheinfo" (concat mode "," id "," name)))))))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
; UC-97: Fork a conversation with its files, Main success scenario step 2 and Success guarantee
; Git snapshots of a working tree, What Git's calls do that matters to filters
; Confined commands and a separate Emacs, Files outside a sparse checkout, and a process ended while it is waited for
(defconst emacs-as-harness--check-out-script
  "set -e
w=${GIT_INDEX_FILE%/*}
\"$0\" ls-files -z -- ':(attr:!filter)' >\"$w/files\"
\"$0\" checkout-index -q -f -z --stdin <\"$w/files\" || :
\"$0\" checkout-index -f -a
[ $# = 0 ] || \"$0\" \"$@\""
  "Script that checks out an index, the files without a filter first")

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
; UC-97: Fork a conversation with its files, Main success scenario step 2 and Success guarantee
; Confined commands and a separate Emacs, Files outside a sparse checkout, and a process ended while it is waited for
(defun emacs-as-harness--sparse-p (directory)
  "Is DIRECTORY a sparse checkout, with a file of patterns"
  (and (equal "true\n" (cadr (emacs-as-harness--run-git
                              directory nil "config" "--type=bool" "core.sparseCheckout")))
       (file-exists-p
        (string-trim-right
         (emacs-as-harness--git directory nil "rev-parse" "--path-format=absolute"
                                "--git-path" "info/sparse-checkout")
         "\n"))))

; UC-97: Fork a conversation with its files, Main success scenario step 2 and Success guarantee
; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
; IO-93: Where a Worktree and its branch are, the paragraph on the writer
; Git snapshots of a working tree, A snapshot's files as uncommitted changes of a new Worktree
; Git snapshots of a working tree, A file named as a revision stops Git
(defun emacs-as-harness--check-out-snapshot (directory snapshot)
  "Give the new Worktree DIRECTORY the files of SNAPSHOT, uncommitted."
  (let* ((filters (emacs-as-harness--filter-settings directory))
         (theirs (emacs-as-harness--git
                  directory nil "rev-list" "-1" "--first-parent" "--invert-grep"
                  "--grep=^The files as they were$" snapshot "--"))
         (from (emacs-as-harness--git-id
                (if (string-blank-p theirs)
                    (emacs-as-harness--git directory nil "hash-object" "-t" "tree" "/dev/null")
                  theirs)))
         (files (delete-dups
                 (mapcan (lambda (old)
                           (split-string
                            (emacs-as-harness--git
                             directory nil "diff-tree" "-r" "--no-renames" "--diff-filter=d"
                             "--name-only" "-z" old snapshot "--")
                            "\0" t))
                         (list from "HEAD"))))
         (temporary (make-temp-file "emacs-as-harness-fork-" t)))
    (unwind-protect
        (let ((restore
               (when files
                 (let ((list (expand-file-name "restore" (file-truename temporary)))
                       (coding-system-for-write vc-git-commits-coding-system))
                   (write-region (mapconcat (lambda (name) (concat name "\0")) files "")
                                 nil list nil 'silent)
                   (list "-c" "index.sparse=false" "--literal-pathspecs" "restore" "-q"
                         (concat "--source=" snapshot) "--worktree"
                         "--ignore-skip-worktree-bits"
                         (concat "--pathspec-from-file=" list) "--pathspec-file-nul")))))
          (if (not filters)
              (progn
                (emacs-as-harness--git directory nil "read-tree" "-u" "--reset" snapshot)
                (when restore
                  (apply #'emacs-as-harness--git directory nil restore))
                (emacs-as-harness--git directory nil "reset" "-q"))
            ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
            ; Confined commands and a separate Emacs, What a confined script leaves, and bringing it over
            (emacs-as-harness--git directory nil "read-tree" "--reset" snapshot)
            (when (emacs-as-harness--sparse-p directory)
              (emacs-as-harness--git directory nil "sparse-checkout" "reapply"))
            (copy-file (string-trim-right
                        (emacs-as-harness--git directory nil "rev-parse"
                                               "--path-format=absolute" "--git-path" "index")
                        "\n")
                       (expand-file-name "index" temporary))
            (emacs-as-harness--filter directory filters temporary t
                                      emacs-as-harness--check-out-script restore)
            (emacs-as-harness--git directory nil "read-tree" "--reset" "HEAD")
            (emacs-as-harness--run-git directory nil "update-index" "-q" "--refresh")))
      (ignore-errors (delete-directory temporary t))))
  (emacs-as-harness--add-back directory snapshot))

; IO-101: The ignored files a Worktree is given, Each field: pattern, and the paragraph on the writer
; IO-93: Where a Worktree and its branch are, the paragraph on the writer
; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Rule
; UC-97: Fork a conversation with its files, Main success scenario step 2
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness--included-files (root)
  "The ignored files of ROOT that its .worktreeinclude names, or nil"
  (when (let (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
              (file-name-handler-alist nil))
          (file-regular-p (expand-file-name ".worktreeinclude" root)))
    (let ((ignored (make-hash-table :test #'equal)))
      (cl-flet ((list-them (exclude)
                  (split-string (emacs-as-harness--git
                                 root nil "ls-files" "-z" "-o" "-i" exclude)
                                "\0" t)))
        (dolist (name (list-them "--exclude-standard"))
          (puthash name t ignored))
        (let ((named (seq-filter (lambda (name) (gethash name ignored))
                                 (list-them "--exclude-from=.worktreeinclude"))))
          (seq-remove
           (lambda (name) (emacs-as-harness--lock-file-p root name))
           (seq-difference named (emacs-as-harness--own-files root named))))))))

; IO-101: The ignored files a Worktree is given, the paragraph on the writer
; UI-124: The reply where an ignored file is not copied
; UC-90: Change a project in a Worktree, Minimal guarantee
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
(defun emacs-as-harness--copy-files (root directory files)
  "Copy FILES of ROOT, where they can be, into the Worktree DIRECTORY.
Return (COPIED . NOT-COPIED).  A file that is there already stays, and is in
neither."
  (let* (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
         (file-name-handler-alist nil)
         (from (file-name-as-directory (file-truename root)))
         (to (file-name-as-directory (file-truename directory)))
         (passwords (emacs-as-harness--password-files (list from)))
         (folders (make-hash-table :test #'equal))
         (private (make-hash-table :test #'equal))
         (copied nil)
         (not-copied nil))
    (dolist (name files)
      (condition-case nil
          (let* ((source (concat from name))
                 (target (concat to name))
                 (folder (file-name-directory target))
                 (link (file-symlink-p source)))
            (cond
             ((or (string-suffix-p "/" name)
                  ; IO-101: The ignored files a Worktree is given, the paragraph on the writer
                  ; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Rule
                  (emacs-as-harness--auto-save-file-p name)
                  ; Describing the running Emacs from Emacs Lisp, file-truename of every file of a large folder holds Emacs up
                  (emacs-as-harness--password-file-p source passwords (not link))
                  ; IO-101: The ignored files a Worktree is given, the paragraph on the writer
                  (not (eq 'there
                           (with-memoization (gethash folder folders)
                             (if (equal folder (file-truename folder))
                                 (progn (make-directory folder t) 'there)
                               'elsewhere)))))
              (push name not-copied))
             ; IO-101: The ignored files a Worktree is given, the paragraph on the writer
             ((let ((type (file-attributes target)))
                (and type (not (eq t (file-attribute-type type))))))
             (t
              ; IO-101: The ignored files a Worktree is given, the paragraph on the writer
              (let ((above folder))
                (while (and (string-prefix-p to above) (not (gethash above private)))
                  (set-file-modes above #o700)
                  (puthash above t private)
                  (setq above (file-name-directory (directory-file-name above)))))
              (if link
                  ; Git snapshots of a working tree, What a copy into a new Worktree follows
                  (make-symbolic-link link target)
                (condition-case failure
                    (copy-file source target nil t)
                  (error
                   ; UI-124: The reply where an ignored file is not copied
                   (unless (eq (car failure) 'file-already-exists)
                     (ignore-errors (delete-file target)))
                   (signal (car failure) (cdr failure)))))
              (push name copied))))
        (error (push name not-copied))))
    ; IO-101: The ignored files a Worktree is given, the paragraph on the writer
    ; Git snapshots of a working tree, A folder without write permission keeps a Worktree from being removed
    (dolist (folder (hash-table-keys private))
      (when-let* ((modes (file-modes (concat from (substring folder (length to))))))
        (set-file-modes folder (logior modes #o700))))
    (cons (nreverse copied) (nreverse not-copied))))

; IO-101: The ignored files a Worktree is given, Each field: pattern
; UC-97: Fork a conversation with its files, Success guarantee
(defun emacs-as-harness--take-back (directory copied)
  "Delete those of COPIED that Git does not ignore in DIRECTORY.
Return (KEPT . TAKEN)."
  (let (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
        (file-name-handler-alist nil)
        (taken nil)
        (more t))
    ; Git snapshots of a working tree, A copy that was the ignore file of its folder
    (while (and copied more)
      (let ((ignored (make-hash-table :test #'equal)))
        (dolist (name (split-string (emacs-as-harness--git
                                     directory nil "ls-files" "-z" "-o" "-i"
                                     "--exclude-standard")
                                    "\0" t))
          (puthash name t ignored))
        (let ((ignored-p (lambda (name) (gethash name ignored))))
          (setq more (seq-remove ignored-p copied)
                copied (seq-filter ignored-p copied)))
        (dolist (name more)
          (delete-file (concat (file-name-as-directory directory) name)))
        (setq taken (append more taken))))
    (cons copied taken)))

; UI-123: The notice while the ignored files are copied
; UI-182: The review of a Worktree's changes, case 3
; Windows and messages in Emacs, A message of two lines stands beside a question, and a message stays until a key or another
(defun emacs-as-harness--copy-ignored (root directory)
  "Give the new Worktree DIRECTORY the ignored files ROOT names for it.
Return those not copied."
  (when-let* ((files (emacs-as-harness--included-files root)))
    (message "Copying the ignored files .worktreeinclude names; C-g gives up.")
    (unwind-protect
        (pcase-let* ((`(,copied . ,not-copied)
                      (emacs-as-harness--copy-files root directory files))
                     (`(,kept . ,taken) (emacs-as-harness--take-back directory copied)))
          ; UI-182: The review of a Worktree's changes, case 3
          (when kept
            (let (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
                  (file-name-handler-alist nil)
                  (coding-system-for-write 'utf-8-unix))
              (write-region (string-join kept "\0") nil
                            (emacs-as-harness--given-mark directory) nil 'silent)))
          ; UI-124: The reply where an ignored file is not copied
          (sort (append not-copied taken) #'string<))
      (message nil))))

; UI-182: The review of a Worktree's changes, case 3
(defun emacs-as-harness--given-mark (directory)
  "The file that names the ignored files DIRECTORY was given, written then"
  (emacs-as-harness--git-dir-file directory "emacs-as-harness-given"))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
(defun emacs-as-harness--differs-mark (directory)
  "The file that names the files of DIRECTORY the filters give other text for"
  (emacs-as-harness--git-dir-file directory "emacs-as-harness-differs"))

; UI-182: The review of a Worktree's changes, case 3
; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
(defun emacs-as-harness--git-dir-file (directory name)
  "The file NAME in the Git directory of the Worktree DIRECTORY"
  (expand-file-name name (string-trim-right
                          (emacs-as-harness--git directory nil "rev-parse" "--absolute-git-dir")
                          "\n")))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule, "When a Worktree is made", and Example 3
(defun emacs-as-harness--unchecked-mark (directory)
  "The file that says the filters of the Worktree DIRECTORY are to be checked"
  (emacs-as-harness--git-dir-file directory "emacs-as-harness-unchecked"))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 3
(defun emacs-as-harness--unchecked (directory)
  "The Project's directory where DIRECTORY is a Worktree still to be checked"
  (when (emacs-as-harness--worktree-kept-p directory)
    (let (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
          (file-name-handler-alist nil)
          (mark (emacs-as-harness--unchecked-mark directory)))
      (when (file-exists-p mark)
        (with-temp-buffer
          (let ((coding-system-for-read 'utf-8-unix)
                (format-alist nil)
                (after-insert-file-functions nil))
            (insert-file-contents mark))
          (buffer-string))))))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Examples 3, 6 and 7
; UC-97: Fork a conversation with its files, Main success scenario step 2 and Minimal guarantee
; UC-90: Change a project in a Worktree, Extension 2a
; UC-97: Fork a conversation with its files, Extension 2a
; Confined commands and a separate Emacs, C-g while Emacs waits for a confined script
; Git snapshots of a working tree, What Git's calls do that matters to filters
; Git snapshots of a working tree, What an interrupted git worktree add leaves
; Git snapshots of a working tree, The user's filters on the files of another Worktree
; Git snapshots of a working tree, A file named as a revision stops Git
(defun emacs-as-harness--check (root directory checked commit)
  "Check the filters for the Worktree DIRECTORY of the Project at ROOT.
The files compared are those of CHECKED, confined, against COMMIT.  Where
CHECKED is nil they are those of a Worktree of the last commit of ROOT, taken
away afterwards.  Where the check comes to an end, DIRECTORY is no longer
marked as unchecked, and is marked as differing where the filters give other
text confined.
Return nil, or why the check could not be made."
  (let ((tree (or checked
                  (expand-file-name
                   (make-temp-name
                    (concat (file-name-nondirectory
                             (directory-file-name
                              (file-name-directory (directory-file-name directory))))
                            "-check-"))
                   (expand-file-name emacs-as-harness-worktree-root))))
        (temporary nil))
    (cl-flet
        ((tree-of (revision)
           (emacs-as-harness--git-id
            (emacs-as-harness--git root nil "rev-parse" (concat revision "^{tree}"))))
         (index-of (directory name)
           (let ((copy (expand-file-name name temporary)))
             (copy-file (string-trim-right
                         (emacs-as-harness--git
                          directory nil "rev-parse" "--path-format=absolute"
                          "--git-path" "index")
                         "\n")
                        copy nil t)
             copy)))
      (condition-case failure
          (unwind-protect
              (progn
                (unless checked
                  (emacs-as-harness--git root nil "worktree" "add" "-q" "--detach"
                                         tree commit))
                (let ((filters (emacs-as-harness--filter-settings tree))
                      (filtered ":(exclude,attr:!filter)"))
                  (unless (or (not filters)
                              (string-empty-p
                               (emacs-as-harness--git tree nil "ls-files" "--" filtered)))
                    (setq temporary (file-truename
                                     (make-temp-file "emacs-as-harness-check-" t)))
                    (index-of tree "index")
                    (let* ((committed (tree-of commit))
                           (renormalize (list "add" "--renormalize" "--" filtered))
                           (inside (emacs-as-harness--await
                                    (lambda (give)
                                      (emacs-as-harness--start-tree
                                       tree filters temporary renormalize give)))))
                      (when (consp inside)
                        (error "%s" (car inside)))
                      ; BR-80: A Project's Git filters run confined on a Worktree's files, Examples 3 and 4
                      (unless (equal inside committed)
                        ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule, "give the same confined"
                        (let* ((environment (list (concat "GIT_INDEX_FILE="
                                                          (index-of root "project-index"))
                                                  (concat "GIT_WORK_TREE=" tree)))
                               ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 7
                               (outside (condition-case nil
                                            (progn
                                              (emacs-as-harness--git root environment "read-tree" commit)
                                              (apply #'emacs-as-harness--git root environment renormalize)
                                              (emacs-as-harness--finish-tree root environment))
                                          (error committed))))
                          (unless (equal inside outside)
                            (let (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
                                  (file-name-handler-alist nil)
                                  (coding-system-for-write 'utf-8-unix))
                              (write-region (emacs-as-harness--git
                                             root nil "diff-tree" "-r" "--name-only" "-z" inside outside "--")
                                            nil (emacs-as-harness--differs-mark directory)
                                            nil 'silent))))))))
                (let (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
                      (file-name-handler-alist nil))
                  (delete-file (emacs-as-harness--unchecked-mark directory)))
                nil)
            (let ((inhibit-quit t))
              (when temporary
                (ignore-errors (delete-directory temporary t)))
              (unless checked
                (ignore-errors
                  (emacs-as-harness--git root nil "worktree" "remove" "--force" "--force"
                                         tree)))))
        (error (error-message-string failure))))))

; UC-90: Change a project in a Worktree, Main success scenario step 1, and Extension 1a
; UC-97: Fork a conversation with its files, Main success scenario step 2 and Extension 2a
; IO-93: Where a Worktree and its branch are, Format, Example, refused, and the paragraph on the writer
; UI-104: The reply where a Worktree cannot be made, its words and case 1
; UI-143: The reply where a Conversation cannot be forked, cases 2 and 3
(defun emacs-as-harness--make-worktree (session-id root &optional left-out of not-copied)
  "Make the Worktree of SESSION-ID for the Project at ROOT, and return it.
LEFT-OUT is as for `emacs-as-harness--write-tree'.  NOT-COPIED is called with
the ignored files .worktreeinclude names that it is not given.
OF is for a fork: (BEGIN . SNAPSHOT), the commit its branch begins with and that
of its files.
Signal an error that says what the user is told where it cannot be made."
  (let ((directory (emacs-as-harness--worktree-directory session-id root))
        (branch (concat "harness/" session-id)))
    (when (file-in-directory-p directory root)
      (error "Cannot make a Worktree in the Project: set emacs-as-harness-worktree-root to a directory outside it."))
    (condition-case failure
        (let* ((commit (or (car of) (emacs-as-harness--commit-files root left-out)))
               ; UC-90: Change a project in a Worktree, Minimal guarantee
               (new (not (or (file-exists-p directory)
                             (ignore-errors
                               (emacs-as-harness--git root nil "rev-parse" "-q" "--verify"
                                                      (concat "refs/heads/" branch))))))
               (made nil))
          (unwind-protect
              (progn
                (apply #'emacs-as-harness--git root nil "worktree" "add"
                       (append (and of '("--no-checkout")) (list "-b" branch directory commit)))
                (when of
                  (emacs-as-harness--check-out-snapshot directory (cdr of)))
                ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Examples 3, 4 and 6
                (ignore-errors
                  (when (and (emacs-as-harness--filter-settings directory)
                             (emacs-as-harness--head root))
                    (let (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
                          (file-name-handler-alist nil)
                          (coding-system-for-write 'utf-8-unix))
                      (write-region root nil (emacs-as-harness--unchecked-mark directory)
                                    nil 'silent))
                    (emacs-as-harness--check
                     root directory (and (not of) directory) (if of "HEAD" commit))))
                ; UC-90: Change a project in a Worktree, Main success scenario step 1, and Extension 2a
                ; UC-97: Fork a conversation with its files, Main success scenario step 2 and Extension 2a
                (let ((left (emacs-as-harness--copy-ignored root directory)))
                  (when not-copied
                    (funcall not-copied left)))
                (setq made t))
            (when (and new (not made))
              (emacs-as-harness--remove-worktree session-id root))))
      (error (error "%s: %s." (if of "Cannot fork here" "Cannot make a Worktree")
                    (string-remove-suffix "." (error-message-string failure)))))
    directory))

; UL-2: Tool, definition
; IO-150: The form that declares a Tool, the paragraph on the writer
(defvar emacs-as-harness--tools nil
  "Tools by name")

; IO-150: The form that declares a Tool, Format and Each field: parameters
(defun emacs-as-harness--parameter-p (parameter)
  "Parameter"
  (pcase parameter
    (`(,(and name (pred stringp)) . ,(and keys (pred plistp)))
     (and (not (equal name ""))
          (cl-loop for (key _) on keys by #'cddr
                   always (memq key '(:type :description :optional)))
          (memq (plist-get keys :type) '(string integer boolean))
          (stringp (plist-get keys :description))))))

; IO-150: The form that declares a Tool, Format, Each field, and the paragraphs on the function and the writer
; DD-11: Tool effect
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(cl-defun emacs-as-harness-define-tool (name &key description parameters effect function)
  "Declare the Tool NAME, or declare it again"
  (cl-flet ((check (field right)
              (unless right
                (error "Tool %s is out of its form at %s" name field))))
    (check "name" (and (stringp name)
                       (let ((case-fold-search nil))
                         (string-match-p "\\`[A-Za-z0-9_]+\\'" name))))
    (check "description" (stringp description))
    (check "parameters" (and (proper-list-p parameters)
                             (seq-every-p #'emacs-as-harness--parameter-p parameters)
                             (let ((names (mapcar #'car parameters)))
                               (equal names (seq-uniq names)))))
    (check "effect" (memq effect '(reads edits runs changes-emacs)))
    (check "function" (functionp function)))
  (setf (alist-get name emacs-as-harness--tools nil nil #'equal)
        (list :description description :parameters parameters
              :effect effect :function function))
  name)

; ADR-16: Build the harness's own features as Extensions, Decision
(load "emacs-as-harness-tools" nil t)

; DD-19: Enabled Tools defcustom, EnabledTools doc comment
(defvar emacs-as-harness--own-tools (reverse (mapcar #'car emacs-as-harness--tools))
  "Names of the Tools the harness itself declares")

; DD-19: Enabled Tools defcustom, EnabledTools doc comment
; BR-15: Only enabled Tools are offered to a model, Rule
(defcustom emacs-as-harness-enabled-tools emacs-as-harness--own-tools
  "Names of the Tools a model is offered"
  :type '(repeat string)
  :group 'emacs-as-harness)

; IO-146: OpenAI-style raw API interaction messages, Each field: tools
; IO-150: The form that declares a Tool, Each field: parameters
(defun emacs-as-harness--offered-tool (name tool)
  "Tool, as a model is offered it"
  (let ((parameters (plist-get tool :parameters)))
    `((type . "function")
      (function
       (name . ,name)
       (description . ,(plist-get tool :description))
       (parameters
        (type . "object")
        (properties
         . ,(cl-loop for (parameter . keys) in parameters
                     collect `(,(intern parameter)
                               (type . ,(symbol-name (plist-get keys :type)))
                               (description . ,(plist-get keys :description)))))
        (required
         . ,(vconcat (cl-loop for (parameter . keys) in parameters
                              unless (plist-get keys :optional)
                              collect parameter))))))))

; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
(defconst emacs-as-harness--buffer-tools
  '("read_buffer" "list_buffers" "describe_symbol" "describe_key" "apropos"
    "read_library" "show_artifact")
  "Names of the Tools that can be enabled in a Conversation about a Buffer")

; BR-15: Only enabled Tools are offered to a model, Rule
; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule and Example 4
(defun emacs-as-harness--enabled-tools (alone)
  "Names of the Tools enabled in a Conversation, ALONE one about a Buffer"
  (if alone
      (seq-filter (lambda (name) (member name emacs-as-harness--buffer-tools))
                  emacs-as-harness-enabled-tools)
    emacs-as-harness-enabled-tools))

; BR-15: Only enabled Tools are offered to a model, Rule and Examples 1 and 2
(defun emacs-as-harness--offered-tools (alone)
  "The enabled Tools, as a model is offered them, ALONE about a Buffer"
  (cl-loop for name in (emacs-as-harness--enabled-tools alone)
           for tool = (cdr (assoc name emacs-as-harness--tools))
           when tool collect (emacs-as-harness--offered-tool name tool)))

; IO-146: OpenAI-style raw API interaction messages, Each field: arguments
; IO-106: Tool interaction messages, Each field: arguments
(defun emacs-as-harness--arguments (json)
  "Arguments by name, or nil where JSON is no object"
  (let ((arguments (ignore-errors
                     (json-parse-string json :null-object :null :false-object :false))))
    (and (hash-table-p arguments) arguments)))

; IO-150: The form that declares a Tool, Each field: parameters
; IO-106: Tool interaction messages, Format
(defun emacs-as-harness--of-type-p (type value)
  "Of type"
  (pcase type
    ('string (stringp value))
    ('integer (or (integerp value)
                  (and (floatp value)
                       (ignore-errors (= value (truncate value))))))
    ('boolean (memq value '(t :false)))))

; BR-49: A request to a Tool is checked whole before the user is asked, Rule and Example 1
; IO-106: Tool interaction messages, Each field: message
(defun emacs-as-harness--arguments-fault (parameters arguments)
  "First fault of the arguments, or nil"
  (let ((value (lambda (parameter)
                 (gethash (car parameter) arguments :null))))
    (if (null arguments)
        "arguments are not a JSON object"
      (or (cl-loop for parameter in parameters
                   when (and (not (plist-get (cdr parameter) :optional))
                             (eq (funcall value parameter) :null))
                   return (format "missing argument: %s" (car parameter)))
          (cl-loop for name being the hash-keys of arguments
                   unless (assoc name parameters)
                   return (format "unknown argument: %s" name))
          (cl-loop for parameter in parameters
                   for type = (plist-get (cdr parameter) :type)
                   unless (or (eq (funcall value parameter) :null)
                              (emacs-as-harness--of-type-p type (funcall value parameter)))
                   return (format "argument %s is not a %s" (car parameter) type))))))

; IO-150: The form that declares a Tool, the paragraph on a string argument
(defun emacs-as-harness--arguments-plist (parameters arguments)
  "Arguments as a Tool's function takes them"
  (cl-loop for (name . keys) in parameters
           for value = (gethash name arguments :null)
           unless (eq value :null)
           append (list (intern (concat ":" name))
                        (pcase (plist-get keys :type)
                          ('integer (truncate value))
                          ('boolean (eq value t))
                          (_ value)))))

; IO-106: Tool interaction messages, Format and Each field
; DD-12: Tool message
(defun emacs-as-harness--tool-message (type operation text)
  "Tool message"
  `((type . ,(symbol-name type))
    (operation . ,operation)
    (,(pcase type ('result 'content) ('error 'message) ('refusal 'reason))
     . ,(emacs-as-harness--unicode text))))

; IO-140: Canonical transcript Tool call encoding, Each field
; IO-106: Tool interaction messages, Format and the paragraph on the writer
; UC-110: Get the model's answer in a Conversation, Extension 3a
; Emacs Lisp HTTP and JSON interfaces, What json-serialize gives
(defun emacs-as-harness--tool-request (tool-call-id operation json)
  "Request to a Tool, as the transcript has it"
  (cl-flet ((request (arguments)
              (emacs-as-harness--json
               `((type . "request") (operation . ,operation) (arguments . ,arguments)))))
    `((tool_call_id . ,tool-call-id)
      (content . ,(or (ignore-errors (request (emacs-as-harness--arguments json)))
                      (request nil))))))

; IO-146: OpenAI-style raw API interaction messages, Request mapping and Result, refusal, and error mapping
; IO-140: Canonical transcript Tool call encoding, Each field
(defun emacs-as-harness--tool-response (tool-call-id message)
  "Message that gives the model the Tool message that ended its request"
  `((role . "tool")
    (tool_call_id . ,tool-call-id)
    (content . ,(emacs-as-harness--json message))))

; UI-173: The view of one Conversation, its words for a Tool request and its first example
; IO-146: OpenAI-style raw API interaction messages, Each field: arguments
; Emacs Lisp HTTP and JSON interfaces, json-serialize writes a value that is neither object nor array
; IO-153: What an Extension can do with a Conversation, Each field: shown
(declare-function emacs-as-harness--print-value "emacs-as-harness-tools" (value))
(defun emacs-as-harness--request-line (operation json)
  "Line a view shows for a request to a Tool"
  (let* ((tool (cdr (assoc operation emacs-as-harness--tools)))
         (name (car (car (plist-get tool :parameters))))
         (arguments (emacs-as-harness--arguments json))
         (value (if (and name arguments) (gethash name arguments :null) :null)))
    (cond
     ((eq value :null))
     ((not (stringp value)) (setq value (emacs-as-harness--json value)))
     ((string-search "\n" value)
      (setq value (seq-find (lambda (line) (not (string-blank-p line))) (string-lines value)))))
    ; Describing the running Emacs from Emacs Lisp, What prin1 leaves that can disguise a value
    (setq operation (substring (emacs-as-harness--print-value operation) 1 -1))
    (if (stringp value)
        (concat operation " " value)
      operation)))

; UI-173: The view of one Conversation, its words and first example
(defun emacs-as-harness--text-shown-p (message)
  "Whether a view shows MESSAGE, of the user or the model, by its role"
  (let ((content (cdr (assq 'content message))))
    ; IO-153: What an Extension can do with a Conversation, Each field: cut-off
    (or (and (seq-empty-p (cdr (assq 'tool_calls message)))
             (not (assq 'cut_off message)))
        (and content (not (string-blank-p content))))))

; UC-110: Get the model's answer in a Conversation, Main success scenario step 3
(defun emacs-as-harness--answer-p (message)
  "Whether MESSAGE is an answer"
  (and (equal (cdr (assq 'role message)) "assistant")
       (not (assq 'tool_calls message))
       ; BR-87: A model's message counts only once it is whole, Rule
       (not (assq 'cut_off message))))

; IO-153: What an Extension can do with a Conversation, Each field: shown and tool-call-id
; UC-104: Have a Conversation show a table or a chart, Extension 3b
(defun emacs-as-harness--artifacts (messages)
  "The Artifacts that were drawn in MESSAGES, in order, each as (ID . CALL)"
  (let ((taken (make-hash-table :test #'equal))
        (drawn nil))
    (cl-loop
     for (message . rest) on messages
     do (cl-loop
         for call across (or (cdr (assq 'tool_calls message)) [])
         for index from 0
         when (equal "show_artifact" (gethash "name" (gethash "function" call)))
         do (let* ((answer (nth index (seq-take-while
                                       (lambda (next) (equal (cdr (assq 'role next)) "tool"))
                                       rest)))
                   (given (ignore-errors
                            (json-parse-string (cdr (assq 'content answer))))))
              (when (and given (equal (gethash "type" given) "result"))
                (let* ((id (gethash "id" call))
                       (number (cl-incf (gethash id taken 0))))
                  (push (cons (if (= number 1) id (format "%s#%d" id number)) call)
                        drawn))))))
    (nreverse drawn)))

; ADR-28: Draw an Artifact from data, not from a model's code, Decision
(declare-function emacs-as-harness--artifact-of "emacs-as-harness-tools" (arguments))
(defun emacs-as-harness--artifact-given (call)
  "The Artifact that the Tool call CALL of show_artifact asks for"
  (let ((function (gethash "function" call)))
    (emacs-as-harness--artifact-of
     (emacs-as-harness--arguments-plist
      (plist-get (cdr (assoc "show_artifact" emacs-as-harness--tools)) :parameters)
      (emacs-as-harness--arguments (gethash "arguments" function))))))

; IO-153: What an Extension can do with a Conversation, Each field: tool-call-id
(defun emacs-as-harness--artifact (session-id id)
  "The Artifact ID of the Conversation of SESSION-ID, or nil"
  (when-let* ((conversation (cdr (assoc session-id emacs-as-harness--conversations)))
              (call (cdr (assoc id (emacs-as-harness--artifacts
                                    (emacs-as-harness--conversation-messages conversation))))))
    (emacs-as-harness--artifact-given call)))

; UI-173: The view of one Conversation, its words and first example
; UI-173: The view of one Conversation, case 3
; IO-138: Canonical transcript message encoding, Each field: content and text
; IO-153: What an Extension can do with a Conversation, Each field: shown, line, not-done, and tool-call-id
; UI-149: The question before an Extension of one file is loaded, the paragraph on the line
; BR-54: Every Tool call has an answer before the model is sent more, Rule
(defun emacs-as-harness--shown-messages (messages &optional changes approved busy)
  "What a view shows for MESSAGES: a role with its content, or a line.
CHANGES has, for each request the user was asked about, the Tool call with a
plist of its :id and, once it is answered, the :line of what became of it.
APPROVED are the Tool calls the user approved, and BUSY is non-nil while the
Conversation is running or asking."
  (cl-loop with drawn = (emacs-as-harness--artifacts messages)
           for (message . rest) on messages
           for role = (cdr (assq 'role message))
           for content = (cdr (assq 'content message))
           for calls = (cdr (assq 'tool_calls message))
           for thinking = (cdr (assq 'thinking message))
           ; IO-153: What an Extension can do with a Conversation, Each field: thinking and shown
           when thinking collect (list :thinking thinking)
           when (member role '("user" "assistant"))
           when (emacs-as-harness--text-shown-p message)
           collect (cons role content) end
           and append (seq-map-indexed
                       (lambda (call index)
                         (let* ((function (gethash "function" call))
                                (operation (gethash "name" function))
                                (line (emacs-as-harness--request-line
                                       operation (gethash "arguments" function)))
                                (change (assq call changes))
                                ; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
                                (answer (nth index (seq-take-while
                                                    (lambda (next)
                                                      (equal (cdr (assq 'role next)) "tool"))
                                                    rest)))
                                (given (ignore-errors
                                         (json-parse-string (cdr (assq 'content answer)))))
                                (reason (and given (gethash "reason" given)))
                                ; IO-153: What an Extension can do with a Conversation, Each field: not-done
                                (failed nil))
                           (when change
                             (setq line (or (plist-get (cdr change) :line) line)))
                           ; UI-173: The view of one Conversation, case 2
                           (when (equal operation "run_command")
                             (when-let* ((result given)
                                         ; IO-106: Tool interaction messages, Format
                                         ; IO-104: Arguments and results of run_command, Each field: error
                                         (content (or (gethash "content" result)
                                                      (gethash "message" result))))
                               ; UI-173: The view of one Conversation, case 9
                               (setq failed (not (equal (car (string-lines content)) "exit 0")))
                               (setq line (concat line ": "
                                                  (emacs-as-harness-escape-unseen
                                                   (car (string-lines content)))))))
                           ; UI-173: The view of one Conversation, case 4
                           (when (member operation '("edit_file" "write_file"))
                             (let ((outcome (emacs-as-harness--edit-outcome
                                             (gethash "arguments" function)
                                             (cdr (assq 'content answer)))))
                               ; UI-173: The view of one Conversation, case 4
                               (setq failed (member outcome '(", not changed" ", may have changed"))
                                     line (concat line outcome))))
                           (when (equal operation "load_extension")
                             (let ((outcome (emacs-as-harness--load-outcome
                                             (gethash "arguments" function)
                                             (cdr (assq 'content answer))
                                             (memq call approved)
                                             busy)))
                               ; UI-149: The question before an Extension of one file is loaded, the paragraph on the line
                               (setq failed (not (equal outcome ""))
                                     line (concat line outcome))))
                           ; UI-173: The view of one Conversation, case 14
                           ; An Extension's Tool can be refused in these words unasked
                           (when (and (not change)
                                      (member operation '("set_variable" "bind_key"))
                                      (equal reason "the user did not approve this change"))
                             (setq failed t
                                   line (concat line ", refused")))
                           ; UI-173: The view of one Conversation, case 12
                           ; IO-106: Tool interaction messages, Each field: reason
                           (when (and (equal reason "operation not declared")
                                      (not (assoc operation emacs-as-harness--tools)))
                             (setq failed t
                                   line (concat (emacs-as-harness--print-value operation)
                                                ", no such Tool")))
                           ; IO-153: What an Extension can do with a Conversation, Each field: line and not-done
                           (cond (change (list :change (plist-get (cdr change) :id) :line line))
                                 ; IO-153: What an Extension can do with a Conversation, Each field: shown
                                 ((car (rassq call drawn))
                                  (list :artifact (car (rassq call drawn)) :line line))
                                 (failed (list :not-done line))
                                 (t line))))
                       calls)
           ; IO-153: What an Extension can do with a Conversation, Each field: cut-off
           when (assq 'cut_off message) collect :cut-off))

; UI-173: The view of one Conversation, case 4 and its examples
; IO-100: Arguments and results of the editing Tools, Each field: content
; IO-106: Tool interaction messages, Format and Each field: message and reason
(defun emacs-as-harness--edit-outcome (json answer)
  "What comes after the line of a request to edit with the arguments JSON.
ANSWER is the Tool message that answers it, or nil."
  (let* ((message (and answer (json-parse-string answer)))
         (content (and message (gethash "content" message))))
    (cond
     ((not message) "")
     ; UI-173: The view of one Conversation, case 13
     ; IO-106: Tool interaction messages, Each field: message
     ((string-match-p (concat "\\`\\(?:no result: the Tool call was interrupted, "
                              "and may or may not have been carried out"
                              "\\|no result in [0-9]+ seconds\\)\\'")
                      (or (gethash "message" message) ""))
      ", may have changed")
     ((not content) ", not changed")
     ; IO-100: Arguments and results of the editing Tools, Each field: content
     ((let ((first (format "%s is new, with " (gethash "target" (json-parse-string json)))))
        (and (string-prefix-p first content)
             (format ": +%d -0" (string-to-number (substring content (length first)))))))
     ((string-prefix-p "@@" content)
      (let ((lines (string-lines content)))
        (format ": +%d -%d"
                (seq-count (lambda (line) (string-prefix-p "+" line)) lines)
                (seq-count (lambda (line) (string-prefix-p "-" line)) lines))))
     (t ""))))

; UI-149: The question before an Extension of one file is loaded, the paragraph on the line
; UI-173: The view of one Conversation, case 3
; IO-106: Tool interaction messages, Each field: message and reason
; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
(declare-function emacs-as-harness--extension-file "emacs-as-harness-tools" (name))
(defun emacs-as-harness--load-outcome (json answer approved busy)
  "What comes after the line of a load_extension request with the arguments JSON.
ANSWER is the Tool message that answers it, or nil.  APPROVED is non-nil where
the user approved it, and BUSY while its Conversation is running or asking."
  (if (not answer)
      (if (or approved busy) "" ", not loaded")
    (let* ((message (json-parse-string answer))
           (words (gethash "message" message)))
      (pcase (gethash "type" message)
        ("result" "")
        ("refusal" (if (equal (gethash "reason" message) "the user did not approve this change")
                       ", refused"
                     ", not loaded"))
        ; UI-173: The view of one Conversation, case 3
        ((guard (equal words "no result: the Tool call was interrupted, and may or may not have been carried out"))
         (if approved "" ", not loaded"))
        ; UI-149: The question before an Extension of one file is loaded, "', not loaded: [error]' is after the line"
        ((guard (or (not approved)
                    (let ((name (gethash "name" (emacs-as-harness--arguments json))))
                      (member words
                              (list (format "%s is kept behind a symbolic link, and is not changed" name)
                                    (format "%s is the name of a library Emacs has" name)
                                    "its file has changes that could not be committed"
                                    (format "Opening input file: Not a regular file, %s"
                                            (emacs-as-harness--extension-file name)))))))
         (let ((first (seq-find (lambda (line) (not (string-blank-p line)))
                                (string-lines (or words "")))))
           (if first
               (concat ", not loaded: " (emacs-as-harness-escape-unseen first))
             ", not loaded")))
        (_ ", failed")))))

; BR-44: A Tool's operation ends once, and in time, Rule
; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision and Consequences
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
; UC-110: Get the model's answer in a Conversation, Extension 3d
(defun emacs-as-harness--later (function)
  "Call FUNCTION from a timer; return what drops it"
  (letrec ((drop (lambda ()
                   (cancel-timer timer)
                   (setq emacs-as-harness--requests
                         (delq drop emacs-as-harness--requests))))
           (timer (run-at-time 0 nil (emacs-as-harness--guarded
                                      (lambda ()
                                        (funcall drop)
                                        (save-match-data (funcall function)))))))
    (push drop emacs-as-harness--requests)
    drop))

; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
(defvar emacs-as-harness--operation nil
  "Operation whose Tool's function is at work")

; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule and Example 5
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Emacs Lisp HTTP and JSON interfaces, What tells that a function asks in the minibuffer
(defun emacs-as-harness--noting-questions (asking function)
  "Call FUNCTION, telling ASKING as each question it asks opens and closes"
  (let* ((operation (make-symbol "operation"))
         (depth nil)
         (setup (lambda ()
                  (when (and (eq operation emacs-as-harness--operation) (not depth))
                    (setq depth (minibuffer-depth))
                    (funcall asking t))))
         (exit (lambda ()
                 (when (and (eq operation emacs-as-harness--operation)
                            (eql depth (minibuffer-depth)))
                   (setq depth nil)
                   (funcall asking nil)))))
    (add-hook 'minibuffer-setup-hook setup)
    (add-hook 'minibuffer-exit-hook exit)
    (unwind-protect
        (let ((emacs-as-harness--operation operation))
          (funcall function))
      (remove-hook 'minibuffer-setup-hook setup)
      (remove-hook 'minibuffer-exit-hook exit))))

; BR-44: A Tool's operation ends once, and in time, Rule and Example 4
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Emacs Lisp HTTP and JSON interfaces, What ends a function that takes too long
(defun emacs-as-harness--stop-clocks (timers)
  "Stop those of TIMERS that run; return what starts them again"
  (let* ((with-timeout-timers (seq-filter (lambda (timer) (memq timer timer-list)) timers))
         (stopped (with-timeout-suspend)))
    (lambda () (with-timeout-unsuspend stopped))))

; IO-150: The form that declares a Tool, Each field: function
; BR-44: A Tool's operation ends once, and in time, Rule and Examples 1, 2, and 4
; IO-106: Tool interaction messages, Each field: message
; DD-27: Provider time limit defcustom, ProviderSeconds doc comment
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Emacs Lisp HTTP and JSON interfaces, What ends a function that takes too long
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; BR-17: User source state changes only by a change the user approved, Rule
; UC-110: Get the model's answer in a Conversation, Extensions 1b, 3a, and 3d
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
; Windows and messages in Emacs, Leaving the minibuffer puts back a displayed Buffer's point unless it was current at the question
(defun emacs-as-harness--call-tool (function context arguments give &optional asking)
  "Call GIVE once, after FUNCTION is left, with the first end it gave;
return what drops the operation"
  (letrec ((seconds emacs-as-harness-provider-seconds)
         (deadline (+ (float-time) seconds))
         (late (list 'error (format "no result in %d seconds" seconds)))
         (timer nil)
         (ended nil)
         (answer nil)
         (returned nil)
         (left nil)
         (passing nil)
         (limit nil)
         (since nil)
         (start nil)
         (drop (lambda ()
                 (setq ended t
                       give nil)
                 (cancel-timer timer)
                 (when passing
                   (funcall passing))
                 (setq emacs-as-harness--requests
                       (delq drop emacs-as-harness--requests))))
         (pass (lambda ()
                 (when give
                   (setq passing
                         (emacs-as-harness--later
                          (lambda ()
                            (setq emacs-as-harness--requests
                                  (delq drop emacs-as-harness--requests))
                            (funcall give
                                     (pcase answer
                                       (`(,(or 'result 'error) ,(pred stringp)) answer)
                                       (_ '(error "the Tool gave no result"))))))))))
         (end (emacs-as-harness--guarded
               (lambda (given)
                 (unless ended
                   (setq ended t
                         answer (if (< deadline (or since (float-time))) late given))
                   (cancel-timer timer)
                   (when left
                     (funcall pass)))
                 nil)))
         (question (lambda (asks)
                     (if asks
                         (setq since (float-time)
                               start (emacs-as-harness--stop-clocks (cons timer limit)))
                       (funcall start)
                       (setq deadline (+ deadline (- (float-time) since))
                             since nil)
                       (when ended
                         (cancel-timer timer)))
                     (when asking
                       (funcall asking asks)))))
    (setq timer (run-at-time seconds nil end late))
    (push drop emacs-as-harness--requests)
    (unwind-protect
        (condition-case failure
            (save-match-data
              (save-current-buffer
                (let ((inhibit-quit nil)
                      (enable-local-variables :safe)
                      (enable-local-eval nil)
                      (large-file-warning-threshold nil))
                  (with-timeout (seconds (funcall end late))
                    (setq limit with-timeout-timers)
                    (emacs-as-harness--noting-questions
                     question
                     (lambda () (funcall function context arguments end))))
                  (setq returned t))))
          ((error quit)
           (setq returned t)
           (funcall end (list 'error (error-message-string failure)))))
      (setq left t)
      (cond (ended (funcall pass))
            ((not returned) (funcall end nil))))
    drop))

; IO-108: Arguments and results of the Tools that change Emacs, the paragraph on the writer
(defvar emacs-as-harness--changing-tools)
(declare-function emacs-as-harness--extensions-project "emacs-as-harness-tools" ())
(declare-function emacs-as-harness--extension-text "emacs-as-harness-tools" (context name))
(declare-function emacs-as-harness--load-extension "emacs-as-harness-tools" (context arguments give))
(declare-function emacs-as-harness--run-command "emacs-as-harness-tools" (context arguments give))
(declare-function emacs-as-harness--repository-marks-p "emacs-as-harness-tools"
                  (held &optional exactly))

; BR-49: A request to a Tool is checked whole before the user is asked, Rule and Example 1
; BR-4: Undeclared operations are refused, Rule
; BR-15: Only enabled Tools are offered to a model, Example 2
; BR-17: User source state changes only by a change the user approved, Example 1
; UC-110: Get the model's answer in a Conversation, Extensions 1b, 2a, 2b, and 3a
; BR-44: A Tool's operation ends once, and in time, Rule
; IO-106: Tool interaction messages, Each field: message and reason
; UC-64: Let a model change the running Emacs, Main success scenario step 2 and Extension 1a
; BR-49: A request to a Tool is checked whole before the user is asked, Rule and Example 2
; BR-44: A Tool's operation ends once, and in time, Rule and Example 3
; UC-112: Have a model write an Extension of one file, Main success scenario steps 1 to 3 and Extension 2b
; UC-110: Get the model's answer in a Conversation, Extension 1b
; BR-76: Files are edited only in the Conversation's own Worktree, Rule and Example 3
; BR-77: No command runs unconfined without the user's approval, Rule
; IO-106: Tool interaction messages, Each field: reason
(defun emacs-as-harness--carry-out (context operation json give &optional asking ask)
  "Call GIVE once, later, with the Tool message that answers a request;
return what drops the operation.
Where the user is to be asked, call ASK, later, with the question instead."
  (let* ((tool (and (member operation (emacs-as-harness--enabled-tools
                                       (not (plist-get context :root))))
                    (cdr (assoc operation emacs-as-harness--tools))))
         (effect (plist-get tool :effect))
         (function (plist-get tool :function))
         (changing (alist-get function emacs-as-harness--changing-tools))
         (check (car changing))
         (shown (cadr changing))
         (try (nth 2 changing))
         (parameters (plist-get tool :parameters))
         (arguments (emacs-as-harness--arguments json))
         (fault (and tool (emacs-as-harness--arguments-fault parameters arguments)))
         (worktree (and (memq effect '(edits runs))
                        (emacs-as-harness--worktree (plist-get context :session-id)
                                                    (plist-get context :root))))
         (end (lambda (type text)
                (funcall give (emacs-as-harness--tool-message type operation text))))
         (tell (lambda (type text)
                 (emacs-as-harness--later (lambda () (funcall end type text))))))
    (cond ((null tool) (funcall tell 'refusal "operation not declared"))
          ((and (memq effect '(edits runs))
                ; BR-76: Files are edited only in the Conversation's own Worktree, Rule
                (not (and worktree (equal worktree (plist-get context :root)))))
           (funcall tell 'refusal "this Conversation has no Worktree"))
          (fault (funcall tell 'error fault))
          (check
           (let* ((trying nil)
                  (later
                   (emacs-as-harness--later
                    (lambda ()
                      (let* ((plist (emacs-as-harness--arguments-plist parameters arguments))
                             (question
                              (lambda (before context)
                                (funcall ask (list :operation operation :arguments plist
                                                   :shown (funcall shown plist)
                                                   :before before :check check
                                                   :function function :context context
                                                   :end end)))))
                        (condition-case checked
                            ; IO-108: Arguments and results of the Tools that change Emacs, Each field: text and error
                            (progn
                              ; BR-28: An Approval covers one exact change, Rule
                              ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
                              ; BR-54: Every Tool call has an answer before the model is sent more, Rule
                              (when (and (eq function #'emacs-as-harness--load-extension)
                                         (not (plist-get plist :text)))
                                (setq plist (plist-put plist :text
                                                       (emacs-as-harness--extension-text
                                                        context (plist-get plist :name)))))
                              (funcall check plist t))
                          (error (funcall end 'error (error-message-string checked)))
                          (:success
                           (if (not try)
                               (funcall question checked context)
                             (condition-case failure
                                 (setq trying
                                       (funcall
                                        try plist
                                        (lambda (outcome)
                                          (if (stringp outcome)
                                              (funcall end 'error outcome)
                                            (funcall question checked
                                                     (append context
                                                             (list :tried outcome)))))))
                               (error (funcall end 'error
                                               (error-message-string failure))))))))))))
             (lambda ()
               (funcall later)
               (when trying
                 (funcall trying)))))
          ((not (or (memq effect '(reads edits))
                    ; BR-26: Commands run only in a Worktree, Rule
                    (and (eq effect 'runs) (eq function #'emacs-as-harness--run-command))))
           (funcall tell 'refusal "the user did not approve this change"))
          (t (let (; BR-44: A Tool's operation ends once, and in time, Rule
                   (emacs-as-harness-provider-seconds
                    (+ emacs-as-harness-provider-seconds
                       (if (eq effect 'runs) emacs-as-harness-command-seconds 0))))
               ; IO-150: The form that declares a Tool, Each field: function
               (let ((default-directory
                      (let ((root (or (plist-get context :root) "/")))
                        (if (string-suffix-p "/" root) root (concat root "/")))))
                 (emacs-as-harness--call-tool
                  function context
                  (emacs-as-harness--arguments-plist parameters arguments)
                  (lambda (given) (apply end given))
                  asking)))))))

; UL-1: Conversation, definition
; DD-25: Conversation status
; BR-50: A Conversation goes on only once its transcript is whole, Rule
; UC-110: Get the model's answer in a Conversation, Extension 1b
; DD-18: Model provider, Provider doc comment
; BR-83: The default provider answers unless the user chooses another, Rule
; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
; UC-110: Get the model's answer in a Conversation, Extensions 1b and 3d
(cl-defstruct emacs-as-harness--conversation
  session-id root provider transcript messages unwritten status reason run
  ; IO-147: Canonical Org transcript encoding, Each section: PROJECT
  ; UI-178: The list of Conversations, "grouped under the name of their [[UL-22][Project]]'s root directory"
  written-root
  ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
  about
  ; UC-110: Get the model's answer in a Conversation, Extensions 1b, 1e, and 4a
  coming
  ; IO-153: What an Extension can do with a Conversation, Each field: shown
  shown
  ; UI-157: The reply where a function that follows events fails
  unheard
  refused (requested 0) changes approved
  ; IO-27: Canonical transcript fork encoding, the paragraph on the writer
  fork
  ; IO-147: Canonical Org transcript encoding, Each section: PROVIDER
  last-provider
  ; IO-153: What an Extension can do with a Conversation, Each field: context-used
  used)

; UC-110: Get the model's answer in a Conversation, Extension 1b
(defun emacs-as-harness--while-running (conversation function)
  "FUNCTION, kept to the run that is now"
  (let ((run (emacs-as-harness--conversation-run conversation)))
    (lambda (&rest arguments)
      (when (eq run (emacs-as-harness--conversation-run conversation))
        (apply function arguments)))))

; UC-110: Get the model's answer in a Conversation, Extensions 1a, 3c, and 3d
; DD-25: Conversation status, failed
(defun emacs-as-harness--fail (conversation reason &optional drop)
  "End as failed for REASON, DROP what is under way, and tell"
  (setf (emacs-as-harness--conversation-status conversation) 'failed
        (emacs-as-harness--conversation-reason conversation) reason
        (emacs-as-harness--conversation-coming conversation) nil)
  (when drop
    (funcall drop))
  (emacs-as-harness--tell conversation 'failed))

; UC-110: Get the model's answer in a Conversation, Extension 3d
; UI-156: The reply where the model provider gives no answer, case 10
(defun emacs-as-harness--failing (conversation)
  "What ends the run that is now, where the harness fails"
  (emacs-as-harness--while-running
   conversation
   (lambda (failure)
     (let ((drop (car (emacs-as-harness--conversation-run conversation))))
       (setf (emacs-as-harness--conversation-run conversation) nil)
       (emacs-as-harness--fail
        conversation
        (format "error in the harness: %s"
                (emacs-as-harness--first-line (error-message-string failure) 200))
        drop)))))

; DD-25: Conversation status, asking and running
; IO-133: The events an Extension can follow, Each field: type, and the paragraph on the writer
; UC-110: Get the model's answer in a Conversation, Extension 1b
(defun emacs-as-harness--set-status (conversation status)
  "Set CONVERSATION's STATUS, tell of a change, and return whether to go on"
  (let ((run (emacs-as-harness--conversation-run conversation)))
    (unless (eq status (emacs-as-harness--conversation-status conversation))
      (setf (emacs-as-harness--conversation-status conversation) status)
      (emacs-as-harness--tell conversation 'status))
    (eq run (emacs-as-harness--conversation-run conversation))))

; DD-25: Conversation status, asking and running
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule and Example 5
; UC-110: Get the model's answer in a Conversation, Extension 1b
(defun emacs-as-harness--asking (conversation)
  "Function that sets the status as a question opens and closes"
  (lambda (asks)
    (emacs-as-harness--set-status conversation (if asks 'asking 'running))))

; UL-1: Conversation, definition
(defvar emacs-as-harness--conversations nil
  "Conversations by session identifier")

; IO-133: The events an Extension can follow
(defvar emacs-as-harness-event-functions nil
  "Functions each event of a Conversation is told to, with one plist.
It is (:type TYPE :session-id ID), and :operation NAME where TYPE is
`tool-requested' or `tool-returned'.  While a model writes, `writing' comes up
to ten times a second for each Conversation, so a function is to be quick then.
`emacs-as-harness-conversation' reads the Conversation.")

; UC-36: Let a model run a project's commands, Extension 2b
(defvar emacs-as-harness--stopping-functions nil
  "Functions asked, with a session_id, for what its stop leaves of an operation.
The one that runs it ends it and returns its result; the others return nil.")

; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
; UI-70: The notice that a Conversation has its answer, or gets none, its words
; IO-153: What an Extension can do with a Conversation, Each field: view
(defvar-local emacs-as-harness-view-session-id nil
  "The session_id of the Conversation this Buffer shows, or nil.
A view of a Conversation sets it in its Buffer; the harness only reads it.")

; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
; IO-153: What an Extension can do with a Conversation, Each field: end
(defvar-local emacs-as-harness-view-end nil
  "Where the newest text this Buffer shows of its Conversation ends, or nil.
A position, an integer or a marker; nil is the end of the Buffer.  A view of a
Conversation sets it in its Buffer; the harness only reads it.")

; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
; IO-153: What an Extension can do with a Conversation, Each field: at
(defvar-local emacs-as-harness-session-id-at-point-function nil
  "A function that says which Conversation point is on in this Buffer, or nil.
It takes no arguments, and returns the session_id, or nil where point is on
none.  The Extension whose Buffer it is sets it; the harness only reads it.")

; IO-153: What an Extension can do with a Conversation, Each field: at
; UI-185: The command that forks a Conversation, "run in its view" and "or on its line in the list"
; UI-186: The command that reviews a Worktree's changes, "run in the Conversation's view" and "or on its line in the list"
(defun emacs-as-harness--conversation-here ()
  "The session_id of the Conversation this Buffer shows, or point is on, or nil."
  (or (emacs-as-harness--buffer-conversation (current-buffer))
      (and emacs-as-harness-session-id-at-point-function
           (funcall emacs-as-harness-session-id-at-point-function))))

; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
; IO-153: What an Extension can do with a Conversation, Each field: from
(defvar-local emacs-as-harness-start-from-function nil
  "A function that says what a Conversation started here is started as from.
It takes no arguments, and returns the session_id of a Conversation, for one
for the same Project or about the same Buffer; another Buffer; or nil, for this
Buffer itself.  Where that Buffer is closed, one is started for the Project
this Buffer's directory is in.  The Extension whose Buffer it is sets it; the
harness only reads it.")

; UI-178: The list of Conversations, case 2
(defun emacs-as-harness--first-user (messages)
  "The first message of the user's in MESSAGES, or nil"
  (seq-find (lambda (message) (equal (cdr (assq 'role message)) "user"))
            messages))

; UI-70: The notice that a Conversation has its answer, or gets none
; UI-178: The list of Conversations, case 2
(defun emacs-as-harness--first-message (conversation)
  "First message, as the user is told of it"
  (let ((first (emacs-as-harness--first-user
                (emacs-as-harness--conversation-messages conversation))))
    (emacs-as-harness--first-line (or (cdr (assq 'content first)) "no message yet") 40)))

; UI-173: The view of one Conversation, case 3
; UI-152: The question before the running Emacs is changed, its words and third example
; UI-76: The notice that a Conversation asks before it changes Emacs
; UI-84: The reply once a change is undone, or not, its words
; UI-149: The question before an Extension of one file is loaded, the paragraph on the notice and the line
(defun emacs-as-harness--question-words (shown)
  "What SHOWN, the arguments of a question, changes, where, and what comes after"
  (cond ((plist-get shown :key)
         (list (plist-get shown :key) (or (plist-get shown :keymap) "global-map")
               (plist-get shown :command)))
        ((plist-get shown :name)
         (list (plist-get shown :name) nil nil))
        (t (list (plist-get shown :target)
                 (or (plist-get shown :buffer) "every Buffer without its own value")
                 (plist-get shown :value)))))

; UI-70: The notice that a Conversation has its answer, or gets none
; UI-76: The notice that a Conversation asks before it changes Emacs
; UI-156: The reply where the model provider gives no answer, its reasons
; UC-110: Get the model's answer in a Conversation, Main success scenario step 4 and Extensions 1a, 3b, and 4b
(defun emacs-as-harness--notice (conversation type)
  "The notice of TYPE that CONVERSATION's state gives, or nil."
  (let* ((path (abbreviate-file-name
                (emacs-as-harness--conversation-transcript conversation)))
         (notice (pcase type
                   ('answered (cons "Answered" path))
                   ('failed (cons "No answer"
                                  (emacs-as-harness--conversation-reason conversation)))
                   ('unwritten (cons "Not written" path))
                   ; UI-76: The notice that a Conversation asks before it changes Emacs
                   ('status
                    (when-let* ((question
                                 (nth 2 (emacs-as-harness--conversation-run conversation))))
                      (cons "Asks"
                            (car (emacs-as-harness--question-words
                                  (plist-get question :shown)))))))))
    ; UI-70: The notice that a Conversation has its answer, or gets none, its words
    (when notice
      (format "%s: %s (%s)"
              (car notice)
              (emacs-as-harness--first-message conversation)
              (cdr notice)))))

; UI-70: The notice that a Conversation has its answer, or gets none
; IO-153: What an Extension can do with a Conversation, Each field: view and end
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
; A text that grows, in an ordinary Emacs Buffer, Whether a place is in sight is known before redisplay, where point is in sight
(defun emacs-as-harness--in-sight-p (conversation)
  "Whether the selected window has the end of CONVERSATION's newest text in sight"
  (let* ((window (selected-window))
         (buffer (window-buffer window)))
    (and (equal (buffer-local-value 'emacs-as-harness-view-session-id buffer)
                (emacs-as-harness--conversation-session-id conversation))
         (pos-visible-in-window-p
          (or (buffer-local-value 'emacs-as-harness-view-end buffer)
              (1+ (buffer-size buffer)))
          window))))

; IO-133: The events an Extension can follow, Format, Each field, and the paragraph on the writer
; UI-157: The reply where a function that follows events fails
; UI-70: The notice that a Conversation has its answer, or gets none
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(defun emacs-as-harness--tell (conversation type &optional operation still)
  "Tell event.  STILL, where given, says whether it is still to be told."
  (let ((notice (emacs-as-harness--notice conversation type))
        (failed nil))
    (run-hook-wrapped
     'emacs-as-harness-event-functions
     (lambda (function)
       (when (or (not still) (funcall still))
         ; IO-133: The events an Extension can follow, the paragraph on the writer
         ; Emacs Lisp HTTP and JSON interfaces, A setq under a let of a Buffer's variable changes the bound value
         (let ((default-directory "/"))
           (condition-case failure
               (funcall function
                        `(:type ,type
                          :session-id ,(emacs-as-harness--conversation-session-id
                                        conversation)
                          ,@(when operation (list :operation operation))))
             ((error quit)
              ; UI-157: The reply where a function that follows events fails
              (unless (and (eq type 'writing)
                           (memq function
                                 (emacs-as-harness--conversation-unheard conversation)))
                (when (eq type 'writing)
                  (push function (emacs-as-harness--conversation-unheard conversation)))
                (push (format "%s failed: %s"
                              (if (symbolp function) function "unnamed function")
                              (error-message-string failure))
                      failed))))))
       nil))
    (when (and notice (not (emacs-as-harness--in-sight-p conversation)))
      (emacs-as-harness--say notice))
    (mapc #'emacs-as-harness--say (nreverse failed))))

; BR-50: A Conversation goes on only once its transcript is whole, Rule
; UC-110: Get the model's answer in a Conversation, Extension 3b
; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
; IO-141: Canonical transcript Approval encoding, Format and the paragraph on the writer
; IO-147: Canonical Org transcript encoding, Each section: PROVIDER
; DD-18: Model provider, name
(defun emacs-as-harness--write (conversation item)
  "Append ITEM to the transcript, and return whether it could"
  (condition-case nil
      (let ((transcript (emacs-as-harness--conversation-transcript conversation))
            (tool-call-id (cdr (assq 'tool_call_id item)))
            (content (cdr (assq 'content item))))
        (prog1 (cond
                ((assq 'approval item)
                 (apply #'emacs-as-harness--append-drawer
                        transcript "Branches" (cdr (assq 'approval item))))
                (tool-call-id
                 (emacs-as-harness--append-tool-message transcript tool-call-id content))
                ; IO-147: Canonical Org transcript encoding, Each section: PROVIDER
                ; IO-138: Canonical transcript message encoding, Each field: cut_off, "is no answer"
                ((and (equal (cdr (assq 'role item)) "assistant")
                      (not (assq 'cut_off item)))
                 (let ((name (emacs-as-harness--line-name
                              (emacs-as-harness--provider-name
                               (emacs-as-harness--conversation-provider conversation)))))
                   (emacs-as-harness--append-response transcript name content
                                                      (cdr (assq 'tool_calls item))
                                                      (cdr (assq 'snapshot item))
                                                      (cdr (assq 'thinking item)))
                   (setf (emacs-as-harness--conversation-last-provider conversation) name)
                   t))
                (t (emacs-as-harness--append-message transcript (cdr (assq 'role item)) content
                                                     (cdr (assq 'tool_calls item))
                                                     (cdr (assq 'snapshot item))
                                                     (cdr (assq 'thinking item))
                                                     (cdr (assq 'cut_off item))
                                                     (cdr (assq 'buffers item))
                                                     (cdr (assq 'about item)))))
          (setf (emacs-as-harness--conversation-refused conversation) nil)))
    (error nil)))

; UC-110: Get the model's answer in a Conversation, Extension 3b
(defvar emacs-as-harness--holding nil
  "Non-nil where what is added is kept, to be written and told of later")

; BR-50: A Conversation goes on only once its transcript is whole, Rule and Examples 1, 2, 4, and 5
; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
; IO-133: The events an Extension can follow, Each field: operation, and the paragraph on the writer
; UC-110: Get the model's answer in a Conversation, Extensions 1b, 1d, 3b, and 3d
; BR-99: A provider's key goes to that provider alone, Rule
(defun emacs-as-harness--add (conversation &rest items)
  "Add messages, requests, and events, and return whether to go on"
  (cl-symbol-macrolet
      ((messages (emacs-as-harness--conversation-messages conversation))
       (unwritten (emacs-as-harness--conversation-unwritten conversation)))
    (let ((entered (emacs-as-harness--conversation-run conversation)))
      ; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
      (dolist (item (seq-filter #'consp items))
        (cond ((assq 'tool_calls item)
               (setf (emacs-as-harness--conversation-requested conversation) 0))
              ((and (assq 'tool_call_id item) (not (assq 'role item)))
               (cl-incf (emacs-as-harness--conversation-requested conversation)))))
      (setf messages (append messages
                             (seq-filter (lambda (item) (assq 'role (ensure-list item)))
                                         items))
            unwritten (append unwritten items))
      (while (and unwritten
                  (not emacs-as-harness--holding)
                  (let* ((item (ensure-list (car unwritten)))
                         (event (symbolp (car item))))
                    (when (or event (emacs-as-harness--write conversation item))
                      (setf unwritten (cdr unwritten))
                      (when event
                        (apply #'emacs-as-harness--tell conversation item))
                      t))))
      (when (and unwritten (not emacs-as-harness--holding))
        (when-let* ((run (emacs-as-harness--conversation-run conversation)))
          (setcar run nil))
        (setf (emacs-as-harness--conversation-status conversation) 'waiting)
        (emacs-as-harness--tell conversation 'unwritten))
      (and (null unwritten)
           (eq entered (emacs-as-harness--conversation-run conversation))))))

; UC-110: Get the model's answer in a Conversation, Extensions 1b and 4a
; DD-25: Conversation status, waiting
; IO-133: The events an Extension can follow, Each field: type
; UI-176: The reply once a Conversation is stopped
(defun emacs-as-harness--stop (conversation)
  "Stop a Conversation"
  ; UC-110: Get the model's answer in a Conversation, Extension 4a
  (if-let* ((unsaved (nth 3 (emacs-as-harness--conversation-run conversation))))
      (funcall unsaved)
    ; UC-110: Get the model's answer in a Conversation, Extension 4a
    ; UI-176: The reply once a Conversation is stopped
    (unless (eq (emacs-as-harness--drop conversation) 'answered)
      (emacs-as-harness--say
       (format "Stopped: %s" (emacs-as-harness--first-message conversation)))
      (emacs-as-harness--tell conversation 'stopped))))

; UC-110: Get the model's answer in a Conversation, Extensions 1b, 1e, and 4a
; DD-25: Conversation status, waiting
(defun emacs-as-harness--drop (conversation)
  "End the run of CONVERSATION and drop what is under way, so that it waits.
Return `answered' where what came was kept as the answer."
  (let ((drop (car (emacs-as-harness--conversation-run conversation))))
    (setf (emacs-as-harness--conversation-run conversation) nil
          (emacs-as-harness--conversation-coming conversation) nil
          (emacs-as-harness--conversation-status conversation) 'waiting)
    (when drop
      (funcall drop))))

; UC-110: Get the model's answer in a Conversation, Extensions 1b, 1e, 3d, 4a, and 4b
; BR-87: A model's message counts only once it is whole, Rule
; IO-133: The events an Extension can follow, the paragraph on the writer
(defun emacs-as-harness--keeping-what-came (conversation end)
  "What ends the request of END, and keeps what came of the message under way
where CONVERSATION then waits"
  (lambda ()
    (let ((message (and (eq 'waiting
                            (emacs-as-harness--conversation-status conversation))
                        (funcall end 'came))))
      (funcall end)
      (cond ((not message) nil)
            ((assq 'cut_off message)
             (emacs-as-harness--add conversation message)
             nil)
            (t (emacs-as-harness--add conversation message 'answered)
               'answered)))))

; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; UC-110: Get the model's answer in a Conversation, Extensions 1e, 4a, and 4b
; Emacs windows and messages, What is asked as Emacs is quit
(defun emacs-as-harness--quit ()
  "Keep what came of each model's message, asking nothing"
  (let ((inhibit-interaction t)
        (emacs-as-harness-event-functions nil))
    (pcase-dolist (`(,_ . ,conversation) emacs-as-harness--conversations)
      (condition-case nil
          (if-let* ((unsaved (nth 3 (emacs-as-harness--conversation-run conversation))))
              (funcall unsaved)
            (when (emacs-as-harness--conversation-coming conversation)
              (emacs-as-harness--drop conversation)))
        ((error quit) nil)))))

; UC-110: Get the model's answer in a Conversation, Extensions 1e and 4a
(add-hook 'kill-emacs-hook #'emacs-as-harness--quit)

; IO-133: The events an Extension can follow, the paragraph on the writer
; BR-99: A provider's key goes to that provider alone, Rule and Example 3
(defun emacs-as-harness--note-writing (conversation)
  "Have CONVERSATION told of as one more has come of"
  (let* ((run (emacs-as-harness--conversation-run conversation))
         (entry (assq conversation emacs-as-harness--writing))
         (now (list run (cadr run))))
    (if entry
        (setcdr entry now)
      (setq emacs-as-harness--writing
            (append emacs-as-harness--writing (list (cons conversation now))))))
  (emacs-as-harness--time-writing))

; IO-133: The events an Extension can follow, the paragraph on the writer
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness--time-writing ()
  "Set the timer that tells of what has come, where none is set"
  (unless emacs-as-harness--writing-timer
    (setq emacs-as-harness--writing-timer
          (run-at-time 0.1 nil #'emacs-as-harness--tell-writing))))

; IO-133: The events an Extension can follow, the paragraph on the writer
; HTTP clients for Emacs, What a chain of timers leaves the user
(defun emacs-as-harness--tell-writing ()
  "Tell `writing' of each Conversation whose message is still under way"
  (let ((round emacs-as-harness--writing))
    (setq emacs-as-harness--writing nil)
    (unwind-protect
        (pcase-dolist (`(,conversation ,run ,requests) round)
          (emacs-as-harness--tell
           conversation 'writing nil
           (lambda ()
             (and (eq run (emacs-as-harness--conversation-run conversation))
                  (eql requests (cadr run))
                  (emacs-as-harness--conversation-coming conversation)))))
      (setq emacs-as-harness--writing-timer nil)
      (when emacs-as-harness--writing
        (emacs-as-harness--time-writing)))))

; IO-153: What an Extension can do with a Conversation, Each field: shown
; UI-173: The view of one Conversation, case 3
(defun emacs-as-harness--shown-finished (conversation)
  "What is shown of the messages of CONVERSATION, kept until that changes"
  (let* ((messages (emacs-as-harness--conversation-messages conversation))
         (key (list (mapcar (lambda (entry)
                              (list (car entry)
                                    (plist-get (cdr entry) :id)
                                    (plist-get (cdr entry) :line)))
                            (emacs-as-harness--conversation-changes conversation))
                    (emacs-as-harness--conversation-approved conversation)
                    ; DD-25: Conversation status
                    (and (memq (emacs-as-harness--conversation-status conversation)
                               '(running asking))
                         t)
                    (mapcar #'cdr emacs-as-harness--tools)))
         (kept (emacs-as-harness--conversation-shown conversation)))
    (if (and kept (eq messages (nth 0 kept)) (equal key (nth 1 kept)))
        (nth 2 kept)
      (let ((shown (emacs-as-harness--shown-messages
                    messages
                    (emacs-as-harness--conversation-changes conversation)
                    (emacs-as-harness--conversation-approved conversation)
                    (nth 2 key))))
        (setf (emacs-as-harness--conversation-shown conversation)
              (list messages key shown))
        shown))))

; IO-153: What an Extension can do with a Conversation, Each field: shown, thinking, and cut-off
; BR-87: A model's message counts only once it is whole, Rule
(defun emacs-as-harness--shown-coming (conversation)
  "What is shown of what has come of the message the model of CONVERSATION writes"
  (when-let* ((coming (emacs-as-harness--conversation-coming conversation))
              (message (funcall coming 'came)))
    (let ((content (cdr (assq 'content message)))
          (thinking (cdr (assq 'thinking message))))
      (append (and thinking (list (list :thinking thinking)))
              (and content
                   (not (string-blank-p content))
                   (list (cons "assistant" content)))))))

; UI-156: The reply where the model provider gives no answer, its words and examples
; UI-43: The reply where a transcript cannot be written
; DD-25: Conversation status, failed
; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 1
; IO-153: What an Extension can do with a Conversation, Each field: shown, and the paragraph after the fields
(defun emacs-as-harness--shown (conversation)
  "What the view of CONVERSATION shows after its status"
  (append
   (emacs-as-harness--shown-finished conversation)
   (emacs-as-harness--shown-coming conversation)
   (cond
    ((or (emacs-as-harness--conversation-unwritten conversation)
         (emacs-as-harness--conversation-refused conversation))
     (list (format "The transcript cannot be written, and lacks what came last: %s."
                   (abbreviate-file-name
                    (emacs-as-harness--conversation-transcript conversation)))))
    ; UI-156: The reply where the model provider gives no answer, a Conversation resumed as failed
    ((and (eq (emacs-as-harness--conversation-status conversation) 'failed)
          (emacs-as-harness--conversation-reason conversation))
     (list (format
            ; UI-156: The reply where the model provider gives no answer, case 11
            (if (assq 'cut_off (car (last (emacs-as-harness--conversation-messages
                                           conversation))))
                "The answer was cut off: %s."
              "The model provider did not answer: %s.")
            (string-remove-suffix
             "." (emacs-as-harness--conversation-reason conversation))))))))

; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule
; IO-147: Canonical Org transcript encoding, Each section: PROJECT
(defun emacs-as-harness--project-of (session-id)
  "The local root of the Project of SESSION-ID, open or not, or nil"
  (let ((root (if-let* ((conversation (cdr (assoc session-id
                                                  emacs-as-harness--conversations))))
                  (emacs-as-harness--conversation-root conversation)
                (ignore-errors
                  (with-temp-buffer
                    (let ((coding-system-for-read 'utf-8))
                      (insert-file-contents (emacs-as-harness--transcript-path session-id)
                                            nil 0 4096))
                    (and (re-search-forward "^#\\+PROJECT: \\(.*\\)$" nil t)
                         (match-string 1)))))))
    ; BR-51: Nothing goes to another machine without the user's agreement, Rule
    (and root (file-name-absolute-p root) (not (file-remote-p root))
         (emacs-as-harness--plain-name root))))

; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
(defun emacs-as-harness--about (session-id)
  "What the Conversation of SESSION-ID is about: its Buffer, name, and file.
Nil where it is for a Project, or is not open in the running Emacs."
  (when-let* ((conversation (cdr (assoc session-id emacs-as-harness--conversations)))
              (about (emacs-as-harness--conversation-about conversation)))
    (emacs-as-harness--about-now about)))

; BR-101: A folder is taken for a Project where version control keeps it, Rule and Example 4
; UI-168: The command that starts a Conversation
(defun emacs-as-harness--about-here ()
  "What the Conversation that the current Buffer shows, or point is on, is about.
Nil where there is none about a Buffer."
  (when-let* ((session-id (emacs-as-harness--conversation-here)))
    (emacs-as-harness--about session-id)))

; IO-153: What an Extension can do with a Conversation, Each field: from
; UI-168: The command that starts a Conversation
; BR-101: A folder is taken for a Project where version control keeps it, Rule
(defun emacs-as-harness--start-place (&optional asked)
  "What a Conversation started here is started as from, as a plist.
It has the :session-id of a Conversation, or else the :directory, with the
:buffer where that is open.  ASKED are the Buffers that led here."
  (let ((from (and emacs-as-harness-start-from-function
                   (funcall emacs-as-harness-start-from-function))))
    (cond
     ((not from)
      (list :buffer (current-buffer) :directory default-directory))
     ((bufferp from)
      (cond
       ; IO-153: What an Extension can do with a Conversation, Each field: from
       ((not (buffer-live-p from)) (list :directory default-directory))
       (t (let ((asked (cons (current-buffer) asked)))
            (with-current-buffer from
              (if (memq from asked)
                  (list :buffer from :directory default-directory)
                (emacs-as-harness--start-place asked)))))))
     ((assoc from emacs-as-harness--conversations)
      (if (emacs-as-harness--about from)
          (list :session-id from)
        (list :session-id from
              :directory (file-name-as-directory
                          (emacs-as-harness--conversation-root
                           (cdr (assoc from emacs-as-harness--conversations)))))))
     (t (signal 'wrong-type-argument (list '(or null buffer session-id) from))))))

; IO-153: What an Extension can do with a Conversation, Format and the paragraph after the fields
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
; ADR-16: Build the harness's own features as Extensions, Decision
(defun emacs-as-harness-conversations ()
  "The session_ids of the Conversations opened in the running Emacs.
The one opened last is first."
  ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
  ; Emacs Lisp HTTP and JSON interfaces, What a copy of a list leaves shared
  (mapcar (lambda (entry) (copy-sequence (car entry)))
          emacs-as-harness--conversations))

; IO-153: What an Extension can do with a Conversation, Each field: asks and before
(defun emacs-as-harness--value-there (question otherwise)
  "What is there now where QUESTION would change it, or OTHERWISE"
  (condition-case nil
      (funcall (plist-get question :check) (plist-get question :arguments))
    (error otherwise)))

; IO-153: What an Extension can do with a Conversation, Each field: asks, operation, arguments, and before
; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
; IO-108: Arguments and results of the Tools that change Emacs, Each field: value and version
; IO-153: What an Extension can do with a Conversation, Format, change, and Each field: redefines
; UI-149: The question before an Extension of one file is loaded, "is shown as an escape" and case 1
; BR-66: The user is told what an Extension redefines, Rule
(defun emacs-as-harness--asks (conversation)
  "The change CONVERSATION asks about, as it is read, or nil"
  (when-let* ((question (nth 2 (emacs-as-harness--conversation-run conversation))))
    (list :operation (copy-sequence (plist-get question :operation))
          :arguments (mapcar (lambda (item)
                               (if (stringp item) (copy-sequence item) item))
                             (plist-get question :shown))
          :before (emacs-as-harness--value-there
                   question (copy-sequence (plist-get question :before)))
          :redefines (when-let* ((names (nth 3 (alist-get
                                                (plist-get question :function)
                                                emacs-as-harness--changing-tools))))
                       (funcall names (plist-get question :arguments)
                                (plist-get (plist-get question :context) :tried))))))

; IO-153: What an Extension can do with a Conversation, Each field: root
; UI-173: The view of one Conversation, "opening the view asks another machine for nothing"
(defun emacs-as-harness--named-root (conversation)
  "The root of CONVERSATION's Project as its transcript names it, or nil"
  (when-let* ((root (or (emacs-as-harness--conversation-written-root conversation)
                        (emacs-as-harness--conversation-root conversation))))
    (if (file-remote-p root) root (expand-file-name root))))

; IO-153: What an Extension can do with a Conversation, Format, Each field, and first example
; IO-153: What an Extension can do with a Conversation, Each field: source and worktree
; IO-93: Where a Worktree and its branch are, Format
; DD-25: Conversation status
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
; Emacs Lisp HTTP and JSON interfaces, The version control root is given abbreviated
; ADR-16: Build the harness's own features as Extensions, Decision
(defun emacs-as-harness-conversation (session-id)
  "What can be read of the Conversation of SESSION-ID, or nil.
It is a plist of the Project's :root, or nil, the :buffer's name, :file, and
:buffer-shown, the name as the user is shown it, of a Conversation about a
Buffer, each or nil, the :status, the :transcript's path,
what is :shown, in order: a cons of a role and a content, the model's thinking
as (:thinking TEXT), a line, a line that says that its request was refused or
failed, that there is no such Tool, or that its file may have changed, as
(:not-done LINE), :cut-off after a message or thinking that was cut off, the
change it :asks about, or nil, the :source it was forked from, or nil, its
:worktree, or nil, how many tokens it takes up as :context-used, or nil, and how
many its model's context holds as :context-total, or nil.  While the status is
`running', the last message or thinking can still grow."
  (when-let* ((conversation (cdr (assoc session-id emacs-as-harness--conversations))))
    ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
    ; Emacs Lisp HTTP and JSON interfaces, What a copy of a list leaves shared
    (let ((about (emacs-as-harness--about session-id)))
      (list :root (copy-sequence (emacs-as-harness--named-root conversation))
          ; IO-153: What an Extension can do with a Conversation, Each field: buffer and file
          :buffer (copy-sequence (nth 1 about))
          :file (copy-sequence (nth 2 about))
          ; IO-153: What an Extension can do with a Conversation, Each field: buffer-shown
          ; UI-174: The name shown of a Buffer a Conversation is about
          :buffer-shown (and about
                             (copy-sequence (emacs-as-harness--about-shown about)))
          :status (emacs-as-harness--conversation-status conversation)
          :transcript (copy-sequence
                       (emacs-as-harness--conversation-transcript conversation))
          :shown (mapcar (lambda (item)
                           (pcase item
                             (`(:change ,id :line ,line)
                              (list :change (copy-sequence id) :line (copy-sequence line)))
                             ; IO-153: What an Extension can do with a Conversation, Each field: line and tool-call-id
                             (`(:artifact ,id :line ,line)
                              (list :artifact (copy-sequence id) :line (copy-sequence line)))
                             ; IO-153: What an Extension can do with a Conversation, Each field: not-done
                             (`(:not-done ,line) (list :not-done (copy-sequence line)))
                             ; IO-153: What an Extension can do with a Conversation, Each field: thinking
                             (`(:thinking ,text) (list :thinking (copy-sequence text)))
                             ; IO-153: What an Extension can do with a Conversation, Each field: cut-off
                             (:cut-off :cut-off)
                             (`(,role . ,content)
                              (cons (copy-sequence role) (copy-sequence content)))
                             (_ (copy-sequence item))))
                         (emacs-as-harness--shown conversation))
          :asks (emacs-as-harness--asks conversation)
          ; IO-153: What an Extension can do with a Conversation, Each field: source
          :source (copy-sequence (car (emacs-as-harness--conversation-fork conversation)))
          ; IO-153: What an Extension can do with a Conversation, Each field: worktree
          :worktree (emacs-as-harness--worktree
                     session-id (emacs-as-harness--conversation-root conversation))
          ; IO-153: What an Extension can do with a Conversation, Each field: context-used and context-total
          :context-used (emacs-as-harness--conversation-used conversation)
          :context-total
          (let* ((provider (cdr (emacs-as-harness--conversation-provider
                                 conversation)))
                 (known (cdr (assoc (cons (plist-get provider :endpoint)
                                          (plist-get provider :model))
                                    emacs-as-harness--context-lengths))))
            (and (integerp known) known))))))

; IO-153: What an Extension can do with a Conversation, Format and Each field: directory
; UI-173: The view of one Conversation, "The directory of that buffer"
; ADR-16: Build the harness's own features as Extensions, Decision
(defun emacs-as-harness-view-directory (session-id)
  "The directory a view of the Conversation of SESSION-ID should be in, or nil.
It ends in a slash.  Nil where no Conversation of that session_id is open."
  (when-let* ((conversation (cdr (assoc session-id emacs-as-harness--conversations))))
    (if-let* ((about (emacs-as-harness--conversation-about conversation)))
        (emacs-as-harness--about-directory (emacs-as-harness--about-now about))
      ; UI-173: The view of one Conversation, "opening the view asks another machine for nothing"
      (let* ((file-name-handler-alist nil)
             (root (emacs-as-harness--conversation-root conversation)))
        (file-name-as-directory (or (emacs-as-harness--worktree session-id root)
                                    (expand-file-name root)))))))

; IO-153: What an Extension can do with a Conversation, Each field: tool-call-id
(defun emacs-as-harness--change-id (conversation id)
  "ID, or ID numbered where a change of CONVERSATION has it already"
  (let ((taken (mapcar (lambda (entry) (plist-get (cdr entry) :id))
                       (emacs-as-harness--conversation-changes conversation)))
        (unique id)
        (number 1))
    (while (member unique taken)
      (setq unique (format "%s#%d" id (cl-incf number))))
    unique))

; UC-110: Get the model's answer in a Conversation, Main success scenario steps 2 and 3, and Extensions 2a, 2b, and 3a
; UC-110: Get the model's answer in a Conversation, Extensions 1b and 3b
; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 4
; IO-146: OpenAI-style raw API interaction messages, Request mapping and Result, refusal, and error mapping
; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
; IO-133: The events an Extension can follow, the paragraph on the writer
; BR-44: A Tool's operation ends once, and in time, Rule
; UC-36: Let a model run a project's commands, Extension 2b
; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
; IO-133: The events an Extension can follow, Each field: type
(defun emacs-as-harness--use-tools (conversation calls)
  "Carry out CALLS in order, then send the messages"
  (if (null calls)
      (emacs-as-harness--agent-loop conversation)
    (let* ((id (gethash "id" (car calls)))
           (function (gethash "function" (car calls)))
           (operation (gethash "name" function))
           (arguments (gethash "arguments" function))
           (request (emacs-as-harness--tool-request id operation arguments)))
      (when (emacs-as-harness--add conversation request `(tool-requested ,operation))
        (let* ((run (emacs-as-harness--conversation-run conversation))
               (session-id (emacs-as-harness--conversation-session-id conversation))
               (root (emacs-as-harness--conversation-root conversation))
               (drop (emacs-as-harness--carry-out
                      (list :session-id session-id
                            ; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule
                            :root (or (emacs-as-harness--worktree session-id root) root))
                      operation arguments
                      (emacs-as-harness--while-running
                       conversation
                       (lambda (message)
                         (when (emacs-as-harness--add conversation
                                                      (emacs-as-harness--tool-response id message)
                                                      `(tool-returned ,operation))
                           (emacs-as-harness--use-tools conversation (cdr calls)))))
                      (emacs-as-harness--while-running
                       conversation (emacs-as-harness--asking conversation))
                      (emacs-as-harness--while-running
                       conversation
                       (lambda (question)
                         ; IO-153: What an Extension can do with a Conversation, Each field: tool-call-id
                         (push (list (car calls)
                                     :id (emacs-as-harness--change-id conversation id))
                               (emacs-as-harness--conversation-changes conversation))
                         (setf (nth 2 (emacs-as-harness--conversation-run conversation))
                               (append (list :tool-call-id id :call (car calls)
                                             :asked (cdr (assq 'content request)))
                                       question))
                         (emacs-as-harness--set-status conversation 'asking))))))
          (if (eq run (emacs-as-harness--conversation-run conversation))
              (setcar
               run
               (lambda ()
                 ; UC-36: Let a model run a project's commands, Extension 2b
                 ; UC-110: Get the model's answer in a Conversation, Extension 3d
                 ; DD-25: Conversation status, waiting
                 (let ((given (and (eq 'waiting
                                       (emacs-as-harness--conversation-status conversation))
                                   (run-hook-with-args-until-success
                                    'emacs-as-harness--stopping-functions session-id))))
                   (funcall drop)
                   (when given
                     (emacs-as-harness--add
                      conversation
                      (emacs-as-harness--tool-response
                       id (emacs-as-harness--tool-message (car given) operation (cadr given)))
                      `(tool-returned ,operation))))))
            (funcall drop)))))))

; UC-110: Get the model's answer in a Conversation, Main success scenario step 4 and Extension 4a
; UL-18: Snapshot, definition
; IO-25: Where a Snapshot is kept, Format and Each field: number
; IO-138: Canonical transcript message encoding, Each field: snapshot
; DD-25: Conversation status
; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule
(defun emacs-as-harness--answered (conversation content thinking)
  "Save the Snapshot of the answer CONTENT, then add the answer"
  (let* ((run (emacs-as-harness--conversation-run conversation))
         (session-id (emacs-as-harness--conversation-session-id conversation))
         (root (emacs-as-harness--conversation-root conversation))
         (number (1+ (seq-count #'emacs-as-harness--answer-p
                                (emacs-as-harness--conversation-messages conversation))))
         (add (emacs-as-harness--guarded
               (emacs-as-harness--while-running
                conversation
                (lambda (snapshot)
                  (setf (nth 3 run) nil
                        (emacs-as-harness--conversation-coming conversation) nil
                        (emacs-as-harness--conversation-status conversation) 'waiting)
                  (emacs-as-harness--add
                   conversation
                   (emacs-as-harness--answer-message content thinking snapshot)
                   'answered))))))
    ; UC-110: Get the model's answer in a Conversation, Extension 4a
    (if (not root)
        (funcall add nil)
      (when-let* ((end (emacs-as-harness--save-snapshot
                        (or (emacs-as-harness--worktree session-id root) root)
                        (format "refs/emacs-as-harness/%s/%d" session-id number)
                        add)))
        (setf (nth 3 run) (lambda () (funcall end) (funcall add nil))
              (emacs-as-harness--conversation-coming conversation)
              (lambda (&optional _)
                (emacs-as-harness--answer-message content thinking)))))))

; UC-110: Get the model's answer in a Conversation, Main success scenario steps 1 to 4
; UC-110: Get the model's answer in a Conversation, Extensions 1a, 1b, 1c, 3b, and 3c
; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 4
; ADR-4: Run the agent loop in the harness, Decision
; BR-83: The default provider answers unless the user chooses another, Rule and Example 4
; BR-53: A model that keeps requesting Tools is stopped, Rule and Example 2
; DD-21: Request limit defcustom, RequestsPerMessage doc comment
; UI-156: The reply where the model provider gives no answer, case 9
; DD-25: Conversation status
; BR-99: A provider's key goes to that provider alone, Rule
(defun emacs-as-harness--agent-loop (conversation)
  "Send the messages, and take the answer"
  (let* ((run (emacs-as-harness--conversation-run conversation))
         (fail (emacs-as-harness--while-running
                conversation
                (lambda (reason &optional message used)
                  (setcar run nil)
                  (setf (emacs-as-harness--conversation-coming conversation) nil)
                  ; IO-153: What an Extension can do with a Conversation, Each field: context-used
                  (when message
                    (setf (emacs-as-harness--conversation-used conversation) used))
                  ; UC-110: Get the model's answer in a Conversation, Extensions 1e and 3b
                  ; IO-138: Canonical transcript message encoding, Each field: cut_off, and the paragraph on the writer
                  ; IO-133: The events an Extension can follow, the paragraph on the writer
                  (when (or (not message)
                            (emacs-as-harness--add conversation message))
                    (emacs-as-harness--fail conversation reason))))))
    (if (>= (cadr run) emacs-as-harness-requests-per-message)
        (funcall fail (format "no answer after %d requests" (cadr run)))
      (cl-incf (cadr run))
      ; UI-157: The reply where a function that follows events fails
      (setf (emacs-as-harness--conversation-unheard conversation) nil)
      (let ((end
             (emacs-as-harness--raw-api-request
              (emacs-as-harness--conversation-messages conversation)
              (emacs-as-harness--while-running
               conversation
               (lambda (content calls &optional used thinking)
                 ; IO-153: What an Extension can do with a Conversation, Each field: context-used
                 (setf (emacs-as-harness--conversation-used conversation) used
                       (emacs-as-harness--conversation-coming conversation) nil)
                 (if calls
                     (progn
                       (setcar run nil)
                       ; IO-138: Canonical transcript message encoding, Each field: text and thinking
                       (when (emacs-as-harness--add
                              conversation
                              `((role . "assistant") (content . ,content)
                                ,@(and thinking `((thinking . ,thinking)))
                                (tool_calls . ,calls)))
                         (emacs-as-harness--use-tools conversation (append calls nil))))
                   (setcar run nil)
                   (emacs-as-harness--answered conversation content thinking))))
              fail
              (emacs-as-harness--while-running
               conversation
               (lambda (status)
                 (emacs-as-harness--set-status conversation status)))
              (emacs-as-harness--conversation-provider conversation)
              ; IO-118: OpenAI-style raw API list of models, the paragraph on when it is sent
              (= (cadr run) 1)
              ; IO-133: The events an Extension can follow, the paragraph on the writer
              (emacs-as-harness--while-running
               conversation
               (lambda () (emacs-as-harness--note-writing conversation)))
              ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
              (not (emacs-as-harness--conversation-root conversation)))))
        ; UC-110: Get the model's answer in a Conversation, Extensions 1b, 1e, and 4a
        (if (not (functionp end))
            (setcar run nil)
          (setcar run (emacs-as-harness--keeping-what-came conversation end))
          (when (eq run (emacs-as-harness--conversation-run conversation))
            (setf (emacs-as-harness--conversation-coming conversation) end)))))))

; UC-110: Get the model's answer in a Conversation, Main success scenario step 1, and Extension 3d
; ADR-5: Send provider requests asynchronously, Decision
; BR-53: A model that keeps requesting Tools is stopped, Rule and Example 3
; DD-25: Conversation status, running
(defun emacs-as-harness--run (conversation &rest items)
  "Add ITEMS to CONVERSATION in a new run, and send its messages"
  (setf (emacs-as-harness--conversation-run conversation) (list nil 0 nil nil)
        (emacs-as-harness--conversation-coming conversation) nil
        (emacs-as-harness--conversation-status conversation) 'running)
  (let ((emacs-as-harness--failure (emacs-as-harness--failing conversation)))
    (funcall
     (emacs-as-harness--guarded
      (lambda ()
        (when (apply #'emacs-as-harness--add conversation items)
          (emacs-as-harness--agent-loop conversation)))))))

; UC-90: Change a project in a Worktree, Extension 2a, "which holds no message"
(defun emacs-as-harness--holds-message-p (transcript)
  "May TRANSCRIPT, as it is now, hold a message"
  (let ((read (emacs-as-harness--read-transcript transcript)))
    (or (plist-get read :messages)
        (and (plist-member read :fault) (file-exists-p transcript)))))

; UI-117: The reply where files are left out of a new Worktree, its words and Example
; UI-124: The reply where an ignored file is not copied, case 2
; UC-90: Change a project in a Worktree, Main success scenario step 1
; UI-182: The review of a Worktree's changes
; Windows and messages in Emacs, A message given before a question is not seen
; Windows and messages in Emacs, A message of two lines stands beside a question, and a message stays until a key or another
(defun emacs-as-harness--say-left-out (large not-copied)
  "Say beside the question what the Worktree lacks.
LARGE are its files left out, and NOT-COPIED those of .worktreeinclude."
  (when (or large not-copied)
    (run-at-time
     0 nil #'emacs-as-harness--say
     (string-join
      (delq nil
            (list (and large
                       (format "Left out of the Worktree, being over 50 MB: %s."
                               (mapconcat #'emacs-as-harness-escape-unseen large ", ")))
                  (and not-copied (emacs-as-harness--not-copied-words not-copied))))
      "\n"))))

; UI-182: The review of a Worktree's changes, cases 4, 7, 9, and 11
; UI-124: The reply where an ignored file is not copied, case 1
(defun emacs-as-harness--first-five (files)
  "The names of the first five of FILES, and how many more there are"
  (concat (mapconcat #'emacs-as-harness-escape-unseen (take 5 files) ", ")
          (if (length> files 5) (format " and %d more" (- (length files) 5)) "")))

; UI-124: The reply where an ignored file is not copied, its words and Example
(defun emacs-as-harness--not-copied-words (files)
  "The words that say FILES are not copied into the Worktree"
  (format "Not copied into the Worktree: %s." (emacs-as-harness--first-five files)))

; UC-107: Inspect a project read-only, Main success scenario steps 1 and 2
; UC-107: Inspect a project read-only, Extension 2a
; UC-107: Inspect a project read-only, Extension 1e
; UI-56: The reply where a transcript cannot be created
; UC-110: Get the model's answer in a Conversation, Main success scenario steps 1 and 4
; UC-110: Get the model's answer in a Conversation, Extensions 1a and 1c
; IO-146: OpenAI-style raw API interaction messages, Format and Each field
; IO-8: Canonical transcript filename, Format and Each field
; IO-9: Raw API session identifier generation, Format and Each field
; IO-133: The events an Extension can follow, Each field: type
; DD-25: Conversation status
; BR-50: A Conversation goes on only once its transcript is whole, Examples 1 and 5
; UI-169: The words that ask the user for a Conversation's first message
; BR-17: User source state changes only by a change the user approved, Example 2
; BR-38: Session storage root is configurable through a defcustom, Example 3
; UC-110: Get the model's answer in a Conversation, Extension 1b
; BR-53: A model that keeps requesting Tools is stopped, Rule and Example 3
; UC-110: Get the model's answer in a Conversation, Extension 3d
; UC-110: Get the model's answer in a Conversation, Variation var 3
; BR-83: The default provider answers unless the user chooses another, Rule
; DD-18: Model provider, Provider doc comment
; UC-90: Change a project in a Worktree, Main success scenario steps 1 and 2, and Extensions 1a, 1e, 2a, and 2b
; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule
; UI-104: The reply where a Worktree cannot be made
(defun emacs-as-harness--start-conversation (project-root &optional provider change about)
  "Start a Conversation, with a Worktree where CHANGE.
It is for the Project at PROJECT-ROOT, or, where that is nil, ABOUT a Buffer."
  (let* ((provider (copy-tree (or provider (emacs-as-harness--default-provider))))
         (session-id (emacs-as-harness--new-session-id))
         ; IO-147: Canonical Org transcript encoding, Each section: PROJECT
         ; UI-173: The view of one Conversation, "opening the view asks another machine for nothing"
         (written (and project-root
                       (file-remote-p project-root)
                       (ignore-errors
                         (file-name-as-directory (expand-file-name project-root)))))
         ; UC-107: Inspect a project read-only, Extension 1e
         (transcript (condition-case nil
                         (emacs-as-harness--write-canonical-transcript
                          session-id (or written project-root) about)
                       (error nil)))
         (conversation (make-emacs-as-harness--conversation
                        :session-id session-id :transcript transcript
                        :root project-root
                        :written-root written
                        :provider provider
                        :status 'running))
         (messages nil))
    (if (not transcript)
        ; UI-56: The reply where a transcript cannot be created
        (progn
          (message "No Conversation is started: %s cannot be created."
                   (abbreviate-file-name
                    (emacs-as-harness--transcript-path session-id)))
          nil)
      (let ((fault nil)
            (worktree nil)
            (left nil)
            (not-copied nil))
        (unwind-protect
            (progn
              (when change
                (condition-case failure
                    (setq worktree (emacs-as-harness--make-worktree
                                    session-id project-root
                                    (lambda (files &rest _) (setq left files))
                                    nil
                                    (lambda (files) (setq not-copied files))))
                  (error (setq fault (error-message-string failure)))))
              (unless fault
                (let ((text (minibuffer-with-setup-hook
                                (lambda () (emacs-as-harness--say-left-out left not-copied))
                              ; UI-169: The words that ask the user for a Conversation's first message, its words and case 1
                              (read-string
                               (if about
                                   (format "User message about %s: "
                                           (emacs-as-harness--about-shown about))
                                 "User message: ")))))
                  (unless (string-blank-p text)
                    ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
                    (when about
                      (let ((now (emacs-as-harness--about-now about)))
                        (when (buffer-live-p (car now))
                          (setq about now)))
                      (setf (emacs-as-harness--conversation-about conversation) about))
                    (setq messages (emacs-as-harness--messages-for-user-input
                                    ; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule
                                    (or worktree project-root)
                                    (emacs-as-harness--user-message
                                     session-id project-root text about)))))))
          (unless messages
            (let ((inhibit-quit t))
              ; UC-90: Change a project in a Worktree, Extensions 1a and 2a
              (unless (emacs-as-harness--holds-message-p transcript)
                (when worktree
                  (emacs-as-harness--remove-worktree session-id project-root))
                (delete-file transcript)))))
        (when fault
          (message "%s" fault)))
      (when messages
        (let ((inhibit-quit t))
          (push (cons session-id conversation) emacs-as-harness--conversations)
          (apply #'emacs-as-harness--run conversation (append messages '(started)))
          (emacs-as-harness--say-not-open conversation about))
        session-id))))

; IO-153: What an Extension can do with a Conversation, Format, Each field, and the paragraph after the fields
; UC-108: Follow several Conversations at once, Extensions 3a and 3b
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
; ADR-16: Build the harness's own features as Extensions, Decision
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Emacs Lisp HTTP and JSON interfaces, What substring-no-properties returns
(defun emacs-as-harness-send-message (session-id text)
  "Send TEXT to the Conversation of SESSION-ID, and do not wait for the answer.
Return `written' where the message is in the transcript and the Conversation
runs.  Return `not-open', `empty', `running', or `unwritten', the first that
holds, where the message is not part of the Conversation and nothing is sent.
Signal an error where TEXT is not a string."
  (unless (stringp text)
    (signal 'wrong-type-argument (list 'stringp text)))
  (let ((conversation (cdr (assoc session-id emacs-as-harness--conversations))))
    (cond
     ((not conversation) 'not-open)
     ((string-blank-p text) 'empty)
     ((memq (emacs-as-harness--conversation-status conversation) '(running asking))
      'running)
     (t (emacs-as-harness--send conversation (substring-no-properties text))))))

; UC-110: Get the model's answer in a Conversation, Extension 1d
; BR-54: Every Tool call has an answer before the model is sent more, Rule and Examples 1, 2, and 4
; IO-106: Tool interaction messages, Each field: message
; IO-140: Canonical transcript Tool call encoding, the paragraph on the writer
; IO-133: The events an Extension can follow, Each field: type and operation
(defun emacs-as-harness--interrupted (conversation)
  "What gives each interrupted Tool call of CONVERSATION its error, to be added"
  (let* ((messages (emacs-as-harness--conversation-messages conversation))
         (asked (cl-position-if (lambda (message) (assq 'tool_calls message))
                                messages :from-end t)))
    (when asked
      (let ((answered (cl-count "tool" (nthcdr asked messages)
                                :key (lambda (message) (cdr (assq 'role message)))
                                :test #'equal)))
        (cl-loop for call in (nthcdr answered
                                     (append (cdr (assq 'tool_calls (nth asked messages))) nil))
                 for index from answered
                 for id = (gethash "id" call)
                 for function = (gethash "function" call)
                 for operation = (gethash "name" function)
                 when (>= index (emacs-as-harness--conversation-requested conversation))
                 append (list (emacs-as-harness--tool-request
                               id operation (gethash "arguments" function))
                              `(tool-requested ,operation))
                 append (list (emacs-as-harness--tool-response
                               id (emacs-as-harness--tool-message
                                   'error operation
                                   "no result: the Tool call was interrupted, and may or may not have been carried out"))
                              `(tool-returned ,operation)))))))

; UC-109: Resume a conversation, Extension 2c
; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule
(defun emacs-as-harness--opening (conversation message)
  "The messages that MESSAGE, the user's first to CONVERSATION, adds to it"
  (let ((root (emacs-as-harness--conversation-root conversation))
        (there (emacs-as-harness--conversation-messages conversation)))
    (seq-remove (lambda (message)
                  (and (equal (cdr (assq 'role message)) "system")
                       (seq-some (lambda (had) (equal (cdr (assq 'role had)) "system"))
                                 there)))
                (emacs-as-harness--messages-for-user-input
                 (or (emacs-as-harness--worktree
                      (emacs-as-harness--conversation-session-id conversation) root)
                     root)
                 message))))

; BR-50: A Conversation goes on only once its transcript is whole, Rule and Examples 2 and 3
; UC-109: Resume a conversation, Extension 2c
; BR-54: Every Tool call has an answer before the model is sent more, Rule
; IO-133: The events an Extension can follow, Each field: type, and the paragraph on the writer
; IO-153: What an Extension can do with a Conversation, Each field: written, running, and unwritten, and the paragraph after the fields
; UC-108: Follow several Conversations at once, Main success scenario steps 3 and 4
; ADR-5: Send provider requests asynchronously, Decision
(defun emacs-as-harness--send (conversation text)
  "Send CONVERSATION the further message TEXT"
  ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
  (let* ((about (emacs-as-harness--conversation-about conversation))
         (now (and about (emacs-as-harness--about-now about)))
         (message (emacs-as-harness--user-message
                   (emacs-as-harness--conversation-session-id conversation)
                   (emacs-as-harness--conversation-root conversation)
                   text now))
         (inhibit-quit t)
         (sent (lambda ()
                 (cl-count "user" (emacs-as-harness--conversation-messages conversation)
                           :key (lambda (message) (cdr (assq 'role message)))
                           :test #'equal)))
         (before (funcall sent))
         (first (not (emacs-as-harness--first-user
                      (emacs-as-harness--conversation-messages conversation))))
         (items (if first
                    (emacs-as-harness--opening conversation message)
                  (list message)))
         (whole (and (emacs-as-harness--add conversation)
                     (apply #'emacs-as-harness--add conversation
                            (emacs-as-harness--interrupted conversation)))))
    (cond
     ((< before (funcall sent)) 'running)
     ((not whole) 'unwritten)
     ((seq-every-p (lambda (item)
                     (when (emacs-as-harness--write conversation item)
                       (setf (emacs-as-harness--conversation-messages conversation)
                             (append (emacs-as-harness--conversation-messages conversation)
                                     (list item)))
                       t))
                   items)
      ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule and Example 12
      (when (assq 'about message)
        (setq about now)
        (setf (emacs-as-harness--conversation-about conversation) about))
      ; IO-133: The events an Extension can follow, Each field: type
      (emacs-as-harness--run conversation (if first 'started 'message))
      (emacs-as-harness--say-not-open conversation about)
      'written)
     (t
      (setf (emacs-as-harness--conversation-refused conversation) t
            (emacs-as-harness--conversation-status conversation) 'waiting)
      (emacs-as-harness--tell conversation 'unwritten)
      'unwritten))))

; UC-64: Let a model change the running Emacs, Main success scenario step 3 and Extensions 3a and 3c
; IO-141: Canonical transcript Approval encoding, Each field
; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
; IO-106: Tool interaction messages, Each field: reason
; IO-133: The events an Extension can follow, Each field: type, status, and the paragraph on the writer
; BR-50: A Conversation goes on only once its transcript is whole, Rule
; Describing the running Emacs from Emacs Lisp, Setting a variable as Customize does, and what a let around it hides
; Describing the running Emacs from Emacs Lisp, A change left by throw
(defun emacs-as-harness--answer (conversation run before approved)
  "Carry out the answer APPROVED to the question of RUN, asked of BEFORE"
  (let* ((question (nth 2 run))
         (time (format-time-string "%FT%TZ" nil t))
         (given (list 'refusal "the user did not approve this change"))
         (after before)
         (undo nil))
    (setf (nth 2 run) nil)
    ; UI-173: The view of one Conversation, case 3
    (when approved
      (push (plist-get question :call) (emacs-as-harness--conversation-approved conversation)))
    (unwind-protect
        (when approved
          (setq given (list 'error "the Tool gave no result"))
          ; UC-64: Let a model change the running Emacs, Extension 3c
          (condition-case failure
              (let ((inhibit-quit nil))
                (setq undo (funcall (plist-get question :function)
                                    (plist-get question :context)
                                    (plist-get question :arguments)
                                    (lambda (result) (setq given result)))))
            ((error quit) (setq given (list 'error (error-message-string failure))))))
      (when approved
        (setq after (emacs-as-harness--value-there question before)))
      ; UI-173: The view of one Conversation, case 3 and its examples
      ; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
      ; IO-153: What an Extension can do with a Conversation, Format, undo
      (pcase-let ((change (cdr (assq (plist-get question :call)
                                     (emacs-as-harness--conversation-changes conversation))))
                  (`(,target ,place ,asked)
                   (emacs-as-harness--question-words (plist-get question :shown))))
        (plist-put change :target target)
        (plist-put change :undo undo)
        ; UI-149: The question before an Extension of one file is loaded, the line once the user has answered
        (plist-put change :line
                   (format "%s %s%s%s"
                           (plist-get question :operation)
                           target
                           (if place
                               (format " in %s: %s → %s" place before
                                       (if (and approved (not (eq (car given) 'error)))
                                           after
                                         asked))
                             "")
                           ; UI-149: The question before an Extension of one file is loaded, the paragraph on the line
                           (cond ((not place) "")
                                 ((not approved) ", refused")
                                 ((eq (car given) 'error) ", failed")
                                 (t "")))))
      (apply #'emacs-as-harness--add
             conversation
             `((approval
                "tool_call_id" ,(emacs-as-harness--escape-content
                                 (plist-get question :tool-call-id))
                "asked" ,(plist-get question :asked)
                "answer" ,(if approved "approved" "refused")
                "time" ,time
                "before" ,(emacs-as-harness--escape-content before)
                "after" ,(emacs-as-harness--escape-content after)))
             ; UC-110: Get the model's answer in a Conversation, Extension 1b
             (when (eq run (emacs-as-harness--conversation-run conversation))
               (setf (emacs-as-harness--conversation-status conversation) 'running)
               '((status))))
      (let ((emacs-as-harness--holding
             (emacs-as-harness--conversation-unwritten conversation)))
        (apply (plist-get question :end) given)))))

; IO-153: What an Extension can do with a Conversation, Format, answer, Each field: approved, and the paragraph after the fields
; IO-141: Canonical transcript Approval encoding, Each field: before
; BR-28: An Approval covers one exact change, Rule and Examples 1 to 3
; BR-29: The running Emacs is changed by one Conversation at a time, Example 1
; UC-110: Get the model's answer in a Conversation, Extensions 2b and 3d
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(defun emacs-as-harness-answer-change (session-id change approved)
  "Answer the CHANGE the Conversation of SESSION-ID asks about.
CHANGE is the :asks of `emacs-as-harness-conversation', and APPROVED is non-nil
where the user approves it.  Return t where the answer is taken.  Return nil,
and do nothing, where CHANGE is not what the Conversation asks about now."
  (when-let* ((conversation (cdr (assoc session-id emacs-as-harness--conversations)))
              (now (emacs-as-harness--asks conversation))
              ((equal change now))
              (run (emacs-as-harness--conversation-run conversation))
              ((nth 2 run)))
    ; UC-110: Get the model's answer in a Conversation, Extensions 2b and 3d
    (let ((inhibit-quit t)
          (emacs-as-harness--failure (emacs-as-harness--failing conversation)))
      (funcall (emacs-as-harness--guarded #'emacs-as-harness--answer)
               conversation run
               (emacs-as-harness--value-there (nth 2 run) (plist-get (nth 2 run) :before))
               approved))
    t))

; IO-153: What an Extension can do with a Conversation, Format, undo, and Each field: undone, changed, no-change, and failed
; UC-64: Let a model change the running Emacs, Extension 3b
; UI-84: The reply once a change is undone, or not, its words and cases 1, 3, and 4
; UI-173: The view of one Conversation, case 3
; IO-133: The events an Extension can follow, Each field: type, undone, and the paragraph on the writer
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(defun emacs-as-harness-undo (session-id tool-call-id)
  "Undo the change TOOL-CALL-ID names in the Conversation of SESSION-ID.
Return `undone', `changed' where what the change set has been changed since,
`failed' where Emacs signaled an error, or `no-change' where they name no change
that can be undone.  The user is told of all but the last."
  (let* ((conversation (cdr (assoc session-id emacs-as-harness--conversations)))
         (change (and conversation
                      (cdr (seq-find
                            (lambda (entry)
                              (equal (plist-get (cdr entry) :id) tool-call-id))
                            (emacs-as-harness--conversation-changes conversation)))))
         (undo (plist-get change :undo))
         (target (plist-get change :target)))
    (if (not undo)
        'no-change
      (pcase-let ((`(,outcome . ,text)
                   (condition-case failure
                       (let ((inhibit-quit nil))
                         (funcall undo))
                     ((error quit) (cons 'failed (error-message-string failure))))))
        (when (eq outcome 'undone)
          (plist-put change :undo nil)
          (plist-put change :line (concat (plist-get change :line) ", undone")))
        ; IO-153: What an Extension can do with a Conversation, Each field: no-change, and the paragraph after the fields
        (unless (eq outcome 'no-change)
          (emacs-as-harness--say
           (pcase outcome
             ('changed (format "Not undone: %s is now %s." target text))
             ('failed (format "Not undone: %s: %s" target text))
             (_ (if (equal text "no value")
                    (format "Undone: %s has no value again." target)
                  (format "Undone: %s is %s again." target text))))))
        (when (eq outcome 'undone)
          (emacs-as-harness--tell conversation 'undone))
        outcome))))

; IO-134: The form of an entry in the list of providers, Format and Each field
; UI-62: The reply where the list of providers has a bad entry, case 1
; UI-62: The reply where the list of providers has a bad entry, case 3
; IO-134: The form of an entry in the list of providers, Format and Example, refused
; BR-99: A provider's key goes to that provider alone, Rule
(defun emacs-as-harness--form-fault (entry)
  "What the reply says of ENTRY's form, or nil where ENTRY is in it"
  (let ((fields (and (consp entry) (proper-list-p entry) (not (keywordp (car entry)))
                     (cons :name entry))))
    (or (cl-loop for (field fits type required) in '((:name stringp "string" t)
                                                     (:endpoint stringp "string" t)
                                                     (:model stringp "string" t)
                                                     (:key-function symbolp "symbol" nil))
                 for name = (substring (symbol-name field) 1)
                 for value = (plist-get fields field)
                 if (not value)
                 when required return (format "it has no %s" name) end
                 else unless (funcall fits value)
                 return (format "its %s is not a %s" name type))
        (cl-loop for (field value) on (cdr entry) by #'cddr
                 unless (or (not value) (memq field '(:endpoint :model :key-function)))
                 return (format "it has a field %s, which is none of its form"
                                (if (keywordp field) field "…"))))))

; UI-62: The reply where the list of providers has a bad entry
; BR-99: A provider's key goes to that provider alone, Rule
(defun emacs-as-harness--shown-entry (entry)
  "A copy of ENTRY, which has no name, as the reply shows it"
  (cl-flet ((plain (value)
              (if (or (stringp value) (symbolp value) (numberp value))
                  value
                '…)))
    (if (not (proper-list-p entry))
        (plain entry)
      (let ((head (and (not (keywordp (car entry))) (list (plain (car entry))))))
        (append head
                (cl-loop for rest on (nthcdr (length head) entry) by #'cddr
                         for field = (car rest)
                         collect (if (keywordp field) field '…)
                         when (cdr rest)
                         collect (let ((value (cadr rest)))
                                   (cond ((memq field '(:endpoint :model)) (plain value))
                                         ((not value) value)
                                         ((and (eq field :key-function) (symbolp value)) value)
                                         (t '…)))))))))

; UI-62: The reply where the list of providers has a bad entry
; UI-62: The reply where the list of providers has a bad entry, case 2
; IO-134: The form of an entry in the list of providers, Each field: name
; DD-18: Model provider, name
(defun emacs-as-harness--provider-fault ()
  "The reply where the list of providers has a bad entry, or nil"
  (let ((names (and emacs-as-harness-model
                    (list (plist-get (ignore-errors
                                       (emacs-as-harness--endpoint-address
                                        emacs-as-harness-provider-endpoint))
                                     :host)))))
    (cl-loop for entry in emacs-as-harness-providers
             for name = (car-safe entry)
             for fault = (or (emacs-as-harness--form-fault entry)
                             (and (member name names) "it names two providers"))
             when fault
             return (format "Fix %s in emacs-as-harness-providers: %s."
                            (if (stringp name)
                                name
                              (format "%S" (emacs-as-harness--shown-entry entry)))
                            fault)
             do (push name names))))

; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness--in-order (names &optional category)
  "Completion table of NAMES that keeps their order, of the CATEGORY given"
  (lambda (string predicate action)
    (if (eq action 'metadata)
        `(metadata (display-sort-function . identity)
                   (cycle-sort-function . identity)
                   ,@(and category `((category . ,category))))
      (complete-with-action action names string predicate))))

; UC-107: Inspect a project read-only, Extension 1b
; UI-60: The words that ask which model provider to use
; DD-18: Model provider, name
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Emacs Lisp HTTP and JSON interfaces, What completing-read gives for a choice with a first name
(defun emacs-as-harness--ask-provider ()
  "The provider the user chooses, or nil"
  (let* ((host (and emacs-as-harness-model
                    (plist-get (ignore-errors
                                 (emacs-as-harness--endpoint-address
                                  emacs-as-harness-provider-endpoint))
                               :host)))
         (names (append (and host (list host))
                        (mapcar #'car emacs-as-harness-providers)))
         (name (completing-read
                "Model provider: "
                (emacs-as-harness--in-order names)
                nil t nil nil (car names))))
    (or (assoc name emacs-as-harness-providers)
        (and (equal name host) (emacs-as-harness--default-provider)))))

; UC-107: Inspect a project read-only, Extensions 1a and 1d
; UC-109: Resume a conversation, Extensions 1b and 1c
; UI-175: The reply where no model is set, its words and case 1
; UI-62: The reply where the list of providers has a bad entry
(defun emacs-as-harness--unready (doing)
  "What says that no Conversation can be had with a provider, or nil.
DOING, \"starting\" or \"resuming\", is said where no model is set."
  (or (emacs-as-harness--provider-fault)
      (and (not (or emacs-as-harness-model emacs-as-harness-providers))
           (format "Set emacs-as-harness-model before %s a Conversation." doing))))

; UI-168: The command that starts a Conversation
; UI-32: The command that starts a Conversation that can edit
; UC-107: Inspect a project read-only, Main success scenario step 1
; UC-107: Inspect a project read-only, Extension 1b
; UC-90: Change a project in a Worktree, Extensions 1b, 1c, and 1d
; BR-83: The default provider answers unless the user chooses another, Rule and Examples 1 to 3
; UI-60: The words that ask which model provider to use
; BR-101: A folder is taken for a Project where version control keeps it, Rule and Examples 1 to 4
; UC-111: Ask about a Buffer, Extensions 1a to 1e
; UC-107: Inspect a project read-only, Extension 1c
; UI-179: The reply where the Buffer the list was opened from is no longer open
; UI-180: The reply where there is no Project, its words and case 1
; UC-111: Ask about a Buffer, Extensions 1f and 1g
; IO-153: What an Extension can do with a Conversation, Each field: from
(defun emacs-as-harness--new-conversation (ask change &optional root)
  "Start a Conversation, one that can edit where CHANGE.
It is for the Project the user is in, or else about the current Buffer, or as
`emacs-as-harness-start-from-function' says.
ROOT is the Project's root, where the caller has made it."
  (let* ((place (and (not root) (emacs-as-harness--start-place)))
         (session-id (plist-get place :session-id))
         (buffer (plist-get place :buffer))
         (directory (plist-get place :directory))
         (shown (cond (session-id (emacs-as-harness--about session-id))
                      (buffer (with-current-buffer buffer
                                (emacs-as-harness--about-here)))))
         (project-root
          (cond (root)
                (shown nil)
                (buffer (with-current-buffer buffer
                          (emacs-as-harness--project-root)))
                ; BR-101: A folder is taken for a Project where version control keeps it, Rule
                (t (with-temp-buffer
                     (setq default-directory directory)
                     (emacs-as-harness--project-root)))))
         (about (and (not project-root) (not change)
                     (or shown
                         (and buffer (emacs-as-harness--about-buffer buffer)))))
         (fault (and (or project-root about) (emacs-as-harness--unready "starting"))))
    (cond
     ((not (or project-root about))
      (cond
       (shown
        (message "Not in a Project: this Conversation is about %s."
                 (emacs-as-harness--about-shown shown)))
       ; UI-179: The reply where the Buffer the list was opened from is no longer open, its words
       ; UI-180: The reply where there is no Project, its words
       ((or buffer session-id change)
        (message "Not in a Project: %s is not under version control."
                 (abbreviate-file-name directory)))
       (t (message "The Buffer the list was opened from is no longer open."))))
     (fault (message "%s" fault))
     ((or ask (not emacs-as-harness-model))
      (when-let* ((provider (emacs-as-harness--ask-provider)))
        (emacs-as-harness--start-conversation project-root provider change about)))
     (t (emacs-as-harness--start-conversation project-root nil change about)))))

; UI-168: The command that starts a Conversation
(defun emacs-as-harness-start-conversation (&optional ask)
  "Start a Conversation; with ASK, ask which model provider to use"
  (interactive "P")
  (emacs-as-harness--new-conversation ask nil))

; UI-32: The command that starts a Conversation that can edit
(defun emacs-as-harness-start-change (&optional ask)
  "Start a Conversation that can edit, in a Worktree of its own.
With ASK, ask which model provider to use."
  (interactive "P")
  (emacs-as-harness--new-conversation ask t))

; UI-128: The command that has an Extension built
; UC-89: Have a model build an Extension, Main success scenario step 1
; UI-104: The reply where a Worktree cannot be made, its words
(defun emacs-as-harness-build-extension (&optional ask)
  "Start a Conversation in which a model builds an Extension.
With ASK, ask which model provider to use."
  (interactive "P")
  (let ((default-directory
         (condition-case failure
             (emacs-as-harness--extensions-project)
           (error (error "Cannot make a Worktree: %s."
                         (string-remove-suffix "." (error-message-string failure)))))))
    (emacs-as-harness--new-conversation ask t (abbreviate-file-name default-directory))))

(defvar emacs-as-harness--truenames nil
  "The truename of each directory already followed, while a choice is made")

; UI-181: The words that ask which Conversation to resume, "Those of the"
; BR-51: Nothing goes to another machine without the user's agreement, Rule
(defun emacs-as-harness--names-project-p (root project)
  "Whether ROOT, as a transcript names it, is the Project at PROJECT.
PROJECT ends in a slash.  Local paths are compared with their symbolic links
followed, a remote one as text, so that no connection is opened."
  (cl-flet ((follow (directory)
              (with-memoization (gethash directory emacs-as-harness--truenames)
                (emacs-as-harness--true-directory directory))))
    (or (equal (if (string-suffix-p "/" root) root (concat root "/")) project)
        (and (not (file-remote-p root))
             (not (file-remote-p project))
             (ignore-errors (equal (follow root) (follow project)))))))

; UI-181: The words that ask which Conversation to resume, "one whose Project or Buffer cannot be read"
; IO-147: Canonical Org transcript encoding, Format and Each section: PROJECT, BUFFER, and FILE
(defun emacs-as-harness--offered-head ()
  "What the head of the transcript in the Buffer names: a root, and ABOUT.
One is nil, or both where what it names cannot be read."
  (let ((case-fold-search nil)
        (root nil)
        (about nil))
    (goto-char (point-min))
    (when (re-search-forward "^\\* Messages$" nil t)
      (let ((end (match-beginning 0)))
        (goto-char (point-min))
        (when (re-search-forward "^#\\+\\(PROJECT\\|BUFFER\\): " end t)
          (let ((key (match-string 1)))
            (forward-line 0)
            (if (equal key "PROJECT")
                (when (looking-at "#\\+PROJECT: \\(.*\\)$")
                  (let ((named (match-string 1)))
                    (when (file-name-absolute-p named)
                      (setq root named))))
              (when-let* ((name (emacs-as-harness--read-header "BUFFER")))
                (forward-line)
                (if (looking-at-p "#\\+FILE:")
                    (when-let* ((file (emacs-as-harness--read-header "FILE"))
                                ((file-name-absolute-p file)))
                      (setq about (list nil name file)))
                  (setq about (list nil name nil)))))))))
    (list root about)))

; UC-109: Resume a conversation, Main success scenario step 1 and Extension 2c
; UI-181: The words that ask which Conversation to resume
; IO-147: Canonical Org transcript encoding, Each section: PROJECT, BUFFER, and FILE
; IO-138: Canonical transcript message encoding, Format
; Reading an Org transcript back in Emacs, How long reading transcripts takes
; Reading an Org transcript back in Emacs, How long the choice of a Conversation to resume takes to make
(defun emacs-as-harness--offer (transcript)
  "TRANSCRIPT as it is offered: a list of it, its first message, the root of
its Project, and the ABOUT of its Buffer.  The message is nil where it is
unreadable, and `none' where there is nothing to resume; the root and ABOUT are
both nil where what its head names is unreadable."
  (let (root about)
    (condition-case nil
        (with-temp-buffer
          (let ((coding-system-for-read 'utf-8))
            (insert-file-contents transcript))
          (pcase-setq `(,root ,about) (emacs-as-harness--offered-head))
          (list transcript
                (cond
                 ((not (or root about)) nil)
                 ((emacs-as-harness--first-user-text))
                 ((plist-member (emacs-as-harness--read-transcript transcript) :fault)
                  nil)
                 ; UI-181: The words that ask which Conversation to resume, "One that has a [[UL-8][Worktree]] and no message"
                 ((and root (emacs-as-harness--worktree
                             (file-name-base transcript)
                             (concat "/" (emacs-as-harness--root-name root))))
                  "no message yet")
                 (t 'none))
                root about))
      (error (list transcript nil root about)))))

; UI-181: The words that ask which Conversation to resume, "with the name of its Project's root directory"
; BR-51: Nothing goes to another machine without the user's agreement, Rule
(defun emacs-as-harness--root-name (root)
  "The name of the directory ROOT, read from the path alone"
  (let ((file-name-handler-alist nil))
    (file-name-nondirectory (directory-file-name root))))

; UI-181: The words that ask which Conversation to resume, "by its path alone"
; BR-51: Nothing goes to another machine without the user's agreement, Rule
(defun emacs-as-harness--root-holding (directory roots)
  "The deepest of ROOTS on another machine that DIRECTORY is in, or nil"
  (let ((deepest nil))
    (dolist (root roots)
      (when (file-remote-p root)
        (let ((root (if (string-suffix-p "/" root) root (concat root "/"))))
          (when (and (string-prefix-p root directory)
                     (< (length deepest) (length root)))
            (setq deepest root)))))
    deepest))

; UC-109: Resume a conversation, Main success scenario step 1 and Extension 1a
; BR-101: A folder is taken for a Project where version control keeps it, Rule and Example 4
; UI-181: The words that ask which Conversation to resume, "Asking this asks another machine for nothing"
; IO-153: What an Extension can do with a Conversation, Each field: root, view, and from
; UI-178: The list of Conversations, "The list's directory is the root of the Project"
(defun emacs-as-harness--user-place (roots)
  "Where the user is: (ROOT . nil) in the Project at ROOT, which ends in a
slash, or (nil . ABOUT) in none, ABOUT the Buffer the user is in, or nil.
ROOTS are those the transcripts name."
  (let* ((place (emacs-as-harness--start-place))
         (session-id (plist-get place :session-id))
         (buffer (plist-get place :buffer))
         (directory (plist-get place :directory))
         (about (cond (session-id (emacs-as-harness--about session-id))
                      (buffer (with-current-buffer buffer
                                (emacs-as-harness--about-here)))))
         (open (mapcar (lambda (entry) (emacs-as-harness--named-root (cdr entry)))
                       emacs-as-harness--conversations))
         (shown (and buffer
                     (cdr (assoc (emacs-as-harness--buffer-conversation buffer)
                                 emacs-as-harness--conversations))))
         (shown-root (and shown (emacs-as-harness--named-root shown)))
         (here (lambda ()
                 (cons nil (and buffer (emacs-as-harness--about-buffer buffer))))))
    (cond
     (about (cons nil about))
     (session-id
      (list (file-name-as-directory
             (emacs-as-harness--named-root
              (cdr (assoc session-id emacs-as-harness--conversations))))))
     ((and shown-root (file-remote-p shown-root))
      (list (file-name-as-directory shown-root)))
     ((file-remote-p directory)
      (if-let* ((root (emacs-as-harness--root-holding
                       directory (append roots (delq nil open)))))
          (list root)
        (funcall here)))
     (t (if-let* ((root (if buffer
                            (with-current-buffer buffer
                              (emacs-as-harness--project-root))
                          (with-temp-buffer
                            (setq default-directory directory)
                            (emacs-as-harness--project-root)))))
            (list (file-name-as-directory (expand-file-name root)))
          (funcall here))))))

; UI-181: The words that ask which Conversation to resume, "Those of the"
; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
(defun emacs-as-harness--of-place-p (root about place)
  "Whether the Conversation for the Project at ROOT, or ABOUT a Buffer, is one
of PLACE, as `emacs-as-harness--user-place' gives it"
  (pcase-let ((`(,project . ,here) place))
    (cond
     (project (and root (emacs-as-harness--names-project-p root project)))
     ((and about here)
      (pcase-let ((`(,_ ,name ,file) about)
                  (`(,_ ,here-name ,here-file) here))
        (and (not (string-search "\ufffd" (or file name)))
             (if (or file here-file)
                 (equal file here-file)
               (equal name here-name))))))))

; UI-181: The words that ask which Conversation to resume, "Those of the"
; UC-109: Resume a conversation, Main success scenario step 1
; IO-8: Canonical transcript filename, Format
; IO-9: Raw API session identifier generation, Each field: prefix
; DD-22: Session storage root defcustom
(defun emacs-as-harness--offered ()
  "The Conversations to resume, each as `emacs-as-harness--offer' gives it and
then whether it is one of where the user is: those first, and of either the one
changed last first"
  (let* ((root (emacs-as-harness--session-root))
         (emacs-as-harness--truenames (make-hash-table :test #'equal))
         (read (cl-loop for transcript in (and (file-directory-p root)
                                               (sort (directory-files root t "\\`ses_.*\\.org\\'")
                                                     #'file-newer-than-file-p))
                        unless (assoc (file-name-base transcript)
                                      emacs-as-harness--conversations)
                        collect (emacs-as-harness--offer transcript)))
         (place (and read
                     (emacs-as-harness--user-place
                      (delq nil (mapcar #'caddr read)))))
         (offered (cl-loop for (transcript first root about) in read
                           unless (eq first 'none)
                           collect (list transcript first root about
                                         (emacs-as-harness--of-place-p
                                          root about place)))))
    (append (seq-filter (lambda (one) (nth 4 one)) offered)
            (seq-remove (lambda (one) (nth 4 one)) offered))))

; UI-181: The words that ask which Conversation to resume, "with the name of its Project's root directory" and case 2
; UC-109: Resume a conversation, Extension 1f
(defun emacs-as-harness--project-words (root there)
  "What says that a Conversation is of the Project at ROOT.
THERE keeps of each root on this machine whether it was found a directory."
  (concat (emacs-as-harness--root-name root)
          (and (not (file-remote-p root))
               (eq (with-memoization (gethash root there)
                     (if (file-directory-p root) 'there 'gone))
                   'gone)
               ", no longer there")))

; UI-181: The words that ask which Conversation to resume, cases 2 and 3
; UI-174: The name shown of a Buffer a Conversation is about
; UC-109: Resume a conversation, Extension 1g
(defun emacs-as-harness--buffer-offered-words (about)
  "What says that a Conversation is ABOUT a Buffer"
  (let ((now (emacs-as-harness--about-now about)))
    (concat (emacs-as-harness--about-shown now)
            (and (not (buffer-live-p (car now))) ", not open"))))

; UI-181: The words that ask which Conversation to resume, its words and examples
; UI-70: The notice that a Conversation has its answer, or gets none, its words
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Emacs Lisp HTTP and JSON interfaces, What completing-read gives for a choice with a first name
(defun emacs-as-harness--ask-resume (offered)
  "The transcript of those OFFERED that the user chooses, or nil"
  (let* ((there (make-hash-table :test #'equal))
         (buffers (make-hash-table :test #'equal))
         (names
          ; UI-181: The words that ask which Conversation to resume, case 3
          (let ((emacs-as-harness--in-no-project (make-hash-table :test #'equal)))
            (mapcar (pcase-lambda (`(,transcript ,first ,root ,about ,ours))
                      (cons (format "%s (%s%s, %s)"
                                    (if first
                                        (emacs-as-harness--first-line first 40)
                                      "unreadable")
                                    (cond
                                     (ours "")
                                     (root
                                      (concat (emacs-as-harness--project-words root there)
                                              ", "))
                                     (about
                                      (concat (with-memoization (gethash (cdr about) buffers)
                                                (emacs-as-harness--buffer-offered-words about))
                                              ", "))
                                     (t ""))
                                    (format-time-string
                                     "%F %R" (file-attribute-modification-time
                                              (file-attributes transcript)))
                                    (file-name-base transcript))
                            transcript))
                    offered))))
    (cdr (assoc (completing-read "Resume which Conversation? "
                                 (emacs-as-harness--in-order
                                  (mapcar #'car names)
                                  'emacs-as-harness-conversation)
                                 nil t)
                names))))

; UI-181: The words that ask which Conversation to resume, "It completes over those"
(add-to-list 'completion-category-defaults
             '(emacs-as-harness-conversation (styles basic substring)))

; UI-138: The question before another provider answers a resumed Conversation, its words and case 1
; BR-83: The default provider answers unless the user chooses another, Rule and Examples 5, 7, and 8
; UC-109: Resume a conversation, Extension 2d
(defun emacs-as-harness--may-answer-p (provider messages last)
  "Whether PROVIDER may answer a Conversation with MESSAGES, unchosen.
LAST is the name of the provider that last responded in it, or nil.  Ask the
user where PROVIDER is another, on another machine."
  (let ((host (plist-get (ignore-errors
                           (emacs-as-harness--endpoint-address
                            (plist-get (cdr provider) :endpoint)))
                         :host))
        (name (emacs-as-harness--provider-name provider)))
    (or (not (seq-some (lambda (message) (equal (cdr (assq 'role message)) "assistant"))
                       messages))
        (not host)
        (emacs-as-harness--this-machine-p host)
        (equal last name)
        (let ((use-dialog-box nil))
          (yes-or-no-p
           (format "%s Let %s answer it now? "
                   (if last
                       (format "%s answered this Conversation before." last)
                     "It is not known who answered this Conversation before.")
                   name))))))

; UC-109: Resume a conversation, Minimal guarantee, Main success scenario step 2, and Extensions 2a, 2b, and 2d
; UI-79: The reply where a transcript cannot be read, its words and case 1
; DD-25: Conversation status, waiting and failed
; IO-133: The events an Extension can follow, Each field: type
; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
; BR-83: The default provider answers unless the user chooses another, Rule
; UC-97: Fork a conversation with its files, Main success scenario step 4
(defun emacs-as-harness--resume (transcript provider &optional event unchosen)
  "Open the Conversation of TRANSCRIPT, which PROVIDER is to answer.
EVENT, `resumed' where not given, is told of.  UNCHOSEN is non-nil where the
user resumes it without choosing PROVIDER."
  (let* ((read (emacs-as-harness--read-transcript transcript))
         (session-id (file-name-base transcript))
         (line (plist-get read :fault))
         (messages (plist-get read :messages))
         (last (car (last messages))))
    (cond
     ((plist-member read :fault)
      (message "Cannot read %s%s."
               (file-name-nondirectory transcript)
               (if line (format ", line %d" line) "")))
     ; BR-83: The default provider answers unless the user chooses another, Rule and Examples 7 and 8
     ((or (not unchosen)
          (emacs-as-harness--may-answer-p provider messages (plist-get read :provider)))
      (let ((inhibit-quit t))
        (unless (assoc session-id emacs-as-harness--conversations)
          (let ((conversation
                 (make-emacs-as-harness--conversation
                  :session-id session-id :transcript transcript
                  :root (plist-get read :root)
                  ; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule
                  :about (when-let* ((name (plist-get read :buffer)))
                           (list nil name (plist-get read :file)))
                  :last-provider (plist-get read :provider)
                  :messages messages
                  :requested (plist-get read :requested)
                  :approved (plist-get read :approved)
                  :fork (plist-get read :fork)
                  :provider (copy-tree provider)
                  ; UC-109: Resume a conversation, Extensions 2b and 2c
                  :status (if (or (not (emacs-as-harness--first-user messages))
                                  (emacs-as-harness--answer-p last))
                              'waiting
                            'failed))))
            (push (cons session-id conversation) emacs-as-harness--conversations)
            (emacs-as-harness--tell conversation (or event 'resumed))
            session-id)))))))

; UI-158: The command that resumes a Conversation
; UC-109: Resume a conversation, Main success scenario step 1, and Extensions 1a to 1e
; UI-181: The words that ask which Conversation to resume, case 1
; UI-60: The words that ask which model provider to use
; BR-83: The default provider answers unless the user chooses another, Rule and Example 5
(defun emacs-as-harness-resume-conversation (&optional ask)
  "Resume a Conversation of an earlier Emacs, of any Project or about any Buffer.
Those of the Project the user is in are offered first, or, where the user is in
none, those about the Buffer the user is in.
With ASK, ask which model provider to use."
  (interactive "P")
  (let* ((fault (emacs-as-harness--unready "resuming"))
         (offered (and (not fault) (emacs-as-harness--offered))))
    (cond
     (fault (message "%s" fault))
     ((not offered) (message "No Conversation to resume."))
     (t (when-let* ((transcript (emacs-as-harness--ask-resume offered))
                    (provider (if (or ask (not emacs-as-harness-model))
                                  (emacs-as-harness--ask-provider)
                                (emacs-as-harness--default-provider))))
          ; BR-83: The default provider answers unless the user chooses another, Rule
          (emacs-as-harness--resume transcript provider nil
                                    (not (or ask (not emacs-as-harness-model)))))))))

; UI-50: The words that ask which Conversation to stop
(defun emacs-as-harness--ask-which (conversations)
  "The one of CONVERSATIONS the user chooses, or nil"
  (let* ((enable-recursive-minibuffers t)
         (names (mapcar (lambda (entry)
                          (cons (format "%s (%s)"
                                        (emacs-as-harness--first-message (cdr entry))
                                        (car entry))
                                entry))
                        conversations)))
    (cdr (assoc (completing-read
                 "Stop which Conversation? "
                 (emacs-as-harness--in-order names)
                 nil t)
                names))))

; UI-177: The command that stops a Conversation
; UC-110: Get the model's answer in a Conversation, Extension 1b
; UI-176: The reply once a Conversation is stopped, cases 1 to 3
; IO-153: What an Extension can do with a Conversation, Format, stop, Each field: view and at, and the paragraph after the fields
; ADR-5: Send provider requests asynchronously, Consequences
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
; DD-25: Conversation status, running and asking
(defun emacs-as-harness-stop-conversation (&optional session-id)
  "Stop a running Conversation.
In a view of a Conversation, or on its line in a Buffer that says which one
point is on, stop that one.  On no Conversation's line there, stop none.
Elsewhere stop the one running, or ask which.
With SESSION-ID, stop the Conversation it names, and return t; where that one
is not running or asking, or not open, return nil, change and say nothing."
  (interactive)
  (let* ((running-p (lambda (entry)
                      (memq (emacs-as-harness--conversation-status (cdr entry))
                            '(running asking))))
         (running (seq-filter running-p emacs-as-harness--conversations))
         (here (unless session-id
                 (or emacs-as-harness-view-session-id
                     (and emacs-as-harness-session-id-at-point-function
                          ; UI-176: The reply once a Conversation is stopped, case 3
                          (or (funcall emacs-as-harness-session-id-at-point-function)
                              'none)))))
         (named (or session-id here))
         (chosen (cond (named
                        (assoc named emacs-as-harness--conversations))
                       ((cdr running) (emacs-as-harness--ask-which running))
                       (t (car running)))))
    (cond ((eq here 'none)
           ; UI-176: The reply once a Conversation is stopped, case 3
           (emacs-as-harness--say "There is no Conversation here."))
          ((and chosen (funcall running-p chosen))
           (emacs-as-harness--stop (cdr chosen))
           t)
          (session-id nil)
          (here (emacs-as-harness--say "This Conversation is not running."))
          ((not (seq-some running-p emacs-as-harness--conversations))
           (emacs-as-harness--say "No Conversation is running.")))))

(provide 'emacs-as-harness)
;;; emacs-as-harness.el ends here
