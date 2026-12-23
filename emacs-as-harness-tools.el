;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'grep)
(require 'project)
; ADR-16: Build the harness's own features as Extensions, Decision
(declare-function emacs-as-harness-define-tool "emacs-as-harness")
(defvar emacs-as-harness-event-functions)

; BR-46: read_file reads Project files and refuses undeclared operations, Rule and Example 3
; IO-50: Arguments and results of the inspection Tools, Each field: target, and the paragraph on files
(defun emacs-as-harness--project-file (root target)
  "Path of TARGET in ROOT, every link followed"
  (let ((file (file-truename (expand-file-name target root))))
    (unless (and (not (file-name-absolute-p target))
                 (string-prefix-p (file-name-as-directory (file-truename root))
                                  (file-name-as-directory file)))
      (error "%s is outside the Project" target))
    file))

; IO-50: Arguments and results of the inspection Tools, Each field: length
(defconst emacs-as-harness--content-length 100000
  "Characters a content holds at most")

; IO-50: Arguments and results of the inspection Tools, Each field: length
(defun emacs-as-harness--cut-content (content)
  "CONTENT of whole lines, cut to its length"
  (let ((most emacs-as-harness--content-length))
    (if (<= (length content) most)
        content
      (concat (substring content 0 (or (cl-position ?\n content :end (1+ most) :from-end t)
                                       most))
              "\n(cut here: there is more; ask for less)"))))

; IO-50: Arguments and results of the inspection Tools, Each field: lines
(defun emacs-as-harness--line-range (lines)
  "First and last of LINES"
  (if (null lines)
      (list 0 most-positive-fixnum)
    (let ((range (and (string-match "\\`\\([0-9]+\\)-\\([0-9]+\\)\\'" lines)
                      (list (string-to-number (match-string 1 lines))
                            (string-to-number (match-string 2 lines))))))
      (unless (and range (<= 1 (car range) (cadr range)))
        (error "lines are written first-last, counted from 1, as in 10-20: %s" lines))
      range)))

; IO-50: Arguments and results of the inspection Tools, Each field: content
; IO-44: Tool interaction messages, Format
(defun emacs-as-harness--decode (bytes)
  "BYTES as text, read as Emacs reads a file"
  (with-coding-priority '(utf-8-with-signature utf-8)
    (decode-coding-string bytes 'undecided)))

; IO-50: Arguments and results of the inspection Tools, the paragraph on the writer
(defun emacs-as-harness--read-piece (file position)
  "Bytes of FILE read at POSITION, or nil where they are not text"
  (erase-buffer)
  (let ((count (cadr (insert-file-contents-literally
                      file nil position (+ position 1000000)))))
    (goto-char (point-min))
    (unless (search-forward "\0" nil t)
      count)))

; IO-50: Arguments and results of the inspection Tools, Each field: lines and length, and the paragraph on the writer
(defun emacs-as-harness--file-lines (file target first last)
  "Text of the lines from FIRST to LAST of FILE, which the model calls TARGET"
  (let ((most emacs-as-harness--content-length)
        (position 0) (line 1) (whole t) (bytes 0) (count 0) (kept nil))
    (with-temp-buffer
      (set-buffer-multibyte nil)
      (while (< 0 (or (emacs-as-harness--read-piece file position)
                      (error "%s is not text" target)))
        (cl-flet ((start (number)
                    (goto-char (point-min))
                    (when (< line number)
                      (forward-line (- number line)))
                    (point)))
          (let ((from (start first))
                (to (start (1+ last))))
            (setq bytes (+ bytes (- to from))
                  count (+ count (- to from) (- (how-many "[\x80-\xbf]" from to))))
            (when (<= bytes (* 4 most))
              (push (buffer-substring from to) kept))))
        (setq position (+ position (buffer-size))
              line (+ line (1- (line-number-at-pos (point-max))))
              whole (eq (char-before (point-max)) ?\n))))
    (let ((lines (if whole (1- line) line))
          (text (and (<= bytes (* 4 most))
                     (emacs-as-harness--decode (apply #'concat (nreverse kept))))))
      (when (< lines first)
        (error "%s has %d lines" target lines))
      (when (< most (if text (length text) count))
        (error "%s is too long: the lines asked for hold %d characters, and it has %d lines; ask for fewer lines"
               target (if text (length text) count) lines))
      text)))

; IO-50: Arguments and results of the inspection Tools, the paragraph on files
; BR-46: read_file reads Project files and refuses undeclared operations, Rule and Example 3
; Git snapshots of a working tree, The files project.el lists
(defun emacs-as-harness--listed (root paths)
  "PATHS that name a regular file of ROOT through no link, sorted"
  (let ((file-name-handler-alist nil))
    (let ((directory (file-name-as-directory (file-truename root)))
          (followed (make-hash-table :test #'equal)))
      (sort (seq-filter (lambda (path)
                          (let* ((file (concat directory path))
                                 (parent (file-name-directory file)))
                            (and (equal parent (with-memoization (gethash parent followed)
                                                 (file-truename parent)))
                                 (not (file-symlink-p file))
                                 (file-regular-p file))))
                        (delete-dups paths))
            #'string<))))

; IO-50: Arguments and results of the inspection Tools, the paragraph on files
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
(defun emacs-as-harness--given (function)
  "What FUNCTION returns, or its error"
  (condition-case failure
      (let ((inhibit-quit nil))
        (save-match-data
          (list 'result (funcall function))))
    ((error quit) (list 'error (error-message-string failure)))))

; IO-50: Arguments and results of the inspection Tools, the paragraph on files
(defun emacs-as-harness--directory-files (root)
  "Every file of ROOT, what is in .git left out"
  (let* ((file-name-handler-alist nil)
         (directory (file-name-as-directory (file-truename root))))
    (emacs-as-harness--listed
     root
     (seq-remove (lambda (path)
                   (equal (file-name-nondirectory path) ".git"))
                 (mapcar (lambda (file) (substring file (length directory)))
                         (directory-files-recursively
                          directory "" nil
                          (lambda (subdirectory)
                            (not (equal (file-name-nondirectory subdirectory) ".git")))))))))

; UL-4: Project, definition
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; IO-50: Arguments and results of the inspection Tools, the paragraph on files
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; Git snapshots of a working tree, The files project.el lists
(defun emacs-as-harness--project-files (root)
  "Files of ROOT"
  (let ((file-name-handler-alist nil)
        (vc-ignore-dir-regexp "\\`\\'")
        (locate-dominating-stop-dir-regexp "\\`\\'"))
    (if (not (eq (let ((vc-handled-backends '(Git Hg Bzr SVN)))
                   (vc-responsible-backend root t))
                 'Git))
        (emacs-as-harness--directory-files root)
      (with-temp-buffer
        (let ((vc-handled-backends '(Git))
              (enable-dir-local-variables nil)
              (project-find-functions (list #'project-try-vc))
              (project-vc-extra-root-markers nil)
              (project-vc-ignores nil)
              (project-vc-include-untracked t)
              (project-vc-merge-submodules t)
              (project-files-relative-names t)
              (default-directory (file-name-as-directory (expand-file-name root)))
              (process-environment
               (append '("GIT_CONFIG_COUNT=1" "GIT_CONFIG_KEY_0=core.fsmonitor"
                         "GIT_CONFIG_VALUE_0=false")
                       process-environment)))
          (let ((project (project-current nil root)))
            (unless (eq (cadr project) 'Git)
              (error "project.el finds no Project in %s" root))
            (emacs-as-harness--listed
             root (project-files project (list root)))))))))

; IO-50: Arguments and results of the inspection Tools, Each field: content
(defun emacs-as-harness--lines (bytes)
  "Lines that BYTES of whole lines hold"
  (let ((lines (split-string (emacs-as-harness--decode bytes) "\n")))
    (if (equal (car (last lines)) "") (butlast lines) lines)))

; IO-48: Arguments and results of the inspection Tools, Each field: query and content, and the paragraph on files
; BR-46: read_file reads Project files and refuses undeclared operations, Rule and Example 3
(defun emacs-as-harness--file-search (root path query)
  "A function that searches a piece more of the file at PATH of ROOT"
  (let* ((file (concat (file-name-as-directory (file-truename root)) path))
         (mine (lambda ()
                 (equal file (ignore-errors
                               (emacs-as-harness--project-file root (concat "./" path))))))
         (position 0) (number 0) (rest nil) (found nil))
    (cl-labels ((match (bytes)
                  (let ((case-fold-search nil))
                    (dolist (line (emacs-as-harness--lines bytes))
                      (cl-incf number)
                      (when (string-match-p query line)
                        (push (format "%s:%d:%s" path number line) found)))))
                (piece ()
                  (with-temp-buffer
                    (set-buffer-multibyte nil)
                    (let ((count (emacs-as-harness--read-piece file position)))
                      (when (and count (< 0 count))
                        (setq position (+ position count))
                        (goto-char (point-max))
                        (if (not (search-backward "\n" nil t))
                            (push (buffer-string) rest)
                          (forward-char)
                          (match (apply #'concat
                                        (nreverse (cons (buffer-substring (point-min) (point))
                                                        rest))))
                          (setq rest (list (buffer-substring (point) (point-max))))))
                      count))))
      (lambda ()
        "Nil while there is more, then a list of the matches"
        (condition-case nil
            (if (not (and (funcall mine) (file-regular-p file)))
                (list nil)
              (pcase (piece)
                ('nil (list nil))
                (0 (if (not (funcall mine))
                       (list nil)
                     (match (apply #'concat (nreverse rest)))
                     (list (nreverse found))))))
          (file-error (list nil)))))))

; ADR-5: Send provider requests asynchronously, Consequences
; UC-52: Get the model's answer in a Conversation, Main success scenario step 1 and Extension 3a
; IO-50: Arguments and results of the inspection Tools, Each field: content and length
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
; HTTP clients for Emacs, What a chain of timers leaves the user
(defun emacs-as-harness--search (root paths query give)
  "Give the matches of QUERY in PATHS a slice at a time, and return the end"
  (let ((search nil) (lines nil) (length 0) (timer nil))
    (cl-labels
        ((slice ()
           (let ((file-name-handler-alist nil)
                 (end (+ (float-time) 0.05)))
             (while (and (or search paths)
                         (<= length (1+ emacs-as-harness--content-length))
                         (< (float-time) end))
               (unless search
                 (setq search (emacs-as-harness--file-search root (pop paths) query)))
               (when-let* ((matches (funcall search)))
                 (setq search nil)
                 (dolist (line (car matches))
                   (push line lines)
                   (cl-incf length (1+ (length line)))))))
           (unless (and (or search paths)
                        (<= length (1+ emacs-as-harness--content-length)))
             (emacs-as-harness--cut-content
              (mapconcat #'identity (nreverse lines) "\n"))))
         (turn ()
           (let ((given (emacs-as-harness--given #'slice)))
             (if (equal given '(result nil))
                 (setq timer (run-at-time 0 nil #'turn))
               (funcall give given)))))
      (turn)
      (lambda ()
        (when timer
          (cancel-timer timer))))))

; UC-52: Get the model's answer in a Conversation, Extension 1b
; IO-47: The events an Extension can follow, Each field: type and session-id
; BR-44: A Tool's operation ends once, and in time, Rule
; ADR-16: Build the harness's own features as Extensions, Decision
(defun emacs-as-harness--follow (session-id end)
  "Call END where SESSION-ID is stopped or has its result; return what stops this"
  (let* ((follow (make-symbol "emacs-as-harness--end-read-code"))
         (unfollow (lambda ()
                     (remove-hook 'emacs-as-harness-event-functions follow))))
    (fset follow (lambda (event)
                   (when (and (equal (plist-get event :session-id) session-id)
                              (memq (plist-get event :type) '(stopped tool-returned)))
                     (funcall unfollow)
                     (funcall end))))
    (add-hook 'emacs-as-harness-event-functions follow)
    unfollow))

; IO-50: Arguments and results of the inspection Tools, Each field: content
(defun emacs-as-harness--match (path line)
  "The file of grep's PATH and LINE, and the text they are written as"
  (let ((path (decode-coding-string (substring path 2)
                                    (or file-name-coding-system default-file-name-coding-system)))
        (text (substring (emacs-as-harness--decode (concat line "\n")) 0 -1)))
    (cons path (concat path ":" text))))

; IO-50: Arguments and results of the inspection Tools, the paragraph on files
; BR-46: read_file reads Project files and refuses undeclared operations, Rule and Example 3
(defun emacs-as-harness--still-listed (root matches)
  "Lines of MATCHES whose files are still ROOT's"
  (let ((kept (make-hash-table :test #'equal)))
    (dolist (path (emacs-as-harness--listed root (mapcar #'car matches)))
      (puthash path t kept))
    (seq-keep (lambda (match) (and (gethash (car match) kept) (cdr match)))
              matches)))

; IO-50: Arguments and results of the inspection Tools, Each field: content and length
(defun emacs-as-harness--grep-result (root matches)
  "The result that MATCHES of ROOT give"
  (list 'result (emacs-as-harness--cut-content
                 (mapconcat #'identity (emacs-as-harness--still-listed root matches) "\n"))))

; IO-50: Arguments and results of the inspection Tools, Each field: content, and the paragraph on the writer
; UC-52: Get the model's answer in a Conversation, Extension 3a
; Git snapshots of a working tree, Searching the listed files with grep
(defun emacs-as-harness--grep-failure (status errors)
  "The error that grep's STATUS and ERRORS give"
  (let ((words (string-trim (emacs-as-harness--decode errors))))
    (list 'error (if (string-empty-p words) (format "grep ended with status %d" status) words))))

; Git snapshots of a working tree, Searching the listed files with grep
; IO-50: Arguments and results of the inspection Tools, the paragraph on the writer
(defconst emacs-as-harness--grep-script
  (concat "\"$0\" -E -e \"$1\" /dev/null; test $? -lt 2 || exit 2; "
          "xargs -r -0 sh -c 'printf \"\\0\\n\" | \"$0\" -sLaF -f - --null -- \"$@\"' \"$0\" <\"$2\" | "
          "exec xargs -r -0 \"$0\" -snHIE --null -e \"$1\"")
  "What the shell runs: $0 is grep, $1 the query, $2 the file of names")

; Git snapshots of a working tree, Searching the listed files with grep
(defun emacs-as-harness--names (paths)
  "A file that names PATHS to xargs"
  (let ((file-name-handler-alist nil)
        (coding-system-for-write (or file-name-coding-system default-file-name-coding-system)))
    (make-temp-file "emacs-as-harness-names-" nil nil
                    (mapconcat (lambda (path) (concat "./" path "\0")) paths ""))))

; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; ADR-5: Send provider requests asynchronously, Consequences
; BR-44: A Tool's operation ends once, and in time, Rule
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; IO-50: Arguments and results of the inspection Tools, Each field: length
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
; Git snapshots of a working tree, Searching the listed files with grep
(defun emacs-as-harness--grep (root paths query give)
  "Give the lines of PATHS that hold QUERY, and return the end"
  (let ((default-directory (file-name-as-directory (expand-file-name root)))
        (most emacs-as-harness--content-length)
        (names (emacs-as-harness--names paths))
        (matches nil) (length 0) (rest "") (errors nil) (open 2) (process nil) (pipe nil))
    (cl-labels
        ((end ()
           (when names
             (delete-file names)
             (setq names nil)
             (when process (delete-process process))
             (when pipe (delete-process pipe))))
         (heard (function)
           (when names
             (pcase (emacs-as-harness--given function)
               ('(result nil))
               (`(result ,given) (end) (funcall give given))
               (failure (end) (funcall give failure)))))
         (full ()
           (< (1+ most) length))
         (add (path line)
           (push (emacs-as-harness--match path line) matches)
           (cl-incf length (1+ (length (cdar matches)))))
         (take (bytes)
           (let ((start 0) null newline)
             (setq rest (concat rest bytes))
             (while (and (not (full))
                         (setq null (string-search "\0" rest start))
                         (setq newline (string-search "\n" rest null)))
               (add (substring rest start null) (substring rest (1+ null) newline))
               (setq start (1+ newline)))
             (setq rest (substring rest start))
             ;; a line of more bytes than a content can hold is taken as it is
             (when (and (not (full)) (< (* 5 most) (length rest)))
               (setq null (string-search "\0" rest))
               (add (substring rest 0 null)
                    (replace-regexp-in-string "[\xc0-\xff][\x80-\xbf]*\\'" ""
                                              (substring rest (1+ null)))))
             (when (full)
               (emacs-as-harness--grep-result root (nreverse matches)))))
         (closed (&rest _)
           (when (zerop (cl-decf open))
             (heard (lambda ()
                      (let ((status (process-exit-status process)))
                        (if (memq status '(0 123))
                            (emacs-as-harness--grep-result root (nreverse matches))
                          (emacs-as-harness--grep-failure
                           status (apply #'concat (nreverse errors))))))))))
      (unwind-protect
          (progn
            (setq pipe (make-pipe-process
                        :name "grep-errors" :buffer nil :noquery t :coding 'binary
                        :filter (lambda (_ bytes) (push bytes errors))
                        :sentinel #'closed))
            (setq process
                  (make-process
                   :name "grep" :buffer nil :noquery t :connection-type 'pipe :coding 'binary
                   :command (list "sh" "-c" emacs-as-harness--grep-script grep-program query names)
                   :filter (lambda (_ bytes) (heard (lambda () (take bytes))))
                   :sentinel #'closed
                   :stderr pipe)))
        (unless process (end)))
      #'end)))

; BR-6: read_code searches code and refuses undeclared operations, Rule and Example 1
; IO-50: Arguments and results of the inspection Tools, Each field: query, folder and content
; UC-52: Get the model's answer in a Conversation, Extensions 1b and 3a
; BR-44: A Tool's operation ends once, and in time, Rule
; ADR-5: Send provider requests asynchronously, Consequences
(defun emacs-as-harness--read-code (context arguments give)
  "Give the lines of the Project's files that match"
  (let* ((root (plist-get context :root))
         (unfollow nil)
         (end (emacs-as-harness--grep
               root
               (emacs-as-harness--folder-files root (plist-get arguments :folder))
               (plist-get arguments :query)
               (lambda (given)
                 (funcall unfollow)
                 (funcall give given)))))
    (setq unfollow (emacs-as-harness--follow (plist-get context :session-id) end))))

; IO-50: Arguments and results of the inspection Tools, Each field: description and parameter descriptions
(emacs-as-harness-define-tool "read_code"
  :description "Search the code of the Project, or of one of its folders, for lines matching a regular expression"
  :parameters '(("query" :type string
                 :description "Extended regular expression, as grep -E reads it; letter case matters")
                ("folder" :type string
                 :description "Path of the folder from the Project's root; the whole Project where left out"
                 :optional t))
  :effect 'reads
  :function #'emacs-as-harness--read-code)

; BR-46: read_file reads Project files and refuses undeclared operations
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; IO-50: Arguments and results of the inspection Tools, read_file
(defun emacs-as-harness--read-file (context arguments give)
  "Give the text of a file of the Project"
  (let* ((file-name-handler-alist nil)
         (root (plist-get context :root))
         (target (plist-get arguments :target))
         (range (emacs-as-harness--line-range (plist-get arguments :lines)))
         (file (emacs-as-harness--project-file root target)))
    (cond ((not (file-exists-p file)) (error "%s does not exist" target))
          ((not (file-regular-p file)) (error "%s is not a file" target))
          ((not (file-readable-p file)) (error "%s cannot be read" target)))
    (let ((text (apply #'emacs-as-harness--file-lines file target range)))
      (unless (equal file (emacs-as-harness--project-file root target))
        (error "%s changed while it was read" target))
      (funcall give (list 'result text)))))

(emacs-as-harness-define-tool "read_file"
  :description "Read a file of the Project, or some of its lines"
  :parameters '(("target" :type string :description "Path of the file from the Project's root")
                ("lines" :type string
                 :description "Lines to read, as in 10-20; all of them where left out"
                 :optional t))
  :effect 'reads
  :function #'emacs-as-harness--read-file)
; IO-50: Arguments and results of the inspection Tools, Each field: folder, and the paragraphs on the writer and on files
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
(defun emacs-as-harness--folder-files (root folder)
  "Files of ROOT under FOLDER, or all where it is nil"
  (if (not folder)
      (emacs-as-harness--project-files root)
    (let* ((file-name-handler-alist nil)
           (directory (emacs-as-harness--project-file root folder)))
      (cond ((not (file-exists-p directory)) (error "%s does not exist" folder))
            ((not (file-directory-p directory)) (error "%s is not a folder" folder)))
      (let ((under (file-name-as-directory directory))
            (top (file-name-as-directory (file-truename root))))
        (seq-filter (lambda (path)
                      (string-prefix-p under (concat top path)))
                    (emacs-as-harness--project-files root))))))

; BR-52: list_files names the Project's files and refuses undeclared operations, Rule and Examples 1 and 3
; IO-50: Arguments and results of the inspection Tools, Each field: content and length
(defun emacs-as-harness--list-files (context arguments give)
  "Give the paths of the Project's files"
  (funcall give
           (list 'result
                 (emacs-as-harness--cut-content
                  (mapconcat #'identity
                             (emacs-as-harness--folder-files (plist-get context :root)
                                                             (plist-get arguments :folder))
                             "\n")))))

(emacs-as-harness-define-tool "list_files"
  :description "List the files of the Project, or of one of its folders"
  :parameters '(("folder" :type string
                 :description "Path of the folder from the Project's root; the whole Project where left out"
                 :optional t))
  :effect 'reads
  :function #'emacs-as-harness--list-files)
