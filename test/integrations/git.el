;;; -*- lexical-binding: t -*-
; AGENTS.md, How we test, "There is one set for each outside system we work with, such as Git."
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'real-systems)

(defun acceptance-project-files (project)
  "Each file of PROJECT but Git's own, with its text."
  (mapcar (lambda (file)
            (list (file-relative-name file project)
                  (with-temp-buffer
                    (insert-file-contents file)
                    (buffer-string))))
          (seq-remove (lambda (file)
                        (string-prefix-p ".git/" (file-relative-name file project)))
                      (directory-files-recursively project ""))))

(defun acceptance-worktree-calls (session-id project done &optional between)
  "Review the Worktree of SESSION-ID, call BETWEEN, and do DONE in the review,
`remove' or `merge'.  Give the reply, each call of Git with its answer, but for
the question for the names of filters, and after them the files of PROJECT that
were changed, with their texts."
  (let ((run (symbol-function 'emacs-as-harness--run-git))
        (command (symbol-function 'vc-git--run-command-string))
        (files nil)
        (calls nil)
        (told nil))
    ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
    (cl-letf (((symbol-function 'emacs-as-harness--run-git)
               (lambda (folder environment &rest arguments)
                 (let ((answer (apply run folder environment arguments)))
                   (unless (member "--get-regexp" arguments)
                     (push (list folder arguments
                                 (if (member "--list" arguments)
                                     (list (car answer)
                                           (replace-regexp-in-string
                                            "\\(\\`\\|\0\\)\\(?:user\\.[^\0]*\0\\)+" "\\1"
                                            (cadr answer))
                                           (caddr answer))
                                   answer))
                           calls))
                   answer)))
              ((symbol-function 'vc-git--run-command-string)
               (lambda (file &rest arguments)
                 (let ((answer (apply command file arguments)))
                   (push (list default-directory arguments answer) calls)
                   answer)))
              ((symbol-function 'yes-or-no-p) (lambda (_) t))
              ((symbol-function 'message)
               (lambda (format &rest arguments)
                 (when format (push (apply #'format-message format arguments) told))
                 nil)))
      (save-window-excursion
        (with-temp-buffer
          (setq emacs-as-harness-view-session-id session-id)
          (emacs-as-harness-review)
          (when between (funcall between))
          (setq files (acceptance-project-files project))
          (if (eq done 'remove)
              (emacs-as-harness-remove-worktree)
            (with-current-buffer (format "*review of %s*" session-id)
              (emacs-as-harness-review-merge))))))
    (append (cons (car told) (nreverse calls))
            (list (seq-difference (acceptance-project-files project) files)))))

(defun acceptance-named (home session-id calls)
  "CALLS, with HOME, SESSION-ID, and the temporary folder of the index given
names, each object id numbered in the order they come, and an abbreviated one as
the id it begins, or as \"<short>\" where its whole id never comes."
  (let* ((case-fold-search nil)
         (text (let ((print-escape-newlines t)
                     (print-escape-control-characters t))
                 (prin1-to-string calls)))
         (ids nil))
    (setq text (string-replace session-id "SESSION"
                               (string-replace home "HOME/" text)))
    (setq text (replace-regexp-in-string
                "\"[^\"]*/emacs-as-harness-message-[^/\"]*\"" "\"MESSAGE\"" text t t))
    (setq text (replace-regexp-in-string
                "--pathspec-from-file=[^\"]*/emacs-as-harness-index-[^/\"]*/"
                "--pathspec-from-file=INDEX/" text t t))
    (with-temp-buffer
      (insert text)
      (goto-char (point-min))
      (while (re-search-forward "[0-9a-f]\\{40\\}" nil t)
        (unless (member (match-string 0) ids)
          (setq ids (append ids (list (match-string 0))))))
      (cl-loop for id in ids
               for number from 1
               do (dolist (written (list (cons id (format "<%d>" number))
                                         (cons (substring id 0 7) (format "<%d short>" number))))
                    (goto-char (point-min))
                    (while (search-forward (car written) nil t)
                      (replace-match (cdr written) t t))))
      (goto-char (point-min))
      (while (re-search-forward "\"--short\" \"HEAD\") (0 \"\\([0-9a-f]+\\)" nil t)
        (replace-match "<short>" t t nil 1))
      (goto-char (point-min))
      (read (current-buffer)))))

(defun acceptance-calls-on-git (change &optional done)
  "The calls of the review and what is DONE after it, `remove' unless given, in a
real repository, after CHANGE has been called with it.  What CHANGE returns, where
it is a function, is called between the two."
  (let ((found nil)
        ; UC-116: Merge a Worktree's changes into the project, Extension 3c
        (process-environment
         (append '("GIT_AUTHOR_NAME" "GIT_AUTHOR_EMAIL" "GIT_COMMITTER_NAME"
                   "GIT_COMMITTER_EMAIL" "EMAIL")
                 process-environment)))
    (acceptance-call-with-worktree
     '("a.txt" "one\n" ".gitignore" "*.local\n")
     (lambda (git session-id root tree)
       (let ((between (funcall change git tree root)))
         (setq found (acceptance-named
                      (file-name-directory (directory-file-name root)) session-id
                      (acceptance-worktree-calls session-id root (or done 'remove)
                                                 (and (functionp between) between)))))))
    found))

(defun acceptance-calls-on-the-double (rows &optional done files)
  "The calls of the same on the double, its first rows ROWS, and FILES written in
the Project, each a name and a text."
  (let ((found nil))
    (doubles-call-with-worktree
     rows
     (lambda (session-id project _)
       (cl-loop for (file text) on files by #'cddr
                do (acceptance-write project file text))
       (setq found (acceptance-named
                    (file-name-directory (directory-file-name project)) session-id
                    (acceptance-worktree-calls session-id project (or done 'remove))))))
    found))

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
(defun acceptance-to-merge (git tree project)
  "Have GIT know the user in PROJECT, and change a.txt and make new.txt in TREE."
  (funcall git project "config" "user.name" "t")
  (funcall git project "config" "user.email" "t@t.invalid")
  (acceptance-write tree "a.txt" "two\n")
  (acceptance-write tree "new.txt" "n\n"))

(defun acceptance-commit (git project file text)
  "Have GIT commit TEXT as FILE in PROJECT."
  (acceptance-write project file text)
  (funcall git project "add" file)
  (funcall git project "commit" "-q" "-m" "c"))

(defun acceptance-git-fails (project &rest arguments)
  "Run Git with ARGUMENTS in PROJECT, where it stops part way."
  (with-temp-buffer
    (let ((default-directory project))
      (apply #'call-process "git" nil t nil "-c" "user.name=t"
             "-c" "user.email=t@t.invalid" arguments))))

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
(defun acceptance-refused (state rows change &rest written)
  "The STATE of a Project into which a merge is tried: ROWS for the double, CHANGE
for real Git, and WRITTEN, the files the double's Project has."
  (apply #'list state (append rows doubles-git-mergeable)
         (lambda (git tree project)
           (acceptance-to-merge git tree project)
           (acceptance-commit git project "b.txt" "b\n")
           (funcall change git tree project))
         written))

; Test doubles in Emacs Lisp, What follows for our tests
(defun acceptance-assert-same-removal (state on-git on-the-double)
  "Assert that ON-GIT and ON-THE-DOUBLE, a reply and then each call, are equal.
Only the first of them that differs is shown, with STATE and its number."
  (let ((number (cl-loop for number below (max (length on-git) (length on-the-double))
                         unless (equal (nth number on-git) (nth number on-the-double))
                         return number)))
    (cl-flet ((shown (removal)
                (let ((print-escape-newlines t))
                  (string-replace "\0" "\\0" (prin1-to-string (and number (nth number removal)))))))
      (assert-equal (shown on-git) (shown on-the-double)
                    (format "%s, %s: the double answers as Git does"
                            state
                            (if (eql number 0) "the reply" (format "call %s" number)))))))

; Test doubles in Emacs Lisp, What follows for our tests
(deftest doubles-git-answers-as-git-does ()
  :tags (acceptance)
  (pcase-dolist
      (`(,state ,rows ,change)
       (list (list "a file changed" doubles-git-changed
                   (lambda (_ tree _)
                     (acceptance-write tree "a.txt" "two\n")
                     (acceptance-write tree "new.txt" "n\n")))
             (list "a file left out" doubles-git-left-out
                   (lambda (_ tree _) (acceptance-write tree "paths.local" "p\n")))
             (list "a commit on no branch" doubles-git-commit
                   (lambda (git tree _)
                     (acceptance-write tree "w.txt" "w\n")
                     (funcall git tree "add" "w.txt")
                     (funcall git tree "commit" "-q" "-m" "Work")
                     (funcall git tree "reset" "-q" "--hard" "HEAD~1")))
             (list "a staged file" doubles-git-staged
                   (lambda (git tree _)
                     (acceptance-write tree "a.txt" "two\n")
                     (funcall git tree "add" "a.txt")
                     (acceptance-write tree "a.txt" "one\n")))
             (list "the harness's commit amended" doubles-git-amended
                   (lambda (git tree _)
                     (acceptance-write tree "a.txt" "two\n")
                     (funcall git tree "commit" "-q" "-a" "--amend" "--no-edit")))
             (list "no commit on the branch" doubles-git-no-commit
                   (lambda (git tree _)
                     (funcall git tree "update-ref" "-d" "HEAD")))
             (list "no branch checked out in the Project" doubles-git-detached
                   (lambda (git _ project)
                     (funcall git project "checkout" "-q" "--detach")))
             (list "an auto-save file" doubles-git-auto-save
                   (lambda (_ tree _) (acceptance-write tree "#a.txt#" "x\n")))))
    (acceptance-assert-same-removal state
                                    (acceptance-calls-on-git change)
                                    (acceptance-calls-on-the-double rows)))
  (pcase-dolist
      (`(,state ,rows ,change . ,written)
       (list
         (list "merged" doubles-git-mergeable
               (lambda (git tree project)
                 (acceptance-to-merge git tree project)
                 (lambda () (acceptance-commit git project "b.txt" "b\n")))
               "a.txt" "one\n" "b.txt" "b\n")
         ; UC-116: Merge a Worktree's changes into the project, Extension 3a
         (acceptance-refused "a conflict" (list (doubles-git-conflict-row "a.txt"))
               (lambda (git _ project) (acceptance-commit git project "a.txt" "mine\n")))
         ; UC-116: Merge a Worktree's changes into the project, Extension 3b
         (acceptance-refused "a.txt changed and new.txt untracked"
               (list (doubles-git-status-row " M a.txt" "?? new.txt"))
               (lambda (_ _ project)
                 (acceptance-write project "a.txt" "mine\n")
                 (acceptance-write project "new.txt" "mine\n")))
         (acceptance-refused "a.txt staged" (list (doubles-git-status-row "M  a.txt"))
               (lambda (git _ project)
                 (acceptance-write project "a.txt" "mine\n")
                 (funcall git project "add" "a.txt")))
         (acceptance-refused "a.txt deleted, b.txt changed and c.txt untracked"
               (list (doubles-git-status-row " D a.txt" " M b.txt" "?? c.txt"))
               (lambda (_ _ project)
                 (delete-file (concat project "a.txt"))
                 (acceptance-write project "b.txt" "mine\n")
                 (acceptance-write project "c.txt" "mine\n")))
         (acceptance-refused "a.txt assumed unchanged and new.txt ignored"
               (list (doubles-git-status-row " M .gitignore"))
               (lambda (git _ project)
                 (funcall git project "update-index" "--assume-unchanged" "a.txt")
                 (acceptance-write project "a.txt" "mine\n")
                 (acceptance-write project ".gitignore" "new.txt\n")
                 (acceptance-write project "new.txt" "mine\n"))
               "a.txt" "mine\n" "new.txt" "mine\n")
         (acceptance-refused "a folder in place of new.txt"
               (list (doubles-git-status-row "?? new.txt/mine"))
               (lambda (_ _ project) (acceptance-write project "new.txt/mine" "mine\n"))
               "a.txt" "one\n" "new.txt/mine" "mine\n")
         (acceptance-refused "no name for the user" doubles-git-no-name
               (lambda (git _ project)
                 (funcall git project "config" "--unset" "user.name")
                 (funcall git project "config" "--unset" "user.email")
                 (funcall git project "config" "user.useConfigOnly" "true")))
         (acceptance-refused "no commit in the Project" doubles-git-unborn
               (lambda (git _ project) (funcall git project "update-ref" "-d" "HEAD")))
         (acceptance-refused "no branch checked out in the Project" doubles-git-detached
               (lambda (git _ project) (funcall git project "checkout" "-q" "--detach")))
         (acceptance-refused "a revert begun" nil
               (lambda (git _ project)
                 (acceptance-commit git project "other.txt" "1\n")
                 (acceptance-commit git project "other.txt" "2\n")
                 (acceptance-git-fails project "revert" "--no-edit" "HEAD^"))
               ".git/REVERT_HEAD" "")
         (acceptance-refused "an am begun" nil
               (lambda (_ _ project)
                 (acceptance-write
                  (file-name-directory (directory-file-name project)) "patch"
                  (concat "From: a <a@a.invalid>\nSubject: s\n\n---\n"
                          "diff --git a/absent b/absent\n--- a/absent\n+++ b/absent\n"
                          "@@ -1 +1 @@\n-x\n+y\n"))
                 (acceptance-git-fails project "am" "../patch"))
               ".git/rebase-apply/applying" "")
         (acceptance-refused "a rebase begun" doubles-git-detached
               (lambda (git _ project)
                 (acceptance-commit git project "other.txt" "1\n")
                 (acceptance-git-fails project "rebase" "--exec" "false" "HEAD~1"))
               ".git/rebase-merge/done" "")
         ; UC-116: Merge a Worktree's changes into the project, Extension 3c
         (acceptance-refused "the Worktree on another branch" doubles-git-other-branch
               (lambda (git tree _) (funcall git tree "checkout" "-q" "-b" "other")))))
    (acceptance-assert-same-removal state
                                    (acceptance-calls-on-git change 'merge)
                                    (acceptance-calls-on-the-double rows 'merge written))))

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 1
; UI-182: The review of a Worktree's changes, its words, case 3, and "uncommitted changes included, against the files as they were when the Worktree was made"
(deftest emacs-as-harness-review-shows-each-kind-of-change ()
  :tags (acceptance)
  (acceptance-call-with-worktree
   '("changed.txt" "one\n" "deleted.txt" "gone\n" "old.txt" "moved\n" "staged.txt" "one\n"
     "committed.txt" "one\n" "año ☃.txt" "one\n" ".gitignore" "*.local\n")
   (lambda (git session-id _ tree)
     (acceptance-write tree "changed.txt" "two\n")
     (acceptance-write tree "new.txt" "new\n")
     (delete-file (concat tree "deleted.txt"))
     (rename-file (concat tree "old.txt") (concat tree "renamed.txt"))
     (acceptance-write tree "staged.txt" "two\n")
     (funcall git tree "add" "staged.txt")
     (acceptance-write tree "committed.txt" "two\n")
     (funcall git tree "commit" "-q" "-m" "Work" "--" "committed.txt")
     (acceptance-write tree "año ☃.txt" "two\n")
     (acceptance-write tree "paths.local" "p\n")
     (save-window-excursion
       (with-current-buffer (acceptance-review session-id)
         (let* ((text (buffer-string))
                (end (string-search "\n\n" text))
                (head (split-string (substring text 0 end) "\n"))
                (sections (mapcar (lambda (section) (split-string section "\n" t))
                                  (cdr (split-string (substring text end)
                                                     "^diff --git ")))))
           ; UI-182: The review of a Worktree's changes, its words and case 3
           ; No record says whether a renamed file counts as one file or as two
           (assert-equal
            '("N files changed for main — C-c C-c merge, C-c C-k comment"
              "Left out, since Git ignores them: paths.local")
            (cons (replace-regexp-in-string "\\`[78] " "N " (car head)) (cdr head))
            "the lines over the diff")
           ; UC-116: Merge a Worktree's changes into the project, Main success scenario step 1
           ; No record says in what form a rename is shown: each of its names is there
           (assert-equal
            (sort (list "año ☃.txt" "changed.txt" "committed.txt" "deleted.txt" "new.txt"
                        "old.txt" "renamed.txt" "staged.txt")
                  #'string<)
            (sort (delete-dups
                   (seq-mapcat (lambda (section)
                                 (and (string-match "\\`a/\\(.*\\) b/\\(.*\\)\\'" (car section))
                                      (list (match-string 1 (car section))
                                            (match-string 2 (car section)))))
                               sections))
                  #'string<)
            "the diff names each changed file, and no other")
           (assert-equal
            '(("año ☃.txt" "-one" "+two")
              ("changed.txt" "-one" "+two")
              ("committed.txt" "-one" "+two")
              ("deleted.txt" "-gone")
              ("new.txt" "+new")
              ("staged.txt" "-one" "+two"))
            (mapcar
             (lambda (name)
               (cons name
                     (seq-filter
                      (lambda (line) (string-match-p "\\`[-+]" line))
                      (seq-drop-while
                       (lambda (line) (not (string-prefix-p "@@" line)))
                       (seq-find (lambda (section)
                                   (equal (car section) (format "a/%s b/%s" name name)))
                                 sections)))))
             '("año ☃.txt" "changed.txt" "committed.txt" "deleted.txt" "new.txt" "staged.txt"))
            "the lines of each file that was not renamed")))))))

; UC-116: Merge a Worktree's changes into the project, Main success scenario steps 1 to 3 and Success guarantee
; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
; UI-182: The review of a Worktree's changes, case 6
(deftest emacs-as-harness-merge-keeps-what-git-settings-rewrite ()
  :tags (acceptance)
  (acceptance-call-with-worktree
   '(".gitattributes" "*.txt text eol=crlf\n*.up filter=up\n"
     "a.txt" "one\r\n" "a.up" "one\n")
   (lambda (git session-id root tree)
     (acceptance-write tree "a.txt" "one\r\ntwo\r\n")
     (acceptance-write tree "a.up" "two\n")
     (save-window-excursion
       ; UI-182: The review of a Worktree's changes, its words and case 6
       (assert-equal
        '("2 files changed for main — C-c C-c merge, C-c C-k comment"
          "Not shown as they are, since Git filters them: a.up")
        (with-current-buffer (acceptance-review session-id)
          (split-string (car (split-string (buffer-string) "\n\n")) "\n"))
        "the file a filter rewrites is named, and no other")
       ; UI-120: The reply to a merge, its words
       (assert-equal "Merged into main." (acceptance-merge session-id) "the merge is made"))
     ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
     ; No record says which line endings a merge leaves, so they are set aside
     (assert-equal
      '("TWO\n" "two\n" "one\ntwo\n" "one\ntwo\n")
      (list (funcall git root "cat-file" "blob" "HEAD:a.up")
            (acceptance-bytes (concat root "a.up"))
            (string-replace "\r" "" (funcall git root "cat-file" "blob" "HEAD:a.txt"))
            (string-replace "\r" "" (acceptance-bytes (concat root "a.txt"))))
      "the commit has the filtered file cleaned, and the Project has it filtered back")
     ; BR-17: User source state changes only by a change the user approved, Rule
     (assert-equal "" (funcall git root "status" "--porcelain") "nothing else is changed"))
   '(".git/config"
     "[user]\n\tname = U\n\temail = u@u.invalid\n[filter \"up\"]\n\tclean = tr a-z A-Z\n\tsmudge = tr A-Z a-z\n")))

(defun acceptance-timed-git (git)
  "GIT, each commit it makes a second after the one before"
  (let ((time (float-time)))
    (lambda (directory &rest arguments)
      (let ((process-environment
             (cons (concat "GIT_COMMITTER_DATE="
                           (format-time-string "%FT%T%:z" (setq time (1+ time))))
                   process-environment)))
        (apply git directory arguments)))))

(defun acceptance-removed (session-id)
  "Remove the Worktree of SESSION-ID, answering yes.  Give what is told, each
question, and the two lines under the first of the review."
  (let ((questions nil)
        (lost nil)
        (told nil))
    (cl-letf (((symbol-function 'yes-or-no-p)
               (lambda (question)
                 (push question questions)
                 (with-current-buffer (format "*review of %s*" session-id)
                   (setq lost (seq-take (cdr (split-string (buffer-string) "\n")) 2)))
                 t)))
      (cl-letf (((symbol-function 'message)
                 (lambda (format &rest arguments)
                   (when format (push (apply #'format-message format arguments) told))
                   nil)))
        (save-window-excursion
          (with-temp-buffer
            (setq emacs-as-harness-view-session-id session-id)
            (emacs-as-harness-remove-worktree)))))
    (list (remove "Preparing the review; C-g gives up." (reverse told))
          (reverse questions)
          lost)))

(defun acceptance-gone (git root session-id tree)
  "Whether the Worktree TREE and its branch are gone"
  (list (file-exists-p tree)
        (funcall git root "for-each-ref" (concat "refs/heads/harness/" session-id))))

; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule and Examples 1 and 4 to 8
; UI-182: The review of a Worktree's changes, cases 14 and 16
; BR-69: A Worktree's branch goes with it once merged, Rule
(deftest emacs-as-harness-remove-names-what-nothing-else-holds ()
  :tags (acceptance)
  (acceptance-call-with-worktree
   '("a.txt" "one\n" "d.txt" "d\n" "e.txt" "e\n" "s.txt" "one\n" "sw.txt" "one\n"
     "au.txt" "one\n" "gone.txt" "one\n" "f.txt" "one\n" ".gitignore" "*.local\n.env\n"
     ".worktreeinclude" ".env\n")
   (lambda (plain session-id root tree)
     (let* ((git (acceptance-timed-git plain))
            (own (concat "harness/" session-id))
            (commit (lambda (file subject)
                      (acceptance-write tree file (concat subject "\n"))
                      (funcall git tree "add" file)
                      (funcall git tree "commit" "-q" "-m" subject)))
            (drop (lambda (file subject hold)
                    (funcall commit file subject)
                    (funcall hold)
                    (funcall git tree "reset" "-q" "--hard" "HEAD~1"))))
       (funcall drop "tagged.txt" "Tagged" (lambda () (funcall git tree "tag" "keep")))
       (funcall drop "branched.txt" "Branched" (lambda () (funcall git tree "branch" "keep-b")))
       (funcall drop "remote.txt" "Remote"
                (lambda () (funcall git tree "update-ref" "refs/remotes/o/keep" "HEAD")))
       (funcall drop "snapshot.txt" "Snapshot"
                (lambda () (funcall git tree "update-ref" "refs/emacs-as-harness/keep" "HEAD")))
       (funcall commit "stashed.txt" "Stashed")
       (acceptance-write tree "a.txt" "older\n")
       (funcall git tree "stash" "-q")
       (funcall git tree "reset" "-q" "--hard" "HEAD~1")
       (acceptance-write tree "a.txt" "newer\n")
       (funcall git tree "stash" "-q")
       (funcall drop "work.txt" "Work" #'ignore)
       (funcall git tree "checkout" "-q" "--detach")
       (funcall commit "detached.txt" "Detached")
       (funcall git tree "checkout" "-q" own)
       (funcall git tree "checkout" "-q" "-b" "mine")
       (acceptance-write tree "log.txt" "l\n")
       (funcall git tree "add" "log.txt")
       (funcall git tree "update-ref" (concat "refs/heads/" own)
                (string-trim (funcall git tree "commit-tree" "-p" "HEAD" "-m" "Own log"
                                      (string-trim (funcall git tree "write-tree")))))
       (funcall git tree "update-ref" (concat "refs/heads/" own) "HEAD")
       (funcall git tree "rm" "-q" "-f" "log.txt")
       (funcall git tree "checkout" "-q" own)
       (funcall git tree "checkout" "-q" "-b" "side")
       (funcall commit "side.txt" "Side")
       (funcall git tree "checkout" "-q" own)
       (funcall git tree "merge" "-q" "--no-ff" "--no-commit" "side")
       (funcall drop "merged.txt" "Merge" #'ignore)
       (funcall git tree "checkout" "-q" "--orphan" "alone")
       (funcall commit "root.txt" "Root")
       (funcall git tree "checkout" "-q" "-f" own)
       (funcall git tree "branch" "-q" "-D" "alone")
       (funcall git tree "rm" "-q" "d.txt")
       (funcall git tree "commit" "-q" "-m" "Delete")
       (funcall commit "d.txt" "d")
       (funcall commit "kept.txt" "Kept")
       (funcall git tree "reset" "-q" "HEAD~1")
       (funcall git tree "rm" "-q" "--cached" "e.txt")
       (acceptance-write tree "intended.txt" "k\n")
       (funcall git tree "add" "-N" "intended.txt")
       (acceptance-write tree "s.txt" "two\n")
       (funcall git tree "add" "s.txt")
       (acceptance-write tree "a.txt" "two\n")
       (funcall git tree "add" "a.txt")
       (acceptance-write tree "a.txt" "one\n")
       (acceptance-write tree "f.txt" "two\n")
       (funcall git tree "add" "f.txt")
       (acceptance-write tree "f.txt" "three\n")
       (dolist (file '("new.txt" "newer.txt"))
         (acceptance-write tree file "n\n")
         (funcall git tree "add" file)
         (delete-file (concat tree file)))
       (funcall git tree "update-index" "--assume-unchanged" "au.txt" "gone.txt")
       (acceptance-write tree "au.txt" "two\n")
       (delete-file (concat tree "gone.txt"))
       (funcall git tree "config" "sparse.expectFilesOutsideOfPatterns" "true")
       (funcall git tree "update-index" "--skip-worktree" "sw.txt")
       (acceptance-write tree "sw.txt" "two\n")
       (assert-equal t (file-exists-p (concat tree ".env")) "the copy is there")
       (assert-equal
        '(("Worktree removed.")
          ("This loses unmerged changes in 10 files. Remove it? ")
          ("Also lost: commits on no other branch: Root, Merge, Own log, Detached, Work"
           "Also lost: staged files: a.txt, f.txt, new.txt, newer.txt"))
        (acceptance-removed session-id)
        "what nothing else holds is named, and no more")
       (assert-equal '(nil "") (acceptance-gone git root session-id tree)
                     "the Worktree and its branch are gone")))
   '(".env" "E=made-up\n")))

; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule and Examples 1 and 4 to 8
; UI-182: The review of a Worktree's changes, cases 14 and 16
; BR-69: A Worktree's branch goes with it once merged, Rule
(deftest emacs-as-harness-remove-counts-from-the-last-merge ()
  :tags (acceptance)
  (acceptance-call-with-worktree
   '("a.txt" "one\n" "x.txt" "one\n" "c.txt" "one\n")
   (lambda (plain session-id root tree)
     (funcall plain root "config" "user.name" "U")
     (funcall plain root "config" "user.email" "u@u.invalid")
     (let* ((git (acceptance-timed-git plain))
            (commit (lambda (file text subject)
                      (acceptance-write tree file text)
                      (funcall git tree "add" file)
                      (funcall git tree "commit" "-q" "-m" subject "--" file)))
            (merge (lambda ()
                     (assert-equal "Merged into main." (acceptance-merge session-id)
                                   "the merge is made"))))
       (save-window-excursion
         (funcall commit "x.txt" "two\n" "Two")
         (funcall commit "x.txt" "three\n" "Three")
         (funcall merge)
         (acceptance-write tree "m.txt" "m\n")
         (funcall git tree "add" "m.txt")
         (funcall git tree "commit" "-q" "--amend" "--no-edit")
         (funcall git tree "reset" "-q" "--hard" "HEAD@{1}")
         (acceptance-write tree "y.txt" "y\n")
         (funcall merge)
         (funcall git tree "reset" "-q" "--hard" "HEAD~1")
         (acceptance-write tree "a.txt" "two\n")
         (funcall git tree "add" "a.txt")
         (acceptance-write tree "a.txt" "one\n")
         (acceptance-write tree "d" "staged\n")
         (funcall git tree "add" "d")
         (delete-file (concat tree "d"))
         (acceptance-write tree "d/e.txt" "e\n")
         (dolist (text '("n\n" "o\n"))
           (acceptance-write tree "n.txt" text)
           (funcall merge)))
       (funcall commit "w.txt" "w\n" "Add it")
       (funcall git tree "rm" "-q" "w.txt")
       (funcall git tree "commit" "-q" "-m" "Remove it" "--" "w.txt")
       (funcall commit "c.txt" "two\n" "Change")
       (funcall commit "c.txt" "one\n" "Back")
       (acceptance-write tree "c.txt" "three\n")
       (funcall git tree "config" "sparse.expectFilesOutsideOfPatterns" "true")
       (funcall git tree "update-index" "--skip-worktree" "x.txt")
       (acceptance-write tree "x.txt" "four\n")
       (assert-equal
        '(("Worktree removed.")
          ("This loses unmerged changes in 4 files. Remove it? ")
          ("Also lost: commits on no other branch: Change, Add it, The files as they were"
           "Also lost: staged files: a.txt, d"))
        (acceptance-removed session-id)
        "what came before the last merge, or is in it, is not named")
       (assert-equal '(nil "") (acceptance-gone git root session-id tree)
                     "the Worktree and its branch are gone"))))
  (acceptance-call-with-worktree
   '("a.txt" "one\n")
   (lambda (git session-id root tree)
     (funcall git root "config" "user.name" "U")
     (funcall git root "config" "user.email" "u@u.invalid")
     (acceptance-write tree "w.txt" "w\n")
     (funcall git tree "add" "w.txt")
     (funcall git tree "commit" "-q" "-m" "Work")
     (funcall git tree "reset" "-q" "--hard" "HEAD~1")
     (acceptance-write tree "a.txt" "staged\n")
     (funcall git tree "add" "a.txt")
     (acceptance-write tree "a.txt" "two\n")
     (save-window-excursion
       (cl-letf (((symbol-function 'yes-or-no-p) #'ignore))
         (with-temp-buffer
           (setq emacs-as-harness-view-session-id session-id)
           (emacs-as-harness-remove-worktree)))
       (let ((review (get-buffer (format "*review of %s*" session-id)))
             (told nil))
         (unwind-protect
             (progn
               (cl-letf (((symbol-function 'message)
                          (lambda (format &rest arguments)
                            (when format
                              (push (apply #'format-message format arguments) told)))))
                 (with-current-buffer review
                   (emacs-as-harness-review-merge)))
               ; UI-133: The question before unmerged work is removed, "with the review shown beside the question"
               ; UI-182: The review of a Worktree's changes, "The user merges with C-c C-c"
               (assert-equal '("Merged into main." "two\n")
                             (list (car told) (acceptance-bytes (concat root "a.txt")))
                             "the review beside the question can be merged from")
               ; UI-182: The review of a Worktree's changes, cases 14 and 16, "and only there"
               (assert-equal nil (with-current-buffer (acceptance-review session-id)
                                   (seq-filter (lambda (line) (string-prefix-p "Also lost" line))
                                               (split-string (buffer-string) "\n")))
                             "no other review has the lines"))
           (kill-buffer review)))))))

; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule and Examples 5 and 6
; Git snapshots of a working tree, Which commits go with a Worktree
(deftest emacs-as-harness-remove-finds-what-git-put-aside ()
  :tags (acceptance)
  (let ((home (file-name-as-directory (make-temp-file "acceptance-aside-" t))))
    (unwind-protect
        (let ((process-environment (append (list "GIT_CONFIG_GLOBAL=/dev/null"
                                                 "GIT_CONFIG_NOSYSTEM=1")
                                           process-environment))
              (root (concat home "project/"))
              (given nil))
          (cl-flet ((git (directory &rest arguments)
                      (apply #'acceptance-git directory "-c" "user.name=t"
                             "-c" "user.email=t@t.invalid" arguments))
                    (stop (directory &rest arguments)
                      (let ((default-directory directory))
                        (apply #'call-process "git" nil nil nil "-c" "user.name=t"
                               "-c" "user.email=t@t.invalid" arguments))))
            (make-directory root)
            (git root "init" "-q" "-b" "main")
            (acceptance-write root "a.txt" "one\n")
            (git root "add" "-A")
            (git root "commit" "-q" "-m" "c")
            (pcase-dolist (`(,name . ,how)
                           '(("applies" "rebase" "-q" "--apply" "--autostash")
                             ("rebases" "rebase" "-q" "--autostash")
                             ("merges" "merge" "-q" "--autostash")))
              (let ((tree (concat home name "/"))
                    (other (concat name "-other")))
                (git root "worktree" "add" "-q" "-b" name tree)
                (git tree "checkout" "-q" "-b" other)
                (acceptance-write tree "b.txt" "o\n")
                (git tree "add" "b.txt")
                (git tree "commit" "-q" "-m" "O")
                (git tree "checkout" "-q" name)
                (acceptance-write tree "b.txt" "t\n")
                (git tree "add" "b.txt")
                (git tree "commit" "-q" "-m" "T")
                (acceptance-write tree "a.txt" "aside\n")
                (apply #'stop tree (append how (list other)))
                (push (list name (mapcar (lambda (id) (git tree "show" (concat id ":a.txt")))
                                         (emacs-as-harness-review--put-aside tree)))
                      given))))
          ; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule and Examples 5 and 6
          (assert-equal '(("applies" ("aside\n")) ("rebases" ("aside\n")) ("merges" ("aside\n")))
                        (nreverse given)
                        "the commit that holds what was put aside is found"))
      (delete-directory home t))))
