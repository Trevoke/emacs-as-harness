;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'test-home)
(require 'emacs-as-harness)
(require 'emacs-as-harness-views)
(require 'emacs-as-harness-review)

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
(remove-hook 'emacs-as-harness-event-functions #'emacs-as-harness-views--follow)

(defun worktree-test--git (root &rest arguments)
  "What Git says to ARGUMENTS in ROOT, with its hooks off."
  (with-temp-buffer
    (let ((default-directory root))
      (let ((status (apply #'call-process "git" nil t nil
                           "-c" "user.name=t" "-c" "user.email=t@t.invalid"
                           "-c" "core.hooksPath=/dev/null" "-c" "commit.gpgsign=false" arguments)))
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
  ; BR-93: The model is told the names of the open Buffers with each message, Rule
  (cl-letf (((symbol-function 'emacs-as-harness--buffers-line) #'ignore))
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
        (delete-directory directory t)))))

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
  "Where IO-93 has the Worktree of SESSION-ID."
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

; UC-90: Change a project in a Worktree, Main success scenario step 1 and Minimal guarantee
; IO-93: Where a Worktree and its branch are, Format
; ADR-10: Let the harness, not a model's command, write to Git, Decision
(deftest emacs-as-harness-change-starts-with-the-files-as-they-are ()
  (worktree-test--call
   (lambda (directory root)
     (worktree-test--commit root "changed" "a\n" "staged" "a\n" "deleted" "a\n"
                            "tool" "#!/bin/sh\n" "d/kept" "a\n" ".gitignore" "ignored\nforced\n")
     (worktree-test--write root "forced" "a\n")
     (worktree-test--git root "add" "-f" "forced")
     (worktree-test--git root "commit" "-q" "-m" "f")
     (worktree-test--write root "forced" "b\n")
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
     (make-directory (concat directory "tmp"))
     (let* ((before (worktree-test--state root))
            (temporary-file-directory (concat directory "tmp/"))
            (given (let ((process-environment
                          ; Git snapshots of a working tree, What an inherited variable makes Git write to
                          (append (list (concat "GIT_INDEX_FILE=" directory "their-index")
                                        (concat "GIT_WORK_TREE=" directory))
                                  process-environment)))
                     (car (worktree-test--start (lambda () "Change it")))))
            (after (worktree-test--state root))
            (tree (worktree-test--tree given))
            (branch (concat "harness/" given)))
       ; UC-90: Change a project in a Worktree, Minimal guarantee
       (assert-equal before after "what the user has is as it was")
       ; ADR-10: Let the harness, not a model's command, write to Git, Decision
       (assert-equal '(nil nil) (list (file-exists-p (concat directory "hook-ran"))
                                      (file-exists-p (concat directory "their-index")))
                     "no hook runs, and no other index is written")
       ; IO-93: Where a Worktree and its branch are, Format
       (assert-equal t (file-directory-p tree) "the Worktree is where IO-93 has it")
       (assert-equal (concat "refs/heads/" branch "\n")
                     (worktree-test--git tree "symbolic-ref" "HEAD")
                     "on its branch")
       ; UC-90: Change a project in a Worktree, Main success scenario step 1
       (assert-equal (assoc-delete-all "ignored" (worktree-test--files root))
                     (worktree-test--files tree)
                     "every file but the ignored one is as in the Project, a tracked one .gitignore names too")
       ; UC-90: Change a project in a Worktree, Minimal guarantee
       (assert-equal nil (directory-files (concat directory "tmp") nil "\\`emacs-as-harness-index-")
                     "the temporary index is gone")
       (assert-equal "" (worktree-test--git tree "status" "--porcelain")
                     "nothing is uncommitted in the Worktree")
       ; ADR-10: Let the harness, not a model's command, write to Git, Decision
       (assert-equal (concat "emacs-as-harness emacs-as-harness "
                             (worktree-test--git root "rev-parse" "HEAD"))
                     (worktree-test--git root "log" "-1" "--format=%an %cn %P" branch)
                     "the harness's one commit on the one checked out")))))

; UC-90: Change a project in a Worktree, Main success scenario step 1
(deftest emacs-as-harness-change-needs-no-commit-and-no-name ()
  (dolist (committed '(nil t))
    (worktree-test--call
     (lambda (_ root)
       (when committed
         (worktree-test--commit root "old" "a\n"))
       (worktree-test--git root "config" "user.useConfigOnly" "true")
       (worktree-test--write root "new" "b\n")
       (let ((given (car (worktree-test--start (lambda () "Change it")))))
         ; UC-90: Change a project in a Worktree, Main success scenario step 1
         (assert-equal "b\n" (and (stringp given)
                                  (worktree-test--read
                                   (concat (worktree-test--tree given) "new")))
                       (format "the Worktree is made, committed: %s" committed)))))))

; UC-90: Change a project in a Worktree, Main success scenario step 1
(deftest emacs-as-harness-change-takes-a-linked-worktree-for-the-project ()
  (worktree-test--call
   (lambda (directory root)
     (worktree-test--commit root "a" "a\n" ".gitignore" "forced\n")
     (let ((linked (concat directory "linked/")))
       (worktree-test--git root "worktree" "add" "-q" "-b" "other" linked)
       (worktree-test--write linked "forced" "a\n")
       (worktree-test--git linked "add" "-f" "forced")
       (worktree-test--write linked "a" "b\n")
       (let* ((given (let ((default-directory linked))
                       (car (worktree-test--start (lambda () "Change it")))))
              (tree (concat emacs-as-harness-worktree-root given "/linked/")))
         ; UC-90: Change a project in a Worktree, Main success scenario step 1
         (assert-equal (worktree-test--files linked)
                       (and (stringp given) (worktree-test--files tree))
                       "the Worktree has the linked worktree's files as they are"))))))

; UC-90: Change a project in a Worktree, Main success scenario step 1
(deftest emacs-as-harness-change-reads-ids-among-warnings ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (worktree-test--git root "config" "core.fsync" "unheard-of")
     (let ((given (car (worktree-test--start (lambda () "Change it")))))
       ; UC-90: Change a project in a Worktree, Main success scenario step 1
       (assert-equal t (and (stringp given)
                            (file-exists-p (concat (worktree-test--tree given) "a")))
                     "the Worktree is made though Git warns")))))

; ADR-10: Let the harness, not a model's command, write to Git, Decision
(deftest emacs-as-harness-change-runs-no-hook-the-configuration-names ()
  (worktree-test--call
   (lambda (directory root)
     (worktree-test--commit root "a" "a\n")
     (dolist (event '("post-checkout" "reference-transaction" "post-index-change"))
       (worktree-test--git root "config" "--add" "hook.theirs.event" event))
     (worktree-test--git root "config" "hook.theirs.command"
                         (format "echo >>%shook-ran; cat >/dev/null; true" directory))
     (worktree-test--write root "a" "b\n")
     (let ((given (list (car (worktree-test--start (lambda () "Change it")))
                        (car (worktree-test--start (lambda () ""))))))
       ; ADR-10: Let the harness, not a model's command, write to Git, Decision
       (assert-equal '(t nil nil)
                     (list (stringp (car given)) (cadr given)
                           (file-exists-p (concat directory "hook-ran")))
                     "no hook runs as a Worktree is made, or taken away")))))

; UC-90: Change a project in a Worktree, Minimal guarantee
; BR-18: Saving a Snapshot changes nothing the user has, Rule
(deftest emacs-as-harness-change-leaves-a-submodule-index ()
  (worktree-test--call
   (lambda (directory root)
     (let ((source (concat directory "source/"))
           (index (concat root ".git/modules/sub/index")))
       (make-directory source)
       (worktree-test--git source "init" "-q")
       (worktree-test--commit source "x" "x\n")
       (worktree-test--git root "-c" "protocol.file.allow=always"
                           "submodule" "add" "-q" source "sub")
       (worktree-test--git root "commit" "-q" "-m" "sub")
       (set-file-times (concat root "sub/x") (encode-time '(0 0 0 1 1 2021 nil -1 nil)))
       (let* ((before (worktree-test--read index))
              (given (car (worktree-test--start (lambda () "Change it")))))
         ; UC-90: Change a project in a Worktree, Minimal guarantee
         (assert-equal (list t t)
                       (list (stringp given) (equal before (worktree-test--read index)))
                       "the submodule's index is as it was"))))))

; UC-90: Change a project in a Worktree, Minimal guarantee
(deftest emacs-as-harness-change-leaves-the-configuration ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (worktree-test--git root "config" "worktree.useRelativePaths" "true")
     (let* ((config (concat root ".git/config"))
            (before (worktree-test--read config))
            (cancelled (car (worktree-test--start (lambda () ""))))
            (given (car (worktree-test--start (lambda () "Change it")))))
       ; UC-90: Change a project in a Worktree, Minimal guarantee
       (assert-equal (list nil t before)
                     (list cancelled (stringp given) (worktree-test--read config))
                     "the repository's configuration is as it was")))))

; UC-90: Change a project in a Worktree, Main success scenario step 1
(deftest emacs-as-harness-change-takes-a-file-outside-a-sparse-checkout ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "in/a" "a\n" "out/b" "b\n")
     (worktree-test--git root "sparse-checkout" "set" "in")
     (worktree-test--write root "out/stray" "mine\n")
     (let ((given (car (worktree-test--start (lambda () "Change it")))))
       ; UC-90: Change a project in a Worktree, Main success scenario step 1
       (assert-equal "in/a\nout/b\nout/stray\n"
                     (and (stringp given)
                          (worktree-test--git root "ls-tree" "-r" "--name-only"
                                              (concat "harness/" given)))
                     "the branch begins with the stray file, and with what is not checked out")))))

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
                                   (arguments . ,(decode-coding-string (json-serialize arguments)
                                                                          'utf-8)))))))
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
              (let ((said (json-parse-string (cdr (assq 'content message)))))
                (or (gethash "content" said)
                    (gethash "message" said)
                    (gethash "reason" said))))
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
       ; IO-153: What an Extension can do with a Conversation, Each field: root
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

; UC-90: Change a project in a Worktree, Extensions 1a, 1e, and 2a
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
      ; UC-90: Change a project in a Worktree, Extension 2a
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
; UC-90: Change a project in a Worktree, Extensions 1b and 1c
(deftest emacs-as-harness-change-shares-the-start ()
  (worktree-test--call
   (lambda (directory root)
     (worktree-test--commit root "a" "a\n")
     ; UI-180: The reply where there is no Project
     (assert-equal (list nil (list (format "Not in a Project: %s is not under version control."
                                           (abbreviate-file-name directory)))
                         nil)
                   (let ((default-directory directory))
                     (worktree-test--start (lambda () "Change it")))
                   "no Project")
     ; UC-90: Change a project in a Worktree, Extension 1b
     (assert-equal '(nil ("Set emacs-as-harness-model before starting a Conversation.") nil)
                   (let ((emacs-as-harness-model nil))
                     (worktree-test--start (lambda () "Change it")))
                   "no model")
     (assert-equal '("" 1 nil) (worktree-test--left directory root)
                   "neither makes anything")
     ; UC-90: Change a project in a Worktree, Extension 1c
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

(defun worktree-test--bytes (path bytes)
  "Make PATH hold BYTES, and the directories above it."
  (make-directory (file-name-directory path) t)
  (let ((coding-system-for-write 'no-conversion))
    (write-region bytes nil path nil 'silent)))

(defun worktree-test--changing (files function)
  "Start a change in a Project with FILES committed, and stop it.
Call FUNCTION with the directory, the root, the session_id, and the Worktree."
  (worktree-test--call
   (lambda (directory root)
     (apply #'worktree-test--commit root files)
     (let ((id (car (worktree-test--start (lambda () "Change it")))))
       (emacs-as-harness-stop-conversation id)
       (funcall function directory root id (worktree-test--tree id))))))

(defun worktree-test--kill-under (directory)
  "Kill each Buffer that visits a file under DIRECTORY, its changes lost."
  (dolist (buffer (buffer-list))
    (when (and (buffer-file-name buffer)
               (file-in-directory-p (buffer-file-name buffer) directory))
      (with-current-buffer buffer
        (set-buffer-modified-p nil))
      (kill-buffer buffer))))

; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule and Example 3
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; IO-100: Arguments and results of the editing Tools, Each field: error
(deftest emacs-as-harness-a-worktree-copy-of-a-password-file-is-kept-out ()
  (worktree-test--call
   (lambda (directory root)
     (worktree-test--commit root "authinfo" "secret one\n" "d/authinfo" "secret two\n")
     (make-symbolic-link (directory-file-name root) (concat directory "link"))
     (let* ((auth-sources (list (concat root "authinfo")))
            (id (let ((default-directory (concat directory "link/")))
                  (car (worktree-test--start (lambda () "Change it")))))
            (tree (concat emacs-as-harness-worktree-root id "/link/"))
            (buffer (find-file-noselect (concat tree "authinfo")))
            (name (buffer-name buffer))
            (read (format "%s may hold passwords, and is not read" name)))
       (unwind-protect
           (progn
             (emacs-as-harness-stop-conversation id)
             ; BR-67: A Conversation with a Worktree works on the Worktree's files, Example 3
             (assert-equal (list "authinfo may hold passwords, and is not read"
                                 "d/authinfo:1:secret two"
                                 "secret two\n"
                                 read
                                 "authinfo may hold passwords, and is not changed"
                                 "authinfo may hold passwords, and is not changed")
                           (worktree-test--use
                            id
                            '("read_file" (target . "authinfo"))
                            '("read_code" (query . "secret"))
                            '("read_file" (target . "d/authinfo"))
                            `("read_buffer" (target . ,name))
                            '("edit_file" (target . "authinfo") (old . "one") (new . "1"))
                            '("write_file" (target . "authinfo") (text . "mine\n")))
                           "no Tool works with the copy, and the other file is read")
             (let* ((inner (let ((default-directory tree))
                             (car (worktree-test--start (lambda () "Again")))))
                    (copy (concat emacs-as-harness-worktree-root inner "/link/authinfo")))
               (emacs-as-harness-stop-conversation inner)
               ; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule and Example 3
               (assert-equal (list "authinfo may hold passwords, and is not read"
                                   "authinfo may hold passwords, and is not changed")
                             (worktree-test--use
                              inner
                              '("read_file" (target . "authinfo"))
                              '("edit_file" (target . "authinfo") (old . "one") (new . "1")))
                             "nor with the copy in a Worktree of a Worktree")
               (assert-equal "secret one\n" (worktree-test--read copy) "which is unchanged"))
             ; BR-67: A Conversation with a Worktree works on the Worktree's files, Example 3
             (assert-equal "secret one\n" (worktree-test--read (concat tree "authinfo"))
                           "the copy is unchanged")
             (setq emacs-as-harness--conversations nil)
             (let ((other (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Look"))
                                    ((symbol-function 'emacs-as-harness--raw-api-request)
                                     (lambda (&rest _) #'ignore)))
                            (emacs-as-harness-start-conversation))))
               (emacs-as-harness-stop-conversation other)
               ; BR-67: A Conversation with a Worktree works on the Worktree's files, Rule
               (assert-equal (list read)
                             (worktree-test--use other `("read_buffer" (target . ,name)))
                             "the same where the copy's Conversation is not open")))
         (worktree-test--kill-under directory))))))

; BR-67: A Conversation with a Worktree works on the Worktree's files, Example 3
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
(deftest emacs-as-harness-a-password-file-named-by-a-link-is-kept-out ()
  (worktree-test--call
   (lambda (directory root)
     (worktree-test--write directory "outside" "made up 0\n")
     (make-symbolic-link (concat root "kept") (concat root "named"))
     (make-symbolic-link "plain" (concat root "alias"))
     (worktree-test--commit root "kept" "made up 1\n" "plain" "made up 2\n" "later" "made up 3\n")
     (let* ((auth-sources (mapcar (lambda (name) (concat root name)) '("named" "plain" "later")))
            (id (car (worktree-test--start (lambda () "Change it")))))
       (emacs-as-harness-stop-conversation id)
       (delete-file (concat root "later"))
       (make-symbolic-link (concat directory "outside") (concat root "later"))
       ; BR-67: A Conversation with a Worktree works on the Worktree's files, Example 3
       (assert-equal
        (mapcar (lambda (name) (format "%s may hold passwords, and is not read" name))
                '("kept" "alias" "later"))
        (worktree-test--use id
                            '("read_file" (target . "kept"))
                            '("read_file" (target . "alias"))
                            '("read_file" (target . "later")))
        "a link named, a link read, and a file that has become a link since")))))

; BR-76: Files are edited only in the Conversation's own Worktree, Rule and Examples 1, 2, 4, 6, 7, and 8
; BR-21: write_file writes a whole Worktree file, Example 2
; IO-100: Arguments and results of the editing Tools, Each field: target and error
; UC-90: Change a project in a Worktree, Extension 3a
(deftest emacs-as-harness-edits-stay-in-the-worktree ()
  (worktree-test--changing
   '("a" "a\n" "d/x" "a\n")
   (lambda (directory root id tree)
     (let ((outside (concat directory "outside/")))
       (worktree-test--write outside "f" "a\n")
       (worktree-test--write outside "hard" "a\n")
       (make-symbolic-link (concat outside "f") (concat tree "lf"))
       (make-symbolic-link outside (concat tree "ld"))
       (make-symbolic-link ".git" (concat tree "gl"))
       (make-symbolic-link "a" (concat tree "li"))
       ; BR-76: Files are edited only in the Conversation's own Worktree, Rule and Examples 6, 7, and 8
       (dolist (file '("lib/objects/o" "lib/refs/r" "mb/HEAD" "mb/refs/r" "rf/HEAD" "rf/objects/o"
                       "cs/OBJECTS/o" "cs/Refs/r" "all/HEAD" "all/objects/o" "all/refs/r"
                       "two/objects/o" "cd/commondir" "hc/HEAD"))
         (worktree-test--write tree file "a\n"))
       (make-symbolic-link "lib" (concat tree "tolib"))
       (make-directory (concat tree "hg"))
       (make-symbolic-link "hg" (concat tree ".hg"))
       (make-directory (concat tree "real/.hg") t)
       (make-symbolic-link "real/.hg" (concat tree "tohg"))
       (make-directory (concat tree "given"))
       (make-symbolic-link "../d" (concat tree "given/.git"))
       (add-name-to-file (concat outside "hard") (concat tree "hard"))
       (set-file-modes (concat tree "hard") #o755)
       (let ((before (list (worktree-test--files tree) (worktree-test--files outside)
                           (worktree-test--files root)))
             (table '(("../x" "%s is outside the Project")
                      ("d/../../x" "%s is outside the Project")
                      ("~/x" "%s is outside the Project")
                      ("lf" "%s is outside the Project")
                      ("ld/f" "%s is outside the Project")
                      (".git" "%s is Git's own, and is not changed")
                      (".GIT" "%s is Git's own, and is not changed")
                      ("d/.git/config" "%s is Git's own, and is not changed")
                      ("gl" "%s is Git's own, and is not changed")
                      (".git/../a" "%s is Git's own, and is not changed")
                      ("given/.git/x" "%s is Git's own, and is not changed")
                      (".hg/hgrc" "%s is Git's own, and is not changed")
                      (".Hg" "%s is Git's own, and is not changed")
                      ("lib/.hg/hgrc" "%s is Git's own, and is not changed")
                      ("tohg/hgrc" "%s is Git's own, and is not changed")
                      ("lib/HEAD" "%s is Git's own, and is not changed")
                      ("lib/head" "%s is Git's own, and is not changed")
                      ("tolib/HEAD" "%s is Git's own, and is not changed")
                      ("mb/objects/o" "%s is Git's own, and is not changed")
                      ("rf/refs/new/r" "%s is Git's own, and is not changed")
                      ("cs/Head" "%s is Git's own, and is not changed")
                      ("all/new" "%s is Git's own, and is not changed")
                      ("cd/HEAD" "%s is Git's own, and is not changed")
                      ("hc/COMMONDIR" "%s is Git's own, and is not changed")
                      ("x.gpg" "%s may hold passwords, and is not changed")
                      ("d" "%s is not a file")
                      ("new/" "%s is not a file"))))
         ; IO-100: Arguments and results of the editing Tools, Each field: error
         (assert-equal
          (cl-loop for (target words) in table
                   append (list (format words target) (format words target)))
          (apply #'worktree-test--use id
                 (cl-loop for (target) in table
                          append `(("edit_file" (target . ,target) (old . "a") (new . "b"))
                                   ("write_file" (target . ,target) (text . "b\n")))))
          "each is refused with its words")
         ; BR-76: Files are edited only in the Conversation's own Worktree, Rule
         (assert-equal before
                       (list (worktree-test--files tree) (worktree-test--files outside)
                             (worktree-test--files root))
                       "every file is as it was")
         ; BR-76: Files are edited only in the Conversation's own Worktree, Rule
         (assert-equal '(nil nil nil)
                       (mapcar #'file-exists-p (list (concat tree "x.gpg") (concat tree "d/.git")
                                                     (concat tree "new")))
                       "nothing is made")
         ; BR-76: Files are edited only in the Conversation's own Worktree, Rule
         (assert-equal '("two/HEAD2 is new, with 1 line" "two/x is new, with 1 line" "HEAD is new, with 1 line")
                       (worktree-test--use id '("write_file" (target . "two/HEAD2") (text . "b\n"))
                                           '("write_file" (target . "two/x") (text . "b\n"))
                                           '("write_file" (target . "HEAD") (text . "b\n")))
                       "what makes no repository below the root is written")
         ; BR-76: Files are edited only in the Conversation's own Worktree, Rule
         (worktree-test--use id '("write_file" (target . "hard") (text . "b\n")))
         (assert-equal '("b\n" "a\n")
                       (list (worktree-test--read (concat tree "hard"))
                             (worktree-test--read (concat outside "hard")))
                       "a file with another name outside is changed in the Worktree alone")
         ; BR-20: edit_file replaces text in a Worktree file, Example 1
         (assert-equal #o755 (file-modes (concat tree "hard")) "and keeps its mode")
         ; BR-76: Files are edited only in the Conversation's own Worktree, Example 1
         (worktree-test--use id '("edit_file" (target . "li") (old . "a") (new . "c")))
         (assert-equal '("c\n" "a")
                       (list (worktree-test--read (concat tree "a"))
                             (file-symlink-p (concat tree "li")))
                       "a link that stays inside is followed")
         ; BR-76: Files are edited only in the Conversation's own Worktree, Example 2
         (let ((decode (symbol-function 'emacs-as-harness--decode)))
           (cl-letf (((symbol-function 'emacs-as-harness--decode)
                      (lambda (bytes)
                        (rename-file (concat tree "d") (concat tree "moved"))
                        (make-symbolic-link outside (concat tree "d"))
                        (funcall decode bytes))))
             (worktree-test--write outside "x" "a\n")
             (assert-equal '("d/x is outside the Project")
                           (worktree-test--use
                            id '("edit_file" (target . "d/x") (old . "a") (new . "b")))
                           "a link made meanwhile is found")
             (assert-equal "a\n" (worktree-test--read (concat outside "x"))
                           "the file outside is unchanged")))))))) 

; UC-93: Merge a Worktree's changes into the project, Success guarantee
; IO-106: Tool interaction messages, Each field: message
(deftest emacs-as-harness-edit-stays-out-of-another-repository ()
  (worktree-test--call
   (lambda (_ root)
     (make-directory (concat root "lib/in") t)
     (worktree-test--git (concat root "lib/in/") "init" "-q")
     (worktree-test--commit (concat root "lib/in/") "v" "a\n")
     (worktree-test--commit root "a" "a\n")
     (let* ((id (car (worktree-test--start (lambda () "Change it"))))
            (tree (worktree-test--tree id))
            (targets '("lib/in/v" "lib/in/d/new" "link/new")))
       (emacs-as-harness-stop-conversation id)
       (make-symbolic-link "lib/in" (concat tree "link"))
       ; IO-106: Tool interaction messages, Each field: message
       (assert-equal
        (mapcan (lambda (target)
                  (let ((words (format "%s is in another repository, and is not changed" target)))
                    (list words words)))
                targets)
        (apply #'worktree-test--use id
               (cl-loop for target in targets
                        append `(("edit_file" (target . ,target) (old . "a") (new . "b"))
                                 ("write_file" (target . ,target) (text . "b\n")))))
        "a target below a commit of another repository is refused")
       ; UC-93: Merge a Worktree's changes into the project, Success guarantee
       (assert-equal nil (directory-files (concat tree "lib/in") nil
                                          directory-files-no-dot-files-regexp)
                     "nothing is written in its folder")
       (worktree-test--use id '("write_file" (target . "lib/inner") (text . "b\n")))
       ; IO-106: Tool interaction messages, Each field: message
       (assert-equal "b\n" (worktree-test--read (concat tree "lib/inner"))
                     "a file whose name only begins so is written")))))

; BR-20: edit_file replaces text in a Worktree file, Example 1
; BR-21: write_file writes a whole Worktree file, Rule
(deftest emacs-as-harness-edit-changes-nothing-else ()
  (worktree-test--changing
   '("a" "a\n")
   (lambda (_ _ id tree)
     (let ((table `(("crlf" "a\r\nb\r\nc\r\n" "a\nb" "x\r\ny" "x\r\ny\r\nc\r\n")
                    ("both" "a\r\nb\nc\n" "b" "x" "a\r\nx\nc\n")
                    ("bom" "\357\273\277a\nb\n" "b" "\303\251" "\357\273\277a\n\303\251\n")
                    ("latin1" "caf\351 x\n" "x" "\303\251" "caf\351 \351\n")
                    ("ascii" "a\nb\n" "b" "\303\251" "a\n\303\251\n")
                    ("ascii-crlf" "a\r\nb\r\n" "b" "\303\251" "a\r\n\303\251\r\n")
                    ("open" "a\nb" "a" "c" "c\nb")))
           (text (lambda (bytes) (decode-coding-string bytes 'utf-8-unix))))
       (dolist (row table)
         (worktree-test--bytes (concat tree (car row)) (encode-coding-string (nth 1 row) 'raw-text-unix)))
       (apply #'worktree-test--use id
              (mapcar (pcase-lambda (`(,name ,_ ,old ,new ,_))
                        `("edit_file" (target . ,name)
                          (old . ,(funcall text old)) (new . ,(funcall text new))))
                      table))
       ; BR-20: edit_file replaces text in a Worktree file, Example 1
       (assert-equal (mapcar (lambda (row) (list (car row) (nth 4 row))) table)
                     (mapcar (lambda (row)
                               (list (car row) (worktree-test--read (concat tree (car row)))))
                             table)
                     "the bytes are changed where the passage was, and nowhere else")
       (worktree-test--use id '("write_file" (target . "crlf") (text . "n\nm\n")))
       ; BR-21: write_file writes a whole Worktree file, Rule
       (assert-equal "n\r\nm\r\n" (worktree-test--read (concat tree "crlf"))
                     "write_file keeps the line ends"))
     (let ((table '(("latin" "caf\351 x\n" "x" "\342\206\222"
                     "latin is in iso-latin-1, which has no \342\206\222")
                    ("raw" "a\200 x\n" "x" "\303\251" "raw is in raw-text, which has no \303\251")
                    ("null" "a\0 x\n" "x" "y" "null is not text")
                    ("mule" "\216\241 x\n" "x" "y" "mule cannot be written back as it was")))
           (text (lambda (bytes) (decode-coding-string bytes 'utf-8-unix))))
       (dolist (row table)
         (worktree-test--bytes (concat tree (car row)) (encode-coding-string (nth 1 row) 'raw-text-unix)))
       ; BR-20: edit_file replaces text in a Worktree file, Example 1
       (assert-equal (mapcar (lambda (row) (funcall text (nth 4 row))) table)
                     (apply #'worktree-test--use id
                            (mapcar (pcase-lambda (`(,name ,_ ,old ,new ,_))
                                      `("edit_file" (target . ,name)
                                        (old . ,(funcall text old)) (new . ,(funcall text new))))
                                    table))
                     "each is refused")
       (assert-equal (mapcar (lambda (row) (nth 1 row)) table)
                     (mapcar (lambda (row) (worktree-test--read (concat tree (car row)))) table)
                     "and left byte for byte")))))

; BR-20: edit_file replaces text in a Worktree file, Rule and Example 2
; IO-106: Tool interaction messages, Each field: message
(deftest emacs-as-harness-edit-wants-one-passage ()
  (worktree-test--changing
   '("a" "one Two two\naaa\n")
   (lambda (_ _ id tree)
     ; BR-20: edit_file replaces text in a Worktree file, Example 2
     (assert-equal
      '("old is not in a; read the file again, and give the passage as it is there"
        "old is not in a; read the file again, and give the passage as it is there"
        "old is in a 2 times; give more of the text around it"
        "old is in a 2 times; give more of the text around it"
        "old is empty"
        "new is the same as old")
      (worktree-test--use id
                          '("edit_file" (target . "a") (old . "three") (new . "x"))
                          '("edit_file" (target . "a") (old . "TWO") (new . "x"))
                          '("edit_file" (target . "a") (old . "wo") (new . "x"))
                          '("edit_file" (target . "a") (old . "aa") (new . "x"))
                          '("edit_file" (target . "a") (old . "") (new . "x"))
                          '("edit_file" (target . "a") (old . "one") (new . "one")))
      "each says what is wrong")
     ; BR-20: edit_file replaces text in a Worktree file, Example 2
     (assert-equal "one Two two\naaa\n" (worktree-test--read (concat tree "a"))
                   "the file is unchanged")
     (cl-letf (((symbol-function 'emacs-as-harness-diff) #'ignore))
       ; IO-106: Tool interaction messages, Each field: message
       (assert-equal '("a is not changed: its change cannot be shown")
                     (worktree-test--use
                      id '("edit_file" (target . "a") (old . "one") (new . "1")))
                     "a change that cannot be shown is not made"))
     ; IO-100: Arguments and results of the editing Tools, Each field: content
     (assert-equal "one Two two\naaa\n" (worktree-test--read (concat tree "a"))
                   "the file is unchanged then too"))))

; BR-21: write_file writes a whole Worktree file, Rule and Example 1
; IO-100: Arguments and results of the editing Tools, Each field: content
(deftest emacs-as-harness-write-makes-the-file ()
  (worktree-test--changing
   '("tool" "#!/bin/sh\n")
   (lambda (_ _ id tree)
     (set-file-modes (concat tree "tool") #o755)
     (let* ((called nil)
            (file-name-handler-alist
             (cons (cons "special\\'" (lambda (&rest operation)
                                        (push (car operation) called)
                                        (error "handled")))
                   file-name-handler-alist)))
       ; IO-100: Arguments and results of the editing Tools, Each field: content
       (assert-equal '("n/o/special is new, with 2 lines"
                       "@@ -1 +1,2 @@\n #!/bin/sh\n+true\n"
                       "tool holds this text already")
                     (worktree-test--use
                      id
                      '("write_file" (target . "n/o/special") (text . "b\r\nc"))
                      '("write_file" (target . "tool") (text . "#!/bin/sh\ntrue\n"))
                      '("write_file" (target . "tool") (text . "#!/bin/sh\ntrue\n")))
                     "a new file, a changed one, and one unchanged")
       ; BR-76: Files are edited only in the Conversation's own Worktree, Rule
       (assert-equal nil called "no handler of the file's name is run"))
     ; BR-21: write_file writes a whole Worktree file, Example 1
     (assert-equal (list "b\nc" "#!/bin/sh\ntrue\n" #o755)
                   (list (worktree-test--read (concat tree "n/o/special"))
                         (worktree-test--read (concat tree "tool"))
                         (file-modes (concat tree "tool")))
                   "the files hold the text, and the mode is kept"))))

; BR-73: A Buffer that visits a file the model edits shows the new text, Rule and Examples 1 and 2
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
(deftest emacs-as-harness-edit-reaches-the-buffer ()
  (worktree-test--changing
   '("a.el" "(defun a ())\n(defun b ())\n")
   (lambda (directory _ id tree)
     (let ((buffer (find-file-noselect (concat tree "a.el")))
           (quiet nil))
       (unwind-protect
           (progn
             (with-current-buffer buffer
               (goto-char (point-min))
               (search-forward "(defun b"))
             (worktree-test--use id '("edit_file" (target . "a.el") (old . "(defun a ())")
                                      (new . "(defun a ())\n(defun aa ())")))
             ; BR-73: A Buffer that visits a file the model edits shows the new text, Example 1
             (with-current-buffer buffer
               (assert-equal '("(defun a ())\n(defun aa ())\n(defun b ())\n" "(defun b" nil)
                             (list (buffer-string)
                                   (buffer-substring (line-beginning-position) (point))
                                   (buffer-modified-p))
                             "the new text, point on the same words, not modified")
               (goto-char (point-max))
               (insert "typed\n"))
             ; BR-73: A Buffer that visits a file the model edits shows the new text, Example 2
             (assert-equal '("a.el has changes the user has not saved in Emacs"
                             "a.el has changes the user has not saved in Emacs")
                           (worktree-test--use
                            id
                            '("edit_file" (target . "a.el") (old . "aa") (new . "c"))
                            '("write_file" (target . "a.el") (text . "c\n")))
                           "neither Tool changes it")
             (assert-equal '("(defun a ())\n(defun aa ())\n(defun b ())\n"
                             "(defun a ())\n(defun aa ())\n(defun b ())\ntyped\n" t)
                           (list (worktree-test--read (concat tree "a.el"))
                                 (with-current-buffer buffer (buffer-string))
                                 (buffer-modified-p buffer))
                           "file and Buffer are as they were")
             (with-current-buffer buffer
               (revert-buffer t t t)
               (text-mode)
               (goto-char (point-min))
               (forward-line 1)
               (narrow-to-region (point) (line-beginning-position 2))
               (setq buffer-read-only t))
             (worktree-test--use id '("edit_file" (target . "a.el") (old . "(defun b ())")
                                      (new . "(defun bb ())")))
             (with-current-buffer buffer
               ; BR-73: A Buffer that visits a file the model edits shows the new text, Rule
               (assert-equal '("(defun aa ())\n" t text-mode
                               "(defun a ())\n(defun aa ())\n(defun bb ())\n")
                             (list (buffer-string) buffer-read-only major-mode
                                   (save-restriction (widen) (buffer-string)))
                             "narrowed and read-only as before, in its mode, with the new text")
               (widen)
               (setq buffer-read-only nil))
             (with-current-buffer buffer
               (set-buffer-modified-p nil)
               (add-hook 'after-revert-hook
                         (lambda () (setq quiet inhibit-interaction) (yes-or-no-p "Sure? ") (error "Hook"))
                         nil t))
             ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
             (assert-equal '("@@ -1 +1 @@\n-x\n+y\n")
                           (progn
                             (worktree-test--write tree "a.el" "x\n")
                             (worktree-test--use
                              id '("write_file" (target . "a.el") (text . "y\n"))))
                           "the edit stands where a hook asks or fails")
             ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
             (assert-equal t quiet "a question signals instead of asking"))
         (worktree-test--kill-under directory))))))

; UI-173: The view of one Conversation, case 4
; BR-73: A Buffer that visits a file the model edits shows the new text, Rule
(deftest emacs-as-harness-edit-is-not-cut-short-by-quitting ()
  (worktree-test--changing
   '("a" "a\n")
   (lambda (directory _ id tree)
     (let ((buffer (find-file-noselect (concat tree "a")))
           (write (symbol-function 'emacs-as-harness--write-bytes))
           (reverted nil))
       (unwind-protect
           (progn
             (with-current-buffer buffer
               (add-hook 'after-revert-hook
                         (lambda () (setq quit-flag t) (ignore (list 1)) (setq reverted t))
                         nil t))
             (cl-letf (((symbol-function 'emacs-as-harness--write-bytes)
                        (lambda (&rest arguments)
                          (apply write arguments)
                          (setq quit-flag t))))
               ; UI-173: The view of one Conversation, case 4
               (assert-equal '("@@ -1 +1 @@\n-a\n+b\n")
                             (worktree-test--use
                              id '("write_file" (target . "a") (text . "b\n")))
                             "a quit as it writes does not make the edit out unmade"))
             ; BR-73: A Buffer that visits a file the model edits shows the new text, Example 1
             (assert-equal '(t "b\n") (list reverted (with-current-buffer buffer (buffer-string)))
                           "the Buffer is reverted to its end"))
         (worktree-test--kill-under directory))))))

(require 'emacs-as-harness-views)
; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
(remove-hook 'emacs-as-harness-event-functions #'emacs-as-harness-views--follow)

(defun worktree-test--line (target type words)
  "The view's line of an edit_file of TARGET that a message of TYPE answers."
  (car (emacs-as-harness--shown-messages
        (list `((role . "assistant") (content . "")
                (tool_calls
                 . ,(vector (json-parse-string
                             (json-serialize
                              `((id . "c")
                                (function
                                 (name . "edit_file")
                                 (arguments . ,(format "{\"target\":\"%s\"}" target)))))))))
              `((role . "tool")
                (content . ,(json-serialize
                             (emacs-as-harness--tool-message type "edit_file" words))))))))

; UC-90: Change a project in a Worktree, Main success scenario step 3 and Minimal guarantee
; UI-173: The view of one Conversation, case 4
; IO-100: Arguments and results of the editing Tools, Each field: content
(deftest emacs-as-harness-view-shows-each-edit ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "a.el" "one\ntwo\n")
     (let* ((before (worktree-test--state root))
            (emacs-as-harness-views--views nil)
            (emacs-as-harness-event-functions (list #'emacs-as-harness-views--follow))
            (buffers (buffer-list))
            (lines '("edit_file a.el: +2 -1" "edit_file a.el, not changed" "write_file b.el: +3 -0"))
            (shown (lambda (id)
                     (seq-filter (lambda (line) (string-match-p "_file " line))
                                 (split-string
                                  (with-current-buffer
                                      (cdr (assoc id emacs-as-harness-views--views))
                                    (buffer-string))
                                  "\n")))))
       (unwind-protect
           (save-window-excursion
             (let ((id (car (worktree-test--start (lambda () "Change it")))))
               (emacs-as-harness-stop-conversation id)
               (let ((given (worktree-test--use
                             id
                             '("edit_file" (target . "a.el") (old . "two") (new . "2\n3"))
                             '("edit_file" (target . "a.el") (old . "four") (new . "4"))
                             '("write_file" (target . "b.el") (text . "a\nb\nc\n")))))
                 ; IO-100: Arguments and results of the editing Tools, Each field: content
                 (assert-equal "@@ -1,2 +1,3 @@\n one\n-two\n+2\n+3\n" (car given)
                               "the provider is sent the diff"))
               ; UI-173: The view of one Conversation, case 4
               (assert-equal lines (funcall shown id) "a line for each edit")
               ; UI-173: The view of one Conversation, case 13
               ; IO-106: Tool interaction messages, Each field: message
               (assert-equal
                '(:not-done "edit_file a.el, may have changed")
                (car (emacs-as-harness--shown-messages
                      (list (list '(role . "assistant") '(content . "")
                                  (cons 'tool_calls
                                        (vector (json-parse-string
                                                 "{\"id\":\"c\",\"function\":{\"name\":\"edit_file\",\"arguments\":\"{\\\"target\\\":\\\"a.el\\\"}\"}}"))))
                            '((role . "tool")
                              (content . "{\"type\":\"error\",\"operation\":\"edit_file\",\"message\":\"no result: the Tool call was interrupted, and may or may not have been carried out\"}")))))
                "an edit that may have been made is not said to be unmade")
               ; UI-173: The view of one Conversation, case 4
               (assert-equal
                ; IO-153: What an Extension can do with a Conversation, Each field: not-done
                '((:not-done "edit_file a.el, not changed") (:not-done "edit_file a.el, may have changed") "edit_file @@x: +2 -0")
                (list (worktree-test--line "a.el" 'refusal "this Conversation has no Worktree")
                      (worktree-test--line "a.el" 'error "no result in 300 seconds")
                      (worktree-test--line "@@x" 'result "@@x is new, with 2 lines"))
                "refused, out of time, and a new file whose name looks like a hunk")
               ; UC-90: Change a project in a Worktree, Minimal guarantee
               (assert-equal before (worktree-test--state root) "the Project is as it was")
               (let ((transcript (plist-get (emacs-as-harness-conversation id) :transcript)))
                 (kill-buffer (cdr (assoc id emacs-as-harness-views--views)))
                 (setq emacs-as-harness--conversations nil
                       emacs-as-harness-views--views nil)
                 (emacs-as-harness--resume transcript (emacs-as-harness--default-provider)))
               ; UI-173: The view of one Conversation, case 4
               (assert-equal lines (funcall shown id) "the same once resumed")))
         (dolist (buffer (seq-difference (buffer-list) buffers))
           (kill-buffer buffer)))))))

; UC-90: Change a project in a Worktree, Extension 2a
(deftest emacs-as-harness-a-cancel-keeps-a-transcript-with-a-message ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (let (id transcript)
       (worktree-test--start
        (lambda ()
          (setq transcript (car (directory-files emacs-as-harness-session-root t "\\`ses_"))
                id (file-name-base transcript))
          (let ((emacs-as-harness--conversations nil))
            (emacs-as-harness--resume transcript (emacs-as-harness--default-provider))
            (worktree-test--use id '("write_file" (target . "a") (text . "b\n")))
            (emacs-as-harness-stop-conversation id))
          ""))
       ; UC-90: Change a project in a Worktree, Extension 2a
       (assert-equal '(t "b\n" t)
                     (list (file-exists-p transcript)
                           (let ((file (concat (worktree-test--tree id) "a")))
                             (and (file-exists-p file) (worktree-test--read file)))
                           (not (equal "" (worktree-test--git root "branch" "--list"
                                                              (concat "harness/" id)))))
                     "the transcript, the Worktree's work, and its branch are kept")
     (worktree-test--start
      (lambda ()
        (setq transcript (car (cl-remove transcript
                                         (directory-files emacs-as-harness-session-root t "\\`ses_")
                                         :test #'equal))
              id (file-name-base transcript))
        (set-file-modes transcript 0)
        ""))
     (when (file-exists-p transcript)
       (set-file-modes transcript #o600))
     ; UC-90: Change a project in a Worktree, Extension 2a, "which holds no message"
     (assert-equal '(t t) (list (file-exists-p transcript)
                                (file-directory-p (worktree-test--tree id)))
                   "a transcript that cannot be read is kept, with the Worktree")))))

(defun worktree-test--quit-at-the-message (root)
  "Start a change of ROOT in an Emacs of its own, which ends at its first message."
  (with-temp-buffer
    (let* ((default-directory root)
           (status
            (apply #'call-process (expand-file-name invocation-name invocation-directory)
                   nil t nil "-Q" "--batch"
                   (append
                    (mapcan (lambda (directory) (list "-L" (expand-file-name directory)))
                            load-path)
                    (list "--eval"
                          (prin1-to-string
                           `(progn
                              (require 'emacs-as-harness)
                              (require 'cl-lib)
                              (setq emacs-as-harness-session-root ,emacs-as-harness-session-root
                                    emacs-as-harness-worktree-root ,emacs-as-harness-worktree-root
                                    emacs-as-harness-model "test-model")
                              (cl-letf (((symbol-function 'read-string)
                                         (lambda (&rest _) (kill-emacs 7))))
                                (emacs-as-harness-start-change)))))))))
      (assert-equal 7 status (format "Emacs ended as it asked: %s" (buffer-string))))))

; UC-90: Change a project in a Worktree, Extension 2b
; UC-109: Resume a conversation, Main success scenario and Extension 2c
; UI-181: The words that ask which Conversation to resume, its words and fifth example
; UI-178: The list of Conversations, case 2
; IO-133: The events an Extension can follow, Each field: type
(deftest emacs-as-harness-a-conversation-without-a-message-is-resumed ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "AGENTS.md" "Theirs.\n")
     (worktree-test--quit-at-the-message root)
     (emacs-as-harness--write-canonical-transcript "ses_bare" root)
     (let* ((events nil)
            (sent nil)
            (offered nil)
            (emacs-as-harness-views--views nil)
            (buffers (buffer-list))
            (emacs-as-harness-event-functions
             (list (lambda (event) (push (plist-get event :type) events))
                   #'emacs-as-harness-views--follow)))
       (unwind-protect
           (save-window-excursion
             (cl-letf (((symbol-function 'completing-read)
                        (lambda (_ names &rest _)
                          (setq offered (all-completions "" names))
                          (car offered))))
               (emacs-as-harness-resume-conversation))
             (let ((id (car (emacs-as-harness-conversations))))
               ; UI-181: The words that ask which Conversation to resume, fifth example
               (assert-equal
                t (and (= 1 (length offered))
                       (string-match-p (format "\\`no message yet ([-0-9]+ [:0-9]+, %s)\\'" id)
                                       (car offered))
                       t)
                (format "the one with a Worktree alone is offered: %S" offered))
               ; UC-109: Resume a conversation, Extension 2c
               (assert-equal 'waiting (plist-get (emacs-as-harness-conversation id) :status)
                             "it waits")
               ; UI-178: The list of Conversations, case 2
               (when (locate-library "etaf")
                 (require 'emacs-as-harness-list)
                 (assert-equal '(waiting "no message yet")
                               (seq-subseq (emacs-as-harness-list--row id) 2 4)
                               "the list says it has none"))
               (worktree-test--write (worktree-test--tree id) "AGENTS.md" "Ours.\n")
               (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                          (lambda (messages &rest _) (setq sent messages) #'ignore)))
                 (let ((write (symbol-function 'emacs-as-harness--write)))
                   (cl-letf (((symbol-function 'emacs-as-harness--write)
                              (lambda (conversation message)
                                (unless (equal (cdr (assq 'role message)) "user")
                                  (funcall write conversation message)))))
                     ; UC-109: Resume a conversation, Extension 2c
                     (assert-equal 'unwritten (emacs-as-harness-send-message id "Now")
                                   "the first message is not written")))
                 (with-current-buffer (cdr (assoc id emacs-as-harness-views--views))
                   (goto-char (point-max))
                   (insert "Now")
                   (emacs-as-harness-views-send)
                   ; UI-173: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
                   (assert-equal nil (emacs-as-harness-views--draft-p) "the field is emptied")))
               ; UC-109: Resume a conversation, Extension 2c
               (assert-equal '(((role . "system") (content . "Ours.\n"))
                               ((role . "user") (content . "Now")))
                             sent
                             "its first message goes with the Worktree's AGENTS.md")
               ; IO-133: The events an Extension can follow, Each field: type
               (assert-equal '(resumed unwritten started) (reverse events) "it is started")
               ; UI-70: The notice that a Conversation has its answer, or gets none
               (assert-equal (format "Now (%s)" id)
                             (buffer-name (cdr (assoc id emacs-as-harness-views--views)))
                             "the view is named after it")
               (emacs-as-harness-stop-conversation id)))
         (when (featurep 'emacs-as-harness-list)
           (remove-hook 'emacs-as-harness-event-functions #'emacs-as-harness-list--follow))
         (dolist (buffer (seq-difference (buffer-list) buffers))
           (when (buffer-live-p buffer)
             (with-current-buffer buffer (set-buffer-modified-p nil))
             (kill-buffer buffer))))))))

(defun worktree-test--root-of (command)
  "The root of the Project of the Conversation COMMAND starts where Emacs is."
  (let ((told nil))
    (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Look"))
              ((symbol-function 'emacs-as-harness--raw-api-request)
               (lambda (&rest _) #'ignore))
              ((symbol-function 'message)
               (lambda (format &rest arguments)
                 (when format (push (apply #'format format arguments) told))
                 nil)))
      (let ((id (call-interactively command)))
        (if id
            (plist-get (emacs-as-harness-conversation id) :root)
          (car told))))))

; BR-74: A file in a Worktree belongs to the Project the Worktree is of, Rule and Examples 1 and 2
; UC-109: Resume a conversation, Main success scenario step 1
(deftest emacs-as-harness-a-file-in-a-worktree-belongs-to-its-project ()
  (worktree-test--call
   (lambda (directory root)
     (worktree-test--commit root "sub/a.txt" "one\n")
     (let* ((id (car (worktree-test--start (lambda () "Change it"))))
            (tree (worktree-test--tree id))
            (offered nil))
       (emacs-as-harness-stop-conversation id)
       (make-symbolic-link (concat tree "sub") (concat directory "linked"))
       (setq emacs-as-harness--conversations nil)
       (dolist (place (list tree (concat tree "sub/") (concat directory "linked/")
                            (concat "/:" tree "sub/") (concat "/" tree "sub/")
                            (concat "/:" root) (concat "/:/:" root "sub/") (concat "/" root)))
         (let ((default-directory place))
           ; BR-74: A file in a Worktree belongs to the Project the Worktree is of, Example 2
           (assert-equal (list root root)
                         (list (worktree-test--root-of 'emacs-as-harness-start-conversation)
                               (worktree-test--root-of 'emacs-as-harness-start-change))
                         (concat "a new Conversation is for the Project, from " place))))
       ; BR-74: A file in a Worktree belongs to the Project the Worktree is of, Rule
       (let ((second (caar emacs-as-harness--conversations)))
         (emacs-as-harness-stop-conversation second)
         (setq emacs-as-harness--conversations nil)
         (let ((default-directory (concat (worktree-test--tree second) "sub/")))
           (cl-letf (((symbol-function 'completing-read)
                      (lambda (_ collection &rest _)
                        (setq offered (all-completions "" collection))
                        (signal 'quit nil))))
             (condition-case nil
                 (call-interactively 'emacs-as-harness-resume-conversation)
               (quit nil))))
         ; BR-74: A file in a Worktree belongs to the Project the Worktree is of, Example 1
         (assert-equal (list t t)
                       (mapcar (lambda (session)
                                 (and (seq-some (lambda (name) (string-search session name))
                                                offered)
                                      t))
                               (list id second))
                       "the Conversations of the Project are offered"))
       ; BR-74: A file in a Worktree belongs to the Project the Worktree is of, Rule
       (let ((default-directory (file-name-directory
                                 (directory-file-name tree))))
         (assert-equal t
                       (string-prefix-p "Not in a Project:"
                                        (worktree-test--root-of
                                         'emacs-as-harness-start-change))
                       "what is beside a Worktree is in none"))))))

(defun worktree-test--wait (predicate)
  "Wait until PREDICATE returns non-nil, for half a minute at most."
  (let ((deadline (+ (float-time) 30))
        (given nil))
    (while (and (not (setq given (funcall predicate)))
                (< (float-time) deadline))
      (accept-process-output nil 0.01))
    given))

(defun worktree-test--conversation (session-id)
  (cdr (assoc session-id emacs-as-harness--conversations)))

(defun worktree-test--status (session-id)
  (plist-get (emacs-as-harness-conversation session-id) :status))

(defun worktree-test--calls (names)
  "A Tool call for each of NAMES, with no arguments."
  (vconcat (mapcar (lambda (name)
                     (json-parse-string
                      (json-serialize
                       `((id . ,name)
                         (function (name . ,name) (arguments . "{}"))))))
                   names)))

(defun worktree-test--model (&rest responses)
  "A stand-in for the model provider that gives RESPONSES, each in turn.
A response is a text, a list of Tool names, each asked for with no
arguments, or a vector of a text and such names.  Where none is left, it answers \"done\"."
  (lambda (_messages answer &rest _)
    (let ((response (if responses (pop responses) "done")))
      (run-at-time 0 nil
                   (cond ((stringp response)
                          (lambda () (funcall answer response nil)))
                         ((vectorp response)
                          (lambda ()
                            (funcall answer (aref response 0)
                                     (worktree-test--calls (cdr (append response nil))))))
                         (t (lambda ()
                              (funcall answer nil (worktree-test--calls response)))))))
    #'ignore))

(defun worktree-test--answer (session-id &rest responses)
  "Send SESSION-ID a message, which RESPONSES answer, and wait for the answer."
  (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
             (apply #'worktree-test--model responses)))
    (assert-equal 'written (emacs-as-harness-send-message session-id "Go on"))
    (worktree-test--wait (lambda () (eq 'waiting (worktree-test--status session-id))))))

(defun worktree-test--open (project)
  "A Conversation in PROJECT that only reads, answered once."
  (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Look"))
            ((symbol-function 'emacs-as-harness--raw-api-request)
             (worktree-test--model)))
    (let ((session-id (emacs-as-harness--start-conversation project)))
      (worktree-test--wait (lambda () (eq 'waiting (worktree-test--status session-id))))
      session-id)))

(defun worktree-test--snapshot (session-id number)
  (format "refs/emacs-as-harness/%s/%d" session-id number))

(defun worktree-test--files-of (root revision)
  "Each file of REVISION in ROOT, with its text."
  (mapcar (lambda (name)
            (list name (worktree-test--git root "show" (concat revision ":" name))))
          (split-string (worktree-test--git root "ls-tree" "-r" "-z" "--name-only" revision)
                        "\0" t)))

(defun worktree-test--refs (root)
  (split-string (worktree-test--git root "for-each-ref" "--format=%(refname)"
                                    "refs/emacs-as-harness")
                "\n" t))

; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
; BR-18: Saving a Snapshot changes nothing the user has, Examples 1 and 2
; IO-25: Where a Snapshot is kept, Format, Each field, and Example
(deftest emacs-as-harness-answer-keeps-a-snapshot-of-the-files ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "changed" "0\n" "staged" "0\n" "deleted" "0\n"
                            "stashed" "0\n" ".gitignore" "ignored\n")
     (worktree-test--write root "stashed" "1\n")
     (worktree-test--git root "stash")
     (worktree-test--write root "changed" "1\n")
     (worktree-test--write root "staged" "1\n")
     (worktree-test--git root "add" "staged")
     (delete-file (concat root "deleted"))
     (worktree-test--write root "untracked" "1\n")
     (worktree-test--write root "ignored" "1\n")
     (let* ((head (worktree-test--git root "rev-parse" "HEAD"))
            (before (list (worktree-test--state root)
                          (worktree-test--git root "for-each-ref" "refs/heads")))
            (session-id (worktree-test--open root))
            (after (list (worktree-test--state root)
                         (worktree-test--git root "for-each-ref" "refs/heads"))))
       ; BR-18: Saving a Snapshot changes nothing the user has, Examples 1 and 2
       (assert-equal before after "the first answer changes nothing of the user's")
       (worktree-test--write root "changed" "2\n")
       (let ((before (worktree-test--state root)))
         (worktree-test--answer session-id)
         ; BR-18: Saving a Snapshot changes nothing the user has, Rule
         (assert-equal before (worktree-test--state root)
                       "nor does the second"))
       ; IO-25: Where a Snapshot is kept, Format and Each field: number
       (assert-equal (list (worktree-test--snapshot session-id 1)
                           (worktree-test--snapshot session-id 2))
                     (worktree-test--refs root)
                     "one ref for each answer")
       ; UL-18: Snapshot, definition
       (assert-equal '(((".gitignore" "ignored\n") ("changed" "1\n") ("staged" "1\n")
                        ("stashed" "0\n") ("untracked" "1\n"))
                       ((".gitignore" "ignored\n") ("changed" "2\n") ("staged" "1\n")
                        ("stashed" "0\n") ("untracked" "1\n")))
                     (mapcar (lambda (number)
                               (worktree-test--files-of
                                root (worktree-test--snapshot session-id number)))
                             '(1 2))
                     "each holds the files as they were at its answer")
       ; IO-25: Where a Snapshot is kept, the paragraph on the writer
       (assert-equal (list head head)
                     (mapcar (lambda (number)
                               (worktree-test--git
                                root "rev-parse"
                                (concat (worktree-test--snapshot session-id number) "^")))
                             '(1 2))
                     "over the commit checked out")))))

; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
; UL-18: Snapshot, definition
(deftest emacs-as-harness-a-snapshot-holds-the-model-s-edit ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "a" "old\n")
     (let* ((session-id (car (worktree-test--start (lambda () "Change it"))))
            (tree (worktree-test--tree session-id))
            (head (worktree-test--git tree "rev-parse" "HEAD")))
       (emacs-as-harness-stop-conversation session-id)
       (worktree-test--use session-id '("write_file" (target . "a") (text . "new\n")))
       ; UL-18: Snapshot, definition
       (assert-equal '(("a" "new\n"))
                     (worktree-test--files-of
                      root (worktree-test--snapshot session-id 1))
                     "the Snapshot has the edit")
       ; IO-25: Where a Snapshot is kept, the paragraph on the writer
       (assert-equal head
                     (worktree-test--git
                      root "rev-parse" (concat (worktree-test--snapshot session-id 1) "^"))
                     "over the commit of the Worktree")))))

; IO-138: Canonical transcript message encoding, Each field: snapshot
; UC-109: Resume a conversation, Main success scenario step 2
(deftest emacs-as-harness-the-transcript-names-the-snapshot ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (let* ((session-id (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Look"))
                                  ((symbol-function 'emacs-as-harness--raw-api-request)
                                   (worktree-test--model '("list_files") "seen")))
                          (let ((session-id (emacs-as-harness--start-conversation root)))
                            (worktree-test--wait
                             (lambda () (eq 'waiting (worktree-test--status session-id))))
                            session-id)))
            (transcript (plist-get (emacs-as-harness-conversation session-id) :transcript))
            (bodies nil))
       ; IO-138: Canonical transcript message encoding, second Example
       (assert-equal t (and (string-search
                             (emacs-as-harness-test--message
                              "assistant" "seen"
                              :snapshot (worktree-test--snapshot session-id 1))
                             (worktree-test--read transcript))
                            t)
                     "the answer names its ref, and a request to a Tool is no answer")
       (setq emacs-as-harness--conversations nil)
       (emacs-as-harness--resume transcript (emacs-as-harness--default-provider))
       (cl-letf (((symbol-function 'emacs-as-harness--ask-context-length) #'ignore)
                 ((symbol-function 'emacs-as-harness--http-request)
                  (lambda (_endpoint _path body _seconds give &rest _)
                    (push (decode-coding-string body 'utf-8) bodies)
                    (run-at-time 0 nil give
                                 "{\"choices\":[{\"message\":{\"role\":\"assistant\",\"content\":\"again\"}}]}")
                    #'ignore)))
         (assert-equal 'written (emacs-as-harness-send-message session-id "More"))
         (worktree-test--wait (lambda () (eq 'waiting (worktree-test--status session-id)))))
       ; IO-25: Where a Snapshot is kept, Each field: number
       (assert-equal (list (worktree-test--snapshot session-id 1)
                           (worktree-test--snapshot session-id 2))
                     (worktree-test--refs root)
                     "the answers of before count")
       ; IO-138: Canonical transcript message encoding, Each field: snapshot
       (assert-equal '(t nil)
                     (list (and (string-match-p "seen" (car bodies)) t)
                           (and (string-match-p "snapshot\\|refs/" (car bodies)) t))
                     "the provider is sent no Snapshot")))))

(defmacro worktree-test--with-answers (&rest body)
  "Run BODY with what the user is told and the events kept in `told' and `events'."
  (declare (indent 0))
  `(let ((told nil) (events nil))
     (let ((emacs-as-harness-event-functions
            (list (lambda (event) (push (plist-get event :type) events)))))
       (cl-letf (((symbol-function 'message)
                  (lambda (format &rest arguments)
                    (when format
                      (push (apply #'format-message format arguments) told))
                    nil)))
         ,@body))))

(defun worktree-test--left-over (temporary)
  "The processes of a Snapshot and the copies of an index that are left."
  (list (seq-filter (lambda (process)
                      (and (string-prefix-p "emacs-as-harness-snapshot" (process-name process))
                           (process-live-p process)))
                    (process-list))
        (directory-files temporary nil "\\`emacs-as-harness-index-")))

(defun worktree-test--slow (root command)
  "Have git add in ROOT run COMMAND on the new file slow.s."
  (worktree-test--git root "config" "filter.slow.clean" command)
  (worktree-test--git root "config" "filter.slow.required" "true")
  (worktree-test--write root ".gitattributes" "*.s filter=slow\n")
  (worktree-test--write root "slow.s" "a\n"))

(defun worktree-test--answered (session-id)
  "How the last answer of SESSION-ID was left: its status, and its transcript's end."
  (let ((transcript (worktree-test--read
                     (plist-get (emacs-as-harness-conversation session-id) :transcript))))
    (list (worktree-test--status session-id)
          (and (string-search (concat (emacs-as-harness-test--message "assistant" "done")
                                      "* Tool calls")
                              transcript)
               t)
          (car (last (plist-get (emacs-as-harness-conversation session-id) :shown))))))

(defun worktree-test--without (case root plain pid)
  "A Conversation that gets an answer without a Snapshot, by CASE."
  (if (eq case 'no-repository)
      (worktree-test--open plain)
    (worktree-test--slow root (if (eq case 'fails)
                                  "false"
                                (format "echo $$ >%s; exec sleep 30" pid)))
    (let ((emacs-as-harness--snapshot-seconds (if (eq case 'late) 0.5 30)))
      (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Look"))
                ((symbol-function 'emacs-as-harness--raw-api-request)
                 (worktree-test--model)))
        (let ((session-id (emacs-as-harness--start-conversation root)))
          (when (eq case 'stopped)
            (worktree-test--wait (lambda () (file-exists-p pid)))
            ; UI-177: The command that stops a Conversation
            (emacs-as-harness-stop-conversation session-id)
            ; UC-110: Get the model's answer in a Conversation, Extension 4a
            (assert-equal '(waiting t ("assistant" . "done"))
                          (worktree-test--answered session-id)
                          "C-c C-k adds the answer at once"))
          (worktree-test--wait
           (lambda () (eq 'waiting (worktree-test--status session-id))))
          session-id)))))

; UC-110: Get the model's answer in a Conversation, Extension 4a
(deftest emacs-as-harness-an-answer-is-had-without-a-snapshot ()
  (worktree-test--call
   (lambda (directory root)
     (worktree-test--commit root "a" "a\n")
     (let ((temporary-file-directory (concat directory "tmp/"))
           (plain (concat directory "plain/"))
           (pid (concat directory "pid")))
       (make-directory temporary-file-directory)
       (make-directory plain)
       (dolist (case '(no-repository fails late stopped))
         (worktree-test--with-answers
           (let ((session-id (worktree-test--without case root plain pid)))
             ; UC-110: Get the model's answer in a Conversation, Extension 4a
             (assert-equal '(waiting t ("assistant" . "done"))
                           (worktree-test--answered session-id)
                           (format "%s: shown, written, and waiting" case))
             ; UC-110: Get the model's answer in a Conversation, Extension 4a
             (assert-equal '(answered)
                           (seq-filter (lambda (event) (memq event '(answered stopped failed)))
                                       events)
                           (format "%s: answered, and not stopped" case))
             ; UC-110: Get the model's answer in a Conversation, Extension 4a
             (assert-equal nil (seq-filter (lambda (line)
                                             (string-match-p "Stopped\\|Snapshot\\|rror" line))
                                           told)
                           (format "%s: nothing is said of it" case))
             (assert-equal nil (worktree-test--refs root)
                           (format "%s: no ref" case))
             (assert-equal '(nil nil) (worktree-test--left-over temporary-file-directory)
                           (format "%s: no process and no copy of an index is left" case))
             (when (file-exists-p pid)
               (let ((left (string-to-number (worktree-test--read pid))))
                 (assert-equal t (worktree-test--wait
                                  (lambda () (not (process-attributes left))))
                               (format "%s: what git add ran is ended" case)))
               (delete-file pid)))))))))

; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
(deftest emacs-as-harness-an-answer-is-added-once-where-the-time-of-a-snapshot-then-passes ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (worktree-test--with-answers
       (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Look"))
                 ((symbol-function 'emacs-as-harness--raw-api-request)
                  (worktree-test--model)))
         (let* ((emacs-as-harness--snapshot-seconds 3)
                (session-id (emacs-as-harness--start-conversation root))
                (passed nil))
           (worktree-test--wait (lambda () (eq 'waiting (worktree-test--status session-id))))
           (run-at-time (1+ emacs-as-harness--snapshot-seconds) nil (lambda () (setq passed t)))
           (worktree-test--wait (lambda () passed))
           ; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
           (assert-equal (list t 1 (list (worktree-test--snapshot session-id 1)) '(answered))
                         (list passed
                               (1- (length (split-string
                                            (worktree-test--read
                                             (plist-get (emacs-as-harness-conversation session-id)
                                                        :transcript))
                                            ":role: assistant\n")))
                               (worktree-test--refs root)
                               (seq-filter (lambda (event) (memq event '(answered stopped failed)))
                                           events))
                         "the answer is added and told once, with its Snapshot")))))))

; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
(deftest emacs-as-harness-emacs-goes-on-while-a-snapshot-is-saved ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (worktree-test--slow root "sleep 1; cat")
     (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Look"))
               ((symbol-function 'emacs-as-harness--raw-api-request)
                (worktree-test--model)))
       (let* ((session-id (emacs-as-harness--start-conversation root))
              (meanwhile nil)
              (timer (run-at-time
                      0.3 nil
                      (lambda ()
                        (setq meanwhile
                              (list (worktree-test--status session-id)
                                    (emacs-as-harness-send-message session-id "More")
                                    (worktree-test--refs root)))))))
         (worktree-test--wait (lambda () (eq 'waiting (worktree-test--status session-id))))
         (cancel-timer timer)
         ; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
         (assert-equal '(running running nil) meanwhile
                       "a timer goes on, and nothing is sent in between")
         (assert-equal (list (worktree-test--snapshot session-id 1))
                       (worktree-test--refs root)
                       "and the Snapshot is saved"))))))

; UL-18: Snapshot, definition
; IO-93: Where a Worktree and its branch are, the paragraph on the writer
; UI-117: The reply where files are left out of a new Worktree, its words and Example
(deftest emacs-as-harness-a-new-large-file-is-left-out ()
  (worktree-test--call
   (lambda (_ root)
     (let ((large (make-string 200 ?x))
           (emacs-as-harness--large-file 100))
       (worktree-test--commit root "committed" large ".gitignore" "ignored\n")
       (worktree-test--write root "committed" (concat large "y"))
       (worktree-test--write root "staged" large)
       (worktree-test--git root "add" "staged")
       (worktree-test--write root "unstaged" large)
       (worktree-test--git root "add" "unstaged")
       (worktree-test--git root "commit" "-q" "-m" "u" "unstaged")
       (worktree-test--git root "rm" "-q" "--cached" "unstaged")
       (worktree-test--write root "d [x]/new *g ü" large)
       (worktree-test--write root "d [x]/new small" "s\n")
       (worktree-test--write root "other" large)
       (worktree-test--write root "ignored" large)
       (let ((kept '(".gitignore" "committed" "d [x]/new small" "staged" "unstaged"))
             (told nil))
         (cl-letf (((symbol-function 'message)
                    (lambda (format &rest arguments)
                      (when format
                        (push (apply #'format-message format arguments) told))
                      nil)))
           (let* ((given (cl-letf (((symbol-function 'read-string)
                                    (lambda (&rest _)
                                      (run-hooks 'minibuffer-setup-hook)
                                      (accept-process-output nil 0.05)
                                      (push "asked" told)
                                      "Change it"))
                                   ((symbol-function 'emacs-as-harness--raw-api-request)
                                    (worktree-test--model)))
                           (let ((session-id (emacs-as-harness--start-conversation root nil t)))
                             (worktree-test--wait
                              (lambda () (eq 'waiting (worktree-test--status session-id))))
                             session-id)))
                  (tree (worktree-test--tree given)))
             ; UI-117: The reply where files are left out of a new Worktree, its words and Example
             (assert-equal '("Left out of the Worktree, being over 50 MB: d [x]/new *g ü, other." "asked")
                           (seq-filter (lambda (line)
                                         (string-match-p "asked\\|Left out" line))
                                       (reverse told))
                           "told where the Worktree is made, and not at the answer")
             ; IO-93: Where a Worktree and its branch are, the paragraph on the writer
             (assert-equal kept
                           (mapcar #'car (worktree-test--files tree))
                           "the Worktree lacks the new large files")
             (setq told nil)
             (let ((plain (worktree-test--open root)))
               ; UL-18: Snapshot, definition
               (assert-equal kept
                             (split-string (worktree-test--git
                                            root "-c" "core.quotePath=false" "ls-tree" "-r" "-z" "--name-only"
                                            (worktree-test--snapshot plain 1))
                                           "\0" t)
                             "the Snapshot lacks them too"))
             ; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
             (assert-equal nil (seq-filter (lambda (line) (string-match-p "Left out" line)) told)
                           "a Snapshot says nothing of them"))))))))

(defun worktree-test--begin (command edit &rest responses)
  "Start a Conversation with COMMAND, which RESPONSES answer, and return its id.
EDIT, where given, is called with it before the answer."
  (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Change it"))
            ((symbol-function 'emacs-as-harness--raw-api-request)
             (apply #'worktree-test--model responses)))
    (let ((session-id (call-interactively command)))
      (when edit
        (funcall edit session-id))
      (worktree-test--wait (lambda () (eq 'waiting (worktree-test--status session-id))))
      session-id)))

(defun worktree-test--view-of (session-id)
  "The Buffer of the view of SESSION-ID."
  (cdr (assoc session-id emacs-as-harness-views--views)))

(defun worktree-test--fork (session-id &optional text skip)
  "Press C-c C-f in the view of SESSION-ID; return the fork's id and what is said.
Point is at the start of TEXT there, SKIP further on, or at the end.  The id is
nil where no Conversation is opened."
  (let ((before (length emacs-as-harness--conversations))
        (said nil))
    (select-window (display-buffer (worktree-test--view-of session-id)))
    (goto-char (point-max))
    (when text
      (goto-char (point-min))
      (search-forward text)
      (goto-char (+ (match-beginning 0) (or skip 0))))
    (set-window-point (selected-window) (point))
    ; UI-103: The command that forks a Conversation, "where C-c C-f runs it"
    (assert-equal 'emacs-as-harness-fork-conversation (key-binding (kbd "C-c C-f")))
    (cl-letf (((symbol-function 'message)
               (lambda (format &rest arguments)
                 (when format (push (apply #'format-message format arguments) said))
                 nil)))
      (views-test--press "C-c C-f"))
    (list (and (> (length emacs-as-harness--conversations) before)
               (car (car emacs-as-harness--conversations)))
          (reverse said))))

(defun worktree-test--review-files (session-id)
  "The files the review of SESSION-ID shows as changed."
  (review-test--review session-id)
  (buffer-local-value 'emacs-as-harness-review--files
                      (get-buffer (format "*review of %s*" session-id))))

(defun worktree-test--transcript (session-id)
  (decode-coding-string
   (worktree-test--read (emacs-as-harness--transcript-path session-id)) 'utf-8))

(defun worktree-test--drawer (&rest fields)
  "A drawer of FIELDS, each a name and a value."
  (concat ":PROPERTIES:\n"
          (mapconcat (lambda (field) (format ":%s: %s\n" (car field) (cadr field)))
                     (seq-partition fields 2) "")
          ":END:\n"))

(defun worktree-test--following (function)
  "Call FUNCTION as `review-test--call' does, the views following the events.
FUNCTION is called with the directory and the root; `worktree-test--events'
has the types of the events."
  (review-test--call
   (lambda (directory root)
     (setq worktree-test--events nil)
     (let ((emacs-as-harness-event-functions
            (list (lambda (event) (push (plist-get event :type) worktree-test--events))
                  #'emacs-as-harness-views--follow)))
       (funcall function directory root)))))

(defvar worktree-test--events nil)

(defun worktree-test--sent (messages)
  "MESSAGES as the model provider is sent them."
  (json-serialize (vconcat (mapcar #'emacs-as-harness--sent-message messages))))

(defun worktree-test--tree-state (tree)
  "What the Worktree TREE holds: status, index, commit, and files."
  (list (worktree-test--git tree "status" "--porcelain")
        (worktree-test--read
         (expand-file-name (string-trim (worktree-test--git tree "rev-parse" "--git-path" "index"))
                           tree))
        (worktree-test--git tree "rev-parse" "HEAD")
        (worktree-test--files tree)))

; UI-173: The view of one Conversation, case 14
(deftest emacs-as-harness-a-refusal-is-said-after-a-fork-and-a-resume ()
  (worktree-test--following
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (let* ((source (worktree-test--begin 'emacs-as-harness-start-change nil "one"))
            (lines (lambda (id)
                     (seq-filter (lambda (item)
                                   (string-match-p "set_variable" (format "%S" item)))
                                 (plist-get (emacs-as-harness-conversation id) :shown)))))
       (let ((pending (vector (json-parse-string
                               (json-serialize
                                '((id . "call_1")
                                  (function (name . "set_variable")
                                            (arguments . "{\"target\":\"fill-column\",\"value\":\"80\"}")))))))
             (asks nil))
         (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                    (lambda (_ answer &rest _)
                      (run-at-time 0 nil (lambda ()
                                           (if pending
                                               (funcall answer nil (prog1 pending (setq pending nil)))
                                             (funcall answer "two" nil))))
                      #'ignore)))
           (emacs-as-harness-send-message source "Set it")
           (worktree-test--wait
            (lambda () (setq asks (plist-get (emacs-as-harness-conversation source) :asks))))
           (emacs-as-harness-answer-change source asks nil)
           (worktree-test--wait (lambda () (eq 'waiting (worktree-test--status source))))))
       (let ((asked (funcall lines source))
             (fork (car (worktree-test--fork source)))
             (transcript (plist-get (emacs-as-harness-conversation source) :transcript)))
         (assert-equal
          '(:change "call_1" :line "set_variable fill-column in every Buffer without its own value: 70 → 80, refused")
          (car asked) "asked since Emacs was started, the change has its own line")
         (assert-equal '((:not-done "set_variable fill-column, refused"))
                       (funcall lines fork) "in the fork")
         (setq emacs-as-harness--conversations nil
               emacs-as-harness-views--views nil)
         (emacs-as-harness--resume transcript (emacs-as-harness--default-provider))
         (assert-equal '((:not-done "set_variable fill-column, refused"))
                       (funcall lines source) "once resumed"))))))

; IO-146: OpenAI-style raw API interaction messages, Each field: reasoning_content, "kept and shown, and never sent"
; IO-138: Canonical transcript message encoding, the paragraph on the writer, "takes the thinking over with the messages"
(deftest emacs-as-harness-a-resume-and-a-fork-keep-thinking-and-do-not-send-it ()
  (worktree-test--following
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (let ((bodies nil)
           (first t))
       (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Change it"))
                 ((symbol-function 'emacs-as-harness--http-request)
                  (lambda (_ path body _ callback &rest _)
                    (when (equal path "/chat/completions")
                      (push (decode-coding-string body 'utf-8) bodies)
                      (run-at-time
                       0 nil callback
                       (encode-coding-string
                        (format "{\"choices\":[{\"message\":{\"role\":\"assistant\",\"content\":\"ok\"%s}}]}"
                                (if first ",\"reasoning_content\":\"word-kept\"" ""))
                        'utf-8))
                      (setq first nil))
                    #'ignore)))
         (let* ((source (call-interactively 'emacs-as-harness-start-change))
                (wait (lambda (id)
                        (worktree-test--wait
                         (lambda () (eq 'waiting (worktree-test--status id))))))
                (thinking (lambda (id)
                            (seq-filter
                             (lambda (item) (eq (car-safe item) :thinking))
                             (plist-get (emacs-as-harness-conversation id) :shown))))
                (sends (lambda (id)
                         (setq bodies nil)
                         (emacs-as-harness-send-message id "Go on")
                         (funcall wait id)
                         (list (length bodies)
                               (and (string-match-p "word-kept\\|reasoning\\|thinking"
                                                    (car bodies))
                                    t))))
                (kept '((:thinking "word-kept"))))
           (funcall wait source)
           (let ((transcript (plist-get (emacs-as-harness-conversation source) :transcript)))
             (setq emacs-as-harness--conversations nil
                   emacs-as-harness-views--views nil)
             (emacs-as-harness--resume transcript (emacs-as-harness--default-provider)))
           (assert-equal kept (funcall thinking source) "shown once resumed")
           (assert-equal '(1 nil) (funcall sends source) "not sent once resumed")
           (let ((fork (car (worktree-test--fork source))))
             (assert-equal kept (funcall thinking fork) "shown in the fork")
             (assert-equal t (and (string-search "\n*** Thinking\n:PROPERTIES:\n:VISIBILITY: folded\n:END:\n#+begin_example\nword-kept\n#+end_example\n"
                                                 (worktree-test--transcript fork))
                                  t)
                           "in the fork's transcript")
             (assert-equal '(1 nil) (funcall sends fork) "not sent from the fork"))))))))

; IO-25: Where a Snapshot is kept, Each field: number
; IO-27: Canonical transcript fork encoding, Each field: source_answer
; UI-103: The command that forks a Conversation, "at the last answer where point is on none"
; UI-143: The reply where a Conversation cannot be forked, its words
; BR-87: A model's message counts only once it is whole, Rule
(deftest emacs-as-harness-a-message-cut-off-is-no-answer-to-fork-at ()
  (worktree-test--following
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (let* ((cut (lambda (id)
                   (emacs-as-harness--add
                    (cdr (assoc id emacs-as-harness--conversations))
                    (copy-tree '((role . "user") (content . "Go on")))
                    (copy-tree '((role . "assistant") (content . "part") (cut_off . t))))
                   (emacs-as-harness-views--follow (list :session-id id :type 'message))))
            (source (worktree-test--begin 'emacs-as-harness-start-change nil "one"))
            (alone (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Change it"))
                             ((symbol-function 'emacs-as-harness--raw-api-request)
                              (lambda (&rest _) #'ignore)))
                     (call-interactively 'emacs-as-harness-start-change))))
       (emacs-as-harness-stop-conversation alone)
       (funcall cut alone)
       (assert-equal '(nil ("Cannot fork here: there is no answer yet."))
                     (worktree-test--fork alone "part")
                     "nothing but a message cut off came")
       (funcall cut source)
       (worktree-test--answer source "two")
       (assert-equal (format "refs/emacs-as-harness/%s/2" source)
                     (cdr (assq 'snapshot
                                (car (last (emacs-as-harness--conversation-messages
                                            (cdr (assoc source emacs-as-harness--conversations)))))))
                     "the message cut off has no number")
       (let* ((fork (car (worktree-test--fork source "part")))
              (transcript (and fork (worktree-test--transcript fork))))
         (assert-equal '(t t t)
                       (mapcar (lambda (text) (and transcript (string-search text transcript) t))
                               (list (emacs-as-harness-test--message
                                      "assistant" "part" :cut-off t)
                                     ":END:\n#+begin_example\ntwo\n#+end_example\n"
                                     ":source_answer: 2\n"))
                       "a fork at it is made at the last answer, and has the message"))))))

; UC-97: Fork a conversation with its files, Main success scenario and Minimal guarantee
; IO-27: Canonical transcript fork encoding, Format and Example
; BR-83: The default provider answers unless the user chooses another, Example 6
(deftest emacs-as-harness-a-fork-goes-on-from-an-answer-with-its-files ()
  (worktree-test--following
   (lambda (_ root)
     (worktree-test--commit root "changed" "0\n" "deleted" "0\n" "users" "0\n")
     (worktree-test--write root "users" "the user's\n")
     (let* ((emacs-as-harness-providers
             '(("local" :endpoint "http://127.0.0.1:9/v1" :model "m")))
            (emacs-as-harness-model nil)
            (source (cl-letf (((symbol-function 'completing-read) (lambda (&rest _) "local")))
                      (worktree-test--begin
                       'emacs-as-harness-start-change
                       (lambda (id)
                         (worktree-test--write (worktree-test--tree id) "changed" "1\n"))
                       "one")))
            (tree (worktree-test--tree source)))
       (worktree-test--write tree "new" "2\n")
       (worktree-test--answer source '("none") "two")
       (delete-file (concat tree "deleted"))
       (worktree-test--write tree "changed" "3\n")
       (worktree-test--answer source "three")
       (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                  (lambda (&rest _) #'ignore)))
         (emacs-as-harness-send-message source "More"))
       (let* ((project (worktree-test--state root))
              (before (list (worktree-test--transcript source)
                            (worktree-test--tree-state tree)
                            (worktree-test--git root "rev-parse"
                                                (concat "refs/heads/harness/" source)))))
         (setq worktree-test--events nil)
         (pcase-let* ((`(,fork ,said) (worktree-test--fork source "two"))
                      (copy (and fork (worktree-test--tree fork))))
           ; UC-97: Fork a conversation with its files, Success guarantee
           (assert-equal '(("changed" "1\n") ("deleted" "0\n") ("new" "2\n")
                           ("users" "the user's\n"))
                         (mapcar (lambda (file) (list (car file) (cadr file)))
                                 (worktree-test--files copy))
                         "the files are those of the second answer")
           ; IO-27: Canonical transcript fork encoding, Format and Each field
           (assert-equal
            (emacs-as-harness-test--transcript
             root "local"
             (concat
              (emacs-as-harness-test--message "user" "Change it")
              (emacs-as-harness-test--message
               "assistant" "one" :snapshot (worktree-test--snapshot source 1))
              (emacs-as-harness-test--message "user" "Go on")
              (emacs-as-harness-test--message
               "assistant" nil :calls
               "[{\"id\":\"none\",\"function\":{\"name\":\"none\",\"arguments\":\"{}\"}}]")
              (emacs-as-harness-test--message
               "assistant" "two" :snapshot (worktree-test--snapshot source 2)))
             (concat
              "** Request\n"
              (worktree-test--drawer
               "tool_call_id" "none" "message"
               "{\"type\":\"request\",\"operation\":\"none\",\"arguments\":{}}")
              "** Refusal\n"
              (worktree-test--drawer
               "tool_call_id" "none" "message"
               "{\"type\":\"refusal\",\"operation\":\"none\",\"reason\":\"operation not declared\"}"))
             nil
             (worktree-test--drawer "source_session_id" source "source_answer" "2"))
            (worktree-test--transcript fork)
            "the whole transcript")
           ; UC-97: Fork a conversation with its files, Main success scenario step 4
           (assert-equal (list 'waiting (worktree-test--view-of fork) nil)
                         (list (worktree-test--status fork)
                               (window-buffer)
                               said)
                         "the fork is opened, waits, and nothing is said")
           ; IO-93: Where a Worktree and its branch are, the paragraph on the writer
           (assert-equal '("changed" "new") (worktree-test--review-files fork)
                         "the review has the model's edits, and not the user's change")
           ; IO-133: The events an Extension can follow, Each field: type
           (assert-equal '(forked)
                         (seq-filter (lambda (type) (memq type '(forked resumed started)))
                                     worktree-test--events)
                         "it is told of as forked")
           ; BR-83: The default provider answers unless the user chooses another, Example 6
           (assert-equal (emacs-as-harness--conversation-provider
                          (worktree-test--conversation source))
                         (emacs-as-harness--conversation-provider
                          (worktree-test--conversation fork))
                         "the source's provider answers")
           (let ((had (seq-take (emacs-as-harness--conversation-messages
                                 (worktree-test--conversation source))
                                6))
                 (sent (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                                  (lambda (messages answer &rest _)
                                    (funcall answer "stop here" nil)
                                    (setq worktree-test--events messages)
                                    #'ignore)))
                         (emacs-as-harness-send-message fork "In the fork")
                         worktree-test--events)))
             ; UC-97: Fork a conversation with its files, Main success scenario step 3
             (assert-equal (worktree-test--sent
                          (append had '(((role . "user") (content . "In the fork")))))
                         (worktree-test--sent (seq-take sent 7))
                         "the provider is sent the messages up to there"))
           (worktree-test--wait (lambda () (eq 'waiting (worktree-test--status fork))))
           (worktree-test--use fork '("write_file" (target . "new") (text . "fork\n")))
           ; UC-97: Fork a conversation with its files, Minimal guarantee
           (assert-equal '("fork\n" "2\n")
                         (list (worktree-test--read (concat copy "new"))
                               (worktree-test--read (concat tree "new")))
                         "an edit changes the fork's file alone")
           ; UC-97: Fork a conversation with its files, Minimal guarantee
           (assert-equal before
                         (list (worktree-test--transcript source)
                               (worktree-test--tree-state tree)
                               (worktree-test--git root "rev-parse"
                                                   (concat "refs/heads/harness/" source)))
                         "the source is as before")
           (assert-equal project (worktree-test--state root)
                         "the Project is as before")))))))

; UI-103: The command that forks a Conversation, "at the answer at point, or at the last answer where point is on none"
(deftest emacs-as-harness-a-fork-is-made-at-the-answer-at-point ()
  (worktree-test--following
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (let ((source (worktree-test--begin 'emacs-as-harness-start-conversation nil "one")))
       (worktree-test--answer source ["looking" "none"] "two")
       (worktree-test--answer source "three")
       ; UI-103: The command that forks a Conversation, its words
       (assert-equal
        '(("on the role of the first answer" 1) ("in its text" 1)
          ("in the text of the second" 2) ("on a user message" 3)
          ("on a Tool's line" 3) ("on text that came with a Tool request" 3)
          ("in the field" 3))
        (mapcar (pcase-lambda (`(,name ,text ,skip))
                  (pcase-let ((`(,fork ,_) (worktree-test--fork source text skip)))
                    (list name (and fork (cdr (emacs-as-harness--conversation-fork
                                               (worktree-test--conversation fork)))))))
                '(("on the role of the first answer" "assistant\none" 0)
                  ("in its text" "one" 1)
                  ("in the text of the second" "two" 1)
                  ("on a user message" "Go on" 1)
                  ; UI-173: The view of one Conversation, case 12
                  ("on a Tool's line" "\n\"none" 2)
                  ("on text that came with a Tool request" "looking" 1)
                  ("in the field" nil nil)))
        "the answer forked at")))))

(defun worktree-test--begins-with (root fork)
  "What the fork FORK of the Project at ROOT begins with, and its review's files."
  (list (worktree-test--review-files fork)
        (mapcar #'car (worktree-test--files (worktree-test--tree fork)))))

; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Rule and Example 6
; UL-18: Snapshot, definition
; UC-97: Fork a conversation with its files, Main success scenario step 2
(deftest emacs-as-harness-a-fork-keeps-the-tracked-files-named-as-emacs-s-own ()
  (worktree-test--following
   (lambda (_ root)
     (review-test--name-the-user root)
     (worktree-test--commit root "a" "0\n")
     (let* ((source (worktree-test--begin
                     'emacs-as-harness-start-change
                     (lambda (id)
                       (let ((tree (worktree-test--tree id)))
                         (worktree-test--write tree "#notes#" "n\n")
                         (make-symbolic-link "u@h.invalid:1" (concat tree ".#link"))
                         (worktree-test--git tree "add" "-f" "#notes#" ".#link")))
                     "one"))
            (fork (car (worktree-test--fork source "one"))))
       (worktree-test--write (worktree-test--tree fork) "#other#" "o\n")
       (let ((header (car (split-string (review-test--review fork) "\n\n"))))
         ; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Rule and Example 6
         (assert-equal '(("2 files changed for main — C-c C-c merge, C-c C-k comment"
                          "Left out, being auto-save files of Emacs: #other#")
                         ("#notes#" ".#link"))
                       (list (split-string header "\n" t) (worktree-test--review-files fork))
                       "the tracked two are new in the fork, and its own auto-save file is left out"))
       (review-test--press-merge fork)
       ; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Rule
       (assert-equal '("#notes#" ".#link")
                     (split-string (worktree-test--git root "show" "--name-only" "--format=" "HEAD")
                                   "\n" t)
                     "the Project's commit has both, and not the auto-save file")))))

; IO-93: Where a Worktree and its branch are, the paragraph on the writer
; UC-97: Fork a conversation with its files, Success guarantee
(deftest emacs-as-harness-a-fork-begins-with-what-its-source-had-not-merged ()
  (worktree-test--following
   (lambda (_ root)
     (review-test--name-the-user root)
     (worktree-test--commit root "a" "0\n" "b" "0\n")
     (worktree-test--write root "a" "user\n")
     (let* ((source (worktree-test--begin 'emacs-as-harness-start-conversation nil "one"))
            (fork (car (worktree-test--fork source))))
       ; IO-93: Where a Worktree and its branch are, the paragraph on the writer
       (assert-equal '(nil ("a" "b")) (worktree-test--begins-with root fork)
                     "a source that only reads: no changes yet")
       (assert-equal "user\n"
                     (worktree-test--read (concat (worktree-test--tree fork) "a"))
                     "and the user's uncommitted change is there"))
     (worktree-test--git root "checkout" "-q" "a")
     (let* ((source (worktree-test--begin
                     'emacs-as-harness-start-change
                     (lambda (id) (worktree-test--write (worktree-test--tree id) "a" "1\n"))
                     "one"))
            (first (car (worktree-test--fork source))))
       (review-test--review source)
       (review-test--press-merge source)
       (assert-equal "1\n" (worktree-test--read (concat root "a")) "the merge is made")
       (worktree-test--write (worktree-test--tree source) "b" "2\n")
       (worktree-test--answer source "two")
       (dolist (message '("a source merged since: what it had not merged at the answer"
                          "the same once the source's Worktree is removed"))
         ; UC-97: Fork a conversation with its files, Success guarantee
         ; IO-93: Where a Worktree and its branch are, the paragraph on the writer
         (assert-equal '(("a") ("b"))
                       (list (worktree-test--review-files
                              (car (worktree-test--fork source "one")))
                             (worktree-test--review-files
                              (car (worktree-test--fork source "two"))))
                       message)
         (when (file-exists-p (worktree-test--tree source))
           (assert-equal '("Worktree removed.") (car (review-test--remove source))
                         "the source's Worktree is removed")))
       (worktree-test--write (worktree-test--tree first) "new" "f\n")
       (worktree-test--answer first "in the fork")
       (let ((again (car (worktree-test--fork first "one"))))
         ; IO-93: Where a Worktree and its branch are, the paragraph on the writer
         (assert-equal (list '("a") '("a" "b") (cons first 1))
                       (append (worktree-test--begins-with root again)
                               (list (emacs-as-harness--conversation-fork
                                      (worktree-test--conversation again))))
                       "a fork of a fork, at an answer of its source")))))
  (worktree-test--following
   (lambda (_ root)
     (worktree-test--write root "a" "0\n")
     (let ((source (worktree-test--begin 'emacs-as-harness-start-conversation nil "one")))
       (assert-equal '(nil ("a"))
                     (worktree-test--begins-with root (car (worktree-test--fork source)))
                     "a Project without a commit, a source that reads"))
     (let ((source (worktree-test--begin
                    'emacs-as-harness-start-change
                    (lambda (id) (worktree-test--write (worktree-test--tree id) "b" "1\n"))
                    "one")))
       ; IO-93: Where a Worktree and its branch are, the paragraph on the writer
       (assert-equal '(("b") ("a" "b"))
                     (worktree-test--begins-with root (car (worktree-test--fork source)))
                     "a Project without a commit, a source that edits"))))
  (worktree-test--following
   (lambda (_ root)
     (worktree-test--commit root "in/a" "0\n" "out/b" "0\n")
     (worktree-test--git root "sparse-checkout" "set" "in")
     (let* ((source (worktree-test--begin
                     'emacs-as-harness-start-change
                     (lambda (id)
                       (worktree-test--write (worktree-test--tree id) "out/b" "1\n")
                       (worktree-test--write (worktree-test--tree id) "out/new" "1\n"))
                     "one"))
            (fork (car (worktree-test--fork source))))
       ; UC-97: Fork a conversation with its files, Success guarantee
       (assert-equal '(("out/b" "out/new") "1\n" "1\n")
                     (list (worktree-test--review-files fork)
                           (worktree-test--read (concat (worktree-test--tree fork) "out/b"))
                           (worktree-test--read (concat (worktree-test--tree fork) "out/new")))
                     "a sparse checkout: what was written outside its folders is there"))))
  (worktree-test--following
   (lambda (_ root)
     (review-test--name-the-user root)
     (worktree-test--commit root "a" "0\n")
     (let ((tree (worktree-test--tree
                  (worktree-test--begin
                   'emacs-as-harness-start-change
                   (lambda (id) (worktree-test--write (worktree-test--tree id) "a" "1\n"))
                   "one"))))
       (worktree-test--git tree "checkout" "-q" "-b" "mine")
       (worktree-test--git tree "commit" "-q" "-a" "-m" "mine"))
     (worktree-test--git root "merge" "-q" "mine")
     (let ((source (worktree-test--begin 'emacs-as-harness-start-conversation nil "one")))
       ; IO-93: Where a Worktree and its branch are, the paragraph on the writer
       (assert-equal '(nil ("a"))
                     (worktree-test--begins-with root (car (worktree-test--fork source)))
                     "what the user took into the Project themselves is no change")))))

; IO-93: Where a Worktree and its branch are, the paragraph on the writer
; UC-97: Fork a conversation with its files, Success guarantee
(deftest emacs-as-harness-a-fork-after-removal-is-not-misled-by-a-branch-made-there ()
  (worktree-test--following
   (lambda (_ root)
     (worktree-test--commit root "a" "0\n")
     (let* ((source (worktree-test--begin
                     'emacs-as-harness-start-change
                     (lambda (id) (worktree-test--write (worktree-test--tree id) "a" "1\n"))
                     "one")))
       (worktree-test--git (worktree-test--tree source) "branch" "mine")
       (review-test--remove source)
       ; IO-93: Where a Worktree and its branch are, the paragraph on the writer
       (assert-equal '("a")
                     (worktree-test--review-files (car (worktree-test--fork source)))
                     "the fork shows what its source had not merged")))))

; UL-18: Snapshot, definition
; UC-97: Fork a conversation with its files, Success guarantee
; UI-182: The review of a Worktree's changes, cases 3 and 8
(deftest emacs-as-harness-a-fork-leaves-out-what-comes-to-be-left-out ()
  (worktree-test--following
   (lambda (_ root)
     (worktree-test--commit root "a" "0\n")
     (let* ((emacs-as-harness--large-file 100)
            (source (worktree-test--begin
                     'emacs-as-harness-start-change
                     (lambda (id)
                       (dolist (name '("b" "big" "build.log"))
                         (worktree-test--write (worktree-test--tree id) name "1\n")))
                     "one"))
            (fork (car (worktree-test--fork source))))
       (worktree-test--write (worktree-test--tree fork) ".gitignore" "*.log\n")
       (worktree-test--write (worktree-test--tree fork) "big" (make-string 200 ?x))
       ; UI-182: The review of a Worktree's changes, cases 3 and 8
       (assert-equal '(".gitignore" "b")
                     (worktree-test--review-files fork)
                     "a new file now ignored, or now too large, is not in the review")
       (worktree-test--answer fork "two")
       ; UL-18: Snapshot, definition
       (assert-equal '(".gitignore" "a" "b")
                     (worktree-test--names root (worktree-test--snapshot fork 2))
                     "nor in the fork's Snapshot")))))

(defun worktree-test--traces (root)
  "What a fork would leave: transcripts, Worktrees, branches, and Conversations."
  (list (directory-files emacs-as-harness-session-root nil "\\.org")
        (and (file-directory-p emacs-as-harness-worktree-root)
             (directory-files emacs-as-harness-worktree-root nil "\\`ses_"))
        (worktree-test--git root "for-each-ref" "refs/heads")
        (length emacs-as-harness--conversations)))

(defun worktree-test--refused (directory root case)
  "What is said of a fork refused by CASE, and whether nothing is left of it."
  (let ((source
         (pcase case
           ('no-snapshot
            (cl-letf (((symbol-function 'emacs-as-harness--save-snapshot)
                       (lambda (_ _ give) (funcall give nil) nil)))
              (worktree-test--begin 'emacs-as-harness-start-conversation nil "one")))
           ('no-answer
            (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Look"))
                      ((symbol-function 'emacs-as-harness--raw-api-request)
                       (lambda (&rest _) #'ignore)))
              (call-interactively 'emacs-as-harness-start-conversation)))
           (_ (worktree-test--begin 'emacs-as-harness-start-conversation nil "one")))))
    (pcase case
      ('ref-gone
       (worktree-test--git root "update-ref" "-d" (worktree-test--snapshot source 1)))
      ('not-the-harness-s
       (let ((answer (car (last (emacs-as-harness--conversation-messages
                                 (worktree-test--conversation source))))))
         (setcdr (assq 'snapshot answer) "refs/heads/main")))
      ('read-tree-fails
       (let ((id (string-trim (worktree-test--git root "hash-object" "untracked"))))
         (delete-file (format "%s.git/objects/%s/%s" root (substring id 0 2) (substring id 2))))))
    (let* ((before (worktree-test--traces root))
           (replace (symbol-function 'emacs-as-harness--replace-file))
           (git (symbol-function 'emacs-as-harness--git))
           (said
            (let ((emacs-as-harness-worktree-root
                   (pcase case
                     ('in-the-project (concat root "w/"))
                     ('no-directory (concat directory "file/"))
                     (_ emacs-as-harness-worktree-root))))
              (cl-letf (((symbol-function 'emacs-as-harness--write-canonical-transcript)
                         (if (eq case 'no-transcript)
                             (lambda (&rest _) (signal 'file-error '("no")))
                           (symbol-function 'emacs-as-harness--write-canonical-transcript)))
                        ((symbol-function 'emacs-as-harness--replace-file)
                         (lambda (path)
                           (if (eq case 'second-write)
                               (signal 'file-error '("no"))
                             (funcall replace path))))
                        ((symbol-function 'emacs-as-harness--git)
                         (lambda (root environment &rest arguments)
                           (if (and (eq case 'quit) (member "read-tree" arguments))
                               (signal 'quit nil)
                             (apply git root environment arguments)))))
                (condition-case nil
                    (cadr (worktree-test--fork source))
                  (quit 'quit))))))
      (list case
            (if (consp said)
                (mapcar (lambda (line)
                          (replace-regexp-in-string
                           "ses_[[:alnum:]]+\\.org" "ID.org" line))
                        said)
              said)
            (equal before (worktree-test--traces root))))))

; UC-97: Fork a conversation with its files, Extensions 1a, 2a, and 2b
; UI-143: The reply where a Conversation cannot be forked, cases 1 to 4
(deftest emacs-as-harness-a-fork-that-cannot-be-made-leaves-nothing ()
  (let ((given nil))
    (dolist (case '(no-snapshot ref-gone not-the-harness-s no-answer in-the-project
                                no-directory read-tree-fails no-transcript second-write quit))
      (worktree-test--following
       (lambda (directory root)
         (worktree-test--commit root "a" "a\n")
         (worktree-test--write root "untracked" "u\n")
         (worktree-test--write directory "file" "")
         (push (worktree-test--refused directory root case) given))))
    (pcase-let ((no-files '("Cannot fork here: no files were saved at this answer."))
                (directory (seq-find (lambda (row) (eq (car row) 'no-directory)) given))
                (broken (seq-find (lambda (row) (eq (car row) 'read-tree-fails)) given)))
      ; UI-143: The reply where a Conversation cannot be forked, case 2
      (assert-equal '(t t)
                    (mapcar (lambda (row)
                              (and (string-match-p "\\`Cannot fork here: \\(fatal\\|error\\): .*\\.\\'"
                                                   (car (cadr row)))
                                   t))
                            (list directory broken))
                    "what Git says")
      (setcar (cdr directory) 'git)
      (setcar (cdr broken) 'git)
      ; UI-143: The reply where a Conversation cannot be forked, cases 1, 3, and 4
      (assert-equal
       `((no-snapshot ,no-files t)
         (ref-gone ,no-files t)
         (not-the-harness-s ,no-files t)
         (no-answer ("Cannot fork here: there is no answer yet.") t)
         (in-the-project ("Cannot make a Worktree in the Project: set emacs-as-harness-worktree-root to a directory outside it.") t)
         (no-directory git t)
         (read-tree-fails git t)
         (no-transcript ("Cannot fork here: SESSIONS/ID.org cannot be created.") t)
         (second-write ("Cannot fork here: SESSIONS/ID.org cannot be created.") t)
         (quit quit t))
       (mapcar (lambda (row)
                 (list (car row)
                       (if (consp (cadr row))
                           (mapcar (lambda (line)
                                     (replace-regexp-in-string
                                      "[^ ]*sessions/" "SESSIONS/" line))
                                   (cadr row))
                         (cadr row))
                       (nth 2 row)))
               (reverse given))
       "each is told, and nothing is left"))))

; IO-27: Canonical transcript fork encoding, Format and Example, refused
; UC-109: Resume a conversation, Main success scenario step 2 and Extension 2a
(deftest emacs-as-harness-a-fork-is-resumed-as-a-fork ()
  (worktree-test--following
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (let ((source (worktree-test--begin 'emacs-as-harness-start-conversation nil "one")))
       (worktree-test--answer source "two")
       (let* ((fork (car (worktree-test--fork source "two")))
              (messages (emacs-as-harness--conversation-messages
                         (worktree-test--conversation fork)))
              (path (emacs-as-harness--transcript-path fork))
              (whole (worktree-test--transcript fork)))
         (setq emacs-as-harness--conversations nil)
         (emacs-as-harness--resume path (emacs-as-harness--default-provider))
         ; UC-109: Resume a conversation, Main success scenario step 2
         (assert-equal (list messages (cons source 2) t)
                       (list (emacs-as-harness--conversation-messages
                              (worktree-test--conversation fork))
                             (emacs-as-harness--conversation-fork
                              (worktree-test--conversation fork))
                             (stringp (emacs-as-harness--worktree fork root)))
                       "its messages, its source, and its Worktree")
         (worktree-test--answer fork "three")
         ; IO-25: Where a Snapshot is kept, Each field: number
         (assert-equal (list (worktree-test--snapshot fork 3))
                       (seq-filter (lambda (ref) (string-search fork ref))
                                   (worktree-test--refs root))
                       "its next answer's Snapshot is the third under its own id")
         (let* ((drawer (worktree-test--drawer "source_session_id" source "source_answer" "2"))
                (line (1+ (cl-count ?\n (car (split-string whole (regexp-quote drawer))))))
                (cases `(("no answer" ":source_answer: 2\n" "" 0)
                         ("no source" ,(format ":source_session_id: %s\n" source) "" 0)
                         ("an empty source" ,(format " %s\n" source) " \n" 1)
                         ("answer 0" "source_answer: 2" "source_answer: 0" 2)
                         ("no number" "source_answer: 2" "source_answer: two" 2)
                         ("another field" ":source_answer: 2\n" ":source_answer: 2\n:x: 1\n" 3)
                         ("two drawers" ,drawer ,(concat drawer drawer) 4))))
           ; IO-27: Canonical transcript fork encoding, Example, refused
           (assert-equal
            (mapcar (lambda (case) (list (car case) (list :fault (+ line (nth 3 case))))) cases)
            (mapcar (pcase-lambda (`(,name ,old ,new ,_))
                      (worktree-test--write emacs-as-harness-session-root "spoiled.org"
                                            (string-replace old new whole))
                      (list name (emacs-as-harness--read-transcript
                                  (concat emacs-as-harness-session-root "spoiled.org"))))
                    cases)
            "each is at fault at its line")))))))

(defun worktree-test--files-but-git (root)
  "Each file of ROOT but Git's own at any depth, with its text and its modes."
  (seq-remove (lambda (file) (string-match-p "\\(\\`\\|/\\)\\.git\\(/\\|\\'\\)" (car file)))
              (worktree-test--files root)))

(defun worktree-test--forked (command setup edit)
  "Start with COMMAND in a Project SETUP makes, EDIT its files, and fork.
Return the files of the source, of its fork, and of a fork of that fork, and
what the reviews of the three show as changed."
  (let ((given nil))
    (worktree-test--following
     (lambda (_ root)
       (funcall setup root)
       (let* ((worktree (eq command 'emacs-as-harness-start-change))
              (source (worktree-test--begin
                       command
                       (lambda (id) (funcall edit (if worktree (worktree-test--tree id) root)))
                       "one"))
              (forked (worktree-test--fork source))
              (fork (or (car forked) (error "%S" (cadr forked))))
              (again (progn (worktree-test--answer fork "two")
                            (car (worktree-test--fork fork)))))
         (setq given
               (list (mapcar #'worktree-test--files-but-git
                             (list (if worktree (worktree-test--tree source) root)
                                   (worktree-test--tree fork)
                                   (worktree-test--tree again)))
                     (mapcar #'worktree-test--review-files
                             (if worktree (list source fork again) (list fork again))))))))
    given))

; UC-97: Fork a conversation with its files, Main success scenario step 2 and Success guarantee
; IO-93: Where a Worktree and its branch are, the paragraph on the writer
(deftest emacs-as-harness-a-fork-has-the-files-as-they-were ()
  (let ((given nil)
        (emacs-as-harness--large-file 1000))
    (pcase-dolist
        (`(,name ,command ,setup ,edit)
         `((folder-to-file
            emacs-as-harness-start-change
            ,(lambda (root) (worktree-test--commit root "p/x" "0\n" "q" "0\n"))
            ,(lambda (tree)
               (delete-directory (concat tree "p") t)
               (worktree-test--write tree "p" "file\n")))
           (sparse-index
            emacs-as-harness-start-change
            ,(lambda (root)
               (worktree-test--commit root "in/a" "0\n" "out/b" "0\n" "out/deep/c" "0\n")
               (worktree-test--git root "sparse-checkout" "set" "--sparse-index" "in"))
            ,(lambda (tree)
               (worktree-test--write tree "out/b" "1\n")
               (worktree-test--write tree "out/deep/new" "1\n")))
           (attributes-deleted
            emacs-as-harness-start-change
            ,(lambda (root)
               (worktree-test--commit root ".gitattributes" "* text eol=crlf\n" "f" "0\r\n"))
            ,(lambda (tree)
               (delete-file (concat tree ".gitattributes"))
               (worktree-test--write tree "f" "1\n2\n")))
           (ignored-added-by-hand
            emacs-as-harness-start-change
            ,(lambda (root) (worktree-test--commit root ".gitignore" "*.log\n"))
            ,(lambda (tree)
               (worktree-test--write tree "a.log" "1\n")
               (worktree-test--git tree "add" "-f" "a.log")))
           (submodule-added-by-hand
            emacs-as-harness-start-change
            ,(lambda (root)
               (let ((other (concat (file-name-directory (directory-file-name root)) "other/")))
                 (make-directory other)
                 (worktree-test--git other "init" "-q" "-b" "main")
                 (worktree-test--commit other "s" "0\n")
                 (worktree-test--commit root "f" "0\n")))
            ,(lambda (tree)
               (worktree-test--git tree "-c" "protocol.file.allow=always"
                                   "submodule" "add" "-q"
                                   (expand-file-name "../../../other" tree) "sm")))
           (submodule-in-the-place-of-a-folder
            emacs-as-harness-start-change
            ,(lambda (root)
               (let ((other (concat (file-name-directory (directory-file-name root)) "other/")))
                 (make-directory other t)
                 (unless (file-exists-p (concat other ".git"))
                   (worktree-test--git other "init" "-q" "-b" "main")
                   (worktree-test--commit other "s" "0\n"))
                 (worktree-test--commit root "sm/x" "0\n")))
            ,(lambda (tree)
               (worktree-test--git tree "rm" "-r" "-q" "sm")
               (worktree-test--git tree "-c" "protocol.file.allow=always"
                                   "submodule" "add" "-q"
                                   (expand-file-name "../../../other" tree) "sm")))
           (folder-with-an-ignored-file-in-the-place-of-a-file
            emacs-as-harness-start-change
            ,(lambda (root) (worktree-test--commit root ".gitignore" "*.log\n" "p" "0\n"))
            ,(lambda (tree)
               (delete-file (concat tree "p"))
               (worktree-test--write tree "p/a.log" "1\n")
               (worktree-test--git tree "add" "-f" "p/a.log")))
           (large-added-by-hand
            emacs-as-harness-start-change
            ,(lambda (root) (worktree-test--commit root "f" "0\n"))
            ,(lambda (tree)
               (dolist (name '("committed" "staged"))
                 (worktree-test--write tree name (make-string 2000 ?x)))
               (worktree-test--git tree "add" "committed")
               (worktree-test--git tree "commit" "-q" "-m" "by hand")
               (worktree-test--git tree "add" "staged")))
           (sparse-committed-by-hand
            emacs-as-harness-start-change
            ,(lambda (root)
               (worktree-test--commit root "in/a" "0\n" "out/b" "0\n")
               (worktree-test--git root "sparse-checkout" "set" "in"))
            ,(lambda (tree)
               (worktree-test--write tree "out/b" "1\n")
               (worktree-test--write tree "out/new" "1\n")
               (worktree-test--git tree "add" "-A" "--sparse")
               (worktree-test--git tree "commit" "-q" "-m" "by hand")))
           (sparse-reading
            emacs-as-harness-start-conversation
            ,(lambda (root)
               (worktree-test--commit root "in/a" "0\n" "out/b" "0\n" "out/gone" "0\n")
               (worktree-test--git root "sparse-checkout" "set" "in")
               (worktree-test--write root "out/b" "1\n")
               (worktree-test--write root "out/new" "1\n"))
            ,(lambda (_)))
           (sparse-reading-no-commit
            emacs-as-harness-start-conversation
            ,(lambda (root) (worktree-test--write root "out/new" "1\n"))
            ,(lambda (_)))))
      (condition-case failure
          (pcase-let* ((`((,source ,fork ,again) ,reviews)
                        (worktree-test--forked command setup edit))
                       ; a submodule's files are not checked out in a new Worktree
                       (source (seq-remove (lambda (file) (string-prefix-p "sm/" (car file)))
                                           source)))
            (push (list name (equal source fork) (equal source again)
                        (if (eq command 'emacs-as-harness-start-change)
                            (equal (car reviews) (cadr reviews))
                          (null (car reviews)))
                        (equal (car (last reviews 2)) (car (last reviews))))
                  given))
        (error (push (list name (error-message-string failure)) given))))
    ; UC-97: Fork a conversation with its files, Success guarantee
    (assert-equal '((folder-to-file t t t t)
                    (sparse-index t t t t)
                    (attributes-deleted t t t t)
                    (ignored-added-by-hand t t t t)
                    (submodule-added-by-hand t t t t)
                    (submodule-in-the-place-of-a-folder t t t t)
                    (folder-with-an-ignored-file-in-the-place-of-a-file t t t t)
                    (large-added-by-hand t t t t)
                    (sparse-committed-by-hand t t t t)
                    (sparse-reading t t t t)
                    (sparse-reading-no-commit t t t t))
                  (nreverse given)
                  "each fork, and a fork of it, has the files, and its review the changes")))

; IO-147: Canonical Org transcript encoding, Each section
; IO-140: Canonical transcript Tool call encoding, Format and the paragraph on the writer
; IO-138: Canonical transcript message encoding, Format and the paragraph on the writer
; IO-27: Canonical transcript fork encoding, Format
; UC-97: Fork a conversation with its files, Main success scenario step 3
(deftest emacs-as-harness-a-fork-has-the-source-s-messages-and-tool-calls ()
  (worktree-test--following
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (let ((source (worktree-test--begin
                    'emacs-as-harness-start-conversation nil
                    ["Zürich – 東京 😀 \"q\" \\n\n* Tool calls" "ñ-tool" "é😀"]
                    "erledigt ✓")))
       (let ((fork (car (worktree-test--fork source))))
         ; UC-97: Fork a conversation with its files, Main success scenario step 3
         (assert-equal (string-replace
                        "\f\n"
                        (concat (worktree-test--drawer "source_session_id" source
                                                       "source_answer" "1")
                                "\f\n")
                        (worktree-test--transcript source))
                       (worktree-test--transcript fork)
                       "two Tools in one message, and characters outside ASCII"))))))

; UC-97: Fork a conversation with its files, Main success scenario steps 3 and 4
(deftest emacs-as-harness-a-quit-does-not-lose-a-written-fork ()
  (worktree-test--following
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (let ((source (worktree-test--begin 'emacs-as-harness-start-conversation nil "one"))
           (read (symbol-function 'emacs-as-harness--read-transcript))
           (pending nil)
           (said nil))
       (let ((emacs-as-harness-event-functions
              (cons (lambda (event)
                      (when (eq 'forked (plist-get event :type))
                        (setq pending quit-flag
                              quit-flag nil)))
                    emacs-as-harness-event-functions)))
         (cl-letf (((symbol-function 'emacs-as-harness--read-transcript)
                    (lambda (path)
                      ; the user presses C-g once the transcript is written
                      (setq quit-flag t)
                      (funcall read path))))
           (setq said (condition-case nil
                          (worktree-test--fork source)
                        (quit 'quit)))))
       ; UC-97: Fork a conversation with its files, Main success scenario step 4
       (assert-equal '(t t nil)
                     (list pending
                           (and (consp said) (stringp (car said)))
                           (and (consp said) (cadr said)))
                     "the quit waits until the fork is open")))))

(defun worktree-test--names (root revision)
  "The files of REVISION in ROOT."
  (split-string (worktree-test--git root "ls-tree" "-r" "-z" "--name-only" revision)
                "\0" t))

; UL-18: Snapshot, definition
; IO-93: Where a Worktree and its branch are, the paragraph on the writer
(deftest emacs-as-harness-a-snapshot-leaves-out-what-the-harness-keeps ()
  (let ((given nil))
    (dolist (case '(deep linked at-the-root))
      (worktree-test--call
       (lambda (directory root)
         (let* ((at (if (eq case 'at-the-root) "" ".h/"))
                (sessions (if (eq case 'at-the-root) "" ".h/sessions/"))
                (worktrees (if (eq case 'at-the-root) "" ".h/worktrees/"))
                (emacs-as-harness-session-root (concat root sessions))
                (emacs-as-harness-worktree-root (concat root worktrees)))
           (worktree-test--commit root "a" "a\n" (concat sessions "ses_done01.org") "0\n")
           (worktree-test--write root (concat sessions "ses_done01.org") "1\n")
           (worktree-test--write root (concat sessions "ses_left01.org") "l\n")
           (worktree-test--write root (concat sessions "ses_left01.org.Ab12cd") "l\n")
           (dolist (name '("notes" "ses_plan.organizer" "ses_a.org.md" "ses_plan"
                           "ses_b.org/x" "SES_c.org"))
             (worktree-test--write root (concat sessions name) "the user's\n"))
           (worktree-test--write root (concat worktrees "mine") "the user's\n")
           (worktree-test--write root (concat worktrees "ses_left02/project/g") "g\n")
           (make-directory (concat root worktrees "ses_left03/project") t)
           (let ((other (concat root worktrees "ses_left03/project/")))
             (worktree-test--git other "init" "-q" "-b" "main")
             (worktree-test--commit other "x" "x\n"))
           (when (eq case 'linked)
             (make-symbolic-link (concat root at) (concat directory "link"))
             (setq emacs-as-harness-session-root (concat directory "link/sessions/")
                   emacs-as-harness-worktree-root (concat directory "link/worktrees/")))
           (let ((session-id (worktree-test--open root)))
             (push (list case
                         (worktree-test--names
                          root (worktree-test--snapshot session-id 1))
                         (worktree-test--git
                          root "show" (concat (worktree-test--snapshot session-id 1) ":"
                                              sessions "ses_done01.org")))
                   given))))))
    ; UL-18: Snapshot, definition
    (assert-equal
     '((deep (".h/sessions/SES_c.org" ".h/sessions/notes" ".h/sessions/ses_a.org.md"
              ".h/sessions/ses_b.org/x" ".h/sessions/ses_done01.org" ".h/sessions/ses_plan"
              ".h/sessions/ses_plan.organizer" ".h/worktrees/mine" "a")
             "1\n")
       (linked (".h/sessions/SES_c.org" ".h/sessions/notes" ".h/sessions/ses_a.org.md"
                ".h/sessions/ses_b.org/x" ".h/sessions/ses_done01.org" ".h/sessions/ses_plan"
                ".h/sessions/ses_plan.organizer" ".h/worktrees/mine" "a")
               "1\n")
       (at-the-root ("SES_c.org" "a" "mine" "notes" "ses_a.org.md" "ses_b.org/x"
                     "ses_done01.org" "ses_plan" "ses_plan.organizer")
                    "1\n"))
     (nreverse given)
     "the harness's own files are left out, and not what the user committed")))

; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
; UC-90: Change a project in a Worktree, Main success scenario step 1
(deftest emacs-as-harness-more-files-are-left-out-than-arguments-hold ()
  (worktree-test--call
   (lambda (_ root)
     (let ((emacs-as-harness-session-root (concat root "s/"))
           (new (symbol-function 'emacs-as-harness--new-files)))
       (worktree-test--commit root "a" "a\n")
       (worktree-test--write root "s/ses_left01.org" "l\n")
       ; 40,000 names of the harness's own, without the files
       (cl-letf (((symbol-function 'emacs-as-harness--new-files)
                  (lambda (directory environment)
                    (append (cl-loop for n below 40000
                                     collect (format "s/ses_%05d%s.org" n (make-string 60 ?x)))
                            (funcall new directory environment)))))
         (let ((session-id (worktree-test--open root)))
           ; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
           (assert-equal '("a")
                         (and (worktree-test--refs root)
                              (worktree-test--names
                               root (worktree-test--snapshot session-id 1)))
                         "the Snapshot is saved, without them"))
         ; UC-90: Change a project in a Worktree, Main success scenario step 1
         (assert-equal '("a")
                       (worktree-test--names root (emacs-as-harness--commit-files root))
                       "a Worktree's first commit is made, without them"))))))

; UL-18: Snapshot, definition
; IO-93: Where a Worktree and its branch are, the paragraph on the writer
; UC-97: Fork a conversation with its files, Success guarantee
(deftest emacs-as-harness-a-worktree-leaves-out-the-project-s-transcripts ()
  (worktree-test--following
   (lambda (_ root)
     (let ((emacs-as-harness-session-root (concat root "s/"))
           (emacs-as-harness--large-file 100)
           (told nil))
       (worktree-test--commit root "a" "a\n" "s/ses_done01.org" "0\n")
       (worktree-test--write root "s/ses_done01.org" "1\n")
       (worktree-test--write root "s/ses_left01.org" (make-string 200 ?x))
       (worktree-test--write root "s/ses_left02.org" "l\n")
       (let ((source (cl-letf (((symbol-function 'message)
                                (lambda (format &rest arguments)
                                  (when format
                                    (push (apply #'format-message format arguments) told))
                                  nil))
                               ((symbol-function 'read-string)
                                (lambda (&rest _)
                                  (run-hooks 'minibuffer-setup-hook)
                                  (accept-process-output nil 0.05)
                                  "Change it"))
                               ((symbol-function 'emacs-as-harness--raw-api-request)
                                (worktree-test--model)))
                       (let ((session-id (emacs-as-harness--start-conversation root nil t)))
                         (worktree-test--wait
                          (lambda () (eq 'waiting (worktree-test--status session-id))))
                         session-id))))
         ; IO-93: Where a Worktree and its branch are, the paragraph on the writer
         (assert-equal '(("a" "a\n") ("s/ses_done01.org" "1\n"))
                       (mapcar (lambda (file) (list (car file) (cadr file)))
                               (worktree-test--files (worktree-test--tree source)))
                       "the Worktree lacks the transcripts that are not committed")
         ; UL-18: Snapshot, definition
         (assert-equal nil (seq-filter (lambda (line) (string-search "Left out" line)) told)
                       "nothing is said of them")
         ; UL-18: Snapshot, definition
         (assert-equal nil (worktree-test--review-files source)
                       "no file looks changed or deleted in the review")
         (let ((fork (car (worktree-test--fork source))))
           ; UC-97: Fork a conversation with its files, Success guarantee
           (assert-equal (list '("a" "s/ses_done01.org") nil)
                         (list (mapcar #'car (worktree-test--files (worktree-test--tree fork)))
                               (worktree-test--review-files fork))
                         "nor in a fork")))))))

(defun worktree-test--repository (folder &optional commit)
  "Make FOLDER a repository with a file, committed where COMMIT."
  (worktree-test--write folder "f" "one\n")
  (worktree-test--git folder "init" "-q" "-b" "main")
  (when commit
    (worktree-test--git folder "add" "-A")
    (worktree-test--git folder "commit" "-q" "-m" "in")))

(defun worktree-test--without-repository (make)
  "What a Snapshot and a review have where MAKE has made a repository.
MAKE is called with the Worktree and a file that a filter of the repository
writes.  Give what the Snapshot has over the Worktree's commit, the review's
second line, and whether the file was written."
  (let (given)
    (worktree-test--call
     (lambda (directory root)
       (worktree-test--commit root "a" "a\n" "x" "x\n" "p/a" "a\n")
       (let* ((session-id (car (worktree-test--start (lambda () "Change it"))))
              (tree (worktree-test--tree session-id))
              (ran (concat directory "ran")))
         (emacs-as-harness-stop-conversation session-id)
         (funcall make tree ran)
         (worktree-test--write tree "other" "o\n")
         (worktree-test--answer session-id "done")
         (let ((snapshot (ignore-errors
                           (worktree-test--git
                            tree "diff-tree" "-r" "--name-status" "HEAD"
                            (worktree-test--snapshot session-id 1))))
               (buffers (buffer-list))
               (review nil))
           (save-window-excursion
             (with-temp-buffer
               (setq emacs-as-harness-view-session-id session-id)
               (condition-case failure
                   (progn
                     (emacs-as-harness-review)
                     (with-current-buffer (format "*review of %s*" session-id)
                       (setq review (nth 1 (split-string (buffer-string) "\n")))))
                 (error (setq review (error-message-string failure))))))
           (dolist (buffer (seq-difference (buffer-list) buffers))
             (kill-buffer buffer))
           (setq given (list snapshot
                             (substring-no-properties review)
                             (file-exists-p ran)))))))
    given))

; UL-18: Snapshot, definition
; UI-182: The review of a Worktree's changes, cases 10 and 21 and their examples
; UC-36: Let a model run a project's commands, Minimal guarantee
(deftest emacs-as-harness-snapshot-and-review-leave-out-repositories-made-in-a-worktree ()
  (let ((named (lambda (name)
                 (format "Left out, being Git repositories of their own: %s" name)))
        (within "Git repositories made in folders of the Project, not merged: p"))
    (assert-equal
     (list (list "A\tother\n" (funcall named "d") nil)
           (list "A\tother\n" (funcall named "d/e") nil)
           (list "A\tother\n" (funcall named "d") nil)
           (list "A\tother\n" (funcall named "x") nil)
           (list "A\tother\n" (funcall named "x") nil)
           (list "A\tother\nA\ts\n" (funcall named "s") nil)
           (list "A\tother\nA\ts\n" (funcall named "b, s") nil)
           ; UI-182: The review of a Worktree's changes, case 21
           (list "A\tother\nA\tp/f\n" within nil)
           (list "A\tother\nA\tp/config\n" within nil))
     (mapcar
      #'worktree-test--without-repository
      (list
       (lambda (tree _) (worktree-test--repository (concat tree "d/")))
       (lambda (tree _) (worktree-test--repository (concat tree "d/e/") t))
       (lambda (tree _)
         (dolist (name '("d/HEAD" "d/objects/o" "d/refs/r"))
           (worktree-test--write tree name "ref: refs/heads/main\n")))
       (lambda (tree _)
         (delete-file (concat tree "x"))
         (worktree-test--repository (concat tree "x/") t))
       (lambda (tree _)
         (delete-file (concat tree "x"))
         (worktree-test--repository (concat tree "x/")))
       (lambda (tree ran)
         (let ((folder (concat tree "s/")))
           (worktree-test--repository folder t)
           (worktree-test--git tree "add" "s")
           (worktree-test--git folder "config" "filter.x.clean"
                               (format "touch %s; cat" (shell-quote-argument ran)))
           (worktree-test--write folder ".gitattributes" "* filter=x\n")
           (worktree-test--write folder "f" "two\n")))
       (lambda (tree _)
         (worktree-test--repository (concat tree "s/") t)
         (worktree-test--git tree "add" "s")
         (worktree-test--repository (concat tree "b/") t))
       (lambda (tree _) (worktree-test--repository (concat tree "p/")))
       (lambda (tree _)
         (dolist (name '("p/HEAD" "p/objects/o" "p/refs/r" "p/config"))
           (worktree-test--write tree name "ref: refs/heads/main\n")))))
     "each is left out and named, and no filter of its own runs")))

; UC-93: Merge a Worktree's changes into the project, Main success scenario steps 1 and 3
; Git snapshots of a working tree, A file named as a revision stops Git
(deftest emacs-as-harness-git-is-told-that-a-revision-is-no-file-name ()
  (let* ((ids (mapcar (lambda (letter) (make-string 40 letter)) '(?a ?b ?c ?d ?e)))
         (file (make-temp-file (expand-file-name "revision-" "~")))
         (asked nil))
    (pcase-let ((`(,old ,new ,snapshot ,empty ,commit) ids))
      (unwind-protect
          (with-fake emacs-as-harness--git
              (lambda (_ _ &rest arguments)
                (when-let* ((from (seq-find (lambda (word)
                                              (member word '("rev-list" "diff" "diff-tree" "diff-index")))
                                            arguments)))
                  (push (cons from (seq-drop-while (lambda (word) (not (member word (cons "HEAD" ids))))
                                                   arguments))
                        asked))
                (pcase (car arguments)
                  ("hash-object" empty)
                  ("rev-parse" (if (member "--git-path" arguments) file commit))
                  ("ls-files" (if (member "--" arguments) "a" ""))
                  (_ "")))
            (with-fake emacs-as-harness--filter-settings (lambda (_) nil)
              (with-fake emacs-as-harness--large-files (lambda (&rest _) nil)
                (emacs-as-harness--last-own-commit "/w/" "HEAD" "--skip=1")
                (emacs-as-harness-review--changed "/w/" old new)
                (emacs-as-harness-review--entries "/w/" "diff-tree" old new)
                (emacs-as-harness-review--entries "/w/" "diff-index" "--cached" old)
                (emacs-as-harness-review--shown-diff "/w/" old new)
                (emacs-as-harness--check-out-snapshot "/w/" snapshot)))
            (with-fake emacs-as-harness--filter-settings (lambda (_) t)
              (with-fake emacs-as-harness--await (lambda (_) new)
                (with-fake emacs-as-harness--finish-tree (lambda (&rest _) old)
                  (with-fake emacs-as-harness--unchecked-mark (lambda (_) (make-temp-file file))
                    (with-fake emacs-as-harness--differs-mark (lambda (_) file)
                      (emacs-as-harness--check "/p/" "/w/" "/c/" commit)))))))
        (dolist (left (file-expand-wildcards (concat file "*")))
          (delete-file left)))
      (let ((entries '("-r" "-z" "--no-renames" "--ignore-submodules=none" "--")))
        (assert-equal
         (list (list "rev-list" "HEAD" "--")
               (list "diff" old new "--")
               (append (list "diff-tree" old new) entries)
               (append (list "diff-index" old) entries)
               (list "diff" old new "--")
               (list "rev-list" snapshot "--")
               (list "diff-tree" empty snapshot "--")
               (list "diff-tree" "HEAD" snapshot "--")
               (list "diff-tree" "HEAD" snapshot "--")
               (list "diff-tree" new old "--"))
         (reverse asked)
         "each revision is followed by --")))))

; UI-182: The review of a Worktree's changes, case 21, "not merged"
; BR-76: Files are edited only in the Conversation's own Worktree, Rule
; Git snapshots of a working tree, A repository that only a merge puts together
(deftest emacs-as-harness-a-merge-that-would-make-a-repository-is-found ()
  (let* ((bare '("d/HEAD" "d/objects/k" "d/refs/k"))
         (other '("d/Objects/k" "d/Refs/k" "d/head"))
         (cases
          (list
           (list "made" '("d/a") (cons "d/a" bare) nil '("d"))
           (list "HEAD with commondir" nil '("d/HEAD" "d/commondir") nil '("d"))
           (list "links" nil '("d/HEAD" "d/objects" "d/refs") nil '("d"))
           (list "the last part" '("d/objects/k" "d/refs/k") bare nil '("d"))
           (list "a part" nil '("d/HEAD" "d/objects/k") nil nil)
           (list "there already" bare (cons "d/config" bare) nil nil)
           (list "at the top" nil '("HEAD" "objects/k" "refs/k") nil nil)
           (list "two" nil '("e/HEAD" "e/commondir" "a/b/HEAD" "a/b/commondir") nil
                 '("a/b" "e"))
           (list "over the other case" other (append bare other) nil '("d"))
           (list "over the other case, case ignored" other (append bare other) t '("d"))
           (list "other case" nil other nil nil)
           (list "other case, case ignored" nil other t '("d"))
           (list "folders of two cases" nil '("d/HEAD" "D/objects/k" "D/refs/k") nil nil)
           (list "folders of two cases, case ignored"
                 nil '("d/HEAD" "D/objects/k" "D/refs/k") t '("d"))
           (list "there already, case ignored" other (cons "d/config" other) t nil))))
    (assert-equal
     (mapcar (pcase-lambda (`(,name ,_ ,_ ,_ ,folders)) (list name folders)) cases)
     (mapcar (pcase-lambda (`(,name ,ours ,merged ,fold ,_))
               (list name (emacs-as-harness-review--repositories-merged ours merged fold)))
             cases)
     "the folders that only the merged tree makes repositories")))

; UI-182: The review of a Worktree's changes, case 21, "not merged"
; UC-93: Merge a Worktree's changes into the project, Minimal guarantee
(deftest emacs-as-harness-nothing-is-merged-that-would-make-a-repository ()
  (let ((ours (make-string 40 ?a))
        (merged (make-string 40 ?b)))
    (cl-flet ((put (names ignorecase)
                (let ((forwarded nil)
                      (said nil))
                  (with-fake emacs-as-harness-review--refuse-the-project #'ignore
                    (with-fake emacs-as-harness-review--refuse-the-user-s #'ignore
                      (with-fake emacs-as-harness--git (lambda (&rest _) ours)
                        (with-fake emacs-as-harness--commit-tree (lambda (&rest _) ours)
                          (with-fake emacs-as-harness-review--merged-tree (lambda (&rest _) merged)
                            (with-fake emacs-as-harness-review--changed (lambda (&rest _) names)
                              (with-fake emacs-as-harness-review--commit (lambda (&rest _) ours)
                                (with-fake emacs-as-harness-review--git
                                    (lambda (_ &rest arguments)
                                      (if (equal arguments (list "ls-tree" "-r" "-z" "--name-only"
                                                                 "--full-tree" merged))
                                          (mapconcat (lambda (name) (concat name "\0")) names "")
                                        ""))
                                  (with-fake emacs-as-harness--run-git
                                      (lambda (_ _ &rest arguments)
                                        (if (member "core.ignorecase" arguments)
                                            (list 0 ignorecase "")
                                          (list 1 "" "")))
                                    (with-fake emacs-as-harness-review--fast-forward
                                        (lambda (&rest _) (setq forwarded t))
                                      (condition-case failure
                                          (emacs-as-harness-review--put
                                           "/p/" "/w/" ours ours names "m")
                                        (user-error
                                         (setq said (error-message-string failure))))))))))))))
                  (list said forwarded))))
      (let ((refused (list "Not merged; a Git repository would be made in: d." nil)))
        (assert-equal
         (list refused refused (list nil t) (list nil t))
         (list (put '("d/HEAD" "d/objects/k" "d/refs/k") "false\n")
               (put '("d/head" "d/objects/k" "d/refs/k") "true\n")
               (put '("d/head" "d/objects/k" "d/refs/k") "false\n")
               (put '("d/a") "false\n"))
         "the Project is left as it is")))))

(defun worktree-test--repositories-made (case)
  "What `emacs-as-harness--repositories-made' gives for CASE, and asks Git.
CASE is (NAME FILES LINKS INDEX NEW . _): the files and the links, each a name
and a target, of a Worktree, the names its index has, and its new files."
  (pcase-let* ((`(,name ,files ,links ,index ,new) case)
               (top (file-name-as-directory
                     (make-temp-file (expand-file-name "made-" "~") t)))
               (asked nil))
    (unwind-protect
        (progn
          (dolist (file files)
            (worktree-test--write top file "gitdir: x\n"))
          (pcase-dolist (`(,link . ,target) links)
            (make-symbolic-link target (concat top link)))
          (with-fake emacs-as-harness--git
              (lambda (_ _ &rest arguments)
                (push arguments asked)
                (mapconcat (lambda (file) (format "100644 0 0\t%s\0" file)) index ""))
            (pcase-let ((`(,left ,made ,within)
                         (emacs-as-harness--repositories-made top nil new)))
              (list name (sort (copy-sequence left) #'string<) made within asked))))
      (delete-directory top t))))

; UL-18: Snapshot, definition
; BR-76: Files are edited only in the Conversation's own Worktree, Rule
; UI-182: The review of a Worktree's changes, cases 10, 21, and 22
(deftest emacs-as-harness-repositories-made-in-folders-of-the-project-are-found ()
  (let* ((bare '("d/HEAD" "d/objects/o" "d/refs/r"))
         (cases
          (list
           (list ".git folders" '("d/.git/HEAD" "e/.git/HEAD" "d/a" "e/a") nil
                 '("d/a" "e/a") nil nil nil '("d" "e"))
           (list "a .git file, one folder down" '("d/e/.git" "d/e/a") nil
                 '("d/e/a") nil nil nil '("d/e"))
           (list "a bare one" (append bare '("d/a" "d/config")) nil
                 '("d/a") (cons "d/config" bare) bare nil '("d"))
           (list "a bare one in other case" '("d/HEAD" "d/Objects/o" "d/REFS/r") nil
                 '("d/a") '("d/HEAD" "d/Objects/o" "d/REFS/r")
                 '("d/HEAD" "d/Objects/o" "d/REFS/r") nil '("d"))
           (list "HEAD with commondir" '("d/HEAD" "d/commondir" "d/config") nil
                 '("d/a") '("d/HEAD" "d/commondir" "d/config")
                 '("d/HEAD" "d/commondir") nil '("d"))
           (list "HEAD alone" '("d/HEAD") nil '("d/a") '("d/HEAD") nil nil nil)
           (list "a bare one the index holds whole" bare nil bare nil nil nil nil)
           (list "a bare one over the index's other case"
                 '("d/head" "d/Objects/k" "d/Refs/k" "d/HEAD" "d/objects/k" "d/refs/k") nil
                 '("d/Objects/k" "d/Refs/k" "d/head") '("d/HEAD" "d/objects/k" "d/refs/k")
                 '("d/HEAD" "d/objects/k" "d/refs/k") nil '("d"))
           (list "a bare one in a new folder" '("n/HEAD" "n/objects/o" "n/refs/r") nil
                 '("a") '("n/HEAD" "n/objects/o" "n/refs/r") '("n") '("n") nil)
           (list "a link to a repository" '("d/.git/HEAD" "d/a") '(("l" . "d"))
                 '("d/a" "l/a") '("l") nil nil '("d"))
           (list "none" '(".git" "d/a" "d/b") nil
                 '("a" "d/a" "gone/a") '("d/b") nil nil nil))))
    (assert-equal
     (mapcar (pcase-lambda (`(,name ,_ ,_ ,_ ,_ ,left ,made ,within))
               (list name left made within '(("ls-files" "-s" "-z"))))
             cases)
     (mapcar (lambda (case) (worktree-test--repositories-made (seq-take case 5)))
             cases)
     "what is left out, and each repository named once")))

; UC-36: Let a model run a project's commands, Minimal guarantee
; BR-77: No command runs unconfined without the user's approval, Rule
; Confined commands and a separate Emacs, Git fetches what a repository lacks as it lists its files
(deftest emacs-as-harness-listing-a-repository-made-to-fetch-runs-nothing ()
  (worktree-test--call
   (lambda (directory root)
     (let ((inner (concat root "r/"))
           (ran (concat directory "ran")))
       (worktree-test--write inner "in/f" "1\n")
       (worktree-test--write inner "out/f" "2\n")
       (worktree-test--git inner "init" "-q" "-b" "main")
       (worktree-test--git inner "add" "-A")
       (worktree-test--git inner "commit" "-q" "-m" "c")
       (worktree-test--git inner "sparse-checkout" "set" "--cone" "--sparse-index" "in")
       (let ((tree (string-trim (worktree-test--git inner "rev-parse" "HEAD:out"))))
         (delete-file (format "%s.git/objects/%s/%s"
                              inner (substring tree 0 2) (substring tree 2))))
       (pcase-dolist (`(,key ,value)
                      `(("core.repositoryformatversion" "1")
                        ("extensions.partialClone" "o")
                        ("remote.o.url" ,(concat "ext::sh -c touch% " ran))
                        ("remote.o.promisor" "true")
                        ("protocol.ext.allow" "always")))
         (worktree-test--git inner "config" key value))
       (ignore-errors (emacs-as-harness--project-files root))
       (assert-equal nil (file-exists-p ran)
                     "no program that the repository names is run")))))

(defconst worktree-test--copying
  "Copying the ignored files .worktreeinclude names; C-g gives up.")

(defun worktree-test--at-the-question ()
  "Stand for a first message typed once the question is open."
  (run-hooks 'minibuffer-setup-hook)
  (accept-process-output nil 0.05)
  "Change it")

(defun worktree-test--given (tree name)
  "What TREE has at NAME: nothing, a link, or a file's text, modes, and time."
  (let ((path (concat tree name)))
    (cond ((file-symlink-p path) (list 'link (file-symlink-p path)))
          ((file-exists-p path)
           (list (worktree-test--read path) (file-modes path)
                 (file-attribute-modification-time (file-attributes path)))))))

; IO-101: The ignored files a Worktree is given, Each field: pattern
; IO-93: Where a Worktree and its branch are, the paragraph on the writer
; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; UI-123: The notice while the ignored files are copied
; UI-124: The reply where an ignored file is not copied
; IO-101: The ignored files a Worktree is given, the paragraph on the writer
; BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges, Rule
(deftest emacs-as-harness-a-worktree-is-given-the-ignored-files-named ()
  (worktree-test--call
   (lambda (directory root)
     (worktree-test--commit root ".gitignore"
                            (concat "local.env\nunnamed\nout\nauthinfo\nto-authinfo\nsecret.gpg\n"
                                    "unreadable\nvendor/\nkept/\n")
                            ".worktreeinclude"
                            (concat "local.env\nout\n.venv/\nauthinfo\nto-authinfo\nsecret.gpg\n"
                                    "unreadable\nvendor/\nkept/\nbig.new\n"))
     (worktree-test--write directory "outside" "o\n")
     (worktree-test--write root "local.env" "KEY=made-up\n")
     (set-file-modes (concat root "local.env") #o600)
     (set-file-times (concat root "local.env") (encode-time '(0 0 0 1 1 2020 nil nil t)))
     (worktree-test--write root "unnamed" "u\n")
     (make-symbolic-link (concat directory "outside") (concat root "out"))
     (worktree-test--write root ".venv/.gitignore" "*\n")
     (worktree-test--write root ".venv/bin/tool" "t\n")
     (worktree-test--write root ".venv/#tool#" "t\n")
     (make-symbolic-link "u@h.invalid:1" (concat root ".venv/.#tool"))
     (worktree-test--write root "authinfo" "made-up\n")
     (make-symbolic-link (concat root "authinfo") (concat root "to-authinfo"))
     (let ((file-name-handler-alist nil))
       (worktree-test--write root "secret.gpg" "made-up\n"))
     (worktree-test--write root "unreadable" "x\n")
     (set-file-modes (concat root "unreadable") 0)
     (make-directory (concat root "vendor"))
     (worktree-test--git (concat root "vendor/") "init" "-q")
     (worktree-test--write root "vendor/a" "a\n")
     (worktree-test--write root "big.new" (make-string 200 ?x))
     (let* ((auth-sources (list (concat root "authinfo")))
            (emacs-as-harness--large-file 100)
            (emacs-as-harness-session-root (concat root "kept/"))
            (names '("local.env" "unnamed" "out" ".venv/.gitignore" ".venv/bin/tool" "authinfo"
                     "to-authinfo" "secret.gpg" "unreadable" "vendor/a" "big.new"
                     ".venv/#tool#" ".venv/.#tool"))
            (result (worktree-test--start #'worktree-test--at-the-question))
            (id (car result))
            (tree (worktree-test--tree id)))
       (assert-equal
        (mapcar (lambda (name)
                  (list name (and (member name '("local.env" "out" ".venv/.gitignore"
                                                 ".venv/bin/tool"))
                                  (worktree-test--given root name))))
                names)
        (mapcar (lambda (name) (list name (worktree-test--given tree name))) names)
        "the named ignored files are as in the Project, and no other is there")
       (assert-equal nil (directory-files-recursively tree "\\`ses_")
                     "no transcript of the harness's is copied")
       (assert-equal nil (file-exists-p (concat tree "vendor"))
                     "nothing is made of a repository")
       (assert-equal
        (list worktree-test--copying
              (concat "Left out of the Worktree, being over 50 MB: big.new.\n"
                      "Not copied into the Worktree: "
                      ".venv/#tool#, authinfo, secret.gpg, to-authinfo, unreadable and 1 more."))
        (nth 1 result)
        "the user is told of the copying, and of each file not copied"))))
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root ".gitignore" "local.env\n")
     (worktree-test--write root "local.env" "x\n")
     (let ((result (worktree-test--start #'worktree-test--at-the-question)))
       ; IO-101: The ignored files a Worktree is given, Each field: pattern
       (assert-equal '(nil nil)
                     (list (worktree-test--given (worktree-test--tree (car result)) "local.env")
                           (nth 1 result))
                     "without .worktreeinclude nothing is copied or said"))))
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root ".gitignore" "local.env\n" ".worktreeinclude" "local.env\n")
     (worktree-test--write root "local.env" "x\n")
     (let ((told nil))
       (cl-letf (((symbol-function 'message)
                  (lambda (format &rest arguments)
                    (push (and format (apply #'format-message format arguments)) told)
                    nil)))
         (emacs-as-harness--make-worktree "ses_x" root))
       ; UI-123: The notice while the ignored files are copied
       (assert-equal (list worktree-test--copying nil) (reverse told)
                     "the notice stands until the copying ends"))))
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "src/a" "a\n" ".gitignore" "*.env\n" ".worktreeinclude" "*.env\n")
     (dolist (name '("cache/c.env" "new/n.env" "src/.env"))
       (worktree-test--write root name "x\n"))
     (set-file-modes root #o700)
     (set-file-modes (concat root "new") #o700)
     (set-file-modes (concat root "src") #o700)
     (set-file-modes (concat root "cache") #o555)
     (let ((tree nil))
       (unwind-protect
           (let* ((copy (symbol-function 'copy-file))
                  (during nil)
                  (result (cl-letf (((symbol-function 'copy-file)
                                     (lambda (file new &rest arguments)
                                       (when (string-suffix-p ".env" new)
                                         (push (file-modes (file-name-directory new)) during))
                                       (apply copy file new arguments))))
                            (worktree-test--start #'worktree-test--at-the-question))))
             (setq tree (worktree-test--tree (car result)))
             ; IO-101: The ignored files a Worktree is given, the paragraph on the writer
             (assert-equal
              (list '(#o700 #o700 #o700) '(#o700 #o755 #o700 #o700) '("x\n" "x\n" "x\n"))
              (list during
                    (mapcar (lambda (folder) (file-modes (concat tree folder)))
                            '("" "cache" "new" "src"))
                    (mapcar (lambda (name) (car (worktree-test--given tree name)))
                            '("cache/c.env" "new/n.env" "src/.env")))
              "no folder of a copy is open to others where the Project's is not"))
         (dolist (top (delq nil (list root tree)))
           (set-file-modes (concat top "cache") #o755))))))
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root ".gitignore" "*.odd\n" ".worktreeinclude" "*.odd\n")
     (worktree-test--write root "a.odd" "a\n")
     (let* ((result (let ((file-name-handler-alist
                           (cons (cons "\\.odd\\'" (lambda (&rest _) (error "Odd")))
                                 file-name-handler-alist)))
                      (worktree-test--start #'worktree-test--at-the-question)))
            (tree (worktree-test--tree (car result))))
       ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
       (assert-equal (list (worktree-test--given root "a.odd") (list worktree-test--copying))
                     (list (worktree-test--given tree "a.odd") (nth 1 result))
                     "a file is copied without the handler its name has")))))

; UI-124: The reply where an ignored file is not copied, its words and cases 1 and 2
; UI-117: The reply where files are left out of a new Worktree
(deftest emacs-as-harness-the-files-not-copied-are-told-of-in-words ()
  (let ((seven '("a.gpg" "b.gpg" "c.gpg" "d.gpg" "e.gpg" "f.gpg" "g.gpg")))
    (assert-equal
     (list "Not copied into the Worktree: authinfo."
           "Not copied into the Worktree: a.gpg, b.gpg, c.gpg, d.gpg, e.gpg and 2 more."
           (concat "Left out of the Worktree, being over 50 MB: "
                   "a.gpg, b.gpg, c.gpg, d.gpg, e.gpg, f.gpg, g.gpg.\n"
                   "Not copied into the Worktree: authinfo."))
     (mapcar (pcase-lambda (`(,large ,not-copied))
               (let ((told nil))
                 (cl-letf (((symbol-function 'message)
                            (lambda (format &rest arguments)
                              (when format
                                (push (apply #'format-message format arguments) told))
                              nil)))
                   (emacs-as-harness--say-left-out large not-copied)
                   (worktree-test--wait (lambda () told)))
                 (car told)))
             (list '(nil ("authinfo")) (list nil seven) (list seven '("authinfo"))))
     "one, more than five, and with files over 50 MB")))

; IO-101: The ignored files a Worktree is given
; UC-97: Fork a conversation with its files, Main success scenario step 2 and Success guarantee
; UI-124: The reply where an ignored file is not copied
(deftest emacs-as-harness-a-fork-is-given-the-ignored-files-as-they-are-now ()
  (worktree-test--following
   (lambda (directory root)
     (worktree-test--commit root "b.env" "old\n" "gone.env" "g\n" ".gitignore" "c.env\nd.env\n"
                            ".worktreeinclude" ".env\nb.env\nc.env\nconfig/\ngone.env\nlocal/\n")
     (make-directory (concat directory "outside"))
     (make-symbolic-link (concat directory "outside") (concat root "config"))
     (worktree-test--write root "c.env" "c\n")
     (worktree-test--write root "d.env" "d\n")
     (let ((source (worktree-test--begin
                    'emacs-as-harness-start-change
                    (lambda (id)
                      (let ((tree (worktree-test--tree id)))
                        (worktree-test--write tree ".worktreeinclude" "d.env\n")
                        (delete-file (concat tree "gone.env"))))
                    "one")))
       (worktree-test--git root "rm" "-q" "--cached" "b.env" "gone.env")
       (worktree-test--write root "b.env" "new\n")
       (worktree-test--write root ".gitignore" ".env\nb.env\nc.env\nd.env\nconfig\ngone.env\nlocal/\n")
       (delete-file (concat root "config"))
       (worktree-test--write root "config/d/local.el" "l\n")
       (worktree-test--write root ".env" "made-up\n")
       (worktree-test--write root "local/.gitignore" "*.key\n")
       (worktree-test--write root "local/x.key" "made-up\n")
       (pcase-let* ((`(,fork ,said) (worktree-test--fork source))
                    (tree (worktree-test--tree fork)))
         ; IO-101: The ignored files a Worktree is given, Each field: pattern
         ; UC-97: Fork a conversation with its files, Success guarantee
         (assert-equal '(nil "old\n" "c\n" nil nil nil nil)
                       (mapcar (lambda (name) (car (worktree-test--given tree name)))
                               '(".env" "b.env" "c.env" "d.env" "gone.env"
                                 "local/.gitignore" "local/x.key"))
                       "only files that are ignored there too, and by the Project's list")
         (assert-equal nil (directory-files (concat directory "outside") nil
                                            directory-files-no-dot-files-regexp)
                       "nothing is written where a link of the Snapshot leads")
         ; UI-124: The reply where an ignored file is not copied
         (assert-equal (list worktree-test--copying
                             (concat "Not copied into the Worktree: .env, config/d/local.el, "
                                     "gone.env, local/.gitignore, local/x.key."))
                       said
                       "the user is told once the fork is open"))))))

; UI-123: The notice while the ignored files are copied
; UC-90: Change a project in a Worktree, Extension 2a
; UC-97: Fork a conversation with its files, Extension 2a
(deftest emacs-as-harness-a-quit-while-ignored-files-are-copied-leaves-nothing ()
  (dolist (fork '(nil t))
    (worktree-test--following
     (lambda (directory root)
       (worktree-test--commit root ".gitignore" "*.env\n" ".worktreeinclude" "*.env\n")
       (let ((source (and fork
                          (worktree-test--begin 'emacs-as-harness-start-conversation nil "one"))))
         (worktree-test--write root "a.env" "a\n")
         (worktree-test--write root "b.env" "b\n")
         (let ((project (worktree-test--state root))
               (left (worktree-test--left directory root))
               (copy (symbol-function 'copy-file))
               (copied 0)
               (told nil)
               (given nil))
           (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Change it"))
                     ((symbol-function 'emacs-as-harness--raw-api-request)
                      (lambda (&rest _) #'ignore))
                     ((symbol-function 'copy-file)
                      (lambda (file new &rest arguments)
                        (when (and (string-suffix-p ".env" new) (> (cl-incf copied) 1))
                          (signal 'quit nil))
                        (apply copy file new arguments)))
                     ((symbol-function 'message)
                      (lambda (format &rest arguments)
                        (when format
                          (push (apply #'format-message format arguments) told))
                        nil)))
             (setq given (condition-case nil
                             (if (not fork)
                                 (call-interactively 'emacs-as-harness-start-change)
                               (select-window
                                (display-buffer (worktree-test--view-of source)))
                               (views-test--press "C-c C-f"))
                           (quit 'quit))))
           (assert-equal (list fork 'quit (list worktree-test--copying) left project)
                         (list fork given told (worktree-test--left directory root)
                               (worktree-test--state root))
                         "the notice was given, and nothing is left of the Worktree")))))))

; UI-124: The reply where an ignored file is not copied
(deftest emacs-as-harness-a-copy-that-fails-partway-is-deleted ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root ".gitignore" "*.env\n" ".worktreeinclude" "*.env\n")
     (worktree-test--write root "a.env" "a\n")
     (worktree-test--write root "b.env" "b\n")
     (let* ((copy (symbol-function 'copy-file))
            (given (cl-letf (((symbol-function 'copy-file)
                              (lambda (file new &rest arguments)
                                (if (not (string-suffix-p "a.env" new))
                                    (apply copy file new arguments)
                                  (write-region "part" nil new nil 'silent)
                                  (signal 'file-error '("Copying" "No space left on device"))))))
                     (worktree-test--start #'worktree-test--at-the-question)))
            (tree (worktree-test--tree (car given))))
       ; UI-124: The reply where an ignored file is not copied
       (assert-equal (list nil "b\n" t)
                     (list (file-exists-p (concat tree "a.env"))
                           (worktree-test--read (concat tree "b.env"))
                           (and (member "Not copied into the Worktree: a.env." (nth 1 given)) t))
                     "nothing is left of the copy that failed, and the user is told")))))

; IO-153: What an Extension can do with a Conversation, Each field: source and worktree
(deftest emacs-as-harness-a-conversation-is-read-with-its-source-and-worktree ()
  (worktree-test--following
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (let* ((reader (worktree-test--begin 'emacs-as-harness-start-conversation nil "one"))
            (editor (worktree-test--begin 'emacs-as-harness-start-change nil "one"))
            (fork (car (worktree-test--fork editor))))
       (cl-flet ((tree (session-id)
                   (directory-file-name (worktree-test--tree session-id))))
         ; IO-153: What an Extension can do with a Conversation, Each field: source and worktree
         (assert-equal
          (list (list "only reads" nil nil)
                (list "edits" nil (tree editor))
                (list "a fork of it" editor (tree fork)))
          (mapcar (pcase-lambda (`(,name ,session-id))
                    (let ((read (emacs-as-harness-conversation session-id)))
                      (list name (plist-get read :source) (plist-get read :worktree))))
                  (list (list "only reads" reader)
                        (list "edits" editor)
                        (list "a fork of it" fork)))
          "where each was forked from, and where its Worktree is"))))))

(defun worktree-test--git-takes (arguments)
  "The .git that Git, started now with ARGUMENTS, takes for its repository."
  (or (cl-some (lambda (argument)
                 (and (string-prefix-p "--git-dir=" argument) (substring argument 10)))
               arguments)
      (getenv "GIT_DIR")
      (let ((folder (file-truename default-directory))
            (ceilings (mapcar #'file-name-as-directory
                              (split-string (or (getenv "GIT_CEILING_DIRECTORIES") "")
                                            path-separator t))))
        (while (and folder (not (file-exists-p (concat folder ".git"))))
          (let ((above (file-name-directory (directory-file-name folder))))
            (setq folder (and (not (equal above folder)) (not (member above ceilings)) above))))
        (and folder (concat folder ".git")))))

(defun worktree-test--git-setting (name arguments)
  "The value of the setting NAME that Git, started now, is given with ARGUMENTS."
  (let ((value nil))
    (dotimes (n (string-to-number (or (getenv "GIT_CONFIG_COUNT") "0")))
      (when (equal name (getenv (format "GIT_CONFIG_KEY_%d" n)))
        (setq value (getenv (format "GIT_CONFIG_VALUE_%d" n)))))
    (dolist (given (append (mapcar (lambda (word) (string-replace "'" "" word))
                                   (split-string (or (getenv "GIT_CONFIG_PARAMETERS") "") "' '"))
                           (cl-loop for (option setting) on arguments
                                    when (equal option "-c") collect setting)))
      (when (string-prefix-p (concat name "=") given)
        (setq value (substring given (1+ (length name))))))
    value))

(defvar worktree-test--status " M"
  "What Git says of the state of a file.")

(defun worktree-test--call-noting (function)
  "Call FUNCTION with a folder that is a Worktree's, and what gives the programs
started since it was last called, each as a plist.  No program is started: what
Git is asked is answered as for a changed file.  The folder zdir of the Worktree
has the file guide.txt, and what version control and PATH look for."
  (let* ((directory (file-truename (file-name-as-directory (make-temp-file "worktree-test-" t))))
         (emacs-as-harness-worktree-root (concat directory "worktrees/"))
         (top (concat emacs-as-harness-worktree-root "ses_a/project/"))
         (bin (concat directory "bin/"))
         (exec-path (list "." bin))
         (process-environment (append (list "GIT_DIR" "GIT_WORK_TREE" "GIT_CONFIG_COUNT"
                                            "GIT_CONFIG_PARAMETERS" "GIT_CEILING_DIRECTORIES"
                                            (concat "PATH=.::" bin))
                                      process-environment))
         (buffers (buffer-list))
         (noted nil)
         (note (lambda (program arguments)
                 (let ((asked (seq-find (lambda (argument)
                                          (member argument '("ls-files" "status" "config" "diff"
                                                             "symbolic-ref" "rev-parse" "clone")))
                                        arguments)))
                   (push (list :program program :asked asked :arguments arguments
                               :in default-directory
                               :takes (worktree-test--git-takes arguments)
                               :monitor (worktree-test--git-setting "core.fsmonitor" arguments)
                               :filter (worktree-test--git-setting "filter.up.clean" arguments)
                               :submodule (worktree-test--git-setting "diff.submodule" arguments)
                               :tree (or (cl-some (lambda (argument)
                                                    (and (string-prefix-p "--work-tree=" argument)
                                                         (substring argument 12)))
                                                  arguments)
                                         (getenv "GIT_WORK_TREE"))
                               :path (getenv "PATH")
                               :pager (getenv "GIT_PAGER")
                               :fetch (getenv "GIT_NO_LAZY_FETCH"))
                         noted)
                   (pcase asked
                     ("ls-files" (concat (car (last arguments)) "\0"))
                     ("status" (concat worktree-test--status " zdir/guide.txt\0"))
                     ("config" "filter.up.clean\0")
                     ("symbolic-ref" "refs/heads/harness/ses_a\n")
                     ("rev-parse" (concat (make-string 40 ?a) "\n"))
                     (_ ""))))))
    (unwind-protect
        (cl-letf (((symbol-function 'process-file)
                   (lambda (program _ destination _ &rest arguments)
                     (let ((said (funcall note program arguments)))
                       (pcase (if (consp destination) (car destination) destination)
                         (`(:file ,file) (write-region said nil file nil 'silent))
                         ('t (insert said)))
                       0)))
                  ((symbol-function 'make-process)
                   (lambda (&rest given)
                     (funcall note (car (plist-get given :command)) (cdr (plist-get given :command)))
                     (error "No program is started"))))
          (worktree-test--write top ".git" "gitdir: elsewhere\n")
          (pcase-dolist (`(,file ,text)
                         '(("guide.txt" "A guide.\n") (".git/HEAD" "ref: refs/heads/x\n")
                           (".hg/requires" "") (".bzr/checkout/format" "") (".svn/entries" "")
                           ("CVS/Entries" "/guide.txt/1.1/x//\n") ("RCS/guide.txt,v" "head 1.1;\n")
                           ("SCCS/s.guide.txt" "") (".src/guide.txt,v" "")))
            (worktree-test--write (concat top "zdir/") file text))
          (dolist (name '("git" "sh" "grep" "xargs" "bwrap"))
            (dolist (folder (list (concat top "zdir/") top bin))
              (unless (and (equal name "bwrap") (equal folder bin))
                (worktree-test--write folder name "")
                (set-file-modes (concat folder name) #o755))))
          (save-window-excursion
            (funcall function top (lambda () (prog1 (reverse noted) (setq noted nil))))))
      (dolist (buffer (seq-difference (buffer-list) buffers))
        (when (buffer-file-name buffer)
          (with-current-buffer buffer (set-buffer-modified-p nil))
          (kill-buffer buffer)))
      (delete-directory directory t))))

(defun worktree-test--each (key programs)
  "The values of KEY in PROGRAMS, each once."
  (seq-uniq (mapcar (lambda (program) (plist-get program key)) programs)))

(defun worktree-test--bin ()
  "The folder of the programs that are none of a Worktree's."
  (concat (file-name-directory (directory-file-name emacs-as-harness-worktree-root)) "bin/"))

(defun worktree-test--spellings (home name)
  "Spellings of NAME, a folder's or a file's in the folder HOME, each with its label."
  (let ((under (substring name (length home))))
    `(("plain" . ,name)
      ("two slashes before it" . ,(concat "/" name))
      ("three" . ,(concat "//" name))
      ("two within it" . ,(concat home "/" under))
      ("quoted" . ,(concat "/:" name))
      ("quoted twice" . ,(concat "/:/:" name))
      ("quoted, with two slashes" . ,(concat "/:/" name))
      ("from the home folder" . ,(concat "~/" under))
      ("from there, quoted" . ,(concat "/:~/" under))
      ("up and down" . ,(concat home "d/../" under))
      ("by a dot" . ,(concat home "./" under))
      ("by a link" . ,(concat home "link/" under))
      ("by a link, quoted" . ,(concat "/:" home "link/" under))
      ("by the process" . ,(concat "/proc/self/root" name)))))

(defun worktree-test--call-spelling (function)
  "Call FUNCTION with a home folder, and what gives the calls of a remote file's
handler since it was last called.  The folder holds the Worktree ses_a/project
of the Project in project, and a link to itself."
  (let* ((home (file-truename (file-name-as-directory (make-temp-file "worktree-test-" t))))
         (process-environment (cons (concat "HOME=" home) process-environment))
         (abbreviated-home-dir nil)
         (emacs-as-harness-worktree-root (concat home "worktrees/"))
         (emacs-as-harness--conversations nil)
         (called nil)
         (file-name-handler-alist
          (cons (cons "\\`/\\(?:ssh\\|sg\\):"
                      (lambda (operation &rest arguments)
                        (let ((name (car arguments)))
                          (pcase operation
                            ((and 'file-remote-p
                                  (guard (string-match "\\`\\(/[^:]*:[^:]*:\\)\\(.*\\)" name)))
                             (if (eq (cadr arguments) 'localname)
                                 (match-string 2 name)
                               (match-string 1 name)))
                            ('file-name-as-directory
                             (if (string-suffix-p "/" name) name (concat name "/")))
                            (_ (push (cons operation arguments) called)
                               (error "No machine is asked"))))))
                file-name-handler-alist)))
    (unwind-protect
        (progn
          (worktree-test--write home "worktrees/ses_a/project/zdir/guide.txt" "")
          (worktree-test--write home "project/guide.txt" "")
          (worktree-test--write home "elsewhere/guide.txt" "")
          (make-symbolic-link (directory-file-name home) (concat home "link"))
          (cl-letf (((symbol-function 'emacs-as-harness--project-of)
                     (lambda (session-id)
                       (and (equal session-id "ses_a") (concat home "project/")))))
            (funcall function home (lambda () (prog1 (reverse called) (setq called nil))))))
      (delete-directory home t))))

; IO-93: Where a Worktree and its branch are, Format
; BR-74: A file in a Worktree belongs to the Project the Worktree is of, Rule
; BR-77: No command runs unconfined without the user's approval, Rule
; Confined commands and a separate Emacs, What Emacs's version control runs on a file of a Worktree
(deftest emacs-as-harness-a-folder-is-in-a-worktree-however-it-is-spelled ()
  (worktree-test--call-spelling
   (lambda (home calls)
     (let* ((top (concat home "worktrees/ses_a/project/"))
            (folder (concat top "zdir/"))
            (root (concat home "project/")))
       (make-symbolic-link (concat home "elsewhere") (concat folder "out"))
       (make-symbolic-link "/ssh:nohost.invalid:/x" (concat folder "remote"))
       (make-symbolic-link "loop" (concat folder "loop"))
       (pcase-dolist
           (`(,label ,name ,in ,of)
            (append
             (mapcar (pcase-lambda (`(,label . ,name)) (list label name top root))
                     (worktree-test--spellings home folder))
             `(("its top" ,top ,top ,root)
               ("with no slash" ,(directory-file-name folder) ,top ,root)
               ("not there" ,(concat folder "gone/deeper/") ,top ,root)
               ("not there, two slashes" ,(concat "/" folder "gone/deeper/") ,top ,root)
               ("a link to itself" ,(concat folder "loop/") ,top ,root)
               ("a link out" ,(concat folder "out/") nil nil)
               ("a link to another machine" ,(concat folder "remote/") nil nil)
               ("up out of it" ,(concat top "../../../elsewhere/") nil nil)
               ("beside the Worktrees" ,(concat home "worktrees-too/ses_a/project/") nil nil)
               ("where they are" ,(concat home "worktrees/") nil nil)
               ("beside a Worktree" ,(concat home "worktrees/ses_a/") nil nil)
               ("the Project" ,root nil nil)
               ("on another machine" "/ssh:nohost.invalid:/p/" nil nil)
               ("its name there" ,(concat "/ssh:nohost.invalid:" home "elsewhere/") nil nil)
               ("by way of another user" ,(concat "/sg:users:" folder) ,top nil)
               ("by way of another user, quoted there" ,(concat "/sg:users:/:" folder) ,top nil)
               ("that name quoted" ,(concat "/:/sg:users:" folder) nil nil))))
         (assert-equal (list in of) (list (emacs-as-harness--worktree-top name)
                                          (emacs-as-harness--worktree-project name))
                       (format "%s: %s" label name))
         (assert-equal nil (funcall calls) (concat label ": no other machine is asked")))
       (pcase-dolist (`(,label . ,name) (worktree-test--spellings home (concat folder "out/guide.txt")))
         (assert-equal nil (vc-call-backend 'Hg 'root name)
                       (concat label ": no other system is asked by a link out of it")))
       (cl-letf* ((real (symbol-function 'file-symlink-p))
                  ((symbol-function 'file-symlink-p)
                   (lambda (name)
                     (if (equal name "/proc/self/cwd")
                         (directory-file-name folder)
                       (funcall real name)))))
         (assert-equal (list top top nil)
                       (mapcar #'emacs-as-harness--worktree-top '("/:./" "/:." "/:"))
                       "quoted, from where Emacs runs"))
       ; Confined commands and a separate Emacs, A link that is led elsewhere between the look and the start
       (make-symbolic-link (concat home "elsewhere") (concat home "own"))
       (assert-equal nil (emacs-as-harness--vc-place (concat home "own/"))
                     "a link of the user's own, in no Worktree, keeps its name")
       (pcase-dolist (`(,name ,place ,change)
                      `(("out/" (nil . ,(concat home "elsewhere/"))
                         ,(lambda ()
                            (make-symbolic-link (directory-file-name folder) (concat folder "out") t)))
                        ("real/" (,top . ,(concat folder "real/"))
                         ,(lambda ()
                            (delete-directory (concat folder "real"))
                            (make-symbolic-link (concat home "elsewhere") (concat folder "real"))))))
         (make-directory (concat folder "real") t)
         (let ((followed (symbol-function 'emacs-as-harness--true-name))
               (times 0))
           (cl-letf (((symbol-function 'emacs-as-harness--true-name)
                      (lambda (name)
                        (prog1 (funcall followed name)
                          (when (= 1 (cl-incf times))
                            (funcall change))))))
             (assert-equal place (emacs-as-harness--vc-place (concat folder name))
                           (concat name " is followed once, and is another by then")))))
       (let* ((named (concat home "w\u00f6rk/"))
              (emacs-as-harness-worktree-root named)
              (bytes (encode-coding-string named 'utf-8)))
         (worktree-test--write named "ses_a/project/guide.txt" "")
         (assert-equal (list nil (concat named "ses_a/project/"))
                       (list (equal (emacs-as-harness--true-directory bytes)
                                    (emacs-as-harness--true-directory named))
                             (emacs-as-harness--worktree-top (concat bytes "ses_a/project/")))
                       "a name of the same folder that is no equal text, even with its links followed"))
       (let ((count 0))
         (cl-letf (((symbol-function 'file-attribute-file-identifier)
                    (lambda (attributes) (and attributes (list (cl-incf count) 1)))))
           (assert-equal top (emacs-as-harness--worktree-top folder)
                         "where the number of a folder is another each time")))
       (let ((emacs-as-harness-worktree-root (concat "/:/" home "worktrees")))
         (assert-equal top (emacs-as-harness--worktree-top folder)
                       "where the folder of the Worktrees is spelled otherwise"))
       (let ((emacs-as-harness-worktree-root (concat home "none/")))
         (assert-equal nil (emacs-as-harness--worktree-top folder)
                       "where there is no folder of Worktrees"))))))

; UL-22: Project, definition
; UC-109: Resume a conversation, Main success scenario step 1
; BR-51: Nothing goes to another machine without the user's agreement, Rule
; IO-146: OpenAI-style raw API interaction messages, Each field: buffers
(deftest emacs-as-harness-a-project-is-the-same-however-it-is-spelled ()
  (worktree-test--call-spelling
   (lambda (home calls)
     (let ((root (concat home "project/"))
           (emacs-as-harness--truenames (make-hash-table :test #'equal)))
       (pcase-dolist (`(,label . ,name) (worktree-test--spellings home root))
         (assert-equal (cond ((string-prefix-p "by " label)
                              (if (equal label "by a dot") root (string-remove-prefix "/:" name)))
                             ((equal label "from the home folder") name)
                             (t root))
                       (emacs-as-harness--plain-name name)
                       (concat label ": its name is made plain, and its links stay"))
         (assert-equal t (emacs-as-harness--names-project-p name root)
                       (concat label ": a transcript's name of it"))
         (with-temp-buffer
           (setq default-directory (concat name "sub/"))
           (assert-equal '(here here)
                         (list (emacs-as-harness--buffer-place
                                (current-buffer) "ses_a" (emacs-as-harness--top-names root) nil)
                               (progn
                                 (setq default-directory root)
                                 (emacs-as-harness--buffer-place
                                  (current-buffer) "ses_a" (emacs-as-harness--top-names name) nil)))
                         (concat label ": its Buffers")))
         (let ((file (concat home "ses_b.org")))
           (write-region (format (concat "#+TITLE: Conversation\n#+PROJECT: %s\n* Messages\n"
                                         "* Tool calls\n* Approvals\n* Branches\n\f\n")
                                 name)
                         nil file nil 'silent)
           (assert-equal (emacs-as-harness--plain-name name)
                         (plist-get (emacs-as-harness--read-transcript file) :root)
                         (concat label ": as it is read from a transcript")))
         (assert-equal (concat root "guide.txt") (emacs-as-harness--project-file name "guide.txt")
                       (concat label ": a file of it is found")))
       (dolist (name (list "/ssh:nohost.invalid:/p/" (concat "/ssh:nohost.invalid:/:" root)
                           (concat "/:/ssh:nohost.invalid:" root)))
         (assert-equal (list name nil)
                       (list (emacs-as-harness--plain-name name)
                             (emacs-as-harness--names-project-p name root))
                       (concat name " stays as it is, and is another")))
       (assert-equal nil (funcall calls) "no other machine is asked")))))

; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
; BR-89: read_buffer reads Emacs buffers and refuses undeclared operations, Rule and Examples 3 and 4
(deftest emacs-as-harness-a-password-file-is-one-however-it-is-spelled ()
  (worktree-test--call-spelling
   (lambda (home calls)
     (let ((file (concat home "project/guide.txt")))
       (add-name-to-file file (concat home "project/other"))
       (make-symbolic-link "/ssh:nohost.invalid:/x" (concat home "project/remote"))
       (cl-flet ((kept-out (visited)
                   (with-temp-buffer
                     (setq buffer-file-name visited buffer-file-truename visited)
                     (unwind-protect
                         (and (emacs-as-harness--password-buffer-p (current-buffer)) t)
                       (setq buffer-file-name nil)))))
         (pcase-dolist (`(,label . ,name) (worktree-test--spellings home file))
           (let ((auth-sources (list file)))
             (assert-equal t (kept-out name) (concat label ": a Buffer that visits it")))
           (let ((auth-sources (list name)))
             (assert-equal (list t nil)
                           (list (kept-out file) (kept-out (concat home "elsewhere/guide.txt")))
                           (concat label ": as auth-sources names it"))
             (assert-equal nil (emacs-as-harness--without-passwords (concat home "project/")
                                                                    (list "guide.txt"))
                           (concat label ": in a listing"))
             (assert-equal (format "guide.txt may hold passwords, and is not read")
                           (condition-case failure
                               (emacs-as-harness--read-project-file
                                (concat home "project/") "guide.txt" #'ignore)
                             (error (error-message-string failure)))
                           (concat label ": as a file of the Project"))))
         (pcase-dolist (`(,label . ,name) (worktree-test--spellings home (concat home "project/")))
           (let ((auth-sources (list file)))
             (assert-equal nil (emacs-as-harness--without-passwords name (list "guide.txt"))
                           (concat label ": in a listing of the Project by that name"))))
         (let ((auth-sources (list file)))
           (assert-equal '(t nil nil)
                         (list (kept-out (concat home "project/other"))
                               (kept-out (concat home "project/remote"))
                               (kept-out (concat "/ssh:nohost.invalid:" file)))
                         "its other name, a link to another machine, and a file there")))
       (assert-equal nil (funcall calls) "no other machine is asked")))))

; BR-77: No command runs unconfined without the user's approval, Rule
; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 9
; Confined commands and a separate Emacs, Emacs asks git status of a file it visits
(deftest emacs-as-harness-a-file-of-a-worktree-is-of-no-repository-made-there ()
  (worktree-test--call-noting
   (lambda (top programs)
     (make-symbolic-link top (concat (file-name-directory (directory-file-name (worktree-test--bin)))
                                     "link"))
     (pcase-dolist (`(,planted ,folder)
                    `((t ,(concat top "zdir/"))
                      (t ,(concat (file-name-directory (directory-file-name (worktree-test--bin)))
                                  "link/zdir/"))
                      (nil ,(concat top "zdir/"))))
       (unless planted
         (delete-directory (concat top "zdir/.git") t))
       (with-current-buffer (find-file-noselect (concat folder "guide.txt"))
         (pcase-dolist (`(,name . ,does)
                        `(("visited" . ,#'ignore)
                          ("reverted" . ,(lambda () (revert-buffer t t)))
                          ("saved" . ,(lambda ()
                                        (goto-char (point-max))
                                        (insert "More.\n")
                                        (save-buffer)))))
           (funcall does)
           (let ((started (funcall programs))
                 (what (format "%s in %s, %s a repository beside it" name folder
                               (if planted "with" "without"))))
             ; BR-77: No command runs unconfined without the user's approval, Rule
             (assert-equal (list (list (concat (worktree-test--bin) "git"))
                                 (list (concat top ".git")) (list top) '("false"))
                           (list (worktree-test--each :program started)
                                 (worktree-test--each :takes started)
                                 (worktree-test--each
                                  :tree (seq-remove (lambda (program)
                                                      (equal (plist-get program :asked) "config"))
                                                    started))
                                 (worktree-test--each :monitor started))
                           (concat what ": Git alone is started, on the Worktree's repository, with no monitor"))
             ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
             (let ((states (seq-filter (lambda (program)
                                         (equal (plist-get program :asked) "status"))
                                       started)))
               (assert-equal '("") (worktree-test--each :filter states)
                             (concat what ": no filter is run"))
               (assert-equal '("zdir/guide.txt")
                             (seq-uniq (mapcar (lambda (program)
                                                 (car (last (plist-get program :arguments))))
                                               states))
                             (concat what ": the file is asked for by its name in the Worktree")))))
         ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
         (assert-equal " Git:harness/ses_a" (substring-no-properties vc-mode)
                       "the mode line gives the Worktree's branch, and that the file is edited")
         (set-buffer-modified-p nil)
         (kill-buffer)))
     (let ((elsewhere (concat (file-name-directory (directory-file-name (worktree-test--bin)))
                              "guide.txt")))
       (worktree-test--write (file-name-directory elsewhere) "guide.txt" "")
       (delete-file (concat top "zdir/guide.txt"))
       (make-symbolic-link elsewhere (concat top "zdir/guide.txt"))
       (funcall programs)
       (vc-call-backend 'Hg 'registered (concat top "zdir/guide.txt"))
       ; BR-77: No command runs unconfined without the user's approval, Rule
       (assert-equal nil (funcall programs)
                     "a link out of the Worktree is asked of no other system beside it")))))

; BR-77: No command runs unconfined without the user's approval, Rule
; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
(deftest emacs-as-harness-version-control-in-a-worktree-asks-its-own-repository ()
  (worktree-test--call-noting
   (lambda (top programs)
     (let ((own (list (concat (worktree-test--bin) "git") (concat top ".git") top "false" "short" nil))
           (keys '(:program :takes :tree :monitor :submodule :filter))
           (default-directory (concat top "zdir/")))
       (cl-flet ((given (&rest keys)
                   (let ((started (funcall programs)))
                     (assert-equal 1 (length started) "one program is started")
                     (mapcar (lambda (key) (plist-get (car started) key)) keys))))
         (with-temp-buffer
           (setq default-directory (concat top "zdir/"))
           (vc-git-command t 0 (concat default-directory "guide.txt") "diff")
           ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
           (assert-equal own (apply #'given keys)
                         "a command of the user's, with the filters as they are set")
           (let ((process-environment (cons "GIT_CONFIG_PARAMETERS='filter.up.clean=c'"
                                            process-environment)))
             (vc-git-command t 0 nil "diff")
             (assert-equal (append (butlast own) '("c")) (apply #'given keys)
                           "with the settings Emacs was given"))
           (ignore-errors (vc-do-async-command " *worktree-test*" default-directory
                                               vc-git-program "diff"))
           (kill-buffer " *worktree-test*")
           (assert-equal own (apply #'given keys)
                         "one that Emacs does not wait for")
           (vc-git--out-ok "ls-files" "--" "guide.txt")
           (assert-equal own (apply #'given keys) "what Emacs asks by itself")
           ; Confined commands and a separate Emacs, What Emacs's version control runs on a file of a Worktree
           (dolist (before '("/:" "/" "/:/:/" "/sg:users:"))
             (let ((default-directory (concat before top "zdir/")))
               (vc-git--out-ok "ls-files" "--" "guide.txt")
               (assert-equal own (apply #'given keys) (concat "with " before " before the folder's name"))
               (vc-git-state (concat default-directory "guide.txt"))
               (assert-equal '("" "zdir/guide.txt")
                             (let ((status (car (last (funcall programs)))))
                               (list (plist-get status :filter)
                                     (car (last (plist-get status :arguments)))))
                             "and before the file's")))
           ; Confined commands and a separate Emacs, What an environment bound for one Buffer does in another
           (let ((other (generate-new-buffer " *worktree-test*")))
             (unwind-protect
                 (progn
                   (setq-local process-environment (copy-sequence process-environment))
                   (vc-git-command other 0 nil "ls-files")
                   (assert-equal own (apply #'given keys)
                                 "from a Buffer with an environment of its own, to another"))
               (kill-local-variable 'process-environment)
               (kill-buffer other)))
           ; Confined commands and a separate Emacs, A link that is led elsewhere between the look and the start
           (let* ((elsewhere (concat (file-name-directory (directory-file-name (worktree-test--bin)))
                                     "elsewhere/"))
                  (default-directory (concat top "zdir/out/"))
                  (file (concat default-directory "guide.txt"))
                  (there (list elsewhere (concat elsewhere ".git") nil "guide.txt")))
             (worktree-test--write elsewhere ".git/HEAD" "")
             (worktree-test--write elsewhere "guide.txt" "")
             (make-symbolic-link elsewhere (concat top "zdir/out"))
             (pcase-dolist (`(,name . ,asks)
                            `(("its state" . ,(lambda () (vc-git-state file)))
                              ("its state, from another folder" . ,(lambda ()
                                                                   (let ((default-directory top))
                                                                     (vc-git-state file))))
                              ("what Emacs asks" . ,(lambda ()
                                                      (vc-git--out-ok "ls-files" "--" "guide.txt")))
                              ("a command of the user's" . ,(lambda ()
                                                              (vc-git-command t 0 file "diff")))))
               (funcall asks)
               (assert-equal there
                             (let ((started (car (last (funcall programs)))))
                               (append (mapcar (lambda (key) (plist-get started key))
                                               '(:in :takes :tree))
                                       (last (plist-get started :arguments))))
                             (concat "by a link out of the Worktree, " name
                                     " is asked where the link led as it was looked at")))
             (let ((name " *worktree-test*"))
               (pcase-dolist (`(,label ,output ,status) `(("by its name" ,name 0)
                                                          ("itself" ,(get-buffer-create name) 0)
                                                          ("with its errors apart" (,name nil) 0)
                                                          ("not waited for" ,name async)))
                 (ignore-errors (vc-git-command output status file "diff"))
                 (assert-equal (list elsewhere default-directory)
                               (list (plist-get (car (last (funcall programs))) :in)
                                     (buffer-local-value 'default-directory (get-buffer name)))
                               (concat "the Buffer of the output, given " label
                                       ", has the folder by the name its files have")))
               (with-current-buffer name
                 (vc-git-command t 0 nil "diff")
                 (assert-equal elsewhere (plist-get (car (last (funcall programs))) :in)
                               "and what is asked from there is looked at again"))
               (cl-letf (((symbol-function 'process-file)
                          (lambda (&rest _) (kill-buffer name) 0)))
                 (assert-equal 0 (condition-case nil
                                     (vc-git-command name 0 file "diff")
                                   (error 'failed))
                               "where that Buffer is killed meanwhile"))))
           (let ((default-directory top))
             (dolist (command '("diff" "diff-index" "difftool" "status"))
               (vc-git-command t 0 nil command "HEAD")
               (vc-git--out-ok command "HEAD")
               (let ((started (funcall programs)))
                 (assert-equal 2 (length started) "two programs are started")
                 (dolist (program started)
                   (assert-equal (list command "--ignore-submodules=all" "HEAD")
                                 (last (plist-get program :arguments) 3)
                                 (concat command " looks into no submodule")))))
             (vc-git-state (concat top "zsub"))
             (assert-equal '("--ignore-submodules=all")
                           (seq-filter (lambda (argument)
                                         (string-prefix-p "--ignore-submodules" argument))
                                       (plist-get (car (last (funcall programs))) :arguments))
                           "nor does the state of one")
             (pcase-dolist (`(,command ,why)
                            '(("diff --cached --quiet" "what is to be committed is given whole")
                              ("commit -m status" "a commit is given its message as it is")))
               (apply #'vc-git-command t 0 nil (split-string command))
               (assert-equal (list (split-string command))
                             (mapcar (lambda (program) (last (plist-get program :arguments) 3))
                                     (funcall programs))
                             why)))
           ; Git snapshots of a working tree, What an inherited variable makes Git write to
           (vc-git--out-ok "clone" "there" "here")
           (assert-equal '(("--no-pager" "clone" "there" "here") nil) (given :arguments :tree)
                         "a clone is made elsewhere, and is left as it is"))
         (with-temp-buffer
           (setq default-directory (file-name-directory (directory-file-name
                                                         emacs-as-harness-worktree-root)))
           (vc-git-command t 0 nil "diff")
           (assert-equal '("git" nil nil nil nil nil) (apply #'given keys)
                         "outside the Worktrees nothing is changed")))))))

; BR-77: No command runs unconfined without the user's approval, Rule
(deftest emacs-as-harness-a-search-by-git-in-a-worktree-asks-its-own-repository ()
  (worktree-test--call-noting
   (lambda (top programs)
     (let ((default-directory top)
           (compilation-buffer-name-function (lambda (_) "*worktree-test*")))
       (unwind-protect
           (pcase-dolist (`(,name . ,search)
                          `(("a search" . ,(lambda () (vc-git-grep "guide" "*" (concat top "zdir/"))))
                            ("the same again" . ,(lambda ()
                                                   (with-current-buffer "*worktree-test*"
                                                     (recompile))))
                            ("with an environment of the Buffer's" . ,(lambda ()
                                                                        (with-temp-buffer
                                                                          (setq default-directory top)
                                                                          (setq-local process-environment
                                                                                      (copy-sequence process-environment))
                                                                          (vc-git-grep "guide" "*" (concat top "zdir/")))))
                            ("by a quoted name" . ,(lambda ()
                                                     (vc-git-grep "guide" "*" (concat "/:" top "zdir/"))))
                            ("a line of the user's" . ,(lambda ()
                                                        (let ((default-directory (concat top "zdir/")))
                                                          (vc-git-grep "git grep guide"))))))
             (ignore-errors (funcall search))
             (assert-equal (list (list (concat top ".git") "false" (worktree-test--bin)))
                           (mapcar (lambda (program)
                                     (mapcar (lambda (key) (plist-get program key))
                                             '(:takes :monitor :path)))
                                   (seq-filter (lambda (program)
                                                 (string-match-p "git .*grep"
                                                                 (string-join (plist-get program :arguments) " ")))
                                               (funcall programs)))
                           name))
           (make-symbolic-link (worktree-test--bin) (concat top "zdir/out"))
           (funcall programs)
           (ignore-errors (vc-git-grep "guide" "*" (concat top "zdir/out/")))
           ; Confined commands and a separate Emacs, A link that is led elsewhere between the look and the start
           (assert-equal (list (worktree-test--bin) nil)
                         (let ((started (car (last (funcall programs)))))
                           (list (plist-get started :in) (plist-get started :tree)))
                         "by a link out of the Worktree, it starts where the link led")
           (dolist (line (list (concat "cd " (worktree-test--bin) " && git grep -n cd")
                               "git -C /elsewhere grep -n x"
                               "git --no-pager -C /elsewhere grep -n x"))
             (funcall programs)
             (ignore-errors (compilation-start line 'grep-mode))
             (assert-equal (list (list nil "false" (worktree-test--bin) "1" "cat"))
                           (mapcar (lambda (program)
                                     (mapcar (lambda (key) (plist-get program key))
                                             '(:tree :monitor :path :fetch :pager)))
                                   (funcall programs))
                           (concat line ", which names its own folder")))
           (dolist (line '("git grep -n cd" "git --no-pager grep -n -e x\\ -C -- '*'"
                           "git -c color.ui=never grep -n x"))
             (funcall programs)
             (ignore-errors (compilation-start line 'grep-mode))
             (assert-equal (list top)
                           (mapcar (lambda (program) (plist-get program :tree)) (funcall programs))
                           line))
         (when (get-buffer "*worktree-test*")
           (kill-buffer "*worktree-test*")))))))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
(deftest emacs-as-harness-saving-a-file-of-a-worktree-does-not-mark-it-resolved ()
  (worktree-test--call-noting
   (lambda (top programs)
     (let ((worktree-test--status "UU")
           (elsewhere (concat (file-name-directory (directory-file-name emacs-as-harness-worktree-root))
                              "elsewhere/")))
       (worktree-test--write elsewhere ".git/HEAD" "ref: refs/heads/x\n")
       (pcase-dolist (`(,name ,folder ,adds) `(("in a Worktree" ,(concat top "zdir/") 0)
                                               ("elsewhere" ,elsewhere 1)))
         (worktree-test--write folder "guide.txt" "<<<<<<< a\nA\n=======\nB\n>>>>>>> b\n")
         (cl-flet ((added ()
                     (seq-count (lambda (program) (member "add" (plist-get program :arguments)))
                                (funcall programs))))
           (with-current-buffer (find-file-noselect (concat folder "guide.txt"))
             (assert-equal t smerge-mode (concat name ", the conflict is shown"))
             (erase-buffer)
             (insert "A and B\n")
             (added)
             (save-buffer)
             (assert-equal adds (added) (concat name ", what saving adds"))
             (vc-git-mark-resolved (list buffer-file-name))
             (assert-equal 1 (added) (concat name ", what the user's command adds")))))))))

; BR-77: No command runs unconfined without the user's approval, Rule
(deftest emacs-as-harness-its-own-programs-are-none-of-the-worktree-s ()
  (worktree-test--call-noting
   (lambda (top programs)
     (let ((bin (worktree-test--bin))
           (default-directory (concat top "zdir/")))
       (emacs-as-harness--run-git top nil "status")
       (assert-equal (list (concat bin "git")) (worktree-test--each :program (funcall programs))
                     "Git, as the harness runs it")
       (emacs-as-harness--ask-git default-directory)
       ; Confined commands and a separate Emacs, Git fetches what a repository lacks as it lists its files
       (assert-equal (list (concat bin "git") (concat top "zdir/.git") "1")
                     (let ((asked (car (last (funcall programs)))))
                       (mapcar (lambda (key) (plist-get asked key)) '(:program :takes :fetch)))
                     "a repository in the Worktree is asked itself, and fetches nothing")
       (let ((grep-program "grep"))
         (ignore-errors (emacs-as-harness--grep top '("zdir/guide.txt") "x" #'ignore)))
       (let ((started (car (last (funcall programs)))))
         (assert-equal (list (concat bin "sh") bin)
                       (list (plist-get started :program) (plist-get started :path))
                       "the shell, and where it finds grep and xargs"))
       (assert-equal "cannot try an Extension: bubblewrap (bwrap) is not installed"
                     (condition-case failure
                         (emacs-as-harness--try-extension
                          "worktree-test-tried"
                          ";;; -*- lexical-binding: t -*-\n(provide 'worktree-test-tried)\n" #'ignore)
                       (error (error-message-string failure)))
                     "bubblewrap is not the Worktree's")))))
