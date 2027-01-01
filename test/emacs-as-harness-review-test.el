;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'test-home)
(require 'doubles)
(require 'emacs-as-harness)
(require 'emacs-as-harness-views)

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
(remove-hook 'emacs-as-harness-event-functions #'emacs-as-harness-views--follow)

(defun review-test--call (function)
  "Call FUNCTION as `worktree-test--call' does, one window shown.
Afterwards the Conversations are stopped, and the new Buffers killed."
  (worktree-test--call
   (lambda (directory root)
     (let ((emacs-as-harness-views--views nil)
           (emacs-as-harness-views--waiting nil)
           (create-lockfiles nil)
           (buffers (buffer-list)))
       (unwind-protect
           (save-window-excursion
             (delete-other-windows)
             (funcall function directory root))
         (let ((emacs-as-harness-event-functions nil))
           (dolist (entry emacs-as-harness--conversations)
             (emacs-as-harness--stop (cdr entry))))
         (worktree-test--kill-under directory)
         (dolist (buffer (seq-difference (buffer-list) buffers))
           (when (buffer-live-p buffer)
             (with-current-buffer buffer
               (setq kill-buffer-query-functions nil))
             (kill-buffer buffer))))))))

(defun review-test--start ()
  "Start a change, and return its session_id."
  (car (worktree-test--start (lambda () "Change it"))))

(defun review-test--review (session-id)
  "Run the command in a Buffer that shows SESSION-ID; return the review's text."
  (with-temp-buffer
    (setq emacs-as-harness-view-session-id session-id)
    (emacs-as-harness-review))
  (review-test--text session-id))

(defun review-test--text (session-id)
  (with-current-buffer (format "*review of %s*" session-id)
    (buffer-substring-no-properties (point-min) (point-max))))

; UI-182: The review of a Worktree's changes, its words, cases 1 and 3, and Example
; UC-116: Merge a Worktree's changes into the project, Main success scenario step 1 and Minimal guarantee
(deftest emacs-as-harness-review-shows-every-change-as-one-diff ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\nsame\n" "gone.txt" "bye\n" "user.txt" "a\n"
                            "data.bin" "x\n" ".gitattributes" "*.bin binary\nnew.txt diff=t\n"
                            ".gitignore" "*.local\n")
     (worktree-test--write root "user.txt" "b\n")
     (worktree-test--git root "config" "diff.noprefix" "true")
     (worktree-test--git root "config" "diff.external" "false")
     (worktree-test--git root "config" "diff.t.textconv" "true")
     (worktree-test--git root "config" "diff.context" "0")
     (worktree-test--git root "config" "color.ui" "always")
     (worktree-test--git root "config" "core.ignoreStat" "true")
     (worktree-test--write root ".git/order" "new.txt\n")
     (worktree-test--git root "config" "diff.orderFile" (concat root ".git/order"))
     (let* ((process-environment (cons "GIT_DIFF_OPTS=--unified=0" process-environment))
            (id (review-test--start))
            (tree (worktree-test--tree id)))
       (worktree-test--write tree "a.txt" "two\nsame\n")
       (delete-file (concat tree "gone.txt"))
       (worktree-test--write tree "new.txt" "bye\n")
       (worktree-test--write tree "ü b.txt" "u\r\n")
       (worktree-test--write tree "data.bin" "y\n")
       (worktree-test--write tree "hidden.local" "U\n")
       (let* ((index (concat (string-trim-right
                              (worktree-test--git tree "rev-parse" "--absolute-git-dir"))
                             "/index"))
              (before (list (worktree-test--read index) (worktree-test--files tree)
                            (worktree-test--git root "for-each-ref")))
              (project (worktree-test--state root))
              (text (review-test--review id)))
         ; UI-182: The review of a Worktree's changes, its words, case 3, and Example
         (assert-equal
          (concat "5 files changed for main — C-c C-c merge, C-c C-k comment\n"
                  "Left out, since Git ignores them: hidden.local\n"
                  "\n"
                  "diff --git a/a.txt b/a.txt\nindex 1a1db15..1ce23d9 100644\n"
                  "--- a/a.txt\n+++ b/a.txt\n@@ -1,2 +1,2 @@\n-one\n+two\n same\n"
                  "diff --git a/data.bin b/data.bin\nindex 587be6b..975fbec 100644\n"
                  "--- a/data.bin\n+++ b/data.bin\n@@ -1 +1 @@\n-x\n+y\n"
                  "diff --git a/gone.txt b/gone.txt\ndeleted file mode 100644\n"
                  "index b023018..0000000\n--- a/gone.txt\n+++ /dev/null\n@@ -1 +0,0 @@\n-bye\n"
                  "diff --git a/new.txt b/new.txt\nnew file mode 100644\n"
                  "index 0000000..b023018\n--- /dev/null\n+++ b/new.txt\n@@ -0,0 +1 @@\n+bye\n"
                  "diff --git a/ü b.txt b/ü b.txt\nnew file mode 100644\n"
                  "index 0000000..488c3b7\n--- /dev/null\n+++ b/ü b.txt\t\n@@ -0,0 +1 @@\n+u\r\n")
          text
          "one diff of what was changed in the Worktree, and nothing of the user's")
         ; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
         (assert-equal (list before project)
                       (list (list (worktree-test--read index) (worktree-test--files tree)
                                   (worktree-test--git root "for-each-ref"))
                             (worktree-test--state root))
                       "the Worktree, its index, the branches, and the Project are as before"))))))

; UI-182: The review of a Worktree's changes, case 13 and its examples
; UC-116: Merge a Worktree's changes into the project, Stakeholders and interests, i1
(deftest emacs-as-harness-review-names-a-binary-file-and-goes-by-its-contents ()
  (review-test--call
   (lambda (directory root)
     (worktree-test--commit root "a.txt" "one\n" "b.el" "one\n" "logo.png" "\0old-bytes\n")
     (worktree-test--write directory "git/attributes" "*.el -diff\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id)))
       (worktree-test--write tree ".gitattributes" "*.txt -diff\n")
       (worktree-test--write tree "a.txt" "two\n")
       (worktree-test--write tree "b.el" "two\n")
       (worktree-test--write tree "logo.png" "\0new-bytes\n")
       (worktree-test--write tree "new.png" "\0other-bytes\n")
       (worktree-test--git root "config" "core.bigFileThreshold" "1")
       (let ((text (review-test--review id)))
         ; UI-182: The review of a Worktree's changes, case 13 and its examples
         (assert-equal
          '(t t t t nil)
          (mapcar (lambda (part) (and (string-search part text) t))
                  '("\nBinary files a/logo.png and b/logo.png differ\n"
                    "\nBinary files /dev/null and b/new.png differ\n"
                    "--- a/a.txt\n+++ b/a.txt\n@@ -1 +1 @@\n-one\n+two\n"
                    "--- a/b.el\n+++ b/b.el\n@@ -1 +1 @@\n-one\n+two\n"
                    "-bytes"))
          "a binary file is named without its bytes, and the contents alone decide"))))))

; UI-182: The review of a Worktree's changes, its words and case 1
(deftest emacs-as-harness-review-says-no-changes-and-is-filled-anew ()
  (review-test--on-double
   nil
   (lambda (id _ _)
     ; UI-182: The review of a Worktree's changes, its words
     (assert-equal "No changes.\n" (review-test--review id) "nothing was changed")
     (let ((buffer (get-buffer (format "*review of %s*" id))))
       (review-test--answer (review-test--one-file))
       (select-window (get-buffer-window buffer))
       (views-test--press "g")
       ; UI-182: The review of a Worktree's changes, case 1
       (assert-equal (list t "1 file changed for main — C-c C-c merge, C-c C-k comment" 1)
                     (list (eq buffer (window-buffer))
                           (car (split-string (review-test--text id) "\n"))
                           (length (get-buffer-window-list buffer)))
                     "the same Buffer, in its window, has the diff")
       (review-test--answer doubles-git-worktree)
       (views-test--press "C-c C-r")
       ; UI-182: The review of a Worktree's changes, its words
       (assert-equal "No changes.\n" (review-test--text id) "and is filled anew")
       (review-test--answer (append doubles-git-detached (review-test--one-file)))
       (views-test--press "g")
       ; UI-182: The review of a Worktree's changes, its words
       (assert-equal
        (format "1 file changed for %s — C-c C-c merge, C-c C-k comment"
                (substring (doubles-git-id "project") 0 7))
        (car (split-string (review-test--text id) "\n"))
        "with no branch checked out the commit is named")))))

; UC-116: Merge a Worktree's changes into the project, Stakeholders and interests, i1
(deftest emacs-as-harness-review-keeps-no-undo-and-knows-its-text ()
  (review-test--on-double
   doubles-git-changed
   (lambda (id _ _)
     (review-test--review id)
     (doubles-git-answer
      (doubles-git-diff-row
       "diff --git a/a.txt b/a.txt\n--- a/a.txt\n+++ b/a.txt\n@@ -1 +1 @@\n-one\n+three\n"))
     (let ((text (review-test--review id)))
       (select-window (get-buffer-window (format "*review of %s*" id)))
       (ignore-errors (views-test--press "C-/"))
       (font-lock-ensure)
       ; UC-116: Merge a Worktree's changes into the project, Stakeholders and interests, i1
       (assert-equal (list text t)
                     (list (review-test--text id)
                           (eql emacs-as-harness-review--tick (buffer-chars-modified-tick)))
                     "undo brings back no older review, and the text is the one filled")
       (views-test--press "R")
       ; UC-116: Merge a Worktree's changes into the project, Stakeholders and interests, i1
       (assert-equal nil (eql emacs-as-harness-review--tick (buffer-chars-modified-tick))
                     "a command that changes the text is told by the tick")))))

; UI-182: The review of a Worktree's changes, case 5
; UI-182: The review of a Worktree's changes, "against the files as they were when the Worktree was made"
(deftest emacs-as-harness-review-says-where-no-commit-of-the-harness-is-left ()
  (review-test--on-double
   doubles-git-amended
   (lambda (id _ _)
     ; UI-182: The review of a Worktree's changes, case 5 and its example
     (assert-equal "No commit of the harness is left on this branch.\n"
                   (review-test--review id)
                   "the review says so")
     ; UI-182: The review of a Worktree's changes, "against the files as they were when the Worktree was made"
     (assert-equal '(("rev-list" "-1" "--first-parent"
                      "--committer=^emacs-as-harness <emacs-as-harness>" "HEAD" "--"))
                   (cl-loop for (_ . call) in (doubles-git-calls)
                            for arguments = (doubles-git-bare call)
                            when (equal (car arguments) "rev-list")
                            collect arguments)
                   "the newest commit of the harness's own is asked for")))
  (review-test--on-double
   doubles-git-no-commit
   (lambda (id _ _)
     ; UI-182: The review of a Worktree's changes, case 5 and its example
     (assert-equal "No commit of the harness is left on this branch.\n"
                   (review-test--review id)
                   "and where the branch has no commit at all"))))

; UI-182: The review of a Worktree's changes, its words
(deftest emacs-as-harness-review-takes-no-warning-of-git-for-an-answer ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\n")
     (let ((id (review-test--start)))
       (worktree-test--write (worktree-test--tree id) "a.txt" "two\n")
       ; Git snapshots of a working tree, What keeps a call of Git from running a hook or writing what the user has
       (worktree-test--git root "config" "core.fsync" "unheard-of")
       ; UI-182: The review of a Worktree's changes, its words
       (assert-equal (concat "1 file changed for main — C-c C-c merge, C-c C-k comment\n"
                             "\ndiff --git a/a.txt b/a.txt\n")
                     (string-limit (review-test--review id)
                                   (length (concat "1 file changed for main — C-c C-c merge, C-c C-k comment\n"
                                                   "\ndiff --git a/a.txt b/a.txt\n")))
                     "the count, the branch, and the diff have no warning in them")
       ; UI-182: The review of a Worktree's changes, its words
       (assert-equal "fatal: Needed a single revision"
                     (condition-case failure
                         (emacs-as-harness--git root nil "rev-parse" "--verify" "nothere")
                       (error (error-message-string failure)))
                     "where Git fails, its words are given")))))

; UI-182: The review of a Worktree's changes, "against the files as they were when the Worktree was made"
(deftest emacs-as-harness-review-has-what-the-user-commits-in-the-worktree ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id)))
       (worktree-test--commit tree "a.txt" "two\n")
       ; UI-182: The review of a Worktree's changes, "against the files as they were when the Worktree was made"
       (assert-equal t (and (string-search "-one\n+two\n" (review-test--review id)) t)
                     "what is committed there is in the review")
       ; a later commit by the harness, on a branch the user merges
       (worktree-test--git tree "checkout" "-q" "-b" "other")
       (let ((process-environment
              (append '("GIT_COMMITTER_NAME=emacs-as-harness"
                        "GIT_COMMITTER_EMAIL=emacs-as-harness"
                        "GIT_COMMITTER_DATE=@4102444800 +0000")
                      process-environment)))
         (worktree-test--commit tree "b.txt" "b\n"))
       (worktree-test--git tree "checkout" "-q" (concat "harness/" id))
       (worktree-test--git tree "merge" "-q" "--no-ff" "-m" "m" "other")
       ; a repository inside, which .gitmodules would keep out of the diff
       (make-directory (concat tree "sub"))
       (worktree-test--git (concat tree "sub/") "init" "-q")
       (worktree-test--commit (concat tree "sub/") "v" "v\n")
       (worktree-test--write tree ".gitmodules"
                             "[submodule \"sub\"]\n\tpath = sub\n\turl = ./sub\n\tignore = all\n")
       (let ((text (review-test--review id)))
         ; UI-182: The review of a Worktree's changes, "against the files as they were when the Worktree was made"
         (assert-equal '(t t) (list (and (string-search "+two\n" text) t)
                                    (and (string-search "+++ b/b.txt\n" text) t))
                       "the commit merged in is not taken for the Worktree's first")
         ; UI-182: The review of a Worktree's changes, case 10
         ; UC-116: Merge a Worktree's changes into the project, Stakeholders and interests, i1
         (assert-equal '(t nil)
                       (list (and (string-search
                                   "\nLeft out, being Git repositories of their own: sub\n" text)
                                  t)
                             (string-search "+++ b/sub\n" text))
                       "a .gitmodules does not keep a repository from being named"))))))

(defun review-test--drawn ()
  "The text of the current Buffer, as its display properties have it drawn."
  (let ((parts nil)
        (at (point-min)))
    (while (< at (point-max))
      (let ((next (next-single-char-property-change at 'display)))
        (push (or (get-char-property at 'display) (buffer-substring-no-properties at next))
              parts)
        (setq at next)))
    (apply #'concat (nreverse parts))))

; UI-182: The review of a Worktree's changes, "A character of the diff that cannot be seen, or that turns the direction of the text, is shown by its number"
; UI-149: The question before an Extension of one file is loaded, "line breaks, spaces, and tabs are shown as they are"
(deftest emacs-as-harness-review-shows-by-its-number-at-once-where-fontifying-is-deferred ()
  (review-test--on-double
   (cons (doubles-git-diff-row
          "diff --git a/a.txt b/a.txt\n--- a/a.txt\n+++ b/a.txt\n@@ -1 +1 @@\n-a\n+\u202e\n")
         doubles-git-changed)
   (lambda (id _ _)
     (let ((jit-lock-defer-time 0.25)
           (jit-lock-defer-timer (timer-create))
           (jit-lock-defer-buffers nil))
       (review-test--review id)
       (with-current-buffer (format "*review of %s*" id)
         (let ((jit-lock-mode t))
           (jit-lock-function (point-min)))
         ; UI-182: The review of a Worktree's changes, "A character of the diff that cannot be seen, or that turns the direction of the text, is shown by its number"
         (assert-equal t (and (string-search "+\\N{U+202E}" (review-test--drawn)) t)
                       "the number is there as soon as the text is shown"))))))

; UI-182: The review of a Worktree's changes, "A character of the diff that cannot be seen, or that turns the direction of the text, is shown by its number"
; UI-149: The question before an Extension of one file is loaded, "line breaks, spaces, and tabs are shown as they are"
(deftest emacs-as-harness-review-shows-by-its-number-what-cannot-be-seen ()
  (let ((name "z\u200bw.txt"))
    (review-test--on-double
     (append
      (list (doubles-git-names-row '("base" "present") "a.txt" name)
            `(("diff-tree" ,(doubles-git-id "base") ,(doubles-git-id "present"))
              . ,(concat (doubles-git-entry "one" "two") "a.txt\0"
                         (doubles-git-entry nil "z") name "\0"))
            (doubles-git-diff-row
             (concat "diff --git a/a.txt b/a.txt\n--- a/a.txt\n+++ b/a.txt\n"
                     "@@ -1,3 +1,3 @@\n a\n-b\n-c\n"
                     "+\u202eif\ta \u200b= \u00f0\u00e9\u00a0\u0001\n+c\r\n"
                     "diff --git a/" name " b/" name "\nnew file mode 100644\n"
                     "--- /dev/null\n+++ b/" name "\n"
                     "@@ -0,0 +1,2 @@\n+one\n+two \u2066x\ufe0f \u00a9\ufe0f\n")))
      doubles-git-changed)
     (lambda (id _ tree)
       (worktree-test--write tree "a.txt" "a\n\u202eif\ta \u200b= \u00f0\u00e9\u00a0\u0001\nc\r\n")
       (worktree-test--write tree name "one\ntwo \u2066x\ufe0f \u00a9\ufe0f\n")
       (let ((text (review-test--review id)))
         (with-current-buffer (format "*review of %s*" id)
           (jit-lock-fontify-now)
           ; UI-182: The review of a Worktree's changes, "A character of the diff that cannot be seen, or that turns the direction of the text, is shown by its number"
           (assert-equal
            (list t t t t)
            (mapcar (lambda (part) (and (string-search part (review-test--drawn)) t))
                    '("\n+\\N{U+202E}if\ta \\N{U+200B}= \u00f0\u00e9\\N{U+00A0}\\N{U+0001}\n"
                      "\n+c\\N{U+000D}\n"
                      "+++ b/z\\N{U+200B}w.txt"
                      "\n+two \\N{U+2066}x\\N{U+FE0F} \u00a9\ufe0f\n"))
            "each is shown by its number")
           ; UI-182: The review of a Worktree's changes, "as one diff"
           ; Git snapshots of a working tree, What can keep a change out of a diff of two trees, or take lines from it
           (assert-equal '("core.quotePath=false" "diff.orderFile=/dev/null"
                           "core.attributesFile=/dev/null" "core.bigFileThreshold=512m")
                         (cl-loop for (_ . call) in (doubles-git-calls)
                                  when (member "--no-ext-diff" call)
                                  return (cl-loop for (option value) on call by #'cddr
                                                  while (equal option "-c")
                                                  collect value))
                         "the diff is asked for with names as they are, and no setting of the user's")
           (assert-equal (list nil t 2)
                         (list (not (string-search "\n+\u202eif\ta \u200b= " text))
                               (string-prefix-p "2 files changed" text)
                               (how-many "^@@" (point-min) (point-max)))
                         "the diff and its count are what Git gave"))
         (select-window (get-buffer-window (format "*review of %s*" id)))
         (goto-char (point-min))
         (views-test--press "n")
         (search-forward "if")
         (set-window-point (selected-window) (point))
         (views-test--press "RET")
         ; UI-182: The review of a Worktree's changes, "in a diff buffer"
         (assert-equal (list (concat tree "a.txt") 2)
                       (with-current-buffer (window-buffer)
                         (list (buffer-file-name) (line-number-at-pos (window-point))))
                       "RET goes to the file, at the line")
         (switch-to-buffer (format "*review of %s*" id))
         (goto-char (point-min))
         (search-forward "two ")
         (set-window-point (selected-window) (point))
         (views-test--press "RET")
         ; UI-182: The review of a Worktree's changes, "in a diff buffer"
         (assert-equal (list (concat tree name) 2)
                       (with-current-buffer (window-buffer)
                         (list (buffer-file-name) (line-number-at-pos (window-point))))
                       "and to a file whose name has such a character"))))))

; UI-182: The review of a Worktree's changes, cases 21 and 22 and their examples
(deftest emacs-as-harness-review-names-five-repositories-made-in-folders-of-the-project ()
  (with-fake emacs-as-harness-review--git (lambda (&rest _) "")
    (with-fake emacs-as-harness--new-files (lambda (&rest _) nil)
      (with-fake emacs-as-harness-review--written-since (lambda (&rest _) nil)
        (with-fake emacs-as-harness-review--filtered (lambda (&rest _) nil)
          (let ((text (lambda (within)
                        (let ((text (emacs-as-harness-review--text
                                     temporary-file-directory "base" "tree" nil "main"
                                     nil nil within)))
                          (list (mapcar #'car (car text)) (cdr text))))))
            (assert-equal
             (list (list '("a" "b" "c" "d" "e" "f")
                         (concat "No changes.\nGit repositories made in folders of the "
                                 "Project, not merged: a, b, c, d, e and 1 more\n"))
                   (list '("docs")
                         (concat "No changes.\nGit repositories made in folders of the "
                                 "Project, not merged: docs\n")))
             (list (funcall text '("a" "b" "c" "d" "e" "f"))
                   (funcall text '("docs")))
             "five folders are named, and all count as left out")))))))

; UI-182: The review of a Worktree's changes, cases 2 and 4
(deftest emacs-as-harness-review-names-five-ignored-files-and-says-without-a-worktree ()
  (review-test--on-double
   '((("ls-files" "-o" "-i" "--exclude-standard" "-z")
      . "a\nz.local\0b.local\0c.local\0d.local\0e.local\0f.local\0"))
   (lambda (id _ _)
     ; UI-182: The review of a Worktree's changes, case 4
     (assert-equal
      (concat "No changes.\nLeft out, since Git ignores them: "
              "a\\N{U+000A}z.local, b.local, c.local, d.local, e.local and 1 more\n")
      (review-test--review id)
      "five of the files are named, under the first line")
     (let ((other (doubles-start-conversation))
           (said nil))
       (cl-letf (((symbol-function 'message)
                  (lambda (format &rest arguments)
                    (when format (push (apply #'format-message format arguments) said)))))
         (with-temp-buffer
           (setq emacs-as-harness-view-session-id other)
           (emacs-as-harness-review)))
       ; UI-182: The review of a Worktree's changes, case 2
       (assert-equal '("This Conversation has no Worktree.") said
                     "without a Worktree the echo area says so")))))

(defun review-test--view ()
  "Start a change with its view, and answer it.
Return the session_id, the view, and what gives the last request."
  (let ((request nil))
    (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Change it"))
              ((symbol-function 'emacs-as-harness--raw-api-request)
               (lambda (&rest arguments) (setq request arguments) #'ignore)))
      (let ((id (call-interactively 'emacs-as-harness-start-change)))
        (views-test--answer request "Done")
        ; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
        (review-test--wait
         (lambda () (eq 'waiting (plist-get (emacs-as-harness-conversation id) :status))))
        (list id (cdr (assoc id emacs-as-harness-views--views))
              (lambda () request))))))

; UI-186: The command that reviews a Worktree's changes
; UC-116: Merge a Worktree's changes into the project, Extension 2a
(deftest emacs-as-harness-review-is-left-for-the-field-to-comment ()
  (review-test--on-double
   doubles-git-changed
   (lambda (id project _)
     (worktree-test--write project "a.txt" "one\n")
     ; BR-93: The model is told the names of the open Buffers with each message, Rule
     (cl-letf (((symbol-function 'emacs-as-harness--buffers-line) #'ignore))
       (let ((emacs-as-harness-event-functions (list #'emacs-as-harness-views--follow)))
         (emacs-as-harness-views-open id)
         (let ((view (cdr (assoc id emacs-as-harness-views--views)))
               (before (worktree-test--files project))
               (review (format "*review of %s*" id))
               (asked nil)
               (sent nil))
           (select-window (get-buffer-window view))
           (set-window-point (selected-window) (with-current-buffer view (point-min)))
           (goto-char (point-min))
           (views-test--press "C-c C-r")
           ; UI-186: The command that reviews a Worktree's changes
           (assert-equal (list review t)
                         (list (buffer-name (window-buffer))
                               (and (get-buffer-window view) t))
                         "C-c C-r shows the review beside the view")
           (setq asked (length (doubles-git-calls)))
           (views-test--press "C-c C-k")
           ; UI-182: The review of a Worktree's changes, "goes to the field of the Conversation's view"
           (assert-equal (list view t t)
                         (list (window-buffer)
                               (= (point) (point-max))
                               (and (get-buffer-window review) t))
                         "point is in the field, and the diff is still shown")
           (views-test--type "Not SPC so")
           (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                      (lambda (messages &rest _) (setq sent messages) #'ignore)))
             (views-test--press "C-c C-c"))
           ; UC-116: Merge a Worktree's changes into the project, Extension 2a
           (assert-equal (list "Not so" t asked before)
                         (list (cdr (assq 'content (car (last sent))))
                               (and (get-buffer-window review) t)
                               (length (doubles-git-calls))
                               (worktree-test--files project))
                         "the comment is the next message, and the Project is as before")))))))

; UI-182: The review of a Worktree's changes, "as one diff in a diff buffer"
(deftest emacs-as-harness-review-goes-to-the-file-and-loses-no-hunk ()
  (review-test--on-double
   (cons (doubles-git-diff-row
          "diff --git a/a.txt b/a.txt\n--- a/a.txt\n+++ b/a.txt\n@@ -1,3 +1,3 @@\n a\n-b\n+U\n c\n")
         doubles-git-changed)
   (lambda (id _ tree)
     (worktree-test--write tree "a.txt" "a\nU\nc\n")
     (let ((text (review-test--review id)))
       (select-window (get-buffer-window (format "*review of %s*" id)))
       (search-forward "+U")
       (set-window-point (selected-window) (point))
       (views-test--press "k")
       (views-test--press "K")
       ; UI-182: The review of a Worktree's changes, "as one diff"
       (assert-equal text (review-test--text id) "no hunk is taken out")
       (doubles-git-answer '(("symbolic-ref" "-q" "HEAD") . "refs/heads/other\n"))
       (views-test--press "C-c C-c")
       ; UI-182: The review of a Worktree's changes, "in a diff buffer"
       (assert-equal (format "*review of %s*" id) (buffer-name (window-buffer))
                     "C-c C-c does not go to the file")
       (views-test--press "RET")
       ; UI-182: The review of a Worktree's changes, "in a diff buffer"
       (assert-equal (list (concat tree "a.txt") 2)
                     (with-current-buffer (window-buffer)
                       (list (buffer-file-name)
                             (line-number-at-pos (window-point))))
                     "RET goes to the Worktree's file, at the line")))))

(defun review-test--press-merge (session-id)
  "Press C-c C-c in the review of SESSION-ID; return what the user is told."
  (let ((told nil))
    (select-window (get-buffer-window (format "*review of %s*" session-id)))
    (cl-letf (((symbol-function 'message)
               (lambda (format &rest arguments)
                 ; UI-182: The review of a Worktree's changes, case 20
                 (let ((said (and format (apply #'format-message format arguments))))
                   (unless (member said '(nil "Preparing the review; C-g gives up."))
                     (push said told)))
                 nil)))
      (views-test--press "C-c C-c"))
    (reverse told)))

(defun review-test--user-state (root)
  "What the user has in ROOT: status, stash, index, files, commits, and Buffers."
  (list (worktree-test--git root "status" "--porcelain")
        (worktree-test--git root "stash" "list")
        (and (file-exists-p (concat root ".git/index"))
             (worktree-test--read (concat root ".git/index")))
        (worktree-test--read (concat root ".git/HEAD"))
        (worktree-test--files root)
        (worktree-test--git root "for-each-ref")
        (ignore-errors (worktree-test--git root "log" "--format=%H %P %an <%ae> %cn %B"))
        (review-test--buffers root)))

(defun review-test--buffers (root)
  "Each Buffer that visits a file of ROOT: the file, the text, and whether it is modified."
  (sort (delq nil (mapcar (lambda (buffer)
                            (when (and (buffer-file-name buffer)
                                       (file-in-directory-p (buffer-file-name buffer) root))
                              (with-current-buffer buffer
                                (list (file-relative-name (buffer-file-name) root)
                                      (buffer-substring-no-properties (point-min) (point-max))
                                      (buffer-modified-p)))))
                          (buffer-list)))
        (lambda (a b) (string< (car a) (car b)))))

(defun review-test--name-the-user (root)
  (worktree-test--git root "config" "user.name" "U")
  (worktree-test--git root "config" "user.email" "u@u.invalid"))

(defun review-test--head (root &optional revision)
  (string-trim (worktree-test--git root "rev-parse" (or revision "HEAD"))))

(defun review-test--shown-first (session-id)
  (car (split-string (review-test--text session-id) "\n")))

; UC-116: Merge a Worktree's changes into the project, Main success scenario and Success guarantee
; BR-17: User source state changes only by a change the user approved, Example 3
; BR-73: A Buffer that visits a file the model edits shows the new text, Rule and Examples 3 and 4
; UI-182: The review of a Worktree's changes, "against the files as they were when the Worktree was made, or last merged"
; UI-120: The reply to a merge, its words and first example
(deftest emacs-as-harness-merge-makes-one-commit-and-keeps-what-the-user-has ()
  (review-test--call
   (lambda (_ root)
     (review-test--name-the-user root)
     (worktree-test--commit root "a.txt" "one\n" "gone.txt" "bye\n" "user.txt" "u\n"
                            "staged.txt" "s\n" "typed.txt" "t\n")
     (let* ((id (car (worktree-test--start (lambda () "Ändere it \nand more"))))
            (tree (worktree-test--tree id))
            (status nil))
       (worktree-test--write tree "a.txt" "two\n")
       (delete-file (concat tree "gone.txt"))
       (worktree-test--write tree "d/new.txt" "new\n")
       (worktree-test--commit root "later.txt" "l\n")
       (worktree-test--write root "user.txt" "U\n")
       (worktree-test--write root "staged.txt" "S\n")
       (worktree-test--git root "add" "staged.txt")
       (worktree-test--write root "untracked.txt" "x\n")
       (find-file-noselect (concat root "a.txt"))
       (find-file-noselect (concat root "gone.txt"))
       (with-current-buffer (find-file-noselect (concat root "typed.txt"))
         (insert "typed "))
       (setq status (worktree-test--git root "status" "--porcelain"))
       (let ((before (review-test--head root)))
         (review-test--review id)
         (let ((told (review-test--press-merge id))
               (after (review-test--user-state root)))
           ; UI-120: The reply to a merge, its words and first example
           (assert-equal '("Merged into main.") told "the user is told")
           ; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
           (assert-equal (format "%s\nU <u@u.invalid> U <u@u.invalid>\nÄndere it\n\n" before)
                         (worktree-test--git root "log" "-1" "--format=%P%n%an <%ae> %cn <%ce>%n%B" "main")
                         "one commit, on the one checked out, in the user's name, with the first line")
           ; BR-17: User source state changes only by a change the user approved, Example 3
           (assert-equal (list status "" "two\n" nil "new\n" "U\n" "S\n" "x\n" "t\n")
                         (list (worktree-test--git root "status" "--porcelain")
                               (worktree-test--git root "stash" "list")
                               (worktree-test--read (concat root "a.txt"))
                               (file-exists-p (concat root "gone.txt"))
                               (worktree-test--read (concat root "d/new.txt"))
                               (worktree-test--read (concat root "user.txt"))
                               (worktree-test--read (concat root "staged.txt"))
                               (worktree-test--read (concat root "untracked.txt"))
                               (worktree-test--read (concat root "typed.txt")))
                         "the changes are there, and the user's own as before")
           ; BR-73: A Buffer that visits a file the model edits shows the new text, Examples 3 and 4
           (assert-equal '(("a.txt" "two\n" nil) ("gone.txt" "bye\n" nil) ("typed.txt" "typed t\n" t))
                         (car (last after))
                         "a Buffer of a merged file shows the new text, one of a deleted file stays")
           ; UI-182: The review of a Worktree's changes, "against the files as they were when the Worktree was made, or last merged"
           (assert-equal "No changes.\n" (review-test--text id) "the review is filled anew")))
       (let ((first (review-test--head root)))
         (worktree-test--write tree "a.txt" "three\n")
         (let ((text (review-test--review id)))
           ; UI-182: The review of a Worktree's changes, "or last merged"
           (assert-equal (list "1 file changed for main — C-c C-c merge, C-c C-k comment" t nil)
                         (list (car (split-string text "\n"))
                               (and (string-search "-two\n+three\n" text) t)
                               (and (string-search "new.txt" text) t))
                         "the next review has only what came after"))
         (let ((told (review-test--press-merge id)))
           ; UC-116: Merge a Worktree's changes into the project, Main success scenario
           (assert-equal (list '("Merged into main.") first "three\n" status "No changes.\n")
                         (list told
                               (review-test--head root "HEAD^")
                               (worktree-test--read (concat root "a.txt"))
                               (worktree-test--git root "status" "--porcelain")
                               (review-test--text id))
                         "and is merged too")))))))

(defconst review-test--uncommitted
  "Not merged; you have uncommitted or unsaved changes in: ")

; BR-17: User source state changes only by a change the user approved, Rule
; UC-116: Merge a Worktree's changes into the project, Extension 3b and Minimal guarantee
; UI-120: The reply to a merge, cases 2 and 3
(deftest emacs-as-harness-merge-refused-keeps-what-the-user-has ()
  (review-test--call
   (lambda (_ root)
     (review-test--name-the-user root)
     (worktree-test--commit root "a.txt" "one\n" "b.txt" "one\n" "c.txt" "one\n"
                            "e.txt" "one\n" "g.txt" "one\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id))
            (given nil))
       (dolist (file '("a.txt" "b.txt" "c.txt" "d.txt" "e.txt" "f.txt" "g.txt" "h.txt" "i.txt"))
         (worktree-test--write tree file "two\n"))
       (cl-flet ((try (lock)
                   (review-test--review id)
                   (let ((before (review-test--user-state root))
                         (told nil))
                     (when lock
                       (worktree-test--write root ".git/index.lock" ""))
                     (setq told (review-test--press-merge id))
                     (when lock
                       (delete-file (concat root ".git/index.lock")))
                     (push (list told (equal before (review-test--user-state root))) given))))
         (worktree-test--write root "a.txt" "mine\n")
         (worktree-test--write root "b.txt" "mine\n")
         (worktree-test--git root "add" "b.txt")
         (delete-file (concat root "c.txt"))
         (worktree-test--write root "d.txt" "mine\n")
         (dolist (file '("e.txt" "f.txt"))
           (with-current-buffer (find-file-noselect (concat root file))
             (insert "mine ")))
         (try nil)
         (worktree-test--git root "checkout" "-q" "HEAD" "--" "a.txt" "b.txt" "c.txt")
         (delete-file (concat root "d.txt"))
         (worktree-test--kill-under root)
         (worktree-test--git root "update-index" "--assume-unchanged" "g.txt")
         (worktree-test--write root "g.txt" "mine\n")
         (worktree-test--write root ".gitignore" "h.txt\n")
         (worktree-test--write root "h.txt" "mine\n")
         (worktree-test--write root "i.txt/mine" "mine\n")
         (try nil)
         (try t))
       ; UI-120: The reply to a merge, cases 2 and 3
       ; BR-17: User source state changes only by a change the user approved, Rule
       (assert-equal
        (list (list (list (concat review-test--uncommitted
                                  "a.txt, b.txt, c.txt, d.txt, e.txt, f.txt."))
                    t)
              (list (list (concat review-test--uncommitted "g.txt, i.txt, h.txt.")) t)
              (list (list (format "Not merged: error: Unable to create '%s.git/index.lock': File exists."
                                  root))
                    t))
        (reverse given)
        "each time the user is told why, and has what they had")))))

; UC-116: Merge a Worktree's changes into the project, Minimal guarantee and Extensions 3a, 3b, and 3c
; UI-120: The reply to a merge, cases 1 to 6
; BR-17: User source state changes only by a change the user approved, Rule
; BR-73: A Buffer that visits a file the model edits shows the new text, Example 3
(deftest emacs-as-harness-merge-refused-changes-nothing ()
  (let ((given nil)
        (wanted nil))
    (cl-labels ((write (file text)
                  (lambda (project) (worktree-test--write project file text)))
                (begun (marker)
                  (write (concat ".git/" marker) ""))
                (typed (file)
                  (lambda (project)
                    (with-current-buffer (find-file-noselect (concat project file))
                      (insert "mine ")))))
      (pcase-dolist
          (`(,name ,reply ,rows ,setup ,writes)
           (list
            (list 'changed (concat review-test--uncommitted "a.txt.")
                  (list (doubles-git-status-row " M a.txt")) (write "a.txt" "mine\n"))
            (list 'staged (concat review-test--uncommitted "a.txt.")
                  (list (doubles-git-status-row "M  a.txt")) (write "a.txt" "mine\n"))
            (list 'deleted (concat review-test--uncommitted "a.txt.")
                  (list (doubles-git-status-row " D a.txt"))
                  (lambda (project) (delete-file (concat project "a.txt"))))
            (list 'untracked (concat review-test--uncommitted "new.txt.")
                  (list (doubles-git-status-row "?? new.txt")) (write "new.txt" "mine\n"))
            (list 'unsaved (concat review-test--uncommitted "a.txt.") nil (typed "a.txt"))
            (list 'unsaved-new (concat review-test--uncommitted "new.txt.") nil (typed "new.txt"))
            (list 'conflict "Not merged; these files conflict: a.txt, b.txt."
                  (list (doubles-git-conflict-row "a.txt" "b.txt")) #'ignore)
            (list 'no-name "Not merged: fatal: no email was given and auto-detection is disabled."
                  doubles-git-no-name #'ignore '("commit-tree"))
            (list 'no-branch "Not merged; no branch is checked out in the Project."
                  doubles-git-detached #'ignore)
            (list 'no-commit "Not merged; the Project has no commit yet." doubles-git-unborn #'ignore)
            (list 'revert "Not merged; finish or abort the revert in the Project first."
                  nil (begun "REVERT_HEAD"))
            (list 'am "Not merged; finish or abort the am in the Project first."
                  nil (begun "rebase-apply/applying"))
            (list 'rebase "Not merged; finish or abort the rebase in the Project first."
                  doubles-git-detached (begun "rebase-merge/done"))
            (list 'merge "Not merged; finish or abort the merge in the Project first."
                  nil (begun "MERGE_HEAD"))
            (list 'cherry-pick "Not merged; finish or abort the cherry-pick in the Project first."
                  nil (begun "CHERRY_PICK_HEAD"))
            (list 'bisect "Not merged; finish or abort the bisect in the Project first."
                  nil (begun "BISECT_START"))
            (list 'git (concat review-test--uncommitted "a.txt, new.txt.") nil
                  (lambda (project)
                    (worktree-test--write project "a.txt" "mine\n")
                    (worktree-test--write project "new.txt" "mine\n"))
                  '("commit-tree" "merge"))
            (list 'folder (concat review-test--uncommitted "new.txt.") nil
                  (write "new.txt/mine" "mine\n") '("commit-tree" "merge"))))
        (review-test--merge-on-double
         rows
         (lambda (id project _)
           (funcall setup project)
           (let* ((text (review-test--review id))
                  (before (review-test--project-state project))
                  (told (review-test--press-merge id)))
             (push (list name told (review-test--writes)
                         (equal before (review-test--project-state project))
                         (equal text (review-test--text id)))
                   given)
             (push (list name (list reply) writes t t) wanted))))))
    ; UI-120: The reply to a merge, cases 1 to 6
    (assert-equal (reverse wanted) (reverse given)
                  "each is told why, and the Project, its Buffers, and the review are as before"))
  (review-test--merge-on-double
   (list (doubles-git-status-row " M b.txt" "?? c.txt"))
   (lambda (id project _)
     (worktree-test--write project "b.txt" "mine\n")
     (worktree-test--write project "c.txt" "mine\n")
     (find-file-noselect (concat project "a.txt"))
     (review-test--review id)
     (let ((told (review-test--press-merge id)))
       ; BR-73: A Buffer that visits a file the model edits shows the new text, Example 3
       (assert-equal (list '("Merged into main.") '(("a.txt" "two\n" nil)) review-test--merge-writes)
                     (list told (review-test--buffers project) (review-test--writes))
                     "with other files of the user's changed it is merged")))))

; UC-116: Merge a Worktree's changes into the project, Extension 2b and Stakeholders and interests, i1
(deftest emacs-as-harness-merge-shows-again-what-is-not-as-shown ()
  (let ((again (lambda (id project change)
                 (review-test--review id)
                 (select-window (get-buffer-window (format "*review of %s*" id)))
                 (funcall change)
                 (let* ((before (review-test--project-state project))
                        (written (length (review-test--writes)))
                        (told (review-test--press-merge id)))
                   (list told (and (= written (length (review-test--writes)))
                                   (equal before (review-test--project-state project))))))))
    (review-test--merge-on-double
     nil
     (lambda (id project _)
       ; UC-116: Merge a Worktree's changes into the project, Extension 2b
       (assert-equal
        '((nil t) t)
        (list (funcall again id project
                       (lambda ()
                         (review-test--answer
                          (list `(("write-tree") . ,(concat (doubles-git-id "third") "\n"))
                                (doubles-git-names-row '("base" "third") "a.txt" "new.txt")
                                (doubles-git-diff-row "+three\n" "third")))))
              (and (string-search "+three\n" (review-test--text id)) t))
        "a file changed since is shown again, and nothing merged")))
    (review-test--merge-on-double
     (list (doubles-git-names-row '("base" "present") "a.txt"))
     (lambda (id project _)
       ; UC-116: Merge a Worktree's changes into the project, Extension 2b
       (assert-equal
        '((nil t) "1 file changed for other — C-c C-c merge, C-c C-k comment")
        (list (funcall again id project
                       (lambda ()
                         (doubles-git-answer
                          `(("symbolic-ref" "-q" "--short" "HEAD")
                            . ,(lambda (folder _)
                                 (if (equal folder project) "other\n" "own\n"))))))
              (review-test--shown-first id))
        "another branch checked out since is shown again, and nothing merged")
       (doubles-git-answer '(("symbolic-ref" "-q" "--short" "HEAD") . doubles--git-branch))
       (let ((text (review-test--review id)))
         ; UC-116: Merge a Worktree's changes into the project, Stakeholders and interests, i1
         (assert-equal (list '(nil t) text)
                       (list (funcall again id project (lambda () (views-test--press "R")))
                             (review-test--text id))
                       "a text of the review that was changed is shown again, and nothing merged"))
       (let ((base (concat (doubles-git-id "base") "\n")))
         (review-test--answer `((("rev-parse" "-q" "--verify") . ,base)
                                (("rev-parse" "--verify" "HEAD") . ,base))))
       (review-test--review id)
       (review-test--answer '((("rev-parse" "-q" "--verify") . doubles--git-checked-out)
                              (("rev-parse" "--verify" "HEAD") . doubles--git-checked-out)))
       ; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
       (assert-equal (list '("Merged into main.") (doubles-git-id "project") "two\n")
                     (list (review-test--press-merge id)
                           (cl-loop for (_ . call) in (doubles-git-calls)
                                    for arguments = (doubles-git-bare call)
                                    when (and (equal (car arguments) "commit-tree")
                                              (member "-F" arguments))
                                    return (cadr (member "-p" arguments)))
                           (worktree-test--read (concat project "a.txt")))
                     "a branch that has only moved on is merged into")
       ; UI-182: The review of a Worktree's changes, its words
       (assert-equal '((nil t) "No changes.\n")
                     (list (funcall again id project #'ignore) (review-test--text id))
                     "with no changes nothing is done")
       (doubles-git-answer '(("rev-list" "-1") . ""))
       ; UI-182: The review of a Worktree's changes, case 5
       (assert-equal '((nil t) "No commit of the harness is left on this branch.\n")
                     (list (funcall again id project #'ignore) (review-test--text id))
                     "and with no commit of the harness left")))))


; ADR-10: Let the harness, not a model's command, write to Git, Decision
; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
(deftest emacs-as-harness-merge-is-one-plain-commit-whatever-the-user-set ()
  (review-test--call
   (lambda (directory root)
     (review-test--name-the-user root)
     (worktree-test--commit root "a.txt" "one\n" "own.txt" "o\n")
     (worktree-test--git directory "init" "-q" "-b" "main" "decoy")
     (let* ((id (review-test--start))
            (events '("pre-commit" "prepare-commit-msg" "commit-msg" "post-commit"
                      "pre-merge-commit" "post-merge" "post-checkout" "reference-transaction"
                      "post-index-change"))
            (ran (concat directory "ran"))
            (before (review-test--head root)))
       (worktree-test--write (worktree-test--tree id) "a.txt" "two\n")
       (review-test--review id)
       (dolist (setting `(("merge.ff" "false")
                          ("branch.main.mergeOptions" "--squash --no-commit")
                          ("merge.autostash" "true")
                          ("merge.verifySignatures" "true")
                          ("commit.gpgsign" "true")
                          ("gpg.program" "false")
                          ("submodule.recurse" "true")
                          ("hook.theirs.command"
                           ,(format "echo >>%s; cat >/dev/null; true" ran))))
         (apply #'worktree-test--git root "config" setting))
       (dolist (event events)
         (worktree-test--write root (concat ".git/hooks/" event)
                               (format "#!/bin/sh\necho %s >>%s\n" event ran))
         (set-file-modes (concat root ".git/hooks/" event) #o755))
       (with-temp-buffer
         (dolist (event events)
           (let ((default-directory root))
             (call-process "git" nil t nil "config" "--add" "hook.theirs.event" event))))
       (worktree-test--write root "own.txt" "mine\n")
       (worktree-test--git root "add" "own.txt")
       (ignore-errors (delete-file ran))
       ; Git snapshots of a working tree, What an inherited variable makes Git write to
       (let ((told (let ((process-environment
                          (cons (concat "GIT_DIR=" directory "decoy/.git")
                                process-environment)))
                     (review-test--press-merge id)))
             (left (file-exists-p ran)))
         (worktree-test--git root "config" "--remove-section" "hook.theirs")
         ; ADR-10: Let the harness, not a model's command, write to Git, Decision
         (assert-equal (list '("Merged into main.") nil (concat before "\n") "N\n" "two\n" "M  own.txt\n")
                       (list told
                             left
                             (worktree-test--git root "log" "-1" "--format=%P" "main")
                             (worktree-test--git root "log" "-1" "--format=%G?" "main")
                             (worktree-test--read (concat root "a.txt"))
                             (worktree-test--git root "status" "--porcelain"))
                       "one plain commit, unsigned, and no hook ran"))))))

(defun review-test--made-repository-rows (names ignorecase)
  "Rows for a merge whose merged tree has NAMES too, core.ignorecase IGNORECASE.
They stand before those of `doubles-git-changed'."
  `((("symbolic-ref" "-q" "HEAD")
     . ,(lambda (folder arguments)
          (concat "refs/heads/" (doubles--git-branch folder arguments))))
    (("status") . "")
    (("rev-parse" "--verify" "HEAD")
     . ,(lambda (folder _)
          (concat (doubles-git-id (if (doubles--git-worktree-p folder) "base" "project")) "\n")))
    (("commit-tree") . ,(concat (doubles-git-id "commit") "\n"))
    (("merge-tree") . ,(concat (doubles-git-id "merged") "\0"))
    ,(doubles-git-names-row '("project" "merged") "a.txt" "new.txt")
    (("ls-tree" "-r" "-z" "--name-only" "--full-tree" ,(doubles-git-id "project")) . "a.txt\0")
    (("ls-tree" "-r" "-z" "--name-only" "--full-tree" ,(doubles-git-id "merged"))
     . ,(mapconcat (lambda (name) (concat name "\0")) (cons "a.txt" names) ""))
    (("config" "--type=bool") . ,ignorecase)
    (("update-ref" "HEAD" ,(doubles-git-id "commit") ,(doubles-git-id "base")) . "")
    (("read-tree" "--reset" ,(doubles-git-id "commit")) . "")
    (("update-index") . "")))

(defun review-test--merge-making (rows function)
  "Review a change on the double with ROWS, and call FUNCTION.
FUNCTION is called with the session_id, and with what presses C-c C-c, each
question answered by what its argument gives.  That returns what the user is
told, or `quit', each question with `inhibit-quit' there, and how often the
Project was written so far, a write that a C-g could cut short counting 100."
  (review-test--on-double
   (append rows doubles-git-changed)
   (lambda (id _ _)
     (let ((written 0))
       ; Test doubles in Emacs Lisp, What follows for our tests
       (with-fake emacs-as-harness--call-with-git
           (lambda (root _)
             (and (file-exists-p (concat root ".git/MERGE_HEAD")) '(merge)))
         (with-fake emacs-as-harness-review--fast-forward
             (lambda (&rest _) (cl-incf written (if inhibit-quit 1 100)))
           (review-test--review id)
           (funcall
            function id
            (lambda (answer)
              (let ((asked nil)
                    (told nil))
                (cl-letf (((symbol-function 'yes-or-no-p)
                           (lambda (question)
                             (push (list question inhibit-quit) asked)
                             (funcall answer))))
                  (setq told (condition-case nil
                                 (review-test--press-merge id)
                               (quit 'quit))))
                (list told (nreverse asked) written))))))))))

(defun review-test--writing-calls ()
  "The calls of Git so far that write a branch or an index of the user's."
  (seq-filter (lambda (call)
                (member (car (doubles-git-bare (cdr call)))
                        '("merge" "update-ref" "read-tree" "update-index")))
              (doubles-git-calls)))

; UC-116: Merge a Worktree's changes into the project, Extension 3d and Minimal guarantee
; UI-184: The question before a merge that makes a Git repository
(deftest emacs-as-harness-merge-asks-before-it-makes-a-repository ()
  (review-test--merge-making
   (review-test--made-repository-rows
    '("a\nb/HEAD" "a\nb/commondir" "docs/HEAD" "docs/commondir") "false\n")
   (lambda (_ press)
     (let* ((asked (list (list (concat "This makes Git repositories in: a\\N{U+000A}b, docs. "
                                       "Git will run what their settings name. Merge anyway? ")
                               nil)))
            (review (seq-find (lambda (buffer)
                                (string-prefix-p "*review of " (buffer-name buffer)))
                              (buffer-list)))
            (tick (buffer-chars-modified-tick review)))
       (funcall press #'ignore)
       ; UC-116: Merge a Worktree's changes into the project, Extension 3d
       (assert-equal tick (buffer-chars-modified-tick review)
                     "a no does not make the review again")
       ; UC-116: Merge a Worktree's changes into the project, Extension 3d
       (assert-equal (list (list nil asked 0)
                           (list 'quit asked 0)
                           (list '("Not merged: No answer.") asked 0)
                           nil)
                     (list (funcall press #'ignore)
                           (funcall press (lambda () (signal 'quit nil)))
                           (funcall press (lambda () (error "No answer")))
                           (review-test--writing-calls))
                     "no, C-g, and an error leave all as it was, and each merge asks again")
       ; UC-116: Merge a Worktree's changes into the project, Extension 3d
       (assert-equal (list (list '("Merged into main.") asked 1)
                           (list nil asked 1))
                     (list (funcall press (lambda () t))
                           (funcall press #'ignore))
                     "yes merges that once, and the next merge is asked anew")))))

; UC-116: Merge a Worktree's changes into the project, Extensions 2b and 3d, and Stakeholders and interests, i1
(deftest emacs-as-harness-merge-shows-again-what-changed-while-it-asked ()
  (let* ((names '("docs/HEAD" "docs/commondir"))
         (other-tree
          `((("write-tree") . ,(concat (doubles-git-id "other") "\n"))
            ,(doubles-git-names-row '("base" "other") "a.txt")
            ,(doubles-git-diff-row "diff --git a/a.txt b/a.txt\n+three\n" "other")))
         (other-merged
          `((("merge-tree") . ,(concat (doubles-git-id "merged too") "\0"))
            ,(doubles-git-names-row '("project" "merged too") "a.txt")
            (("ls-tree" "-r" "-z" "--name-only" "--full-tree" ,(doubles-git-id "merged too"))
             . "docs/HEAD\0docs/commondir\0")))
         (moved-on
          `((("rev-parse" "--verify" "HEAD")
             . ,(lambda (folder _)
                  (concat (doubles-git-id (if (doubles--git-worktree-p folder) "base" "moved")) "\n")))
            ,(doubles-git-names-row '("moved" "merged") "a.txt")
            (("ls-tree" "-r" "-z" "--name-only" "--full-tree" ,(doubles-git-id "moved")) . "a.txt\0")))
         (other-branch '((("symbolic-ref" "-q" "--short" "HEAD") . "other\n")))
         (cases
          (list
           (list "the Worktree" other-tree nil)
           (list "the branch" other-branch nil)
           (list "the branch, and the review made again" other-branch t)
           (list "the Worktree's tree alone, and the review made again" other-tree t)
           (list "the tree to be merged" other-merged nil)
           (list "the Project's commit" moved-on nil)
           (list "the Worktree, and the review made again" (append other-tree other-merged) t)))
         (given
          (mapcar
           (pcase-lambda (`(,case ,rows ,again))
             (let ((given nil))
               (review-test--merge-making
                (review-test--made-repository-rows names "false\n")
                (lambda (id press)
                  (let ((first (funcall press
                                        (lambda ()
                                          (mapc #'doubles-git-answer rows)
                                          (when again
                                            (with-current-buffer (format "*review of %s*" id)
                                              (emacs-as-harness-review)))
                                          t))))
                    (setq given (list case (car first) (length (cadr first)) (caddr first)
                                      (length (cadr (funcall press #'ignore))))))))
               given))
           cases)))
    ; UC-116: Merge a Worktree's changes into the project, Extension 2b
    (assert-equal (mapcar (lambda (case) (list (car case) nil 1 0 1)) cases)
                  given
                  "yes merges nothing else than was asked about, and the next merge asks")))

; UC-116: Merge a Worktree's changes into the project, Extensions 2b, 3b, 3c, and 3d, and Minimal guarantee
; UI-120: The reply to a merge, cases 2, 5, and 7
(deftest emacs-as-harness-merge-checks-again-after-the-yes ()
  (let* ((cases
          (list
           (list "the user's change"
                 (lambda (_) (doubles-git-answer '(("status") . " M a.txt\0")))
                 '("Not merged; you have uncommitted or unsaved changes in: a.txt."))
           (list "a merge begun"
                 (lambda (id)
                   (write-region "" nil (concat (plist-get (emacs-as-harness-conversation id) :root)
                                                ".git/MERGE_HEAD")
                                 nil 'silent))
                 '("Not merged; finish or abort the merge in the Project first."))
           (list "the Worktree's branch"
                 (lambda (_) (doubles-git-answer '(("symbolic-ref" "-q" "HEAD") . "refs/heads/other\n")))
                 '("Not merged; the Worktree is on other, not on its own branch."))
           (list "the review's text"
                 (lambda (id)
                   (with-current-buffer (format "*review of %s*" id)
                     (let ((inhibit-read-only t))
                       (insert "x"))))
                 nil)
           (list "the review killed"
                 (lambda (id) (kill-buffer (format "*review of %s*" id)))
                 nil)
           (list "the Worktree removed"
                 (lambda (id)
                   (delete-directory
                    (emacs-as-harness--worktree
                     id (plist-get (emacs-as-harness-conversation id) :root))
                    t))
                 ; UI-182: The review of a Worktree's changes, case 2
                 '("This Conversation has no Worktree."))))
         (given
          (mapcar
           (pcase-lambda (`(,case ,change ,_))
             (let ((given nil))
               (review-test--merge-making
                (review-test--made-repository-rows '("docs/HEAD" "docs/commondir") "false\n")
                (lambda (id press)
                  (let ((pressed (funcall press (lambda () (funcall change id) t))))
                    (setq given (list case (car pressed) (length (cadr pressed))
                                      (caddr pressed))))))
               given))
           cases)))
    ; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
    (assert-equal (mapcar (pcase-lambda (`(,case ,_ ,told)) (list case told 1 0)) cases)
                  given
                  "what is no longer so after the yes keeps the merge from being made")))

; UC-116: Merge a Worktree's changes into the project, Extension 3d
(deftest emacs-as-harness-merge-asks-by-the-case-git-ignores ()
  (let ((given (mapcar
                (lambda (ignorecase)
                  (let ((given nil))
                    (review-test--merge-making
                     (review-test--made-repository-rows
                      '("d/head" "d/objects/k" "d/refs/k") ignorecase)
                     (lambda (_ press)
                       (let ((pressed (funcall press #'ignore)))
                         (setq given (list (length (cadr pressed)) (caddr pressed))))))
                    given))
                '("true\n" "false\n"))))
    ; UC-116: Merge a Worktree's changes into the project, Extension 3d
    (assert-equal '((1 0) (0 1)) given
                  "asked where Git ignores case, and merged without a question where not")))

(defun review-test--wait (condition)
  "Wait until CONDITION returns non-nil, for half a minute at most."
  (let ((deadline (+ (float-time) 30))
        (given nil))
    (while (and (not (setq given (funcall condition)))
                (< (float-time) deadline))
      (accept-process-output nil 0.05))
    given))

; UC-116: Merge a Worktree's changes into the project, Minimal guarantee and Success guarantee
; Git snapshots of a working tree, A merge goes on where Emacs is killed
(deftest emacs-as-harness-merge-is-whole-where-emacs-is-killed ()
  (review-test--call
   (lambda (directory root)
     (review-test--name-the-user root)
     (worktree-test--commit root "a.txt" "a\n" "b.txt" "b\n" "c.txt" "c\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id))
            (transcript (plist-get (emacs-as-harness-conversation id) :transcript))
            (before (review-test--head root))
            (made (review-test--head tree))
            (new (lambda ()
                   (mapcar (lambda (name)
                             (ignore-errors (worktree-test--read (concat root name))))
                           '("a.txt" "b.txt" "c.txt")))))
       (dolist (name '("a" "b" "c"))
         (worktree-test--write tree (concat name ".txt") (concat name name "\n")))
       (worktree-test--write root ".git/info/attributes" "*.txt filter=slow\n")
       (worktree-test--git root "config" "filter.slow.clean" "cat")
       (worktree-test--git root "config" "filter.slow.smudge" "sleep 1; cat")
       (make-directory (concat directory "tmp"))
       (let ((child
              (let ((process-environment
                     (cons (concat "TMPDIR=" directory "tmp") process-environment)))
                (apply
                 #'start-process "merging" (generate-new-buffer " *merging*")
                 (expand-file-name invocation-name invocation-directory)
                 (append
                  '("-Q" "--batch")
                  (mapcan (lambda (path) (list "-L" (expand-file-name path))) load-path)
                  (list
                   "--eval"
                   (prin1-to-string
                    `(progn
                       (require 'cl-lib)
                       (require 'emacs-as-harness)
                       (require 'emacs-as-harness-review)
                       (setq emacs-as-harness-session-root ,emacs-as-harness-session-root
                             emacs-as-harness-worktree-root ,emacs-as-harness-worktree-root
                             emacs-as-harness-model "test-model")
                       (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                                  (lambda (&rest _) #'ignore)))
                         (emacs-as-harness--resume ,transcript
                                                   (emacs-as-harness--default-provider))
                         (with-temp-buffer
                           (setq emacs-as-harness-view-session-id ,id)
                           (emacs-as-harness-review))
                         (with-current-buffer ,(format "*review of %s*" id)
                           (emacs-as-harness-review-merge)))))))))))
         (unwind-protect
             (progn
               ; Git snapshots of a working tree, A merge goes on where Emacs is killed
               (assert-equal t (and (review-test--wait
                                     (lambda () (equal (car (funcall new)) "aa\n")))
                                    (process-live-p child)
                                    t)
                             (format "Git is writing: %s"
                                     (with-current-buffer (process-buffer child)
                                       (buffer-string))))
               (signal-process (process-id child) 'TERM)
               (review-test--wait (lambda () (not (process-live-p child))))
               (review-test--wait
                (lambda () (not (equal (review-test--head root "main") before))))
               ; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
               (assert-equal (list '("aa\n" "bb\n" "cc\n") "" nil made)
                             (list (funcall new)
                                   (worktree-test--git root "status" "--porcelain")
                                   (file-exists-p (concat root ".git/index.lock"))
                                   (review-test--head tree))
                             "the merge is whole, and the Worktree not yet told of it"))
           (when (process-live-p child)
             (signal-process (process-id child) 'KILL))))
       (let ((merged (review-test--head root "main")))
         (setq emacs-as-harness--conversations nil)
         (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                    (lambda (&rest _) #'ignore)))
           (emacs-as-harness--resume transcript (emacs-as-harness--default-provider)))
         (let ((text (review-test--review id)))
           ; UC-116: Merge a Worktree's changes into the project, Success guarantee
           (assert-equal (list t '("Merged into main.") merged "No changes.\n")
                         (list (string-prefix-p "3 files changed" text)
                               (review-test--press-merge id)
                               (review-test--head root "main")
                               (review-test--text id))
                         "the next Emacs makes no second commit")))))))

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
(deftest emacs-as-harness-merge-takes-a-first-line-longer-than-an-argument ()
  (let ((line (concat "Ändere " (make-string 140000 ?x)))
        (message nil))
    (review-test--merge-on-double
     (list (doubles-git-commit-row (lambda (text) (setq message text))))
     (lambda (id _ _)
       (review-test--review id)
       (let ((told (review-test--press-merge id)))
         ; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
         (assert-equal (list '("Merged into main.") t)
                       (list told (equal (concat line "\n") message))
                       "the whole line is the message")))
     line)))


(defun review-test--project (directory root)
  "What is in ROOT and in Git's index of it, and in DIRECTORY/else."
  (list (worktree-test--git root "status" "--porcelain")
        (worktree-test--git root "ls-files" "-s" "-t")
        (worktree-test--git root "log" "--format=%H")
        (mapcar (lambda (name)
                  (let ((path (concat root name)))
                    (list name (or (file-symlink-p path)
                                   (and (file-regular-p path)
                                        (list (worktree-test--read path)
                                              (file-executable-p path)))
                                   (file-directory-p path)))))
                '("-a.txt" "a.txt" "a1.txt" "a[1].txt" "b.txt" "d" "d/b.txt" "d/new.txt" "e.sh" "gone.txt" "new.txt"
                  "f" "g" "g/h" "l" "m" "z.x"))
        (let ((other (concat directory "else/")))
          (and (file-directory-p other)
               (mapcar (lambda (name)
                         (list name (worktree-test--read (concat other name))))
                       (directory-files other nil "\\`[^.]"))))))

(defconst review-test--filter
  "t=$(cat); case $t in BAD) exit 1;; esac; printf '%%s\\n' \"$t\"")

(defun review-test--give-up (setup change)
  "Merge a change that Git gives up, and say what is left of it.
SETUP prepares the Project, given its directory and root, before the Worktree
is made.  CHANGE changes the Worktree, given its root, and then the Project.
Return the reply, what the Project had before and has, and the text of a
Buffer that visits a.txt."
  (let ((result nil))
    (review-test--call
     (lambda (directory root)
       (review-test--name-the-user root)
       (worktree-test--commit root "a.txt" "a\n" "b.txt" "b\n" "gone.txt" "gone\n")
       (when setup
         (funcall setup directory root))
       (let* ((id (review-test--start))
              (tree (worktree-test--tree id))
              (buffer (find-file-noselect (concat root "a.txt")))
              (undo (funcall change directory root tree)))
         (review-test--review id)
         (let* ((before (review-test--project directory root))
                (told (review-test--press-merge id)))
           (when undo
             (funcall undo))
           (setq result (list told before (review-test--project directory root)
                              (with-current-buffer buffer (buffer-string))))))))
    result))

; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
; UI-120: The reply to a merge, case 3
; BR-73: A Buffer that visits a file the model edits shows the new text, Rule
; BR-17: User source state changes only by a change the user approved, Rule
(deftest emacs-as-harness-merge-given-up-part-way-leaves-the-project-as-it-was ()
  (pcase-let ((`(,told ,before ,after ,shown)
               (review-test--give-up
                (lambda (_ root)
                  (worktree-test--commit root "d/b.txt" "b\n"))
                (lambda (_ root tree)
                  (dolist (name '("a.txt" "b.txt" "d/b.txt" "new.txt"))
                    (worktree-test--write tree name "two\n"))
                  (delete-file (concat tree "gone.txt"))
                  (set-file-modes (concat root "d") #o555)
                  (lambda () (set-file-modes (concat root "d") #o755))))))
    ; UI-120: The reply to a merge, case 3
    (assert-equal '("Not merged: error: unable to unlink old 'd/b.txt': Permission denied.")
                  told "the user is told what Git says")
    ; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
    (assert-equal before after "what Git had written is put back")
    ; BR-73: A Buffer that visits a file the model edits shows the new text, Rule
    (assert-equal "a\n" shown "and the Buffer shows it"))
  (pcase-let ((`(,told ,before ,after ,shown)
               (review-test--give-up
                (lambda (_ root)
                  (worktree-test--git root "config" "core.autocrlf" "true")
                  (worktree-test--write root "e.sh" "e\n")
                  (worktree-test--write root "f" "f\n")
                  (worktree-test--write root "g/h" "h\n")
                  (make-symbolic-link "a.txt" (concat root "l"))
                  (worktree-test--commit root)
                  (worktree-test--git root "rm" "-q" "-r" "--cached" ".")
                  (worktree-test--git root "reset" "-q" "--hard"))
                (lambda (_ root tree)
                  (worktree-test--write tree "a.txt" "two\r\n")
                  (set-file-modes (concat tree "e.sh") #o755)
                  (delete-file (concat tree "f"))
                  (worktree-test--write tree "f/x" "x\n")
                  (delete-directory (concat tree "g") t)
                  (worktree-test--write tree "g" "g\n")
                  (delete-file (concat tree "l"))
                  (make-symbolic-link "b.txt" (concat tree "l"))
                  (make-symbolic-link "a.txt" (concat tree "m"))
                  (delete-file (concat tree "gone.txt"))
                  (worktree-test--write root ".git/refs/heads/main.lock" "")
                  nil))))
    ; UI-120: The reply to a merge, case 3
    (assert-equal t (string-prefix-p "Not merged: fatal: update_ref failed" (car told))
                  (format "the user is told: %s" told))
    ; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
    (assert-equal before after "the files and the index are put back")
    ; BR-73: A Buffer that visits a file the model edits shows the new text, Rule
    (assert-equal "a\n" shown "and the Buffer shows it"))
  (pcase-let ((`(,_ ,before ,after ,_)
               (review-test--give-up
                (lambda (_ root)
                  (worktree-test--commit root ".gitattributes" "z.x filter=f\n" "z.x" "z\n"))
                (lambda (_ root tree)
                  (worktree-test--git root "config" "filter.f.clean" "cat")
                  (worktree-test--git root "config" "filter.f.smudge" (format review-test--filter))
                  (worktree-test--git root "config" "filter.f.required" "true")
                  (worktree-test--write tree "a.txt" "two\n")
                  (worktree-test--write tree "z.x" "BAD\n")
                  nil))))
    ; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
    (assert-equal before after "a file Git took away is put back")))

; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
; UI-120: The reply to a merge, cases 2 and 3
(deftest emacs-as-harness-merge-takes-a-tabbed-line-for-a-file-only-after-git-s-words ()
  (pcase-let ((`(,told ,before ,after ,_)
               (review-test--give-up
                (lambda (_ root)
                  (worktree-test--commit root ".gitattributes" "z.x filter=f\n" "z.x" "z\n"))
                (lambda (_ root tree)
                  (worktree-test--git root "config" "filter.f.clean" "cat")
                  (worktree-test--git
                   root "config" "filter.f.smudge"
                   (concat "t=$(cat); case $t in BAD)"
                           " printf 'java.lang.Error\\n\\tat Main.java\\n' >&2; exit 1;; esac;"
                           " printf '%s\\n' \"$t\""))
                  (worktree-test--git root "config" "filter.f.required" "true")
                  (worktree-test--write tree "a.txt" "two\n")
                  (worktree-test--write tree "z.x" "BAD\n")
                  nil))))
    ; UI-120: The reply to a merge, case 3
    (assert-equal t (string-prefix-p "Not merged: error: external filter" (car told))
                  (format "the user is told what Git says: %s" told))
    ; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
    (assert-equal before after "and what Git had written is put back")))

; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
(deftest emacs-as-harness-merge-given-up-puts-back-what-attributes-wrote ()
  (dolist (case '((brings nil "*.txt text eol=crlf\n")
                  (changes "x y\n" "*.txt text eol=crlf\n")
                  (removes "*.txt text eol=crlf\n" nil)))
    (pcase-let*
        ((`(,name ,old ,new) case)
         (`(,_ ,before ,after ,_)
          (review-test--give-up
           (lambda (_ root)
             (worktree-test--write root "-a.txt" "a\n")
             (worktree-test--write root "d/b.txt" "b\n")
             (when old
               (worktree-test--write root ".gitattributes" old))
             (worktree-test--commit root)
             (worktree-test--git root "rm" "-q" "-r" "--cached" ".")
             (worktree-test--git root "reset" "-q" "--hard"))
           (lambda (_ root tree)
             (if new
                 (worktree-test--write tree ".gitattributes" new)
               (delete-file (concat tree ".gitattributes")))
             (dolist (file '("-a.txt" "a.txt" "new.txt"))
               (worktree-test--write tree file "two\n"))
             (if (eq name 'removes)
                 (progn (worktree-test--write root ".git/refs/heads/main.lock" "")
                        nil)
               (worktree-test--write tree "d/b.txt" "two\n")
               (set-file-modes (concat root "d") #o555)
               (lambda () (set-file-modes (concat root "d") #o755)))))))
      ; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
      (assert-equal before after
                    (format "%s .gitattributes: what Git had written is put back" name)))))

; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
; BR-17: User source state changes only by a change the user approved, Rule
(deftest emacs-as-harness-merge-given-up-leaves-what-is-written-as-it-puts-back ()
  (pcase-let ((`(,_ ,_ ,after ,_)
               (review-test--give-up
                (lambda (_ root)
                  (worktree-test--commit root ".gitattributes" "0.x filter=f\n" "0.x" "o\n"))
                (lambda (_ root tree)
                  (worktree-test--git root "config" "filter.f.clean" "cat")
                  (worktree-test--git
                   root "config" "filter.f.smudge"
                   (concat "t=$(cat); case $t in o) if grep -qx two a.txt; then echo theirs >a.txt; fi;;"
                           " esac; printf '%s\\n' \"$t\""))
                  (worktree-test--write tree "0.x" "n\n")
                  (worktree-test--write tree "a.txt" "two\n")
                  (worktree-test--write root ".git/refs/heads/main.lock" "")
                  nil))))
    ; BR-17: User source state changes only by a change the user approved, Rule
    (assert-equal '("theirs\n" nil) (cadr (assoc "a.txt" (nth 3 after)))
                  "what another wrote after it was looked at stays")))

; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
; BR-17: User source state changes only by a change the user approved, Rule
(deftest emacs-as-harness-merge-given-up-puts-back-a-file-by-its-name-alone ()
  (pcase-let ((`(,_ ,before ,after ,_)
               (review-test--give-up
                (lambda (_ root)
                  (worktree-test--commit root "a[1].txt" "a\n" "a1.txt" "a\n"))
                (lambda (_ root tree)
                  (worktree-test--write tree "a[1].txt" "two\n")
                  (worktree-test--write root "a1.txt" "staged\n")
                  (worktree-test--git root "add" "a1.txt")
                  (worktree-test--write root "a1.txt" "mine\n")
                  (worktree-test--write root ".git/refs/heads/main.lock" "")
                  nil))))
    ; BR-17: User source state changes only by a change the user approved, Rule
    (assert-equal before after "the user's file of a like name keeps both its changes")))

; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
; BR-17: User source state changes only by a change the user approved, Rule
(deftest emacs-as-harness-merge-given-up-leaves-what-another-has-written ()
  (pcase-let ((`(,_ ,_ ,after ,shown)
               (review-test--give-up
                (lambda (_ root)
                  (worktree-test--commit root ".gitattributes" "z.x filter=f\n" "z.x" "z\n"
                                         "e.sh" "e\n" "d/b.txt" "b\n"))
                (lambda (directory root tree)
                  (dolist (name '("a.txt" "b.txt" "e.sh" "new.txt" "d/b.txt" "d/new.txt" "z.x"))
                    (worktree-test--write tree name "two\n"))
                  (make-symbolic-link "b.txt" (concat tree "d/l"))
                  (delete-file (concat tree "gone.txt"))
                  (make-directory (concat directory "else"))
                  (worktree-test--git root "config" "filter.f.clean" "cat")
                  (worktree-test--git
                   root "config" "filter.f.smudge"
                   (concat "if test ! -e ../done && test -e new.txt; then touch ../done; echo theirs >a.txt; chmod +x e.sh;"
                           " echo theirs >gone.txt; echo theirs >new.txt;"
                           " mv d/b.txt d/new.txt d/l ../else/; rmdir d; ln -s ../else d; exit 1;"
                           " else cat; fi"))
                  (worktree-test--git root "config" "filter.f.required" "true")
                  nil))))
    ; BR-73: A Buffer that visits a file the model edits shows the new text, Rule
    (assert-equal "theirs\n" shown "the Buffer shows what is there")
    ; BR-17: User source state changes only by a change the user approved, Rule
    (assert-equal '(("a.txt" ("theirs\n" nil))
                    ("b.txt" ("b\n" nil))
                    ("d" "../else")
                    ("d/b.txt" ("two\n" nil))
                    ("d/new.txt" ("two\n" nil))
                    ("e.sh" ("two\n" t))
                    ("gone.txt" ("theirs\n" nil))
                    ("new.txt" ("theirs\n" nil)))
                  (seq-filter (lambda (entry) (and (cadr entry) (not (equal (car entry) "z.x"))))
                              (nth 3 after))
                  "only what still holds the merge's writing is put back")
    ; BR-17: User source state changes only by a change the user approved, Rule
    (assert-equal '(("b.txt" "two\n") ("l" "two\n") ("new.txt" "two\n"))
                  (nth 4 after)
                  "and nothing is reached through a link"))
  (pcase-let ((`(,_ ,_ ,after ,_)
               (review-test--give-up
                (lambda (_ root)
                  (worktree-test--commit root ".gitattributes" "z.x filter=f\n" "z.x" "z\n"))
                (lambda (_ root tree)
                  (worktree-test--write tree "a.txt" "two\n")
                  (worktree-test--write tree "z.x" "two\n")
                  (worktree-test--git root "config" "filter.f.clean" "cat")
                  (worktree-test--git
                   root "config" "filter.f.smudge"
                   (concat "git update-ref refs/heads/main"
                           " $(git commit-tree 'HEAD^{tree}' -p HEAD -m theirs); cat"))
                  nil))))
    ; BR-17: User source state changes only by a change the user approved, Rule
    (assert-equal '("two\n" nil) (cadr (assoc "a.txt" (nth 3 after)))
                  "nothing is put back over a branch that has moved")))

; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
; BR-17: User source state changes only by a change the user approved, Rule
(deftest emacs-as-harness-merge-given-up-before-it-writes-takes-nothing ()
  (pcase-let ((`(,told ,before ,after ,_)
               (review-test--give-up
                nil
                (lambda (_ root tree)
                  (worktree-test--write tree "a.txt" "two\n")
                  (worktree-test--write tree "new.txt" "new\n")
                  (worktree-test--write root "b.txt" "1\n")
                  (worktree-test--git root "stash")
                  (worktree-test--commit root "b.txt" "2\n")
                  (let ((default-directory root))
                    (call-process "git" nil nil nil "stash" "pop"))
                  (worktree-test--write root ".git/info/exclude" "new.txt\n")
                  (worktree-test--write root "new.txt" "new\n")
                  (worktree-test--git root "update-index" "--assume-unchanged" "a.txt")
                  (worktree-test--write root "a.txt" "two\n")
                  nil))))
    ; UI-120: The reply to a merge, case 3
    (assert-equal t (string-prefix-p "Not merged: error: Merging is not possible" (car told))
                  (format "the user is told: %s" told))
    ; BR-17: User source state changes only by a change the user approved, Rule
    (assert-equal before after "the user's files are as they were")))

; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
(deftest emacs-as-harness-merge-is-finished-before-a-quit ()
  (review-test--merge-on-double
   nil
   (lambda (id project _)
     (let ((put (symbol-function 'emacs-as-harness-review--fast-forward))
           (quit nil))
       (review-test--review id)
       (cl-letf (((symbol-function 'emacs-as-harness-review--fast-forward)
                  (lambda (&rest arguments)
                    (setq quit-flag t)
                    (apply put arguments))))
         (condition-case nil
             (review-test--press-merge id)
           (quit (setq quit t))))
       ; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
       (assert-equal (list t "two\n" "No changes.\n")
                     (list quit
                           (worktree-test--read (concat project "a.txt"))
                           (review-test--review id))
                     "the quit comes once the merge is whole, the Worktree told of it")))))


; UC-116: Merge a Worktree's changes into the project, Extension 2b and Stakeholders and interests, i1
(deftest emacs-as-harness-merge-shows-again-where-it-is-against-another-commit ()
  (review-test--merge-on-double
   nil
   (lambda (id project tree)
     (review-test--review id)
     (doubles-git-answer
      `(("rev-list" "-1")
        . ,(lambda (folder _)
             (if (equal folder tree) (concat (doubles-git-id "later") "\n") ""))))
     (let* ((before (review-test--project-state project))
            (told (review-test--press-merge id)))
       ; UC-116: Merge a Worktree's changes into the project, Extension 2b
       (assert-equal (list nil nil t "No changes.\n")
                     (list told
                           (review-test--writes)
                           (equal before (review-test--project-state project))
                           (review-test--text id))
                     "it is shown again, and nothing merged")))))

; UC-116: Merge a Worktree's changes into the project, Extension 3c and Minimal guarantee
; UI-120: The reply to a merge, case 7 and its example
(deftest emacs-as-harness-merge-takes-nothing-from-another-branch ()
  (pcase-dolist (`(,branch ,ref ,same) '(("try-again" "refs/heads/try-again")
                                         ("try-again" "refs/heads/try-again" t)
                                         ("no branch" nil)
                                         ("unborn" "refs/heads/unborn")))
    (review-test--merge-on-double
     (and same (list (doubles-git-names-row '("project" "merged"))))
     (lambda (id project tree)
       (review-test--review id)
       (doubles-git-answer
        `(("symbolic-ref" "-q" "HEAD")
          . ,(lambda (folder _)
               (cond ((not (equal folder tree)) "refs/heads/main\n")
                     (ref (concat ref "\n"))
                     (t (list 1 "" ""))))))
       (let* ((before (review-test--project-state project))
              (told (review-test--press-merge id)))
         ; UI-120: The reply to a merge, case 7 and its example
         (assert-equal
          (list (format "Not merged; the Worktree is on %s, not on its own branch." branch))
          told
          "the user is told the branch the Worktree is on")
         ; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
         (assert-equal (list nil t)
                       (list (review-test--writes)
                             (equal before (review-test--project-state project)))
                       "and nothing is merged, or committed to the branch"))))))


; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Rule and Examples 1, 2, 5, 6, and 7
; UI-182: The review of a Worktree's changes, case 18
(deftest emacs-as-harness-review-leaves-out-emacs-s-lock-and-auto-save-files ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "#notes#" "n\n" ".gitignore" "*.local\nign/\n")
     (worktree-test--write root "#a.txt#" "a\n")
     (make-symbolic-link "u@h.invalid:1" (concat root ".#a.txt"))
     (review-test--name-the-user root)
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id)))
       ; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Examples 5 and 6
       (assert-equal '(t nil nil)
                     (mapcar (lambda (name) (and (file-attributes (concat tree name)) t))
                             '("#notes#" "#a.txt#" ".#a.txt"))
                     "a new Worktree has the tracked file alone of the three")
       (worktree-test--write tree "#notes#" "changed\n")
       (make-symbolic-link "u@h.invalid:1" (concat tree ".#b.txt"))
       (dolist (name '("sub/#b.txt#" "ign/#c#" "p.local" "a.txt~" ".#plain" "#dir#/f"))
         (worktree-test--write tree name "x\n"))
       (let ((text (review-test--review id))
             (files nil)
             (start 0))
         (while (string-match "^diff --git a/\\(.*\\) b/" text start)
           (push (match-string 1 text) files)
           (setq start (match-end 0)))
         ; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Examples 1, 2, and 7
         ; UI-182: The review of a Worktree's changes, case 18
         (assert-equal
          '(("4 files changed for main — C-c C-c merge, C-c C-k comment"
             "Left out, since Git ignores them: p.local"
             "Left out, being auto-save files of Emacs: sub/#b.txt#, ign/#c#")
            ("#dir#/f" "#notes#" ".#plain" "a.txt~"))
          (list (split-string (car (split-string text "\n\n")) "\n" t) (nreverse files))
          "lock files are not named, and auto-save files are named as left out")
         ; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Example 2
         (assert-equal
          '(("Merged into main.") ("#dir#/f" "#notes#" ".#plain" "a.txt~"))
          (list (review-test--press-merge id)
                (split-string (worktree-test--git root "show" "--name-only" "--format=" "HEAD")
                              "\n" t))
          "the Project gets neither kind"))))))

; UI-182: The review of a Worktree's changes, case 18
(deftest emacs-as-harness-review-names-an-auto-save-file-whatever-the-user-ignores ()
  (let ((given nil))
    (dolist (rows (list doubles-git-auto-save
                        '((("ls-files" "-o" "-i" "--exclude-standard" "-z") . "#a.txt#\0"))))
      (let ((told nil))
        (review-test--on-double
         (cons (doubles-git-add-row (lambda (_ names) (push names told))) rows)
         (lambda (id _ tree)
           (worktree-test--write tree "#a.txt#" "x\n")
           (let ((lines (split-string (review-test--review id) "\n" t)))
             (push (list lines told) given))))))
    ; UI-182: The review of a Worktree's changes, case 18
    ; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Rule
    (assert-equal
     (let ((lines '("No changes." "Left out, being auto-save files of Emacs: #a.txt#")))
       (list (list lines '(("." ":(exclude,top,literal)#a.txt#")))
             (list lines '(nil))))
     (nreverse given)
     "on its own line alone, and not added")))

; UI-182: The review of a Worktree's changes, case 18
(deftest emacs-as-harness-review-names-an-auto-save-file-where-all-but-it-is-ignored ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\n"
                            ".gitignore" "*\n!\\#*#\n!a.txt\n!.gitignore\n")
     (let ((id (review-test--start)))
       (worktree-test--write (worktree-test--tree id) "#a.txt#" "x\n")
       ; UI-182: The review of a Worktree's changes, case 18
       (assert-equal '("No changes." "Left out, being auto-save files of Emacs: #a.txt#")
                     (split-string (review-test--review id) "\n" t)
                     "on its own line alone")))))

; UI-182: The review of a Worktree's changes, cases 3, 8, and 9 and their examples
; UL-18: Snapshot, definition
(deftest emacs-as-harness-review-names-the-large-files-it-leaves-out ()
  (let ((emacs-as-harness--large-file 100)
        (large (make-string 200 ?x))
        (told nil))
    (review-test--on-double
     (list (doubles-git-add-row (lambda (_ names) (push names told)))
           '(("ls-files" "-o" "--exclude-standard" "-z") . "demo.mp4\0"))
     (lambda (id _ tree)
       (worktree-test--write tree "demo.mp4" large)
       ; UI-182: The review of a Worktree's changes, case 8 and its example
       (assert-equal "No changes.\nLeft out, being over 50 MB: demo.mp4\n"
                     (review-test--review id)
                     "the file is named where nothing else was changed")
       ; UL-18: Snapshot, definition
       (assert-equal '(("." ":(exclude,top,literal)demo.mp4")) told
                     "and is not added")
       (dolist (name '("b\nz" "c" "d" "e" "f"))
         (worktree-test--write tree (concat name ".mp4") large))
       (worktree-test--write tree "x.local" large)
       (worktree-test--write tree "small.txt" "s\n")
       (review-test--answer
        (append
         (list '(("ls-files" "-o" "--exclude-standard" "-z")
                 . "b\nz.mp4\0c.mp4\0d.mp4\0demo.mp4\0e.mp4\0f.mp4\0small.txt\0")
               '(("ls-files" "-o" "-i" "--exclude-standard" "-z") . "x.local\0")
               (doubles-git-names-row '("base" "present") "small.txt")
               `(("diff-tree" ,(doubles-git-id "base") ,(doubles-git-id "present"))
                 . ,(concat (doubles-git-entry nil "s") "small.txt\0"))
               (doubles-git-diff-row
                "diff --git a/small.txt b/small.txt\nnew file mode 100644\n--- /dev/null\n+++ b/small.txt\n@@ -0,0 +1 @@\n+s\n"))
         doubles-git-changed))
       (setq told nil)
       ; UI-182: The review of a Worktree's changes, cases 3 and 9
       (assert-equal
        (concat "1 file changed for main — C-c C-c merge, C-c C-k comment\n"
                "Left out, since Git ignores them: x.local\n"
                "Left out, being over 50 MB: b\\N{U+000A}z.mp4, c.mp4, d.mp4, demo.mp4, e.mp4"
                " and 1 more\n\ndiff --git a/small.txt b/small.txt\n")
        (car (split-string (review-test--review id) "new file mode"))
        "five of them are named, after the ignored ones, which are not named as large")
       ; UL-18: Snapshot, definition
       (assert-equal
        (list (cons "." (mapcar (lambda (name) (concat ":(exclude,top,literal)" name ".mp4"))
                                '("b\nz" "c" "d" "demo" "e" "f"))))
        told
        "none of the six is added")))))

; UI-182: The review of a Worktree's changes, cases 6 and 7 and their examples
(deftest emacs-as-harness-review-names-the-files-a-filter-rewrites ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--git root "config" "filter.up.clean" "sed s/a/A/")
     (worktree-test--git root "config" "filter.out.smudge" "sed s/a/A/")
     (worktree-test--git root "config" "filter.off.clean" "")
     (worktree-test--commit root ".gitattributes"
                            "*.png filter=up\n*.out filter=out\n*.off filter=off\n*.no filter=none\n"
                            "gone.png" "a\n" "same.png" "a\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id)))
       (dolist (name '("logo.png" "b.off" "c.no" "d.txt" "e.dat"))
         (worktree-test--write tree name "a\n"))
       (make-symbolic-link "d.txt" (concat tree "link.png"))
       ; UI-182: The review of a Worktree's changes, case 6 and its example
       (assert-equal "Not shown as they are, since Git filters them: logo.png"
                     (nth 1 (split-string (review-test--review id) "\n"))
                     "only a changed file that a configured filter rewrites is named")
       (delete-file (concat tree "gone.png"))
       (worktree-test--write tree "f.out" "a\n")
       (worktree-test--write tree ".gitattributes"
                             (concat (worktree-test--read (concat tree ".gitattributes"))
                                     "*.dat filter=up\n"))
       (worktree-test--write tree "ü g.png" "a\n")
       (worktree-test--write tree "h.png" "a\n")
       (worktree-test--write tree "i.png" "a\n")
       ; UI-182: The review of a Worktree's changes, case 7
       (assert-equal
        (concat "Not shown as they are, since Git filters them: "
                "e.dat, f.out, gone.png, h.png, i.png and 2 more")
        (nth 1 (split-string (review-test--review id) "\n"))
        "a deleted file, a smudge alone, and the Worktree's changed attributes count")))))

; UI-182: The review of a Worktree's changes, case 6
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(deftest emacs-as-harness-review-asks-git-once-for-each-filter ()
  (let ((names '("a.png" "b.out" "c.png" "d.out" "e.png")))
    (review-test--on-double
     (append
      (list (apply #'doubles-git-names-row '("base" "present") names)
            `(("diff-tree" ,(doubles-git-id "base") ,(doubles-git-id "present"))
              . ,(mapconcat (lambda (name) (concat (doubles-git-entry nil name) name "\0"))
                            names ""))
            (cons '("check-attr" "-z" "filter" "--")
                  (lambda (_ arguments)
                    (mapconcat (lambda (file)
                                 (format "%s\0filter\0%s\0" file
                                         (if (string-suffix-p ".png" file) "up" "out")))
                               (cdr (member "--" arguments)) "")))
            (cons '("config" "--get")
                  (lambda (_ arguments)
                    (if (equal (nth 2 arguments) "filter.up.clean")
                        "sed s/a/A/\n"
                      (list 1 "" "")))))
      doubles-git-changed)
     (lambda (id _ _)
       (let ((text (review-test--review id)))
         ; UI-182: The review of a Worktree's changes, case 6
         (assert-equal "Not shown as they are, since Git filters them: a.png, c.png, e.png"
                       (nth 1 (split-string text "\n"))
                       "each file of a configured filter is named, in order")
         ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
         (assert-equal '("filter.up.clean"
                         "filter.out.clean" "filter.out.smudge" "filter.out.process")
                       (cl-loop for (_ . call) in (doubles-git-calls)
                                for arguments = (doubles-git-bare call)
                                when (equal (seq-take arguments 2) '("config" "--get"))
                                collect (nth 2 arguments))
                       "each filter is asked about once"))))))

; UI-182: The review of a Worktree's changes, case 3
(deftest emacs-as-harness-review-names-only-the-ignored-files-written-since-the-copying ()
  (review-test--on-double
   '((("ls-files" "-o" "-i" "--exclude-standard" "-z") . ".env\0kept.env\0new.env\0"))
   (lambda (id project tree)
     (worktree-test--write tree ".env" "a\n")
     (worktree-test--write tree "kept.env" "a\n")
     ; Git snapshots of a working tree, A copy keeps the time of its original, not of its writing
     (set-file-times (concat tree "kept.env") (encode-time '(0 0 0 1 1 2099 nil nil t)))
     ; IO-101: The ignored files a Worktree is given
     (write-region ".env\0kept.env\0" nil (emacs-as-harness--given-mark tree) nil 'silent)
     (let ((given (file-attribute-status-change-time
                   (file-attributes (emacs-as-harness--given-mark tree))))
           (clock (expand-file-name "../clock" project)))
       ; Git snapshots of a working tree, A copy keeps the time of its original, not of its writing
       (worktree-test--wait
        (lambda ()
          (write-region "" nil clock nil 'silent)
          (time-less-p (time-add given 0.02)
                       (file-attribute-status-change-time (file-attributes clock))))))
     (worktree-test--write tree ".env" "b\n")
     (worktree-test--write tree "new.env" "b\n")
     ; UI-182: The review of a Worktree's changes, case 3
     (assert-equal "No changes.\nLeft out, since Git ignores them: .env, new.env\n"
                   (review-test--review id)
                   "the copied file the model changed and the one it wrote are named"))))

; UI-182: The review of a Worktree's changes, case 3, and "A character of the diff that cannot be seen, or that turns the direction of the text, is shown by its number"
(deftest emacs-as-harness-review-names-the-ignored-files-that-are-no-copy-left-alone ()
  (let* ((ignored "*.env\nbuild/\ncache/\n")
         (cases
          (list
           (list "a file of a fork's Snapshot, ignored since" "gen/x.sh"
                 (lambda (_directory)
                   (let* ((source (worktree-test--begin
                                   'emacs-as-harness-start-change
                                   (lambda (id)
                                     (worktree-test--write (worktree-test--tree id) "gen/x.sh" "x\n"))
                                   "one"))
                          (fork (car (worktree-test--fork source))))
                     (worktree-test--write (worktree-test--tree fork) ".gitignore"
                                           (concat ignored "gen/\n"))
                     fork)))
           (list "a tracked folder renamed to an ignored one" "build/a.sh"
                 (lambda (_directory)
                   (let* ((id (review-test--start))
                          (tree (worktree-test--tree id)))
                     (rename-file (concat tree "src") (concat tree "build"))
                     id)))
           (list "a copy renamed" "cache/y"
                 (lambda (_directory)
                   (let* ((id (review-test--start))
                          (tree (worktree-test--tree id)))
                     (rename-file (concat tree "cache/x") (concat tree "cache/y"))
                     id)))
           (list "a copy whose name has a line break, written to" "a\\N{U+000A}z.env"
                 (lambda (directory)
                   (let* ((id (review-test--start))
                          (tree (worktree-test--tree id))
                          (given (file-attribute-status-change-time
                                  (file-attributes (emacs-as-harness--given-mark tree)))))
                     ; Git snapshots of a working tree, A copy keeps the time of its original, not of its writing
                     (worktree-test--wait
                      (lambda ()
                        (worktree-test--write directory "clock" "")
                        (time-less-p (time-add given 0.02)
                                     (file-attribute-status-change-time
                                      (file-attributes (concat directory "clock"))))))
                     (worktree-test--write tree "a\nz.env" "b\n")
                     id)))))
         (given
          (mapcar
           (pcase-lambda (`(,case ,_ ,change . ,_))
             (let ((line nil))
               (worktree-test--following
                (lambda (directory root)
                  (worktree-test--commit root "src/a.sh" "a\n" ".gitignore" ignored
                                         ".worktreeinclude" "*.env\ncache/\n")
                  (dolist (name '(".env" "a\nz.env" "two\nlines.env" "ü.env" "cache/x"))
                    (worktree-test--write root name "a\n"))
                  (setq line (nth 1 (split-string
                                     (review-test--review (funcall change directory))
                                     "\n")))))
               (list case line)))
           cases)))
    ; UI-182: The review of a Worktree's changes, case 3
    (assert-equal (mapcar (pcase-lambda (`(,case ,name ,_))
                            (list case (concat "Left out, since Git ignores them: " name)))
                          cases)
                  given
                  "each names its files, and not the copies left alone")))

(defun review-test--remove (session-id &optional answer)
  "Run the command that removes a Worktree in a Buffer that shows SESSION-ID.
ANSWER is called at each question, which is answered yes without it.  Return
what the user is told, and each question with whether the review was shown."
  (let ((told nil)
        (asked nil))
    (cl-letf (((symbol-function 'yes-or-no-p)
               (lambda (question)
                 (push (list question
                             (and (get-buffer-window (format "*review of %s*" session-id)) t))
                       asked)
                 (if answer (funcall answer) t)))
              ((symbol-function 'message)
               (lambda (format &rest arguments)
                 ; UI-182: The review of a Worktree's changes, case 20
                 (let ((said (and format (apply #'format-message format arguments))))
                   (unless (member said '(nil "Preparing the review; C-g gives up."))
                     (push said told)))
                 nil)))
      (with-temp-buffer
        (setq emacs-as-harness-view-session-id session-id)
        (condition-case nil
            (call-interactively 'emacs-as-harness-remove-worktree)
          (quit (push 'quit told)))))
    (list (reverse told) (nreverse asked))))

(defun review-test--on-double (rows function &optional message)
  "Call FUNCTION as `doubles-call-with-worktree' does with ROWS and MESSAGE, one
window shown.  Afterwards the new Buffers are killed, their changes lost."
  (doubles-call-with-worktree
   rows
   (lambda (session-id project tree)
     (let ((emacs-as-harness-views--views nil)
           (emacs-as-harness-views--waiting nil)
           (buffers (buffer-list)))
       (unwind-protect
           (save-window-excursion
             (delete-other-windows)
             (funcall function session-id project tree))
         (dolist (buffer (seq-difference (buffer-list) buffers))
           (when (buffer-live-p buffer)
             (with-current-buffer buffer
               (set-buffer-modified-p nil))
             (kill-buffer buffer))))))
   message))

(defun review-test--merge-on-double (rows function &optional message)
  "Call FUNCTION as `review-test--on-double' does, ROWS before those of
`doubles-git-mergeable', and a.txt and b.txt in the Project."
  (review-test--on-double
   (append rows doubles-git-mergeable)
   (lambda (session-id project tree)
     (worktree-test--write project "a.txt" "one\n")
     (worktree-test--write project "b.txt" "b\n")
     (let ((vc-handled-backends nil)
           (create-lockfiles nil))
       (funcall function session-id project tree)))
   message))

(defun review-test--project-state (project)
  "The files and the Buffers of PROJECT."
  (list (worktree-test--files project) (review-test--buffers project)))

; ADR-10: Let the harness, not a model's command, write to Git, Decision
(defun review-test--writes ()
  "The calls of Git so far that write for a merge."
  (cl-loop for (_ . call) in (doubles-git-calls)
           for arguments = (doubles-git-bare call)
           when (or (member (car arguments) '("merge" "update-ref" "read-tree" "reset" "restore"))
                    (and (equal (car arguments) "commit-tree") (member "-F" arguments)))
           collect (car arguments)))

(defconst review-test--merge-writes
  '("commit-tree" "merge" "update-ref" "read-tree")
  "The calls that write for a merge that is made, in order.")

(defun review-test--answer (rows)
  "Put ROWS before the rows of the block, in their order."
  (mapc #'doubles-git-answer (reverse rows)))

(defun review-test--one-file ()
  "The rows of `doubles-git-changed', a.txt the only file that differs."
  (cons (doubles-git-names-row '("base" "present") "a.txt") doubles-git-changed))

(defun review-test--asked-of-git (session-id tree)
  "What the calls of Git so far ask to remove, with TREE and SESSION-ID named."
  (cl-loop for (_ . call) in (doubles-git-calls)
           for arguments = (doubles-git-bare call)
           when (member (seq-take arguments 2) '(("worktree" "remove") ("branch" "-D")))
           collect (mapcar (lambda (argument)
                             (string-replace
                              session-id "ID"
                              (string-replace (directory-file-name tree) "TREE" argument)))
                           arguments)))

(defun review-test--also-lost (session-id)
  "The lines of the review of SESSION-ID that say what is also lost."
  (when-let* ((review (get-buffer (format "*review of %s*" session-id))))
    (with-current-buffer review
      (seq-filter (lambda (line) (string-prefix-p "Also lost" line))
                  (split-string (buffer-substring-no-properties (point-min) (point-max))
                                "\n")))))

(defconst review-test--removed
  '(("worktree" "remove" "--force" "TREE")
    ("worktree" "remove" "--force" "--force" "TREE")
    ("branch" "-D" "harness/ID"))
  "What is asked of Git where a Worktree and its branch are removed")

; UI-133: The question before unmerged work is removed, its words and cases 1 to 9
; BR-81: No Worktree with unmerged work is removed without the user's agreement, Examples 1 to 3
; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Examples 3 and 4
; UC-94: Remove a Worktree, Main success scenario and Success guarantee
(deftest emacs-as-harness-remove-asks-before-work-is-lost ()
  (let* ((one "This loses unmerged changes in 1 file. Remove it? ")
         (left "This loses the files left out. Remove it? ")
         (untold "It cannot be told what this loses. Remove it? ")
         (new (lambda (&rest names)
                `((("ls-files" "-o" "--exclude-standard" "-z")
                   . ,(mapconcat (lambda (name) (concat name "\0")) names "")))))
         (cases
          (list
           (list "nothing" nil nil)
           (list "one file changed" (review-test--one-file) one)
           (list "two files changed"
                 (append
                  (list (doubles-git-names-row '("base" "present") "a.txt" "new.txt")
                        (car (funcall new "new.txt"))
                        `(("diff-tree" ,(doubles-git-id "base") ,(doubles-git-id "present"))
                          . ,(concat (doubles-git-entry "one" "two") "a.txt\0"
                                     (doubles-git-entry nil "new") "new.txt\0")))
                  doubles-git-changed)
                 "This loses unmerged changes in 2 files. Remove it? "
                 (lambda (tree)
                   (write-region "n\n" nil (concat tree "new.txt") nil 'silent)))
           (list "one, and a file left out"
                 (append (review-test--one-file) doubles-git-left-out)
                 "This loses unmerged changes in 1 file, and the files left out. Remove it? ")
           (list "a file left out alone" doubles-git-left-out left)
           (list "a commit" doubles-git-commit
                 "This loses commits on no other branch. Remove it? ")
           (list "a commit, and a file left out"
                 (append doubles-git-commit doubles-git-left-out)
                 "This loses commits on no other branch, and the files left out. Remove it? ")
           (list "a staged file" doubles-git-staged one)
           (list "no commit of the harness" '((("rev-list" "-1") . "")) untold)
           (list "an add that fails" '((("add" "-A" "--sparse") 128 "" "fatal: cannot add\n")) untold
                 #'ignore 'no-review)
           (list "a file over the limit" (funcall new "big.bin") left
                 (lambda (tree)
                   (setq emacs-as-harness--large-file 100)
                   (write-region (make-string 101 ?x) nil (concat tree "big.bin") nil 'silent)))
           (list "a repository made there" (funcall new "made/") left
                 (lambda (tree) (make-directory (concat tree "made/.git") t)))
           (list "a repository made in a folder of the Project"
                 `((("ls-files" "-s") . ,(format "100644 %s 0\tp/a.txt\000"
                                                 (doubles-git-id "p"))))
                 left
                 (lambda (tree) (make-directory (concat tree "p/.git") t)))
           (list "an auto-save file" (funcall new "#a.txt#") left)
           (list "a lock file" (funcall new ".#a.txt") nil
                 (lambda (tree)
                   (make-symbolic-link "u@h.invalid:1" (concat tree ".#a.txt"))))))
         (also-lost
          '(("a commit" "Also lost: commits on no other branch: Work")
            ("a commit, and a file left out" "Also lost: commits on no other branch: Work")
            ("a staged file" "Also lost: staged files: a.txt")))
         (given
          (mapcar
           (pcase-lambda (`(,case ,rows ,_ . ,more))
             (let ((given nil)
                   (lines nil)
                   (emacs-as-harness--large-file emacs-as-harness--large-file))
               (review-test--on-double
                rows
                (lambda (id _ tree)
                  (when (car more)
                    (funcall (car more) tree))
                  (setq given (append
                               (cons case
                                     (review-test--remove
                                      id (lambda ()
                                           (setq lines (review-test--also-lost id))
                                           t)))
                               (list (review-test--asked-of-git id tree))))))
               (append given (list lines))))
           cases)))
    ; UI-133: The question before unmerged work is removed, its words and cases 1 to 9
    (assert-equal
     (mapcar (pcase-lambda (`(,case ,_ ,question . ,more))
               (list case '("Worktree removed.")
                     (and question (list (list question (not (memq 'no-review more)))))
                     review-test--removed
                     (cdr (assoc case also-lost))))
             cases)
     given
     "asked where work would be lost, and then the Worktree and the branch are removed"))
  (review-test--on-double
   nil
   (lambda (id project _)
     (let ((aside (concat project ".git/worktrees/project/rebase-merge/autostash"))
           (commit (doubles-git-id "aside")))
       (make-directory (file-name-directory aside) t)
       (write-region (concat commit "\n") nil aside nil 'silent)
       (review-test--remove id)
       ; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule
       (assert-equal t (cl-some (lambda (call)
                                  (and (member "--no-commit-header" call)
                                       (member commit call)
                                       t))
                                (doubles-git-calls))
                     "what Git put aside is looked at for lost commits")))))

; UC-94: Remove a Worktree, Extensions 1a to 1c and 2a, and Minimal guarantee
; UI-131: The reply once a Worktree is removed, or not, cases 1 to 4
(deftest emacs-as-harness-remove-keeps-the-worktree ()
  (let* ((running "Not removed; this Conversation is still running.")
         (question '("This loses unmerged changes in 1 file. Remove it? " t))
         (status (lambda (value)
                   (lambda (id _ _)
                     (setf (emacs-as-harness--conversation-status
                            (cdr (assoc id emacs-as-harness--conversations)))
                           value)
                     nil)))
         (mounted
          (lambda (below)
            (lambda (id project _)
              (setq emacs-as-harness-worktree-root
                    (concat (file-name-directory (directory-file-name project))
                            "with space/"))
              (let ((tree (file-name-as-directory
                           (emacs-as-harness--worktree-directory id project)))
                    (mounts (concat emacs-as-harness-worktree-root "mountinfo")))
                (make-directory (concat tree "disk") t)
                (write-region "" nil (concat tree ".git") nil 'silent)
                (set-file-modes (concat tree "disk") #o555)
                (write-region
                 (format "22 1 8:2 / / rw - ext4 /dev/sda rw\n36 22 8:3 /d %s rw shared:1 - ext4 /dev/sdb rw\n"
                         (string-replace
                          " " "\\040" (directory-file-name (concat tree below))))
                 nil mounts nil 'silent)
                (setq emacs-as-harness-review--mountinfo mounts)
                tree))))
         (cases
          (list
           (list "no" nil #'ignore (lambda (_) nil) '() (list question))
           (list "C-g" '(quit) #'ignore (lambda (_) (signal 'quit nil)) '() (list question))
           (list "running" (list running) (funcall status 'running) nil '() nil)
           (list "asking" (list running) (funcall status 'asking) nil '() nil)
           (list "begun to run while the question was open" (list running) #'ignore
                 (lambda (id)
                   (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                              (lambda (&rest _) #'ignore)))
                     (emacs-as-harness-send-message id "More"))
                   t)
                 '() (list question))
           (list "no Worktree" '("This Conversation has no Worktree.")
                 (lambda (_ _ tree) (delete-file (concat tree ".git")))
                 nil '() nil)
           (list "Git cannot delete the folder"
                 '("Not removed: error: failed to delete 'TREE': Permission denied.")
                 #'ignore nil '(("worktree" "remove" "--force" "TREE")) (list question))
           (list "a folder mounted in it" '("Not removed: something is mounted in it.")
                 (funcall mounted "disk") nil '() nil)
           (list "a folder mounted at it" '("Not removed: something is mounted in it.")
                 (funcall mounted "") nil '() nil)))
         (given nil))
    (pcase-dolist (`(,case ,_ ,setup ,answer ,_ ,_) cases)
      (review-test--on-double
       (if (equal case "Git cannot delete the folder")
           (cons `(("worktree" "remove")
                   . ,(lambda (_ arguments)
                        (list 255 "" (format "error: failed to delete '%s': Permission denied\n"
                                             (car (last arguments))))))
                 (review-test--one-file))
         (review-test--one-file))
       (lambda (id project tree)
         (let* ((emacs-as-harness-review--mountinfo "/proc/self/mountinfo")
                (emacs-as-harness-worktree-root emacs-as-harness-worktree-root)
                (tree (or (funcall setup id project tree) tree)))
           (unwind-protect
               (pcase-let ((`(,told ,asked)
                            (review-test--remove
                             id (and answer (lambda () (funcall answer id))))))
                 (push (list case
                             (mapcar (lambda (words)
                                       (if (stringp words)
                                           (string-replace (directory-file-name tree) "TREE" words)
                                         words))
                                     told)
                             asked
                             (review-test--asked-of-git id tree)
                             (file-exists-p tree)
                             (and (file-exists-p (concat tree "disk"))
                                  (file-modes (concat tree "disk"))))
                       given))
             (when (file-exists-p (concat tree "disk"))
               (set-file-modes (concat tree "disk") #o755)))))))
    ; UC-94: Remove a Worktree, Extensions 1a to 1c and 2a
    (assert-equal
     (mapcar (pcase-lambda (`(,case ,told ,_ ,_ ,asked-of-git ,asked))
               (list case told asked asked-of-git t
                     (and (string-prefix-p "a folder mounted" case) #o555)))
             cases)
     (nreverse given)
     "each is told why, and nothing is removed"))
  (let ((told nil))
    (cl-letf (((symbol-function 'message)
               (lambda (format &rest arguments)
                 (when format (push (apply #'format-message format arguments) told))
                 nil)))
      (with-temp-buffer
        (call-interactively 'emacs-as-harness-remove-worktree)))
    ; UI-131: The reply once a Worktree is removed, or not, case 4
    (assert-equal '("There is no Conversation here.") told
                  "in a Buffer of no Conversation, that is said")))

; UI-186: The command that reviews a Worktree's changes
; UI-185: The command that forks a Conversation
(deftest emacs-as-harness-fork-and-review-say-where-there-is-no-conversation ()
  (let ((told nil))
    (cl-letf (((symbol-function 'message)
               (lambda (format &rest arguments)
                 (when format (push (apply #'format-message format arguments) told))
                 nil)))
      (dolist (command '(emacs-as-harness-fork-conversation emacs-as-harness-review))
        (with-temp-buffer
          (condition-case failure
              (call-interactively command)
            (error (push (error-message-string failure) told))))))
    ; UI-131: The reply once a Worktree is removed, or not, case 4
    (assert-equal '("There is no Conversation here." "There is no Conversation here.")
                  told
                  "in a Buffer of no Conversation, each command says that")))

; UC-94: Remove a Worktree, Minimal guarantee
(deftest emacs-as-harness-remove-asks-again-where-a-file-changed ()
  (let* ((one "This loses unmerged changes in 1 file. Remove it? ")
         (two "This loses unmerged changes in 2 files. Remove it? ")
         (left "This loses the files left out. Remove it? ")
         (now (lambda (&rest rows) (mapc #'doubles-git-answer (reverse rows))))
         (names (lambda (tree &rest files)
                  (apply #'doubles-git-names-row (list "base" tree) files)))
         (ignored (lambda (tree text)
                    (dolist (name '("a" "b" "c" "d" "e" "f"))
                      (write-region text nil (concat tree name ".local") nil 'silent))))
         (cases
          (list
           (list "a new file" (list one two) (review-test--one-file) #'ignore
                 (lambda (_) (funcall now (funcall names "present" "a.txt" "late.txt"))))
           (list "other text in a file counted" (list one one) (review-test--one-file) #'ignore
                 (lambda (_)
                   (funcall now `(("write-tree") . ,(concat (doubles-git-id "other") "\n"))
                            (funcall names "other" "a.txt")
                            (doubles-git-diff-row "" "other"))))
           (list "the sixth ignored file written" (list left left)
                 '((("ls-files" "-o" "-i" "--exclude-standard" "-z")
                    . "a.local\0b.local\0c.local\0d.local\0e.local\0f.local\0"))
                 (lambda (tree) (funcall ignored tree "p\n"))
                 (lambda (tree)
                   (write-region "other\n" nil (concat tree "f.local") nil 'silent)))
           (list "a commit made and dropped" (list one one) (review-test--one-file) #'ignore
                 (lambda (_) (apply now doubles-git-commit)))
           (list "a staged version changed" (list one one) doubles-git-staged #'ignore
                 (lambda (_)
                   (funcall now `(("diff-index")
                                  . ,(concat (doubles-git-entry "one" "three") "a.txt\0")))))))
         (given
          (mapcar
           (pcase-lambda (`(,case ,_ ,rows ,setup ,change))
             (let ((given nil))
               (review-test--on-double
                rows
                (lambda (id _ tree)
                  (funcall setup tree)
                  (let ((first t))
                    (setq given
                          (cons case
                                (review-test--remove id (lambda ()
                                                          (when first
                                                            (setq first nil)
                                                            (funcall change tree))
                                                          t)))))))
               given))
           cases)))
    ; UC-94: Remove a Worktree, Minimal guarantee
    (assert-equal
     (mapcar (pcase-lambda (`(,case ,questions . ,_))
               (list case '("Worktree removed.")
                     (mapcar (lambda (question) (list question t)) questions)))
             cases)
     given
     "each is asked again")))

; UC-94: Remove a Worktree, Success guarantee
(deftest emacs-as-harness-remove-takes-folders-that-cannot-be-written ()
  (let* ((modes nil)
         (rows (append
                `((("worktree" "remove")
                   . ,(lambda (_ arguments)
                        (let ((tree (file-name-as-directory (car (last arguments)))))
                          (unless modes
                            (setq modes (mapcar (lambda (folder)
                                                  (logand (file-modes (concat tree folder)) #o700))
                                                '("mod" "mod/cache" "shut"))))
                          (delete-directory tree t))
                        ""))
                  ,(doubles-git-names-row '("base" "present")
                                          "mod/cache/c.txt" "shut/s.txt"))
                doubles-git-changed)))
    (review-test--on-double
     rows
     (lambda (id _ tree)
       (let ((remove (symbol-function 'emacs-as-harness--remove-worktree))
             (quits-held nil))
         (dolist (file '("mod/cache/c.txt" "shut/s.txt"))
           (make-directory (file-name-directory (concat tree file)) t)
           (write-region "c\n" nil (concat tree file) nil 'silent))
         (set-file-modes (concat tree "mod/cache") #o555)
         (set-file-modes (concat tree "mod") #o555)
         (set-file-modes (concat tree "shut") 0)
         (unwind-protect
             ; UC-94: Remove a Worktree, Success guarantee
             (cl-letf (((symbol-function 'emacs-as-harness--remove-worktree)
                        (lambda (&rest arguments)
                          (setq quits-held inhibit-quit)
                          (apply remove arguments))))
               (assert-equal
                (list '(("Worktree removed.")
                        (("This loses unmerged changes in 2 files. Remove it? " t)))
                      (list #o700 #o700 #o700)
                      nil)
                (list (review-test--remove id) modes (file-exists-p tree))
                "folders of mode 555 and 000 are opened, and go with what they hold")
               ; UC-94: Remove a Worktree, Success guarantee
               (assert-equal t quits-held "a quit does not stop the removal halfway"))
           (dolist (folder '("mod" "mod/cache" "shut"))
             (when (file-exists-p (concat tree folder))
               (set-file-modes (concat tree folder) #o755)))))))))

; UC-94: Remove a Worktree, Extension 2a
; UI-131: The reply once a Worktree is removed, or not, case 3
(deftest emacs-as-harness-remove-leaves-a-worktree-the-user-locked ()
  (let ((refused "cannot remove a locked working tree")
        (given nil))
    (pcase-dolist (`(,mark ,words) '(("mine\n" ", lock reason: mine")
                                     ("" ";")
                                     ("initializing\n" ", lock reason: initializing")))
      (review-test--on-double
       (list `(("worktree" "remove")
               . ,(lambda (_ arguments)
                    (if (< (seq-count (lambda (argument) (equal argument "--force")) arguments) 2)
                        (list 128 "" (format "fatal: %s%s\nuse 'remove -f -f' to override\n"
                                             refused words))
                      (delete-directory (car (last arguments)) t)
                      ""))))
       (lambda (id project tree)
         (write-region mark nil (concat project ".git/worktrees/project/locked")
                       nil 'silent)
         (push (list (car (review-test--remove id))
                     (file-exists-p tree)
                     (review-test--asked-of-git id tree))
               given))))
    ; UC-94: Remove a Worktree, Extension 2a
    (assert-equal
     (list (list (list (concat "Not removed: fatal: " refused ", lock reason: mine."))
                 t '(("worktree" "remove" "--force" "TREE")))
           ; UI-131: The reply once a Worktree is removed, or not, case 3
           (list (list (concat "Not removed: fatal: " refused ";."))
                 t '(("worktree" "remove" "--force" "TREE")))
           (list '("Worktree removed.") nil
                 '(("worktree" "remove" "--force" "--force" "TREE")
                   ("worktree" "remove" "--force" "--force" "TREE")
                   ("branch" "-D" "harness/ID"))))
     (nreverse given)
     "the user's lock is kept, and the lock of a Worktree half made is not")))

; UC-94: Remove a Worktree, Extension 2a
(deftest emacs-as-harness-git-writes-its-words-untranslated ()
  (review-test--call
   (lambda (_ root)
     (let ((process-environment (cons "LANGUAGE=de" process-environment)))
       ; UC-94: Remove a Worktree, Extension 2a
       (assert-equal "C"
                     (emacs-as-harness--call-as-git root nil (lambda () (getenv "LANGUAGE")))
                     "so that the reason of a Worktree half made is read in any language")))))

; UI-182: The review of a Worktree's changes, case 20
; UI-120: The reply to a merge, its words
(deftest emacs-as-harness-review-says-that-it-is-being-prepared ()
  (review-test--on-double
   nil
   (lambda (id _ _)
     (let ((write (symbol-function 'emacs-as-harness--write-tree))
           (notice "Preparing the review; C-g gives up.")
           (fault nil)
           (told nil))
       (cl-flet ((told-by (function)
                   (setq told nil)
                   (cl-letf (((symbol-function 'message)
                              (lambda (format &rest arguments)
                                (push (and format (apply #'format-message format arguments))
                                      told)
                                nil))
                             ((symbol-function 'emacs-as-harness--write-tree)
                              (lambda (&rest arguments)
                                (push 'written told)
                                (when fault (funcall fault))
                                (apply write arguments))))
                     (condition-case nil
                         (funcall function)
                       ((error quit) (push 'ended told))))
                   (reverse told))
                 (review ()
                   (with-temp-buffer
                     (setq emacs-as-harness-view-session-id id)
                     (emacs-as-harness-review))))
         ; UI-182: The review of a Worktree's changes, case 20
         (assert-equal (list notice 'written nil) (told-by #'review)
                       "said while the tree is written, and then taken away")
         (dolist (signal (list (lambda () (error "Broken")) (lambda () (signal 'quit nil))))
           (setq fault signal)
           ; UI-182: The review of a Worktree's changes, case 20
           (assert-equal (list notice 'written nil 'ended) (told-by #'review)
                         "taken away after an error or a quit too")))))))

; UI-182: The review of a Worktree's changes, case 20
; UI-120: The reply to a merge, its words
(deftest emacs-as-harness-merge-tells-its-reply-last ()
  (pcase-dolist (`(,fault ,words)
                 (list (list nil "the reply comes after the review is shown anew")
                       (list (lambda () (error "Broken"))
                             "the commit is made and the reply is last where the showing fails")
                       (list (lambda () (signal 'quit nil))
                             "the commit is made and the reply is last where the showing is quit")))
    (review-test--merge-on-double
     nil
     (lambda (id _ _)
       (review-test--review id)
       (let ((write (symbol-function 'emacs-as-harness--write-tree))
             (notice "Preparing the review; C-g gives up.")
             (calls 0)
             (told nil))
         (cl-letf (((symbol-function 'message)
                    (lambda (format &rest arguments)
                      (push (and format (apply #'format-message format arguments)) told)
                      nil))
                   ((symbol-function 'emacs-as-harness--write-tree)
                    (lambda (&rest arguments)
                      (push 'written told)
                      (when (and fault (< 1 (cl-incf calls)))
                        (funcall fault))
                      (apply write arguments))))
           (select-window (get-buffer-window (format "*review of %s*" id)))
           (condition-case nil
               (views-test--press "C-c C-c")
             ((error quit) (push 'ended told))))
         ; UI-120: The reply to a merge, its words
         ; UI-182: The review of a Worktree's changes, case 20
         ; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
         (assert-equal (list (list 'written notice 'written nil "Merged into main.")
                             review-test--merge-writes)
                       (list (reverse told) (review-test--writes))
                       words))))))


; UI-173: The view of one Conversation, "while it has one"
; UI-19: The command that removes a Worktree
(deftest emacs-as-harness-remove-leaves-the-view-in-the-project ()
  (review-test--on-double
   nil
   (lambda (id _ tree)
     (emacs-as-harness-views-open id)
     (let* ((view (cdr (assoc id emacs-as-harness-views--views)))
            (before (buffer-local-value 'default-directory view)))
       (assert-equal '("Worktree removed.") (car (review-test--remove id)))
       (assert-equal (list (file-name-as-directory tree)
                           (plist-get (emacs-as-harness-conversation id) :root))
                     (list before (buffer-local-value 'default-directory view)))))))

; UI-166: The Artifact of a table or a chart, "C-c C-k, C-c C-f, and C-c C-r run them there as in the view" and "with point on no answer"
; UI-185: The command that forks a Conversation, "at the last answer where point is on none"
; UI-166: The Artifact of a table or a chart, "Its directory is that of the Conversation's view"
; IO-153: What an Extension can do with a Conversation, Format, open
(deftest review-fork-and-remove-from-an-artifact ()
  (review-test--call
   (lambda (directory root)
     (worktree-test--commit root "a.txt" "a\n")
     (let ((session-id (review-test--start))
           (other nil))
       (emacs-as-harness-stop-conversation session-id)
       (worktree-test--use session-id
                           '("show_artifact" . ((title . "Sizes") (table . "a | n\nx | 1"))))
       (worktree-test--answer session-id "Once more")
       ; UI-166: The Artifact of a table or a chart, "run them there as in the view": not on another Conversation
       (setq other (worktree-test--open root))
       (assert-equal other (car (emacs-as-harness-conversations)))
       (assert-equal '(t nil)
                     (list (emacs-as-harness-open-artifact session-id "call_0")
                           (emacs-as-harness-open-artifact session-id "call_9")))
       (let ((artifact (window-buffer))
             (tree (file-name-as-directory (worktree-test--tree session-id))))
         (cl-flet ((press (keys)
                     (switch-to-buffer artifact)
                     (call-interactively (key-binding (kbd keys)))))
           (assert-equal tree (buffer-local-value 'default-directory artifact))
           (press "C-c C-r")
           (assert-equal t (and (get-buffer (format "*review of %s*" session-id)) t))
           (press "C-c C-f")
           (let ((fork (seq-find (lambda (id) (not (member id (list session-id other))))
                                 (emacs-as-harness-conversations))))
             (assert-equal (list session-id t)
                           (list (plist-get (emacs-as-harness-conversation fork) :source)
                                 (and (member '("assistant" . "Once more")
                                              (plist-get (emacs-as-harness-conversation fork)
                                                         :shown))
                                      t))))
           (cl-letf (((symbol-function 'yes-or-no-p) (lambda (_) t)))
             (switch-to-buffer artifact)
             (call-interactively 'emacs-as-harness-remove-worktree))
           (assert-equal (list nil root)
                         (list (file-directory-p tree)
                               (buffer-local-value 'default-directory artifact)))))))))
