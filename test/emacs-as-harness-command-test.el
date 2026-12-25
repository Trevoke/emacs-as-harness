;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'emacs-as-harness)
(require 'emacs-as-harness-views)

; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
(remove-hook 'emacs-as-harness-event-functions #'emacs-as-harness-views--follow)

(defun command-test--call (function &optional prepare)
  "Call FUNCTION with a directory, a Project, and a Conversation with a Worktree.
PREPARE, where given, is first called with the directory and the Project.
FUNCTION gets the directory, the Project's root, the Worktree, and the
session_id."
  (worktree-test--call
   (lambda (directory root)
     (worktree-test--commit root "a" "a\n")
     (when prepare
       (funcall prepare directory root))
     (let ((session-id (car (worktree-test--start (lambda () "Change it")))))
       (emacs-as-harness-stop-conversation session-id)
       (funcall function directory root (worktree-test--tree session-id) session-id)))))

(defun command-test--start (session-id root command)
  "Request COMMAND for SESSION-ID and ROOT; return what gives its Tool message."
  (let ((given nil))
    (emacs-as-harness--carry-out
     (list :session-id session-id :root (emacs-as-harness--worktree session-id root))
     "run_command" (emacs-as-harness--json (list :command command))
     (lambda (message) (setq given message)))
    (lambda () given)))

(defun command-test--content (message)
  "The content of MESSAGE, or the whole where it has none."
  (cond ((stringp message) (gethash "content" (json-parse-string message)))
        ((cdr (assq 'content message)))
        (t message)))

(defun command-test--run (session-id root command)
  "The content that COMMAND gives, requested for SESSION-ID and ROOT."
  (let ((given (command-test--start session-id root command)))
    (worktree-test--wait given)
    (command-test--content (funcall given))))

(defun command-test--outside (directory command)
  "The status of COMMAND, run unconfined in DIRECTORY."
  (let ((default-directory directory))
    (call-process "sh" nil nil nil "-c" command)))

(defun command-test--converse (command root)
  "Start a Conversation in ROOT with COMMAND, and return its session_id."
  (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Run it")))
    (with-temp-buffer
      (setq default-directory root)
      (call-interactively command))))

(if (not (executable-find "bwrap"))
    (message "Skipped emacs-as-harness-command-test.el: bwrap is not on the PATH")

  ; IO-32: Arguments and results of run_command, Format and Each field: status and output
  (deftest emacs-as-harness-command-gives-its-status-and-output ()
    (command-test--call
     (lambda (_ root _ session-id)
       (assert-equal
        '("exit 3\nout\nerr\n" "exit 0\nafter\n" "exit 137\n" "exit 0\na\uFFFDb")
        (mapcar (lambda (command) (command-test--run session-id root command))
                '("echo out; echo err >&2; exit 3"
                  "cat; echo after"
                  "kill -9 $$"
                  "printf 'a\\377b'"))
        "the status, a line break, and both streams as they came"))))

  ; IO-89: What a Confined command can see, Each field: repository
  (deftest emacs-as-harness-command-finds-no-settings-and-reads-the-repository ()
    (dolist (variant '(plain worktree-config sha256))
      (let ((places '("config" "sub" "worktree" "further" "include" "backup" "remotes")))
        (command-test--call
         (lambda (directory root _ session-id)
           (let* ((emacs-as-harness-command-readable (list (concat directory "alias")))
                  (command (format "d=$(git rev-parse --path-format=absolute --git-common-dir)
git config -l; git config --worktree -l; grep -r TOKEN- \"$d\" %salias/.git
git status --porcelain && git diff --stat && git log --oneline >/dev/null && echo read"
                                   directory))
                  (content (command-test--run session-id root command)))
             ; IO-89: What a Confined command can see, Each field: repository
             (assert-equal (list nil t t)
                           (list (and (string-match "TOKEN-[a-z]+" content)
                                      (match-string 0 content))
                                 (string-prefix-p "exit 0\n" content)
                                 (string-suffix-p "read\n" content))
                           (format "%s: no token, and the repository is read: %s"
                                   variant content))
             (assert-equal nil
                           (seq-remove (lambda (place)
                                         (eql 0 (command-test--outside
                                                 root (format "grep -rq TOKEN-%s %salias/.git"
                                                              place directory))))
                                       places)
                           "each token is there to be found outside")))
         (lambda (directory root)
           (when (eq variant 'sha256)
             (delete-directory (concat root ".git") t)
             (worktree-test--git root "init" "-q" "-b" "main" "--object-format=sha256")
             (worktree-test--commit root "a" "a\n"))
           (make-symbolic-link (directory-file-name root) (concat directory "alias"))
           (worktree-test--git root "config" "remote.origin.url"
                               "https://me:TOKEN-config@example.invalid/x.git")
           (worktree-test--git root "config" "include.path" "extra")
           (worktree-test--write root ".git/extra" "[x]\n\tt = TOKEN-include\n")
           (worktree-test--write root ".git/config~" "[x]\n\tt = TOKEN-backup\n")
           (worktree-test--write root ".git/remotes/old" "URL: TOKEN-remotes\n")
           (worktree-test--git root "init" "-q" "--bare" ".git/modules/sub")
           (worktree-test--git (concat root ".git/modules/sub/") "config" "x.t" "TOKEN-sub")
           (worktree-test--write root ".git/config.worktree" "[x]\n\tt = TOKEN-worktree\n")
           (worktree-test--git root "worktree" "add" "-q" "--detach"
                               (concat directory "further"))
           (worktree-test--write root ".git/worktrees/further/config.worktree"
                                 "[x]\n\tt = TOKEN-further\n")
           (when (eq variant 'worktree-config)
             (worktree-test--git root "config" "core.repositoryformatversion" "1")
             (worktree-test--git root "config" "extensions.worktreeConfig" "true")))))))

  ; BR-26: Commands run only in a Worktree, Example 1
  ; UC-36: Let a model run a project's commands, Minimal guarantee
  (deftest emacs-as-harness-command-changes-the-worktree-alone ()
    (command-test--call
     (lambda (_ root tree session-id)
       (worktree-test--write tree "a" "changed\n")
       (let* ((before (worktree-test--state root))
              (content (command-test--run
                        session-id root
                        "cat a; echo new >made; git status --porcelain; git log --oneline | wc -l
git add -A || echo refused")))
         ; BR-26: Commands run only in a Worktree, Example 1
         (assert-equal t (string-prefix-p "exit 0\nchanged\n M a\n?? made\n2\n" content)
                       (format "the command sees the change: %s" content))
         (assert-equal t (string-suffix-p "refused\n" content)
                       (format "git add fails: %s" content))
         (assert-equal "new\n" (worktree-test--read (concat tree "made"))
                       "what it wrote is there afterwards")
         ; UC-36: Let a model run a project's commands, Minimal guarantee
         (assert-equal before (worktree-test--state root)
                       "the Project's files, index, and branch are as they were")))))

  ; UL-12: Confined command
  ; IO-89: What a Confined command can see, the paragraph on the writer
  (deftest emacs-as-harness-command-reaches-nothing-outside ()
    (let ((server (make-network-process :name "outside" :server t :host "127.0.0.1"
                                        :service t :noquery t))
          (process-environment (cons "COMMAND_TEST_SECRET=made-up-secret"
                                     process-environment)))
      (unwind-protect
          (command-test--call
           (lambda (directory root tree session-id)
             (let* ((other (car (worktree-test--start (lambda () "Change it"))))
                    (beside (expand-file-name "../beside" tree))
                    (dot-git (worktree-test--read (concat tree ".git")))
                    (port (process-contact server :service))
                    (status (lambda (command)
                              (let ((content (command-test--run session-id root command)))
                                (if (string-prefix-p "exit 0\n" content) 'works 'fails))))
                    (outside (lambda (command)
                               (if (eql 0 (command-test--outside tree command))
                                   'works 'fails))))
               (worktree-test--write directory "secret" "s\n")
               (emacs-as-harness-stop-conversation other)
               ; UL-12: Confined command
               (command-test--run session-id root "echo x >../beside")
               (assert-equal nil (file-exists-p beside) "nothing is written beside it")
               (command-test--outside tree "echo x >../beside")
               (assert-equal t (file-exists-p beside) "as is done outside")
               (let ((commands
                      (list (format "cat %sa" root)
                            (format "cat %sa" (worktree-test--tree other))
                            (format "cat %ssecret" directory)
                            (format "bash -c 'exec 3<>/dev/tcp/127.0.0.1/%d'" port))))
                 (assert-equal (make-list (length commands) 'fails)
                               (mapcar status commands)
                               "each fails inside")
                 (assert-equal (make-list (length commands) 'works)
                               (mapcar outside commands)
                               "and works outside"))
               ; IO-89: What a Confined command can see, the paragraph on the writer
               (assert-equal 'fails (funcall status "echo x >>.git") "no write to .git")
               (assert-equal dot-git (worktree-test--read (concat tree ".git"))
                             ".git is as it was")
               (assert-equal 'works (funcall outside "echo x >>.git") "as is done outside")
               (write-region dot-git nil (concat tree ".git") nil 'silent)
               (assert-equal
                'fails
                (funcall status "cat /proc/1/environ | tr '\\0' '\\n' | grep -q COMMAND_TEST_SECRET")
                "Emacs's environment is not read")
               (assert-equal
                'works
                (funcall outside
                         "cat /proc/self/environ | tr '\\0' '\\n' | grep -q COMMAND_TEST_SECRET")
                "as one started with it is"))))
        (delete-process server))))

  ; DD-15: Command settings
  ; IO-89: What a Confined command can see, Each field: hosts, readable, variables, and home
  (deftest emacs-as-harness-command-has-what-the-settings-name ()
    (command-test--call
     (lambda (directory root tree session-id)
       (worktree-test--write directory "shown/f" "read\n")
       (worktree-test--write
        tree "server.el"
        ";;; -*- lexical-binding: t -*-
\(make-network-process :name \"s\" :server t :host \"127.0.0.1\" :service 47113)
(delete-process (open-network-stream \"c\" nil \"localhost\" 47113))
(princ \"reached\")")
       (let ((emacs-as-harness-command-readable
              (list "~/shown" (concat directory "not-there")))
             (emacs-as-harness-command-environment '("PATH" "COMMAND_TEST_NAMED" "HOME"))
             (process-environment (cons "COMMAND_TEST_NAMED=named" process-environment)))
         (with-temp-buffer
           (setq-local process-environment
                       (cons "COMMAND_TEST_NAMED=of-the-buffer" process-environment))
           ; IO-89: What a Confined command can see, Each field: readable, variables, and home
           (assert-equal
            "exit 0\nread\nkept\nnamed\n/home/command\n"
            (command-test--run
             session-id root
             (format "cat %sshown/f; echo x 2>/dev/null >%sshown/f || echo kept
echo \"$COMMAND_TEST_NAMED\"; echo \"$HOME\"; ls -A \"$HOME\""
                     directory directory))
            "readable is read and not written, the variable is given, home is empty"))
         ; IO-89: What a Confined command can see, Each field: hosts
         (assert-equal "exit 0\nreached"
                       (command-test--run session-id root "emacs -Q --batch -l server.el")
                       "a server started inside is reached at localhost")))))

  ; BR-27: A stopped command leaves nothing running, Examples 1 and 2
  (deftest emacs-as-harness-command-stopped-leaves-nothing-running ()
    (command-test--call
     (lambda (_ root tree session-id)
       (let ((command "emacs -Q --batch --eval '(call-process \"sleep\" nil 0 nil \"37\")'
echo begun; sleep 37 & touch started; wait"))
         (dolist (end '(time user))
           (let* ((emacs-as-harness-command-seconds (if (eq end 'time) 1 600))
                  (given (command-test--start session-id root command))
                  (running nil))
             (worktree-test--wait (lambda () (file-exists-p (concat tree "started"))))
             (setq running (try-test--descendants))
             (assert-equal t (<= 3 (length running)) "the processes are there")
             (if (eq end 'time)
                 (progn
                   (worktree-test--wait given)
                   ; BR-27: A stopped command leaves nothing running, Example 2
                   (assert-equal "exit stopped\nbegun\n"
                                 (command-test--content (funcall given))
                                 "the model is given what it had written"))
               (run-hook-with-args 'emacs-as-harness-event-functions
                                   (list :type 'stopped :session-id session-id)))
             ; BR-27: A stopped command leaves nothing running, Examples 1 and 2
             (assert-equal t (worktree-test--wait
                              (lambda () (not (seq-some #'try-test--running-p running))))
                           (format "%s: no process is left" end))
             (delete-file (concat tree "started"))))))))

  ; IO-32: Arguments and results of run_command, Each field: output
  (deftest emacs-as-harness-command-keeps-both-ends-of-much-output ()
    (command-test--call
     (lambda (_ root _ session-id)
       (let ((emacs-as-harness-command-output 100)
             (printed (mapconcat (lambda (n) (format "%d\n" n))
                                 (number-sequence 1 100000) "")))
         ; IO-32: Arguments and results of run_command, Each field: output
         (assert-equal
          (format "exit 0\n%s\n%d bytes left out\n%s"
                  (substring printed 0 50) (- (length printed) 100) (substring printed -50))
          (command-test--run session-id root "seq 1 100000")
          "the beginning, the number, and the end")))))

  ; UC-36: Let a model run a project's commands, Main success scenario
  ; UI-110: The view of one Conversation, case 2
  (deftest emacs-as-harness-command-shows-its-end-and-holds-nobody-up ()
    (review-test--call
     (lambda (_ root)
       (worktree-test--commit root "a" "a\n")
       (setq emacs-as-harness-event-functions (list #'emacs-as-harness-views--follow))
       (let* ((command "while [ ! -e go ]; do sleep 0.05; done; echo out")
              (sent nil)
              (lines (lambda (id)
                       (seq-some (lambda (buffer)
                                   (and (equal id (buffer-local-value
                                                   'emacs-as-harness-view-session-id buffer))
                                        (views-test--lines buffer)))
                                 (buffer-list)))))
         (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                    (lambda (messages answer &rest _)
                      (push messages sent)
                      (run-at-time
                       0 nil
                       (lambda ()
                         (if (length= sent 1)
                             (funcall answer nil
                                      (vector (json-parse-string
                                               (emacs-as-harness--json
                                                (list :id "c" :function
                                                      (list :name "run_command"
                                                            :arguments
                                                            (emacs-as-harness--json
                                                             (list :command command))))))))
                           (funcall answer "done" nil))))
                      #'ignore)))
           (let* ((id (command-test--converse #'emacs-as-harness-start-change root))
                  (tree (worktree-test--tree id)))
             (worktree-test--wait (lambda () (member (concat "run_command " command)
                                                     (funcall lines id))))
             (let ((other (command-test--converse
                          #'emacs-as-harness-start-conversation root)))
               (worktree-test--wait
                (lambda () (eq 'waiting (worktree-test--status other))))
               ; UC-36: Let a model run a project's commands, Main success scenario step 2
               (assert-equal '(waiting running)
                             (list (worktree-test--status other) (worktree-test--status id))
                             "a second Conversation is answered while the command runs")
               (assert-equal t (and (member (concat "run_command " command) (funcall lines id))
                                    t)
                             "the line of a request without a result"))
             (worktree-test--write tree "go" "")
             (worktree-test--wait (lambda () (eq 'waiting (worktree-test--status id))))
             ; UI-110: The view of one Conversation, case 2
             (assert-equal t (and (member (concat "run_command " command ": exit 0")
                                          (funcall lines id))
                                  t)
                           (format "the first line of the result: %S" (funcall lines id)))
             ; UC-36: Let a model run a project's commands, Main success scenario step 3
             (assert-equal "exit 0\nout\n"
                           (command-test--content
                            (cdr (assq 'content (car (last (car sent))))))
                           "the model is sent the content"))))))))
