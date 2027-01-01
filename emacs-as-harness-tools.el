;;; emacs-as-harness-tools.el --- The Tools of the harness -*- lexical-binding: t -*-

;; Copyright (C) 2026 Aldric Giacomoni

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

;;; Code:

(require 'auth-source)
(require 'cl-lib)
(require 'cus-edit)
(require 'epa-hook)
(require 'grep)
(require 'help-fns)
(require 'vc-git)
(require 'emacs-as-harness-diff)
(require 'emacs-as-harness-escape)
; ADR-16: Build the harness's own features as Extensions, Decision
(declare-function emacs-as-harness-define-tool "emacs-as-harness")
(declare-function emacs-as-harness--guarded "emacs-as-harness" (function))
(declare-function emacs-as-harness--session-root "emacs-as-harness" ())
(declare-function emacs-as-harness--unicode "emacs-as-harness" (text))
(declare-function emacs-as-harness--replace-file "emacs-as-harness" (path))
(declare-function emacs-as-harness--say "emacs-as-harness" (text))
(declare-function emacs-as-harness--git "emacs-as-harness" (root environment &rest arguments))
(declare-function emacs-as-harness--git-words "emacs-as-harness" (output errors))
(declare-function emacs-as-harness--head "emacs-as-harness" (directory))
(declare-function emacs-as-harness--worktree "emacs-as-harness" (session-id root))
(declare-function emacs-as-harness--worktree-kept-p "emacs-as-harness" (directory))
(declare-function emacs-as-harness--worktree-top "emacs-as-harness" (directory))
(declare-function emacs-as-harness--true-directory "emacs-as-harness" (name))
(declare-function emacs-as-harness--true-name "emacs-as-harness" (name))
(declare-function emacs-as-harness--plain-name "emacs-as-harness" (name))
(declare-function emacs-as-harness--file-identity "emacs-as-harness" (name))
(declare-function emacs-as-harness--in-worktrees "emacs-as-harness" (name &optional as-named))
(declare-function emacs-as-harness--program "emacs-as-harness" (name))
(declare-function emacs-as-harness--listed-buffer-p "emacs-as-harness" (buffer))
(declare-function emacs-as-harness--refuse-pipes "emacs-as-harness" (directory))
(defvar emacs-as-harness--kept-directory)
(defvar emacs-as-harness-worktree-root)
(defvar emacs-as-harness-event-functions)
; UC-36: Let a model run a project's commands, Extension 2b
(defvar emacs-as-harness--stopping-functions)
(defvar emacs-as-harness-command-seconds)
(defvar emacs-as-harness-provider-seconds)
(defvar emacs-as-harness-command-output)
(defvar emacs-as-harness-command-environment)
(defvar emacs-as-harness-command-readable)
(declare-function emacs-as-harness--run-git "emacs-as-harness" (root environment &rest arguments))
(declare-function emacs-as-harness--call-as-git "emacs-as-harness" (root environment function))

; BR-59: read_file reads Project files and refuses undeclared operations, Rule and Example 3
; IO-152: Arguments and results of the inspection Tools, Each field: target, and the paragraph on files
(defun emacs-as-harness--project-file (root target)
  "Path of TARGET in ROOT, every link followed"
  (let* (; BR-51: Nothing goes to another machine without the user's agreement, Rule
         (file-name-handler-alist nil)
         (root (emacs-as-harness--true-directory root))
         (file (file-truename (expand-file-name target root))))
    (unless (and (not (file-name-absolute-p target))
                 (string-prefix-p root
                                  (file-name-as-directory file)))
      (error "%s is outside the Project" target))
    file))

; IO-152: Arguments and results of the inspection Tools, Each field: length
(defconst emacs-as-harness--content-length 100000
  "Characters a content holds at most")

; IO-152: Arguments and results of the inspection Tools, Each field: length
(defun emacs-as-harness--cut-content (content)
  "CONTENT of whole lines, cut to its length"
  (let ((most emacs-as-harness--content-length))
    (if (<= (length content) most)
        content
      (concat (substring content 0 (or (cl-position ?\n content :end (1+ most) :from-end t)
                                       most))
              "\n(cut here: there is more; ask for less)"))))

; IO-152: Arguments and results of the inspection Tools, Each field: lines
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

; IO-152: Arguments and results of the inspection Tools, Each field: content
; IO-106: Tool interaction messages, Format
(defun emacs-as-harness--decode (bytes)
  "BYTES as text, read as Emacs reads a file"
  (with-coding-priority '(utf-8-with-signature utf-8)
    (decode-coding-string bytes 'undecided)))

; IO-152: Arguments and results of the inspection Tools, the paragraph on the writer
(defun emacs-as-harness--read-piece (file position)
  "Bytes of FILE read at POSITION, or nil where they are not text"
  (erase-buffer)
  (let ((count (cadr (insert-file-contents-literally
                      file nil position (+ position 1000000)))))
    (goto-char (point-min))
    (unless (search-forward "\0" nil t)
      count)))

; IO-152: Arguments and results of the inspection Tools, Each field: lines and length
(defun emacs-as-harness--check-lines (target first lines count)
  "Signal what keeps the lines of TARGET from being given"
  (when (< lines first)
    (error "%s has %d lines" target lines))
  (when (< emacs-as-harness--content-length count)
    (error "%s is too long: the lines asked for hold %d characters, and it has %d lines; ask for fewer lines"
           target count lines)))

; IO-152: Arguments and results of the inspection Tools, Each field: lines and length, and the paragraph on the writer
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
      (emacs-as-harness--check-lines target first lines (if text (length text) count))
      text)))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
; BR-59: read_file reads Project files and refuses undeclared operations, Rule and Example 3
; Git snapshots of a working tree, What Git takes for a repository and its working tree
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

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
(defun emacs-as-harness--given (function)
  "What FUNCTION returns, or its error"
  (condition-case failure
      (let ((inhibit-quit nil))
        (save-match-data
          (list 'result (funcall function))))
    ((error quit) (list 'error (error-message-string failure)))))

; ADR-10: Let the harness, not a model's command, write to Git, Decision
; UC-90: Change a project in a Worktree, Minimal guarantee
; BR-18: Saving a Snapshot changes nothing the user has, Rule
; UC-116: Merge a Worktree's changes into the project, Stakeholders and interests, i1
; Git snapshots of a working tree, What keeps a call of Git from running a hook or writing what the user has
; Git snapshots of a working tree, What a fast-forward keeps of the user's
(defconst emacs-as-harness--git-settings
  '(("core.fsmonitor" . "false") ("core.hooksPath" . "/dev/null")
    ("hook.post-checkout.enabled" . "false") ("hook.reference-transaction.enabled" . "false")
    ("hook.post-index-change.enabled" . "false") ("worktree.useRelativePaths" . "false")
    ("core.ignoreStat" . "false") ("hook.post-merge.enabled" . "false")
    ("submodule.recurse" . "false") ("maintenance.auto" . "false")
    ("hook.pre-commit.enabled" . "false") ("hook.prepare-commit-msg.enabled" . "false")
    ("hook.commit-msg.enabled" . "false") ("hook.post-commit.enabled" . "false"))
  "The settings every call of Git is given")

; ADR-10: Let the harness, not a model's command, write to Git, Decision
(defun emacs-as-harness--setting-variables (pairs)
  "The variables that give Git the settings PAIRS, as (VARIABLE . VALUE)"
  (cons (cons "GIT_CONFIG_COUNT" (number-to-string (length pairs)))
        (cl-loop for (name . value) in pairs
                 for n from 0
                 collect (cons (format "GIT_CONFIG_KEY_%d" n) name)
                 collect (cons (format "GIT_CONFIG_VALUE_%d" n) value))))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
; Git snapshots of a working tree, Which calls of Git run a repository's own programs
(defun emacs-as-harness--emptied-filters (directory)
  "The settings that keep Git from running a filter in DIRECTORY, a Worktree's"
  (when (and (not emacs-as-harness--filters-as-set)
             (file-directory-p directory)
             (emacs-as-harness--worktree-kept-p directory))
    (cl-loop for filter in (delete-dups
                            (mapcar (lambda (name)
                                      (replace-regexp-in-string "\\.[^.]*\\'" "" name t t))
                                    (split-string
                                     (cadr (emacs-as-harness--run-git
                                            directory nil "config" "-z" "--name-only"
                                            "--get-regexp" "^filter\\."))
                                     "\0" t)))
             append (cl-loop for (kind . value) in '(("clean" . "") ("smudge" . "")
                                                     ("process" . "") ("required" . "false"))
                             collect (cons (concat filter "." kind) value)))))

; BR-77: No command runs unconfined without the user's approval, Rule
(defvar emacs-as-harness--repository-given nil
  "Non-nil where the harness has set which repository Git works on")

; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Git snapshots of a working tree, What Git takes for a repository and its working tree
(defun emacs-as-harness--call-with-git (root function)
  "Call FUNCTION with Git set to work on ROOT"
  (let* ((file-name-handler-alist nil)
         ; BR-77: No command runs unconfined without the user's approval, Rule
         (emacs-as-harness--repository-given t)
         (vc-git-program (emacs-as-harness--program vc-git-program))
         (emptied (emacs-as-harness--emptied-filters (expand-file-name root))))
    (with-temp-buffer
      (let ((default-directory (file-name-as-directory (expand-file-name root)))
            (process-environment
             (append (list "GIT_OPTIONAL_LOCKS=0" "GIT_CONFIG_PARAMETERS")
                     (mapcar (lambda (variable)
                               (concat (car variable) "=" (cdr variable)))
                             (emacs-as-harness--setting-variables
                              (append emacs-as-harness--git-settings emptied)))
                     process-environment)))
        (funcall function)))))

; BR-77: No command runs unconfined without the user's approval, Rule
; Confined commands and a separate Emacs, A link that is led elsewhere between the look and the start
(defun emacs-as-harness--vc-place (directory)
  "Where DIRECTORY is, for a program of version control: (TOP . PLACE).
TOP is the Worktree it is in, and PLACE its name with no link of a command's in
it.  TOP is nil where a link of a Worktree leads out to PLACE.  Nil where
DIRECTORY is in no Worktree by its name either."
  (let* ((directory (or (file-remote-p directory 'localname) directory))
         (true (ignore-errors (emacs-as-harness--true-directory directory))))
    (pcase (emacs-as-harness--in-worktrees (or true directory) 'as-named)
      (`(,kept ,session-id ,name . ,below)
       (let ((top (concat kept session-id "/" name "/")))
         (cons top (apply #'concat top (mapcar #'file-name-as-directory below)))))
      (_ (and true
              (emacs-as-harness--in-worktrees directory 'as-named)
              (cons nil (emacs-as-harness--plain-name true)))))))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 9
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Confined commands and a separate Emacs, A link that is led elsewhere between the look and the start
(defun emacs-as-harness--vc-git-state (state file)
  "Call STATE, `vc-git-state', on FILE, with no filter run in a Worktree"
  (pcase (emacs-as-harness--vc-place (file-name-directory (expand-file-name file)))
    ('nil (funcall state file))
    (`(,top . ,place)
     (let ((file (concat place (file-name-nondirectory file))))
       (if top
           (emacs-as-harness--call-with-git
            top (lambda ()
                  ; BR-77: No command runs unconfined without the user's approval, Rule
                  (setq emacs-as-harness--repository-given nil)
                  (funcall state file)))
         (let ((default-directory place))
           (funcall state file)))))))

; BR-77: No command runs unconfined without the user's approval, Rule
; Confined commands and a separate Emacs, What Emacs's version control runs on a file of a Worktree
(defun emacs-as-harness--vc-start (command)
  "Where Git's COMMAND is started now by vc, as `emacs-as-harness--vc-place' has it"
  (and (not emacs-as-harness--repository-given)
       (not (member command '("clone" "init")))
       (emacs-as-harness--vc-place default-directory)))

; BR-77: No command runs unconfined without the user's approval, Rule
; Confined commands and a separate Emacs, What Emacs's version control runs on a file of a Worktree
; Confined commands and a separate Emacs, What an environment bound for one Buffer does in another
(defun emacs-as-harness--vc-arguments (top)
  "The arguments with which Git takes the repository of TOP, a Worktree"
  (list (concat "--git-dir=" top ".git") (concat "--work-tree=" top)
        "-c" "core.fsmonitor=false" "-c" "diff.submodule=short"))

; BR-77: No command runs unconfined without the user's approval, Rule
; Confined commands and a separate Emacs, What Emacs's version control runs on a file of a Worktree
(defun emacs-as-harness--past-submodules (command arguments)
  "ARGUMENTS for Git's COMMAND, with which it starts nothing in a submodule"
  (if (and (member command '("diff" "diff-index" "difftool" "status"))
           (not (member "--cached" arguments)))
      (cons "--ignore-submodules=all" arguments)
    arguments))

; BR-77: No command runs unconfined without the user's approval, Rule
(defun emacs-as-harness--whole-path ()
  "PATH with its whole names alone, in which no program of a Worktree is found"
  (concat "PATH=" (string-join (seq-filter #'file-name-absolute-p
                                           (split-string (or (getenv "PATH") "") path-separator))
                               path-separator)))

; BR-77: No command runs unconfined without the user's approval, Rule
; Confined commands and a separate Emacs, What Emacs's version control runs on a file of a Worktree
(defun emacs-as-harness--vc-environment (top)
  "The environment in which Git takes the repository of TOP, a Worktree.
Where TOP is nil it takes the one it finds, and starts nothing that names."
  (append (and top (list (concat "GIT_DIR=" top ".git") (concat "GIT_WORK_TREE=" top)))
          (list (concat "GIT_CONFIG_PARAMETERS="
                        (when-let* ((given (getenv "GIT_CONFIG_PARAMETERS")))
                          (concat given " "))
                        "'core.fsmonitor=false' 'diff.submodule=short'"))
          process-environment))

; BR-77: No command runs unconfined without the user's approval, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Confined commands and a separate Emacs, What Emacs's version control runs on a file of a Worktree
(defun emacs-as-harness--vc-git-call (call infile buffer command &rest arguments)
  "Call CALL, `vc-git--call', in a Worktree on that Worktree's own repository"
  (pcase (emacs-as-harness--vc-start command)
    ('nil (apply call infile buffer command arguments))
    (`(nil . ,place)
     (let ((default-directory place))
       (apply call infile buffer command arguments)))
    (`(,top . ,_)
     (let ((vc-git-program (emacs-as-harness--program vc-git-program)))
       (apply call infile buffer
              (append (emacs-as-harness--vc-arguments top) (list command)
                      (emacs-as-harness--past-submodules command arguments)))))))

; BR-77: No command runs unconfined without the user's approval, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Confined commands and a separate Emacs, What Emacs's version control runs on a file of a Worktree
(defun emacs-as-harness--vc-do-command (call buffer okstatus program files &rest flags)
  "Call CALL, `vc-do-command', for Git in a Worktree on its own repository"
  (if-let* (((equal program vc-git-program))
            (given (flatten-tree flags))
            (command (seq-find (lambda (flag) (not (string-prefix-p "-" flag))) given))
            (start (emacs-as-harness--vc-start command)))
      (if-let* ((top (car start)))
          (let ((before (seq-take-while (lambda (flag) (not (equal flag command))) given)))
            (apply call buffer okstatus (emacs-as-harness--program program) files
                   (append (emacs-as-harness--vc-arguments top) before (list command)
                           (emacs-as-harness--past-submodules
                            command (nthcdr (1+ (length before)) given)))))
        (let ((files (mapcar (lambda (file) (file-relative-name (expand-file-name file)))
                             (ensure-list files)))
              (named default-directory)
              (output (if (consp buffer) (car buffer) buffer)))
          (unwind-protect
              (let ((default-directory (cdr start)))
                (apply call buffer okstatus program files flags))
            (when-let* (((not (memq output '(t nil))))
                        (shown (get-buffer output))
                        ((buffer-live-p shown)))
              (with-current-buffer shown
                (setq default-directory named))))))
    (apply call buffer okstatus program files flags)))

; BR-77: No command runs unconfined without the user's approval, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Confined commands and a separate Emacs, What Emacs's version control runs on a file of a Worktree
(defun emacs-as-harness--compilation-start (call command &optional mode &rest arguments)
  "Call CALL, `compilation-start', for a search in a Worktree on its own repository"
  (let* ((start (and (eq mode 'grep-mode)
                     (emacs-as-harness--vc-place default-directory)))
         (top (car start))
         (default-directory (if (and start (not top)) (cdr start) default-directory))
         (own (let ((case-fold-search nil))
                (not (string-match-p "\\`[( \t]*\\(?:cd\\_>\\|git\\(?:[ \t]+-[^ \t]+\\)*[ \t]+-C\\)"
                                     command))))
         (process-environment
          (if top
              (append (list (emacs-as-harness--whole-path)
                            ; Confined commands and a separate Emacs, What Emacs's version control runs on a file of a Worktree
                            "GIT_PAGER=cat" "GIT_NO_LAZY_FETCH=1")
                      (emacs-as-harness--vc-environment (and own top)))
            process-environment)))
    (apply call command mode arguments)))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
; Confined commands and a separate Emacs, What Emacs's version control runs on a file of a Worktree
(defun emacs-as-harness--vc-git-resolve-when-done (call)
  "Call CALL, `vc-git-resolve-when-done', but for a file of a Worktree"
  (unless (emacs-as-harness--worktree-top (file-name-directory buffer-file-name))
    (funcall call)))

; BR-77: No command runs unconfined without the user's approval, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Confined commands and a separate Emacs, What Emacs's version control runs on a file of a Worktree
(defun emacs-as-harness--vc-call-backend (call backend name &rest arguments)
  "Call CALL, `vc-call-backend', but for a file of a Worktree with Git alone"
  (unless (and (not (eq backend 'Git))
               (stringp (car arguments))
               (or (emacs-as-harness--in-worktrees (car arguments))
                   (emacs-as-harness--in-worktrees (car arguments) 'as-named)))
    (apply call backend name arguments)))

; BR-77: No command runs unconfined without the user's approval, Rule
; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 9
(defconst emacs-as-harness--vc-advice
  '((vc-git-state . emacs-as-harness--vc-git-state)
    (vc-git--call . emacs-as-harness--vc-git-call)
    (vc-do-command . emacs-as-harness--vc-do-command)
    (vc-call-backend . emacs-as-harness--vc-call-backend)
    (vc-git-resolve-when-done . emacs-as-harness--vc-git-resolve-when-done)
    (compilation-start . emacs-as-harness--compilation-start))
  "The functions of Emacs's version control, each with what is put around it")

(pcase-dolist (`(,function . ,around) emacs-as-harness--vc-advice)
  (advice-add function :around around))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
(defvar emacs-as-harness--repositories nil
  "What Git said of each folder, in a listing")

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Git snapshots of a working tree, What Git takes for a repository and its working tree
(defun emacs-as-harness--ask-git (directory)
  "Does Git take the .git of DIRECTORY for a repository"
  (let* ((git (expand-file-name ".git" directory))
         (passed (if (or (file-regular-p git)
                         (and (file-directory-p git) (not (file-accessible-directory-p git))))
                     0
                   128))
         ; Confined commands and a separate Emacs, Git fetches what a repository lacks as it lists its files
         (process-environment (cons "GIT_NO_LAZY_FETCH=1" process-environment)))
    (emacs-as-harness--call-with-git
     directory
     (lambda ()
       (eq 0 (vc-git-command t passed nil "rev-parse" "--resolve-git-dir" ".git"))))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
(defun emacs-as-harness--repository-p (directory)
  "Is DIRECTORY the top of a Git repository"
  (and (file-attributes (expand-file-name ".git" directory))
       (eq 'yes (with-memoization (gethash (directory-file-name (expand-file-name directory))
                                           emacs-as-harness--repositories)
                  (if (emacs-as-harness--ask-git directory) 'yes 'no)))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Git snapshots of a working tree, What Git takes for a repository and its working tree
(defun emacs-as-harness--git-files (directory repository)
  "Files of DIRECTORY that REPOSITORY does not ignore"
  (let ((process-environment
         ; UC-36: Let a model run a project's commands, Minimal guarantee
         ; BR-77: No command runs unconfined without the user's approval, Rule
         ; Confined commands and a separate Emacs, Git fetches what a repository lacks as it lists its files
         (cons "GIT_NO_LAZY_FETCH=1"
               (cons (concat "GIT_CEILING_DIRECTORIES="
                             (file-name-directory
                              (directory-file-name (file-truename repository))))
                     process-environment))))
    (emacs-as-harness--call-with-git
     directory
     (lambda ()
       (let ((process-environment
              (cons (concat "GIT_WORK_TREE=" (file-truename repository)) process-environment)))
         (split-string (with-output-to-string
                         ; IO-152: Arguments and results of the inspection Tools, Each field: content
                         ; Git snapshots of a working tree, The files project.el lists
                         (vc-git-command (list standard-output nil) 0 nil "ls-files"
                                         "-z" "-c" "-o" "--exclude-standard"))
                       "\0" t))))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
(defun emacs-as-harness--all-files (directory)
  "Files of DIRECTORY, each repository in it unopened"
  (mapcar (lambda (file) (substring file (length directory)))
          (directory-files-recursively
           directory "" t
           (lambda (subdirectory)
             (not (or (equal (file-name-nondirectory subdirectory) ".git")
                      (emacs-as-harness--repository-p subdirectory)))))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
(defun emacs-as-harness--repository-on (directory path known)
  "The first repository below DIRECTORY that PATH is or is in"
  (cl-loop for end = (string-search "/" path) then (string-search "/" path (1+ end))
           for name = (substring path 0 end)
           when (eq 'yes (with-memoization (gethash name known)
                           (let ((top (concat directory name)))
                             (if (and (emacs-as-harness--repository-p top)
                                      (equal top (file-truename top)))
                                 'yes
                               'no))))
           return name
           while end))

; IO-152: Arguments and results of the inspection Tools, the paragraph on files
(defun emacs-as-harness--files (directory repository)
  "Files of DIRECTORY, each as the Git repository around it has it"
  (let ((known (make-hash-table :test #'equal))
        (inner nil)
        (files nil))
    (dolist (path (if repository
                      (emacs-as-harness--git-files directory repository)
                    (emacs-as-harness--all-files directory)))
      (if-let* ((name (emacs-as-harness--repository-on directory path known)))
          (cl-pushnew name inner :test #'equal)
        (push path files)))
    (nconc files
           (cl-loop for name in inner
                    for top = (file-name-as-directory (concat directory name))
                    nconc (mapcar (lambda (file) (concat name "/" file))
                                  (emacs-as-harness--files top top))))))

; UL-22: Project, definition
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; IO-152: Arguments and results of the inspection Tools, the paragraph on files
; Git snapshots of a working tree, What Git takes for a repository and its working tree
(defun emacs-as-harness--project-files (root)
  "Files of ROOT"
  (let* ((file-name-handler-alist nil)
         (emacs-as-harness--repositories (make-hash-table :test #'equal))
         (vc-ignore-dir-regexp "\\`\\'")
         (locate-dominating-stop-dir-regexp "\\`\\'")
         (directory (file-name-as-directory (file-truename root)))
         (git (eq (let ((vc-handled-backends '(Git Hg Bzr SVN)))
                    (vc-responsible-backend directory t))
                  'Git)))
    ; UC-36: Let a model run a project's commands, Main success scenario step 2
    (emacs-as-harness--refuse-pipes directory)
    (emacs-as-harness--listed
     root (emacs-as-harness--files
           directory (or (locate-dominating-file directory #'emacs-as-harness--repository-p)
                         (and git directory))))))

; UC-110: Get the model's answer in a Conversation, Extensions 1b and 3d
; IO-133: The events an Extension can follow, Each field: type and session-id, and the paragraph on the writer
; BR-44: A Tool's operation ends once, and in time, Rule
; ADR-16: Build the harness's own features as Extensions, Decision
(defun emacs-as-harness--follow (session-id end)
  "Call END at SESSION-ID's stop, result, or failure; return the unfollow"
  (let* ((follow (make-symbol "emacs-as-harness--end-read-code"))
         (unfollow (lambda ()
                     (remove-hook 'emacs-as-harness-event-functions follow))))
    (fset follow (lambda (event)
                   (when (and (equal (plist-get event :session-id) session-id)
                              (memq (plist-get event :type) '(stopped tool-returned unwritten failed)))
                     (funcall unfollow)
                     (funcall end))))
    (add-hook 'emacs-as-harness-event-functions follow)
    unfollow))

; IO-152: Arguments and results of the inspection Tools, Each field: content and length, and the paragraph on files
; BR-59: read_file reads Project files and refuses undeclared operations, Rule and Example 3
(defun emacs-as-harness--grep-content (root bytes)
  "Content that grep's BYTES give of ROOT's files"
  (let ((start 0) (length 0) (matches nil) null end)
    (while (and (<= length (1+ emacs-as-harness--content-length))
                (setq null (string-search "\0" bytes start)))
      (setq end (or (string-search "\n" bytes null) (length bytes)))
      (let* ((path (decode-coding-string (substring bytes (+ start 2) null)
                                         (or file-name-coding-system
                                             default-file-name-coding-system)))
             (line (replace-regexp-in-string "\\`1:\xef\xbb\xbf" "1:"
                                             (substring bytes (1+ null) end)))
             (whole (if (< end (length bytes))
                        line
                      (replace-regexp-in-string "[\xc0-\xff][\x80-\xbf]*\\'" "" line)))
             (text (substring (emacs-as-harness--decode (concat whole "\n")) 0 -1)))
        (push (cons path (concat path ":" text)) matches)
        (cl-incf length (+ (length path) (length text) 2)))
      (setq start (min (1+ end) (length bytes))))
    (let ((kept (make-hash-table :test #'equal)))
      (dolist (path (emacs-as-harness--listed root (mapcar #'car matches)))
        (puthash path t kept))
      (emacs-as-harness--cut-content
       (mapconcat #'cdr (seq-filter (lambda (match) (gethash (car match) kept))
                                    (nreverse matches))
                  "\n")))))

; Git snapshots of a working tree, Searching the listed files with grep
; IO-152: Arguments and results of the inspection Tools, the paragraph on the writer
(defconst emacs-as-harness--grep-script
  (concat "\"$0\" -E -e \"$1\" /dev/null; test $? -lt 2 || exit 2; "
          "xargs -r -0 sh -c 'printf \"\\0\\n\" | \"$0\" -sLaF -f - --null -- \"$@\"' \"$0\" <\"$2\" | "
          "exec xargs -r -0 \"$0\" -snHIE --null -e \"$1\"")
  "What the shell runs: $0 is grep, $1 the query, $2 the file of names")

; Git snapshots of a working tree, Searching the listed files with grep
(defun emacs-as-harness--names (paths)
  "A file that names PATHS to xargs"
  (let ((file-name-handler-alist nil)
        (coding-system-for-write (or file-name-coding-system default-file-name-coding-system))
        (file (make-temp-file "emacs-as-harness-names-")))
    (write-region (mapconcat (lambda (path) (concat "./" path "\0")) paths "")
                  nil file nil 'silent)
    file))

; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; ADR-5: Send provider requests asynchronously, Consequences
; UC-110: Get the model's answer in a Conversation, Extension 3a
; BR-44: A Tool's operation ends once, and in time, Rule
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; IO-152: Arguments and results of the inspection Tools, Each field: content and length, and the paragraph on the writer
; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
; Git snapshots of a working tree, Searching the listed files with grep
(defun emacs-as-harness--grep (root paths query give)
  "Give the lines of PATHS that hold QUERY, and return the end"
  (let ((default-directory (file-name-as-directory (expand-file-name root)))
        ; BR-77: No command runs unconfined without the user's approval, Rule
        (process-environment
         (cons (emacs-as-harness--whole-path) process-environment))
        (names (emacs-as-harness--names paths))
        (output nil) (errors nil) (size 0) (open 2) (process nil) (pipe nil))
    (cl-labels
        ((full ()
           (< (* 5 emacs-as-harness--content-length) size))
         (given ()
           (let ((status (process-exit-status process)))
             (unless (or (full) (memq status '(0 123)))
               (let ((words (string-trim (emacs-as-harness--decode (apply #'concat (nreverse errors))))))
                 (error "%s" (if (string-empty-p words) (format "grep ended with status %d" status) words))))
             (emacs-as-harness--grep-content root (apply #'concat (nreverse output)))))
         (closed (&rest _)
           (when (zerop (cl-decf open))
             (delete-file names)
             (when give
               (funcall give (emacs-as-harness--given #'given))))))
      (unwind-protect
          (progn
            (setq pipe (make-pipe-process
                        :name "grep-errors" :buffer nil :noquery t :coding 'binary
                        :filter (lambda (_ bytes) (push bytes errors))
                        :sentinel #'closed))
            (setq process
                  (make-process
                   :name "grep" :buffer nil :noquery t :connection-type 'pipe :coding 'binary
                   :command (list (emacs-as-harness--program "sh") "-c" emacs-as-harness--grep-script
                                  grep-program query names)
                   :filter (lambda (process bytes)
                             (push bytes output)
                             (cl-incf size (length bytes))
                             (when (full)
                               (delete-process process)))
                   :sentinel #'closed
                   :stderr pipe)))
        (unless process
          (delete-file names)
          (when pipe (delete-process pipe))))
      (lambda ()
        (setq give nil)
        (delete-process process)
        (delete-process pipe)))))

; IO-152: Arguments and results of the inspection Tools, the paragraph on the writer
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; ADR-5: Send provider requests asynchronously, Consequences
; Describing the running Emacs from Emacs Lisp, Telling a file of passwords by its path
(defun emacs-as-harness--without-passwords (root paths)
  "PATHS of ROOT, the files of passwords and the encrypted ones left out"
  (let* ((file-name-handler-alist nil)
         (top (emacs-as-harness--true-directory root))
         (passwords (emacs-as-harness--password-files
                     (mapcar (lambda (path) (concat top path)) paths))))
    (seq-remove (lambda (path)
                  (emacs-as-harness--password-file-p (concat top path) passwords t))
                paths)))

; BR-6: read_code searches code and refuses undeclared operations, Rule and Example 1
; IO-152: Arguments and results of the inspection Tools, Each field: query, folder and content
; UC-110: Get the model's answer in a Conversation, Extensions 1b and 3a
; BR-44: A Tool's operation ends once, and in time, Rule
; ADR-5: Send provider requests asynchronously, Consequences
; IO-152: Arguments and results of the inspection Tools, the paragraph on the writer
(defun emacs-as-harness--read-code (context arguments give)
  "Give the lines of the Project's files that match"
  (when (string-search "\0" (plist-get arguments :query))
    (error "the query is no extended regular expression: it holds a null character"))
  (let* ((root (plist-get context :root))
         (unfollow nil)
         (end (emacs-as-harness--grep
               root
               (emacs-as-harness--without-passwords
                root (emacs-as-harness--folder-files root (plist-get arguments :folder)))
               (plist-get arguments :query)
               (lambda (given)
                 (funcall unfollow)
                 (funcall give given)))))
    (setq unfollow (emacs-as-harness--follow (plist-get context :session-id) end))))

; IO-152: Arguments and results of the inspection Tools, Each field: description and parameter descriptions
(emacs-as-harness-define-tool "read_code"
  :description "Search the code of the Project, or of one of its folders, for lines matching a regular expression"
  :parameters '(("query" :type string
                 :description "Extended regular expression, as grep -E reads it; letter case matters")
                ("folder" :type string
                 :description "Path of the folder from the Project's root; the whole Project where left out"
                 :optional t))
  :effect 'reads
  :function #'emacs-as-harness--read-code)

; BR-59: read_file reads Project files and refuses undeclared operations, Rule and Example 4
; BR-86: read_library reads the source of Emacs's libraries and refuses undeclared operations, Rule and Example 4
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; IO-152: Arguments and results of the inspection Tools, Each field: content
(defun emacs-as-harness--check-readable (target file path)
  "Signal what keeps FILE from being read.
The model calls it TARGET, and PATH is its name with links not followed."
  (cond ((not (file-exists-p file)) (error "%s does not exist" target))
        ((not (file-regular-p file)) (error "%s is not a file" target))
        ((not (file-readable-p file)) (error "%s cannot be read" target))
        ((emacs-as-harness--password-file-p path (emacs-as-harness--password-files (list file)))
         (error "%s may hold passwords, and is not read" target))))

; BR-59: read_file reads Project files and refuses undeclared operations, Rule and Examples 1, 3, and 4
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; IO-152: Arguments and results of the inspection Tools, Each field: target, and the paragraph on files
(defun emacs-as-harness--read-project-file (root target read)
  "What READ gives of the file TARGET of ROOT, where the file may be read"
  (let* ((file-name-handler-alist nil)
         (file (emacs-as-harness--project-file root target)))
    (emacs-as-harness--check-readable target file (expand-file-name target root))
    (prog1 (funcall read file)
      (unless (equal file (emacs-as-harness--project-file root target))
        (error "%s changed while it was read" target)))))

; BR-59: read_file reads Project files and refuses undeclared operations, Rule and Examples 1, 3, and 4
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; IO-152: Arguments and results of the inspection Tools, read_file, and Each field: content
(defun emacs-as-harness--read-file (context arguments give)
  "Give the text of a file of the Project"
  (let ((target (plist-get arguments :target))
        (range (emacs-as-harness--line-range (plist-get arguments :lines))))
    (funcall give (list 'result
                        (emacs-as-harness--read-project-file
                         (plist-get context :root) target
                         (lambda (file)
                           (apply #'emacs-as-harness--file-lines file target range)))))))

(emacs-as-harness-define-tool "read_file"
  :description "Read a file of the Project, or some of its lines"
  :parameters '(("target" :type string :description "Path of the file from the Project's root")
                ("lines" :type string
                 :description "Lines to read, as in 10-20; all of them where left out"
                 :optional t))
  :effect 'reads
  :function #'emacs-as-harness--read-file)
; IO-152: Arguments and results of the inspection Tools, Each field: folder, and the paragraphs on the writer and on files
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
; IO-152: Arguments and results of the inspection Tools, Each field: content and length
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

; BR-76: Files are edited only in the Conversation's own Worktree, Rule
(defun emacs-as-harness--git-s-own-p (path)
  "Whether PATH has in it a name a repository is known by"
  (seq-some (lambda (name) (member-ignore-case name '(".git" ".hg")))
            (split-string path "/")))

; BR-76: Files are edited only in the Conversation's own Worktree, Rule
(defun emacs-as-harness--repository-marks-p (held &optional exactly)
  "Whether a folder that holds the names HELD is a repository.
Their case is passed over, but not where EXACTLY."
  (seq-some (lambda (marks)
              (seq-every-p (lambda (part)
                             (if exactly
                                 (member part held)
                               (member-ignore-case part held)))
                           marks))
            '(("HEAD" "objects" "refs") ("HEAD" "commondir"))))

; BR-76: Files are edited only in the Conversation's own Worktree, Rule and Examples 6 and 8
(defun emacs-as-harness--repository-made-p (root below)
  "Whether a folder below ROOT would hold a repository once BELOW is written"
  (cl-loop with folder = (file-name-as-directory (file-truename root))
           for (name next) on (split-string below "/")
           while next
           do (setq folder (concat folder name "/"))
           thereis (emacs-as-harness--repository-marks-p
                    (cons next (and (file-directory-p folder)
                                    (directory-files folder))))))

; BR-76: Files are edited only in the Conversation's own Worktree, Rule and Examples 1, 2, 4, 6, 7, and 8
; UC-90: Change a project in a Worktree, Extension 3a
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule
; IO-100: Arguments and results of the editing Tools, Each field: target and error
; UC-116: Merge a Worktree's changes into the project, Success guarantee
; IO-106: Tool interaction messages, Each field: message
(defun emacs-as-harness--edited-file (root target)
  "Path of the file TARGET of the Worktree at ROOT, which a Tool may change"
  (let* ((file (emacs-as-harness--project-file root target))
         (below (file-relative-name file (file-truename root))))
    (when (or (emacs-as-harness--git-s-own-p target)
              (emacs-as-harness--git-s-own-p below)
              (emacs-as-harness--repository-made-p root below))
      (error "%s is Git's own, and is not changed" target))
    (when (seq-some (lambda (entry)
                      (and (string-prefix-p "160000 " entry)
                           (string-prefix-p
                            (concat (substring entry (1+ (string-search "\t" entry))) "/")
                            below)))
                    (split-string (emacs-as-harness--git root nil "ls-files" "-s" "-z") "\0" t))
      (error "%s is in another repository, and is not changed" target))
    (when (emacs-as-harness--password-file-p (expand-file-name target root)
                                             (emacs-as-harness--password-files (list file)))
      (error "%s may hold passwords, and is not changed" target))
    (when (or (directory-name-p target)
              (and (file-exists-p file) (not (file-regular-p file))))
      (error "%s is not a file" target))
    file))

; BR-20: edit_file replaces text in a Worktree file, Example 1
; BR-21: write_file writes a whole Worktree file, Rule
; IO-152: Arguments and results of the inspection Tools, Each field: content
; Git snapshots of a working tree, Writing a changed file back as it was encoded
; Git snapshots of a working tree, Encoding a decoded file again
(defun emacs-as-harness--read-to-edit (file target)
  "Text of FILE, which the model calls TARGET, and the coding system to write it in"
  (let ((bytes (with-temp-buffer
                 (set-buffer-multibyte nil)
                 (insert-file-contents-literally file)
                 (buffer-string))))
    (when (string-search "\0" bytes)
      (error "%s is not text" target))
    (setq last-coding-system-used 'undecided)
    (let* ((text (emacs-as-harness--decode bytes))
           (coding (if (eq (coding-system-base last-coding-system-used) 'undecided)
                       (coding-system-change-text-conversion last-coding-system-used 'utf-8)
                     last-coding-system-used)))
      (unless (equal (encode-coding-string text coding) bytes)
        (error "%s cannot be written back as it was" target))
      (list text coding))))

; BR-20: edit_file replaces text in a Worktree file, Example 1
; Git snapshots of a working tree, Encoding a decoded file again
(defun emacs-as-harness--check-encodable (text coding target)
  "Signal that CODING, of the file TARGET, lacks a character of TEXT"
  (let ((at (if (eq (coding-system-base coding) 'raw-text)
                (seq-position text nil (lambda (char _) (< 127 char #x3fff80)))
              (unencodable-char-position 0 (length text) coding nil text))))
    (when at
      (error "%s is in %s, which has no %c"
             target (coding-system-base coding) (aref text at)))))

; BR-20: edit_file replaces text in a Worktree file, Example 1
(defun emacs-as-harness--line-ends (given text)
  "GIVEN with plain line ends, where TEXT has no carriage return"
  (if (string-search "\r" text)
      given
    (string-replace "\r\n" "\n" given)))

; BR-76: Files are edited only in the Conversation's own Worktree, Rule and Example 2
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; Git snapshots of a working tree, Writing to a file without running or asking anything
(defun emacs-as-harness--write-bytes (file bytes new)
  "Put BYTES into FILE, which is new where NEW, keeping its modes"
  (let ((create-lockfiles nil)
        (coding-system-for-write 'no-conversion)
        (write-region-annotate-functions nil)
        (write-region-post-annotation-function nil)
        (unvisited (make-temp-name (expand-file-name "emacs-as-harness-" temporary-file-directory))))
    (with-temp-buffer
      (if (or new (eql 1 (file-attribute-link-number (file-attributes file))))
          (write-region bytes nil file nil 'silent unvisited (and new 'excl))
        ; BR-76: Files are edited only in the Conversation's own Worktree, Rule
        (let ((other (make-temp-file file)))
          (unwind-protect
              (progn
                (write-region bytes nil other nil 'silent unvisited)
                (set-file-modes other (file-modes file))
                (rename-file other file t))
            (when (file-exists-p other)
              (delete-file other))))))))

; BR-73: A Buffer that visits a file the model edits shows the new text, Rule and Example 1
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; Windows and messages in Emacs, Reverting a Buffer whose file was changed
(defun emacs-as-harness--revert (file)
  "Show the text of FILE in the Buffer that visits it, where one does"
  (when-let* ((buffer (find-buffer-visiting file)))
    (with-current-buffer buffer
      (let ((read-only buffer-read-only))
        (condition-case nil
            (let ((inhibit-interaction t))
              (save-restriction
                (revert-buffer t t t)))
          ((error quit) nil))
        (when read-only
          (setq buffer-read-only t))))))

; UC-90: Change a project in a Worktree, Main success scenario step 3
; BR-20: edit_file replaces text in a Worktree file, Rule
; BR-21: write_file writes a whole Worktree file, Rule and Example 1
; BR-73: A Buffer that visits a file the model edits shows the new text, Rule and Example 2
; BR-76: Files are edited only in the Conversation's own Worktree, Rule and Example 2
; IO-100: Arguments and results of the editing Tools, Each field: content and error
; UI-173: The view of one Conversation, case 4
(defun emacs-as-harness--edit (root target change give)
  "Give TARGET the text CHANGE makes of its own, and GIVE what was changed.
CHANGE is given the text of the file, or nil where there is none."
  (let* ((file-name-handler-alist nil)
         (file (emacs-as-harness--edited-file root target))
         (new (not (file-exists-p file))))
    (when (find-buffer-visiting file #'buffer-modified-p)
      (error "%s has changes the user has not saved in Emacs" target))
    (pcase-let* ((`(,old ,coding) (if new
                                      (list nil 'utf-8-unix)
                                    (emacs-as-harness--read-to-edit file target)))
                 (text (funcall change old)))
      (emacs-as-harness--check-encodable text coding target)
      (let ((content
             (if new
                 (let ((lines (+ (cl-count ?\n text)
                                 (if (string-match-p "[^\n]\\'" text) 1 0))))
                   (format "%s is new, with %d line%s" target lines (if (= lines 1) "" "s")))
               (or (emacs-as-harness-diff old text)
                   (error "%s is not changed: its change cannot be shown" target)))))
        (make-directory (file-name-directory file) t)
        ; BR-76: Files are edited only in the Conversation's own Worktree, Example 2
        (unless (equal file (emacs-as-harness--edited-file root target))
          (error "%s changed while it was edited" target))
        (let ((inhibit-quit t))
          (emacs-as-harness--write-bytes file (encode-coding-string text coding) new)
          (emacs-as-harness--revert file)
          (funcall give (list 'result content)))))))

; BR-20: edit_file replaces text in a Worktree file, Rule and Examples 1 and 2
; IO-100: Arguments and results of the editing Tools, edit_file, and Each field: old and new
; IO-106: Tool interaction messages, Each field: message
(defun emacs-as-harness--edit-file (context arguments give)
  "Replace one passage of a file of the Worktree"
  (let ((target (plist-get arguments :target))
        (old (plist-get arguments :old))
        (new (plist-get arguments :new)))
    (emacs-as-harness--edit
     (plist-get context :root) target
     (lambda (text)
       (unless text
         (error "%s does not exist" target))
       (let* ((old (emacs-as-harness--line-ends old text))
              (new (emacs-as-harness--line-ends new text))
              (at (progn
                    (when (equal old "")
                      (error "old is empty"))
                    (when (equal old new)
                      (error "new is the same as old"))
                    (cl-loop for found = (string-search old text)
                             then (string-search old text (1+ found))
                             while found collect found))))
         (unless at
           (error "old is not in %s; read the file again, and give the passage as it is there"
                  target))
         (when (cdr at)
           (error "old is in %s %d times; give more of the text around it" target (length at)))
         (concat (substring text 0 (car at)) new
                 (substring text (+ (car at) (length old))))))
     give)))

; BR-21: write_file writes a whole Worktree file, Rule and Examples 1 and 2
; IO-100: Arguments and results of the editing Tools, write_file, and Each field: text
(defun emacs-as-harness--write-file (context arguments give)
  "Write a whole file of the Worktree"
  (let ((target (plist-get arguments :target))
        (new (plist-get arguments :text)))
    (emacs-as-harness--edit
     (plist-get context :root) target
     (lambda (text)
       (let ((new (emacs-as-harness--line-ends new (or text ""))))
         (when (equal new text)
           (error "%s holds this text already" target))
         new))
     give)))

; IO-100: Arguments and results of the editing Tools, Format, and Each field: description
; IO-150: The form that declares a Tool
; DD-11: Tool effect
(emacs-as-harness-define-tool "edit_file"
  :description "Replace one passage of a Project file"
  :parameters '(("target" :type string :description "Path of the file from the Worktree's root")
                ("old" :type string :description "The passage to replace, as the file has it")
                ("new" :type string
                 :description "The text to put in its place; it may be empty"))
  :effect 'edits
  :function #'emacs-as-harness--edit-file)

(emacs-as-harness-define-tool "write_file"
  :description "Write a whole Project file"
  :parameters '(("target" :type string :description "Path of the file from the Worktree's root")
                ("text" :type string :description "The file's whole text"))
  :effect 'edits
  :function #'emacs-as-harness--write-file)

; BR-94: list_buffers names Emacs buffers and refuses undeclared operations, Rule and Example 1
; IO-152: Arguments and results of the inspection Tools, Each field: content and length
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Describing the running Emacs from Emacs Lisp, Listing Buffers
; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule and Example 3
; IO-152: Arguments and results of the inspection Tools, Each field: outside
(declare-function emacs-as-harness--about "emacs-as-harness" (session-id))
(defun emacs-as-harness--list-buffers (context _arguments give)
  "Give a line for each Buffer"
  (let ((about (emacs-as-harness--about (plist-get context :session-id))))
    (funcall give
             (list 'result
                   (emacs-as-harness--cut-content
                    (mapconcat (lambda (buffer)
                                 (if (and about (not (eq buffer (car about))))
                                     (buffer-name buffer)
                                   (format "%s\t%s\t%s"
                                           (buffer-name buffer)
                                           (buffer-local-value 'major-mode buffer)
                                           (or (buffer-file-name buffer) ""))))
                               (seq-filter #'emacs-as-harness--listed-buffer-p
                                           (buffer-list))
                               "\n"))))))

; IO-152: Arguments and results of the inspection Tools, Format and Each field: description
(emacs-as-harness-define-tool "list_buffers"
  :description "List the Emacs Buffers, with the major mode and file of each"
  :effect 'reads
  :function #'emacs-as-harness--list-buffers)

; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule and Example 3
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; IO-93: Where a Worktree and its branch are, Format
(declare-function emacs-as-harness--project-of "emacs-as-harness" (session-id))
(defun emacs-as-harness--worktree-password-files (paths names)
  "Where the Worktrees of PATHS have the places of the files NAMES"
  (let ((top (file-name-as-directory
              (emacs-as-harness--true-name emacs-as-harness-worktree-root)))
        (found nil))
    (dolist (worktree (delete-dups
                       (cl-loop for path in paths
                                for below = (and (string-prefix-p top path)
                                                 (substring path (length top)))
                                when (and below (string-match "\\`[^/]+/[^/]+/" below))
                                collect (match-string 0 below))))
      (when-let* ((project (emacs-as-harness--project-of
                            (car (split-string worktree "/")))))
        (let ((from (emacs-as-harness--true-directory project)))
          ; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule and Example 3
          (dolist (name (append (emacs-as-harness--worktree-password-files (list from) names)
                                names))
            (when (string-prefix-p from name)
              (push (emacs-as-harness--true-name
                     (concat top worktree (substring name (length from))))
                    found))))))
    found))

; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; BR-89: read_buffer reads Emacs buffers and refuses undeclared operations, Rule and Examples 3 and 4
; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule
; IO-152: Arguments and results of the inspection Tools, Each field: content
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; Describing the running Emacs from Emacs Lisp, What auth-sources names
(defun emacs-as-harness--password-files (&optional paths)
  "Paths of the files auth-sources names, and of their places for PATHS"
  (let* ((named (cl-loop for entry in auth-sources
                         for name = (if (consp entry) (plist-get entry :source) entry)
                         when (and (stringp name) (not (file-remote-p name)))
                         collect (let ((default-directory "~/"))
                                   (emacs-as-harness--plain-name name))))
         (files (mapcar #'emacs-as-harness--true-name named)))
    (nconc (emacs-as-harness--worktree-password-files
            paths
            (append files
                    (mapcar (lambda (name)
                              (concat (emacs-as-harness--true-directory
                                       (file-name-directory name))
                                      (file-name-nondirectory name)))
                            named)))
           files)))

; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; BR-59: read_file reads Project files and refuses undeclared operations, Rule and Example 4
; IO-152: Arguments and results of the inspection Tools, Each field: content, and the paragraph on the writer
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Describing the running Emacs from Emacs Lisp, Telling a file of passwords by its path
; Describing the running Emacs from Emacs Lisp, file-truename of every file of a large folder holds Emacs up
(defun emacs-as-harness--password-file-p (path passwords &optional true)
  "Is PATH, TRUE where no link leads through it, a file of PASSWORDS or encrypted"
  (or (string-match-p epa-file-name-regexp path)
      (and (not (file-remote-p path))
           (let ((truename (if true path (emacs-as-harness--true-name path))))
             (or (string-match-p epa-file-name-regexp truename)
                 (member truename passwords)
                 (when-let* (((not true))
                             (identity (emacs-as-harness--file-identity truename)))
                   (seq-some (lambda (password)
                               (equal identity (emacs-as-harness--file-identity password)))
                             passwords)))))))

; ADR-17: Keep the harness's Tools out of minibuffers, Decision
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; BR-89: read_buffer reads Emacs buffers and refuses undeclared operations, Rule and Examples 3, 4, and 5
; BR-102: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule and Examples 3 and 4
; IO-152: Arguments and results of the inspection Tools, Each field: buffer and content
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Describing the running Emacs from Emacs Lisp, Which file a Buffer visits
; Describing the running Emacs from Emacs Lisp, Which Buffers are minibuffers
; Describing the running Emacs from Emacs Lisp, A Buffer keeps its truename when the link it visits is led elsewhere
(defun emacs-as-harness--password-buffer-p (buffer)
  "May BUFFER hold passwords"
  (let ((base (or (buffer-base-buffer buffer) buffer)))
    (or (minibufferp base)
        (let* ((names (mapcar #'emacs-as-harness--plain-name
                              (delq nil (list (buffer-file-name base)
                                              (buffer-local-value 'buffer-file-truename base)))))
               (passwords (emacs-as-harness--password-files
                           (mapcar (lambda (name)
                                     (if (file-remote-p name)
                                         name
                                       (emacs-as-harness--true-name name)))
                                   names))))
          (seq-some (lambda (name)
                      (emacs-as-harness--password-file-p name passwords))
                    names)))))

; IO-152: Arguments and results of the inspection Tools, Each field: lines, length, and content
(defun emacs-as-harness--buffer-lines (target range)
  "Text of the lines of RANGE in this Buffer, which the model calls TARGET"
  (save-excursion
    (save-restriction
      (widen)
      (let ((first (car range))
            (last (cadr range))
            (lines (count-lines (point-min) (point-max))))
        (goto-char (point-min))
        (forward-line (1- first))
        (let ((from (point)))
          (goto-char (point-min))
          (forward-line last)
          (emacs-as-harness--check-lines target first lines (- (point) from))
          (buffer-substring-no-properties from (point)))))))

; BR-89: read_buffer reads Emacs buffers and refuses undeclared operations, Rule and Examples 1, 3, 4, and 5
; IO-152: Arguments and results of the inspection Tools, Each field: target, lines, and content
; IO-152: Arguments and results of the inspection Tools, Each field: length
; IO-152: Arguments and results of the inspection Tools, the paragraph on the writer
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule and Examples 2, 8, and 10
(defun emacs-as-harness--read-buffer (context arguments give)
  "Give the text of a Buffer"
  (let* ((target (plist-get arguments :target))
         (about (emacs-as-harness--about (plist-get context :session-id)))
         (buffer (if about
                     (emacs-as-harness--buffer-of target about)
                   (emacs-as-harness--buffer target)))
         (range (emacs-as-harness--line-range (plist-get arguments :lines))))
    (with-current-buffer buffer
      (funcall give (list 'result (emacs-as-harness--buffer-lines target range))))))

; IO-152: Arguments and results of the inspection Tools, Format, and Each field: description and parameter descriptions
(emacs-as-harness-define-tool "read_buffer"
  :description "Read an Emacs Buffer, or some of its lines"
  :parameters '(("target" :type string :description "Name of the Buffer")
                ("lines" :type string
                 :description "Lines to read, as in 10-20; all of them where left out"
                 :optional t))
  :effect 'reads
  :function #'emacs-as-harness--read-buffer)

; BR-17: User source state changes only by a change the user approved, Rule
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; Describing the running Emacs from Emacs Lisp, Finding a definition's file can visit loaddefs.el
; Describing the running Emacs from Emacs Lisp, When Emacs says that a file is write protected
(defun emacs-as-harness--keeping-user-source-state (function)
  "What FUNCTION returns, the Buffers it opens killed"
  (let ((before (buffer-list)))
    (unwind-protect
        (with-temp-buffer
          (let ((find-file-hook nil)
                (delay-mode-hooks t)
                (inhibit-message t)
                (message-log-max nil))
            (funcall function)))
      (dolist (buffer (seq-difference (buffer-list) before))
        (with-current-buffer buffer
          (setq-local kill-buffer-hook nil)
          (kill-buffer))))))

; BR-85: apropos finds names in Emacs and refuses undeclared operations, Rule
; IO-152: Arguments and results of the inspection Tools
; Describing the running Emacs from Emacs Lisp, Reading a docstring can load the file it is in
(defun emacs-as-harness--load-unless-loaded (load name &rest arguments)
  "Load NAME, unless it is a compiled file, as the place of a docstring is.
LOAD and ARGUMENTS are as `load' takes them."
  (unless (string-match-p "\\.elc\\(?:\\.gz\\)?\\'" name)
    (let ((inhibit-file-name-handlers
           (cons 'emacs-as-harness--load-unless-loaded
                 (and (eq inhibit-file-name-operation 'load) inhibit-file-name-handlers)))
          (inhibit-file-name-operation 'load))
      (apply load name arguments))))
(put 'emacs-as-harness--load-unless-loaded 'operations '(load))

; BR-85: apropos finds names in Emacs and refuses undeclared operations, Rule
; IO-152: Arguments and results of the inspection Tools
; Describing the running Emacs from Emacs Lisp, Reading a docstring can load the file it is in
(defmacro emacs-as-harness--loading-nothing-anew (&rest body)
  "Evaluate BODY, loading no compiled file by its name"
  `(let ((emacs-as-harness--refused (cons "\\'" 'emacs-as-harness--load-unless-loaded)))
     (push emacs-as-harness--refused file-name-handler-alist)
     (unwind-protect
         (progn ,@body)
       (setq file-name-handler-alist (delq emacs-as-harness--refused file-name-handler-alist)))))

; BR-102: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule and Example 5
; IO-152: Arguments and results of the inspection Tools, Each field: content
; Describing the running Emacs from Emacs Lisp, Reading the docstring a function was written with
(defun emacs-as-harness--call-without-secret-forms (function call)
  "Call CALL.  Where FUNCTION, or a name it stands for, is one of a variable
whose value is kept back, with or without a value, no form that documents one
of these names is evaluated: the docstring the function was written with
stands in its place."
  (pcase-let* ((`(,names . ,definition)
                (emacs-as-harness--definition-names function))
               (forms (and (seq-some #'emacs-as-harness--secret-variable-p names)
                           (seq-filter
                            (lambda (name)
                              (emacs-as-harness--computed-p
                               (get name 'function-documentation)))
                            names)))
               (written (and forms (ignore-errors (documentation definition t))))
               (held (mapcar (lambda (name)
                               (cons name (get name 'function-documentation)))
                             forms)))
    (unwind-protect
        (progn
          (dolist (name forms)
            (put name 'function-documentation written))
          (funcall call))
      (pcase-dolist (`(,name . ,form) held)
        (put name 'function-documentation form)))))

; IO-152: Arguments and results of the inspection Tools, Each field: buffer and content
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Describing the running Emacs from Emacs Lisp, describe-function-1 describes a function without a window
(defun emacs-as-harness--describe-function (function buffer)
  "Documentation of FUNCTION, with the keys of BUFFER"
  (emacs-as-harness--keeping-user-source-state
   (lambda ()
     (with-temp-buffer
       (let ((standard-output (current-buffer))
             (help-enable-autoload nil)
             (help-fns-describe-function-functions nil)
             (describe-function-orig-buffer (or buffer (current-buffer))))
         (emacs-as-harness--loading-nothing-anew
           (emacs-as-harness--call-without-secret-forms
            function
            (lambda ()
              (if (let ((definition (indirect-function function)))
                    (or (stringp definition) (vectorp definition)))
                  (princ (documentation function))
                (describe-function-1 function)))))
         (buffer-substring-no-properties (point-min) (point-max)))))))

; BR-99: A provider's key goes to that provider alone, Rule
; Describing the running Emacs from Emacs Lisp, What a network process received stays in a work Buffer
; ADR-17: Keep the harness's Tools out of minibuffers, Decision
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; BR-89: read_buffer reads Emacs buffers and refuses undeclared operations, Rule and Examples 3, 4, and 5
; BR-102: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule and Examples 3 and 4
; IO-152: Arguments and results of the inspection Tools, Each field: buffer and content, and the paragraph on the writer
; UC-110: Get the model's answer in a Conversation, Extension 3a
(defun emacs-as-harness--buffer (name)
  "The Buffer of NAME, which holds no passwords"
  (let ((buffer (or (get-buffer name)
                    (error "%s does not exist" name))))
    (when (or (emacs-as-harness--password-buffer-p buffer)
              (string-prefix-p " *code-conversion-work*"
                               (buffer-name (or (buffer-base-buffer buffer) buffer))))
      (error "%s may hold passwords, and is not read" name))
    buffer))

; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule and Examples 2, 8, and 10
; BR-89: read_buffer reads Emacs buffers and refuses undeclared operations, Rule
; IO-152: Arguments and results of the inspection Tools, Each field: outside, and the paragraph on the writer
(defun emacs-as-harness--buffer-of (name about)
  "The Buffer of NAME where it is the one of ABOUT, which holds no passwords"
  (pcase-let ((`(,own ,kept ,_) about)
              (named (get-buffer name)))
    (cond ((and named (eq named own)) (emacs-as-harness--buffer name))
          ((and (not (buffer-live-p own)) (equal name kept))
           (error "%s is not open" kept))
          (named (error "%s is outside this Conversation, which is about %s alone"
                        name kept))
          (t (error "%s does not exist" name)))))

; IO-152: Arguments and results of the inspection Tools, Each field: buffer
; Describing the running Emacs from Emacs Lisp, Looking up a key without describe-key
(defun emacs-as-harness--key-command (key buffer)
  "What KEY runs in BUFFER, or globally"
  (if buffer
      (with-current-buffer buffer (key-binding key))
    (let ((found (lookup-key global-map key)))
      (or (command-remapping found nil global-map) found))))

; IO-152: Arguments and results of the inspection Tools, Each field: content
(defun emacs-as-harness--command-content (command buffer)
  "Name and documentation of COMMAND"
  (if (or (not command) (numberp command) (keymapp command))
      ""
    (let ((name (if (symbolp command) (symbol-name command) "unnamed function")))
      (if (and (symbolp command) (not (fboundp command)))
          name
        (concat name "\n" (emacs-as-harness--describe-function command buffer))))))

; BR-14: describe_key describes key bindings and refuses undeclared operations, Rule and Example 1
; ADR-17: Keep the harness's Tools out of minibuffers, Decision
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; IO-152: Arguments and results of the inspection Tools, Each field: target, buffer, and content
; IO-152: Arguments and results of the inspection Tools, Each field: length
; Describing the running Emacs from Emacs Lisp, Looking up a key without describe-key
(defun emacs-as-harness--describe-key (_context arguments give)
  "Give the command a key runs"
  (let* ((key (kbd (plist-get arguments :target)))
         (name (plist-get arguments :buffer))
         (buffer (and name (emacs-as-harness--buffer name)))
         (command (or (emacs-as-harness--key-command key buffer)
                      (let ((meant (lookup-key local-function-key-map key)))
                        (and (vectorp meant)
                             (emacs-as-harness--key-command meant buffer))))))
    (funcall give (list 'result
                        (emacs-as-harness--cut-content
                         (emacs-as-harness--command-content command buffer))))))

; IO-152: Arguments and results of the inspection Tools, Format, and Each field: description and parameter descriptions
(emacs-as-harness-define-tool "describe_key"
  :description "Describe what a key sequence runs in Emacs"
  :parameters '(("target" :type string :description "Key sequence, as in C-x C-f")
                ("buffer" :type string
                 :description "Name of the Buffer to look in; no particular Buffer where left out"
                 :optional t))
  :effect 'reads
  :function #'emacs-as-harness--describe-key)

; BR-102: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule and Examples 5 to 9
; Describing the running Emacs from Emacs Lisp, Which letters are one letter in either case is the case table's
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness--secret-variable-p (symbol)
  "Whether the value of the variable SYMBOL may be a secret:
its name says so, or it holds the environment."
  (let ((case-fold-search t)
        (words (regexp-opt '("password" "passwd" "passphrase" "secret" "token" "api-key"
                             "api_key" "apikey" "credential" "authinfo")))
        (variable (indirect-variable symbol)))
    (or (memq variable '(process-environment initial-environment))
        (with-case-table ascii-case-table
          (seq-some (lambda (name) (string-match-p words (symbol-name name)))
                    (list symbol variable))))))

; BR-102: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule and Example 1
; IO-152: Arguments and results of the inspection Tools, Each field: buffer and content
; Describing the running Emacs from Emacs Lisp, Printing a value that is long or circular
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness--variable-content (symbol buffer &optional outside)
  "Documentation and value of SYMBOL, in BUFFER or by default.
With OUTSIDE, its value is not looked at, in BUFFER or anywhere, nor where
its name says that it may be a secret."
  (let* (; BR-102: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule
         ; BR-99: A provider's key goes to that provider alone, Examples 4 and 6
         (secret (emacs-as-harness--secret-variable-p symbol))
         (bound (if (and buffer (not outside))
                    (buffer-local-boundp symbol buffer)
                  (default-boundp symbol)))
         ; BR-102: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule
         ; IO-150: The form that declares a Tool, Each field: function
         (value (and bound
                     (not outside)
                     (not secret)
                     (cond ((eq symbol 'default-directory)
                            (emacs-as-harness--outside-value symbol buffer))
                           (buffer (buffer-local-value symbol buffer))
                           (t (default-value symbol)))))
         (documentation (with-temp-buffer
                          (with-current-buffer (or (and (not outside) buffer)
                                                   (current-buffer))
                            (emacs-as-harness--loading-nothing-anew
                             (emacs-as-harness--variable-documentation symbol t))))))
    (and (or bound documentation (emacs-as-harness--form-documented-p symbol))
         (concat (and documentation (concat documentation "\n"))
                 (let ((file (emacs-as-harness--keeping-user-source-state
                              (lambda () (find-lisp-object-file-name symbol 'defvar)))))
                   (and file
                        (format "Defined in %s.\n" (if (eq file 'C-source)
                                                       "C source code"
                                                     (help-fns-short-filename file)))))
                 (cond
                  ; IO-152: Arguments and results of the inspection Tools, Each field: content and outside
                  (secret "(its value may be a secret, and is not given)")
                  ; IO-152: Arguments and results of the inspection Tools, Each field: outside
                  (outside "(its value is outside this Conversation)")
                  (bound (let ((print-circle t)
                               (print-level nil)
                               (print-length emacs-as-harness--content-length))
                           (concat "Value: " (cl-prin1-to-string value))))
                  (t "It has no value."))))))

; BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs, Rule and Examples 5 and 6
; IO-152: Arguments and results of the inspection Tools, Each field: outside
(defun emacs-as-harness--value-outside-p (symbol buffer about)
  "Whether the value of SYMBOL in BUFFER, or by default, is outside ABOUT"
  (not (if buffer
           (and (eq buffer (car about))
                (or (custom-variable-p symbol)
                    (local-variable-p symbol buffer)))
         (custom-variable-p symbol))))

; BR-102: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule and Examples 1, 3, and 4
; ADR-17: Keep the harness's Tools out of minibuffers, Decision
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; IO-152: Arguments and results of the inspection Tools, Each field: target, buffer, and content
; IO-152: Arguments and results of the inspection Tools, Each field: length
; IO-152: Arguments and results of the inspection Tools, the paragraph on the writer
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness--describe-symbol (context arguments give)
  "Give what a symbol names"
  (let* ((target (plist-get arguments :target))
         (symbol (intern-soft target))
         (name (plist-get arguments :buffer))
         (buffer (and name (emacs-as-harness--buffer name)))
         (about (emacs-as-harness--about (plist-get context :session-id)))
         (parts (and symbol
                     (delq nil (list (and (fboundp symbol)
                                          (emacs-as-harness--describe-function symbol buffer))
                                     (emacs-as-harness--variable-content
                                      symbol buffer
                                      (and about (emacs-as-harness--value-outside-p
                                                  symbol buffer about))))))))
    (unless parts
      (error "%s names no command, function, macro, or variable" target))
    (funcall give
             (list 'result
                   (emacs-as-harness--cut-content
                    (string-join (cons target parts) "\n\n"))))))

; IO-152: Arguments and results of the inspection Tools, Format, and Each field: description and parameter descriptions
(emacs-as-harness-define-tool "describe_symbol"
  :description "Describe an Emacs command, function or variable, with the variable's value"
  :parameters '(("target" :type string :description "Name of the command, function or variable")
                ("buffer" :type string
                 :description "Name of the Buffer to look in; no particular Buffer where left out"
                 :optional t))
  :effect 'reads
  :function #'emacs-as-harness--describe-symbol)

; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(declare-function apropos-parse-pattern "apropos" (pattern &optional multiline-p))
(defvar apropos-pattern)
(defvar apropos-pattern-quoted)
(defvar apropos-words)
(defvar apropos-all-words)
(defvar apropos-regexp)
(defvar apropos-all-words-regexp)

; IO-152: Arguments and results of the inspection Tools, Each field: query, and the paragraph on the writer
; BR-85: apropos finds names in Emacs and refuses undeclared operations, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness--query-regexp (query)
  "The regular expression M-x apropos makes of QUERY"
  (require 'apropos)
  (let (apropos-pattern apropos-pattern-quoted apropos-words apropos-all-words
                        apropos-regexp apropos-all-words-regexp)
    (apropos-parse-pattern
     (if (equal (regexp-quote query) query)
         (or (split-string query "[ \t]+" t) (error "No word list given"))
       query))
    apropos-regexp))

; BR-44: A Tool's operation ends once, and in time, Rule and Example 2
; IO-152: Arguments and results of the inspection Tools, Each field: query
; Describing the running Emacs from Emacs Lisp, Matching many names takes longer than a timer can end
(defun emacs-as-harness--matcher (regexp)
  "A function that says whether REGEXP matches a name, while a Tool has time"
  (let* ((seconds emacs-as-harness-provider-seconds)
         (deadline (+ (float-time) seconds)))
    (lambda (name)
      (when (< deadline (float-time))
        (error "no result in %d seconds" seconds))
      (let ((case-fold-search t))
        (string-match-p regexp name)))))

; IO-152: Arguments and results of the inspection Tools, Each field: content
(defun emacs-as-harness--computed-p (documentation)
  "Is DOCUMENTATION, as a property holds it, a form"
  (not (or (null documentation)
           (stringp documentation)
           (integerp documentation)
           (stringp (car-safe documentation)))))

; IO-152: Arguments and results of the inspection Tools, Each field: content
; Describing the running Emacs from Emacs Lisp, Reading the docstring a function was written with
(defun emacs-as-harness--definition-names (symbol)
  "The names SYMBOL stands for, SYMBOL first, and the function it runs, under
its aliases, macro mark, and advice, as (NAMES . DEFINITION)"
  (let ((definition symbol)
        (names nil))
    (while (cond ((and definition (symbolp definition))
                  (push definition names)
                  (setq definition (symbol-function definition))
                  t)
                 ((eq (car-safe definition) 'macro)
                  (setq definition (cdr definition))
                  t)
                 ((advice--p definition)
                  (setq definition (advice--cdr definition))
                  t)))
    (cons (nreverse names) definition)))

; IO-152: Arguments and results of the inspection Tools, Each field: content
(defun emacs-as-harness--own-definition (symbol)
  "The function SYMBOL runs, under its aliases, macro mark, and advice"
  (cdr (emacs-as-harness--definition-names symbol)))

; IO-152: Arguments and results of the inspection Tools, Each field: content
; Describing the running Emacs from Emacs Lisp, Reading the docstring a function was written with
(defun emacs-as-harness--function-documentation (symbol)
  "The documentation of the function SYMBOL, no form evaluated"
  (let ((held (get symbol 'function-documentation)))
    (documentation (if (and held (not (emacs-as-harness--computed-p held)))
                       symbol
                     (emacs-as-harness--own-definition symbol))
                   t)))

; IO-152: Arguments and results of the inspection Tools, Each field: content
; Describing the running Emacs from Emacs Lisp, Finding names and libraries
(defun emacs-as-harness--form-documented-p (symbol)
  "Whether the documentation of the variable SYMBOL is a form"
  (seq-some (lambda (name)
              (emacs-as-harness--computed-p (get name 'variable-documentation)))
            (list symbol (indirect-variable symbol))))

; IO-152: Arguments and results of the inspection Tools, Each field: content
; Describing the running Emacs from Emacs Lisp, Finding names and libraries
(defun emacs-as-harness--variable-documentation (symbol &optional substitute)
  "The documentation of the variable SYMBOL, or nil where it is a form.
With SUBSTITUTE, the keys in it are written as they are bound."
  (unless (emacs-as-harness--form-documented-p symbol)
    (documentation-property symbol 'variable-documentation (not substitute))))

; IO-152: Arguments and results of the inspection Tools, Each field: content
(defun emacs-as-harness--documentation-line (documentation symbol)
  "First line of what DOCUMENTATION gives of SYMBOL, or nil where there is none"
  (let ((line (ignore-errors
                (car (split-string (emacs-as-harness--loading-nothing-anew
                                    (funcall documentation symbol))
                                   "\n")))))
    (and line
         (not (string-blank-p line))
         (not (string-prefix-p "Cannot open doc string file" line))
         line)))

; IO-152: Arguments and results of the inspection Tools, Each field: content
; BR-85: apropos finds names in Emacs and refuses undeclared operations, Rule and Examples 1 and 3
(defun emacs-as-harness--names-matching (matches dashes)
  "A line for each of the first 100 names MATCHES takes, and how many more do.
Names with -- are among them where DASHES is non-nil."
  (let* ((names (let (found)
                  (mapatoms (lambda (symbol)
                              (when (and (or (fboundp symbol) (boundp symbol))
                                         (not (keywordp symbol))
                                         (funcall matches (symbol-name symbol)))
                                (push symbol found))))
                  found))
         (entries
          (cl-loop for symbol in names
                   for name = (symbol-name symbol)
                   for kinds = (delq nil (list (and (fboundp symbol)
                                                    (cond ((macrop symbol) "macro")
                                                          ((commandp symbol) "command")
                                                          (t "function")))
                                               (and (boundp symbol) "variable")))
                   when (or dashes (not (string-search "--" name)))
                   collect (list (list (seq-position '("macro" "command" "function" "variable")
                                                     (car kinds))
                                       (length name)
                                       name)
                                 symbol kinds)))
         (more (- (length entries) 100)))
    (append
     (cl-loop for ((_ _ name) symbol kinds) in (seq-take (sort entries :key #'car) 100)
              collect (format "%s (%s): %s" name (string-join kinds ", ")
                              (or (and (fboundp symbol)
                                       (emacs-as-harness--documentation-line
                                        #'emacs-as-harness--function-documentation symbol))
                                  (and (boundp symbol)
                                       (emacs-as-harness--documentation-line
                                        #'emacs-as-harness--variable-documentation symbol))
                                  "not documented")))
     (and (< 0 more)
          (list (format "(%d more match; give a longer name or more words)" more))))))

; IO-152: Arguments and results of the inspection Tools, Each field: target
(defun emacs-as-harness--library-directories ()
  "The directories of `load-path' that are absolute names and can be opened"
  (seq-filter (lambda (directory)
                (and (stringp directory)
                     (file-name-absolute-p directory)
                     (file-accessible-directory-p directory)))
              load-path))

; IO-152: Arguments and results of the inspection Tools, Each field: target
(defun emacs-as-harness--library-suffix ()
  "A regular expression for the suffix of a file Emacs loads"
  (concat (regexp-opt (get-load-suffixes)) "\\'"))

; IO-152: Arguments and results of the inspection Tools, Each field: target and content
; BR-85: apropos finds names in Emacs and refuses undeclared operations, Rule and Example 4
; Describing the running Emacs from Emacs Lisp, Finding names and libraries
(defun emacs-as-harness--libraries-matching (matches dashes)
  "The line that names the libraries MATCHES takes, in a list, or nil.
Those with -- are named where DASHES is non-nil."
  (let* ((file-name-handler-alist nil)
         (suffix (emacs-as-harness--library-suffix))
         (bare (lambda (file)
                 (replace-regexp-in-string suffix "" (file-name-nondirectory file) t t)))
         (loaded (cl-loop for (file) in load-history
                          when (stringp file) collect (funcall bare file)))
         (found
          (cl-loop for directory in (emacs-as-harness--library-directories)
                   nconc (cl-loop for file in (ignore-errors
                                                (directory-files directory nil suffix t))
                                  for name = (funcall bare file)
                                  when (and (funcall matches name)
                                            (not (string-match-p "-\\(?:autoloads\\|pkg\\)\\'" name))
                                            (or dashes (not (string-search "--" name)))
                                            (file-regular-p (expand-file-name file directory)))
                                  collect name)))
         (names (sort (delete-dups found)))
         (more (- (length names) 100)))
    (and names
         (list (concat "Libraries that match: "
                       (mapconcat (lambda (name)
                                    (if (member name loaded) name (concat name " (not loaded)")))
                                  (seq-take names 100) ", ")
                       (and (< 0 more) (format ", and %d more" more)))))))

; BR-85: apropos finds names in Emacs and refuses undeclared operations, Rule and Examples 1, 3, and 4
; IO-152: Arguments and results of the inspection Tools, Each field: content and length
(defun emacs-as-harness--apropos (_context arguments give)
  "Give the names and libraries of Emacs that a query matches"
  (let* ((query (plist-get arguments :query))
         (matches (emacs-as-harness--matcher (emacs-as-harness--query-regexp query)))
         (dashes (string-search "--" query))
         (lines (append (emacs-as-harness--names-matching matches dashes)
                        (emacs-as-harness--libraries-matching matches dashes))))
    (funcall give
             (list 'result
                   (emacs-as-harness--cut-content
                    (if lines
                        (string-join lines "\n")
                      (format "Nothing matches %s" query)))))))

; IO-152: Arguments and results of the inspection Tools, Format, and Each field: description and parameter descriptions
(emacs-as-harness-define-tool "apropos"
  :description "Search the running Emacs by name for commands, functions, macros, and variables, each given with its kind and the first line of its documentation; use it where you do not know the full name, as of a package's functions, then describe_symbol"
  :parameters '(("query" :type string
                 :description "Part of a name, words, or a regular expression, as M-x apropos reads it"))
  :effect 'reads
  :function #'emacs-as-harness--apropos)

; BR-86: read_library reads the source of Emacs's libraries and refuses undeclared operations, Rule and Example 3
; IO-152: Arguments and results of the inspection Tools, Each field: target, and the paragraph on the writer
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Describing the running Emacs from Emacs Lisp, Finding names and libraries
(defun emacs-as-harness--library-source (target)
  "The source file of the library TARGET"
  (let* ((name (string-remove-suffix ".el" target))
         (directories (emacs-as-harness--library-directories))
         (found (and directories
                     (locate-file name directories (get-load-suffixes) #'file-regular-p)))
         (bare (and found (replace-regexp-in-string
                           (emacs-as-harness--library-suffix) "" found t t))))
    (unless (and bare (string-suffix-p (concat "/" name) bare))
      (error "no library %s" target))
    (or (seq-find #'file-exists-p (list (concat bare ".el") (concat bare ".el.gz")))
        (error "%s has no source" target))))

; BR-86: read_library reads the source of Emacs's libraries and refuses undeclared operations, Rule and Examples 1 and 4
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; IO-152: Arguments and results of the inspection Tools, Each field: lines, content, and length, and the paragraph on the writer
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness--read-library (_context arguments give)
  "Give the source of a library Emacs can load"
  (let ((target (plist-get arguments :target))
        (range (emacs-as-harness--line-range (plist-get arguments :lines)))
        (text nil))
    (let* ((file-name-handler-alist nil)
           (source (emacs-as-harness--library-source target)))
      (emacs-as-harness--check-readable target (file-truename source) source)
      (with-temp-buffer
        (set-buffer-multibyte nil)
        (insert-file-contents-literally source)
        (when (string-suffix-p ".gz" source)
          (zlib-decompress-region (point-min) (point-max)))
        (goto-char (point-min))
        (when (search-forward "\0" nil t)
          (error "%s is not text" target))
        (setq text (emacs-as-harness--decode (buffer-string)))))
    (with-temp-buffer
      (insert text)
      (funcall give (list 'result (emacs-as-harness--buffer-lines target range))))))

; IO-152: Arguments and results of the inspection Tools, Format, and Each field: description and parameter descriptions
(emacs-as-harness-define-tool "read_library"
  :description "Read the source of a library Emacs can load, or some of its lines"
  :parameters '(("target" :type string :description "Name of the library, as M-x find-library takes it")
                ("lines" :type string
                 :description "Lines to read, as in 10-20; all of them where left out"
                 :optional t))
  :effect 'reads
  :function #'emacs-as-harness--read-library)

; UL-13: Approval, definition
; UC-64: Let a model change the running Emacs, Main success scenario step 2
(defun emacs-as-harness--print-value (value)
  "VALUE whole, on one line, with nothing in it that is not seen"
  (emacs-as-harness-escape-unseen
   (prin1-to-string value nil '(t (circle . t) (gensym . t) (escape-newlines . t)
                                  (escape-control-characters . t)))))

; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule and Examples 14 to 16
; Describing the running Emacs from Emacs Lisp, How many user options have a type of on or off, a number, or a fixed list alone
(defun emacs-as-harness--simple-type-p (type)
  "Whether TYPE is on or off, a number, or a fixed list, in every part of it"
  (pcase (or (car-safe type) type)
    ((or 'boolean 'integer 'natnum 'number 'float) t)
    ((or 'choice 'radio)
     (let ((parts (cdr type)))
       (while (keywordp (car parts))
         (setq parts (cddr parts)))
       (seq-every-p (lambda (part)
                      (or (memq (car-safe part) '(const item))
                          (emacs-as-harness--simple-type-p part)))
                    parts)))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: target, value, buffer, and error
; ADR-17: Keep the harness's Tools out of minibuffers, Decision
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; Describing the running Emacs from Emacs Lisp, Setting a user option in one Buffer
; BR-49: A request to a Tool is checked whole before the user is asked, Rule
; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Describing the running Emacs from Emacs Lisp, Which variables Emacs marks as risky, and which cannot be set
; Describing the running Emacs from Emacs Lisp, Reading a hash table runs the test it names
; Describing the running Emacs from Emacs Lisp, Shorthands of the current Buffer change what a name reads as
; Describing the running Emacs from Emacs Lisp, Loading the library that declares a variable
; Describing the running Emacs from Emacs Lisp, Which names load a library
(defun emacs-as-harness--variable-change (arguments)
  "The variable ARGUMENTS name, the value they give it, and the Buffer, if
they name one, all checked"
  (with-temp-buffer
    (let* ((target (plist-get arguments :target))
           (text (plist-get arguments :value))
           (name (plist-get arguments :buffer))
           (buffer (and name (get-buffer name)))
           (named (intern-soft target))
           (symbol (indirect-variable named))
           (forbidden
            (lambda ()
              (or (string-prefix-p "emacs-as-harness-" target)
                  (string-prefix-p "emacs-as-harness-" (symbol-name symbol))
                  (memq symbol '(network-security-level nsm-trust-local-network
                                 auth-source-debug
                                 ange-ftp-disable-netrc-security-check
                                 imap-store-password
                                 mml-secure-openpgp-always-trust
                                 enable-remote-dir-locals
                                 org-babel-no-eval-on-ctrl-c-ctrl-c
                                 tramp-debug-to-file)))))
           value)
      ; IO-108: Arguments and results of the Tools that change Emacs, Each field: target
      (unless (funcall forbidden)
        (dolist (option (list symbol named))
          (when (get option 'custom-autoload)
            (custom-load-symbol option)))
        (setq symbol (indirect-variable named)))
      (unless (and (or named (equal target "nil"))
                   (or (default-boundp named)
                       (special-variable-p named)
                       (get named 'variable-documentation)))
        (error "no variable %s" target))
      (when (or (funcall forbidden)
                (risky-local-variable-p named)
                (not (custom-variable-p symbol))
                (not (emacs-as-harness--simple-type-p (get symbol 'custom-type))))
        (error "%s cannot be set" target))
      (when (< 2000 (length text))
        (error "value is longer than 2000 characters"))
      (setq value (condition-case nil
                      (unless (string-search "#s(" text)
                        (pcase-let ((`(,datum . ,end) (read-from-string text)))
                          (unless (string-match-p "[^ \n]" text end)
                            (list datum))))
                    (error nil)))
      (unless value
        (error "value is not one Lisp datum"))
      ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
      (unless (condition-case nil
                  (widget-apply (widget-convert (get symbol 'custom-type))
                                :match (car value))
                (error nil))
        (error "value does not fit %s" target))
      (when name
        ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
        (unless buffer
          (error "no Buffer %s" name))
        (when (emacs-as-harness--password-buffer-p buffer)
          (error "%s may hold passwords, and is not changed" name))
        ; Describing the running Emacs from Emacs Lisp, Setting a user option in one Buffer
        (let* ((setter (get symbol 'custom-set))
               (most (and setter (cdr (func-arity setter)))))
          (when (and (numberp most) (< most 3))
            (error "The setter of %S does not support setopt-local" symbol))))
      (list symbol (car value) buffer))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
; UC-64: Let a model change the running Emacs, Main success scenario step 2
; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
(defun emacs-as-harness--check-variable (arguments &optional new)
  "Check ARGUMENTS of set_variable; give the text of the value there now.
With NEW, the request is not asked about yet, and it is a fault where it would
change nothing."
  (pcase-let* ((`(,symbol ,value ,buffer) (emacs-as-harness--variable-change arguments))
               (there (emacs-as-harness--value-text symbol buffer)))
    (when (and new
               (memq (get symbol 'custom-set)
                     '(nil set set-default set-default-toplevel-value custom-set-default))
               (or (not buffer) (local-variable-p symbol buffer))
               (equal value (emacs-as-harness--outside-value symbol buffer)))
      (error "%s is already %s" (plist-get arguments :target) there))
    there))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: value
; UL-13: Approval, definition
; UI-152: The question before the running Emacs is changed, "is drawn as its text is"
; UI-173: The view of one Conversation, case 3
(defun emacs-as-harness--shown-variable (arguments)
  "ARGUMENTS of set_variable, checked, with the value and the Buffer's name as
they are shown"
  (let ((shown (plist-put (copy-sequence arguments) :value
                          (with-temp-buffer
                            (emacs-as-harness--print-value
                             (car (read-from-string (plist-get arguments :value)))))))
        (name (plist-get arguments :buffer)))
    (if name
        (plist-put shown :buffer (emacs-as-harness-escape-unseen name))
      shown)))

; Describing the running Emacs from Emacs Lisp, A let of the same value hides what is set
(defconst emacs-as-harness--no-value (make-symbol "no value")
  "What stands for the value of a variable that has none")

; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
; Describing the running Emacs from Emacs Lisp, Setting a variable as Customize does, and what a let around it hides
; Describing the running Emacs from Emacs Lisp, Setting a user option in one Buffer
(defun emacs-as-harness--outside-value (symbol &optional buffer)
  "The value of SYMBOL outside every `let', or `emacs-as-harness--no-value':
BUFFER's own where it has one, and else the default"
  (condition-case nil
      (if (and buffer (local-variable-p symbol buffer))
          (buffer-local-toplevel-value symbol buffer)
        (default-toplevel-value symbol))
    (void-variable emacs-as-harness--no-value)))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
(defun emacs-as-harness--value-text (symbol &optional buffer)
  "The whole value `emacs-as-harness--outside-value' gives, as it is shown"
  (let ((value (emacs-as-harness--outside-value symbol buffer)))
    (if (eq value emacs-as-harness--no-value)
        "no value"
      (emacs-as-harness--print-value value))))

; Describing the running Emacs from Emacs Lisp, What Customize records before the setter runs
(defun emacs-as-harness--marks (symbol)
  "A copy of what Customize records of SYMBOL"
  (list (copy-sequence (get symbol 'theme-value))
        (get symbol 'customized-value)
        (seq-filter (lambda (entry)
                      (and (eq (car entry) 'theme-value) (eq (nth 1 entry) symbol)))
                    (get 'user 'theme-settings))))

; Describing the running Emacs from Emacs Lisp, What Customize records before the setter runs
(defun emacs-as-harness--put-marks (symbol marks)
  "Have Customize record MARKS of SYMBOL, as `emacs-as-harness--marks' gave them"
  (pcase-let ((`(,themed ,customized ,settings) marks))
    (put symbol 'theme-value themed)
    (put symbol 'customized-value customized)
    (put 'user 'theme-settings
         (append settings
                 (seq-remove (lambda (entry)
                               (and (eq (car entry) 'theme-value) (eq (nth 1 entry) symbol)))
                             (get 'user 'theme-settings))))))

; UC-64: Let a model change the running Emacs, Main success scenario step 3 and Extensions 3b and 3c
; IO-108: Arguments and results of the Tools that change Emacs, Each field: error, and the paragraph on the writer
; BR-30: Undoing a change keeps what was changed after it, Rule
; Describing the running Emacs from Emacs Lisp, Setting a variable as Customize does, and what a let around it hides
; Describing the running Emacs from Emacs Lisp, A let of the same value hides what is set
; Describing the running Emacs from Emacs Lisp, What Customize records before the setter runs
; Describing the running Emacs from Emacs Lisp, makunbound within a let unbinds the let's binding alone
; Describing the running Emacs from Emacs Lisp, Setting a user option in one Buffer
; UI-173: The view of one Conversation, case 3 and its first example, "every Buffer without its own value"
; Describing the running Emacs from Emacs Lisp, A change made in a temporary Buffer meets no Buffer's own value
(defun emacs-as-harness--put-variable (symbol value target &optional buffer away)
  "Set SYMBOL, asked for as TARGET, to VALUE as Customize does, or to none:
its default, or in BUFFER its own.  With AWAY, BUFFER's own value is taken
away, VALUE being the default it then follows.
Signal an error, and leave the value, where a `let' binds what is set.
Customize records nothing of a change that is not made."
  (let* ((current (lambda ()
                    (cond ((and buffer (local-variable-p symbol buffer))
                           (condition-case nil
                               (buffer-local-value symbol buffer)
                             (void-variable emacs-as-harness--no-value)))
                          ((default-boundp symbol) (default-value symbol))
                          (t emacs-as-harness--no-value))))
         (hidden (lambda (outer)
                   (and (or (not buffer) (local-variable-p symbol buffer))
                        (not (eql outer (funcall current))))))
         (old (emacs-as-harness--outside-value symbol buffer))
         (in-use (format "%s is in use by a running command" target))
         (marks (emacs-as-harness--marks symbol))
         (made nil))
    (when (funcall hidden old)
      (error "%s" in-use))
    (unwind-protect
        (with-temp-buffer
          (with-current-buffer (or buffer (current-buffer))
            (cond (away (unless (eq value emacs-as-harness--no-value)
                          (set symbol value)))
                  ((eq value emacs-as-harness--no-value) (makunbound symbol))
                  (buffer (eval `(setopt-local ,symbol ',value) t))
                  (t (customize-set-variable symbol value))))
          (when (and (eql old (emacs-as-harness--outside-value symbol buffer))
                     (funcall hidden old))
            (if buffer
                (with-current-buffer buffer (set symbol old))
              (set-default symbol old))
            (error "%s" in-use))
          (when away
            (with-current-buffer buffer (kill-local-variable symbol)))
          (setq made t))
      (unless made
        (emacs-as-harness--put-marks symbol marks)))))

; IO-150: The form that declares a Tool, Each field: function
; IO-108: Arguments and results of the Tools that change Emacs, the paragraph on the writer, and Each field: buffer and content
; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Example 1
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; UC-64: Let a model change the running Emacs, Extensions 3b and 3c
; BR-30: Undoing a change keeps what was changed after it, Rule and Examples 1 and 2
; IO-153: What an Extension can do with a Conversation, Each field: no-change
; Describing the running Emacs from Emacs Lisp, Setting a variable back as Customize does leaves marks of its own
; Describing the running Emacs from Emacs Lisp, Setting a user option in one Buffer
(defun emacs-as-harness--set-variable (_context arguments give)
  "Set the variable of ARGUMENTS, and give its value before and after.
Return a function that undoes the change, and returns (changed . VALUE) where
the value is no longer the one left, or is not the one before once set back,
\(undone . VALUE), each with the text of the value then, or (no-change) where
the Buffer it was made in is killed.
It signals an error where the value cannot be set back."
  (pcase-let* ((`(,symbol ,value ,buffer) (emacs-as-harness--variable-change arguments))
               (target (plist-get arguments :target))
               (own (lambda () (and buffer (local-variable-p symbol buffer))))
               (before (emacs-as-harness--value-text symbol buffer))
               (had (funcall own))
               (old (emacs-as-harness--outside-value symbol buffer))
               (marks (emacs-as-harness--marks symbol)))
    (emacs-as-harness--put-variable symbol value target buffer)
    (let ((after (emacs-as-harness--value-text symbol buffer))
          (has (funcall own))
          (left (emacs-as-harness--marks symbol)))
      (funcall give (list 'result (format "%s → %s" before after)))
      (lambda ()
        (if (and buffer (not (buffer-live-p buffer)))
            ; IO-153: What an Extension can do with a Conversation, Each field: no-change
            (list 'no-change)
          (let ((now (emacs-as-harness--value-text symbol buffer))
                (away (and buffer (not had))))
            (if (not (and (equal now after) (eq has (funcall own))))
                (cons 'changed now)
              ; BR-30: Undoing a change keeps what was changed after it, Rule
              ; Describing the running Emacs from Emacs Lisp, Saving an option leaves its theme-value as setting it did
              (let ((found (emacs-as-harness--marks symbol)))
                (emacs-as-harness--put-variable
                 symbol (if away (emacs-as-harness--outside-value symbol) old)
                 target buffer away)
                (setq now (emacs-as-harness--value-text symbol buffer))
                ; IO-153: What an Extension can do with a Conversation, Each field: undone and changed
                (if (if away (funcall own) (not (equal now before)))
                    (progn
                      (emacs-as-harness--put-marks symbol found)
                      (cons 'changed now))
                  (when (equal found left)
                    (emacs-as-harness--put-marks symbol marks))
                  (cons 'undone now))))))))))

; IO-108: Arguments and results of the Tools that change Emacs, Format, and Each field: description, target, value, and buffer
(emacs-as-harness-define-tool "set_variable"
  :description "Set an Emacs variable"
  :parameters '(("target" :type string :description "Name of the variable")
                ("value" :type string
                 :description "Value, as Emacs Lisp data that is read and not evaluated")
                ("buffer" :type string
                 :description "Name of the Buffer to set it in; the default value is set where left out"
                 :optional t))
  :effect 'changes-emacs
  :function #'emacs-as-harness--set-variable)

; IO-108: Arguments and results of the Tools that change Emacs, the paragraph on the writer
; UC-112: Have a model write an Extension of one file, Main success scenario steps 1 to 3
(defconst emacs-as-harness--changing-tools
  '((emacs-as-harness--set-variable emacs-as-harness--check-variable
                                    emacs-as-harness--shown-variable)
    (emacs-as-harness--bind-key emacs-as-harness--check-key
                                emacs-as-harness--shown-key)
    (emacs-as-harness--load-extension emacs-as-harness--check-load
                                      identity
                                      emacs-as-harness--try-load
                                      emacs-as-harness--shown-redefines))
  "The functions of the harness's own Tools that change Emacs, each with the
function that checks its request and gives what is there now, the one that
gives its arguments as they are shown, and where the request is tried before
the user is asked, the one that tries it and the one that names what it
redefines")

; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
; Describing the running Emacs from Emacs Lisp, Binding a key in a keymap, and taking the binding away again
(defun emacs-as-harness--key-text (keymap key)
  "The text of what KEY is bound to in KEYMAP or its parents"
  (let ((there (and keymap (lookup-key keymap key))))
    (cond ((or (null there) (integerp there)) "unbound")
          ((keymapp there) "a prefix of other keys")
          ((symbolp there) (with-temp-buffer (emacs-as-harness--print-value there)))
          (t "unnamed function"))))

; Describing the running Emacs from Emacs Lisp, What define-key writes in a keymap with a parent or a composed one
(defun emacs-as-harness--own-lookup (keymap key)
  "What KEY is bound to in KEYMAP, its parent left out"
  (let ((parent (keymap-parent keymap)))
    (unwind-protect
        (progn (set-keymap-parent keymap nil)
               (lookup-key keymap key))
      (set-keymap-parent keymap parent))))

; Describing the running Emacs from Emacs Lisp, What define-key writes in a keymap with a parent or a composed one
(defun emacs-as-harness--members (keymap)
  "KEYMAP and the keymaps it is composed of, or nil where it is no keymap"
  (when (keymapp keymap)
    (let* ((map (indirect-function keymap))
           (tail (cdr-safe map))
           (found (list map)))
      (while (and (consp tail) (not (eq (car tail) 'keymap)))
        (setq found (append found (emacs-as-harness--members (car tail)))
              tail (cdr tail)))
      found)))

; Describing the running Emacs from Emacs Lisp, What define-key writes in a keymap with a parent or a composed one
(defun emacs-as-harness--own-entry (keymap key)
  "A list of what KEYMAP itself holds for KEY, or nil where it holds nothing"
  (let* ((last (1- (length key)))
         (event (aref key last))
         (map (emacs-as-harness--own-lookup keymap (seq-take key last)))
         (found nil))
    (when (keymapp map)
      (setq map (indirect-function map))
      (while (keymapp (car-safe (cdr map)))
        (setq map (indirect-function (cadr map))))
      (map-keymap-internal
       (lambda (there binding)
         (when (or (equal there event)
                   (and (consp there) (integerp event) (<= (car there) event (cdr there))))
           (setq found (list binding))))
       map))
    found))

; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule
(defconst emacs-as-harness--translating-keymaps
  '(key-translation-map input-decode-map local-function-key-map function-key-map
    query-replace-map multi-query-replace-map y-or-n-p-map special-event-map)
  "The eight keymaps of Emacs's a model may not bind a key in")

; Describing the running Emacs from Emacs Lisp, Which keymaps the ones Emacs reads answers and keys from inherit from, and how a keyboard macro is told apart
(defun emacs-as-harness--ancestry (keymap)
  "KEYMAP, the keymaps it is composed of, and all they inherit from"
  (mapcan (lambda (map)
            (cons map (emacs-as-harness--ancestry (keymap-parent map))))
          (emacs-as-harness--members keymap)))

; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule and Examples 4, 7, and 13
(defun emacs-as-harness--protected-keymaps ()
  "The keymaps a model may not bind a key in"
  (let ((maps (mapcan (lambda (symbol)
                        (emacs-as-harness--ancestry (default-toplevel-value symbol)))
                      emacs-as-harness--translating-keymaps)))
    (mapatoms (lambda (symbol)
                (when (and (string-prefix-p "emacs-as-harness-" (symbol-name symbol))
                           (default-boundp symbol)
                           (keymapp (default-toplevel-value symbol)))
                  (push (default-toplevel-value symbol) maps))))
    (mapcar #'indirect-function maps)))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: keymap and error
; Describing the running Emacs from Emacs Lisp, Loading the library behind a keymap, by the keymap's name
(defun emacs-as-harness--named-keymap (name)
  "The keymap the variable NAME holds outside every `let', loaded first where
Emacs autoloads it; nil where it holds none"
  (let ((symbol (intern-soft name)))
    (unless (or (string-prefix-p "emacs-as-harness-" name)
                (and symbol (default-boundp symbol)))
      (when-let* ((loader (seq-find (lambda (of) (and of (autoloadp (symbol-function of))))
                                    (list symbol
                                          (intern-soft (string-remove-suffix "-map" name))))))
        (autoload-do-load (symbol-function loader) loader)
        (setq symbol (intern-soft name))))
    (let ((value (and symbol (default-boundp symbol) (default-toplevel-value symbol))))
      (when (keymapp value)
        (when (symbolp value)
          (autoload-do-load (symbol-function value) value))
        (indirect-function value)))))

; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule and Examples 9 and 10
(defun emacs-as-harness--answers-p (command)
  "Whether COMMAND is one that answers a question in a view, by any of its names"
  (memq (indirect-function command)
        (mapcar #'indirect-function
                '(emacs-as-harness-views-send emacs-as-harness-views-refuse-or-stop))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: key, command, keymap, and error
; BR-49: A request to a Tool is checked whole before the user is asked, Rule and Example 3
; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Describing the running Emacs from Emacs Lisp, Binding a key in a keymap, and taking the binding away again
; Describing the running Emacs from Emacs Lisp, A remap entry binds every key that runs a command
; Describing the running Emacs from Emacs Lisp, Shorthands of the current Buffer change what a name reads as
(defun emacs-as-harness--key-change (arguments)
  "The keymap, key, and command ARGUMENTS name, all checked"
  (with-temp-buffer
    (let* ((text (plist-get arguments :key))
           (name (plist-get arguments :command))
           (map-name (or (plist-get arguments :keymap) "global-map"))
           (key (and (key-valid-p text) (key-parse text))))
      (unless key
        (error "%s is not a key sequence" text))
      ; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule and Example 8
      ; BR-49: A request to a Tool is checked whole before the user is asked, Rule
      (when (or (equal key [?\C-g])
                (seq-some (lambda (event) (memq event '(t remap keymap))) key))
        (error "%s cannot be bound" text))
      ; Describing the running Emacs from Emacs Lisp, What define-key writes in a keymap with a parent or a composed one
      (setq key (vconcat (mapcan (lambda (event)
                                   (if (and (integerp event) (/= 0 (logand event ?\M-\0)))
                                       (list meta-prefix-char (logxor event ?\M-\0))
                                     (list event)))
                                 key)))
      ; IO-108: Arguments and results of the Tools that change Emacs, Each field: keymap
      (let* ((keymap (emacs-as-harness--named-keymap map-name))
             (command (intern-soft name)))
        (unless (commandp command)
          (error "no command %s" name))
        (when (emacs-as-harness--answers-p command)
          (error "%s cannot be bound" name))
        (unless keymap
          (error "no keymap %s" map-name))
        ; IO-108: Arguments and results of the Tools that change Emacs, Each field: key
        (lookup-key keymap key)
        ; BR-84: A model sets only simple user options, and none that protects the user or is the harness's own, Rule and Examples 4 and 7
        (let ((protected (emacs-as-harness--protected-keymaps)))
          (when (cl-loop for n below (length key)
                         thereis (seq-some
                                  (lambda (map) (memq map protected))
                                  (emacs-as-harness--members
                                   (emacs-as-harness--own-lookup keymap (seq-take key n)))))
            (error "%s cannot be changed" map-name)))
        ; IO-108: Arguments and results of the Tools that change Emacs, Each field: key and error
        (cl-loop for n from 1 below (length key)
                 for shorter = (seq-take key n)
                 for there = (lookup-key keymap shorter)
                 unless (or (null there) (integerp there) (keymapp there))
                 do (error "%s begins with %s, which runs %s" text (key-description shorter)
                           (emacs-as-harness--key-text keymap shorter)))
        (when (keymapp (lookup-key keymap key))
          (error "%s is a prefix of other keys" text))
        (list keymap key command)))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
; UC-64: Let a model change the running Emacs, Main success scenario step 2
; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
(defun emacs-as-harness--check-key (arguments &optional new)
  "Check ARGUMENTS of bind_key; give the text of what the key is bound to now.
With NEW, it is a fault where the key runs the command already."
  (pcase-let ((`(,keymap ,key ,command) (emacs-as-harness--key-change arguments)))
    (when (and new (eq (lookup-key keymap key) command))
      (error "%s is already %s" (plist-get arguments :key) command))
    (emacs-as-harness--key-text keymap key)))

; UL-13: Approval, definition
; IO-108: Arguments and results of the Tools that change Emacs, Each field: key, command, and keymap
(defun emacs-as-harness--shown-key (arguments)
  "ARGUMENTS of bind_key, checked, as they are shown"
  (with-temp-buffer
    (cl-loop for (name value) on arguments by #'cddr
             nconc (list name
                         (if (eq name :key)
                             (emacs-as-harness-escape-unseen (key-description (key-parse value)))
                           (emacs-as-harness--print-value (intern-soft value)))))))

; BR-30: Undoing a change keeps what was changed after it, Rule and Example 1
; IO-153: What an Extension can do with a Conversation, Each field: undone
(defvar emacs-as-harness--made-prefixes nil
  "The prefixes that bind_key made and has not taken away, each as
\(MAP . HELD): the keymap it made there, and what `emacs-as-harness--own-entry'
gave of the place before.")

; BR-30: Undoing a change keeps what was changed after it, Rule and Example 1
; Describing the running Emacs from Emacs Lisp, Binding a key in a keymap, and taking the binding away again
(defun emacs-as-harness--remove-made-prefixes (keymap key prefixes)
  "Take away each prefix of KEY in KEYMAP that is empty now and is one of PREFIXES.
Those are as `emacs-as-harness--made-prefixes' holds them."
  (cl-loop for n from (1- (length key)) downto 1
           for prefix = (seq-take key n)
           for there = (emacs-as-harness--own-lookup keymap prefix)
           for made = (assq there prefixes)
           when (and made (equal there '(keymap)))
           do (define-key keymap prefix nil t)
           (when (cdr made)
             (define-key keymap prefix (cadr made)))
           (setq emacs-as-harness--made-prefixes
                 (delq made emacs-as-harness--made-prefixes))))

; IO-150: The form that declares a Tool, Each field: function
; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
; BR-28: An Approval covers one exact change, Rule
; BR-30: Undoing a change keeps what was changed after it, Rule and Examples 1 and 2
; UC-64: Let a model change the running Emacs, Extension 3b
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Describing the running Emacs from Emacs Lisp, Binding a key in a keymap, and taking the binding away again
; Describing the running Emacs from Emacs Lisp, What define-key writes in a keymap with a parent or a composed one
(defun emacs-as-harness--bind-key (_context arguments give)
  "Bind the key of ARGUMENTS, and give what it was bound to before and after.
Return a function that undoes the change in the keymap its variable holds then,
and returns (changed . TEXT) where the key does not run the command there, or
is not as it was once it is put back, or (undone . TEXT), each with the text of
what is there then."
  (pcase-let* ((`(,keymap ,key ,command) (emacs-as-harness--key-change arguments))
               (name (or (plist-get arguments :keymap) "global-map"))
               (before (emacs-as-harness--key-text keymap key))
               (held (emacs-as-harness--own-entry keymap key))
               (new (cl-loop for n from 1 below (length key)
                             for prefix = (seq-take key n)
                             unless (keymapp (emacs-as-harness--own-lookup keymap prefix))
                             collect (cons prefix (emacs-as-harness--own-entry keymap prefix))))
               (made nil))
    (define-key keymap key command)
    (setq made (mapcar (lambda (place)
                         (cons (emacs-as-harness--own-lookup keymap (car place)) (cdr place)))
                       new)
          emacs-as-harness--made-prefixes (append made emacs-as-harness--made-prefixes))
    (funcall give (list 'result (format "%s → %s" before
                                        (emacs-as-harness--key-text keymap key))))
    (lambda ()
      ; BR-30: Undoing a change keeps what was changed after it, Rule and Example 2
      ; IO-153: What an Extension can do with a Conversation, Each field: undone and changed
      (let ((now-map (with-temp-buffer (emacs-as-harness--named-keymap name))))
        (if (not (and now-map (eq (emacs-as-harness--own-lookup now-map key) command)))
            (cons 'changed (emacs-as-harness--key-text now-map key))
          (define-key now-map key nil t)
          (when held
            (define-key now-map key (car held)))
          (emacs-as-harness--remove-made-prefixes
           now-map key
           ; BR-30: Undoing a change keeps what was changed after it, Rule and Example 1
           (append (unless (eq now-map keymap)
                     (mapcar (lambda (place)
                               (cons (emacs-as-harness--own-lookup now-map (car place))
                                     (cdr place)))
                             new))
                   emacs-as-harness--made-prefixes))
          (let ((now (emacs-as-harness--key-text now-map key)))
            (cons (if (equal now before) 'undone 'changed) now)))))))

; IO-108: Arguments and results of the Tools that change Emacs, Format, and Each field: description, key, command, and keymap
; UC-64: Let a model change the running Emacs, Main success scenario step 1 and Extension 1a
(emacs-as-harness-define-tool "bind_key"
  :description "Bind a key to an Emacs command"
  :parameters '(("key" :type string :description "Key sequence, such as C-c q")
                ("command" :type string :description "Name of the command")
                ("keymap" :type string
                 :description "Name of the variable that holds the keymap; global-map where left out"
                 :optional t))
  :effect 'changes-emacs
  :function #'emacs-as-harness--bind-key)

; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
(defun emacs-as-harness--extension-error (words)
  "WORDS, no more of them than a model gets of an error"
  (substring words 0 (min 2000 (length words))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
; UI-134: The reply once an Extension is loaded, or not, cases 5 and 6
(defun emacs-as-harness--cannot-try (words)
  "The error of a try that Emacs or bubblewrap says WORDS of"
  (emacs-as-harness--extension-error
   (concat "cannot try an Extension: " (emacs-as-harness--unicode words))))

; IO-154: Where the user's Extensions are kept, Format
(defun emacs-as-harness--extension-file (name)
  "The path of the kept file of the Extension NAME"
  (expand-file-name (concat emacs-as-harness--kept-directory "extensions/" name "/" name ".el")))

; IO-154: Where the user's Extensions are kept, Format
(defun emacs-as-harness--approved-file (name)
  "The path of the approved text of the Extension NAME"
  (expand-file-name (concat emacs-as-harness--kept-directory "approved/" name ".el")))

; IO-154: Where the user's Extensions are kept, Each field: approved
(defun emacs-as-harness--approved-text (name)
  "The text of the Extension NAME the user last approved, or nil"
  (condition-case nil
      (emacs-as-harness--file-text (emacs-as-harness--approved-file name))
    (file-missing nil)))

; IO-154: Where the user's Extensions are kept, Each field: approved
(defun emacs-as-harness--keep-approved (name text)
  "Keep TEXT as what the user last approved of the Extension NAME"
  (let ((file (emacs-as-harness--approved-file name)))
    (make-directory (file-name-directory file) t)
    (emacs-as-harness--write-text text file)))

; UI-134: The reply once an Extension is loaded, or not, cases 15 and 16
(define-error 'emacs-as-harness-unapproved "")

; UI-134: The reply once an Extension is loaded, or not, case 16
(defun emacs-as-harness--unapproved-words (name)
  "The words that say the file of the Extension NAME is not approved"
  (format "%s's file is not the text you last approved" name))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: name
(defun emacs-as-harness--extension-name-p (name)
  "Whether NAME has the form of an Extension's name"
  (let ((case-fold-search nil))
    (string-match-p "\\`[a-z][a-z0-9-]*\\'" name)))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: name, text, and error
; IO-154: Where the user's Extensions are kept, Format
; ADR-12: Evaluate a model's Emacs Lisp in a separate Emacs, Decision
(defun emacs-as-harness--check-extension (name text)
  "Signal the first fault of NAME and TEXT as an Extension's"
  (unless (emacs-as-harness--extension-name-p name)
    (error "%s" (emacs-as-harness--extension-error
                 (format "%s is not a name for an Extension" name))))
  ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
  (when (and (not (file-exists-p (emacs-as-harness--approved-file name)))
             (not (assoc (emacs-as-harness--extension-file name) load-history))
             (or (featurep (intern-soft name))
                 ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
                 ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
                 (and (locate-library name)
                      (let ((own (file-name-directory (emacs-as-harness--extension-file name))))
                        (locate-library name nil (seq-remove
                                                  (lambda (directory)
                                                    (file-equal-p (or directory default-directory) own))
                                                  load-path))))))
    (error "%s is the name of a library Emacs has" name))
  (when (< 20000 (length text))
    (error "text is longer than 20000 characters")))

; IO-96: What the separate Emacs that tries an Extension can see, the paragraph on the writer
(defvar emacs-as-harness--try-seconds 30
  "Seconds after which a try is ended")

; IO-96: What the separate Emacs that tries an Extension can see, the paragraph on the writer
(defconst emacs-as-harness--try-output 100000
  "Characters a try may print before it is ended")

; IO-96: What the separate Emacs that tries an Extension can see, Each field: libraries and harness
(defconst emacs-as-harness--directory
  (file-name-directory
   (file-truename (expand-file-name "emacs-as-harness-try.el"
                                    (file-name-directory (macroexp-file-name)))))
  "The harness's own directory")

; IO-96: What the separate Emacs that tries an Extension can see, Each field: libraries
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; DD-22: Session storage root defcustom, SessionStorageRoot doc comment
; Confined commands and a separate Emacs, Which directories of load-path are safe to show
(defun emacs-as-harness--try-libraries ()
  "The directories the separate Emacs may read as libraries, by their true names"
  (let* ((file-name-handler-alist nil)
         (in (lambda (path directory)
               (string-prefix-p (file-name-as-directory directory)
                                (file-name-as-directory path))))
         (sessions (file-truename (emacs-as-harness--session-root)))
         (kept (append (list (file-truename "~") sessions "/tmp" "/run" "/home" "/proc" "/dev"
                             ; IO-96: What the separate Emacs that tries an Extension can see, Each field: libraries
                             (file-truename emacs-as-harness--kept-directory))
                       (emacs-as-harness--password-files))))
    (seq-remove
     (lambda (directory)
       (or (string-search ":" directory)
           (funcall in directory sessions)
           (seq-some (lambda (path) (funcall in path directory)) kept)))
     (delete-dups
      (cl-loop for directory in (cons emacs-as-harness--directory load-path)
               when (and (stringp directory)
                         (file-name-absolute-p directory)
                         (file-directory-p directory))
               collect (directory-file-name (file-truename directory)))))))

; IO-154: Where the user's Extensions are kept, Each field: guide and given, and the paragraph on the writer
; BR-17: User source state changes only by a change the user approved, Rule
(defun emacs-as-harness--write-text (text file)
  "Write TEXT to FILE as utf-8-unix, whole or not at all"
  (with-temp-buffer
    (insert text)
    (let ((coding-system-for-write 'utf-8-unix))
      (emacs-as-harness--replace-file file))))

; IO-154: Where the user's Extensions are kept, Each field: guide
; BR-17: User source state changes only by a change the user approved, Rule
(defun emacs-as-harness--guide-unstaged-p (root brought)
  "Whether the index of ROOT holds no text of the guide but HEAD's or BROUGHT"
  (or (eql 0 (car (emacs-as-harness--run-git root nil "diff" "--cached" "--quiet" "--" "AGENTS.md")))
      (equal brought (cadr (emacs-as-harness--run-git root nil "cat-file" "blob" ":AGENTS.md")))))

; UC-116: Merge a Worktree's changes into the project, Extension 3c
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness--under-way (root)
  "The Git command that is not finished in ROOT, or nil"
  (emacs-as-harness--call-as-git root nil (lambda () (car (vc-git--cmds-in-progress)))))

; Git snapshots of a working tree, What says that a file's text is committed
(defun emacs-as-harness--head-holds-p (root path file)
  "Whether HEAD of ROOT has at PATH what Git would keep there of the text of FILE"
  (let ((head (emacs-as-harness--run-git root nil "rev-parse" "-q" "--verify"
                                         (concat "HEAD:./" path)))
        (kept (emacs-as-harness--run-git root nil "hash-object" (concat "--path=" path)
                                         "--" file)))
    (and (eql 0 (car kept)) (equal (cadr head) (cadr kept)))))

; IO-154: Where the user's Extensions are kept, Each field: guide and given
; UC-114: Install the harness, Extension 1a
; ADR-10: Let the harness, not a model's command, write to Git, Decision
; BR-17: User source state changes only by a change the user approved, Rule
(defun emacs-as-harness--update-guide (root given)
  "Where GIVEN does not hold the text the harness brings, and the guide in ROOT is
that text or the one in GIVEN, make it that text, commit it alone, and write it
to GIVEN"
  ; IO-154: Where the user's Extensions are kept, Each field: guide
  (ignore-errors
    (let* ((guide (concat root "AGENTS.md"))
           (brought (concat emacs-as-harness--directory "extensions-guide.md"))
           (old (and (not (file-symlink-p guide))
                     (emacs-as-harness--file-text guide)))
           (new (emacs-as-harness--file-text brought))
           (last (and old (emacs-as-harness--file-text given)))
           (done nil))
      (when (and old
                 (not (equal last new))
                 ; IO-154: Where the user's Extensions are kept, Each field: given
                 (member old (list last new))
                 ; UC-116: Merge a Worktree's changes into the project, Extension 3c
                 (not (emacs-as-harness--under-way root))
                 (emacs-as-harness--guide-unstaged-p root new)
                 ; BR-73: A Buffer that visits a file the model edits shows the new text, Rule and Example 2
                 ; UC-116: Merge a Worktree's changes into the project, Extension 3b
                 (not (find-buffer-visiting guide #'buffer-modified-p))
                 ; BR-17: User source state changes only by a change the user approved, Rule
                 (equal old (emacs-as-harness--file-text guide)))
        (unwind-protect
            (progn
              (unless (equal old new)
                (emacs-as-harness--write-text new guide))
              (emacs-as-harness--commit-path "AGENTS.md" "guide" new)
              ; IO-154: Where the user's Extensions are kept, Each field: given
              (unless (and (emacs-as-harness--head-holds-p root "AGENTS.md" brought)
                           (equal new (emacs-as-harness--file-text guide)))
                (error "not committed"))
              (let ((inhibit-quit t))
                (emacs-as-harness--write-text new given)
                (setq done t)))
          (unless done
            (let ((inhibit-quit t))
              (ignore-errors
                ; BR-17: User source state changes only by a change the user approved, Rule
                (when (and (not (equal old new))
                           (equal new (emacs-as-harness--file-text guide))
                           (not (emacs-as-harness--head-holds-p root "AGENTS.md" brought)))
                  (emacs-as-harness--write-text old guide)))
              (ignore-errors
                (emacs-as-harness--git root nil "reset" "-q" "--" "AGENTS.md")))))))))

; IO-154: Where the user's Extensions are kept, Format, Each field: guide and given, and the paragraph on the writer
; UC-89: Have a model build an Extension, Main success scenario steps 1 and 2
; UC-114: Install the harness, Extension 1a
; ADR-10: Let the harness, not a model's command, write to Git, Decision
(defun emacs-as-harness--extensions-project ()
  "Make the Project of the Extensions where there is none, bring its guide up to
date, and return its root"
  (let* ((root (expand-file-name (concat emacs-as-harness--kept-directory "extensions/")))
         (guide (concat root "AGENTS.md"))
         (given (expand-file-name
                 (concat emacs-as-harness--kept-directory "extensions-guide.md"))))
    (make-directory root t)
    ; IO-154: Where the user's Extensions are kept, Each field: guide and given
    (unless (or (file-exists-p guide) (file-symlink-p guide))
      (let ((text (emacs-as-harness--file-text
                   (concat emacs-as-harness--directory "extensions-guide.md"))))
        (emacs-as-harness--write-text text given)
        (emacs-as-harness--write-text text guide)))
    ; Git snapshots of a working tree, What Git takes for a repository and its working tree
    (unless (emacs-as-harness--head root)
      (emacs-as-harness--git root nil "init" "-q" "--template=")
      (emacs-as-harness--git root nil "add" "-A")
      (emacs-as-harness--git root nil "commit" "-q" "--no-gpg-sign" "-m" "extensions"))
    (emacs-as-harness--update-guide root given)
    root))

; IO-154: Where the user's Extensions are kept, the paragraph on the writer
; ADR-10: Let the harness, not a model's command, write to Git, Decision
; Git snapshots of a working tree, Committing one file of a repository that has other changes
; UI-134: The reply once an Extension is loaded, or not, case 18
; BR-17: User source state changes only by a change the user approved, Rule and Example 3
(defun emacs-as-harness--commit-path (path message &optional text)
  "Commit PATH of the Project of the Extensions with MESSAGE, and nothing else.
With TEXT, signal in place of committing where PATH no longer holds it."
  (let ((root (expand-file-name (concat emacs-as-harness--kept-directory "extensions/"))))
    ; UI-134: The reply once an Extension is loaded, or not, case 18
    (when-let* ((begun (emacs-as-harness--under-way root)))
      (error "finish or abort the %s in the Project of your Extensions first" begun))
    (emacs-as-harness--git root nil "add" "--" path)
    ; Git snapshots of a working tree, Committing one file of a repository that has other changes
    (unless (string-empty-p (emacs-as-harness--git root nil "status" "--porcelain" "--" path))
      ; BR-17: User source state changes only by a change the user approved, Rule
      (unless (or (not text) (equal text (emacs-as-harness--file-text (concat root path))))
        (error "changed meanwhile"))
      (emacs-as-harness--git root nil "commit" "-q" "--no-gpg-sign" "-m" message "--" path))))

; IO-154: Where the user's Extensions are kept, the paragraph on the writer
; BR-17: User source state changes only by a change the user approved, Rule and Example 3
(defun emacs-as-harness--commit-extension (name)
  "Commit the kept file of the Extension NAME, and nothing else"
  (emacs-as-harness--commit-path (concat name "/" name ".el") name))

; BR-17: User source state changes only by a change the user approved, Rule
; IO-154: Where the user's Extensions are kept, the paragraph on the writer
(defun emacs-as-harness--commit-edit (name text)
  "Commit the user's edit of the kept file of NAME, before TEXT is written over it.
Signal where that file holds an edit that cannot be committed."
  (let ((root (expand-file-name (concat emacs-as-harness--kept-directory "extensions/")))
        (path (concat name "/" name ".el"))
        (file (emacs-as-harness--extension-file name)))
    ; BR-17: User source state changes only by a change the user approved, Rule
    (when (and (file-exists-p file)
               (not (member (emacs-as-harness--file-text file)
                            (list (emacs-as-harness--approved-text name) text))))
      (condition-case nil
          (progn
            (emacs-as-harness--extensions-project)
            (emacs-as-harness--commit-extension name)
            ; Git snapshots of a working tree, What says that a file's text is committed
            (unless (emacs-as-harness--head-holds-p root path path)
              (error "not committed")))
        (error (error "its file has changes that could not be committed"))))))

; IO-154: Where the user's Extensions are kept, Format
(defun emacs-as-harness--loaded-extensions ()
  "The names of the Extensions whose kept files this Emacs has loaded"
  (cl-loop for (loaded) in load-history
           for name = (and (stringp loaded) (file-name-base loaded))
           when (and name (equal loaded (emacs-as-harness--extension-file name)))
           collect name))

; IO-95: What a Confined command can see, Format and Each field: system
; BR-77: No command runs unconfined without the user's approval, Rule
(defun emacs-as-harness--bwrap ()
  "The bwrap program, or nil"
  (let ((default-directory "/")
        (exec-path (default-value 'exec-path)))
    (executable-find "bwrap")))

; ADR-26: Confine commands with bubblewrap, Decision
(defun emacs-as-harness--confined-binds ()
  "The arguments of bwrap that every Confined command begins with"
  (append
   (list "--unshare-all" "--die-with-parent" "--new-session" "--clearenv"
         "--proc" "/proc" "--dev" "/dev")
   (cl-loop for directory in '("/gnu/store" "/nix/store" "/usr" "/bin" "/sbin" "/lib" "/lib64")
            when (file-directory-p directory)
            append (list "--ro-bind" directory directory))
   (list "--tmpfs" "/tmp" "--tmpfs" "/run" "--tmpfs" "/home")))

; IO-95: What a Confined command can see, the paragraph on the writer
(defun emacs-as-harness--confined-path ()
  "The arguments of bwrap that give a Confined command PATH"
  (list "--setenv" "PATH" (mapconcat #'file-truename
                                     (split-string (or (getenv "PATH") "") ":" t)
                                     ":")))

; IO-96: What the separate Emacs that tries an Extension can see, Each field: libraries and variables
; IO-95: What a Confined command can see, Each field: readable and variables
; IO-154: Where the user's Extensions are kept, Format
; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
; Confined commands and a separate Emacs, One file of a directory, shown alone inside bubblewrap
; Confined commands and a separate Emacs, A separate Emacs sees neither the harness nor the user's packages, unless it is given them
(defun emacs-as-harness--libraries (&optional tried)
  "The arguments of bwrap that show the libraries, and their EMACSLOADPATH.
The kept file of the Extension TRIED is left out."
  (let ((libraries (emacs-as-harness--try-libraries))
         ; IO-96: What the separate Emacs that tries an Extension can see, Each field: libraries
         ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
         (extensions
          (cl-loop for name in (emacs-as-harness--loaded-extensions)
                   for loaded = (emacs-as-harness--extension-file name)
                   when (and (not (equal name tried))
                             ; Confined commands and a separate Emacs, One file of a directory, shown alone inside bubblewrap
                             (file-regular-p loaded))
                   collect loaded)))
    (cons (append
           (cl-loop for directory in libraries
                    append (list "--ro-bind" directory directory))
           (cl-loop for kept in extensions
                    append (list "--ro-bind" kept kept)))
          (concat (string-join (append libraries
                                       (mapcar (lambda (kept)
                                                 (directory-file-name (file-name-directory kept)))
                                               extensions))
                               ":")
                  ":"))))

; IO-96: What the separate Emacs that tries an Extension can see, Format and Each field
(defun emacs-as-harness--try-arguments (file)
  "The arguments of bwrap that try FILE"
  (let* ((file-name-handler-alist nil)
         (libraries (emacs-as-harness--libraries (file-name-base file)))
         (inside (concat "/tmp/" (file-name-nondirectory file))))
    (append
     (emacs-as-harness--confined-binds)
     (car libraries)
     (list "--ro-bind" file inside
           "--setenv" "EMACSLOADPATH" (cdr libraries))
     (emacs-as-harness--confined-path)
     (list "--chdir" "/tmp"
           (file-truename (expand-file-name invocation-name invocation-directory))
           "-Q" "--batch"
           "-l" (file-truename (expand-file-name "emacs-as-harness-try.el"
                                                 emacs-as-harness--directory))
           "-l" inside))))

; UC-112: Have a model write an Extension of one file, Extension 2b
; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
; IO-96: What the separate Emacs that tries an Extension can see, the paragraph on the writer
; UI-134: The reply once an Extension is loaded, or not, cases 5 and 6
; Confined commands and a separate Emacs, What a text can print that a try reads
; Confined commands and a separate Emacs, Where a batch Emacs says what failed
; BR-66: The user is told what an Extension redefines, Rule
(defun emacs-as-harness--try-outcome (name nonce late output event)
  "Why the try of NAME that gave OUTPUT did not load it, or its two lists of names"
  (let* ((line (car (last (seq-filter (lambda (line) (string-prefix-p nonce line))
                                      (split-string output "\n")))))
         (said (and line
                    (ignore-errors
                      (json-parse-string
                       (decode-coding-string (substring line (length nonce)) 'utf-8)
                       :array-type 'list :null-object nil :false-object nil))))
         (field (lambda (key) (and (hash-table-p said) (gethash key said))))
         (names (lambda (key)
                  (let ((given (funcall field key)))
                    (and (proper-list-p given) (seq-filter #'stringp given))))))
    (cond (late (format "%s did not load in %s seconds" name emacs-as-harness--try-seconds))
          ((stringp (funcall field "error"))
           (emacs-as-harness--extension-error (funcall field "error")))
          ((funcall field "provided")
           (list :changed (funcall names "changed") :defined (funcall names "defined")))
          ((or said (string-search (concat "\n" nonce "loading\n") output))
           (format "text does not provide %s" name))
          ((string-prefix-p "bwrap: " output)
           (emacs-as-harness--cannot-try
            (decode-coding-string (car (split-string output "\n")) 'utf-8)))
          (t (let* ((lines (split-string (decode-coding-string output 'utf-8)
                                        "\n" t "[ \t\r]+"))
                    (trace (seq-position lines "Error: "
                                         (lambda (line start) (string-prefix-p start line)))))
               (emacs-as-harness--cannot-try
                (or (cadr (member "debug-early-backtrace...done" lines))
                    (car (last (if trace (seq-take lines trace) lines)))
                    (string-trim event))))))))

; UL-17: Confined command
; IO-96: What the separate Emacs that tries an Extension can see, Format
; Confined commands and a separate Emacs, A shell closes the descriptors before bubblewrap is started
(defconst emacs-as-harness--try-shell
  "for f in /proc/self/fd/*; do
  n=${f##*/}
  case $n in
    [012]) ;;
    ?) eval \"exec $n>&-\" ;;
    *) [ -z \"$BASH_VERSION\" ] || eval \"exec $n>&-\" ;;
  esac
done
[ -e /proc/self/fd/0 ] || exit 1
for f in /proc/self/fd/*; do
  case ${f##*/} in [012]) ;; *) [ ! -e \"$f\" ] || exit 1 ;; esac
done
unset PWD OLDPWD
exec \"$@\""
  "Script that runs its arguments with no descriptor above 2 open, or ends")

; ADR-26: Confine commands with bubblewrap, Decision
; BR-99: A provider's key goes to that provider alone, Rule
; Confined commands and a separate Emacs, bubblewrap keeps the environment it was started with, where a program inside can read it
; Confined commands and a separate Emacs, A shell closes the descriptors before bubblewrap is started
(defun emacs-as-harness--start-confined (name program arguments filter sentinel)
  "Start the bwrap PROGRAM with ARGUMENTS as the process NAME, and return it.
FILTER and SENTINEL are its own."
  (let (; BR-77: No command runs unconfined without the user's approval, Rule
        (shell (let ((default-directory "/")
                     (exec-path (default-value 'exec-path)))
                 (or (executable-find "bash") "/bin/sh")))
        (process-environment nil)
        (file-name-handler-alist nil))
    (make-process
     :name name :buffer nil :noquery t :connection-type 'pipe :coding 'binary
     :command (append (list shell "-c" emacs-as-harness--try-shell "sh" program) arguments)
     :filter filter :sentinel sentinel)))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 1
; Git snapshots of a working tree, What Git's calls do that matters to filters
(defun emacs-as-harness--filter-settings (tree)
  "The settings Git needs inside bubblewrap in the Worktree TREE.
A list of (NAME . VALUE), or nil where no filter is named."
  (let ((values (make-hash-table :test #'equal))
        (filters nil)
        (settings nil))
    (dolist (entry (split-string (emacs-as-harness--git tree nil "config" "--list" "-z")
                                 "\0" t))
      (let ((end (string-search "\n" entry)))
        (puthash (substring entry 0 end)
                 (if end (substring entry (1+ end)) "true")
                 values)))
    (maphash (lambda (name value)
               (when (and (string-match
                           "\\`filter\\.\\(.*\\)\\.\\(?:clean\\|smudge\\|process\\)\\'" name)
                          (not (equal value "")))
                 (cl-pushnew (match-string 1 name) filters :test #'equal)))
             values)
    (when filters
      (dolist (filter filters)
        (cl-flet* ((name (kind) (format "filter.%s.%s" filter kind))
                   (given (kind)
                     (let ((value (gethash (name kind) values)))
                       (and (not (member value '(nil ""))) value))))
          (let ((clean (given "clean"))
                (smudge (given "smudge"))
                (process (given "process")))
            (unless process
              ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
              (setq clean (or clean "cat")
                    smudge (or smudge "cat")))
            (cl-loop for (kind value) in `(("clean" ,clean) ("smudge" ,smudge)
                                           ("process" ,process))
                     when value do (push (cons (name kind) value) settings))
            ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
            (push (cons (name "required") "true") settings))))
      (dolist (name '("core.autocrlf" "core.eol" "core.safecrlf" "core.filemode"
                      "core.symlinks" "core.ignorecase" "core.precomposeunicode"
                      "core.checkroundtripencoding" "core.sparsecheckout"
                      "core.sparsecheckoutcone" "index.sparse"))
        (when-let* ((value (gethash name values)))
          (push (cons name value) settings)))
      ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
      ; Confined commands and a separate Emacs, A partial clone's missing objects, inside bubblewrap
      (maphash (lambda (name value)
                 (when (string-match-p "\\`remote\\..*\\.promisor\\'" name)
                   (push (cons name value) settings)))
               values)
      (nreverse settings))))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
; Confined commands and a separate Emacs, Git inside sees none of the user's ignore and attributes files
(defun emacs-as-harness--user-files (tree temporary)
  "Copy into TEMPORARY the user's own ignore and attributes files, as in TREE.
Return the settings that name the copies."
  (let* ((default-directory (file-name-as-directory tree))
         (of-git (lambda (&rest arguments)
                   (pcase-let ((`(,status ,output ,_)
                                (apply #'emacs-as-harness--run-git tree nil arguments)))
                     (and (eql status 0)
                          (not (string-blank-p output))
                          (string-trim-right output "\n")))))
         (config (getenv "XDG_CONFIG_HOME")))
    (cl-loop
     for (name setting files)
     in (list (list "ignore" "core.excludesFile"
                    (list (or (funcall of-git "config" "--type=path" "--get"
                                       "core.excludesFile")
                              (expand-file-name
                               "git/ignore"
                               (if (member config '(nil "")) "~/.config" config)))))
              (list "attributes" "core.attributesFile"
                    (list (funcall of-git "var" "GIT_ATTR_SYSTEM")
                          (funcall of-git "var" "GIT_ATTR_GLOBAL"))))
     for copy = (expand-file-name name temporary)
     do (with-temp-buffer
          (set-buffer-multibyte nil)
          (dolist (file files)
            (when (and file (file-regular-p (expand-file-name file))
                       (file-readable-p (expand-file-name file)))
              (goto-char (point-max))
              (insert-file-contents-literally (expand-file-name file))
              (goto-char (point-max))
              (unless (or (bobp) (eq (char-before) ?\n))
                (insert ?\n))))
          (let ((coding-system-for-write 'no-conversion))
            (write-region nil nil copy nil 'silent)))
     collect (cons setting copy))))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
; ADR-26: Confine commands with bubblewrap, Decision
; DD-24: Command settings
; Confined commands and a separate Emacs, git add with a repository's filters, inside bubblewrap
; Confined commands and a separate Emacs, bubblewrap keeps the environment it was started with, where a program inside can read it
(defun emacs-as-harness--start-filtering (tree settings directory writes script arguments give)
  "Start SCRIPT, of Git's calls, confined on the Worktree TREE, without waiting.
SETTINGS are those `emacs-as-harness--filter-settings' gives.  DIRECTORY has, or
gets, the index the script works on.  WRITES says that it writes TREE.  SCRIPT
finds Git in $0, and ARGUMENTS as its own.
Call GIVE once it ends, with nil or why it failed.  Return a function that ends
it without calling GIVE."
  (let* (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
         (file-name-handler-alist nil)
         (program (or (emacs-as-harness--bwrap)
                      (error "bubblewrap (bwrap) is not installed")))
         (tree (directory-file-name (file-truename tree)))
         (directory (directory-file-name (file-truename directory)))
         (git (emacs-as-harness--common-git tree))
         (lfs (expand-file-name "lfs" git))
         (temporary (file-truename (make-temp-file "emacs-as-harness-filters-" t)))
         (output (generate-new-buffer " *emacs-as-harness filters*" t))
         (process nil))
    (cl-labels
        ((clear ()
           (when (buffer-live-p output) (kill-buffer output))
           (let ((file-name-handler-alist nil))
             (ignore-errors (delete-directory temporary t))))
         (stop ()
           (when process
             (set-process-sentinel process #'ignore)
             (delete-process process))
           (clear))
         (ended (_ event)
           (unless (process-live-p process)
             (let ((reason
                    (unless (eql 0 (process-exit-status process))
                      (let ((said (with-current-buffer output
                                    (emacs-as-harness--command-text (buffer-string)))))
                        (if (string-blank-p said)
                            (string-trim event)
                          (emacs-as-harness--git-words said ""))))))
               (clear)
               ; UI-182: The review of a Worktree's changes, its words and case 12
               (funcall give (and reason (emacs-as-harness-escape-unseen reason)))))))
      (unwind-protect
          (progn
            (with-current-buffer output
              (set-buffer-multibyte nil))
            (make-directory (expand-file-name "objects" directory) t)
            (let* ((user-s (emacs-as-harness--user-files tree temporary))
                   (pairs (append settings user-s
                                  `(; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 8
                                    ; Confined commands and a separate Emacs, git-lfs's store, read inside bubblewrap and only added to
                                    ("lfs.storage" . ,(concat directory "/lfs"))
                                    ("core.fsmonitor" . "false")
                                    ("core.hooksPath" . "/dev/null")
                                    ("core.ignoreStat" . "false")
                                    ("submodule.recurse" . "false"))))
                   (variables
                    (append
                     `(("GIT_INDEX_FILE" . ,(concat directory "/index"))
                       ("GIT_OBJECT_DIRECTORY" . ,(concat directory "/objects"))
                       ("GIT_ALTERNATE_OBJECT_DIRECTORIES"
                        . ,(concat "\"" (replace-regexp-in-string
                                         "[\"\\\\]" "\\\\\\&" (concat git "/objects"))
                                   "\""))
                       ("LC_MESSAGES" . "C"))
                     (emacs-as-harness--setting-variables pairs)))
                   (all (append
                         ; DD-24: Command settings, CommandSettings doc comment
                         (emacs-as-harness--command-arguments tree temporary)
                         ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
                         (unless writes (list "--ro-bind" tree tree))
                         (list "--bind" directory directory)
                         ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 8
                         (when (and (file-symlink-p lfs) (file-directory-p lfs))
                           (list "--ro-bind" (file-truename lfs) (file-truename lfs)))
                         (cl-loop for (_ . copy) in user-s
                                  append (list "--ro-bind" copy copy))
                         (cl-loop for (name . value) in variables
                                  append (list "--setenv" name value))
                         (list "sh" "-c" script vc-git-program)
                         arguments))
                   (default-directory (file-name-as-directory tree)))
              (setq process
                    (emacs-as-harness--start-confined
                     "emacs-as-harness-filters" program all
                     (emacs-as-harness--guarded
                      (lambda (_ bytes)
                        (when (buffer-live-p output)
                          (with-current-buffer output
                            (goto-char (point-max))
                            (insert bytes)
                            ; Confined commands and a separate Emacs, The output of a command, kept at both ends
                            (when (< 200000 (buffer-size))
                              (delete-region (point-min) (- (point-max) 100000)))))))
                     (emacs-as-harness--guarded #'ended))))
            (ignore-errors (process-send-eof process)))
        (unless process (clear)))
      #'stop)))

; ADR-5: Send provider requests asynchronously, Consequences
(defun emacs-as-harness--await (start)
  "What START gives the function it is called with.  C-g ends it.
START returns a function that ends what it started."
  (let* ((given t)
         (stop (funcall start (lambda (said) (setq given said)))))
    (unwind-protect
        ; Confined commands and a separate Emacs, C-g while Emacs waits for a confined script
        (let ((inhibit-quit nil))
          (while (eq given t)
            (accept-process-output nil 0.05)))
      (funcall stop))
    given))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
; ADR-26: Confine commands with bubblewrap, Decision
(defun emacs-as-harness--filter (tree settings directory writes script arguments)
  "Run SCRIPT as `emacs-as-harness--start-filtering' does, and wait for it.
C-g ends it.  Signal an error that says why where it fails."
  (when-let* ((reason (emacs-as-harness--await
                       (lambda (give)
                         (emacs-as-harness--start-filtering
                          tree settings directory writes script arguments give)))))
    (error "%s" reason)))

; BR-66: The user is told what an Extension redefines, Rule and Examples 1 and 2
; IO-153: What an Extension can do with a Conversation, Each field: redefines
; UI-149: The question before an Extension of one file is loaded, case 2
; IO-154: Where the user's Extensions are kept, Format
(defun emacs-as-harness--try-redefines (name outcome)
  "The names to tell the user, from the OUTCOME of the try of NAME"
  (let ((kept (file-truename (emacs-as-harness--extension-file name))))
    (sort (delete-dups
           (append
            ; BR-66: The user is told what an Extension redefines, Rule
            ; UI-149: The question before an Extension of one file is loaded, case 2
            ; a name this Emacs has not may still be a function of a library to come
            (seq-filter
             (lambda (changed)
               (or (intern-soft changed)
                   (and (not (string-search " " changed))
                        (equal changed (emacs-as-harness-escape-unseen changed)))))
             (plist-get outcome :changed))
            (seq-filter
             (lambda (defined)
               (let ((symbol (intern-soft defined)))
                 (and (fboundp symbol)
                      (pcase (get symbol 'emacs-as-harness--left)
                        (`(,by . ,cell)
                         (not (and (equal by name) (eq cell (symbol-function symbol)))))
                        (_ t))
                      (let ((file (symbol-file symbol 'defun)))
                        (not (and file (equal (file-truename file) kept)))))))
             (plist-get outcome :defined))))
          #'string<)))

; UC-112: Have a model write an Extension of one file, Main success scenario step 2 and Extensions 2a and 2b
; ADR-26: Confine commands with bubblewrap, Decision
; UL-17: Confined command
; BR-99: A provider's key goes to that provider alone, Rule
; BR-44: A Tool's operation ends once, and in time, Rule
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; Confined commands and a separate Emacs, bubblewrap keeps the environment it was started with, where a program inside can read it
; Confined commands and a separate Emacs, What a file does that a separate Emacs loads, and how each ends
; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
; UI-134: The reply once an Extension is loaded, or not, case 6
(defun emacs-as-harness--try-extension (name text give)
  "Try TEXT as the Extension NAME, give GIVE why not or the names, return the drop."
  (emacs-as-harness--check-extension name text)
  (let ((program (or (emacs-as-harness--bwrap)
                     (error "cannot try an Extension: bubblewrap (bwrap) is not installed")))
        (nonce (make-temp-name ""))
        (output nil) (size 0) (late nil) (process nil) (timer nil) (started nil)
        (directory nil) (file nil))
    (cl-labels
        ((clear ()
           (remove-hook 'kill-emacs-hook #'drop)
           (when timer (cancel-timer timer))
           (let ((file-name-handler-alist nil))
             (ignore-errors (delete-file file))
             (ignore-errors (delete-directory directory))))
         (drop ()
           (setq give nil)
           (when process (delete-process process))
           (clear))
         (ended (_ event)
           (unless (process-live-p process)
             (clear)
             (when-let* ((end give))
               (setq give nil)
               (funcall end (emacs-as-harness--try-outcome
                             name nonce late (apply #'concat (nreverse output)) event))))))
      (unwind-protect
          (condition-case failure
              (progn
                (setq directory (make-temp-file "emacs-as-harness-try-" t)
                      file (expand-file-name (concat name ".el") directory))
                (let ((file-name-handler-alist nil)
                      (coding-system-for-write 'utf-8-unix))
                  (write-region text nil file nil 'silent))
                (let ((arguments (emacs-as-harness--try-arguments file))
                      (default-directory (file-name-as-directory directory)))
                  (setq process
                        (emacs-as-harness--start-confined
                         "emacs-as-harness-try" program arguments
                         (lambda (process bytes)
                           (push bytes output)
                           (cl-incf size (length (decode-coding-string bytes 'utf-8 t)))
                           (when (< emacs-as-harness--try-output size)
                             (setq late t)
                             (delete-process process)))
                         (emacs-as-harness--guarded #'ended))))
                (add-hook 'kill-emacs-hook #'drop)
                (setq timer (run-at-time emacs-as-harness--try-seconds nil
                                         (emacs-as-harness--guarded
                                          (lambda ()
                                            (when (process-live-p process)
                                              (setq late t)
                                              (delete-process process))))))
                (ignore-errors
                  (process-send-string process (concat nonce "\n"))
                  (process-send-eof process))
                (setq started t))
            (error (error "%s" (emacs-as-harness--cannot-try
                                (error-message-string failure)))))
        (unless started (drop)))
      #'drop)))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
; Loading, reloading, and reviewing a file of Emacs Lisp, A named pipe where a file is kept holds up its reader
(defun emacs-as-harness--refuse-irregular (file)
  "Signal where FILE is there and is no regular file"
  (when (and (file-exists-p file) (not (file-regular-p file)))
    (signal 'file-error (list "Opening input file" "Not a regular file" (expand-file-name file)))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
; IO-98: Which Extensions are loaded when Emacs starts, Format and Each field: switch
; Loading, reloading, and reviewing a file of Emacs Lisp, A named pipe where a file is kept holds up its reader
(defun emacs-as-harness--file-text (file &optional extension)
  "The text of FILE, a regular file alone, as utf-8-unix.
With EXTENSION, FILE is read as that of an Extension."
  (emacs-as-harness--refuse-irregular file)
  ; IO-108: Arguments and results of the Tools that change Emacs, Each field: text
  (when (and extension
             (< 80000 (or (file-attribute-size (file-attributes (file-truename file))) 0)))
    (error "text is longer than 20000 characters"))
  (with-temp-buffer
    (set-buffer-multibyte nil)
    (insert-file-contents-literally file)
    (decode-coding-string (buffer-string) 'utf-8-unix)))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
; Loading, reloading, and reviewing a file of Emacs Lisp, Where Emacs finds the lexical-binding line
(defun emacs-as-harness--lexical-binding-p (text)
  "Does Emacs find lexical-binding in TEXT"
  (and (string-match-p "\\`\\(?:#!.*\n\\)?;" text)
       (with-temp-buffer
         (insert text)
         (goto-char (point-min))
         (let ((inhibit-message t)
               (message-log-max nil))
           (ignore-errors
             (cdr (assq 'lexical-binding (hack-local-variables-prop-line))))))))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: version and error
; IO-154: Where the user's Extensions are kept, Format
; BR-49: A request to a Tool is checked whole before the user is asked, Rule
; BR-17: User source state changes only by a change the user approved, Example 3
(defun emacs-as-harness--check-load (arguments &optional _new)
  "Check ARGUMENTS of load_extension; give the text the user last approved"
  (let* ((name (plist-get arguments :name))
         (file (emacs-as-harness--extension-file name)))
    (emacs-as-harness--check-extension name (plist-get arguments :text))
    ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
    ; UI-144: The command that loads an Extension's file as it is now, case 2
    (unless (emacs-as-harness--lexical-binding-p (plist-get arguments :text))
      (error "text has no lexical-binding line: its first line must be as ;;; %s.el -*- lexical-binding: t; -*-"
             name))
    (when (or (file-symlink-p (directory-file-name (file-name-directory file)))
              (file-symlink-p file))
      (error "%s is kept behind a symbolic link, and is not changed" name))
    ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
    (emacs-as-harness--refuse-irregular file)
    ; IO-108: Arguments and results of the Tools that change Emacs, Each field: version
    (or (emacs-as-harness--approved-text name) "no version")))

; IO-108: Arguments and results of the Tools that change Emacs, Each field: text
; UC-89: Have a model build an Extension, Main success scenario step 3
(defun emacs-as-harness--extension-text (context name)
  "The text of the Extension NAME as it is in the Worktree of CONTEXT.
Give nil where NAME is no name, which the check of the request says."
  (let ((root (plist-get context :root)))
    ; IO-106: Tool interaction messages, Each field: message
    (unless (equal root (emacs-as-harness--worktree (plist-get context :session-id) root))
      (error "missing argument: text"))
    (when (emacs-as-harness--extension-name-p name)
      (emacs-as-harness--read-project-file
       root (concat name "/" name ".el")
       (lambda (file) (emacs-as-harness--file-text file t))))))

; UI-134: The reply once an Extension is loaded, or not, cases 4 to 6
; UC-112: Have a model write an Extension of one file, Extension 2a
(defun emacs-as-harness--say-untried (words)
  "Tell the user too where WORDS say that no Extension can be tried"
  (when (string-prefix-p "cannot try an Extension: " words)
    (emacs-as-harness--say
     (concat "C" (substring words 1)
             (and (equal words
                         "cannot try an Extension: bubblewrap (bwrap) is not installed")
                  ".")))))

; UC-112: Have a model write an Extension of one file, Main success scenario step 2 and Extensions 2a and 2b
; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
(defun emacs-as-harness--try-load (arguments give)
  "Try the text of ARGUMENTS, give GIVE the outcome, return the drop."
  (condition-case failure
      (emacs-as-harness--try-extension
       (plist-get arguments :name) (plist-get arguments :text)
       (lambda (outcome)
         (when (stringp outcome)
           (emacs-as-harness--say-untried outcome))
         (funcall give outcome)))
    (error
     (emacs-as-harness--say-untried (error-message-string failure))
     (signal (car failure) (cdr failure)))))

; IO-153: What an Extension can do with a Conversation, Each field: redefines
; UI-149: The question before an Extension of one file is loaded, case 2
; UL-13: Approval, definition
(defun emacs-as-harness--shown-redefines (arguments tried)
  "The names the question about ARGUMENTS gives, from what TRIED found, or nil"
  (mapcar (lambda (name)
            (emacs-as-harness-escape-widthless (emacs-as-harness-escape-unseen name)))
          (emacs-as-harness--try-redefines (plist-get arguments :name) tried)))

; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule and Example 1
; BR-66: The user is told what an Extension redefines, Rule
; Loading, reloading, and reviewing a file of Emacs Lisp, Text loaded from a Buffer under a file's name
(defun emacs-as-harness--load-text (text file)
  "Evaluate TEXT as `load' evaluates the file FILE, which need not hold it"
  (with-temp-buffer
    (insert text)
    (let ((source (current-buffer))
          (shorthands (funcall hack-read-symbol-shorthands-function)))
      (with-temp-buffer
        (setq default-directory (file-name-directory file))
        (let ((load-in-progress t)
              (load-file-name file)
              (load-true-file-name file)
              (read-symbol-shorthands shorthands)
              ; Loading, reloading, and reviewing a file of Emacs Lisp, A file without a lexical-binding cookie has Emacs show a warning
              (warning-inhibit-types (cons '(files missing-lexbind-cookie)
                                           warning-inhibit-types)))
          (eval-buffer source nil file nil t)))))
  (do-after-load-evaluation file))

; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule and Example 2
(defvar emacs-as-harness--loaded-texts nil
  "By kept file, the text this Emacs last loaded as it, whole")

; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
; IO-154: Where the user's Extensions are kept, Each field: name
(defun emacs-as-harness--load-providing (name text file &optional then)
  "Load TEXT as the file FILE, which is to provide NAME, and call THEN.
Where any of it fails, `load-history' has FILE as it had."
  (let* ((entry (assoc file load-history))
         (after (cadr (member entry load-history)))
         (whole nil))
    (unwind-protect
        (progn
          (emacs-as-harness--load-text text file)
          (unless (featurep (intern name))
            (error "text does not provide %s" name))
          (when then
            (funcall then))
          (setf (alist-get file emacs-as-harness--loaded-texts nil nil #'equal) text)
          (setq whole t))
      ; BR-66: The user is told what an Extension redefines, Rule and Example 2
      ; Loading, reloading, and reviewing a file of Emacs Lisp, A text that ran to its end has an entry in load-history, whatever failed after
      (unless whole
        (let ((inhibit-quit t))
          (setq load-history (assoc-delete-all file load-history))
          (when entry
            (let ((tail (memq after load-history)))
              (setq load-history (nconc (butlast load-history (length tail))
                                        (cons entry tail))))))))))

; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
(defun emacs-as-harness--size (file)
  "The size of FILE, or nil where there is none"
  (file-attribute-size (file-attributes (file-truename file))))

; UI-134: The reply once an Extension is loaded, or not, cases 15 and 16
(defun emacs-as-harness--unapproved (name)
  "Signal that the file of the Extension NAME is not the approved one"
  (signal 'emacs-as-harness-unapproved
          (list (emacs-as-harness--unapproved-words name) name)))

; IO-154: Where the user's Extensions are kept, Format
(defun emacs-as-harness--of-extensions-p (file)
  "Whether FILE is one of the Project of the Extensions"
  (let ((root (expand-file-name (concat emacs-as-harness--kept-directory "extensions/"))))
    ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
    (or (string-prefix-p root (expand-file-name file))
        (file-in-directory-p (file-name-directory file) root)
        (file-in-directory-p file root))))

; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
(defvar emacs-as-harness--found-names nil
  "The names whose kept file a `require' or a `load' finds, while texts load")

; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
(defun emacs-as-harness--load-kept (name)
  "Load the kept file of the Extension NAME, where this Emacs has not loaded it.
Signal `emacs-as-harness-unapproved' where its text is not the approved one."
  (let ((file (emacs-as-harness--extension-file name)))
    ; Loading, reloading, and reviewing a file of Emacs Lisp, What load leaves in load-history, and what a start does with an Extension that fails
    (unless (assoc file load-history)
      (emacs-as-harness--refuse-irregular file)
      ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
      (when (and (file-exists-p file)
                 (not (equal (emacs-as-harness--size file)
                             (emacs-as-harness--size (emacs-as-harness--approved-file name)))))
        (emacs-as-harness--unapproved name))
      (let ((text (emacs-as-harness--file-text file)))
        ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
        (unless (equal text (emacs-as-harness--approved-text name))
          (emacs-as-harness--unapproved name))
        (emacs-as-harness--load-providing name text file)))
    t))

; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
; Loading, reloading, and reviewing a file of Emacs Lisp, A handler for load can give require a file of its own
(defun emacs-as-harness--load-required (load name &rest arguments)
  "Load NAME, which a text that loads requires or loads.
A library of the Project of the Extensions is loaded only as the approved kept
file of its name.  LOAD and ARGUMENTS are as `load' takes them."
  (let* (; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
         (path (substitute-in-file-name name))
         (found (locate-library path))
         (extension (replace-regexp-in-string "\\.elc?\\'" "" (file-name-nondirectory path)))
         (kept (emacs-as-harness--extension-file extension)))
    (cond
     ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
     ((and found (emacs-as-harness--of-extensions-p found))
      (unless (file-exists-p kept)
        (emacs-as-harness--unapproved extension))
      (emacs-as-harness--load-kept extension))
     ((and (not found) (member name emacs-as-harness--found-names) (file-exists-p kept))
      (emacs-as-harness--load-kept name))
     ; Loading, reloading, and reviewing a file of Emacs Lisp, A handler for load can give require a file of its own
     (t
      (let ((inhibit-file-name-handlers
             (cons 'emacs-as-harness--load-required
                   (and (eq inhibit-file-name-operation 'load) inhibit-file-name-handlers)))
            (inhibit-file-name-operation 'load))
        (apply load name arguments))))))
(put 'emacs-as-harness--load-required 'operations '(load))

; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
; Loading, reloading, and reviewing a file of Emacs Lisp, load lifts its handler's inhibition for the file it loads
(defun emacs-as-harness--after-load (evaluate file)
  "Call EVALUATE on FILE with no handler for `load' inhibited.
What runs once a library has loaded is held as what the library itself does."
  (let ((inhibit-file-name-operation nil))
    (funcall evaluate file)))

; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
(defun emacs-as-harness--finding (names function)
  "Call FUNCTION, where a `require' or a `load' of NAMES finds the kept file.
There no library of the Project of the Extensions is loaded but as approved."
  (let ((emacs-as-harness--found-names names)
        ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
        (required (cons "" 'emacs-as-harness--load-required)))
    (push required file-name-handler-alist)
    ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
    (let ((outer (advice-member-p #'emacs-as-harness--after-load 'do-after-load-evaluation)))
      (advice-add 'do-after-load-evaluation :around #'emacs-as-harness--after-load)
      (unwind-protect
          (funcall function)
        (unless outer
          (advice-remove 'do-after-load-evaluation #'emacs-as-harness--after-load))
        (setq file-name-handler-alist (delq required file-name-handler-alist))))))

; IO-98: Which Extensions are loaded when Emacs starts, Format
(defun emacs-as-harness--extensions-list ()
  "The list of the Extensions loaded when Emacs starts"
  (concat emacs-as-harness--kept-directory "loaded-extensions"))

; IO-98: Which Extensions are loaded when Emacs starts, Format, and Each field: switch and name
; UI-134: The reply once an Extension is loaded, or not, cases 8 and 9
(defun emacs-as-harness--read-extensions ()
  "Whether Extensions are on, their names in order, and the text of the list"
  (let* ((text (condition-case nil
                   (emacs-as-harness--file-text (emacs-as-harness--extensions-list))
                 (file-missing "on\n")))
         (lines (mapcar (lambda (line) (string-trim-right line "[ \r]+"))
                        (split-string text "\n"))))
    (unless (member (car lines) '("on" "off"))
      (error "%s does not begin with on or off" (emacs-as-harness--extensions-list)))
    (list (equal (car lines) "on") (delete "" (cdr lines)) text)))

; IO-98: Which Extensions are loaded when Emacs starts, Each field: switch, and the paragraph on the writer
(defun emacs-as-harness--change-extensions (change)
  "Keep the text CHANGE gives of the list read now; nil leaves it as it is.
CHANGE is called as `emacs-as-harness--read-extensions' gives."
  (when-let* ((text (apply change (emacs-as-harness--read-extensions))))
    (make-directory (file-name-directory (expand-file-name (emacs-as-harness--extensions-list))) t)
    (emacs-as-harness--write-text text (emacs-as-harness--extensions-list))))

; IO-98: Which Extensions are loaded when Emacs starts, the paragraph on the writer
(defun emacs-as-harness--list-extension (name)
  "Add NAME at the end of the list, where the list does not have it"
  (emacs-as-harness--change-extensions
   (lambda (_on names text)
     (unless (member name names)
       (concat text (unless (string-suffix-p "\n" text) "\n") name "\n")))))

; UI-134: The reply once an Extension is loaded, or not, case 1
(defvar emacs-as-harness--line-run nil
  "Whether the line of the init file was run since Emacs was started")

; UC-112: Have a model write an Extension of one file, Main success scenario step 4
; IO-98: Which Extensions are loaded when Emacs starts, the paragraph on the writer
; IO-154: Where the user's Extensions are kept, Each field: approved
; UI-134: The reply once an Extension is loaded, or not, its words and cases 1, 10, and 14
(defun emacs-as-harness--listed-reply (name text over)
  "Keep TEXT as approved and list the Extension NAME, loaded now.
Give the words for the user.  OVER says that a version of it was loaded before."
  (condition-case failure
      (progn
        (emacs-as-harness--keep-approved name text)
        (emacs-as-harness--list-extension name)
        (format "%s is loaded.%s%s" name
                (if over " Some of the version before may last until Emacs is started again." "")
                (if emacs-as-harness--line-run
                    ""
                  " To load it whenever Emacs starts, put (emacs-as-harness-load-extensions) in your init file.")))
    (error (format "%s is loaded, but not whenever Emacs starts: %s"
                   name (error-message-string failure)))))

; UC-112: Have a model write an Extension of one file, Main success scenario step 4 and Extension 4b
; UC-89: Have a model build an Extension, Main success scenario step 4 and Extension 4a
; IO-154: Where the user's Extensions are kept, the paragraph on the writer
; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule and Example 1
; BR-28: An Approval covers one exact change, Rule
; UI-134: The reply once an Extension is loaded, or not, cases 2, 3, 11, and 14
; IO-108: Arguments and results of the Tools that change Emacs, Each field: content and error
; IO-153: What an Extension can do with a Conversation, Each field: no-change
; ADR-13: Recover from a broken Extension by starting without it, Consequences
; Loading, reloading, and reviewing a file of Emacs Lisp, What can be put back after a load that fails halfway
; Loading, reloading, and reviewing a file of Emacs Lisp, Advice on a function that is not there
(defun emacs-as-harness--load-extension (context arguments give)
  "Load the text of ARGUMENTS, tried as CONTEXT says, keep its file, and list it.
The kept file has the text only once it has loaded.  Return nil: nothing undoes
it."
  (condition-case failure
      (progn
        (emacs-as-harness--check-load arguments)
        ; BR-17: User source state changes only by a change the user approved, Rule
        (emacs-as-harness--commit-edit (plist-get arguments :name) (plist-get arguments :text)))
    ; UI-134: The reply once an Extension is loaded, or not, case 11
    (error
     (emacs-as-harness--say
      (format "%s did not load: %s." (plist-get arguments :name)
              (error-message-string failure)))
     (signal (car failure) (cdr failure))))
  (let* ((name (plist-get arguments :name))
         (tried (plist-get context :tried))
         (file (emacs-as-harness--extension-file name))
         (directory (file-name-directory file))
         (made (not (file-directory-p directory)))
         (feature (intern name))
         (had (featurep feature))
         ; UI-134: The reply once an Extension is loaded, or not, cases 3 and 14
         (before (assoc file load-history))
         (text (cdr (assoc file emacs-as-harness--loaded-texts)))
         (noted (cl-loop for named in (append (plist-get tried :changed)
                                              (plist-get tried :defined))
                         for symbol = (intern-soft named)
                         collect (list named
                                       (and symbol (symbol-function symbol))
                                       (and symbol (get symbol 'advice--pending))
                                       (and symbol (copy-sequence
                                                    (get symbol 'function-history))))))
         (loaded nil))
    (condition-case failure
        ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
        (emacs-as-harness--finding
         (remove name (emacs-as-harness--loaded-extensions))
         (lambda ()
           (unwind-protect
               (progn
                 (setq features (delq feature features))
                 (make-directory directory t)
                 (emacs-as-harness--load-providing
                  name (plist-get arguments :text) file
                  (lambda ()
                    ; BR-17: User source state changes only by a change the user approved, Rule
                    (emacs-as-harness--commit-edit name (plist-get arguments :text))
                    ; IO-154: Where the user's Extensions are kept, the paragraph on the writer
                    ; UC-89: Have a model build an Extension, Extension 4a
                    (ignore-errors
                      (emacs-as-harness--extensions-project)
                      (emacs-as-harness--commit-extension name))
                    (emacs-as-harness--write-text (plist-get arguments :text) file)))
                 (setq loaded t))
             (let ((inhibit-quit t))
               (unless loaded
                 (pcase-dolist (`(,named ,cell ,pending ,history) noted)
                   (when-let* ((symbol (intern-soft named)))
                     (cond
                      (cell
                       (fset symbol cell)
                       (put symbol 'advice--pending pending))
                      ((not (fboundp symbol))
                       (put symbol 'advice--pending pending))
                      ; a function that was not there is left, without the advice it did not have
                      (t
                       (let ((theirs nil))
                         (advice-function-mapc (lambda (advice _) (push advice theirs)) pending)
                         (advice-mapc (lambda (advice _)
                                        (unless (memq advice theirs)
                                          (advice-remove symbol advice)))
                                      symbol))
                       ; BR-66: The user is told what an Extension redefines, Rule
                       (put symbol 'emacs-as-harness--left
                            (cons name (symbol-function symbol)))))
                     (put symbol 'function-history history)))
                 (if had
                     (cl-pushnew feature features)
                   (setq features (delq feature features)))
                 (when made
                   (ignore-errors (delete-directory directory)))))
             ; UC-112: Have a model write an Extension of one file, Extension 4b
             ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Example 2
             ; Loading, reloading, and reviewing a file of Emacs Lisp, What unloading a version before the next does to the user's Emacs, and what loading over it leaves
             (when (and text (not loaded))
               (condition-case nil
                   ; BR-66: The user is told what an Extension redefines, Rule and Example 2
                   (let ((load-history (copy-sequence load-history)))
                     (emacs-as-harness--load-providing name text file))
                 ; UI-134: The reply once an Extension is loaded, or not, case 3
                 ((error quit) nil))))))
      ((error quit)
       (let* (; UI-134: The reply once an Extension is loaded, or not, cases 2 and 16
              (unapproved (eq (car failure) 'emacs-as-harness-unapproved))
              (words (if unapproved (cadr failure) (error-message-string failure))))
         (emacs-as-harness--say
          (format "%s did not load: %s. What it did before that may last until Emacs is started again.%s"
                  name words (if text " The version before stays." "")))
         (cond
          ((< 2000 (length words))
           (error "%s" (emacs-as-harness--extension-error words)))
          (unapproved (error "%s" words))
          (t (signal (car failure) (cdr failure)))))))
    ; IO-154: Where the user's Extensions are kept, the paragraph on the writer
    ; UC-89: Have a model build an Extension, Main success scenario step 4 and Extension 4c
    ; UI-134: The reply once an Extension is loaded, or not, case 17
    (let ((listed (emacs-as-harness--listed-reply name (plist-get arguments :text) before))
          (uncommitted
           (condition-case failure
               (progn (emacs-as-harness--commit-extension name) "")
             (error (format "\nIts file could not be committed: %s."
                            (car (string-lines (error-message-string failure))))))))
      (emacs-as-harness--say (concat listed uncommitted)))
    (funcall give (list 'result (format "%s is loaded" name)))
    nil))

; IO-108: Arguments and results of the Tools that change Emacs, Format, and Each field: description, name, and text
(emacs-as-harness-define-tool "load_extension"
  :description "Load an Extension, one file of Emacs Lisp given whole, or by its name alone where the file is in the Worktree, into Emacs, now and whenever Emacs starts"
  :parameters '(("name" :type string
                 :description "Name of the Extension, the feature its file provides: lower-case letters, digits, and hyphens, beginning with a letter")
                ("text" :type string
                 :description "The whole text of the Extension's file"
                 :optional t))
  :effect 'changes-emacs
  :function #'emacs-as-harness--load-extension)

; UI-134: The reply once an Extension is loaded, or not, cases 7 to 9, 12, and 13, and "in the echo area"
; Windows and messages in Emacs, A message sent while Emacs starts
(defun emacs-as-harness--tell-once-up (words)
  "Show WORDS once Emacs, which is starting, is up"
  (if (daemonp)
      (letrec ((tell (lambda ()
                       (remove-hook 'server-after-make-frame-hook tell)
                       (run-at-time 0 nil #'emacs-as-harness--say words))))
        (add-hook 'server-after-make-frame-hook tell))
    (add-hook 'emacs-startup-hook (lambda () (emacs-as-harness--say words)))))

; UC-112: Have a model write an Extension of one file, Main success scenario step 5 and Extension 5a
; IO-98: Which Extensions are loaded when Emacs starts, Each field: switch, name, and line
; ADR-13: Recover from a broken Extension by starting without it, Decision
; UI-134: The reply once an Extension is loaded, or not, cases 7 to 9, 12, and 13
(defun emacs-as-harness-load-extensions ()
  "Load each Extension listed, where Extensions are on.
Put this in your init file."
  (setq emacs-as-harness--line-run t)
  (let ((told nil))
    (pcase-let ((`(,on ,names)
                 (condition-case failure
                     (emacs-as-harness--read-extensions)
                   (error
                    (push (format "No Extension is loaded: %s" (error-message-string failure))
                          told)
                    nil))))
      (when (and on names)
        ; IO-96: What the separate Emacs that tries an Extension can see, Each field: harness
        ; ADR-31: Show the list of Conversations and other panels with ETAF, apart from the core, Consequences
        ; ADR-13: Recover from a broken Extension by starting without it, Decision
        ; UI-134: The reply once an Extension is loaded, or not, cases 12 and 13
        (cl-flet ((part (library words)
                    (condition-case failure
                        (require library)
                      (error
                       (push (format words (error-message-string failure)) told)))))
          (part 'emacs-as-harness-views "The view of a Conversation did not load: %s.")
          (when (locate-library "etaf")
            (part 'emacs-as-harness-list "The list of Conversations did not load: %s.")))
        ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
        (emacs-as-harness--finding
         (seq-filter #'emacs-as-harness--extension-name-p names)
         (lambda ()
           (dolist (name names)
             ; UC-112: Have a model write an Extension of one file, Extension 5a
             (cl-flet ((failed (words)
                         (push (format "%s did not load: %s. It is tried again whenever Emacs starts. M-x emacs-as-harness-toggle-extensions turns Extensions off."
                                       name words)
                               told)))
               (condition-case failure
                   (progn
                     (unless (emacs-as-harness--extension-name-p name)
                       (error "%s is not a name for an Extension" name))
                     (emacs-as-harness--load-kept name))
                 ; UI-134: The reply once an Extension is loaded, or not, cases 15 and 16
                 (emacs-as-harness-unapproved
                  (if (equal (nth 2 failure) name)
                      (push (format "%s is not loaded: its file is not the text you last approved. M-x emacs-as-harness-load-extension shows it, and asks you."
                                    name)
                            told)
                    (failed (cadr failure))))
                 ((error quit) (failed (error-message-string failure))))))))))
    ; UI-134: The reply once an Extension is loaded, or not, cases 7 to 9, 12, and 13, and "in the echo area"
    (when told
      (let ((words (string-join (nreverse told) "\n")))
        (emacs-as-harness--say words)
        (unless after-init-time
          (emacs-as-harness--tell-once-up words))))))

; UC-112: Have a model write an Extension of one file, Extension 4c
; UI-96: The command that turns Extensions off, cases 1 to 3
; IO-98: Which Extensions are loaded when Emacs starts, Each field: switch
(defun emacs-as-harness-toggle-extensions ()
  "Turn Extensions off, or on again, from the next start of Emacs."
  (interactive)
  (emacs-as-harness--say
   (condition-case failure
       (let ((words nil))
         (emacs-as-harness--change-extensions
          (lambda (on _names text)
            (setq words (format "Extensions are %s from the next start of Emacs."
                                (if on "off" "on")))
            (concat (if on "off" "on")
                    (if-let* ((end (string-search "\n" text)))
                        (substring text end)
                      "\n"))))
         words)
     (error (format "Extensions are as they were: %s" (error-message-string failure))))))

; IO-154: Where the user's Extensions are kept, Format
; UI-144: The command that loads an Extension's file as it is now, its words
(defun emacs-as-harness--kept-extensions ()
  "The names of the Extensions in the Project of the Extensions"
  (let ((root (expand-file-name (concat emacs-as-harness--kept-directory "extensions/"))))
    (and (file-directory-p root)
         (seq-filter (lambda (name)
                       (and (emacs-as-harness--extension-name-p name)
                            (file-exists-p (emacs-as-harness--extension-file name))))
                     (directory-files root)))))

(declare-function emacs-as-harness-views--question "emacs-as-harness-views" (change))
(declare-function emacs-as-harness-views-loading-mode "emacs-as-harness-views" ())

; UI-144: The command that loads an Extension's file as it is now, case 1
; UI-149: The question before an Extension of one file is loaded, its words and cases 1 to 4
; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
(defun emacs-as-harness--ask-to-load (change)
  "Show the question about CHANGE, which loads an Extension, and ask it"
  (require 'emacs-as-harness-views)
  (let ((buffer (generate-new-buffer "*Extension to load*")))
    (with-current-buffer-window buffer nil
        (lambda (window _)
          (unwind-protect
              ; UC-112: Have a model write an Extension of one file, Stakeholders and interests, i1
              ; A question in the minibuffer about a text shown
              (with-selected-window window
                ; UL-13: Approval
                ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
                (redisplay t)
                (discard-input)
                ; UI-144: The command that loads an Extension's file as it is now, case 1
                (let ((use-short-answers nil))
                  (yes-or-no-p (format "Load %s as shown? "
                                       (plist-get (plist-get change :arguments) :name)))))
            (when (and (window-live-p window) (eq (window-buffer window) buffer))
              (quit-restore-window window 'kill))
            (when (buffer-live-p buffer)
              (kill-buffer buffer))))
      (emacs-as-harness-views-loading-mode)
      (let ((inhibit-read-only t))
        (insert (emacs-as-harness-views--question change) "\n")))))

; UI-144: The command that loads an Extension's file as it is now, its words and cases 1 and 2
; UC-112: Have a model write an Extension of one file, Extension 5b
; UI-134: The reply once an Extension is loaded, or not, its words
; BR-28: An Approval covers one exact change, Rule
; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness-load-extension ()
  "Load an Extension's file as it is now, once you have seen it and agreed."
  (interactive)
  (let ((name (completing-read "Extension to load: " (emacs-as-harness--kept-extensions)
                               nil t)))
    (unless (equal name "")
      (pcase (condition-case failure
                 (let* (; IO-108: Arguments and results of the Tools that change Emacs, Each field: text
                        (arguments
                         (list :name name
                               :text (emacs-as-harness--file-text
                                      (emacs-as-harness--extension-file name) t)))
                        (before (emacs-as-harness--check-load arguments))
                        ; UI-144: The command that loads an Extension's file as it is now, "C-g meanwhile ends the try and changes nothing"
                        (tried (emacs-as-harness--await
                                (lambda (give)
                                  (emacs-as-harness--try-extension
                                   name (plist-get arguments :text) give)))))
                   (if (stringp tried)
                       tried
                     (list :operation "load_extension" :arguments arguments :before before
                           :redefines (emacs-as-harness--shown-redefines arguments tried)
                           :tried tried)))
               (error (error-message-string failure)))
        ; UI-144: The command that loads an Extension's file as it is now, case 2
        ((and (pred stringp) words)
         (emacs-as-harness--say (format "%s did not load: %s." name words)))
        (change
         (while (and change (emacs-as-harness--ask-to-load change))
           ; BR-28: An Approval covers one exact change, Example 3
           ; UI-134: The reply once an Extension is loaded, or not, case 11
           (let ((now (ignore-errors
                        (emacs-as-harness--check-load (plist-get change :arguments)))))
             (if (and now (not (equal now (plist-get change :before))))
                 (plist-put change :before now)
               ; UI-134: The reply once an Extension is loaded, or not, cases 2, 3, 11, and 17
               (condition-case nil
                   (emacs-as-harness--load-extension
                    (list :tried (plist-get change :tried)) (plist-get change :arguments)
                    #'ignore)
                 ((error quit) nil))
               (setq change nil)))))))))

; DD-24: Command settings
; IO-95: What a Confined command can see, Each field: repository
; Confined commands and a separate Emacs, Where Git keeps settings in a repository
(defun emacs-as-harness--settings-files (tree git)
  "The files of settings in the Git directory GIT of the Worktree TREE.
Return (FILES . UNLISTED), UNLISTED being the folders there that cannot be
listed, or hold hooks, whose files are left out of FILES."
  (let* (; IO-95: What a Confined command can see, Each field: repository
         (unlisted nil)
         (openable (lambda (directory)
                     (and (file-readable-p directory) (file-accessible-directory-p directory))))
         (found (append
                (directory-files-recursively
                 git "\\`#?config" nil
                 (lambda (directory)
                   (let ((name (file-name-nondirectory directory))
                         (of-git (file-exists-p
                                  (expand-file-name "HEAD" (file-name-directory directory)))))
                     (and (not (and of-git (member name '("objects" "refs" "logs" "lfs"))))
                          (or (and (not (and of-git (equal name "hooks")))
                                   (funcall openable directory))
                              ; IO-95: What a Confined command can see, Each field: repository
                              (ignore (push (file-truename directory) unlisted)))))))
                (cl-loop for name in '("remotes" "branches")
                         for directory = (expand-file-name name git)
                         when (and (file-directory-p directory) (funcall openable directory))
                         append (directory-files-recursively directory "" nil openable))))
        (files nil))
    (while found
      (let ((file (file-truename (pop found))))
        (when (and (file-regular-p file) (not (member file files)))
          (push file files)
          ; IO-95: What a Confined command can see, Each field: repository
          (dolist (entry (split-string
                          (cadr (emacs-as-harness--run-git
                                 tree nil "config" "-f" file "--no-includes" "-z" "--type=path"
                                 "--get-regexp" "^include(if\\..*)?\\.path$"))
                          "\0" t))
            (when-let* ((end (string-search "\n" entry))
                        (included (expand-file-name (substring entry (1+ end))
                                                    (file-name-directory file))))
              (when (file-in-directory-p included git)
                (push included found)))))))
    (cons (seq-remove (lambda (file)
                        (seq-some (lambda (folder)
                                    (string-prefix-p (file-name-as-directory folder) file))
                                  unlisted))
                      files)
          unlisted)))

; IO-95: What a Confined command can see, Each field: repository
; Confined commands and a separate Emacs, Where Git keeps settings in a repository
(defun emacs-as-harness--settings-instead (tree file instead)
  "Write at INSTEAD what a command is given in place of the settings FILE.
TREE is the Worktree.  That is nothing, but for what Git needs of a config to
read its repository and its files."
  (write-region "" nil instead nil 'silent)
  (when (equal (file-name-nondirectory file) "config")
    (dolist (entry (split-string
                    (cadr (emacs-as-harness--run-git
                           tree nil "config" "-f" file "--no-includes" "-z" "--get-regexp"
                           (concat "^(core\\.(repositoryformatversion|autocrlf|eol|filemode"
                                   "|symlinks|ignorecase|precomposeunicode)$|extensions\\.)")))
                    "\0" t))
      (let ((end (string-search "\n" entry)))
        (emacs-as-harness--git tree nil "config" "-f" instead "--add"
                               (substring entry 0 end)
                               (if end (substring entry (1+ end)) "true"))))))

; IO-95: What a Confined command can see, Each field: repository
; Confined commands and a separate Emacs, Which object directories a repository borrows from
(defun emacs-as-harness--borrowed (tree)
  "The object directories the repository of the Worktree TREE borrows from"
  (cl-loop for line in (split-string (emacs-as-harness--git tree nil "count-objects" "-v")
                                     "\n" t)
           for name = (and (string-prefix-p "alternate: " line)
                           (substring line (length "alternate: ")))
           for directory = (and name
                                (if (string-prefix-p "\"" name)
                                    (decode-coding-string (car (read-from-string name)) 'utf-8)
                                  name))
           when (and directory (file-directory-p directory))
           collect directory))

; IO-95: What a Confined command can see, Each field: repository
(defun emacs-as-harness--common-git (tree)
  "The Git directory of the Project the Worktree TREE is of"
  (file-truename
   (string-trim-right (emacs-as-harness--git
                       tree nil "rev-parse" "--path-format=absolute" "--git-common-dir")
                      "\n")))

; IO-95: What a Confined command can see, Format and Each field
; ADR-26: Confine commands with bubblewrap, Decision
; DD-24: Command settings
; UL-17: Confined command
; Confined commands and a separate Emacs, A worktree can be used, and its repository not written, inside bubblewrap
(defun emacs-as-harness--command-arguments (tree temporary)
  "The arguments of bwrap that run a program in the Worktree TREE.
The program's own name and arguments are to follow them.
The files the harness gives the program are made in the directory TEMPORARY."
  (let* (; DD-24: Command settings
         (process-environment (default-value 'process-environment))
         (tree (directory-file-name (file-truename tree)))
         (git (emacs-as-harness--common-git tree))
         (hosts (expand-file-name "hosts" temporary))
         (readable (cl-loop for given in emacs-as-harness-command-readable
                            for path = (and (file-name-absolute-p given)
                                            (directory-file-name (expand-file-name given)))
                            when (and path (file-exists-p path))
                            collect path))
         ; IO-95: What a Confined command can see, Each field: home
         (home (if (seq-some (lambda (path) (file-in-directory-p "/home" path)) readable)
                   (expand-file-name "home" temporary)
                 "/home/command"))
         (count 0)
         ; IO-95: What a Confined command can see, Each field: repository
         (empty (expand-file-name "empty" temporary))
         (settings (emacs-as-harness--settings-files tree git))
         ; IO-95: What a Confined command can see, Each field: readable and variables
         (libraries
          (and (equal git (file-truename
                           (concat emacs-as-harness--kept-directory "extensions/.git")))
               (emacs-as-harness--libraries)))
         ; IO-95: What a Confined command can see, Each field: readable and repository
         (seen-at
          (lambda (path)
            (delete-dups
             (cons path
                   (cl-loop for directory in readable
                            for true = (file-name-as-directory (file-truename directory))
                            when (string-prefix-p true (file-name-as-directory path))
                            collect (directory-file-name
                                     (concat (file-name-as-directory directory)
                                             (substring (file-name-as-directory path)
                                                        (length true))))))))))
    (make-directory empty)
    (write-region "127.0.0.1 localhost\n::1 localhost\n" nil hosts nil 'silent)
    (append
     (emacs-as-harness--confined-binds)
     (list "--dir" "/home/command" "--ro-bind" hosts "/etc/hosts")
     (cl-loop for path in readable
              append (list "--ro-bind" path path))
     ; IO-95: What a Confined command can see, Each field: readable
     (car libraries)
     ; IO-95: What a Confined command can see, Each field: home
     (unless (equal home "/home/command")
       (make-directory home)
       (list "--tmpfs" home))
     ; IO-95: What a Confined command can see, Each field: repository
     (cl-loop for directory in (emacs-as-harness--borrowed tree)
              append (list "--ro-bind" directory directory))
     (let ((dot-git (concat tree "/.git")))
       (list "--bind" tree tree
             "--ro-bind" dot-git dot-git
             "--ro-bind" git git))
     ; IO-95: What a Confined command can see, Each field: repository
     (cl-loop for folder in (cdr settings)
              append (cl-loop for path in (funcall seen-at folder)
                              append (list "--ro-bind" empty path)))
     (cl-loop
      for file in (car settings)
      for instead = (expand-file-name (format "settings-%d" (cl-incf count)) temporary)
      do (emacs-as-harness--settings-instead tree file instead)
      append (cl-loop for path in (funcall seen-at file)
                      append (list "--ro-bind" instead path)))
     ; IO-95: What a Confined command can see, Each field: variables, and the paragraph on the writer
     (cl-loop for name in emacs-as-harness-command-environment
              for value = (and (not (member name '("HOME" "PATH"))) (getenv name))
              when value
              append (list "--setenv" name value))
     ; IO-95: What a Confined command can see, Each field: variables
     (and libraries (list "--setenv" "EMACSLOADPATH" (cdr libraries)))
     (emacs-as-harness--confined-path)
     (list "--setenv" "HOME" home "--chdir" tree))))

; IO-104: Arguments and results of run_command, the paragraph on the writer
(defconst emacs-as-harness--blocked-words
  (regexp-opt '("permission denied" "read-only file system" "network is unreachable"
                "could not resolve host" "name resolution" "no such host"
                "enetunreach" "eai_again" "enotfound"))
  "What a command says where confinement may be why it failed")

; IO-104: Arguments and results of run_command, Each field: output
(defun emacs-as-harness--command-text (bytes)
  "BYTES of a command's output as text"
  ; Emacs Lisp HTTP and JSON interfaces, What json-serialize gives
  (emacs-as-harness--unicode (decode-coding-string bytes 'utf-8-unix)))

; UC-36: Let a model run a project's commands, Main success scenario steps 2 and 3 and Extensions 2a and 2b
; ADR-26: Confine commands with bubblewrap, Decision
; BR-77: No command runs unconfined without the user's approval, Rule
; BR-27: A stopped command leaves nothing running, Examples 1 and 2
; IO-104: Arguments and results of run_command, Format and Each field: status and output, and the paragraph on the writer
; UL-17: Confined command
; DD-24: Command settings
; ADR-5: Send provider requests asynchronously, Consequences
; Confined commands and a separate Emacs, Ending bubblewrap ends every process it started
; Confined commands and a separate Emacs, The output of a command, kept at both ends
; Confined commands and a separate Emacs, Files outside a sparse checkout, and a process ended while it is waited for
(defun emacs-as-harness--run-command (context arguments give)
  "Run the command of ARGUMENTS as a Confined command, and give how it ended."
  ; IO-104: Arguments and results of run_command, Each field: command
  (when (string-search "\0" (plist-get arguments :command))
    (error "the command holds a null character"))
  (let* (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
         (file-name-handler-alist nil)
         ; BR-77: No command runs unconfined without the user's approval, Rule
         (program (or (emacs-as-harness--bwrap)
                      (error "cannot run a command: bubblewrap (bwrap) is not installed")))
         (tree (file-name-as-directory (plist-get context :root)))
         (limit emacs-as-harness-command-output)
         (head (/ limit 2))
         (left 0)
         (late nil)
         (process nil)
         (timer nil)
         (unfollow #'ignore)
         (temporary nil)
         (output nil))
    (cl-labels
        ((cut ()
           (when (< limit (buffer-size))
             (let ((from (1+ head))
                   (to (- (point-max) (- limit head))))
               (cl-incf left (- to from))
               (delete-region from to))))
         (content (status)
           (with-current-buffer output
             (cut)
             (concat
              (format "exit %s\n" status)
              (if (= left 0)
                  (emacs-as-harness--command-text (buffer-string))
                (let ((first (emacs-as-harness--command-text
                              (buffer-substring 1 (1+ head)))))
                  (concat first
                          (unless (or (string-empty-p first) (string-suffix-p "\n" first))
                            "\n")
                          (format "%d bytes left out\n" left)
                          (emacs-as-harness--command-text
                           (buffer-substring (1+ head) (point-max)))))))))
         ; IO-104: Arguments and results of run_command, Format and Each field: status and output, and the paragraph on the writer
         (result ()
           (let* ((status (cond ((or late (process-live-p process)) "stopped")
                                ((eq (process-status process) 'signal)
                                 (+ 128 (process-exit-status process)))
                                (t (process-exit-status process))))
                  (said (content status)))
             (if (and (eql status 1)
                      (string-match "\\`exit 1\n\\(bwrap: .*\\)" said))
                 ; BR-77: No command runs unconfined without the user's approval, Example 2
                 (list 'error (concat "cannot run a command: " (match-string 1 said)))
               (list 'result
                     ; IO-104: Arguments and results of run_command, the paragraph on the writer
                     (if (and (not (eql status 0))
                              (let ((case-fold-search t))
                                (string-match-p emacs-as-harness--blocked-words said)))
                         (concat said (unless (string-suffix-p "\n" said) "\n")
                                 "possibly blocked by confinement\n")
                       said)))))
         ; UC-36: Let a model run a project's commands, Extension 2b
         (stopped (session-id)
           (when (equal session-id (plist-get context :session-id))
             ; Confined commands and a separate Emacs, Files outside a sparse checkout, and a process ended while it is waited for
             (setq give nil)
             (accept-process-output process 0 nil 1)
             (prog1 (result)
               (delete-process process)
               (clear))))
         (clear ()
           (remove-hook 'kill-emacs-hook #'drop)
           (remove-hook 'emacs-as-harness--stopping-functions #'stopped)
           (funcall unfollow)
           (when timer (cancel-timer timer))
           (when (buffer-live-p output) (kill-buffer output))
           (let ((file-name-handler-alist nil))
             (ignore-errors (delete-directory temporary t))))
         (drop ()
           (setq give nil)
           (when process (delete-process process))
           (clear))
         (ended (&rest _)
           (unless (process-live-p process)
             (when-let* ((end give))
               (setq give nil)
               (let ((said (result)))
                 (clear)
                 (funcall end said))))))
      (let ((started nil))
        (unwind-protect
            (progn
              (setq temporary (make-temp-file "emacs-as-harness-command-" t)
                    output (generate-new-buffer " *emacs-as-harness command*" t))
              (with-current-buffer output
                (set-buffer-multibyte nil))
              (let ((arguments (append (emacs-as-harness--command-arguments tree temporary)
                                       (list "sh" "-c" (plist-get arguments :command))))
                    (default-directory tree))
                (setq process
                      (emacs-as-harness--start-confined
                       "emacs-as-harness-command" program arguments
                       (emacs-as-harness--guarded
                        (lambda (_ bytes)
                          (when (buffer-live-p output)
                            (with-current-buffer output
                              (goto-char (point-max))
                              (insert bytes)
                              ; IO-104: Arguments and results of run_command, Each field: output
                              (when (< (* 2 limit) (buffer-size))
                                (cut))))))
                       (emacs-as-harness--guarded #'ended))))
              (add-hook 'kill-emacs-hook #'drop)
              ; UC-36: Let a model run a project's commands, Extension 2b
              (add-hook 'emacs-as-harness--stopping-functions #'stopped)
              (setq unfollow (emacs-as-harness--follow (plist-get context :session-id) #'drop))
              ; UC-36: Let a model run a project's commands, Extension 2a
              (setq timer (run-at-time emacs-as-harness-command-seconds nil
                                       (emacs-as-harness--guarded
                                        (lambda ()
                                          (when (process-live-p process)
                                            (setq late t)
                                            (kill-process process))))))
              (ignore-errors (process-send-eof process))
              (setq started t))
          (unless started (drop)))))))

;;; Artifacts

; IO-142: Arguments and result of show_artifact, Each field: cell
(defun emacs-as-harness--artifact-number (cell)
  "The number CELL is, or nil"
  (and (string-match-p (concat "\\`[-+−]?\\(?:[0-9]\\{1,3\\}\\(?:,[0-9]\\{3\\}\\)+\\|[0-9]+\\)"
                               "\\(?:\\.[0-9]+\\)?%?\\'")
                       cell)
       (string-to-number (string-replace
                          "−" "-" (string-replace "," "" (string-remove-prefix "+" cell))))))

; IO-142: Arguments and result of show_artifact, Each field: chart
(defun emacs-as-harness--artifact-numbers-p (rows column)
  "Whether COLUMN of ROWS holds a number, and else only numbers and empty cells"
  (let ((some nil))
    (and (seq-every-p (lambda (row)
                        (let ((cell (nth column row)))
                          (or (equal cell "")
                              (and (emacs-as-harness--artifact-number cell)
                                   (setq some t)))))
                      rows)
         some)))

; IO-142: Arguments and result of show_artifact, Format, names and row, and Each field: cell
(defun emacs-as-harness--artifact-cells (line count)
  "The cells of LINE of a table of COUNT columns, or its names where COUNT is nil"
  (let ((cells nil)
        (begun ""))
    (cl-loop for (piece . more) on (split-string line "|")
             do (setq begun (concat begun piece))
             (if (and more (string-suffix-p "\\" begun))
                 (setq begun (concat (substring begun 0 -1) "|"))
               (push (string-trim begun) cells)
               (setq begun "")))
    (setq cells (nreverse cells))
    (cl-flet ((extra (cell)
                (and (equal cell "") (or (not count) (< count (length cells))))))
      (when (and (string-prefix-p "|" line) (extra (car cells)))
        (pop cells))
      (when (and (string-suffix-p "|" line) (extra (car (last cells))))
        (setq cells (butlast cells))))
    cells))

; IO-142: Arguments and result of show_artifact, the paragraph on the writer, "[count] characters, and at most"
(defun emacs-as-harness--artifact-limit (what count limit)
  "Signal that WHAT has too many characters where COUNT is over LIMIT"
  (when (< limit count)
    (error "%s has %d characters, and at most %d" what count limit)))

; IO-142: Arguments and result of show_artifact, the paragraph on the writer, "no column of numbers for the chart"
(defun emacs-as-harness--artifact-no-numbers (names rows)
  "Signal that no column of ROWS under NAMES can be drawn"
  (let* ((columns (number-sequence 1 (1- (length names))))
         (column (or (seq-find (lambda (column)
                                 (seq-some (lambda (row)
                                             (emacs-as-harness--artifact-number (nth column row)))
                                           rows))
                               columns)
                     1))
         (row (or (seq-position rows nil
                                (lambda (row _)
                                  (let ((cell (nth column row)))
                                    (not (or (equal cell "")
                                             (emacs-as-harness--artifact-number cell))))))
                  0)))
    (error "no column of numbers for the chart: row %d of %s is %s"
           (1+ row) (nth column names) (nth column (nth row rows)))))

; BR-49: A request to a Tool is checked whole before the user is asked, Rule
; IO-142: Arguments and result of show_artifact, Format, Each field, and the paragraph on the writer
(defun emacs-as-harness--artifact-of (arguments)
  "The Artifact ARGUMENTS of show_artifact ask for, or signal its first fault.
It is a plist of the :title, the :text or nil, the :names of the columns, the
:rows, the :chart or nil, and the columns drawn as :series."
  (pcase-let (((map :title :table :chart :text) arguments))
    (when (or (string-blank-p title) (string-search "\n" title))
      (error "title is empty, or more than one line"))
    (emacs-as-harness--artifact-limit "title" (length title) 100)
    (when text
      (emacs-as-harness--artifact-limit "text" (length text) 10000))
    (unless (member chart '(nil "bars" "line"))
      (error "chart is bars or line"))
    ; IO-142: Arguments and result of show_artifact, Each field: row
    (let* ((lines (seq-remove (lambda (line)
                                (string-match-p "\\`\\(?:[-:|+ ]*\\|``` *[^ |`]*\\)\\'" line))
                              (mapcar #'string-trim (string-lines table))))
           (names (and lines (emacs-as-harness--artifact-cells (car lines) nil)))
           (width (length names))
           (rows nil)
           (series nil))
      (unless (cdr lines)
        (error "table has no row"))
      ; IO-142: Arguments and result of show_artifact, the paragraph on the writer, "the first of these that there is, and of several rows the first"
      (when (< 20 width)
        (error "table has %d columns, and at most 20" width))
      (cl-loop for name in names
               for number from 1
               do (emacs-as-harness--artifact-limit
                   (format "the name of column %d" number) (length name) 200))
      (when (< 500 (length (cdr lines)))
        (error "table has %d rows, and at most 500" (length (cdr lines))))
      (setq rows (cl-loop for line in (cdr lines)
                          for number from 1
                          for cells = (emacs-as-harness--artifact-cells line width)
                          unless (= width (length cells))
                          do (error "row %d has %d cells, and there are %d columns"
                                    number (length cells) width)
                          do (cl-loop for cell in cells
                                      for name in names
                                      do (emacs-as-harness--artifact-limit
                                          (format "row %d of %s" number name) (length cell) 200))
                          collect cells))
      (when chart
        (when (= width 1)
          (error "a chart needs a column of numbers after the first column, and the table has 1 column"))
        (setq series (seq-take (seq-filter (lambda (column)
                                             (emacs-as-harness--artifact-numbers-p rows column))
                                           (number-sequence 1 (1- width)))
                               4))
        (unless series
          (emacs-as-harness--artifact-no-numbers names rows))
        (when (and (equal chart "bars") (< 50 (length rows)))
          (error "bars take at most 50 rows, and the table has %d" (length rows))))
      (list :title title
            :text (and text (not (string-blank-p text)) text)
            :names names :rows rows :chart chart :series series))))

; IO-142: Arguments and result of show_artifact, Each field: content
; UC-104: Have a Conversation show a table or a chart, Main success scenario step 2 and Extension 2a
(defun emacs-as-harness--show-artifact (_context arguments give)
  "Give what the model reads of the Artifact that ARGUMENTS ask for"
  (pcase-let (((map :title :names :rows :chart :series)
               (emacs-as-harness--artifact-of arguments)))
    (funcall give
             (list 'result
                   (format "The user can see it: %s, %d rows%s"
                           title (length rows)
                           (if chart
                               (format ", %s of %s" chart
                                       (mapconcat (lambda (column) (nth column names))
                                                  series ", "))
                             ""))))))

; IO-142: Arguments and result of show_artifact, Each field: description and parameter descriptions
; ADR-28: Draw an Artifact from data, not from a model's code, Decision
; DD-11: Tool effect, reads
(emacs-as-harness-define-tool "show_artifact"
  :description "Show the user a table, and a chart drawn from it, in a Buffer of its own; use it where they ask for a chart, a table, or something to look at. The same title again replaces what was shown under it. Do not repeat the table in your answer."
  :parameters '(("title" :type string :description "Title, one line")
                ("table" :type string :description "The table, one row to a line, the names of the columns first, with | between the cells, as in: File | Lines")
                ("chart" :type string :optional t :description "bars or line: draws each column of numbers, over the names in the first column; no chart where left out")
                ("text" :type string :optional t :description "Plain text to stand above it"))
  :effect 'reads :function #'emacs-as-harness--show-artifact)

; IO-104: Arguments and results of run_command, Format and Each field: description and command
; IO-150: The form that declares a Tool, Format
; DD-11: Tool effect
(emacs-as-harness-define-tool "run_command"
  :description "Run a shell command in the Project; it can write only to the Project and has no network"
  :parameters '(("command" :type string :description "The command, as sh reads it"))
  :effect 'runs
  :function #'emacs-as-harness--run-command)

; ADR-16: Build the harness's own features as Extensions, Decision
(provide 'emacs-as-harness-tools)
;;; emacs-as-harness-tools.el ends here
