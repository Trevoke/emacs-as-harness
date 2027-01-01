;;; emacs-as-harness-review.el --- The review of a Worktree's changes -*- lexical-binding: t -*-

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

; ADR-16: Build the harness's own features as Extensions, Decision
(require 'vc-git)
(require 'emacs-as-harness)
(require 'emacs-as-harness-escape)
(require 'emacs-as-harness-views)

; UC-116: Merge a Worktree's changes into the project, Extension 2b
(defvar-local emacs-as-harness-review--tree nil
  "The tree of the files the review shows.")

; ADR-16: Build the harness's own features as Extensions, Decision
(defvar-local emacs-as-harness-review--session-id nil
  "The session_id of the Conversation the review shows the changes of.")

; UC-116: Merge a Worktree's changes into the project, Stakeholders and interests, i1
(defvar-local emacs-as-harness-review--base nil
  "The commit the review is against.")

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
(defvar-local emacs-as-harness-review--files nil
  "The files the review shows as changed.")

; UC-116: Merge a Worktree's changes into the project, Stakeholders and interests, i1
(defvar-local emacs-as-harness-review--tick nil
  "The `buffer-chars-modified-tick' of the review as it was filled.")

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
(defvar-local emacs-as-harness-review--branch nil
  "The branch the review names.")

; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule
(defvar-local emacs-as-harness-review--left-out nil
  "The files the review names as left out, each with its stamp.")

; UI-182: The review of a Worktree's changes, "with C-c C-k goes to the field of the [[UL-1][Conversation]]'s view"
(defun emacs-as-harness-review-comment ()
  "Go to the field of the view of the Conversation whose changes are shown."
  (interactive nil emacs-as-harness-review-mode)
  (emacs-as-harness-views-open emacs-as-harness--shows-session-id)
  (goto-char (point-max)))

; UI-182: The review of a Worktree's changes, its words
; Git snapshots of a working tree, Keys and commands in a review
(defvar-keymap emacs-as-harness-review-mode-map
  :doc "Keys of the review of a Worktree's changes."
  "C-c C-c" #'emacs-as-harness-review-merge
  "C-c C-k" #'emacs-as-harness-review-comment
  "C-c C-r" #'emacs-as-harness-review
  "g" #'emacs-as-harness-review
  "<remap> <diff-hunk-kill>" #'undefined
  "<remap> <diff-file-kill>" #'undefined)

(define-minor-mode emacs-as-harness-review-mode
  "Mode of the review of a Worktree's changes."
  :interactive nil)

; Git snapshots of a working tree, What can keep a change out of a diff of two trees, or take lines from it
(defun emacs-as-harness-review--git (directory &rest arguments)
  "What Git says to ARGUMENTS in DIRECTORY, names and text as they are."
  (let ((coding-system-for-read 'utf-8-unix))
    (apply #'emacs-as-harness--git directory '("GIT_DIFF_OPTS")
           "-c" "core.quotePath=false" "-c" "diff.orderFile=/dev/null"
           arguments)))

; UC-116: Merge a Worktree's changes into the project, Stakeholders and interests, i1
; Git snapshots of a working tree, What can keep a change out of a diff of two trees, or take lines from it
; Git snapshots of a working tree, A file named as a revision stops Git
(defun emacs-as-harness-review--diff (directory old new &rest options)
  "What \"git diff\" with OPTIONS says in DIRECTORY of NEW against OLD."
  (apply #'emacs-as-harness-review--git directory
         "diff" "--no-renames" "--ignore-submodules=none"
         (append options (list old new "--"))))

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
(defun emacs-as-harness-review--changed (directory old new)
  "The files that differ between OLD and NEW in DIRECTORY."
  (split-string (emacs-as-harness-review--diff directory old new "--name-only" "-z")
                "\0" t))

; UI-182: The review of a Worktree's changes, cases 3, 4, 6 to 11, 21, and 22
(defun emacs-as-harness-review--left (words files)
  "The line that says WORDS of FILES, or nil where there is none."
  (when files
    (format "%s: %s\n" words (emacs-as-harness--first-five files))))

; UI-182: The review of a Worktree's changes, case 6
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness-review--filter-p (worktree name)
  "Whether a filter NAME is configured in WORKTREE."
  (seq-some (lambda (key)
              (pcase-let ((`(,status ,output ,_)
                           (emacs-as-harness--run-git
                            worktree nil "config" "--get" (format "filter.%s.%s" name key))))
                (and (eql 0 status) (not (string-blank-p output)))))
            '("clean" "smudge" "process")))

; UI-182: The review of a Worktree's changes, case 6
; Git snapshots of a working tree, Which files a filter rewrites
(defun emacs-as-harness-review--filtered (worktree base tree)
  "The files changed from BASE to TREE that a filter of WORKTREE rewrites."
  (let ((changed (seq-keep (pcase-lambda (`(,old ,new ,_ ,_ ,_ ,file))
                             (and (or (string-prefix-p "100" old) (string-prefix-p "100" new))
                                  file))
                           (emacs-as-harness-review--entries worktree "diff-tree" base tree)))
        (known (make-hash-table :test #'equal)))
    (seq-mapcat
     (lambda (files)
       (cl-loop for (file _ name)
                on (split-string (apply #'emacs-as-harness-review--git worktree
                                        "check-attr" "-z" "filter" "--" files)
                                 "\0")
                by #'cdddr
                while name
                ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
                when (car (with-memoization (gethash name known)
                            (list (emacs-as-harness-review--filter-p worktree name))))
                collect file))
     (seq-partition changed 500))))

; UI-182: The review of a Worktree's changes, case 3
; IO-101: The ignored files a Worktree is given
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness-review--written-since (worktree files)
  "Those of FILES of WORKTREE that are no copy left as it was given.
All of them where it was given none."
  (let* (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
         (file-name-handler-alist nil)
         (mark (emacs-as-harness--given-mark worktree))
         (given (file-attributes mark))
         (copies (make-hash-table :test #'equal)))
    (if (not given)
        files
      (with-temp-buffer
        (let ((coding-system-for-read 'utf-8-unix))
          (insert-file-contents mark))
        (dolist (name (split-string (buffer-string) "\0" t))
          (puthash name t copies)))
      (seq-filter
       (lambda (name)
         (when-let* ((attributes (file-attributes (concat worktree name))))
           (or (not (gethash name copies))
               ; Git snapshots of a working tree, A copy keeps the time of its original, not of its writing
               (time-less-p (file-attribute-status-change-time given)
                            (file-attribute-status-change-time attributes)))))
       files))))

; UI-182: The review of a Worktree's changes, case 13
; UC-116: Merge a Worktree's changes into the project, Stakeholders and interests, i1
; Git snapshots of a working tree, A diff can leave out what a model wrote
; Git snapshots of a working tree, Where Git reads that a file is binary
; Git snapshots of a working tree, A file named as a revision stops Git
(defun emacs-as-harness-review--shown-diff (worktree base tree)
  "The diff of WORKTREE that shows TREE against BASE."
  (let* ((empty (emacs-as-harness--git-id
                 (emacs-as-harness--git worktree nil "hash-object" "-t" "tree" "/dev/null")))
         (process-environment (append (list (concat "GIT_ATTR_SOURCE=" empty)
                                            "GIT_ATTR_NOSYSTEM=1")
                                      process-environment)))
    (emacs-as-harness-review--git
     worktree "-c" "core.attributesFile=/dev/null" "-c" "core.bigFileThreshold=512m"
     "diff" "--no-renames" "--ignore-submodules=none"
     "--no-ext-diff" "--no-textconv" "--no-color" "--unified=3" "--submodule=short"
     "--src-prefix=a/" "--dst-prefix=b/" base tree "--")))

; UI-182: The review of a Worktree's changes, its words and cases 1, 3, 4, 6 to 11, 21, and 22
; UC-116: Merge a Worktree's changes into the project, Stakeholders and interests, i1
; Git snapshots of a working tree, A diff can leave out what a model wrote
(defun emacs-as-harness-review--text (worktree base tree files branch large made within)
  "What the review of WORKTREE says of TREE against BASE, for BRANCH.
FILES are those that differ, LARGE the new files too large to be in TREE, MADE
the repositories left out of it, and WITHIN the folders of the Project that are
repositories.  Return (LEFT . TEXT), LEFT being the files and folders the text
names as left out or not merged, each with its stamp."
  (let* ((count (length files))
         (listed (split-string (emacs-as-harness-review--git
                                worktree "ls-files" "-o" "-i" "--exclude-standard" "-z")
                               "\0" t))
         ; UI-182: The review of a Worktree's changes, case 18
         ; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Rule and Examples 2 to 4
         (auto-saves (seq-filter
                      #'emacs-as-harness--auto-save-file-p
                      (append (emacs-as-harness--new-files worktree nil) listed)))
         (ignored (emacs-as-harness-review--written-since
                   worktree
                   (seq-remove
                    (lambda (name)
                      (or (emacs-as-harness--auto-save-file-p name)
                          (emacs-as-harness--lock-file-p worktree name)))
                    listed))))
    (cons
                                        ; UC-94: Remove a Worktree, Minimal guarantee
                                        ; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule
     (mapcar (lambda (name)
               (cons name (emacs-as-harness-review--stamp worktree name)))
             ; UI-182: The review of a Worktree's changes, case 21, "not merged"
             (append ignored auto-saves large made within))
     (concat
      (if (= count 0)
          "No changes.\n"
        (format "%d %s changed for %s — C-c C-c merge, C-c C-k comment\n"
                count (if (= count 1) "file" "files") branch))
      (emacs-as-harness-review--left "Left out, since Git ignores them" ignored)
                                        ; UI-182: The review of a Worktree's changes, cases 18 and 19
      (emacs-as-harness-review--left "Left out, being auto-save files of Emacs" auto-saves)
      (emacs-as-harness-review--left "Left out, being over 50 MB" large)
                                        ; UI-182: The review of a Worktree's changes, cases 10 and 11
      (emacs-as-harness-review--left "Left out, being Git repositories of their own" made)
                                        ; UI-182: The review of a Worktree's changes, cases 21 and 22
      (emacs-as-harness-review--left
       "Git repositories made in folders of the Project, not merged" within)
      (emacs-as-harness-review--left "Not shown as they are, since Git filters them"
                                     (emacs-as-harness-review--filtered worktree base tree))
      (when (> count 0)
        (concat "\n"
                (emacs-as-harness-review--shown-diff worktree base tree)))))))

; UI-182: The review of a Worktree's changes, "against the files as they were when the Worktree was made, or last merged"
; Git snapshots of a working tree, Finding what a Worktree was last merged at
; UI-182: The review of a Worktree's changes, case 5
(defun emacs-as-harness-review--find-base (worktree)
  "The commit the changes of WORKTREE are against, or nil."
  (and (emacs-as-harness--head worktree)
       (emacs-as-harness--last-own-commit worktree "HEAD")))

; UI-182: The review of a Worktree's changes, its words
; Git snapshots of a working tree, Keys and commands in a review
(defun emacs-as-harness-review--find-branch (root)
  "The branch checked out in ROOT, or the commit where none is."
  (string-trim-right
   (or (ignore-errors
         (emacs-as-harness--git root nil "symbolic-ref" "-q" "--short" "HEAD"))
       (emacs-as-harness--git root nil "rev-parse" "--short" "HEAD"))))

; UI-182: The review of a Worktree's changes, "A character of the diff that cannot be seen, or that turns the direction of the text, is shown by its number"
; UI-149: The question before an Extension of one file is loaded, "line breaks, spaces, and tabs are shown as they are"
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness-review--show-unseen (start end)
  "Draw each character from START to END that cannot be seen as its number.
The text of the Buffer stays as it is."
  (remove-overlays start end 'emacs-as-harness-unseen t)
  (save-excursion
    (goto-char start)
    (let ((known (make-hash-table :test #'equal)))
      (while (re-search-forward "[^\n\t -~]" end t)
        (let* ((at (1- (point)))
               (char (char-after at))
               (context (if (= char #xfe0f)
                            (buffer-substring-no-properties
                             (max (point-min) (1- at)) (min (point-max) (+ at 2)))
                          (string char)))
               (number (format "\\N{U+%04X}" char)))
          (when (eq 'yes (with-memoization (gethash context known)
                          (if (string-search number
                                             (emacs-as-harness-escape-widthless
                                              (emacs-as-harness-escape-unseen context t)))
                              'yes 'no)))
            (let ((overlay (make-overlay at (point))))
              (overlay-put overlay 'emacs-as-harness-unseen t)
              (overlay-put overlay 'display number))))))))

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 1, Extension 1a, and Minimal guarantee
; UI-182: The review of a Worktree's changes, its words and cases 5, 12, and 20
; IO-93: Where a Worktree and its branch are, Format
(defun emacs-as-harness-review--fill (session-id words)
  "Bring the review of SESSION-ID up to date, and return its Buffer.
Return nil where there is no Worktree.  Where its files cannot be written as a
tree, signal a `user-error' that begins with WORDS."
  (let* ((root (plist-get (emacs-as-harness-conversation session-id) :root))
         (worktree (emacs-as-harness--worktree session-id root)))
    (when worktree
      (let* ((worktree (file-name-as-directory worktree))
             (base (emacs-as-harness-review--find-base worktree))
             (large nil)
             (made nil)
             (within nil)
                                        ; UL-18: Snapshot, definition
             (tree (and base
                        (condition-case failure
                            (unwind-protect
                                (progn
                                        ; UI-182: The review of a Worktree's changes, case 20
                                  (message "Preparing the review; C-g gives up.")
                                  (emacs-as-harness--write-tree
                                   worktree (lambda (names folders others)
                                              (setq large names
                                                    made folders
                                                    within others))))
                              (message nil))
                                        ; UI-182: The review of a Worktree's changes, case 12
                                        ; UC-94: Remove a Worktree, Minimal guarantee
                          (error (user-error "%s: %s." words
                                             (string-remove-suffix
                                              "." (error-message-string failure)))))))
             (files (and base (emacs-as-harness-review--changed worktree base tree)))
             (branch (and base (emacs-as-harness-review--find-branch root)))
             (text (if base
                       (emacs-as-harness-review--text
                        worktree base tree files branch large made within)
                                        ; UI-182: The review of a Worktree's changes, case 5
                     '(nil . "No commit of the harness is left on this branch.\n")))
             (buffer (get-buffer-create (emacs-as-harness-review--name session-id))))
        (with-current-buffer buffer
          (let ((inhibit-read-only t))
                                        ; UC-116: Merge a Worktree's changes into the project, Stakeholders and interests, i1
            (buffer-disable-undo)
            (delete-all-overlays)
            (erase-buffer)
            (insert (cdr text))
            (set-buffer-modified-p nil))
          (goto-char (point-min))
                                        ; Git snapshots of a working tree, Keys and commands in a review
          (setq buffer-read-only t)
          (diff-mode)
                                        ; UI-182: The review of a Worktree's changes, "A character of the diff that cannot be seen, or that turns the direction of the text, is shown by its number"
                                        ; A text that grows, in an ordinary Emacs Buffer, An overlay on each character of a large text takes long and much memory
          ; A text that grows, in an ordinary Emacs Buffer, Deferred fontification is decided by the timer
          (setq-local jit-lock-defer-time nil
                      jit-lock-defer-timer nil)
          (jit-lock-register #'emacs-as-harness-review--show-unseen)
                                        ; Git snapshots of a working tree, diff-mode takes the user from a review to the file
          (setq default-directory worktree)
          (setq emacs-as-harness--shows-session-id session-id
                emacs-as-harness-review--session-id session-id
                emacs-as-harness-review--base base
                emacs-as-harness-review--tree tree
                emacs-as-harness-review--files files
                emacs-as-harness-review--branch branch
                emacs-as-harness-review--left-out (car text))
          (emacs-as-harness-review-mode)
          (setq emacs-as-harness-review--tick (buffer-chars-modified-tick)))
        buffer))))

(defun emacs-as-harness-review--name (session-id)
  "The name of the Buffer of the review of SESSION-ID."
  (format "*review of %s*" session-id))

; UC-94: Remove a Worktree, Extension 1a
; UI-133: The question before unmerged work is removed, "with the review shown beside the question"
(defun emacs-as-harness-review--show (buffer)
  "Show the review in BUFFER, unless it is in the selected window."
  (unless (eq buffer (window-buffer))
    (pop-to-buffer buffer t)))

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 1, Extension 1a, and Minimal guarantee
; UI-186: The command that reviews a Worktree's changes
; UI-182: The review of a Worktree's changes, its words and cases 2, 5, and 12
; IO-93: Where a Worktree and its branch are, Format
(defun emacs-as-harness-review ()
  "Show the changes of the Conversation's Worktree as one diff."
  ; UI-166: The Artifact of a table or a chart, "run them there as in the view"
  (interactive nil emacs-as-harness-views-mode emacs-as-harness-review-mode
               emacs-as-harness-artifacts-mode)
  (if-let* ((session-id (or emacs-as-harness-view-session-id
                            emacs-as-harness-views--beside
                            emacs-as-harness-review--session-id)))
      (if-let* ((buffer (emacs-as-harness-review--fill session-id "Cannot review")))
          (emacs-as-harness-review--show buffer)
        (message "This Conversation has no Worktree."))
    ; UI-131: The reply once a Worktree is removed, or not, case 4
    (message "There is no Conversation here.")))

; UC-94: Remove a Worktree, Success guarantee
; Git snapshots of a working tree, A folder without write permission keeps a Worktree from being removed
(defun emacs-as-harness-review--open-folders (worktree)
  "Let the owner of each folder of WORKTREE read, write, and enter it."
  (let (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
        (file-name-handler-alist nil)
        ; BR-77: No command runs unconfined without the user's approval, Rule
        (default-directory "/")
        (exec-path (default-value 'exec-path)))
    (call-process find-program nil nil nil worktree
                  "-type" "d" "!" "-perm" "-u+rwx" "-exec" "chmod" "u+rwx" "{}" ";")))

; UC-94: Remove a Worktree, Extension 1a and Minimal guarantee
; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule and Examples 5 and 6
(defun emacs-as-harness-review--ids (worktree &rest arguments)
  "The ids Git gives for ARGUMENTS in WORKTREE, or none where it fails."
  (pcase-let ((`(,status ,output ,_)
               (apply #'emacs-as-harness--run-git worktree nil arguments)))
    (and (eql 0 status) (split-string output "\n" t))))

; UC-94: Remove a Worktree, Minimal guarantee
; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule
; Git snapshots of a working tree, Which commits go with a Worktree
(defun emacs-as-harness-review--put-aside (worktree)
  "The commits that hold what Git put aside in WORKTREE for a rebase or a merge."
  (seq-mapcat
   (lambda (name)
     (let ((file (expand-file-name
                  (car (emacs-as-harness-review--ids worktree "rev-parse" "--git-path" name))
                  worktree)))
       (when (file-regular-p file)
         (with-temp-buffer
           (insert-file-contents file)
           (seq-filter (lambda (word) (string-match-p "\\`[0-9a-f]+\\'" word))
                       (split-string (buffer-string)))))))
   '("rebase-merge/autostash" "rebase-apply/autostash" "MERGE_AUTOSTASH")))

; UC-94: Remove a Worktree, Extension 1a and Minimal guarantee
; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule and Examples 5 and 6
; BR-69: A Worktree's branch goes with it once merged, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Git snapshots of a working tree, Which commits go with a Worktree
(defun emacs-as-harness-review--commits-lost (session-id worktree base tree)
  "The user's commits that removing WORKTREE, of SESSION-ID, would lose.
BASE is the commit the review is against, and TREE that of the present files.
Return each as (ID . SUBJECT), the newest first."
  (let* ((own (concat "harness/" session-id))
         (tips (append
                (seq-mapcat
                 (lambda (ref)
                   (append (emacs-as-harness-review--ids worktree "rev-parse" "-q" "--verify" ref)
                           (emacs-as-harness-review--ids worktree "rev-list" "-g" ref "--")))
                 (list "HEAD" (concat "refs/heads/" own)))
                (emacs-as-harness-review--put-aside worktree)))
         (stashed (emacs-as-harness-review--ids worktree "rev-list" "-g" "refs/stash" "--"))
         (commits
          (seq-keep
           (lambda (line)
             (pcase-let ((`(,id ,committer ,subject) (split-string line "\0")))
               (unless (equal committer "emacs-as-harness <emacs-as-harness>")
                 (cons id subject))))
           (split-string
            (apply #'emacs-as-harness-review--git worktree
                   "rev-list" "--no-commit-header" "--ignore-missing" "--encoding=UTF-8"
                   "--format=%H%x00%cn <%ce>%x00%s"
                   (append (delete-dups tips)
                           (list "--not" base)
                           stashed
                           (list (concat "--exclude=" own) "--branches" "--remotes" "--tags"
                                 "--glob=refs/emacs-as-harness/" "--")))
            "\n" t))))
    (seq-filter
     (lambda (commit)
       (when-let* ((held (seq-keep
                          (pcase-lambda (`(,_ ,new ,_ ,_ ,_ ,file))
                            (and (not (equal new "000000")) file))
                          (emacs-as-harness-review--entries
                           worktree "diff-tree" "--no-commit-id" "--root"
                           "--diff-merges=first-parent" (car commit)))))
         (seq-intersection
          (seq-intersection
           held (emacs-as-harness-review--changed worktree (car commit) tree))
          (emacs-as-harness-review--changed worktree base (car commit)))))
     commits)))

; UC-94: Remove a Worktree, Extension 1a and Minimal guarantee
; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule and Examples 7 and 8
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun emacs-as-harness-review--staged-lost (worktree base tree)
  "The staged versions in WORKTREE that neither BASE nor TREE holds.
Return each as an entry of `emacs-as-harness-review--entries'."
  (cl-flet ((staged (against)
              (seq-remove (lambda (entry) (equal (nth 1 entry) "000000"))
                          (emacs-as-harness-review--entries
                           worktree "diff-index" "--cached" "--ita-invisible-in-index"
                           against))))
    (let ((present (mapcar (lambda (entry) (nth 5 entry)) (staged tree))))
      (seq-filter (lambda (entry) (member (nth 5 entry) present))
                  (staged base)))))

; UI-182: The review of a Worktree's changes, cases 14 to 17
; Git snapshots of a working tree, Keys and commands in a review
(defun emacs-as-harness-review--also-lost (commits files)
  "Say under the first line of the review that COMMITS and FILES would be lost."
  (when (or commits files)
    (let ((inhibit-read-only t))
      (save-excursion
        (goto-char (point-min))
        (forward-line 1)
        (insert (concat (emacs-as-harness-review--left
                         "Also lost: commits on no other branch" (mapcar #'cdr commits))
                        (emacs-as-harness-review--left "Also lost: staged files" files))))
      (set-buffer-modified-p nil))
    ; UC-116: Merge a Worktree's changes into the project, Stakeholders and interests, i1
    (setq emacs-as-harness-review--tick (buffer-chars-modified-tick))))

; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule and Examples 1 to 8
; BR-69: A Worktree's branch goes with it once merged, Rule
; UI-133: The question before unmerged work is removed, its words, cases 1 to 4, and 6 to 9
; IO-93: Where a Worktree and its branch are, Format
(defun emacs-as-harness-review--changes-lost (session-id)
  "What the review of SESSION-ID shows that a removal would lose, or nil.
Return (QUESTION REVIEW TREE LEFT COMMITS STAGED): the question to ask, the
Buffer of the review, the tree it shows, the files it leaves out with their
stamps, and the commits and staged versions that would be lost."
  (with-current-buffer (emacs-as-harness-review--fill session-id "Not removed")
    (let* ((base emacs-as-harness-review--base)
           (tree emacs-as-harness-review--tree)
           (left emacs-as-harness-review--left-out)
           (commits (and base (emacs-as-harness-review--commits-lost
                               session-id default-directory base tree)))
           (staged (and base (emacs-as-harness-review--staged-lost
                              default-directory base tree)))
           (files (mapcar (lambda (entry) (nth 5 entry)) staged))
           ; UI-133: The question before unmerged work is removed, cases 7 and 9
           (count (length (seq-uniq (append emacs-as-harness-review--files files))))
           (question
            (cond
             ; UI-133: The question before unmerged work is removed, case 4
             ((not base)
              "It cannot be told what this loses. Remove it? ")
             ; UI-133: The question before unmerged work is removed, its words and cases 1, 2, 7, and 9
             ((> count 0)
              (format "This loses unmerged changes in %d %s%s. Remove it? "
                      count (if (= count 1) "file" "files")
                      (if left ", and the files left out" "")))
             ; UI-133: The question before unmerged work is removed, cases 6 and 8
             (commits
              (format "This loses commits on no other branch%s. Remove it? "
                      (if left ", and the files left out" "")))
             ; UI-133: The question before unmerged work is removed, case 3
             (left
              "This loses the files left out. Remove it? "))))
      (emacs-as-harness-review--also-lost commits files)
      ; UC-94: Remove a Worktree, Minimal guarantee
      (and question (list question (current-buffer) tree left commits staged)))))

; UC-94: Remove a Worktree, Minimal guarantee
; Git snapshots of a working tree, What is mounted at or below a Worktree is deleted with it
(defvar emacs-as-harness-review--mountinfo "/proc/self/mountinfo"
  "The file in which Linux names what is mounted.")

; UC-94: Remove a Worktree, Extension 2a and Minimal guarantee
; UI-131: The reply once a Worktree is removed, or not, case 3
; Git snapshots of a working tree, What is mounted at or below a Worktree is deleted with it
(defun emacs-as-harness-review--refuse-mounts (worktree)
  "Signal an error where something is mounted at or below WORKTREE."
  (let (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
        (file-name-handler-alist nil))
    (when (file-exists-p emacs-as-harness-review--mountinfo)
      (let ((top (file-name-as-directory (file-truename worktree))))
        (with-temp-buffer
          (let ((coding-system-for-read
                 (or file-name-coding-system default-file-name-coding-system))
                (format-alist nil)
                (after-insert-file-functions nil))
            (insert-file-contents emacs-as-harness-review--mountinfo))
          (while (re-search-forward "^\\(?:[^ \n]+ \\)\\{4\\}\\([^ \n]+\\)" nil t)
            (when (string-prefix-p
                   top
                   (file-name-as-directory
                    (replace-regexp-in-string
                     "\\\\[0-7]\\{3\\}"
                     (lambda (written)
                       (string (string-to-number (substring written 1) 8)))
                     (match-string 1) t t)))
              (error "something is mounted in it"))))))))

; UI-133: The question before unmerged work is removed, case 5
; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule
(defun emacs-as-harness-review--lost (session-id worktree)
  "What removing WORKTREE, of SESSION-ID, would lose, or nil where nothing.
Where the review cannot be made, return (QUESTION) alone."
  (emacs-as-harness-review--refuse-mounts worktree)
  (emacs-as-harness-review--open-folders worktree)
  (condition-case nil
      (emacs-as-harness-review--changes-lost session-id)
    (error (list "It cannot be told what this loses. Remove it? "))))

; UC-94: Remove a Worktree, Extension 1b
; DD-25: Conversation status, running and asking
(defun emacs-as-harness-review--running-p (session-id)
  "Whether the Conversation of SESSION-ID is running or asking."
  (memq (plist-get (emacs-as-harness-conversation session-id) :status)
        '(running asking)))

; UC-94: Remove a Worktree, Extension 2a
; Git snapshots of a working tree, A Worktree whose making was killed says so
; Git snapshots of a working tree, Git writes why it locks a worktree it is making in the user's language
(defun emacs-as-harness-review--half-made-p (worktree)
  "Whether WORKTREE is locked as Git locks one it is still making."
  (let ((mark (emacs-as-harness--git-dir-file worktree "locked"))
        ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
        (file-name-handler-alist nil))
    (and (file-exists-p mark)
         (with-temp-buffer
           (insert-file-contents mark)
           (equal (buffer-string) "initializing\n")))))

; UC-94: Remove a Worktree, Main success scenario step 2, Extension 2a, and Success guarantee
; BR-69: A Worktree's branch goes with it once merged, Rule and Example 2
; ADR-10: Let the harness, not a model's command, write to Git, Decision
; UI-131: The reply once a Worktree is removed, or not, its words and case 3
(defun emacs-as-harness-review--remove (session-id root worktree)
  "Remove WORKTREE, of SESSION-ID and the Project at ROOT, and its branch."
  (let ((inhibit-quit t))
    (apply #'emacs-as-harness--git root nil
           (append '("worktree" "remove" "--force")
                   ; UC-94: Remove a Worktree, Extension 2a
                   (and (emacs-as-harness-review--half-made-p worktree) '("--force"))
                   (list worktree)))
    (emacs-as-harness--remove-worktree session-id root)
    ; UI-173: The view of one Conversation, "while it has one"
    ; UI-19: The command that removes a Worktree
    (emacs-as-harness-views--set-directory session-id)
    (when-let* ((buffer (get-buffer (emacs-as-harness-review--name session-id))))
      (quit-windows-on buffer t))
    (message "Worktree removed.")))

; UC-94: Remove a Worktree, Main success scenario, Extensions 1a to 1c, and Minimal guarantee
; UI-19: The command that removes a Worktree
; UI-131: The reply once a Worktree is removed, or not, cases 1 to 4
; IO-153: What an Extension can do with a Conversation, Each field: at
(defun emacs-as-harness-remove-worktree ()
  "Remove the Worktree of a Conversation, and ask before work is lost.
The Conversation is that of the view or the review, or of the line point is on."
  (interactive)
  (let ((session-id (or emacs-as-harness--shows-session-id
                        emacs-as-harness-view-session-id
                        (and emacs-as-harness-session-id-at-point-function
                             (funcall emacs-as-harness-session-id-at-point-function))))
        (agreed nil))
    (condition-case failure
        ; UC-94: Remove a Worktree, Minimal guarantee
        (while
            (let* ((root (and session-id
                              (plist-get (emacs-as-harness-conversation session-id) :root)))
                   (worktree (and session-id (emacs-as-harness--worktree session-id root)))
                   (lost (and worktree
                              (not (emacs-as-harness-review--running-p session-id))
                              (emacs-as-harness-review--lost session-id worktree))))
              (cond
               ; UI-131: The reply once a Worktree is removed, or not, case 4
               ((not session-id)
                (message "There is no Conversation here.")
                nil)
               ((not worktree)
                (message "This Conversation has no Worktree.")
                nil)
               ((emacs-as-harness-review--running-p session-id)
                (message "Not removed; this Conversation is still running.")
                nil)
               ((or (not lost) (equal lost agreed))
                (emacs-as-harness-review--remove session-id root worktree)
                nil)
               (t
                ; UI-133: The question before unmerged work is removed, "with the review shown beside the question" and case 5
                (if (nth 1 lost)
                    (emacs-as-harness-review--show (nth 1 lost))
                  (when-let* ((buffer (get-buffer (emacs-as-harness-review--name session-id))))
                    (quit-windows-on buffer)))
                (and (yes-or-no-p (car lost))
                     (setq agreed lost))))))
      (user-error (message "%s" (error-message-string failure)))
      (error (message "Not removed: %s."
                      (string-remove-suffix "." (error-message-string failure)))))))

; UC-116: Merge a Worktree's changes into the project, Extension 3c
; UI-120: The reply to a merge, cases 4, 5, and 6
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Git snapshots of a working tree, What a fast-forward keeps of the user's
(defun emacs-as-harness-review--refuse-the-project (root)
  "Signal why nothing can be merged into the Project at ROOT, where nothing can."
  (when-let* ((begun (car (emacs-as-harness--call-with-git root #'vc-git--cmds-in-progress))))
    (user-error "Not merged; finish or abort the %s in the Project first." begun))
  (unless (eql 0 (car (emacs-as-harness--run-git root nil "symbolic-ref" "-q" "HEAD")))
    (user-error "Not merged; no branch is checked out in the Project."))
  (unless (eql 0 (car (emacs-as-harness--run-git root nil "rev-parse" "-q" "--verify" "HEAD")))
    (user-error "Not merged; the Project has no commit yet.")))

; UI-120: The reply to a merge, case 2
; UI-182: The review of a Worktree's changes, "A character of the diff that cannot be seen, or that turns the direction of the text, is shown by its number"
(defun emacs-as-harness-review--refuse-for (words files)
  "Signal that nothing is merged, with WORDS and the names of FILES."
  (user-error "Not merged; %s: %s." words
              (mapconcat #'emacs-as-harness-escape-unseen files ", ")))

; UI-120: The reply to a merge, case 2
(defconst emacs-as-harness-review--users-own
  "you have uncommitted or unsaved changes in")

; UC-116: Merge a Worktree's changes into the project, Extension 3c
; UI-120: The reply to a merge, case 7
; IO-93: Where a Worktree and its branch are, Format
(defun emacs-as-harness-review--refuse-the-branch (session-id worktree)
  "Signal where WORKTREE, of SESSION-ID, is not on its own branch."
  (pcase-let* ((`(,status ,output ,_)
                (emacs-as-harness--run-git worktree nil "symbolic-ref" "-q" "HEAD"))
               (branch (if (eql 0 status)
                           (string-remove-prefix "refs/heads/" (string-trim-right output))
                         "no branch")))
    (unless (equal branch (concat "harness/" session-id))
      (user-error "Not merged; the Worktree is on %s, not on its own branch."
                  (emacs-as-harness-escape-unseen branch)))))

; UC-116: Merge a Worktree's changes into the project, Extension 3b and Minimal guarantee
; BR-17: User source state changes only by a change the user approved, Rule and Example 3
; UI-120: The reply to a merge, case 2
(defun emacs-as-harness-review--refuse-the-user-s (root files)
  "Signal where the user has changes of their own to one of FILES of ROOT."
  (let* ((uncommitted
          (mapcar (lambda (entry) (substring entry 3))
                  (split-string (emacs-as-harness-review--git
                                 root "status" "--porcelain" "-z" "--no-renames"
                                 "--untracked-files=all")
                                "\0" t)))
         (users
          (seq-filter (lambda (file)
                        (or (member file uncommitted)
                            (let ((file-name-handler-alist nil))
                              (find-buffer-visiting (expand-file-name file root)
                                                    #'buffer-modified-p))))
                      files)))
    (when users
      (emacs-as-harness-review--refuse-for emacs-as-harness-review--users-own users))))

; UC-116: Merge a Worktree's changes into the project, Extension 3a
; UI-120: The reply to a merge, case 1
; BR-17: User source state changes only by a change the user approved, Rule
; Git snapshots of a working tree, Merging only what changed since a commit the Worktree began with
(defun emacs-as-harness-review--merged-tree (root base ours theirs)
  "The tree of OURS with what THEIRS changed since BASE, in ROOT."
  (pcase-let* ((coding-system-for-read 'utf-8-unix)
               (`(,status ,output ,errors)
                (emacs-as-harness--run-git
                 root nil "-c" "merge.renames=false"
                 "merge-tree" "--write-tree" "--name-only" "--no-messages" "-z"
                 (concat "--merge-base=" base) ours theirs))
               (`(,tree . ,conflicts) (split-string output "\0" t)))
    (pcase status
      (0 (emacs-as-harness--git-id tree))
      (1 (emacs-as-harness-review--refuse-for "these files conflict" conflicts))
      (_ (error "%s" (emacs-as-harness--git-words output errors))))))

; BR-76: Files are edited only in the Conversation's own Worktree, Rule
; Git snapshots of a working tree, A repository that only a merge puts together
(defun emacs-as-harness-review--marked (files fold)
  "The folders of FILES, the names of a tree, that hold what makes a repository.
Each is (KEY . FOLDER).  Where FOLD, folders and names are compared without
regard to case, and KEY is FOLDER in lower case."
  (let (; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
        (file-name-handler-alist nil)
        (folders (make-hash-table :test #'equal)))
    (dolist (file files)
      (let ((below file)
            (folder nil))
        (while (setq folder (file-name-directory below))
          (setq below (directory-file-name folder))
          (let* ((key (if fold (downcase below) below))
                 (held (or (gethash key folders)
                           (puthash key (list below) folders))))
            (push (car (split-string (substring file (length folder)) "/"))
                  (cdr held))))))
    (cl-loop for key being the hash-keys of folders using (hash-values held)
             when (emacs-as-harness--repository-marks-p (cdr held) (not fold))
             collect (cons key (car held)))))

; UI-182: The review of a Worktree's changes, case 21, "not merged"
; Git snapshots of a working tree, A repository that only a merge puts together
(defun emacs-as-harness-review--repositories-merged (ours merged fold)
  "The folders that the tree MERGED makes repositories, and OURS does not.
OURS and MERGED are the names of the files of the two trees.  Names are compared
exactly, and where FOLD, a second time without regard to case."
  (sort (delete-dups
         (cl-loop for folded in (if fold '(nil t) '(nil))
                  nconc (let ((had (mapcar #'car (emacs-as-harness-review--marked
                                                  ours folded))))
                          (cl-loop for (key . folder)
                                   in (emacs-as-harness-review--marked merged folded)
                                   unless (member key had)
                                   collect folder))))
        #'string<))

; UC-116: Merge a Worktree's changes into the project, Extension 3d
; UI-182: The review of a Worktree's changes, case 21, "not merged"
; Git snapshots of a working tree, A repository that only a merge puts together
(defun emacs-as-harness-review--made-repositories (root ours merged)
  "The folders that merging the tree MERGED over OURS in ROOT makes repositories."
  (cl-flet ((files (tree)
              (split-string (emacs-as-harness-review--git
                             root "ls-tree" "-r" "-z" "--name-only" "--full-tree" tree)
                            "\0" t)))
    (emacs-as-harness-review--repositories-merged
     (files ours) (files merged)
     (equal "true\n"
            (cadr (emacs-as-harness--run-git
                   root nil "config" "--type=bool" "core.ignorecase"))))))

; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
; BR-17: User source state changes only by a change the user approved, Rule
; Git snapshots of a working tree, What a merge that gives up part way leaves
(defun emacs-as-harness-review--mode (root file)
  "The mode Git would give what is at FILE of ROOT, or nil where nothing is.
t where that is a folder, or neither file nor link, or lies below what is no
folder."
  (let ((file-name-handler-alist nil)
        (path (directory-file-name (expand-file-name root)))
        (names (split-string file "/"))
        (attributes nil))
    (while (and names
                (setq path (concat path "/" (pop names))
                      attributes (file-attributes path))
                names
                (eq t (file-attribute-type attributes))))
    (cond ((not attributes) nil)
          (names t)
          ((stringp (file-attribute-type attributes)) "120000")
          ((not (string-prefix-p "-" (file-attribute-modes attributes))) t)
          ((eq ?x (aref (file-attribute-modes attributes) 3)) "100755")
          (t "100644"))))

; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
; BR-17: User source state changes only by a change the user approved, Rule
; Git snapshots of a working tree, What a merge that gives up part way leaves
(defun emacs-as-harness-review--holds-p (root file mode commit)
  "Is what is at FILE of ROOT, byte for byte, what COMMIT puts there as MODE."
  (and (equal mode (emacs-as-harness-review--mode root file))
       (let ((file-name-handler-alist nil)
             (path (concat (file-name-as-directory (expand-file-name root)) file))
             (link (equal mode "120000")))
         (equal (if link
                    (encode-coding-string (file-symlink-p path)
                                          (or file-name-coding-system 'utf-8-unix))
                  (with-temp-buffer
                    (set-buffer-multibyte nil)
                    (insert-file-contents-literally path)
                    (buffer-string)))
                (string-to-unibyte
                 (let ((coding-system-for-read 'no-conversion))
                   (emacs-as-harness--git root nil "cat-file" (if link "blob" "--filters")
                                          (concat commit ":" file))))))))

; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
; BR-17: User source state changes only by a change the user approved, Rule
; Git snapshots of a working tree, What a merge that gives up part way leaves
(defun emacs-as-harness-review--stamp (root file)
  "What tells whether what is at FILE of ROOT was written, or nil."
  (let* ((file-name-handler-alist nil)
         (attributes (file-attributes
                      (concat (file-name-as-directory (expand-file-name root)) file))))
    (and attributes
         (list (file-attribute-type attributes)
               (file-attribute-inode-number attributes)
               (file-attribute-modification-time attributes)
               (file-attribute-status-change-time attributes)
               (file-attribute-size attributes)))))

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
; Git snapshots of a working tree, A file named as a revision stops Git
(defun emacs-as-harness-review--entries (root &rest arguments)
  "The entries Git's raw diff with ARGUMENTS names in ROOT.
Each is the old mode, the new mode, the two objects, the status, and the file."
  (mapcar (lambda (entry)
            (append (split-string (substring (car entry) 1) " ") (cdr entry)))
          (seq-partition
           (split-string (apply #'emacs-as-harness-review--git root
                                (append arguments '("-r" "-z" "--no-renames"
                                                    "--ignore-submodules=none" "--")))
                         "\0" t)
           2)))

; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
; BR-17: User source state changes only by a change the user approved, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Git snapshots of a working tree, What a merge that gives up part way leaves
(defun emacs-as-harness-review--put-back (root ours commit before)
  "Put back what a merge of COMMIT over OURS, given up, wrote in ROOT.
BEFORE has the stamp of each file of the merge, taken before it."
  (when (equal ours (emacs-as-harness--head root))
    (let* ((merged (emacs-as-harness-review--entries root "diff-tree" ours commit))
           (indexed (seq-intersection
                     merged (emacs-as-harness-review--entries root "diff-index" "--cached" ours)))
           (gone (seq-keep (pcase-lambda (`(,_ ,new ,_ ,_ ,_ ,file))
                             (and (equal new "000000") file))
                           merged))
           ; Git snapshots of a working tree, What a merge that gives up part way leaves
           (held (seq-keep (pcase-lambda (`(,_ ,new ,_ ,_ ,_ ,file))
                             (let ((stamp (emacs-as-harness-review--stamp root file)))
                               (and (not (equal stamp (cdr (assoc file before))))
                                    (ignore-errors
                                      (emacs-as-harness-review--holds-p root file new commit))
                                    (cons file stamp))))
                           merged)))
      (when indexed
        (ignore-errors
          (apply #'emacs-as-harness--git root nil "--literal-pathspecs" "reset" "-q" ours "--"
                 (mapcar (lambda (entry) (nth 5 entry)) indexed))))
      (cl-flet ((held-p (file)
                  (when-let* ((stamp (cdr (assoc file held))))
                    (equal stamp (emacs-as-harness-review--stamp root file)))))
        (pcase-dolist (`(,old ,_ ,_ ,_ ,_ ,file)
                       (sort merged
                             :key (lambda (entry)
                                    (cond ((equal (car entry) "000000") 0)
                                          ((equal (file-name-nondirectory (nth 5 entry))
                                                  ".gitattributes")
                                           1)
                                          (2)))))
          (ignore-errors
            (unless (equal (emacs-as-harness-review--stamp root file)
                           (cdr (assoc file before)))
              (if (equal old "000000")
                  (when (held-p file)
                    (let ((file-name-handler-alist nil)
                          (top (file-name-as-directory (expand-file-name root)))
                          (folder file))
                      (delete-file (concat top file))
                      (while (and (setq folder (file-name-directory folder))
                                  (setq folder (directory-file-name folder))
                                  (seq-some (lambda (name)
                                              (or (equal folder name)
                                                  (string-prefix-p (concat name "/") folder)))
                                            gone))
                        (delete-directory (concat top folder)))))
                (when (or (not (emacs-as-harness-review--mode root file))
                          (held-p file))
                  (emacs-as-harness--git root nil "--literal-pathspecs" "restore" "-q"
                                         (concat "--source=" ours) "--worktree" "--" file))))))))))

; UI-120: The reply to a merge, cases 2 and 3
; Git snapshots of a working tree, What a fast-forward keeps of the user's
(defconst emacs-as-harness-review--names-files
  (concat "\\`error: .*\\(?:would be \\(?:overwritten\\|removed\\) by"
          "\\|would lose untracked files\\).*:\\'")
  "What a line of Git's matches where the lines after it name files.")

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3 and Minimal guarantee
; BR-17: User source state changes only by a change the user approved, Rule
; BR-73: A Buffer that visits a file the model edits shows the new text, Rule
; UI-120: The reply to a merge, cases 2 and 3
; Git snapshots of a working tree, What a fast-forward keeps of the user's
(defun emacs-as-harness-review--fast-forward (root ours commit files)
  "Put COMMIT on the branch checked out in ROOT over OURS, its FILES with it."
  (pcase-let ((before (mapcar (lambda (file)
                                (cons file (emacs-as-harness-review--stamp root file)))
                              files))
              (`(,status ,output ,errors)
               (emacs-as-harness--run-git
                root nil "-c" "core.quotePath=false"
                "merge" "-q" "--ff-only" "--commit" "--no-squash" "--no-autostash"
                "--no-verify-signatures" "--no-overwrite-ignore" "--no-stat" commit)))
    (unless (eql 0 status)
      (let ((users (cl-loop
                    with named = nil
                    for line in (split-string errors "\n")
                    if (string-prefix-p "\t" line)
                    when named collect (substring line 1) end
                    else do (setq named (string-match-p
                                         emacs-as-harness-review--names-files line)))))
        (if users
            (emacs-as-harness-review--refuse-for emacs-as-harness-review--users-own users)
          (ignore-errors
            (emacs-as-harness-review--put-back root ours commit before))
          (dolist (file files)
            (emacs-as-harness--revert (expand-file-name file root)))
          (error "%s" (emacs-as-harness--git-words output errors)))))))

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
; ADR-10: Let the harness, not a model's command, write to Git, Decision
; Windows and messages in Emacs, A temporary file made with a text is told of, and file names are taken apart by their handlers
(defun emacs-as-harness-review--commit (root tree parent message)
  "Commit TREE over PARENT in ROOT with MESSAGE, and return the commit."
  (let ((file (make-temp-file "emacs-as-harness-message-")))
    (unwind-protect
        (progn
          ; UI-120: The reply to a merge
          ; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
          (let ((coding-system-for-write vc-git-commits-coding-system))
            (write-region (concat message "\n") nil file nil 'silent))
          (emacs-as-harness--git-id
           (emacs-as-harness--git root nil "commit-tree" tree "-p" parent "-F" file)))
      (delete-file file))))

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3 and Extensions 3a to 3c
; ADR-10: Let the harness, not a model's command, write to Git, Decision
; Git snapshots of a working tree, Merging only what changed since a commit the Worktree began with
(defun emacs-as-harness-review--put (root worktree base tree files message agreed)
  "Merge TREE of WORKTREE, which changes FILES since BASE, into ROOT.
MESSAGE is that of the user's commit.  Return (merged WRITTEN THEIRS HEAD): the
files of ROOT written, and the commits the Worktree's branch is to have and has.
Where the merge would make a repository, merge nothing, and return
\(ask FOLDERS AGREEMENT).  AGREED is nil, or the AGREEMENT the user agreed to:
where that is not what would be merged, merge nothing and return nil."
  (emacs-as-harness-review--refuse-the-project root)
  (emacs-as-harness-review--refuse-the-user-s root files)
  (cl-flet ((commit-of (directory revision)
              (emacs-as-harness--git-id
               (emacs-as-harness--git directory nil "rev-parse" "--verify" revision))))
    (let* ((ours (commit-of root "HEAD"))
           (head (commit-of worktree "HEAD"))
           (theirs (emacs-as-harness--commit-tree worktree tree head))
           (merged (emacs-as-harness-review--merged-tree root base ours theirs))
           (written (emacs-as-harness-review--changed root ours merged))
           ; UC-116: Merge a Worktree's changes into the project, Extensions 2b and 3d, and Stakeholders and interests, i1
           (agreement (list emacs-as-harness-review--branch tree ours merged))
           (folders (and (not agreed)
                         (emacs-as-harness-review--made-repositories root ours merged))))
      (cond
       (folders (list 'ask folders agreement))
       ((or (not agreed) (equal agreed agreement))
        (when written
          (emacs-as-harness-review--fast-forward
           root ours (emacs-as-harness-review--commit root merged ours message) written))
        (list 'merged written theirs head))))))

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
(defun emacs-as-harness-review--message (conversation)
  "The first line of the first message of CONVERSATION."
  (emacs-as-harness--first-line
   (cdr (seq-find (lambda (item) (equal (car-safe item) "user"))
                  (plist-get conversation :shown)))
   most-positive-fixnum))

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3, and Extensions 2b, 3c, and 3d
(defun emacs-as-harness-review--merge-shown (agreed)
  "Merge what the review in the current Buffer shows, where it still does.
AGREED is as `emacs-as-harness-review--put' takes it.  Return
\((ROOT WORKTREE) . PUT), PUT being what that returns, or nil where the review no
longer shows what there is."
  (let* ((session-id emacs-as-harness--shows-session-id)
         (conversation (emacs-as-harness-conversation session-id))
         (root (plist-get conversation :root))
         (worktree (emacs-as-harness--worktree session-id root))
         (worktree (and worktree (file-name-as-directory worktree)))
         (base (and worktree
                    (progn
                      ; UC-116: Merge a Worktree's changes into the project, Extension 3c
                      (emacs-as-harness-review--refuse-the-branch session-id worktree)
                      (emacs-as-harness-review--find-base worktree)))))
    (when (and base
               (eql emacs-as-harness-review--tick (buffer-chars-modified-tick))
               (equal emacs-as-harness-review--base base)
               (equal emacs-as-harness-review--tree
                      (emacs-as-harness--write-tree worktree))
               (equal emacs-as-harness-review--branch
                      (emacs-as-harness-review--find-branch root)))
      (cons (list root worktree)
            (emacs-as-harness-review--put
             root worktree base emacs-as-harness-review--tree
             emacs-as-harness-review--files
             (emacs-as-harness-review--message conversation)
             agreed)))))

; UI-182: The review of a Worktree's changes, "The user merges with C-c C-c"
; UI-120: The reply to a merge, its words and case 3
; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3, Extension 2b, and Minimal guarantee
; UC-116: Merge a Worktree's changes into the project, Stakeholders and interests, i1
; UC-116: Merge a Worktree's changes into the project, Extension 3d
; BR-73: A Buffer that visits a file the model edits shows the new text, Rule and Examples 3 and 4
(defun emacs-as-harness-review-merge ()
  "Merge the changes the review shows into the Project."
  (interactive nil emacs-as-harness-review-mode)
  (when emacs-as-harness-review--files
    (let ((inhibit-quit t)
          (review (current-buffer)))
      (condition-case failure
          (let ((result (emacs-as-harness-review--merge-shown nil)))
            (pcase result
              (`(,_ ask ,folders ,agreement)
               ; UC-116: Merge a Worktree's changes into the project, Extension 3d and Minimal guarantee
               ; UI-184: The question before a merge that makes a Git repository
               (if (and (let ((inhibit-quit nil))
                          (yes-or-no-p
                           (format (concat "This makes Git repositories in: %s. "
                                           "Git will run what their settings name. Merge anyway? ")
                                   (mapconcat #'emacs-as-harness-escape-unseen folders ", "))))
                        (buffer-live-p review))
                   (with-current-buffer review
                     (emacs-as-harness-review--merge-shown agreement))
                 result))
              (_ result)))
        (user-error (message "%s" (error-message-string failure)))
        (error (message "Not merged: %s."
                        (string-remove-suffix "." (error-message-string failure))))
        (:success
         (pcase failure
           (`((,root ,worktree) merged ,written ,theirs ,head)
            ; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
            ; UI-182: The review of a Worktree's changes, "or last merged"
            ; Git snapshots of a working tree, Finding what a Worktree was last merged at
            (ignore-errors
              (emacs-as-harness--git worktree nil "update-ref" "HEAD" theirs head)
              ; BR-17: User source state changes only by a change the user approved, Rule
              ; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule
              ; Git snapshots of a working tree, Which commits go with a Worktree
              (let ((staged (emacs-as-harness-review--staged-lost
                             worktree emacs-as-harness-review--base
                             emacs-as-harness-review--tree)))
                (emacs-as-harness--git worktree nil "read-tree" "--reset" theirs)
                (pcase-dolist (`(,_ ,mode ,_ ,id ,_ ,file) staged)
                  (emacs-as-harness--git worktree nil "update-index" "--add" "--replace"
                                         "--cacheinfo" (format "%s,%s,%s" mode id file)))))
            (dolist (file written)
              (emacs-as-harness--revert (expand-file-name file root)))
            (let ((branch emacs-as-harness-review--branch))
              ; UI-120: The reply to a merge, its words
              ; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
              (condition-case nil
                  (emacs-as-harness-review)
                ((error quit) nil))
              ; UI-120: The reply to a merge, its words
              ; UI-182: The review of a Worktree's changes, case 20
              (message "Merged into %s." branch)))
           (`(,_ ask . ,_))
           (_ (emacs-as-harness-review))))))))

; UI-186: The command that reviews a Worktree's changes, "where C-c C-r runs it"
(keymap-set emacs-as-harness-views-mode-map "C-c C-r" #'emacs-as-harness-review)

(provide 'emacs-as-harness-review)
;;; emacs-as-harness-review.el ends here
