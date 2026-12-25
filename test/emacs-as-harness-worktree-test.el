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
  "Where IO-87 has the Worktree of SESSION-ID."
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

; UC-76: Change a project in a Worktree, Main success scenario step 1 and Minimal guarantee
; IO-87: Where a Worktree and its branch are, Format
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
       ; UC-76: Change a project in a Worktree, Minimal guarantee
       (assert-equal before after "what the user has is as it was")
       ; ADR-10: Let the harness, not a model's command, write to Git, Decision
       (assert-equal '(nil nil) (list (file-exists-p (concat directory "hook-ran"))
                                      (file-exists-p (concat directory "their-index")))
                     "no hook runs, and no other index is written")
       ; IO-87: Where a Worktree and its branch are, Format
       (assert-equal t (file-directory-p tree) "the Worktree is where IO-87 has it")
       (assert-equal (concat "refs/heads/" branch "\n")
                     (worktree-test--git tree "symbolic-ref" "HEAD")
                     "on its branch")
       ; UC-76: Change a project in a Worktree, Main success scenario step 1
       (assert-equal (assoc-delete-all "ignored" (worktree-test--files root))
                     (worktree-test--files tree)
                     "every file but the ignored one is as in the Project, a tracked one .gitignore names too")
       ; UC-76: Change a project in a Worktree, Minimal guarantee
       (assert-equal nil (directory-files (concat directory "tmp") nil "\\`emacs-as-harness-index-")
                     "the temporary index is gone")
       (assert-equal "" (worktree-test--git tree "status" "--porcelain")
                     "nothing is uncommitted in the Worktree")
       ; ADR-10: Let the harness, not a model's command, write to Git, Decision
       (assert-equal (concat "emacs-as-harness emacs-as-harness "
                             (worktree-test--git root "rev-parse" "HEAD"))
                     (worktree-test--git root "log" "-1" "--format=%an %cn %P" branch)
                     "the harness's one commit on the one checked out")))))

; UC-76: Change a project in a Worktree, Main success scenario step 1
(deftest emacs-as-harness-change-needs-no-commit-and-no-name ()
  (dolist (committed '(nil t))
    (worktree-test--call
     (lambda (_ root)
       (when committed
         (worktree-test--commit root "old" "a\n"))
       (worktree-test--git root "config" "user.useConfigOnly" "true")
       (worktree-test--write root "new" "b\n")
       (let ((given (car (worktree-test--start (lambda () "Change it")))))
         ; UC-76: Change a project in a Worktree, Main success scenario step 1
         (assert-equal "b\n" (and (stringp given)
                                  (worktree-test--read
                                   (concat (worktree-test--tree given) "new")))
                       (format "the Worktree is made, committed: %s" committed)))))))

; UC-76: Change a project in a Worktree, Main success scenario step 1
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
         ; UC-76: Change a project in a Worktree, Main success scenario step 1
         (assert-equal (worktree-test--files linked)
                       (and (stringp given) (worktree-test--files tree))
                       "the Worktree has the linked worktree's files as they are"))))))

; UC-76: Change a project in a Worktree, Main success scenario step 1
(deftest emacs-as-harness-change-reads-ids-among-warnings ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (worktree-test--git root "config" "core.fsync" "unheard-of")
     (let ((given (car (worktree-test--start (lambda () "Change it")))))
       ; UC-76: Change a project in a Worktree, Main success scenario step 1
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

; UC-76: Change a project in a Worktree, Minimal guarantee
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
         ; UC-76: Change a project in a Worktree, Minimal guarantee
         (assert-equal (list t t)
                       (list (stringp given) (equal before (worktree-test--read index)))
                       "the submodule's index is as it was"))))))

; UC-76: Change a project in a Worktree, Minimal guarantee
(deftest emacs-as-harness-change-leaves-the-configuration ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "a" "a\n")
     (worktree-test--git root "config" "worktree.useRelativePaths" "true")
     (let* ((config (concat root ".git/config"))
            (before (worktree-test--read config))
            (cancelled (car (worktree-test--start (lambda () ""))))
            (given (car (worktree-test--start (lambda () "Change it")))))
       ; UC-76: Change a project in a Worktree, Minimal guarantee
       (assert-equal (list nil t before)
                     (list cancelled (stringp given) (worktree-test--read config))
                     "the repository's configuration is as it was")))))

; UC-76: Change a project in a Worktree, Main success scenario step 1
(deftest emacs-as-harness-change-takes-a-file-outside-a-sparse-checkout ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "in/a" "a\n" "out/b" "b\n")
     (worktree-test--git root "sparse-checkout" "set" "in")
     (worktree-test--write root "out/stray" "mine\n")
     (let ((given (car (worktree-test--start (lambda () "Change it")))))
       ; UC-76: Change a project in a Worktree, Main success scenario step 1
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

; UC-76: Change a project in a Worktree, Extensions 1a, 1e, and 2a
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
      ; UC-76: Change a project in a Worktree, Extension 2a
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
; UC-76: Change a project in a Worktree, Extensions 1b and 1c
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
     ; UC-76: Change a project in a Worktree, Extension 1b
     (assert-equal '(nil ("Set emacs-as-harness-model before starting a Conversation.") nil)
                   (let ((emacs-as-harness-model nil))
                     (worktree-test--start (lambda () "Change it")))
                   "no model")
     (assert-equal '("" 1 nil) (worktree-test--left directory root)
                   "neither makes anything")
     ; UC-76: Change a project in a Worktree, Extension 1c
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
; IO-86: Arguments and results of the editing Tools, Each field: error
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
; IO-86: Arguments and results of the editing Tools, Each field: target and error
; UC-76: Change a project in a Worktree, Extension 3a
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
         ; IO-86: Arguments and results of the editing Tools, Each field: error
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

; UC-78: Merge a Worktree's changes into the project, Success guarantee
; IO-51: Tool interaction messages, Each field: message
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
       ; IO-51: Tool interaction messages, Each field: message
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
       ; UC-78: Merge a Worktree's changes into the project, Success guarantee
       (assert-equal nil (directory-files (concat tree "lib/in") nil
                                          directory-files-no-dot-files-regexp)
                     "nothing is written in its folder")
       (worktree-test--use id '("write_file" (target . "lib/inner") (text . "b\n")))
       ; IO-51: Tool interaction messages, Each field: message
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
; IO-51: Tool interaction messages, Each field: message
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
       ; IO-51: Tool interaction messages, Each field: message
       (assert-equal '("a is not changed: its change cannot be shown")
                     (worktree-test--use
                      id '("edit_file" (target . "a") (old . "one") (new . "1")))
                     "a change that cannot be shown is not made"))
     ; IO-86: Arguments and results of the editing Tools, Each field: content
     (assert-equal "one Two two\naaa\n" (worktree-test--read (concat tree "a"))
                   "the file is unchanged then too"))))

; BR-21: write_file writes a whole Worktree file, Rule and Example 1
; IO-86: Arguments and results of the editing Tools, Each field: content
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
       ; IO-86: Arguments and results of the editing Tools, Each field: content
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

; UI-110: The view of one Conversation, case 4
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
               ; UI-110: The view of one Conversation, case 4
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

; UC-76: Change a project in a Worktree, Main success scenario step 3 and Minimal guarantee
; UI-110: The view of one Conversation, case 4
; IO-86: Arguments and results of the editing Tools, Each field: content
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
                 ; IO-86: Arguments and results of the editing Tools, Each field: content
                 (assert-equal "@@ -1,2 +1,3 @@\n one\n-two\n+2\n+3\n" (car given)
                               "the provider is sent the diff"))
               ; UI-110: The view of one Conversation, case 4
               (assert-equal lines (funcall shown id) "a line for each edit")
               ; UI-110: The view of one Conversation, case 4
               ; IO-51: Tool interaction messages, Each field: message
               (assert-equal
                "edit_file a.el"
                (car (emacs-as-harness--shown-messages
                      (list (list '(role . "assistant") '(content . "")
                                  (cons 'tool_calls
                                        (vector (json-parse-string
                                                 "{\"id\":\"c\",\"function\":{\"name\":\"edit_file\",\"arguments\":\"{\\\"target\\\":\\\"a.el\\\"}\"}}"))))
                            '((role . "tool")
                              (content . "{\"type\":\"error\",\"operation\":\"edit_file\",\"message\":\"no result: the Tool call was interrupted, and may or may not have been carried out\"}")))))
                "an edit that may have been made is not said to be unmade")
               ; UI-110: The view of one Conversation, case 4
               (assert-equal
                '("edit_file a.el, not changed" "edit_file a.el" "edit_file @@x: +2 -0")
                (list (worktree-test--line "a.el" 'refusal "this Conversation has no Worktree")
                      (worktree-test--line "a.el" 'error "no result in 300 seconds")
                      (worktree-test--line "@@x" 'result "@@x is new, with 2 lines"))
                "refused, out of time, and a new file whose name looks like a hunk")
               ; UC-76: Change a project in a Worktree, Minimal guarantee
               (assert-equal before (worktree-test--state root) "the Project is as it was")
               (let ((transcript (plist-get (emacs-as-harness-conversation id) :transcript)))
                 (kill-buffer (cdr (assoc id emacs-as-harness-views--views)))
                 (setq emacs-as-harness--conversations nil
                       emacs-as-harness-views--views nil)
                 (emacs-as-harness--resume transcript (emacs-as-harness--default-provider)))
               ; UI-110: The view of one Conversation, case 4
               (assert-equal lines (funcall shown id) "the same once resumed")))
         (dolist (buffer (seq-difference (buffer-list) buffers))
           (kill-buffer buffer)))))))

; UC-76: Change a project in a Worktree, Extension 2a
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
       ; UC-76: Change a project in a Worktree, Extension 2a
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
     ; UC-76: Change a project in a Worktree, Extension 2a, "which holds no message"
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

; UC-76: Change a project in a Worktree, Extension 2b
; UC-73: Resume a conversation, Main success scenario and Extension 2c
; UI-111: The words that ask which Conversation to resume, its words and fourth example
; UI-113: The list of Conversations, case 2
; IO-65: The events an Extension can follow, Each field: type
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
               ; UI-111: The words that ask which Conversation to resume, fourth example
               (assert-equal
                t (and (= 1 (length offered))
                       (string-match-p (format "\\`no message yet ([-0-9]+ [:0-9]+, %s)\\'" id)
                                       (car offered))
                       t)
                (format "the one with a Worktree alone is offered: %S" offered))
               ; UC-73: Resume a conversation, Extension 2c
               (assert-equal 'waiting (plist-get (emacs-as-harness-conversation id) :status)
                             "it waits")
               ; UI-113: The list of Conversations, case 2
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
                     ; UC-73: Resume a conversation, Extension 2c
                     (assert-equal 'unwritten (emacs-as-harness-send-message id "Now")
                                   "the first message is not written")))
                 (with-current-buffer (cdr (assoc id emacs-as-harness-views--views))
                   (goto-char (point-max))
                   (insert "Now")
                   (emacs-as-harness-views-send)
                   ; UI-110: The view of one Conversation, "The field is emptied once the message is in the canonical Org transcript"
                   (assert-equal nil (emacs-as-harness-views--draft-p) "the field is emptied")))
               ; UC-73: Resume a conversation, Extension 2c
               (assert-equal '(((role . "system") (content . "Ours.\n"))
                               ((role . "user") (content . "Now")))
                             sent
                             "its first message goes with the Worktree's AGENTS.md")
               ; IO-65: The events an Extension can follow, Each field: type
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
; UC-73: Resume a conversation, Main success scenario step 1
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
       (dolist (place (list tree (concat tree "sub/") (concat directory "linked/")))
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
                                         'emacs-as-harness-start-conversation))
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
A response is a text, or a list of Tool names, each asked for with no
arguments.  Where none is left, it answers \"done\"."
  (lambda (_messages answer &rest _)
    (let ((response (if responses (pop responses) "done")))
      (run-at-time 0 nil
                   (if (stringp response)
                       (lambda () (funcall answer response nil))
                     (lambda () (funcall answer nil (worktree-test--calls response))))))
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

; UC-75: Get the model's answer in a Conversation, Main success scenario step 4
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
       ; UL-14: Snapshot, definition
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

; UC-75: Get the model's answer in a Conversation, Main success scenario step 4
; UL-14: Snapshot, definition
(deftest emacs-as-harness-a-snapshot-holds-the-model-s-edit ()
  (worktree-test--call
   (lambda (_ root)
     (worktree-test--commit root "a" "old\n")
     (let* ((session-id (car (worktree-test--start (lambda () "Change it"))))
            (tree (worktree-test--tree session-id))
            (head (worktree-test--git tree "rev-parse" "HEAD")))
       (emacs-as-harness-stop-conversation session-id)
       (worktree-test--use session-id '("write_file" (target . "a") (text . "new\n")))
       ; UL-14: Snapshot, definition
       (assert-equal '(("a" "new\n"))
                     (worktree-test--files-of
                      root (worktree-test--snapshot session-id 1))
                     "the Snapshot has the edit")
       ; IO-25: Where a Snapshot is kept, the paragraph on the writer
       (assert-equal head
                     (worktree-test--git
                      root "rev-parse" (concat (worktree-test--snapshot session-id 1) "^"))
                     "over the commit of the Worktree")))))

; IO-45: Canonical transcript message encoding, Each field: snapshot
; UC-73: Resume a conversation, Main success scenario step 2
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
       ; IO-45: Canonical transcript message encoding, third Example
       (assert-equal t (and (string-match-p
                             (format ":role: assistant\n:content: seen\n:snapshot: %s\n:END:\n"
                                     (worktree-test--snapshot session-id 1))
                             (worktree-test--read transcript))
                            t)
                     "the answer names its ref, and a request to a Tool is no answer")
       (setq emacs-as-harness--conversations nil)
       (emacs-as-harness--resume transcript (emacs-as-harness--default-provider))
       (cl-letf (((symbol-function 'emacs-as-harness--http-post)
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
       ; IO-45: Canonical transcript message encoding, Each field: snapshot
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
          (and (string-match-p ":role: assistant\n:content: done\n:END:\n\\* Tool calls" transcript)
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
            ; UI-66: The command that stops a Conversation
            (emacs-as-harness-stop-conversation session-id)
            ; UC-75: Get the model's answer in a Conversation, Extension 4a
            (assert-equal '(waiting t ("assistant" . "done"))
                          (worktree-test--answered session-id)
                          "C-c C-k adds the answer at once"))
          (worktree-test--wait
           (lambda () (eq 'waiting (worktree-test--status session-id))))
          session-id)))))

; UC-75: Get the model's answer in a Conversation, Extension 4a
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
             ; UC-75: Get the model's answer in a Conversation, Extension 4a
             (assert-equal '(waiting t ("assistant" . "done"))
                           (worktree-test--answered session-id)
                           (format "%s: shown, written, and waiting" case))
             ; UC-75: Get the model's answer in a Conversation, Extension 4a
             (assert-equal '(answered)
                           (seq-filter (lambda (event) (memq event '(answered stopped failed)))
                                       events)
                           (format "%s: answered, and not stopped" case))
             ; UC-75: Get the model's answer in a Conversation, Extension 4a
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

; UC-75: Get the model's answer in a Conversation, Main success scenario step 4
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
         ; UC-75: Get the model's answer in a Conversation, Main success scenario step 4
         (assert-equal '(running running nil) meanwhile
                       "a timer goes on, and nothing is sent in between")
         (assert-equal (list (worktree-test--snapshot session-id 1))
                       (worktree-test--refs root)
                       "and the Snapshot is saved"))))))

; UL-14: Snapshot, definition
; IO-87: Where a Worktree and its branch are, the paragraph on the writer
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
             ; IO-87: Where a Worktree and its branch are, the paragraph on the writer
             (assert-equal kept
                           (mapcar #'car (worktree-test--files tree))
                           "the Worktree lacks the new large files")
             (setq told nil)
             (let ((plain (worktree-test--open root)))
               ; UL-14: Snapshot, definition
               (assert-equal kept
                             (split-string (worktree-test--git
                                            root "-c" "core.quotePath=false" "ls-tree" "-r" "-z" "--name-only"
                                            (worktree-test--snapshot plain 1))
                                           "\0" t)
                             "the Snapshot lacks them too"))
             ; UC-75: Get the model's answer in a Conversation, Main success scenario step 4
             (assert-equal nil (seq-filter (lambda (line) (string-match-p "Left out" line)) told)
                           "a Snapshot says nothing of them"))))))))
