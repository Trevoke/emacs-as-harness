;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'emacs-as-harness)

(defun worktree-test--git (root &rest arguments)
  "What Git says to ARGUMENTS in ROOT, with its hooks off."
  (with-temp-buffer
    (let ((default-directory root))
      (let ((status (apply #'call-process "git" nil t nil
                           "-c" "user.name=t" "-c" "user.email=t@t.invalid"
                           "-c" "core.hooksPath=/dev/null" arguments)))
        (assert-equal 0 status (format "git %S: %s" arguments (buffer-string)))))
    (buffer-string)))

(defun worktree-test--write (root file text)
  (let ((path (concat root file)))
    (make-directory (file-name-directory path) t)
    (write-region text nil path nil 'silent)))

(defun worktree-test--read (path)
  (with-temp-buffer
    (set-buffer-multibyte nil)
    (insert-file-contents-literally path)
    (buffer-string)))

(defun worktree-test--call (function)
  "Call FUNCTION with a directory and the root of a new repository in it.
HOME, the session and Worktree roots, and `default-directory' are in the
directory."
  (let* ((directory (file-truename (file-name-as-directory
                                    (make-temp-file "worktree-test-" t))))
         (root (concat directory "project/"))
         (process-environment
          (append (list (concat "HOME=" directory) (concat "XDG_CONFIG_HOME=" directory)
                        "GIT_CONFIG_NOSYSTEM=1" "GIT_CONFIG_GLOBAL=/dev/null"
                        "GIT_DIR" "GIT_WORK_TREE" "GIT_INDEX_FILE")
                  process-environment))
         (abbreviated-home-dir nil)
         (default-directory directory)
         (emacs-as-harness-session-root (concat directory "sessions/"))
         (emacs-as-harness-worktree-root (concat directory "worktrees/"))
         (emacs-as-harness--conversations nil)
         (emacs-as-harness-event-functions nil)
         (emacs-as-harness-providers nil)
         (emacs-as-harness-model "test-model"))
    (unwind-protect
        (progn
          (make-directory root)
          (setq default-directory root)
          (worktree-test--git root "init" "-q" "-b" "main")
          (funcall function directory root))
      (delete-directory directory t))))

(defun worktree-test--commit (root &rest files)
  "Commit FILES, each a name and a text, in ROOT."
  (cl-loop for (name text) on files by #'cddr
           do (worktree-test--write root name text))
  (worktree-test--git root "add" "-A")
  (worktree-test--git root "commit" "-q" "-m" "c"))

(defun worktree-test--start (answer &optional prefix)
  "Run the command that starts a change, with the prefix argument PREFIX.
ANSWER is called for the first message.  Return what the command gives, what
the user is told, and the messages of each request."
  (let ((told nil) (sent nil) (given nil))
    (cl-letf (((symbol-function 'read-string) (lambda (&rest _) (funcall answer)))
              ((symbol-function 'emacs-as-harness--raw-api-request)
               (lambda (messages &rest _) (push messages sent) #'ignore))
              ((symbol-function 'message)
               (lambda (format &rest arguments)
                 (when format
                   (push (apply #'format-message format arguments) told))
                 nil)))
      (setq given (condition-case nil
                      (let ((current-prefix-arg prefix))
                        (call-interactively 'emacs-as-harness-start-change))
                    (quit 'quit))))
    (list given (reverse told) (reverse sent))))

(defun worktree-test--tree (session-id)
  "Where IO-84 has the Worktree of SESSION-ID."
  (concat emacs-as-harness-worktree-root session-id "/project/"))

(defun worktree-test--files (root)
  "Each file of ROOT but Git's own, with its text and its modes."
  (mapcar (lambda (path)
            (list (file-relative-name path root)
                  (worktree-test--read path)
                  (file-modes path)))
          (sort (seq-remove (lambda (path)
                              (string-match-p "\\`\\.git\\(/\\|\\'\\)"
                                              (file-relative-name path root)))
                            (directory-files-recursively root ""))
                #'string<)))

(defun worktree-test--state (root)
  "What the user has in ROOT: status, stash, index, branch, commit, and files."
  (let ((status (worktree-test--git root "status" "--porcelain"))
        (stash (worktree-test--git root "stash" "list")))
    (list status stash
          (worktree-test--read (concat root ".git/index"))
          (worktree-test--git root "symbolic-ref" "HEAD")
          (worktree-test--git root "rev-parse" "HEAD")
          (worktree-test--files root))))

; UC-68: Change a project in a Worktree, Main success scenario step 1 and Minimal guarantee
; IO-84: Where a Worktree and its branch are, Format
; ADR-10: Let the harness, not a model's command, write to Git, Decision
(deftest emacs-as-harness-change-starts-with-the-files-as-they-are ()
  (worktree-test--call
   (lambda (directory root)
     (worktree-test--commit root "changed" "a\n" "staged" "a\n" "deleted" "a\n"
                            "tool" "#!/bin/sh\n" "d/kept" "a\n" ".gitignore" "ignored\n")
     (worktree-test--write root "stashed" "a\n")
     (worktree-test--git root "stash" "push" "-q" "-u")
     (worktree-test--write root "changed" "b\n")
     (worktree-test--write root "staged" "b\n")
     (worktree-test--git root "add" "staged")
     (delete-file (concat root "deleted"))
     (worktree-test--write root "untracked" "b\n")
     (set-file-modes (concat root "tool") #o755)
     (worktree-test--write root "ignored" "b\n")
     (worktree-test--write root ".git/hooks/post-checkout"
                           (format "#!/bin/sh\ntouch %shook-ran\n" directory))
     (set-file-modes (concat root ".git/hooks/post-checkout") #o755)
     (let* ((before (worktree-test--state root))
            (given (let ((process-environment
                          ; Git snapshots of a working tree, What an inherited variable makes Git write to
                          (append (list (concat "GIT_INDEX_FILE=" directory "their-index")
                                        (concat "GIT_WORK_TREE=" directory))
                                  process-environment)))
                     (car (worktree-test--start (lambda () "Change it")))))
            (after (worktree-test--state root))
            (tree (worktree-test--tree given))
            (branch (concat "harness/" given)))
       ; UC-68: Change a project in a Worktree, Minimal guarantee
       (assert-equal before after "what the user has is as it was")
       ; ADR-10: Let the harness, not a model's command, write to Git, Decision
       (assert-equal '(nil nil) (list (file-exists-p (concat directory "hook-ran"))
                                      (file-exists-p (concat directory "their-index")))
                     "no hook runs, and no other index is written")
       ; IO-84: Where a Worktree and its branch are, Format
       (assert-equal t (file-directory-p tree) "the Worktree is where IO-84 has it")
       (assert-equal (concat "refs/heads/" branch "\n")
                     (worktree-test--git tree "symbolic-ref" "HEAD")
                     "on its branch")
       ; UC-68: Change a project in a Worktree, Main success scenario step 1
       (assert-equal (assoc-delete-all "ignored" (worktree-test--files root))
                     (worktree-test--files tree)
                     "every file but the ignored one is as in the Project")
       (assert-equal "" (worktree-test--git tree "status" "--porcelain")
                     "nothing is uncommitted in the Worktree")
       ; ADR-10: Let the harness, not a model's command, write to Git, Decision
       (assert-equal (concat "emacs-as-harness emacs-as-harness "
                             (worktree-test--git root "rev-parse" "HEAD"))
                     (worktree-test--git root "log" "-1" "--format=%an %cn %P" branch)
                     "the harness's one commit on the one checked out")))))

; UC-68: Change a project in a Worktree, Main success scenario step 1
(deftest emacs-as-harness-change-needs-no-commit-and-no-name ()
  (dolist (committed '(nil t))
    (worktree-test--call
     (lambda (_ root)
       (when committed
         (worktree-test--commit root "old" "a\n"))
       (worktree-test--git root "config" "user.useConfigOnly" "true")
       (worktree-test--write root "new" "b\n")
       (let ((given (car (worktree-test--start (lambda () "Change it")))))
         ; UC-68: Change a project in a Worktree, Main success scenario step 1
         (assert-equal "b\n" (and (stringp given)
                                  (worktree-test--read
                                   (concat (worktree-test--tree given) "new")))
                       (format "the Worktree is made, committed: %s" committed)))))))

(defun worktree-test--use (session-id &rest calls)
  "What the model of SESSION-ID gets for CALLS, each a Tool and its arguments.
The message \"Look\" is sent, and the model asks for them in one answer."
  (let ((pending (vconcat
                  (seq-map-indexed
                   (pcase-lambda (`(,operation . ,arguments) index)
                     (json-parse-string
                      (json-serialize
                       `((id . ,(format "call_%d" index))
                         (function (name . ,operation)
                                   (arguments . ,(json-serialize arguments)))))))
                   calls)))
        (messages nil))
    (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
               (lambda (sent answer &rest _)
                 (setq messages sent)
                 (run-at-time 0 nil (lambda ()
                                      (if pending
                                          (funcall answer nil (prog1 pending (setq pending nil)))
                                        (funcall answer "done" nil))))
                 #'ignore)))
      (assert-equal 'written (emacs-as-harness-send-message session-id "Look"))
      (let ((deadline (+ (float-time) 30)))
        (while (and (not (eq 'waiting (plist-get (emacs-as-harness-conversation session-id)
                                                 :status)))
                    (< (float-time) deadline))
          (accept-process-output nil 0.01))))
    (mapcar (lambda (message)
              (gethash "content" (json-parse-string (cdr (assq 'content message)))))
            (last (seq-filter (lambda (message) (equal (cdr (assq 'role message)) "tool"))
                              messages)
                  (length calls)))))

; BR-67: A Conversation with a Worktree works on the Worktree's files, Examples 1 and 2
(deftest emacs-as-harness-tools-read-the-worktree ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "a" "old\n" "AGENTS.md" "Theirs.\n")
     (let* ((started (worktree-test--start
                      (lambda ()
                        (worktree-test--write root "AGENTS.md" "Later.\n")
                        "Change it")))
            (changed (car started))
            (plain (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Look"))
                             ((symbol-function 'emacs-as-harness--raw-api-request)
                              (lambda (&rest _) #'ignore)))
                     (emacs-as-harness-start-conversation)))
            (tree (worktree-test--tree changed))
            (calls '(("read_file" (target . "a"))
                     ("list_files")
                     ("read_code" (query . "new|old")))))
       ; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule
       (assert-equal '((role . "system") (content . "Theirs.\n"))
                     (car (car (nth 2 started)))
                     "the provider is sent the Worktree's AGENTS.md")
       (worktree-test--write tree "a" "new\n")
       (worktree-test--write tree "b" "new\n")
       (emacs-as-harness-stop-conversation changed)
       (emacs-as-harness-stop-conversation plain)
       ; BR-67: A Conversation with a Worktree works on the Worktree's files, Example 1
       (assert-equal '("new\n" "AGENTS.md\na\nb" "a:1:new\nb:1:new")
                     (apply #'worktree-test--use changed calls)
                     "the Tools give the Worktree's files")
       ; BR-67: A Conversation with a Worktree works on the Worktree's files, Example 2
       (assert-equal '("old\n" "AGENTS.md\na" "a:1:old")
                     (apply #'worktree-test--use plain calls)
                     "without one they give the Project's")
       ; IO-72: What an Extension can do with a Conversation, Each field: root
       (assert-equal root (plist-get (emacs-as-harness-conversation changed) :root)
                     "the root stays the Project's")
       (let ((transcript (plist-get (emacs-as-harness-conversation changed) :transcript)))
         (setq emacs-as-harness--conversations nil)
         (emacs-as-harness--resume transcript (emacs-as-harness--default-provider)))
       ; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule
       (assert-equal '("new\n" "AGENTS.md\na\nb" "a:1:new\nb:1:new")
                     (apply #'worktree-test--use changed calls)
                     "the same once it is resumed")
       ; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule
       (assert-equal '((role . "system") (content . "Theirs.\n"))
                     (car (emacs-as-harness--conversation-messages
                           (cdr (assoc changed emacs-as-harness--conversations))))
                     "the resumed Conversation sends it still")))))

(defun worktree-test--left (directory root)
  "What there is of Worktrees of ROOT, of their branches, and of transcripts."
  (list (worktree-test--git root "branch" "--list" "harness/*" "--format=%(refname:short)")
        (cl-count-if (lambda (line) (string-prefix-p "worktree " line))
                     (split-string (worktree-test--git root "worktree" "list" "--porcelain")
                                   "\n"))
        (and (file-directory-p directory)
             (seq-filter (lambda (path)
                           (and (string-match-p "/ses_[^/]*\\'" path)
                                (not (string-search "/.git/" path))))
                         (directory-files-recursively directory "\\`ses_" t)))))

; UC-68: Change a project in a Worktree, Extensions 1a, 1e, and 2a
; UI-104: The reply where a Worktree cannot be made, its words and case 1
; UI-56: The reply where a transcript cannot be created
(deftest emacs-as-harness-change-leaves-nothing-behind ()
  (let ((in-project "Cannot make a Worktree in the Project: set emacs-as-harness-worktree-root to a directory outside it.")
        (run (symbol-function 'process-file)))
    (cl-flet* ((row (name expected prepare &optional answer)
                 (worktree-test--call
                  (lambda (directory root)
                    (worktree-test--commit root "a" "a\n")
                    (cl-letf (((symbol-function 'emacs-as-harness--new-session-id)
                               (lambda () "ses_x"))
                              ((symbol-function 'process-file) run))
                      (let* ((where (or (funcall prepare directory root) root))
                             (kept (car (worktree-test--left directory root)))
                             (given (let ((default-directory where))
                                      (worktree-test--start
                                       (or answer (lambda () "Change it"))))))
                        (assert-equal (list name (nth 0 expected) (nth 1 expected) nil
                                            (list kept 1 nil))
                                      (list name (nth 0 given) (nth 1 given) (nth 2 given)
                                            (worktree-test--left directory root))
                                      name)
                        (assert-equal (nth 2 expected) kept name))))))
               (interrupted (leave)
                 "Stand in for C-g as Git works, once LEAVE has made what Git leaves."
                 (lambda (&rest _)
                   (fset 'process-file
                         (lambda (program infile destination display &rest arguments)
                           (if (and (member "worktree" arguments) (member "add" arguments))
                               (progn (funcall leave program infile destination display arguments)
                                      (signal 'quit nil))
                             (apply run program infile destination display arguments))))
                   nil)))
      ; UI-104: The reply where a Worktree cannot be made
      (row "a Project under another version control"
           '(nil ("Cannot make a Worktree: fatal: not a git repository (or any of the parent directories): .git.") "")
           (lambda (_ root)
             (make-directory (concat root "hg/.hg") t)
             (concat root "hg/")))
      (row "a branch of that name"
           '(nil ("Cannot make a Worktree: fatal: a branch named 'harness/ses_x' already exists.") "harness/ses_x\n")
           (lambda (_ root)
             (worktree-test--git root "branch" "harness/ses_x")
             nil))
      ; UI-104: The reply where a Worktree cannot be made, case 1
      (row "a Worktree root in the Project"
           (list nil (list in-project) "")
           (lambda (_ root)
             (setq emacs-as-harness-worktree-root (concat root "worktrees/"))
             nil))
      (row "a Worktree root in the Project by a link"
           (list nil (list in-project) "")
           (lambda (directory root)
             (make-symbolic-link root (concat directory "link"))
             (setq emacs-as-harness-worktree-root (concat directory "link/worktrees/"))
             nil))
      ; UI-56: The reply where a transcript cannot be created
      (row "a transcript that cannot be created"
           (list nil (list "No Conversation is started: ~/sessions/ses_x.org cannot be created.") "")
           (lambda (directory _)
             (write-region "" nil (concat directory "sessions") nil 'silent)
             nil))
      ; UC-68: Change a project in a Worktree, Extension 2a
      (row "an empty message" '(nil nil "") #'ignore (lambda () " \n"))
      (row "C-g at the message" '(quit nil "") #'ignore (lambda () (signal 'quit nil)))
      (row "C-g once Git has made the Worktree" '(quit nil "")
           (interrupted (lambda (program infile destination display arguments)
                          (apply run program infile destination display arguments))))
      ; Git snapshots of a working tree, What an interrupted git worktree add leaves
      (row "C-g while Git makes the Worktree" '(quit nil "")
           (interrupted (lambda (_ _ _ _ arguments)
                          (funcall run "git" nil nil nil "branch" (cadr (member "-b" arguments)))
                          (make-directory (concat emacs-as-harness-worktree-root "ses_x") t)))))))

; UI-32: The command that starts a Conversation that can edit
; UC-68: Change a project in a Worktree, Extensions 1b and 1c
(deftest emacs-as-harness-change-shares-the-start ()
  (worktree-test--call
   (lambda (directory root)
     (worktree-test--commit root "a" "a\n")
     ; UI-65: The reply where there is no Project
     (assert-equal (list nil (list (format "Not in a Project: %s is not under version control."
                                           (abbreviate-file-name directory)))
                         nil)
                   (let ((default-directory directory))
                     (worktree-test--start (lambda () "Change it")))
                   "no Project")
     ; UC-68: Change a project in a Worktree, Extension 1b
     (assert-equal '(nil ("Set emacs-as-harness-model before starting a Conversation.") nil)
                   (let ((emacs-as-harness-model nil))
                     (worktree-test--start (lambda () "Change it")))
                   "no model")
     (assert-equal '("" 1 nil) (worktree-test--left directory root)
                   "neither makes anything")
     ; UC-68: Change a project in a Worktree, Extension 1c
     (let* ((asked 0)
            (given (cl-letf (((symbol-function 'completing-read)
                              (lambda (&rest _) (setq asked (1+ asked)) "work")))
                     (let ((emacs-as-harness-providers
                            '(("work" :endpoint "http://127.0.0.1:9/v1" :model "m"))))
                       (car (worktree-test--start (lambda () "Change it") '(4)))))))
       (assert-equal '(1 "m" t)
                     (list asked
                           (plist-get (cdr (emacs-as-harness--conversation-provider
                                            (cdr (assoc given emacs-as-harness--conversations))))
                                      :model)
                           (file-directory-p (worktree-test--tree given)))
                     "the provider is asked for, and the Worktree made")))))

; UL-8: Worktree, definition
(deftest emacs-as-harness-each-conversation-has-a-worktree-of-its-own ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (let ((one (worktree-test--tree (car (worktree-test--start (lambda () "One")))))
           (two (worktree-test--tree (car (worktree-test--start (lambda () "Two"))))))
       (worktree-test--write one "only" "a\n")
       ; UL-8: Worktree, definition
       (assert-equal '(t t t nil nil)
                     (mapcar #'file-exists-p
                             (list (concat one "a") (concat one "only") (concat two "a")
                                   (concat two "only") (concat root "only")))
                     "a file written in one is in neither the other nor the Project")))))
