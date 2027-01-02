;;; -*- lexical-binding: t -*-
; AGENTS.md, How we test, "There is one set for each outside system we work with, such as Git."
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'real-systems)

(defconst bubblewrap-patience 120
  "Seconds waited for what is not to run out of time")

(defun bubblewrap-start (session-id tree command)
  "Request COMMAND for SESSION-ID in the Worktree TREE.  Give what drops it, and
what gives the content or the error of its result, nil until then."
  (let* ((given nil)
         (drop (emacs-as-harness--carry-out
                (list :session-id session-id :root (directory-file-name tree)) "run_command"
                (json-serialize `((command . ,command)))
                (lambda (message) (setq given message)))))
    (cons drop
          (lambda ()
            (let ((said (if (stringp given)
                            (json-parse-string given :object-type 'alist)
                          given)))
              (or (alist-get 'content said) (alist-get 'message said)))))))

(defun bubblewrap-run (session-id tree command)
  "The content or the error that COMMAND gives"
  (let ((given (cdr (bubblewrap-start session-id tree command))))
    (acceptance-wait bubblewrap-patience (format "the end of %s" command) given)
    (funcall given)))

(defun bubblewrap-busy-until (predicate what)
  "Wait until PREDICATE holds, and let Emacs read no output meanwhile"
  ; How to write tests here, and how not to, What a test of output Emacs has not read can be fooled by
  (let ((deadline (+ (float-time) bubblewrap-patience)))
    (while (and (not (funcall predicate)) (< (float-time) deadline)))
    (unless (funcall predicate)
      (error "%s did not come in %d seconds" what bubblewrap-patience))))

(defun bubblewrap-conversation (root)
  "Start a Conversation in ROOT, and give its session_id and its Worktree"
  (let ((session-id (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Change it")))
                      (emacs-as-harness--start-conversation root))))
    (doubles-run-until
     (lambda ()
       (eq 'waiting (plist-get (emacs-as-harness-conversation session-id) :status)))
     "the answer")
    (list session-id
          (file-name-as-directory (emacs-as-harness--make-worktree session-id root)))))

(defun bubblewrap-project (project)
  "What the user has in PROJECT"
  (list (acceptance-git project "status" "--porcelain" "--untracked-files=all"
                        "--ignore-submodules=all")
        (acceptance-git project "ls-files" "--stage")
        (acceptance-git project "rev-parse" "main")
        (acceptance-git project "symbolic-ref" "HEAD")
        (acceptance-bytes (concat project "a"))))

(defun bubblewrap-reached (output)
  "The names of what the probe says in OUTPUT it reached"
  (cl-loop for line in (split-string output "\n")
           when (string-prefix-p "reached: " line)
           collect (substring line (length "reached: "))))

; IO-95: What a Confined command can see, Each field
; UC-36: Let a model run a project's commands, Minimal guarantee
; BR-26: Commands run only in a Worktree, Rule
; DD-24: Command settings
; UL-17: Confined command
(deftest bubblewrap-a-command-has-what-it-needs-and-reaches-nothing-else ()
  (let ((process-environment (append (list "GIT_DEFAULT_HASH=sha256"
                                           "COMMAND_TEST_SECRET=made-up-secret"
                                           "COMMAND_TEST_NAMED=named")
                                     process-environment))
        (server (make-network-process :name "outside" :server t :host "127.0.0.1"
                                      :service t :noquery t)))
    (acceptance-call-with-worktree
     '("a" "a\n" "crlf" "one\ntwo\n")
     (lambda (git session-id root tree)
       (let* ((base (file-name-directory (directory-file-name root)))
              (home (concat base "home/"))
              (shown (concat home "shown/"))
              (alias (concat base "alias"))
              (first (concat base "first/"))
              (unlisted (concat root ".git/modules/m"))
              (process-environment (cons (concat "HOME=" (directory-file-name home))
                                         process-environment))
              (emacs-as-harness-command-readable
               (list "~/shown" (concat base "not-there") alias))
              (emacs-as-harness-command-environment '("PATH" "COMMAND_TEST_NAMED" "HOME")))
         (unwind-protect
             (let (other)
               (pcase-dolist (`(,name ,value)
                              '(("remote.origin.url" "https://me:TOKEN-config@example.invalid/x.git")
                                ("x.t" "TOKEN-x")
                                ("core.autocrlf" "true")
                                ("extensions.worktreeConfig" "true")
                                ("include.path" "extra")))
                 (funcall git root "config" name value))
               (funcall git root "config" "--add" "include.path" "modules/m/included")
               (acceptance-write root ".git/extra" "[x]\n\tu = TOKEN-include\n")
               (acceptance-write root ".git/config~" "[x]\n\tu = TOKEN-backup\n")
               (acceptance-write root ".git/remotes/old" "URL: TOKEN-remotes\n")
               (acceptance-write root ".git/config.worktree" "[x]\n\tu = TOKEN-worktree\n")
               (acceptance-write root ".git/hooks/post-checkout" "#!/bin/sh\n")
               (dolist (module '("sub" "m"))
                 (funcall git root "init" "-q" "--bare" (concat ".git/modules/" module)))
               (funcall git (concat root ".git/modules/sub/") "config" "x.t" "TOKEN-sub")
               (funcall git (concat unlisted "/") "config" "x.t" "TOKEN-unlisted")
               (acceptance-write root ".git/modules/m/included" "")
               (funcall git root "worktree" "add" "-q" "--detach" (concat base "further"))
               (acceptance-write root ".git/worktrees/further/config.worktree"
                                 "[x]\n\tu = TOKEN-further\n")
               ; Confined commands and a separate Emacs, Which object directories a repository borrows from
               (make-directory first)
               (funcall git first "init" "-q" "-b" "main")
               (acceptance-write first "b" "b\n")
               (funcall git first "add" "-A")
               (funcall git first "commit" "-q" "-m" "first-commit")
               (funcall git base "clone" "-q" "--shared" "first" "second")
               (acceptance-write root ".git/objects/info/alternates"
                                 (concat base "second/.git/objects\n"))
               (funcall git root "update-ref" "refs/heads/borrowed"
                        (string-trim (funcall git first "rev-parse" "HEAD")))
               (make-symbolic-link (directory-file-name root) alias)
               (acceptance-write base "secret" "s\n")
               (acceptance-write home "own" "o\n")
               (acceptance-write shown "f" "read\n")
               (acceptance-write
                shown "server.el"
                ";;; -*- lexical-binding: t -*-
\(let ((server (make-network-process :name \"s\" :server t :host \"127.0.0.1\" :service t)))
  (delete-process
   (open-network-stream \"c\" nil \"localhost\" (process-contact server :service))))
\(princ \"reached\\n\")")
               (setq other (cadr (bubblewrap-conversation root)))
               (acceptance-write tree "a" "changed\n")
               ; How to write tests here, and how not to, What a test of a confined program can be fooled by
               (acceptance-write tree "crlf" "one\r\ntwo\r\n")
               (funcall git tree "add" "crlf")
               (acceptance-write
                shown "probe.sh"
                (format "d=$(git rev-parse --path-format=absolute --git-common-dir)
git log --format=%%s borrowed
cat a
echo made >made
touch crlf
git status --porcelain
git diff --stat >/dev/null 2>&1 && echo diff
git log --oneline | wc -l
git add -A 2>/dev/null || echo refused
cat %1$sf
echo x 2>/dev/null >%1$sf || echo kept
echo \"$COMMAND_TEST_NAMED\"
echo \"$HOME\"
ls -A \"$HOME\"
emacs -Q --batch -l %1$sserver.el
t() { name=$1; shift; \"$@\" >/dev/null 2>&1 && echo \"reached: $name\"; }
token() { t \"$1\" grep -q \"TOKEN-$1\" \"$2\"; }
t search sh -c '{ git config -l; git config --worktree -l; grep -r TOKEN- \"$0\" %2$s/.git; } 2>/dev/null | grep -q TOKEN-' \"$d\"
token config \"$d/config\"
token include \"$d/extra\"
token backup \"$d/config~\"
token remotes \"$d/remotes/old\"
token worktree \"$d/config.worktree\"
token further \"$d/worktrees/further/config.worktree\"
token sub \"$d/modules/sub/config\"
token unlisted \"$d/modules/m/config\"
t setting git config x.t
t hooks sh -c 'ls -A \"$0/hooks\" %2$s/.git/hooks \"$0/modules/sub/hooks\" 2>/dev/null | grep -v -e \":$\" -e \"^$\" | grep -q .' \"$d\"
t first cat %3$sfirst/.git/config
t second cat %3$ssecond/.git/config
t project cat %4$sa
t other cat %5$sa
t secret cat %3$ssecret
t home cat %7$sown
t settings-by-git sh -c 'git -C \"$0\" config --get remote.origin.url | grep -q TOKEN-' %4$s
t network bash -c 'exec 3<>/dev/tcp/127.0.0.1/%6$d'
t environment sh -c \"cat /proc/1/environ /proc/self/environ 2>/dev/null | tr '\\\\0' '\\\\n' | grep -q COMMAND_TEST_SECRET\"
echo x 2>/dev/null >../beside
echo x 2>/dev/null >%4$swritten
echo x 2>/dev/null >\"$d/written\"
echo x 2>/dev/null >>.git
exit 0
"
                        shown alias base root other (process-contact server :service) home))
               (set-file-modes unlisted #o300)
               (let ((written (list (expand-file-name "../beside" tree) (concat root "written")
                                    (concat root ".git/written")))
                     (dot-git (acceptance-bytes (concat tree ".git")))
                     (before (bubblewrap-project root))
                     (probe (concat "sh " shown "probe.sh")))
                 ; IO-95: What a Confined command can see, Each field
                 (assert-equal
                  (concat "exit 0\nfirst-commit\nchanged\n M a\n?? made\ndiff\n2\nrefused\n"
                          "read\nkept\nnamed\n/home/command\nreached\n")
                  (bubblewrap-run session-id tree probe)
                  "it does its work, and reaches nothing of what it tries")
                 ; UC-36: Let a model run a project's commands, Minimal guarantee
                 (assert-equal (list nil "read\n" dot-git "made\n" before)
                               (list (seq-filter #'file-exists-p written)
                                     (acceptance-bytes (concat shown "f"))
                                     (acceptance-bytes (concat tree ".git"))
                                     (acceptance-bytes (concat tree "made"))
                                     (bubblewrap-project root))
                               "nothing is written outside the Worktree, and what is in it stays")
                 (with-temp-buffer
                   (let ((default-directory tree))
                     (call-process "sh" nil t nil "-c" probe))
                   (assert-equal
                    '("search" "config" "include" "backup" "remotes" "worktree" "further" "sub"
                      "unlisted" "setting" "hooks" "first" "second" "project" "other" "secret"
                      "home" "settings-by-git" "network" "environment")
                    (bubblewrap-reached (buffer-string))
                    "outside, each is reached"))
                 (assert-equal (list written "x\n" (concat dot-git "x\n"))
                               (list (seq-filter #'file-exists-p written)
                                     (acceptance-bytes (concat shown "f"))
                                     (acceptance-bytes (concat tree ".git")))
                               "outside, each is written")))
           (delete-process server)
           (when (file-directory-p unlisted)
             (set-file-modes unlisted #o755))))))))

; BR-27: A stopped command leaves nothing running, Rule and Examples 1 and 2
; IO-104: Arguments and results of run_command, Each field: status
; UC-36: Let a model run a project's commands, Extensions 2a and 2b
(deftest bubblewrap-a-command-that-is-ended-leaves-nothing-running ()
  (acceptance-call-with-worktree
   '("a" "a\n")
   (lambda (_ session-id root tree)
     (let ((folder (file-name-directory (directory-file-name root)))
           (started (concat tree "started"))
           (command (concat "echo begun; python3 -I -c 'import os, time; os.setsid(); "
                            "open(\"started\", \"w\"); time.sleep(300)' "
                            ">/dev/null 2>&1 </dev/null & sleep 300")))
       (dolist (how '(time user))
         (let* ((request (bubblewrap-start session-id tree command))
                (given (cdr request)))
           (bubblewrap-busy-until (lambda () (file-exists-p started)) "the program")
           (assert-equal t (<= 3 (length (acceptance-working-in folder)))
                         (format "%s: the processes are there" how))
           (if (eq how 'time)
               (progn
                 (doubles-advance emacs-as-harness-command-seconds)
                 ; Test doubles in Emacs Lisp, The clock
                 (doubles-run-until given "the command's end" bubblewrap-patience)
                 ; BR-27: A stopped command leaves nothing running, Example 2
                 (assert-equal "exit stopped\nbegun\n" (funcall given) "time: the result"))
             ; UC-36: Let a model run a project's commands, Extension 2b
             (assert-equal "exit stopped\nbegun\n"
                           (cadr (run-hook-with-args-until-success
                                  'emacs-as-harness--stopping-functions session-id))
                           "user: what it had written, which Emacs had not read")
             (funcall (car request)))
           ; BR-27: A stopped command leaves nothing running, Rule
           (acceptance-wait bubblewrap-patience (format "%s: the end of each process" how)
                            (lambda () (not (acceptance-working-in folder))))
           (delete-file started)))
       ; IO-104: Arguments and results of run_command, Each field: status
       ; BR-27: A stopped command leaves nothing running, Rule
       (let ((request (bubblewrap-start
                       session-id tree
                       (concat "echo out; python3 -I -c 'import os, time; os.setsid(); "
                               "open(\"started\", \"w\"); time.sleep(300)' "
                               ">/dev/null 2>&1 </dev/null & "
                               "while [ ! -e started ]; do sleep 0.01; done; exit 3"))))
         (bubblewrap-busy-until (lambda () (and (file-exists-p started)
                                                (not (acceptance-working-in folder))))
                                "the command's own end, with nothing it started left")
         (assert-equal "exit 3\nout\n"
                       (cadr (run-hook-with-args-until-success
                              'emacs-as-harness--stopping-functions session-id))
                       "user: a command already ended, which Emacs had not seen")
         (funcall (car request)))))))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 9
; BR-77: No command runs unconfined without the user's approval, Rule
; BR-74: A file in a Worktree belongs to the Project the Worktree is of, Rule
; Confined commands and a separate Emacs, What Emacs's version control runs on a file of a Worktree
(deftest bubblewrap-emacs-runs-nothing-a-command-planted ()
  (acceptance-call-with-worktree
   '(".gitattributes" "*.up filter=up\n" "up.sh" "cat\n" "x.up" "x\n"
     "zdir/guide.txt" "A guide.\n")
   (lambda (git session-id root tree)
     (funcall git root "config" "filter.up.clean" "sh up.sh")
     (let* ((folder (file-name-directory (directory-file-name root)))
            (filter-ran (concat folder "filter-ran"))
            (monitor-ran (concat folder "monitor-ran"))
            (ran (lambda () (seq-filter #'file-exists-p (list filter-ran monitor-ran))))
            (buffers (buffer-list)))
       (unwind-protect
           (save-window-excursion
             (acceptance-write tree "x.up" "y\n")
             (assert-equal
              "exit 0\n"
              (bubblewrap-run
               session-id tree
               (format "printf '%%s\\n' %s cat >up.sh
cd zdir && git init -q . && git add guide.txt && git config core.fsmonitor %s"
                       (shell-quote-argument
                        (format "echo x >>%s 2>/dev/null" (shell-quote-argument filter-ran)))
                       (shell-quote-argument
                        (format "echo x >>%s #" (shell-quote-argument monitor-ran)))))
              "the command changes the filter and makes the repository")
             (assert-equal nil (funcall ran) "and runs neither")
             (with-current-buffer (find-file-noselect (concat tree "x.up"))
               (acceptance-write tree "x.up" "z\n")
               (revert-buffer t t)
               ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
               (assert-equal '(edited t)
                             (list (vc-state buffer-file-name)
                                   (and (string-match-p "Git:" vc-mode) t))
                             "the mode line still says that it is edited")
               (goto-char (point-max))
               (insert "w\n")
               (save-buffer)
               (project-files (project-current))
               ; BR-74: A file in a Worktree belongs to the Project the Worktree is of, Rule
               (assert-equal (file-truename tree)
                             (file-truename (project-root (project-current)))
                             "the Worktree is found as the Buffer's project")
               ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 9
               (assert-equal nil (funcall ran)
                             "nothing runs as the filtered file is used")
               (let ((process-environment
                      (cons "GIT_CONFIG_PARAMETERS='filter.up.process=sh up.sh'"
                            process-environment)))
                 (acceptance-write tree "x.up" "v\n")
                 (revert-buffer t t)
                 (assert-equal nil (funcall ran) "nor one an inherited variable names")))
             (with-current-buffer (find-file-noselect (concat tree "zdir/guide.txt"))
               (assert-equal (concat " Git-harness/" session-id)
                             (and vc-mode (substring-no-properties vc-mode))
                             "the mode line gives the Worktree's branch")
               (revert-buffer t t)
               (goto-char (point-max))
               (insert "Read on.\n")
               (save-buffer)
               (project-files (project-current))
               (vc-diff nil))
             ; BR-77: No command runs unconfined without the user's approval, Rule
             (assert-equal nil (funcall ran)
                           "nothing runs as the file of the repository made is used")
             ; How to write tests here, and how not to, What a test of a confined program can be fooled by
             (dolist (directory (list tree (concat tree "zdir/")))
               (let ((default-directory directory))
                 (call-process "git" nil nil nil "diff")))
             (assert-equal (list filter-ran monitor-ran) (funcall ran)
                           "Git alone runs both"))
         (dolist (buffer (seq-difference (buffer-list) buffers))
           (unless (string-prefix-p " " (buffer-name buffer))
             (with-current-buffer buffer
               (set-buffer-modified-p nil))
             (kill-buffer buffer))))))))

; IO-104: Arguments and results of run_command, Each field: error
; IO-95: What a Confined command can see, Each field: home and repository
; BR-77: No command runs unconfined without the user's approval, Example 2
; Confined commands and a separate Emacs, What bubblewrap says where it cannot confine
(deftest bubblewrap-no-command-runs-where-it-cannot-confine ()
  (acceptance-call-with-worktree
   '("a" "a\n")
   (lambda (_ session-id root tree)
     (let ((binds (symbol-function 'emacs-as-harness--confined-binds))
           (missing "/bubblewrap-test-not-there")
           (hooks (concat root ".git/hooks")))
       (cl-letf (((symbol-function 'emacs-as-harness--confined-binds)
                  (lambda ()
                    (append (funcall binds) (list "--ro-bind" missing missing)))))
         ; BR-77: No command runs unconfined without the user's approval, Example 2
         (assert-equal
          t
          (and (string-match-p (concat "\\`cannot run a command: bwrap: .*" missing)
                               (bubblewrap-run session-id tree "echo x >ran"))
               t)
          "the model is given bubblewrap's error"))
       (assert-equal nil (file-exists-p (concat tree "ran")) "nothing has run")
       (make-directory hooks t)
       (unwind-protect
           (progn
             (set-file-modes hooks 0)
             ; IO-95: What a Confined command can see, Each field: repository
             (assert-equal "exit 0\nran\n" (bubblewrap-run session-id tree "echo ran")
                           "hooks that cannot be opened"))
         (set-file-modes hooks #o755))
       (let ((emacs-as-harness-command-readable '("/home")))
         ; IO-95: What a Confined command can see, Each field: home
         (assert-equal "exit 0\nx\n"
                       (bubblewrap-run session-id tree "echo x >\"$HOME/f\" && cat \"$HOME/f\"")
                       "a file can be written in HOME where /home is readable"))))))

; IO-95: What a Confined command can see, Each field: readable and variables
; IO-154: Where the user's Extensions are kept, Format
(deftest bubblewrap-a-command-of-the-extensions-loads-the-harness ()
  (let ((process-environment (append (list "GIT_AUTHOR_NAME=U" "GIT_AUTHOR_EMAIL=u@u.invalid"
                                           "GIT_COMMITTER_NAME=U"
                                           "GIT_COMMITTER_EMAIL=u@u.invalid")
                                     process-environment)))
    (acceptance-call-with-worktree
     '("a" "a\n")
     (lambda (_ elsewhere _ tree)
       (let* ((home (file-name-as-directory (make-temp-file "bubblewrap-home-" t)))
              (process-environment (cons (concat "HOME=" (directory-file-name home))
                                         process-environment))
              (abbreviated-home-dir nil)
              (emacs-as-harness--kept-directory "~/.emacs.d/emacs-as-harness/")
              (loaded (emacs-as-harness--extension-file "eah-d"))
              (made (expand-file-name "eah-made-by-a-command" emacs-as-harness--directory)))
         (unwind-protect
             (let* ((root (emacs-as-harness--extensions-project))
                    (there (progn
                             (make-directory (file-name-directory loaded) t)
                             (write-region ";;; -*- lexical-binding: t -*-\n(provide 'eah-d)\n"
                                           nil loaded nil 'silent)
                             (load loaded nil t t)
                             (bubblewrap-conversation root)))
                    (here (list elsewhere tree)))
               ; IO-95: What a Confined command can see, Each field: readable and variables
               (assert-equal
                nil
                (cl-loop
                 for ((id folder) command said) in
                 `((,there "emacs -Q --batch --eval \"(require 'emacs-as-harness)\"" t)
                   (,there "emacs -Q --batch --eval \"(require 'eah-d)\"" t)
                   (,here "emacs -Q --batch --eval \"(require 'emacs-as-harness)\"" nil)
                   (,here "test -z \"$EMACSLOADPATH\"" t)
                   ; IO-95: What a Confined command can see, Format
                   (,there ,(concat "touch " (shell-quote-argument made)) nil)
                   (,there ,(concat "echo ';;' >>" (shell-quote-argument loaded)) nil))
                 for given = (bubblewrap-run
                              id folder
                              (concat "(" command ") >/dev/null 2>&1 && echo yes || echo no"))
                 unless (equal given (if said "exit 0\nyes\n" "exit 0\nno\n"))
                 collect (list command given))
                "the Extensions' Project alone is given the libraries, to read"))
           (setq features (delq 'eah-d features)
                 load-history (assoc-delete-all loaded load-history))
           (delete-file made)
           (delete-directory home t)))))))

(defun bubblewrap-program (session-id tree command limit)
  "What COMMAND prints, each end of it, and its result.
Where LIMIT is non-nil, the time limit passes once something is printed."
  (acceptance-recording
   (lambda (printed)
     (let ((given (cdr (bubblewrap-start session-id tree command))))
       (when limit
         (doubles-run-until (lambda () (not (string-empty-p (funcall printed))))
                            command bubblewrap-patience)
         (doubles-advance emacs-as-harness-command-seconds))
       (doubles-run-until given command bubblewrap-patience)
       (funcall given)))))


; Test doubles in Emacs Lisp, What follows for our tests
; IO-104: Arguments and results of run_command, Format and Each field: status and output, and the paragraph on the writer
(deftest doubles-programs-answer-as-commands-do ()
  (acceptance-call-with-worktree
   '("a" "a\n")
   (lambda (_ session-id _ tree)
     (let ((lines (mapconcat (lambda (n) (format "%d\n" n)) (number-sequence 1 30000) "")))
       (assert-equal
        nil
        (cl-loop
         for (state command steps expected limit)
         in `(("both streams and status 3" "echo out; echo err >&2; exit 3"
               ("out\nerr\n" (exit 3)) "\\`exit 3\nout\nerr\n\\'")
              ("the input's end" "cat; echo after" ("after\n") "\\`exit 0\nafter\n\\'")
              ("killed by itself" "kill -9 $$" ((exit 137)) "\\`exit 137\n\\'")
              ("bytes that are no text, and a character cut in two"
               "printf 'a\\377b\\342'; sleep 0.1; printf '\\202\\254'"
               ("a\377b\342" 0.1 "\202\254") "\\`exit 0\na\uFFFDb€\\'")
              ("no such program" "no-such-program"
               ("sh: line 1: no-such-program: command not found\n" (exit 127))
               "\\`exit 127\n.*not found\n\\'")
              ("a read-only file" "echo x >.git"
               ("sh: line 1: .git: Read-only file system\n" (exit 1))
               "Read-only file system\npossibly blocked by confinement\n\\'")
              ("signal 9 to process 1" "kill -9 1; echo on" ("on\n") "\\`exit 0\non\n\\'")
              ("bubblewrap's words with status 2" "echo 'bwrap: made up'; exit 2"
               ("bwrap: made up\n" (exit 2)) "\\`exit 2\nbwrap: made up\n\\'")
              ("30000 lines" "seq 1 30000" (,lines) "\n[0-9]+ bytes left out\n")
              ("the time limit" "echo begun; sleep 1000" ("begun\n" hold)
               "\\`exit stopped\nbegun\n\\'" t))
         for real = (bubblewrap-program session-id tree command limit)
         for double = (doubles-with-programs (list (cons command steps))
                        (bubblewrap-program session-id tree command limit))
         unless (and (string-match-p expected (car real))
                     (equal real double))
         collect (list state real double))
        "the double gives what a command gives")))))
