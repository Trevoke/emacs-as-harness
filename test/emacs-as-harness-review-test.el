;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'test-home)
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
; UC-93: Merge a Worktree's changes into the project, Main success scenario step 1 and Minimal guarantee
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
         ; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
         (assert-equal (list before project)
                       (list (list (worktree-test--read index) (worktree-test--files tree)
                                   (worktree-test--git root "for-each-ref"))
                             (worktree-test--state root))
                       "the Worktree, its index, the branches, and the Project are as before"))))))

; UI-182: The review of a Worktree's changes, case 13 and its examples
; UC-93: Merge a Worktree's changes into the project, Stakeholders and interests, i1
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
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\n")
     (let ((id (review-test--start)))
       ; UI-182: The review of a Worktree's changes, its words
       (assert-equal "No changes.\n" (review-test--review id) "nothing was changed")
       (let ((buffer (get-buffer (format "*review of %s*" id))))
         (worktree-test--write (worktree-test--tree id) "a.txt" "two\n")
         (select-window (get-buffer-window buffer))
         (views-test--press "g")
         ; UI-182: The review of a Worktree's changes, case 1
         (assert-equal (list t "1 file changed for main — C-c C-c merge, C-c C-k comment" 1)
                       (list (eq buffer (window-buffer))
                             (car (split-string (review-test--text id) "\n"))
                             (length (get-buffer-window-list buffer)))
                       "the same Buffer, in its window, has the diff")
         (worktree-test--write (worktree-test--tree id) "a.txt" "one\n")
         (views-test--press "C-c C-r")
         ; UI-182: The review of a Worktree's changes, its words
         (assert-equal "No changes.\n" (review-test--text id) "and is filled anew")
         (worktree-test--git root "checkout" "-q" "--detach")
         (worktree-test--write (worktree-test--tree id) "a.txt" "two\n")
         (views-test--press "g")
         ; UI-182: The review of a Worktree's changes, its words
         (assert-equal
          (format "1 file changed for %s — C-c C-c merge, C-c C-k comment"
                  (string-trim-right (worktree-test--git root "rev-parse" "--short" "HEAD")))
          (car (split-string (review-test--text id) "\n"))
          "with no branch checked out the commit is named"))))))

; UC-93: Merge a Worktree's changes into the project, Stakeholders and interests, i1
(deftest emacs-as-harness-review-keeps-no-undo-and-knows-its-text ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id)))
       (worktree-test--write tree "a.txt" "two\n")
       (review-test--review id)
       (worktree-test--write tree "a.txt" "three\n")
       (let ((text (review-test--review id)))
         (select-window (get-buffer-window (format "*review of %s*" id)))
         (ignore-errors (views-test--press "C-/"))
         (font-lock-ensure)
         ; UC-93: Merge a Worktree's changes into the project, Stakeholders and interests, i1
         (assert-equal (list text t)
                       (list (review-test--text id)
                             (eql emacs-as-harness-review--tick (buffer-chars-modified-tick)))
                       "undo brings back no older review, and the text is the one filled")
         (views-test--press "R")
         ; UC-93: Merge a Worktree's changes into the project, Stakeholders and interests, i1
         (assert-equal nil (eql emacs-as-harness-review--tick (buffer-chars-modified-tick))
                       "a command that changes the text is told by the tick"))))))

; UI-182: The review of a Worktree's changes, case 5
; UI-182: The review of a Worktree's changes, "against the files as they were when the Worktree was made"
(deftest emacs-as-harness-review-says-where-no-commit-of-the-harness-is-left ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id)))
       (worktree-test--write tree "a.txt" "two\n")
       (worktree-test--git tree "commit" "-q" "-a" "--amend" "-m" "mine")
       ; UI-182: The review of a Worktree's changes, case 5 and its example
       (assert-equal "No commit of the harness is left on this branch.\n"
                     (review-test--review id)
                     "the review says so")
       (worktree-test--git tree "reset" "-q" "--hard" "HEAD^")
       ; UI-182: The review of a Worktree's changes, case 5 and its example
       (assert-equal "No commit of the harness is left on this branch.\n"
                     (review-test--review id)
                     "and where the commit is taken away")
       (worktree-test--git tree "update-ref" "-d" "HEAD")
       ; UI-182: The review of a Worktree's changes, case 5 and its example
       (assert-equal "No commit of the harness is left on this branch.\n"
                     (review-test--review id)
                     "and where the branch has no commit at all")))))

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
         ; UC-93: Merge a Worktree's changes into the project, Stakeholders and interests, i1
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
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "a\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id))
            (jit-lock-defer-time 0.25)
            (jit-lock-defer-timer (timer-create))
            (jit-lock-defer-buffers nil))
       (worktree-test--write tree "a.txt" "\u202e\n")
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
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "a\nb\nc\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id))
            (name "z\u200bw.txt"))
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
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root ".gitignore" "*.local\n")
     (let ((id (review-test--start)))
       (dolist (name '("a\nz" "b" "c" "d" "e" "f"))
         (worktree-test--write (worktree-test--tree id) (concat name ".local") "x\n"))
       ; UI-182: The review of a Worktree's changes, case 4
       (assert-equal
        (concat "No changes.\nLeft out, since Git ignores them: "
                "a\\N{U+000A}z.local, b.local, c.local, d.local, e.local and 1 more\n")
        (review-test--review id)
        "five of the files are named, under the first line"))
     (let ((said nil))
       (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Look"))
                 ((symbol-function 'emacs-as-harness--raw-api-request)
                  (lambda (&rest _) #'ignore)))
         (call-interactively 'emacs-as-harness-start-conversation))
       (cl-letf (((symbol-function 'message)
                  (lambda (format &rest arguments)
                    (when format (push (apply #'format-message format arguments) said)))))
         (with-temp-buffer
           (setq emacs-as-harness-view-session-id (caar emacs-as-harness--conversations))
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

; UI-105: The command that reviews a Worktree's changes
; UC-93: Merge a Worktree's changes into the project, Extension 2a
(deftest emacs-as-harness-review-is-left-for-the-field-to-comment ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\n")
     (let ((emacs-as-harness-event-functions (list #'emacs-as-harness-views--follow)))
       (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                  (lambda (&rest _) #'ignore)))
         (pcase-let ((`(,id ,view ,_) (review-test--view)))
           (worktree-test--write (worktree-test--tree id) "a.txt" "two\n")
           (let ((before (worktree-test--state root))
                 (review (format "*review of %s*" id))
                 (sent nil))
             (select-window (get-buffer-window view))
             (set-window-point (selected-window) (with-current-buffer view (point-min)))
             (goto-char (point-min))
             (views-test--press "C-c C-r")
             ; UI-105: The command that reviews a Worktree's changes
             (assert-equal (list review t)
                           (list (buffer-name (window-buffer))
                                 (and (get-buffer-window view) t))
                           "C-c C-r shows the review beside the view")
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
             ; UC-93: Merge a Worktree's changes into the project, Extension 2a
             (assert-equal (list "Not so" t before)
                           (list (cdr (assq 'content (car (last sent))))
                                 (and (get-buffer-window review) t)
                                 (worktree-test--state root))
                           "the comment is the next message, and the Project is as before"))))))))

; UI-182: The review of a Worktree's changes, "as one diff in a diff buffer"
(deftest emacs-as-harness-review-goes-to-the-file-and-loses-no-hunk ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "a\nb\nc\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id)))
       (worktree-test--write tree "a.txt" "a\nU\nc\n")
       (let ((text (review-test--review id)))
         (select-window (get-buffer-window (format "*review of %s*" id)))
         (search-forward "+U")
         (set-window-point (selected-window) (point))
         (views-test--press "k")
         (views-test--press "K")
         ; UI-182: The review of a Worktree's changes, "as one diff"
         (assert-equal text (review-test--text id) "no hunk is taken out")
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
                       "RET goes to the Worktree's file, at the line"))))))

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
        (sort (delq nil (mapcar (lambda (buffer)
                                  (when (and (buffer-file-name buffer)
                                             (file-in-directory-p (buffer-file-name buffer) root))
                                    (with-current-buffer buffer
                                      (list (file-relative-name (buffer-file-name) root)
                                            (buffer-substring-no-properties (point-min) (point-max))
                                            (buffer-modified-p)))))
                                (buffer-list)))
              (lambda (a b) (string< (car a) (car b))))))

(defun review-test--name-the-user (root)
  (worktree-test--git root "config" "user.name" "U")
  (worktree-test--git root "config" "user.email" "u@u.invalid"))

(defun review-test--head (root &optional revision)
  (string-trim (worktree-test--git root "rev-parse" (or revision "HEAD"))))

(defun review-test--shown-first (session-id)
  (car (split-string (review-test--text session-id) "\n")))

; UC-93: Merge a Worktree's changes into the project, Main success scenario and Success guarantee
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
           ; UC-93: Merge a Worktree's changes into the project, Main success scenario step 3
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
           ; UC-93: Merge a Worktree's changes into the project, Main success scenario
           (assert-equal (list '("Merged into main.") first "three\n" status "No changes.\n")
                         (list told
                               (review-test--head root "HEAD^")
                               (worktree-test--read (concat root "a.txt"))
                               (worktree-test--git root "status" "--porcelain")
                               (review-test--text id))
                         "and is merged too")))))))

(defconst review-test--uncommitted
  "Not merged; you have uncommitted or unsaved changes in: ")

; UC-93: Merge a Worktree's changes into the project, Minimal guarantee and Extensions 3a, 3b, and 3c
; UI-120: The reply to a merge, cases 1 to 6
; BR-17: User source state changes only by a change the user approved, Rule
(deftest emacs-as-harness-merge-refused-changes-nothing ()
  (let ((given nil)
        (wanted nil))
    (pcase-dolist
        (`(,name ,reply ,setup)
         (list
          (list 'changed (concat review-test--uncommitted "a.txt.")
                (lambda (root) (worktree-test--write root "a.txt" "mine\n")))
          (list 'staged (concat review-test--uncommitted "a.txt.")
                (lambda (root)
                  (worktree-test--write root "a.txt" "mine\n")
                  (worktree-test--git root "add" "a.txt")))
          (list 'deleted (concat review-test--uncommitted "a.txt.")
                (lambda (root) (delete-file (concat root "a.txt"))))
          (list 'untracked (concat review-test--uncommitted "new.txt.")
                (lambda (root) (worktree-test--write root "new.txt" "mine\n")))
          (list 'ignored (concat review-test--uncommitted "new.txt.")
                (lambda (root)
                  (worktree-test--write root ".gitignore" "new.txt\n")
                  (worktree-test--write root "new.txt" "mine\n")))
          (list 'folder (concat review-test--uncommitted "new.txt.")
                (lambda (root) (worktree-test--write root "new.txt/mine" "mine\n")))
          (list 'assumed (concat review-test--uncommitted "a.txt.")
                (lambda (root)
                  (worktree-test--git root "update-index" "--assume-unchanged" "a.txt")
                  (worktree-test--write root "a.txt" "mine\n")))
          (list 'unsaved (concat review-test--uncommitted "a.txt.")
                (lambda (root)
                  (with-current-buffer (find-file-noselect (concat root "a.txt"))
                    (insert "mine "))))
          (list 'unsaved-new (concat review-test--uncommitted "new.txt.")
                (lambda (root)
                  (with-current-buffer (find-file-noselect (concat root "new.txt"))
                    (insert "mine "))))
          (list 'conflict "Not merged; these files conflict: a.txt."
                (lambda (root) (worktree-test--commit root "a.txt" "mine\n")))
          (list 'no-name "Not merged: fatal: no email was given and auto-detection is disabled."
                (lambda (root)
                  (worktree-test--git root "config" "--unset" "user.name")
                  (worktree-test--git root "config" "--unset" "user.email")
                  (worktree-test--git root "config" "user.useConfigOnly" "true")))
          (list 'no-branch "Not merged; no branch is checked out in the Project."
                (lambda (root) (worktree-test--git root "checkout" "-q" "--detach")))
          (list 'no-commit "Not merged; the Project has no commit yet." nil)
          (list 'revert "Not merged; finish or abort the revert in the Project first."
                (lambda (root)
                  (worktree-test--commit root "other.txt" "1\n")
                  (worktree-test--commit root "other.txt" "2\n")
                  (let ((default-directory root))
                    (call-process "git" nil nil nil "revert" "--no-edit" "HEAD^"))))
          (list 'am "Not merged; finish or abort the am in the Project first."
                (lambda (root)
                  (worktree-test--write
                   root "../patch"
                   (concat "From: a <a@a.invalid>\nSubject: s\n\n---\n"
                           "diff --git a/absent b/absent\n--- a/absent\n+++ b/absent\n"
                           "@@ -1 +1 @@\n-x\n+y\n"))
                  (let ((default-directory root))
                    (call-process "git" nil nil nil "am" "../patch"))))
          (list 'rebase "Not merged; finish or abort the rebase in the Project first."
                (lambda (root)
                  (worktree-test--commit root "other.txt" "1\n")
                  (let ((default-directory root))
                    (call-process "git" nil nil nil "rebase" "--exec" "false" "HEAD~1"))))
          (list 'locked "Not merged: error: Unable to create '%s.git/index.lock': File exists."
                (lambda (root) (worktree-test--write root ".git/index.lock" "")))))
      (review-test--call
       (lambda (_ root)
         (review-test--name-the-user root)
         (when setup
           (worktree-test--commit root "a.txt" "one\n"))
         (let* ((process-environment
                 (append '("GIT_AUTHOR_NAME" "GIT_AUTHOR_EMAIL" "GIT_COMMITTER_NAME"
                           "GIT_COMMITTER_EMAIL" "EMAIL")
                         process-environment))
                (id (review-test--start))
                (tree (worktree-test--tree id)))
           (worktree-test--write tree "a.txt" "two\n")
           (worktree-test--write tree "new.txt" "new\n")
           (when setup
             (funcall setup root))
           (let* ((text (review-test--review id))
                  (before (review-test--user-state root))
                  (told (review-test--press-merge id)))
             (push (list name told (equal before (review-test--user-state root))
                         (equal text (review-test--text id)))
                   given)
             (push (list name (list (format reply root)) t t) wanted))))))
    ; UI-120: The reply to a merge, cases 1 to 6
    (assert-equal (reverse wanted) (reverse given)
                  "each is told why, and the Project, its Buffers, and the review are as before")))

; UC-93: Merge a Worktree's changes into the project, Extension 3a
; UI-182: The review of a Worktree's changes, "or last merged"
(deftest emacs-as-harness-merge-keeps-all-after-a-conflict ()
  (review-test--call
   (lambda (_ root)
     (review-test--name-the-user root)
     (worktree-test--commit root "a.txt" "one\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id)))
       (worktree-test--write tree "a.txt" "two\n")
       (worktree-test--commit root "a.txt" "mine\n")
       (review-test--review id)
       (review-test--press-merge id)
       (worktree-test--write tree "b.txt" "b\n")
       (let ((text (review-test--review id)))
         ; UI-182: The review of a Worktree's changes, "or last merged"
         (assert-equal '(t t t)
                       (list (string-prefix-p "2 files changed" text)
                             (and (string-search "-one\n+two\n" text) t)
                             (and (string-search "+b\n" text) t))
                       "all of it is still there"))))))

; UC-93: Merge a Worktree's changes into the project, Extension 2b and Stakeholders and interests, i1
(deftest emacs-as-harness-merge-shows-again-what-is-not-as-shown ()
  (review-test--call
   (lambda (_ root)
     (review-test--name-the-user root)
     (worktree-test--commit root "a.txt" "one\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id))
            (again (lambda (change)
                     (review-test--review id)
                     (select-window (get-buffer-window (format "*review of %s*" id)))
                     (funcall change)
                     (let* ((before (review-test--user-state root))
                            (told (review-test--press-merge id)))
                       (list told (equal before (review-test--user-state root)))))))
       (worktree-test--write tree "a.txt" "two\n")
       ; UC-93: Merge a Worktree's changes into the project, Extension 2b
       (assert-equal '((nil t) t)
                     (list (funcall again (lambda ()
                                            (worktree-test--write tree "a.txt" "three\n")))
                           (and (string-search "+three\n" (review-test--text id)) t))
                     "a file changed since is shown again, and nothing merged")
       ; UC-93: Merge a Worktree's changes into the project, Extension 2b
       (assert-equal '((nil t) "1 file changed for other — C-c C-c merge, C-c C-k comment")
                     (list (funcall again (lambda ()
                                            (worktree-test--git root "checkout" "-q" "-b" "other")))
                           (review-test--shown-first id))
                     "another branch checked out since is shown again, and nothing merged")
       (worktree-test--git root "checkout" "-q" "main")
       (let ((text (review-test--review id)))
         ; UC-93: Merge a Worktree's changes into the project, Stakeholders and interests, i1
         (assert-equal (list '(nil t) text)
                       (list (funcall again (lambda () (views-test--press "R")))
                             (review-test--text id))
                       "a text of the review that was changed is shown again, and nothing merged"))
       (let ((commit nil))
         (review-test--review id)
         (worktree-test--commit root "b.txt" "b\n")
         (setq commit (review-test--head root))
         ; UC-93: Merge a Worktree's changes into the project, Main success scenario step 3
         (assert-equal (list '("Merged into main.") commit "three\n")
                       (list (review-test--press-merge id)
                             (review-test--head root "HEAD^")
                             (worktree-test--read (concat root "a.txt")))
                       "a branch that has only moved on is merged into"))
       ; UI-182: The review of a Worktree's changes, its words
       (assert-equal '((nil t) "No changes.\n")
                     (list (funcall again #'ignore) (review-test--text id))
                     "with no changes nothing is done")
       (worktree-test--git tree "reset" "-q" "--hard" "main")
       ; UI-182: The review of a Worktree's changes, case 5
       (assert-equal '((nil t) "No commit of the harness is left on this branch.\n")
                     (list (funcall again #'ignore) (review-test--text id))
                     "and with no commit of the harness left")))))

; ADR-10: Let the harness, not a model's command, write to Git, Decision
; UC-93: Merge a Worktree's changes into the project, Main success scenario step 3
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

(defun review-test--wait (condition)
  "Wait until CONDITION returns non-nil, for half a minute at most."
  (let ((deadline (+ (float-time) 30))
        (given nil))
    (while (and (not (setq given (funcall condition)))
                (< (float-time) deadline))
      (accept-process-output nil 0.05))
    given))

; UC-93: Merge a Worktree's changes into the project, Minimal guarantee and Success guarantee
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
               ; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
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
           ; UC-93: Merge a Worktree's changes into the project, Success guarantee
           (assert-equal (list t '("Merged into main.") merged "No changes.\n")
                         (list (string-prefix-p "3 files changed" text)
                               (review-test--press-merge id)
                               (review-test--head root "main")
                               (review-test--text id))
                         "the next Emacs makes no second commit")))))))

; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
; UI-182: The review of a Worktree's changes, "or last merged"
(deftest emacs-as-harness-merge-takes-nothing-from-outside-a-sparse-checkout ()
  (review-test--call
   (lambda (_ root)
     (review-test--name-the-user root)
     (worktree-test--commit root "in/a.txt" "one\n" "out/b.txt" "b\n")
     (worktree-test--git root "sparse-checkout" "set" "in")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id)))
       (worktree-test--write tree "in/a.txt" "two\n")
       (worktree-test--write tree "in/new.txt" "new\n")
       (review-test--review id)
       (review-test--press-merge id)
       (worktree-test--write tree "in/a.txt" "three\n")
       (worktree-test--write tree ".gitignore" "new.txt\n")
       (let* ((text (review-test--review id))
              (told (review-test--press-merge id)))
         ; UI-182: The review of a Worktree's changes, "or last merged"
         (assert-equal (list "2 files changed for main — C-c C-c merge, C-c C-k comment" nil nil)
                       (list (car (split-string text "\n"))
                             (and (string-search "out/b.txt" text) t)
                             (and (string-search "a/in/new.txt" text) t))
                       "the next review has nothing of the files outside, nor takes a merged one")
         ; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
         (assert-equal (list '("Merged into main.") ".gitignore\nin/a.txt\n"
                             ".gitignore\nin/a.txt\nin/new.txt\nout/b.txt\n")
                       (list told
                             (worktree-test--git root "diff" "--name-only" "HEAD^" "HEAD")
                             (worktree-test--git root "ls-tree" "-r" "--name-only" "HEAD"))
                       "and the branch keeps them"))))))

; BR-17: User source state changes only by a change the user approved, Rule
; UC-93: Merge a Worktree's changes into the project, Extension 3a and Stakeholders and interests, i1
(deftest emacs-as-harness-merge-follows-no-file-the-user-renamed ()
  (review-test--call
   (lambda (_ root)
     (review-test--name-the-user root)
     (let ((body (mapconcat (lambda (i) (format "line %d\n" i)) (number-sequence 1 20) "")))
       (worktree-test--commit root "gen/config.el" body)
       (let* ((id (review-test--start))
              (tree (worktree-test--tree id)))
         (worktree-test--write tree "gen/config.el" (concat "(model)\n" body))
         (delete-file (concat root "gen/config.el"))
         (worktree-test--write root "prod/settings.el" (concat body "u1\nu2\nu3\n"))
         (worktree-test--commit root "z" "z\n")
         (review-test--review id)
         (let* ((before (review-test--user-state root))
                (told (review-test--press-merge id)))
           ; UI-120: The reply to a merge, case 1
           (assert-equal (list '("Not merged; these files conflict: gen/config.el.") t)
                         (list told (equal before (review-test--user-state root)))
                         "the file the user has like it is not the one reviewed")))))))

; UC-93: Merge a Worktree's changes into the project, Main success scenario step 3
(deftest emacs-as-harness-merge-takes-a-first-line-longer-than-an-argument ()
  (review-test--call
   (lambda (_ root)
     (review-test--name-the-user root)
     (worktree-test--commit root "a.txt" "one\n")
     (let* ((line (concat "Ändere " (make-string 140000 ?x)))
            (id (car (worktree-test--start (lambda () line)))))
       (worktree-test--write (worktree-test--tree id) "a.txt" "two\n")
       (review-test--review id)
       (let ((told (review-test--press-merge id)))
         ; UC-93: Merge a Worktree's changes into the project, Main success scenario step 3
         (assert-equal (list '("Merged into main.") t)
                       (list told
                             (equal (concat line "\n\n")
                                    (let ((coding-system-for-read 'utf-8-unix))
                                      (worktree-test--git root "log" "-1" "--format=%B"))))
                       "the whole line is the message"))))))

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

; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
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
    ; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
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
    ; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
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
    ; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
    (assert-equal before after "a file Git took away is put back")))

; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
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
    ; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
    (assert-equal before after "and what Git had written is put back")))

; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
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
      ; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
      (assert-equal before after
                    (format "%s .gitattributes: what Git had written is put back" name)))))

; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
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

; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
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

; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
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

; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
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

; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
(deftest emacs-as-harness-merge-is-finished-before-a-quit ()
  (review-test--call
   (lambda (_ root)
     (review-test--name-the-user root)
     (worktree-test--commit root "a.txt" "one\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id))
            (put (symbol-function 'emacs-as-harness-review--fast-forward))
            (quit nil))
       (worktree-test--write tree "a.txt" "two\n")
       (review-test--review id)
       (cl-letf (((symbol-function 'emacs-as-harness-review--fast-forward)
                  (lambda (&rest arguments)
                    (setq quit-flag t)
                    (apply put arguments))))
         (condition-case nil
             (review-test--press-merge id)
           (quit (setq quit t))))
       ; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
       (assert-equal (list t "two\n" "No changes.\n")
                     (list quit
                           (worktree-test--read (concat root "a.txt"))
                           (review-test--review id))
                     "the quit comes once the merge is whole, the Worktree told of it")))))

; UC-93: Merge a Worktree's changes into the project, Extension 2b and Stakeholders and interests, i1
(deftest emacs-as-harness-merge-shows-again-where-it-is-against-another-commit ()
  (review-test--call
   (lambda (_ root)
     (review-test--name-the-user root)
     (worktree-test--commit root "a.txt" "one\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id)))
       (worktree-test--write tree "a.txt" "two\n")
       (review-test--review id)
       (let ((process-environment
              (append '("GIT_COMMITTER_NAME=emacs-as-harness"
                        "GIT_COMMITTER_EMAIL=emacs-as-harness")
                      process-environment)))
         (worktree-test--commit tree))
       (let* ((before (review-test--user-state root))
              (told (review-test--press-merge id)))
         ; UC-93: Merge a Worktree's changes into the project, Extension 2b
         (assert-equal (list nil t "No changes.\n")
                       (list told
                             (equal before (review-test--user-state root))
                             (review-test--text id))
                       "it is shown again, and nothing merged"))))))

; BR-17: User source state changes only by a change the user approved, Rule
; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
(deftest emacs-as-harness-merge-leaves-a-submodule-s-files ()
  (review-test--call
   (lambda (directory root)
     (review-test--name-the-user root)
     (let ((source (concat directory "source/"))
           (sub (concat root "sm/")))
       (make-directory source)
       (worktree-test--git source "init" "-q")
       (worktree-test--commit source "q" "1\n")
       (worktree-test--commit root "a.txt" "one\n")
       (worktree-test--git root "-c" "protocol.file.allow=always"
                           "submodule" "-q" "add" source "sm")
       (worktree-test--git root "commit" "-q" "-m" "s")
       (worktree-test--commit sub "q" "2\n")
       (let ((second (review-test--head sub)))
         (worktree-test--git sub "checkout" "-q" "HEAD^")
         (worktree-test--git root "config" "submodule.recurse" "true")
         (let ((id (review-test--start)))
           (worktree-test--git (worktree-test--tree id) "update-index"
                               "--cacheinfo" (concat "160000," second ",sm"))
           (review-test--review id)
           (let ((before (list (review-test--head sub) (worktree-test--read (concat sub "q"))))
                 (told (review-test--press-merge id)))
             ; BR-17: User source state changes only by a change the user approved, Rule
             (assert-equal (list '("Merged into main.") before (concat "160000 commit " second "\tsm\n"))
                           (list told
                                 (list (review-test--head sub)
                                       (worktree-test--read (concat sub "q")))
                                 (worktree-test--git root "ls-tree" "HEAD" "sm"))
                           "the branch has the other commit, the submodule's files as they were"))))))))

; UC-93: Merge a Worktree's changes into the project, Extension 3c and Minimal guarantee
; UI-120: The reply to a merge, case 7 and its example
(deftest emacs-as-harness-merge-takes-nothing-from-another-branch ()
  (dolist (case '((("checkout" "-q" "-b" "try-again") "try-again")
                  (("checkout" "-q" "--detach") "no branch")
                  (("checkout" "-q" "-b" "fresh" "main") "fresh")
                  (("checkout" "-q" "--orphan" "unborn") "unborn")))
    (review-test--call
     (lambda (_ root)
       (review-test--name-the-user root)
       (worktree-test--commit root "a.txt" "one\n")
       (let* ((id (review-test--start))
              (tree (worktree-test--tree id)))
         (worktree-test--write tree "a.txt" "two\n")
         (review-test--review id)
         (apply #'worktree-test--git tree (car case))
         ; the Project has the change already, so that there is nothing to write
         (dolist (same '(nil t))
           (when (or (not same) (equal (cadr case) "try-again"))
             (when same
               (worktree-test--commit root "a.txt" "two\n")
               (review-test--review id))
             (let* ((before (list (review-test--user-state root)
                                  (worktree-test--git tree "status" "--porcelain" "--branch")))
                    (told (review-test--press-merge id)))
               ; UI-120: The reply to a merge, case 7 and its example
               (assert-equal
                (list (format "Not merged; the Worktree is on %s, not on its own branch."
                              (cadr case)))
                told
                "the user is told the branch the Worktree is on")
               ; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
               (assert-equal before
                             (list (review-test--user-state root)
                                   (worktree-test--git tree "status" "--porcelain" "--branch"))
                             "and nothing is merged, or committed to the branch")))))))))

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
  (let ((given nil)
        (ignores '(nil "\\#*#\n" "*\n!\\#*#\n!a.txt\n!.gitignore\n")))
    (dolist (ignore ignores)
      (review-test--call
       (lambda (_ root)
         (apply #'worktree-test--commit root "a.txt" "one\n"
                (and ignore (list ".gitignore" ignore)))
         (let ((id (review-test--start)))
           (worktree-test--write (worktree-test--tree id) "#a.txt#" "x\n")
           (push (split-string (review-test--review id) "\n" t) given)))))
    ; UI-182: The review of a Worktree's changes, case 18
    (assert-equal
     (mapcar (lambda (_) '("No changes." "Left out, being auto-save files of Emacs: #a.txt#"))
             ignores)
     (nreverse given)
     "on its own line alone")))

; UI-182: The review of a Worktree's changes, cases 3, 8, and 9 and their examples
; UL-18: Snapshot, definition
(deftest emacs-as-harness-review-names-the-large-files-it-leaves-out ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root ".gitignore" "*.local\n")
     (let* ((emacs-as-harness--large-file 100)
            (large (make-string 200 ?x))
            (id (review-test--start))
            (tree (worktree-test--tree id)))
       (worktree-test--write tree "demo.mp4" large)
       ; UI-182: The review of a Worktree's changes, case 8 and its example
       (assert-equal "No changes.\nLeft out, being over 50 MB: demo.mp4\n"
                     (review-test--review id)
                     "the file is named where nothing else was changed")
       (dolist (name '("b\nz" "c" "d" "e" "f"))
         (worktree-test--write tree (concat name ".mp4") large))
       (worktree-test--write tree "x.local" large)
       (worktree-test--write tree "small.txt" "s\n")
       ; UI-182: The review of a Worktree's changes, cases 3 and 9
       (assert-equal
        (concat "1 file changed for main — C-c C-c merge, C-c C-k comment\n"
                "Left out, since Git ignores them: x.local\n"
                "Left out, being over 50 MB: b\\N{U+000A}z.mp4, c.mp4, d.mp4, demo.mp4, e.mp4"
                " and 1 more\n\ndiff --git a/small.txt b/small.txt\n")
        (car (split-string (review-test--review id) "new file mode"))
        "five of them are named, after the ignored ones, which are not named as large")))))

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
  (review-test--call
   (lambda (_ root)
     (worktree-test--git root "config" "filter.up.clean" "sed s/a/A/")
     (worktree-test--commit root ".gitattributes" "*.png filter=up\n*.out filter=out\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id))
            (ask (symbol-function 'emacs-as-harness-review--filter-p))
            (asked nil))
       (dolist (name '("a.png" "b.out" "c.png" "d.out" "e.png"))
         (worktree-test--write tree name "a\n"))
       (cl-letf (((symbol-function 'emacs-as-harness-review--filter-p)
                  (lambda (worktree name)
                    (push name asked)
                    (funcall ask worktree name))))
         (let ((text (review-test--review id)))
           ; UI-182: The review of a Worktree's changes, case 6
           (assert-equal "Not shown as they are, since Git filters them: a.png, c.png, e.png"
                         (nth 1 (split-string text "\n"))
                         "each file of a configured filter is named, in order")
           ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
           (assert-equal '("out" "up") (sort asked :key #'identity)
                         "each filter is asked about once")))))))

; UI-182: The review of a Worktree's changes, case 3
(deftest emacs-as-harness-review-names-only-the-ignored-files-written-since-the-copying ()
  (review-test--call
   (lambda (directory root)
     (worktree-test--commit root ".gitignore" "*.env\n" ".worktreeinclude" ".env\nkept.env\n")
     (worktree-test--write root ".env" "a\n")
     (worktree-test--write root "kept.env" "a\n")
     ; Git snapshots of a working tree, A copy keeps the time of its original, not of its writing
     (set-file-times (concat root "kept.env") (encode-time '(0 0 0 1 1 2099 nil nil t)))
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id))
            (copied (file-attribute-status-change-time
                     (file-attributes (concat tree "kept.env")))))
       ; Git snapshots of a working tree, A copy keeps the time of its original, not of its writing
       (worktree-test--wait
        (lambda ()
          (worktree-test--write directory "clock" "")
          (time-less-p (time-add copied 0.02)
                       (file-attribute-status-change-time
                        (file-attributes (concat directory "clock"))))))
       (worktree-test--write tree ".env" "b\n")
       (worktree-test--write tree "new.env" "b\n")
       ; UI-182: The review of a Worktree's changes, case 3
       (assert-equal "No changes.\nLeft out, since Git ignores them: .env, new.env\n"
                     (review-test--review id)
                     "the copied file the model changed and the one it wrote are named")))))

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

(defun review-test--commit (tree message file text)
  "Commit in TREE, as the user, FILE holding TEXT, with MESSAGE."
  (worktree-test--write tree file text)
  (worktree-test--git tree "add" file)
  (worktree-test--git tree "commit" "-q" "-m" message))

(defun review-test--stop (tree &rest arguments)
  "Run git with ARGUMENTS in TREE, where it may stop part way."
  (let ((default-directory tree))
    (apply #'call-process "git" nil nil nil arguments)))

(defun review-test--conflicting (tree)
  "Commit b.txt in TREE and on a second branch, and edit a.txt."
  (let ((process-environment
         (cons "GIT_COMMITTER_DATE=2020-01-01T00:00:00Z" process-environment)))
    (worktree-test--git tree "checkout" "-q" "-b" "other")
    (review-test--commit tree "O" "b.txt" "o\n")
    (worktree-test--git tree "checkout" "-q" "-")
    (review-test--commit tree "T" "b.txt" "t\n"))
  (worktree-test--write tree "a.txt" "aside\n"))

(defun review-test--header (session-id)
  "The lines of the review of SESSION-ID above its diff."
  (split-string (car (split-string (review-test--text session-id) "\n\n")) "\n" t))

(defun review-test--refs (root)
  "The branches and Snapshots of ROOT."
  (split-string (worktree-test--git root "for-each-ref" "--format=%(refname)"
                                    "refs/heads" "refs/emacs-as-harness")
                "\n" t))

(defun review-test--change (&optional edit)
  "Start a change that is answered, calling EDIT, where given, with its Worktree."
  (worktree-test--begin 'emacs-as-harness-start-change
                        (and edit (lambda (id) (funcall edit (worktree-test--tree id))))
                        "one"))

; UI-133: The question before unmerged work is removed, its words and cases 1 to 4
; UI-133: The question before unmerged work is removed, cases 5 to 9
; UI-182: The review of a Worktree's changes, cases 14 and 16 and their examples
; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule and Examples 5 to 8
; BR-81: No Worktree with unmerged work is removed without the user's agreement, Examples 1 to 4
; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Examples 3 and 4
; BR-69: A Worktree's branch goes with it once merged, Rule and Example 2
; UC-94: Remove a Worktree, Main success scenario and Success guarantee
; UI-182: The review of a Worktree's changes, case 21
(deftest emacs-as-harness-remove-asks-before-work-is-lost ()
  (let* ((two "This loses unmerged changes in 2 files. Remove it? ")
         (one "This loses unmerged changes in 1 file. Remove it? ")
         (left "This loses the files left out. Remove it? ")
         (commits "This loses commits on no other branch. Remove it? ")
         (both "This loses commits on no other branch, and the files left out. Remove it? ")
         (work "Also lost: commits on no other branch: Work")
         (drop (lambda (tree)
                 (review-test--commit tree "Work" "w.txt" "w\n")
                 (worktree-test--git tree "reset" "-q" "--hard" "HEAD~1")))
         (cases
          (list
           (list "nothing" nil #'ignore)
           (list "a change merged" nil
                 (lambda (id tree)
                   (worktree-test--write tree "a.txt" "two\n")
                   (review-test--review id)
                   (review-test--press-merge id)))
           (list "two files changed" (list two)
                 (lambda (_ tree)
                   (worktree-test--write tree "a.txt" "two\n")
                   (worktree-test--write tree "new.txt" "n\n")))
           (list "one, and an ignored one"
                 '("This loses unmerged changes in 1 file, and the files left out. Remove it? ")
                 (lambda (_ tree)
                   (worktree-test--write tree "a.txt" "two\n")
                   (worktree-test--write tree "paths.local" "p\n")))
           (list "an ignored one only" '("This loses the files left out. Remove it? ")
                 (lambda (_ tree)
                   (worktree-test--write tree "paths.local" "p\n")))
           (list "a copied ignored file as it was" nil
                 (lambda (_ tree)
                   (assert-equal t (file-exists-p (concat tree ".env")) "the copy is there")))
           (list "reset to the user's commit" '("It cannot be told what this loses. Remove it? ")
                 (lambda (_ tree)
                   (worktree-test--git tree "reset" "-q" "--hard" "HEAD~1")))
           (list "a commit on its own branch, another checked out" (list one)
                 (lambda (_ tree)
                   (worktree-test--write tree "a.txt" "two\n")
                   (worktree-test--write tree "b.txt" "b\n")
                   (worktree-test--git tree "add" "-A")
                   (worktree-test--git tree "commit" "-q" "-m" "own")
                   (worktree-test--git tree "checkout" "-q" "-b" "mine" "HEAD~1")
                   (worktree-test--write tree "a.txt" "three\n"))
                 "Also lost: commits on no other branch: own")
           (list "a filter that fails" '("It cannot be told what this loses. Remove it? ")
                 (lambda (id tree)
                   (worktree-test--write tree "a.txt" "two\n")
                   (review-test--review id)
                   (worktree-test--git tree "config" "filter.fails.clean" "false")
                   (worktree-test--git tree "config" "filter.fails.required" "true")
                   (worktree-test--write tree ".gitattributes" "*.txt filter=fails\n"))
                 'no-review)
           (list "marked assume-unchanged, then edited" (list one)
                 (lambda (_ tree)
                   (worktree-test--git tree "update-index" "--assume-unchanged" "a.txt")
                   (worktree-test--write tree "a.txt" "two\n")))
           (list "marked skip-worktree, then edited" (list one)
                 (lambda (_ tree)
                   (worktree-test--git tree "config" "sparse.expectFilesOutsideOfPatterns" "true")
                   (worktree-test--git tree "update-index" "--skip-worktree" "a.txt")
                   (worktree-test--write tree "a.txt" "two\n")))
           (list "only a file over the limit" (list left)
                 (lambda (_ tree)
                   (setq emacs-as-harness--large-file 100)
                   (worktree-test--write tree "big.bin" (make-string 101 ?x))))
           (list "only a repository made there" (list left)
                 (lambda (_ tree)
                   (worktree-test--git tree "init" "-q" "made")
                   (worktree-test--write tree "made/m.txt" "m\n")))
           (list "marked assume-unchanged, then deleted" (list one)
                 (lambda (_ tree)
                   (worktree-test--git tree "update-index" "--assume-unchanged" "a.txt")
                   (delete-file (concat tree "a.txt"))))
           (list "committed on a detached HEAD, then back" (list commits)
                 (lambda (_ tree)
                   (worktree-test--git tree "checkout" "-q" "--detach")
                   (review-test--commit tree "Work" "w.txt" "w\n")
                   (worktree-test--git tree "checkout" "-q" "-"))
                 work)
           (list "committed, then reset" (list commits)
                 (lambda (_ tree) (funcall drop tree))
                 work)
           (list "committed and reset, with an ignored file" (list both)
                 (lambda (_ tree)
                   (funcall drop tree)
                   (worktree-test--write tree "paths.local" "p\n"))
                 work)
           (list "committed and reset, with a changed file" (list one)
                 (lambda (_ tree)
                   (funcall drop tree)
                   (worktree-test--write tree "a.txt" "two\n"))
                 work)
           (list "committed and reset, on a tag" nil
                 (lambda (_ tree)
                   (review-test--commit tree "Work" "w.txt" "w\n")
                   (worktree-test--git tree "tag" "keep")
                   (worktree-test--git tree "reset" "-q" "--hard" "HEAD~1")))
           (list "committed and reset, held by a stash that is not the newest" nil
                 (lambda (_ tree)
                   (review-test--commit tree "Work" "w.txt" "w\n")
                   (worktree-test--write tree "a.txt" "older\n")
                   (worktree-test--git tree "stash" "-q")
                   (worktree-test--git tree "reset" "-q" "--hard" "HEAD~1")
                   (worktree-test--write tree "a.txt" "newer\n")
                   (worktree-test--git tree "stash" "-q")))
           (list "committed, then removed by a second commit" (list commits)
                 (lambda (_ tree)
                   (review-test--commit tree "Add it" "w.txt" "w\n")
                   (worktree-test--git tree "rm" "-q" "w.txt")
                   (worktree-test--git tree "commit" "-q" "-m" "Remove it"))
                 "Also lost: commits on no other branch: Add it")
           (list "two commits of one file, then merged" nil
                 (lambda (id tree)
                   (review-test--commit tree "Two" "a.txt" "two\n")
                   (review-test--commit tree "Three" "a.txt" "three\n")
                   (review-test--review id)
                   (review-test--press-merge id)))
           (list "staged, then put back" (list one)
                 (lambda (_ tree)
                   (worktree-test--write tree "a.txt" "two\n")
                   (worktree-test--git tree "add" "a.txt")
                   (worktree-test--write tree "a.txt" "one\n"))
                 "Also lost: staged files: a.txt")
           (list "staged as a new file, then deleted" (list one)
                 (lambda (_ tree)
                   (worktree-test--write tree "new.txt" "n\n")
                   (worktree-test--git tree "add" "new.txt")
                   (delete-file (concat tree "new.txt")))
                 "Also lost: staged files: new.txt")
           (list "put aside by a rebase that stopped" (list commits)
                 (lambda (_ tree)
                   (worktree-test--git tree "commit" "-q" "--allow-empty" "-m" "E")
                   (worktree-test--write tree "a.txt" "aside\n")
                   (let ((process-environment
                          (cons "GIT_SEQUENCE_EDITOR=sed -i 1ibreak" process-environment)))
                     (review-test--stop tree "rebase" "-q" "-i" "--autostash" "HEAD~1")))
                 "Also lost: commits on no other branch: On harness/ID: autostash")
           (list "put aside by a rebase that applies, at a conflict" (list one)
                 (lambda (_ tree)
                   (review-test--conflicting tree)
                   (review-test--stop tree "rebase" "-q" "--apply" "--autostash" "other"))
                 "Also lost: commits on no other branch: On harness/ID: autostash, T")
           (list "put aside by a merge, at a conflict" (list one)
                 (lambda (_ tree)
                   (review-test--conflicting tree)
                   (review-test--stop tree "merge" "-q" "--autostash" "other"))
                 "Also lost: commits on no other branch: On harness/ID: autostash, T")
           (list "the harness's commit amended, then taken back" (list commits)
                 (lambda (id tree)
                   (worktree-test--write tree "a.txt" "two\n")
                   (review-test--review id)
                   (review-test--press-merge id)
                   (worktree-test--write tree "m.txt" "m\n")
                   (worktree-test--git tree "add" "m.txt")
                   (worktree-test--git tree "commit" "-q" "--amend" "--no-edit")
                   (worktree-test--git tree "reset" "-q" "--hard" "HEAD@{1}"))
                 "Also lost: commits on no other branch: The files as they were")
           (list "the harness's own commit dropped" nil
                 (lambda (id tree)
                   (dolist (text '("two\n" "three\n"))
                     (worktree-test--write tree "a.txt" text)
                     (review-test--review id)
                     (review-test--press-merge id))
                   (worktree-test--git tree "reset" "-q" "--hard" "HEAD~1")))
           (list "staged, then merged" (list one)
                 (lambda (id tree)
                   (worktree-test--write tree "a.txt" "two\n")
                   (worktree-test--git tree "add" "a.txt")
                   (worktree-test--write tree "a.txt" "one\n")
                   (worktree-test--write tree "n.txt" "n\n")
                   (review-test--review id)
                   (review-test--press-merge id))
                 "Also lost: staged files: a.txt")
           (list "staged, then merged twice" (list one)
                 (lambda (id tree)
                   (worktree-test--write tree "a.txt" "two\n")
                   (worktree-test--git tree "add" "a.txt")
                   (dolist (text '("one\n" "three\n"))
                     (worktree-test--write tree "a.txt" text)
                     (worktree-test--write tree "n.txt" text)
                     (review-test--review id)
                     (review-test--press-merge id)))
                 "Also lost: staged files: a.txt")
           (list "staged as a file, a folder there, then merged" (list one)
                 (lambda (id tree)
                   (worktree-test--write tree "d" "staged\n")
                   (worktree-test--git tree "add" "d")
                   (delete-file (concat tree "d"))
                   (worktree-test--write tree "d/e.txt" "e\n")
                   (review-test--review id)
                   (review-test--press-merge id))
                 "Also lost: staged files: d")
           (list "marked to be added" (list one)
                 (lambda (_ tree)
                   (worktree-test--write tree "k.txt" "k\n")
                   (worktree-test--git tree "add" "-N" "k.txt")))
           (list "a merge of the user's, dropped" (list commits)
                 (lambda (_ tree)
                   (worktree-test--git tree "checkout" "-q" "-b" "side")
                   (review-test--commit tree "O" "o.txt" "o\n")
                   (worktree-test--git tree "checkout" "-q" "-")
                   (worktree-test--git tree "merge" "-q" "--no-ff" "--no-commit" "side")
                   (review-test--commit tree "M" "w.txt" "w\n")
                   (worktree-test--git tree "reset" "-q" "--hard" "HEAD~1"))
                 "Also lost: commits on no other branch: M")
           (list "a commit without a parent, its branch deleted" (list commits)
                 (lambda (id tree)
                   (worktree-test--git tree "checkout" "-q" "--orphan" "alone")
                   (review-test--commit tree "Root" "w.txt" "w\n")
                   (worktree-test--git tree "checkout" "-q" "-f" (concat "harness/" id))
                   (worktree-test--git tree "branch" "-q" "-D" "alone"))
                 "Also lost: commits on no other branch: Root")
           (list "committed and reset, on another branch" nil
                 (lambda (_ tree)
                   (review-test--commit tree "Work" "w.txt" "w\n")
                   (worktree-test--git tree "branch" "keep")
                   (worktree-test--git tree "reset" "-q" "--hard" "HEAD~1")))
           (list "committed and reset, on a remote branch" nil
                 (lambda (_ tree)
                   (review-test--commit tree "Work" "w.txt" "w\n")
                   (worktree-test--git tree "update-ref" "refs/remotes/o/keep" "HEAD")
                   (worktree-test--git tree "reset" "-q" "--hard" "HEAD~1")))
           (list "committed and reset, held by a Snapshot" nil
                 (lambda (_ tree)
                   (review-test--commit tree "Work" "w.txt" "w\n")
                   (worktree-test--git tree "update-ref" "refs/emacs-as-harness/keep" "HEAD")
                   (worktree-test--git tree "reset" "-q" "--hard" "HEAD~1")))
           (list "a deletion staged, the file there" nil
                 (lambda (_ tree)
                   (worktree-test--git tree "rm" "-q" "--cached" "a.txt")))
           (list "staged, then changed further" (list one)
                 (lambda (_ tree)
                   (worktree-test--write tree "a.txt" "two\n")
                   (worktree-test--git tree "add" "a.txt")
                   (worktree-test--write tree "a.txt" "three\n"))
                 "Also lost: staged files: a.txt")
           (list "staged, and as it was staged" (list one)
                 (lambda (_ tree)
                   (worktree-test--write tree "a.txt" "two\n")
                   (worktree-test--git tree "add" "a.txt")))
           (list "put back to the base's version by a commit, then changed" (list one)
                 (lambda (_ tree)
                   (review-test--commit tree "Two" "a.txt" "two\n")
                   (review-test--commit tree "Back" "a.txt" "one\n")
                   (worktree-test--write tree "a.txt" "three\n"))
                 "Also lost: commits on no other branch: Two")
           (list "committed, then reset, the file kept" (list one)
                 (lambda (_ tree)
                   (review-test--commit tree "Work" "w.txt" "w\n")
                   (worktree-test--git tree "reset" "-q" "HEAD~1")))
           (list "a deletion committed, the file back" nil
                 (lambda (_ tree)
                   (worktree-test--git tree "rm" "-q" "a.txt")
                   (worktree-test--git tree "commit" "-q" "-m" "Delete")
                   (review-test--commit tree "Restore" "a.txt" "one\n")))
           (list "on its own branch's reflog alone" (list commits)
                 (lambda (id tree)
                   (let ((own (concat "refs/heads/harness/" id)))
                     (worktree-test--git tree "checkout" "-q" "-b" "mine")
                     (worktree-test--write tree "w.txt" "w\n")
                     (worktree-test--git tree "add" "w.txt")
                     (worktree-test--git
                      tree "update-ref" own
                      (string-trim
                       (worktree-test--git
                        tree "commit-tree" "-p" "HEAD" "-m" "Work"
                        (string-trim (worktree-test--git tree "write-tree")))))
                     (worktree-test--git tree "update-ref" own "HEAD")
                     (worktree-test--git tree "rm" "-q" "-f" "w.txt")))
                 "Also lost: commits on no other branch: Work")
           (list "only a lock file" nil
                 (lambda (_ tree)
                   (make-symbolic-link "u@h.invalid:1" (concat tree ".#a.txt"))))
           (list "only a repository made in a folder of the Project" (list left)
                 (lambda (_ tree)
                   (worktree-test--git tree "init" "-q" "p")))
           (list "only an auto-save file" (list left)
                 (lambda (_ tree)
                   (worktree-test--write tree "#a.txt#" "x\n")))))
         (given
          (mapcar
           (pcase-lambda (`(,case ,_ ,change . ,_))
             (let ((given nil)
                   (emacs-as-harness--large-file emacs-as-harness--large-file))
               (review-test--call
                (lambda (_ root)
                  (worktree-test--commit root "a.txt" "one\n" ".gitignore" "*.local\n.env\n"
                                         ".worktreeinclude" ".env\n" "p/a.txt" "p\n")
                  (worktree-test--write root ".env" "E=made-up\n")
                  (review-test--name-the-user root)
                  (worktree-test--git root "branch" "users")
                  (let* ((id (review-test--change))
                         (tree (worktree-test--tree id)))
                    (funcall change id tree)
                    (let ((kept (remove (concat "refs/heads/harness/" id)
                                        (review-test--refs root)))
                          (lines nil))
                      (pcase-let ((`(,told ,asked)
                                   (review-test--remove
                                    id (lambda ()
                                         (when (get-buffer (format "*review of %s*" id))
                                           (push (seq-keep
                                                  (lambda (line)
                                                    (and (string-prefix-p "Also lost" line)
                                                         (string-replace id "ID" line)))
                                                  (review-test--header id))
                                                 lines))
                                         t))))
                        (setq given
                              (list case told asked (nreverse lines)
                                    (file-exists-p (concat emacs-as-harness-worktree-root id))
                                    (equal kept (review-test--refs root))
                                    (seq-filter (lambda (ref)
                                                  (string-suffix-p "/users" ref))
                                                kept)
                                    (get-buffer (format "*review of %s*" id)))))))))
               given))
           cases)))
    ; UI-133: The question before unmerged work is removed, its words and cases 1 to 5
    (assert-equal
     (mapcar (pcase-lambda (`(,case ,questions ,_ . ,more))
               (list case '("Worktree removed.")
                     (mapcar (lambda (question)
                               (list question (not (memq 'no-review more))))
                             questions)
                     (mapcar (lambda (_) (seq-filter #'stringp more)) questions)
                     nil t '("refs/heads/users") nil))
             cases)
     given
     "asked where work would be lost, and the Worktree and its branch alone are gone"))
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\n")
     (review-test--name-the-user root)
     (let* ((id (review-test--change))
            (tree (worktree-test--tree id)))
       (review-test--commit tree "Work" "w.txt" "w\n")
       (worktree-test--git tree "reset" "-q" "--hard" "HEAD~1")
       (worktree-test--write tree "a.txt" "staged\n")
       (worktree-test--git tree "add" "a.txt")
       (worktree-test--write tree "a.txt" "two\n")
       (review-test--remove id (lambda () nil))
       ; UI-182: The review of a Worktree's changes, cases 14 and 16
       (assert-equal '("1 file changed for main — C-c C-c merge, C-c C-k comment"
                       "Also lost: commits on no other branch: Work"
                       "Also lost: staged files: a.txt")
                     (review-test--header id)
                     "the commits, then the staged files, under the first line")
       ; UI-182: The review of a Worktree's changes, "The user merges with C-c C-c"
       (assert-equal '(("Merged into main.") "two\n")
                     (list (review-test--press-merge id)
                           (worktree-test--read (concat root "a.txt")))
                     "the review beside the question can be merged from")
       ; UI-182: The review of a Worktree's changes, cases 14 and 16, "and only there"
       (assert-equal nil (seq-filter (lambda (line) (string-prefix-p "Also lost" line))
                                     (progn (review-test--review id)
                                            (review-test--header id)))
                     "no other review has the lines")))))

; UC-94: Remove a Worktree, Extensions 1a to 1c and 2a, and Minimal guarantee
; UI-131: The reply once a Worktree is removed, or not, cases 1 to 4
(deftest emacs-as-harness-remove-keeps-the-worktree ()
  (let* ((running "Not removed; this Conversation is still running.")
         (lose (lambda (tree) (worktree-test--write tree "new.txt" "n\n")))
         (question '("This loses unmerged changes in 1 file. Remove it? " t))
         (mounted
          (lambda (below)
            (lambda ()
              (setq emacs-as-harness-worktree-root
                    (concat emacs-as-harness-worktree-root "with space/"))
              (let* ((id (review-test--change))
                     (tree (worktree-test--tree id))
                     (mounts (concat emacs-as-harness-worktree-root "mountinfo")))
                (worktree-test--write tree "disk/d.txt" "d\n")
                (set-file-modes (concat tree "disk") #o555)
                (write-region
                 (format "22 1 8:2 / / rw - ext4 /dev/sda rw\n36 22 8:3 /d %s rw shared:1 - ext4 /dev/sdb rw\n"
                         (string-replace
                          " " "\\040" (directory-file-name (concat tree below))))
                 nil mounts nil 'silent)
                (setq emacs-as-harness-review--mountinfo mounts)
                id))))
         (cases
          (list
           (list "no" (lambda () (review-test--change lose))
                 (lambda (_) nil))
           (list "C-g" (lambda () (review-test--change lose))
                 (lambda (_) (signal 'quit nil)))
           (list "running" (lambda () (review-test--start)) nil)
           (list "asking"
                 (lambda ()
                   (let ((id (review-test--change)))
                     (setf (emacs-as-harness--conversation-status
                            (worktree-test--conversation id))
                           'asking)
                     id))
                 nil)
           (list "begun to run while the question was open"
                 (lambda () (review-test--change lose))
                 (lambda (id)
                   (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                              (lambda (&rest _) #'ignore)))
                     (emacs-as-harness-send-message id "More"))
                   t))
           (list "no Worktree"
                 (lambda ()
                   (worktree-test--begin 'emacs-as-harness-start-conversation nil "one"))
                 nil)
           (list "the folder above cannot be written"
                 (lambda ()
                   (let ((id (review-test--change)))
                     (set-file-modes (concat emacs-as-harness-worktree-root id) #o555)
                     id))
                 nil)
           (list "a folder mounted in it" (funcall mounted "disk") nil)
           (list "a folder mounted at it" (funcall mounted "") nil)))
         (given nil)
         (expected nil))
    (pcase-dolist (`(,case ,start ,answer) cases)
      (review-test--call
       (lambda (_ root)
         (worktree-test--commit root "a.txt" "one\n")
         (let* ((emacs-as-harness-review--mountinfo "/proc/self/mountinfo")
                (id (funcall start))
                (tree (worktree-test--tree id))
                (refs (review-test--refs root))
                (there (file-exists-p tree)))
           (unwind-protect
               (pcase-let ((`(,told ,asked)
                            (review-test--remove
                             id (and answer (lambda () (funcall answer id))))))
                 (push (list case told asked
                             (equal refs (review-test--refs root))
                             (and (seq-some (lambda (ref) (string-suffix-p id ref)) refs) t)
                             (file-exists-p tree)
                             (and (file-exists-p (concat tree "disk"))
                                  (file-modes (concat tree "disk"))))
                       given)
                 (push (pcase case
                         ("no" (list case nil (list question) t t there nil))
                         ("C-g" (list case '(quit) (list question) t t there nil))
                         ((or "running" "asking") (list case (list running) nil t t there nil))
                         ("begun to run while the question was open"
                          (list case (list running) (list question) t t there nil))
                         ("no Worktree"
                          (list case '("This Conversation has no Worktree.") nil t nil nil nil))
                         ; UI-131: The reply once a Worktree is removed, or not, case 3
                         ((or "a folder mounted in it" "a folder mounted at it")
                          (list case '("Not removed: something is mounted in it.")
                                nil t t t #o555))
                         (_ (list case
                                  (list (format "Not removed: error: failed to delete '%s': Permission denied."
                                                (directory-file-name tree)))
                                  nil t t t nil)))
                       expected))
             (let ((above (concat emacs-as-harness-worktree-root id)))
               (when (file-exists-p above)
                 (set-file-modes above #o755)))
             (when (file-exists-p (concat tree "disk"))
               (set-file-modes (concat tree "disk") #o755)))))))
    ; UC-94: Remove a Worktree, Extensions 1a to 1c and 2a
    (assert-equal (nreverse expected) (nreverse given)
                  "each is told why, and its branch stays where it had one"))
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

; UC-94: Remove a Worktree, Minimal guarantee
(deftest emacs-as-harness-remove-asks-again-where-a-file-changed ()
  (let* ((one "This loses unmerged changes in 1 file. Remove it? ")
         (two "This loses unmerged changes in 2 files. Remove it? ")
         (left "This loses the files left out. Remove it? ")
         (new (lambda (tree) (worktree-test--write tree "new.txt" "n\n")))
         (staged (lambda (tree text)
                   (worktree-test--write tree "a.txt" text)
                   (worktree-test--git tree "add" "a.txt")
                   (worktree-test--write tree "a.txt" "one\n")))
         (cases
          (list
           (list "a new file" (list one two) new
                 (lambda (tree) (worktree-test--write tree "late.txt" "l\n")))
           (list "other text in a file counted" (list one one) new
                 (lambda (tree) (worktree-test--write tree "new.txt" "other\n")))
           (list "the sixth ignored file written" (list left left)
                 (lambda (tree)
                   (dolist (name '("a" "b" "c" "d" "e" "f"))
                     (worktree-test--write tree (concat name ".local") "p\n")))
                 (lambda (tree) (worktree-test--write tree "f.local" "other\n")))
           (list "a commit made and dropped" (list one one) new
                 (lambda (tree)
                   (review-test--commit tree "Work" "w.txt" "w\n")
                   (worktree-test--git tree "reset" "-q" "--hard" "HEAD~1")))
           (list "a staged version changed" (list one one)
                 (lambda (tree) (funcall staged tree "two\n"))
                 (lambda (tree) (funcall staged tree "three\n")))))
         (given
          (mapcar
           (pcase-lambda (`(,case ,_ ,setup ,change))
             (let ((given nil))
               (review-test--call
                (lambda (_ root)
                  (worktree-test--commit root "a.txt" "one\n" ".gitignore" "*.local\n")
                  (review-test--name-the-user root)
                  (let* ((id (review-test--change setup))
                         (tree (worktree-test--tree id))
                         (first t))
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
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\n")
     (let* ((id (review-test--change))
            (tree (worktree-test--tree id))
            (remove (symbol-function 'emacs-as-harness--remove-worktree))
            (quits-held nil))
       (worktree-test--write tree "mod/cache/c.txt" "c\n")
       (worktree-test--write tree "shut/s.txt" "s\n")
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
              '((("Worktree removed.")
                 (("This loses unmerged changes in 2 files. Remove it? " t)))
                nil)
              (list (review-test--remove id) (file-exists-p tree))
              "folders of mode 555 and 000 go with what they hold")
             ; UC-94: Remove a Worktree, Success guarantee
             (assert-equal t quits-held "a quit does not stop the removal halfway"))
         (dolist (folder '("mod" "mod/cache" "shut"))
           (when (file-exists-p (concat tree folder))
             (set-file-modes (concat tree folder) #o755))))))))

; UC-94: Remove a Worktree, Extension 2a
; UI-131: The reply once a Worktree is removed, or not, case 3
(deftest emacs-as-harness-remove-leaves-a-worktree-the-user-locked ()
  (let ((refused (lambda (words) (list (concat "Not removed: fatal: cannot remove a locked working tree" words))))
        (given nil))
    (dolist (lock '(("--reason" "mine") () ("--reason" "initializing")))
      (review-test--call
       (lambda (_ root)
         (worktree-test--commit root "a.txt" "one\n")
         (let* ((id (review-test--change))
                (tree (worktree-test--tree id))
                (refs (review-test--refs root)))
           (apply #'worktree-test--git root "worktree" "lock" (append lock (list tree)))
           (push (list (car (review-test--remove id))
                       (file-exists-p tree)
                       (equal refs (review-test--refs root)))
                 given)))))
    ; UC-94: Remove a Worktree, Extension 2a
    (assert-equal
     (list (list (funcall refused ", lock reason: mine.") t t)
           ; UI-131: The reply once a Worktree is removed, or not, case 3
           (list (funcall refused ";.") t t)
           (list '("Worktree removed.") nil nil))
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
  (review-test--call
   (lambda (_ root)
     (review-test--name-the-user root)
     (worktree-test--commit root "a.txt" "one\n")
     (let* ((id (car (worktree-test--start (lambda () "Change it"))))
            (tree (worktree-test--tree id))
            (write (symbol-function 'emacs-as-harness--write-tree))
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
                     (emacs-as-harness-review)))
                 (merge ()
                   (select-window (get-buffer-window (format "*review of %s*" id)))
                   (views-test--press "C-c C-c")))
         (worktree-test--write tree "a.txt" "two\n")
         ; UI-182: The review of a Worktree's changes, case 20
         (assert-equal (list notice 'written nil) (told-by #'review)
                       "said while the tree is written, and then taken away")
         (dolist (signal (list (lambda () (error "Broken")) (lambda () (signal 'quit nil))))
           (setq fault signal)
           ; UI-182: The review of a Worktree's changes, case 20
           (assert-equal (list notice 'written nil 'ended) (told-by #'review)
                         "taken away after an error or a quit too"))
         (setq fault nil)
         (review)
         ; UI-120: The reply to a merge, its words
         ; UI-182: The review of a Worktree's changes, case 20
         (assert-equal (list 'written notice 'written nil "Merged into main.")
                       (told-by #'merge)
                       "the reply comes after the review is shown anew")
         (dolist (case (list (list (lambda () (error "Broken")) "three\n")
                             (list (lambda () (signal 'quit nil)) "four\n")))
           (review)
           (worktree-test--write tree "a.txt" (cadr case))
           (review)
           (let ((calls 0))
             (setq fault (lambda ()
                           (when (< 1 (cl-incf calls))
                             (funcall (car case))))))
           ; UI-120: The reply to a merge, its words
           ; UC-93: Merge a Worktree's changes into the project, Main success scenario step 3
           (assert-equal (list (list 'written notice 'written nil "Merged into main.")
                               (cadr case))
                         (list (told-by #'merge)
                               (worktree-test--git root "show" "HEAD:a.txt"))
                         "the commit is made and the reply is last, also where the showing fails or is quit")
           (setq fault nil)))))))

; UI-173: The view of one Conversation, "while it has one"
; UI-19: The command that removes a Worktree
(deftest emacs-as-harness-remove-leaves-the-view-in-the-project ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\n")
     (let* ((id (review-test--change))
            (tree (worktree-test--tree id)))
       (emacs-as-harness-views-open id)
       (let* ((view (cdr (assoc id emacs-as-harness-views--views)))
              (before (buffer-local-value 'default-directory view)))
         (assert-equal '("Worktree removed.") (car (review-test--remove id)))
         (assert-equal (list (file-name-as-directory tree)
                             (plist-get (emacs-as-harness-conversation id) :root))
                       (list before (buffer-local-value 'default-directory view))))))))

; UI-166: The Artifact of a table or a chart, "C-c C-k, C-c C-f, and C-c C-r run them there as in the view" and "with point on no answer"
; UI-103: The command that forks a Conversation, "at the last answer where point is on none"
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
