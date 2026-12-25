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

; UI-112: The review of a Worktree's changes, its words, cases 1 and 3, and Example
; UC-67: Merge a Worktree's changes into the project, Main success scenario step 1 and Minimal guarantee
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
     (let* ((process-environment (cons "GIT_DIFF_OPTS=--unified=0" process-environment))
            (id (review-test--start))
            (tree (worktree-test--tree id)))
       (worktree-test--write tree "a.txt" "two\nsame\n")
       (delete-file (concat tree "gone.txt"))
       (worktree-test--write tree "new.txt" "bye\n")
       (worktree-test--write tree "ü b.txt" "u\n")
       (worktree-test--write tree "data.bin" "y\n")
       (worktree-test--write tree "hidden.local" "U\n")
       (let* ((index (concat (string-trim-right
                              (worktree-test--git tree "rev-parse" "--absolute-git-dir"))
                             "/index"))
              (before (list (worktree-test--read index) (worktree-test--files tree)
                            (worktree-test--git root "for-each-ref")))
              (project (worktree-test--state root))
              (text (review-test--review id)))
         ; UI-112: The review of a Worktree's changes, its words, case 3, and Example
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
                  "index 0000000..4ae8ef0\n--- /dev/null\n+++ b/ü b.txt\t\n@@ -0,0 +1 @@\n+u\n")
          text
          "one diff of what was changed in the Worktree, and nothing of the user's")
         ; UC-67: Merge a Worktree's changes into the project, Minimal guarantee
         (assert-equal (list before project)
                       (list (list (worktree-test--read index) (worktree-test--files tree)
                                   (worktree-test--git root "for-each-ref"))
                             (worktree-test--state root))
                       "the Worktree, its index, the branches, and the Project are as before"))))))

; UI-112: The review of a Worktree's changes, its words and case 1
(deftest emacs-as-harness-review-says-no-changes-and-is-filled-anew ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\n")
     (let ((id (review-test--start)))
       ; UI-112: The review of a Worktree's changes, its words
       (assert-equal "No changes.\n" (review-test--review id) "nothing was changed")
       (let ((buffer (get-buffer (format "*review of %s*" id))))
         (worktree-test--write (worktree-test--tree id) "a.txt" "two\n")
         (select-window (get-buffer-window buffer))
         (views-test--press "g")
         ; UI-112: The review of a Worktree's changes, case 1
         (assert-equal (list t "1 file changed for main — C-c C-c merge, C-c C-k comment" 1)
                       (list (eq buffer (window-buffer))
                             (car (split-string (review-test--text id) "\n"))
                             (length (get-buffer-window-list buffer)))
                       "the same Buffer, in its window, has the diff")
         (worktree-test--write (worktree-test--tree id) "a.txt" "one\n")
         (views-test--press "C-c C-r")
         ; UI-112: The review of a Worktree's changes, its words
         (assert-equal "No changes.\n" (review-test--text id) "and is filled anew"))))))

; UI-112: The review of a Worktree's changes, "against the files as they were when the Worktree was made"
(deftest emacs-as-harness-review-has-what-the-user-commits-in-the-worktree ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.txt" "one\n")
     (let* ((id (review-test--start))
            (tree (worktree-test--tree id)))
       (worktree-test--commit tree "a.txt" "two\n")
       ; UI-112: The review of a Worktree's changes, "against the files as they were when the Worktree was made"
       (assert-equal t (and (string-search "-one\n+two\n" (review-test--review id)) t)
                     "what is committed there is in the review")))))

; UI-112: The review of a Worktree's changes, cases 2 and 4
(deftest emacs-as-harness-review-names-five-ignored-files-and-says-without-a-worktree ()
  (review-test--call
   (lambda (_ root)
     (worktree-test--commit root ".gitignore" "*.local\n")
     (let ((id (review-test--start)))
       (dolist (name '("a" "b" "c" "d" "e" "f"))
         (worktree-test--write (worktree-test--tree id) (concat name ".local") "x\n"))
       ; UI-112: The review of a Worktree's changes, case 4
       (assert-equal
        (concat "No changes.\nLeft out, since Git ignores them: "
                "a.local, b.local, c.local, d.local, e.local and 1 more\n")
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
       ; UI-112: The review of a Worktree's changes, case 2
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
; UC-67: Merge a Worktree's changes into the project, Extension 2a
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
             (views-test--press "C-c C-r")
             ; UI-105: The command that reviews a Worktree's changes
             (assert-equal (list review t)
                           (list (buffer-name (window-buffer))
                                 (and (get-buffer-window view) t))
                           "C-c C-r shows the review beside the view")
             (views-test--press "C-c C-k")
             ; UI-112: The review of a Worktree's changes, "goes to the field of the Conversation's view"
             (assert-equal (list view t t)
                           (list (window-buffer)
                                 (= (point) (point-max))
                                 (and (get-buffer-window review) t))
                           "point is in the field, and the diff is still shown")
             (views-test--type "Not SPC so")
             (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                        (lambda (messages &rest _) (setq sent messages) #'ignore)))
               (views-test--press "C-c C-c"))
             ; UC-67: Merge a Worktree's changes into the project, Extension 2a
             (assert-equal (list "Not so" t before)
                           (list (cdr (assq 'content (car (last sent))))
                                 (and (get-buffer-window review) t)
                                 (worktree-test--state root))
                           "the comment is the next message, and the Project is as before"))))))))

; UI-112: The review of a Worktree's changes, "as one diff in a diff buffer"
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
         ; UI-112: The review of a Worktree's changes, "as one diff"
         (assert-equal text (review-test--text id) "no hunk is taken out")
         (views-test--press "C-c C-c")
         ; UI-112: The review of a Worktree's changes, "in a diff buffer"
         (assert-equal (format "*review of %s*" id) (buffer-name (window-buffer))
                       "C-c C-c does not go to the file")
         (views-test--press "RET")
         ; UI-112: The review of a Worktree's changes, "in a diff buffer"
         (assert-equal (list (concat tree "a.txt") 2)
                       (with-current-buffer (window-buffer)
                         (list (buffer-file-name)
                               (line-number-at-pos (window-point))))
                       "RET goes to the Worktree's file, at the line"))))))
