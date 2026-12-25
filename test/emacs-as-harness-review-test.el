;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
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
           (emacs-as-harness-views--clock #'views-test--clock)
           (emacs-as-harness-views--pressed 0)
           (emacs-as-harness-views--waiting nil)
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

; UI-114: The review of a Worktree's changes, its words, cases 1 and 3, and Example
; UC-71: Merge a Worktree's changes into the project, Main success scenario step 1 and Minimal guarantee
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
         ; UI-114: The review of a Worktree's changes, its words, case 3, and Example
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
         ; UC-71: Merge a Worktree's changes into the project, Minimal guarantee
         (assert-equal (list before project)
                       (list (list (worktree-test--read index) (worktree-test--files tree)
                                   (worktree-test--git root "for-each-ref"))
                             (worktree-test--state root))
                       "the Worktree, its index, the branches, and the Project are as before"))))))

; UI-114: The review of a Worktree's changes, its words and case 1
(deftest emacs-as-harness-review-says-no-changes-and-is-filled-anew ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\n")
     (let ((id (review-test--start)))
       ; UI-114: The review of a Worktree's changes, its words
       (assert-equal "No changes.\n" (review-test--review id) "nothing was changed")
       (let ((buffer (get-buffer (format "*review of %s*" id))))
         (worktree-test--write (worktree-test--tree id) "a.txt" "two\n")
         (select-window (get-buffer-window buffer))
         (views-test--press "g")
         ; UI-114: The review of a Worktree's changes, case 1
         (assert-equal (list t "1 file changed for main — C-c C-c merge, C-c C-k comment" 1)
                       (list (eq buffer (window-buffer))
                             (car (split-string (review-test--text id) "\n"))
                             (length (get-buffer-window-list buffer)))
                       "the same Buffer, in its window, has the diff")
         (worktree-test--write (worktree-test--tree id) "a.txt" "one\n")
         (views-test--press "C-c C-r")
         ; UI-114: The review of a Worktree's changes, its words
         (assert-equal "No changes.\n" (review-test--text id) "and is filled anew")
         (worktree-test--git root "checkout" "-q" "--detach")
         (worktree-test--write (worktree-test--tree id) "a.txt" "two\n")
         (views-test--press "g")
         ; UI-114: The review of a Worktree's changes, its words
         (assert-equal
          (format "1 file changed for %s — C-c C-c merge, C-c C-k comment"
                  (string-trim-right (worktree-test--git root "rev-parse" "--short" "HEAD")))
          (car (split-string (review-test--text id) "\n"))
          "with no branch checked out the commit is named"))))))

; UC-71: Merge a Worktree's changes into the project, Stakeholders and interests, i1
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
         ; UC-71: Merge a Worktree's changes into the project, Stakeholders and interests, i1
         (assert-equal (list text t)
                       (list (review-test--text id)
                             (eql emacs-as-harness-review--tick (buffer-chars-modified-tick)))
                       "undo brings back no older review, and the text is the one filled")
         (views-test--press "R")
         ; UC-71: Merge a Worktree's changes into the project, Stakeholders and interests, i1
         (assert-equal nil (eql emacs-as-harness-review--tick (buffer-chars-modified-tick))
                       "a command that changes the text is told by the tick"))))))

; UI-114: The review of a Worktree's changes, case 5
; UI-114: The review of a Worktree's changes, "against the files as they were when the Worktree was made"
(deftest emacs-as-harness-review-says-where-no-commit-of-the-harness-is-left ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id)))
       (worktree-test--write tree "a.txt" "two\n")
       (worktree-test--git tree "commit" "-q" "-a" "--amend" "-m" "mine")
       ; UI-114: The review of a Worktree's changes, case 5 and its example
       (assert-equal "No commit of the harness is left on this branch.\n"
                     (review-test--review id)
                     "the review says so")
       (worktree-test--git tree "reset" "-q" "--hard" "HEAD^")
       ; UI-114: The review of a Worktree's changes, case 5 and its example
       (assert-equal "No commit of the harness is left on this branch.\n"
                     (review-test--review id)
                     "and where the commit is taken away")))))

; UI-114: The review of a Worktree's changes, its words
(deftest emacs-as-harness-review-takes-no-warning-of-git-for-an-answer ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\n")
     (let ((id (review-test--start)))
       (worktree-test--write (worktree-test--tree id) "a.txt" "two\n")
       ; Git snapshots of a working tree, What keeps a call of Git from running a hook or writing what the user has
       (worktree-test--git root "config" "core.fsync" "unheard-of")
       ; UI-114: The review of a Worktree's changes, its words
       (assert-equal (concat "1 file changed for main — C-c C-c merge, C-c C-k comment\n"
                             "\ndiff --git a/a.txt b/a.txt\n")
                     (string-limit (review-test--review id)
                                   (length (concat "1 file changed for main — C-c C-c merge, C-c C-k comment\n"
                                                   "\ndiff --git a/a.txt b/a.txt\n")))
                     "the count, the branch, and the diff have no warning in them")
       ; UI-114: The review of a Worktree's changes, its words
       (assert-equal "fatal: Needed a single revision"
                     (condition-case failure
                         (emacs-as-harness--git root nil "rev-parse" "--verify" "nothere")
                       (error (error-message-string failure)))
                     "where Git fails, its words are given")))))

; UI-114: The review of a Worktree's changes, "against the files as they were when the Worktree was made"
(deftest emacs-as-harness-review-has-what-the-user-commits-in-the-worktree ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id)))
       (worktree-test--commit tree "a.txt" "two\n")
       ; UI-114: The review of a Worktree's changes, "against the files as they were when the Worktree was made"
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
         ; UI-114: The review of a Worktree's changes, "against the files as they were when the Worktree was made"
         (assert-equal '(t t) (list (and (string-search "+two\n" text) t)
                                    (and (string-search "+++ b/b.txt\n" text) t))
                       "the commit merged in is not taken for the Worktree's first")
         ; UC-71: Merge a Worktree's changes into the project, Stakeholders and interests, i1
         (assert-equal t (and (string-search "+++ b/sub\n" text) t)
                       "a .gitmodules does not keep a repository out of the review"))))))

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

; UI-114: The review of a Worktree's changes, "A character of the diff that cannot be seen, or that turns the direction of the text, is shown by its number"
; UI-100: The question before an Extension of one file is loaded, "line breaks, spaces, and tabs are shown as they are"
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
           (font-lock-ensure)
           ; UI-114: The review of a Worktree's changes, "A character of the diff that cannot be seen, or that turns the direction of the text, is shown by its number"
           (assert-equal
            (list t t t t)
            (mapcar (lambda (part) (and (string-search part (review-test--drawn)) t))
                    '("\n+\\N{U+202E}if\ta \\N{U+200B}= \u00f0\u00e9\\N{U+00A0}\\N{U+0001}\n"
                      "\n+c\\N{U+000D}\n"
                      "+++ b/z\\N{U+200B}w.txt"
                      "\n+two \\N{U+2066}x\\N{U+FE0F} \u00a9\ufe0f\n"))
            "each is shown by its number")
           ; UI-114: The review of a Worktree's changes, "as one diff"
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
         ; UI-114: The review of a Worktree's changes, "in a diff buffer"
         (assert-equal (list (concat tree "a.txt") 2)
                       (with-current-buffer (window-buffer)
                         (list (buffer-file-name) (line-number-at-pos (window-point))))
                       "RET goes to the file, at the line")
         (switch-to-buffer (format "*review of %s*" id))
         (goto-char (point-min))
         (search-forward "two ")
         (set-window-point (selected-window) (point))
         (views-test--press "RET")
         ; UI-114: The review of a Worktree's changes, "in a diff buffer"
         (assert-equal (list (concat tree name) 2)
                       (with-current-buffer (window-buffer)
                         (list (buffer-file-name) (line-number-at-pos (window-point))))
                       "and to a file whose name has such a character"))))))

; UI-114: The review of a Worktree's changes, cases 2 and 4
(deftest emacs-as-harness-review-names-five-ignored-files-and-says-without-a-worktree ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root ".gitignore" "*.local\n")
     (let ((id (review-test--start)))
       (dolist (name '("a\nz" "b" "c" "d" "e" "f"))
         (worktree-test--write (worktree-test--tree id) (concat name ".local") "x\n"))
       ; UI-114: The review of a Worktree's changes, case 4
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
       ; UI-114: The review of a Worktree's changes, case 2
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
        (list id (cdr (assoc id emacs-as-harness-views--views))
              (lambda () request))))))

; UI-105: The command that reviews a Worktree's changes
; UC-71: Merge a Worktree's changes into the project, Extension 2a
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
             ; UI-114: The review of a Worktree's changes, "goes to the field of the Conversation's view"
             (assert-equal (list view t t)
                           (list (window-buffer)
                                 (= (point) (point-max))
                                 (and (get-buffer-window review) t))
                           "point is in the field, and the diff is still shown")
             (views-test--type "Not SPC so")
             (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                        (lambda (messages &rest _) (setq sent messages) #'ignore)))
               (views-test--press "C-c C-c"))
             ; UC-71: Merge a Worktree's changes into the project, Extension 2a
             (assert-equal (list "Not so" t before)
                           (list (cdr (assq 'content (car (last sent))))
                                 (and (get-buffer-window review) t)
                                 (worktree-test--state root))
                           "the comment is the next message, and the Project is as before"))))))))

; UI-114: The review of a Worktree's changes, "as one diff in a diff buffer"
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
         ; UI-114: The review of a Worktree's changes, "as one diff"
         (assert-equal text (review-test--text id) "no hunk is taken out")
         (views-test--press "C-c C-c")
         ; UI-114: The review of a Worktree's changes, "in a diff buffer"
         (assert-equal (format "*review of %s*" id) (buffer-name (window-buffer))
                       "C-c C-c does not go to the file")
         (views-test--press "RET")
         ; UI-114: The review of a Worktree's changes, "in a diff buffer"
         (assert-equal (list (concat tree "a.txt") 2)
                       (with-current-buffer (window-buffer)
                         (list (buffer-file-name)
                               (line-number-at-pos (window-point))))
                       "RET goes to the Worktree's file, at the line"))))))
