;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'test-home)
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

(defun command-test--request (session-id root operation arguments)
  "Request OPERATION with ARGUMENTS for SESSION-ID and ROOT.
Return what gives its Tool message."
  (let ((given nil))
    (emacs-as-harness--carry-out
     (list :session-id session-id :root (emacs-as-harness--worktree session-id root))
     operation arguments
     (lambda (message) (setq given message)))
    (lambda () given)))

(defun command-test--start (session-id root command)
  "Request COMMAND for SESSION-ID and ROOT; return what gives its Tool message."
  (command-test--request session-id root "run_command"
                         (emacs-as-harness--json (list :command command))))

(defun command-test--error (session-id root operation arguments)
  "The error words OPERATION with ARGUMENTS gives for SESSION-ID and ROOT.
Where it gives none, the whole message."
  (let ((given (command-test--request session-id root operation arguments)))
    (worktree-test--wait given)
    (let ((message (funcall given)))
      (cond ((stringp message) (gethash "message" (json-parse-string message)))
            ((cdr (assq 'message message)))
            (t message)))))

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

(defun command-test--call-of (id command)
  "A Tool call ID that asks for COMMAND."
  (json-parse-string
   (emacs-as-harness--json
    (list :id id :function (list :name "run_command"
                                 :arguments (emacs-as-harness--json (list :command command)))))))

(defun command-test--answered (message)
  "The id of the call MESSAGE answers, and its content.  Nil where it answers none."
  (when (assq 'tool_call_id message)
    (list (cdr (assq 'tool_call_id message))
          (gethash "content" (json-parse-string (cdr (assq 'content message)))))))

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

(defun command-test--review (session-id)
  "The first line of the review of SESSION-ID, or why there is none."
  (let ((buffers (buffer-list)))
    (unwind-protect
        (with-temp-buffer
          (setq emacs-as-harness-view-session-id session-id)
          (condition-case failure
              (save-window-excursion
                (emacs-as-harness-review)
                (review-test--shown-first session-id))
            (error (error-message-string failure))))
      (dolist (buffer (seq-difference (buffer-list) buffers))
        (kill-buffer buffer)))))

; Confined commands and a separate Emacs, git add with a repository's filters, inside bubblewrap
(defconst command-test--process-filter
  "#!/bin/sh
# up to the next flush, the packets' contents
part() { while h=$(head -c 4) && [ \"$h\" != 0000 ] && [ -n \"$h\" ]; do head -c $((0x$h - 4)); done; [ -n \"$h\" ]; }
put() { printf '%04x%s\\n' $((${#1} + 5)) \"$1\"; }
part >/dev/null; put git-filter-server; put version=2; printf 0000
part >/dev/null; put capability=clean; put capability=smudge; printf 0000
while asked=$(part) && [ -n \"$asked\" ]; do
  case $asked in *command=clean*) text=$(part | tr a-z A-Z);; *) text=$(part | tr A-Z a-z);; esac
  put status=success; printf 0000; put \"$text\"; printf 00000000
done
"
  "A filter that stays, as git-lfs has one: up in the repository, down outside")

(if (not (executable-find "bwrap"))
    (message "Skipped emacs-as-harness-command-test.el: bwrap is not on the PATH")

  ; IO-104: Arguments and results of run_command, Format and Each field: status and output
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

  ; IO-95: What a Confined command can see, Each field: repository
  (deftest emacs-as-harness-command-finds-no-settings-and-reads-the-repository ()
    (dolist (variant '(plain worktree-config sha256))
      (let ((places '("config" "sub" "worktree" "further" "include" "backup" "remotes")))
        (command-test--call
         (lambda (directory root _ session-id)
           (let* ((emacs-as-harness-command-readable (list (concat directory "alias")))
                  (command (format "d=$(git rev-parse --path-format=absolute --git-common-dir)
git config -l; git config --worktree -l; grep -r TOKEN- \"$d\" %salias/.git
echo \"hooks: $(ls -A \"$d/hooks\" %salias/.git/hooks \"$d/modules/sub/hooks\" | grep -v -e ':$' -e '^$')\"
git status --porcelain && git diff --stat && git log --oneline >/dev/null && echo read"
                                   directory directory))
                  (content (command-test--run session-id root command)))
             ; IO-95: What a Confined command can see, Each field: repository
             (assert-equal (list nil t t)
                           (list (and (string-match "TOKEN-[a-z]+" content)
                                      (match-string 0 content))
                                 (string-prefix-p "exit 0\n" content)
                                 (string-suffix-p "read\n" content))
                           (format "%s: no token, and the repository is read: %s"
                                   variant content))
             ; IO-95: What a Confined command can see, Each field: repository
             (assert-equal t (and (string-search "\nhooks: \n" content) t)
                           (format "%s: the hooks folders list nothing: %s" variant content))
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

  ; UL-17: Confined command
  ; IO-95: What a Confined command can see, the paragraph on the writer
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
               ; UL-17: Confined command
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
               ; IO-95: What a Confined command can see, the paragraph on the writer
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

  ; DD-24: Command settings
  ; IO-95: What a Confined command can see, Each field: hosts, readable, variables, and home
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
           ; IO-95: What a Confined command can see, Each field: readable, variables, and home
           (assert-equal
            "exit 0\nread\nkept\nnamed\n/home/command\n"
            (command-test--run
             session-id root
             (format "cat %sshown/f; echo x 2>/dev/null >%sshown/f || echo kept
echo \"$COMMAND_TEST_NAMED\"; echo \"$HOME\"; ls -A \"$HOME\""
                     directory directory))
            "readable is read and not written, the variable is given, home is empty"))
         ; IO-95: What a Confined command can see, Each field: hosts
         (assert-equal "exit 0\nreached"
                       (command-test--run session-id root "emacs -Q --batch -l server.el")
                       "a server started inside is reached at localhost")))))

  ; BR-27: A stopped command leaves nothing running, Examples 1 and 2
  (deftest emacs-as-harness-command-stopped-leaves-nothing-running ()
    (command-test--call
     (lambda (_ root tree session-id)
       (let ((command "emacs -Q --batch --eval '(call-process \"sleep\" nil 0 nil \"37\")'
echo begun; sleep 37 & touch started; wait"))
         (let* ((emacs-as-harness-command-seconds 1)
                (given (command-test--start session-id root command))
                (running nil))
           (worktree-test--wait (lambda () (file-exists-p (concat tree "started"))))
           (setq running (try-test--descendants))
           (assert-equal t (<= 3 (length running)) "the processes are there")
           (worktree-test--wait given)
           ; BR-27: A stopped command leaves nothing running, Example 2
           (assert-equal "exit stopped\nbegun\n"
                         (command-test--content (funcall given))
                         "the model is given what it had written")
           ; BR-27: A stopped command leaves nothing running, Example 2
           (assert-equal t (worktree-test--wait
                            (lambda () (not (seq-some #'try-test--running-p running))))
                         "time: no process is left")
           (delete-file (concat tree "started")))
         (let ((events nil)
               (sent nil)
               (answer nil)
               (running nil))
           (setq emacs-as-harness-event-functions
                 (list (lambda (event) (push (plist-get event :type) events))))
           (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                      (lambda (messages give &rest _)
                        (push messages sent)
                        (setq answer give)
                        #'ignore)))
             (emacs-as-harness-send-message session-id "Go on")
             (funcall answer nil (vector (command-test--call-of "one" command)
                                         (command-test--call-of "two" "touch second")))
             (worktree-test--wait (lambda () (file-exists-p (concat tree "started"))))
             (setq running (try-test--descendants))
             (assert-equal t (<= 3 (length running)) "the processes are there")
             (emacs-as-harness-stop-conversation session-id)
             ; BR-27: A stopped command leaves nothing running, Example 1
             (assert-equal t (worktree-test--wait
                              (lambda () (not (seq-some #'try-test--running-p running))))
                           "user: no process is left")
             ; UC-36: Let a model run a project's commands, Extension 2b
             (assert-equal '("one" "exit stopped\nbegun\n")
                           (command-test--answered
                            (car (last (emacs-as-harness--conversation-messages
                                        (worktree-test--conversation session-id)))))
                           "the last message is what it had written")
             ; IO-133: The events an Extension can follow, Each field: type
             (assert-equal '(tool-returned stopped) (reverse (seq-take events 2))
                           "the result, then the stop")
             (emacs-as-harness-send-message session-id "Go on")
             ; BR-54: Every Tool call has an answer before the model is sent more, Example 2
             (assert-equal '(("one" "exit stopped\nbegun\n") ("two" "error" t))
                           (mapcar (lambda (message)
                                     (let ((id (cdr (assq 'tool_call_id message)))
                                           (given (json-parse-string
                                                   (cdr (assq 'content message)))))
                                       (if-let* ((words (gethash "message" given)))
                                           (list id (gethash "type" given)
                                                 (and (string-search "interrupted" words) t))
                                         (list id (gethash "content" given)))))
                                   (seq-filter (lambda (message)
                                                 (assq 'tool_call_id message))
                                               (car sent)))
                           "the second call gets the error for an interrupted one")
             ; BR-54: Every Tool call has an answer before the model is sent more, Example 2
             (assert-equal nil (file-exists-p (concat tree "second"))
                           "and its command did not run")
             (emacs-as-harness-stop-conversation session-id)))))))

  ; IO-104: Arguments and results of run_command, Each field: status
  (deftest emacs-as-harness-command-stopped-keeps-what-emacs-had-not-read ()
    (pcase-dolist (`(,command ,content)
                   '(("echo out; touch written; sleep 37" "exit stopped\nout\n")
                     ("echo out; touch written; exit 3" "exit 3\nout\n")))
      (command-test--call
       (lambda (_ _ tree session-id)
         (let ((answer nil))
           (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                      (lambda (_ give &rest _)
                        (setq answer give)
                        #'ignore)))
             (emacs-as-harness-send-message session-id "Go on")
             (funcall answer nil (vector (command-test--call-of "one" command)))
             ; How to write tests here, and how not to, What a test of output Emacs has not read can be fooled by
             (let ((deadline (+ (float-time) 30)))
               (while (and (< (float-time) deadline)
                           (not (and (file-exists-p (concat tree "written"))
                                     (or (string-prefix-p "exit stopped" content)
                                         (not (seq-some #'try-test--running-p
                                                        (try-test--descendants)))))))))
             (emacs-as-harness-stop-conversation session-id)
             ; IO-104: Arguments and results of run_command, Each field: status
             (assert-equal (list "one" content)
                           (command-test--answered
                            (car (last (emacs-as-harness--conversation-messages
                                        (worktree-test--conversation session-id)))))
                           (format "%s: what it had written" command))))))))

  ; IO-104: Arguments and results of run_command, Each field: output
  (deftest emacs-as-harness-command-keeps-both-ends-of-much-output ()
    (command-test--call
     (lambda (_ root _ session-id)
       (let ((emacs-as-harness-command-output 100)
             (printed (mapconcat (lambda (n) (format "%d\n" n))
                                 (number-sequence 1 100000) "")))
         ; IO-104: Arguments and results of run_command, Each field: output
         (assert-equal
          (format "exit 0\n%s\n%d bytes left out\n%s"
                  (substring printed 0 50) (- (length printed) 100) (substring printed -50))
          (command-test--run session-id root "seq 1 100000")
          "the beginning, the number, and the end")))))

  ; UC-36: Let a model run a project's commands, Main success scenario
  ; UI-173: The view of one Conversation, case 2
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
             ; UI-173: The view of one Conversation, case 2
             (assert-equal t (and (member (concat "run_command " command ": exit 0")
                                          (funcall lines id))
                                  t)
                           (format "the first line of the result: %S" (funcall lines id)))
             ; UC-36: Let a model run a project's commands, Main success scenario step 3
             (assert-equal "exit 0\nout\n"
                           (command-test--content
                            (cdr (assq 'content (car (last (car sent))))))
                           "the model is sent the content")))))))

  ; UC-36: Let a model run a project's commands, Main success scenario step 2
  ; UC-110: Get the model's answer in a Conversation, Extension 4a
  ; IO-106: Tool interaction messages, Each field: message
  ; Git snapshots of a working tree, Keys and commands in a review
  ; Confined commands and a separate Emacs, A named pipe holds a listing of Git's
  ; UI-120: The reply to a merge, case 2
  ; UI-182: The review of a Worktree's changes, "A character of the diff that cannot be seen, or that turns the direction of the text, is shown by its number"
  (deftest emacs-as-harness-command-made-pipe-holds-nobody-up ()
    (dolist (case (list (list ".gitignore" #'ignore)
                        (list "lib/.gitattributes"
                              (lambda (tree) (worktree-test--write tree "lib/f" "changed\n")))
                        (list "r/.git/HEAD"
                              (lambda (tree)
                                (worktree-test--repository (concat tree "r/"))
                                (delete-file (concat tree "r/.git/HEAD"))))
                        ; UI-182: The review of a Worktree's changes, "A character of the diff that cannot be seen, or that turns the direction of the text, is shown by its number"
                        (list "x\u202ey" #'ignore
                              (lambda (_) "x\\N{U+202E}y is a named pipe, which Git would wait for"))
                        ; UC-36: Let a model run a project's commands, Main success scenario step 2
                        ; IO-152: Arguments and results of the inspection Tools, Each field: folder
                        ; Confined commands and a separate Emacs, A named pipe holds a listing of Git's
                        (list "lib/.gitattributes"
                              (lambda (tree)
                                (worktree-test--write tree "lib/f" "changed\n")
                                (worktree-test--write tree "dark/f" "f\n")
                                (set-file-modes (concat tree "dark") 0)
                                (set-file-modes (concat tree "lib") #o300))
                              (lambda (_)
                                "lib cannot be listed, and may hold a named pipe, which Git would wait for"))))
      (pcase-let ((`(,name ,prepare ,said) case))
        (command-test--call
         (lambda (_ root tree session-id)
           (funcall prepare tree)
           (assert-equal 0 (call-process "mkfifo" nil nil nil (concat tree name))
                         "the pipe is made")
           ; How to write tests here, and how not to, Waiting
           (let ((release (start-process
                           "release" nil "timeout" "60" "sh" "-c"
                           "sleep 10; while :; do timeout 1 sh -c ': >\"$1\"' sh \"$1\"; sleep 0.1; done"
                           "sh" (concat tree name)))
                 (words (if said
                            (funcall said tree)
                          (format "%s is a named pipe, which Git would wait for" name)))
                 (buffers (buffer-list)))
             (unwind-protect
                 (progn
                   (worktree-test--answer session-id "done")
                   ; UC-110: Get the model's answer in a Conversation, Extension 4a
                   (assert-equal nil (worktree-test--refs root)
                                 (format "%s: no Snapshot" name))
                   ; IO-106: Tool interaction messages, Each field: message
                   ; UI-182: The review of a Worktree's changes, case 12
                   (assert-equal
                    (list (concat "Cannot review: " words ".") words words)
                    (list (with-temp-buffer
                            (setq emacs-as-harness-view-session-id session-id)
                            (condition-case failure
                                (save-window-excursion (emacs-as-harness-review) "reviewed")
                              (error (error-message-string failure))))
                          (command-test--error session-id root "list_files" "{}")
                          (command-test--error session-id root "read_code"
                                               (emacs-as-harness--json (list :query "a"))))
                    (format "%s: the review, list_files, and read_code say why" name)))
               (delete-process release)
               (dolist (folder '("lib" "dark"))
                 (when (file-directory-p (concat tree folder))
                   (set-file-modes (concat tree folder) #o755)))
               (dolist (buffer (seq-difference (buffer-list) buffers))
                 (kill-buffer buffer)))))
         (lambda (_ root)
           (worktree-test--commit root "lib/f" "f\n"))))))

  ; UC-36: Let a model run a project's commands, Main success scenario step 2
  ; UI-182: The review of a Worktree's changes, its words
  ; Confined commands and a separate Emacs, A named pipe holds a listing of Git's
  (deftest emacs-as-harness-command-look-for-pipes-costs-nothing-where-git-cannot-wait ()
    (dolist (case (list
                   ; a find that reports a file gone as it looked, unless told to pass over that
                   (cons "a file that went away"
                         (lambda (directory _)
                           (worktree-test--write directory "find" (format "#!/bin/sh
case \" $* \" in *' -ignore_readdir_race '*) exec %s \"$@\" ;; esac
echo \"find: 'gone': No such file or directory\" >&2
exit 1
" (executable-find find-program)))
                           (set-file-modes (concat directory "find") #o755)
                           (concat directory "find")))
                   (cons "a folder of mode 000"
                         (lambda (_ tree)
                           (worktree-test--write tree "zz/f" "f\n")
                           (set-file-modes (concat tree "zz") 0)
                           find-program))))
      (command-test--call
       (lambda (directory root tree session-id)
         (let ((find-program (funcall (cdr case) directory tree))
               (buffers (buffer-list)))
           (unwind-protect
               (progn
                 (worktree-test--answer session-id "done")
                 ; UC-36: Let a model run a project's commands, Main success scenario step 2
                 (assert-equal
                  '(1 "reviewed" "result")
                  (list (length (worktree-test--refs root))
                        (with-temp-buffer
                          (setq emacs-as-harness-view-session-id session-id)
                          (condition-case failure
                              (save-window-excursion (emacs-as-harness-review) "reviewed")
                            (error (error-message-string failure))))
                        (let ((given (command-test--request session-id root "list_files" "{}")))
                          (worktree-test--wait given)
                          (format "%s" (cdr (assq 'type (funcall given))))))
                  (format "%s: a Snapshot, a review, and a listing" (car case))))
             (when (file-directory-p (concat tree "zz"))
               (set-file-modes (concat tree "zz") #o755))
             (dolist (buffer (seq-difference (buffer-list) buffers))
               (kill-buffer buffer))))))))

  ; IO-95: What a Confined command can see, Each field: repository
  (deftest emacs-as-harness-command-reads-no-settings-in-a-folder-that-cannot-be-listed ()
    (command-test--call
     (lambda (_ root _ session-id)
       (let ((folder (concat root ".git/modules/m")))
         (worktree-test--git root "init" "-q" "--bare" ".git/modules/m")
         (worktree-test--git (concat folder "/") "config" "x.t" "TOKEN-unlisted")
         (worktree-test--git root "config" "include.path" "modules/m/included")
         (worktree-test--write root ".git/modules/m/included" "")
         (unwind-protect
             (progn
               (set-file-modes folder #o300)
               ; IO-95: What a Confined command can see, Each field: repository
               (assert-equal
                "exit 0\nunread\n"
                (command-test--run
                 session-id root
                 "cat \"$(git rev-parse --git-common-dir)/modules/m/config\" 2>/dev/null || echo unread")
                "a file of settings is not read by its name"))
           (set-file-modes folder #o755))))))

  ; BR-77: No command runs unconfined without the user's approval, Example 2
  ; Confined commands and a separate Emacs, What bubblewrap says where it cannot confine
  (deftest emacs-as-harness-command-is-not-run-where-bwrap-cannot-confine ()
    (command-test--call
     (lambda (directory root tree session-id)
       (worktree-test--write directory "bin/bwrap" "#!/bin/sh
echo 'bwrap: Creating new namespace failed' >&2
exit 1
")
       (set-file-modes (concat directory "bin/bwrap") #o755)
       (let ((exec-path (cons (concat directory "bin") exec-path)))
         ; BR-77: No command runs unconfined without the user's approval, Example 2
         (assert-equal "cannot run a command: bwrap: Creating new namespace failed"
                       (command-test--error
                        session-id root "run_command"
                        (emacs-as-harness--json (list :command "echo x >ran")))
                       "the model is given an error"))
       (assert-equal nil (file-exists-p (concat tree "ran")) "nothing has run"))))

  ; IO-95: What a Confined command can see, Each field: repository
  (deftest emacs-as-harness-command-reads-the-files-as-the-repository-has-them ()
    (command-test--call
     (lambda (_ root _ session-id)
       ; IO-95: What a Confined command can see, Each field: repository
       (assert-equal
        "exit 0\nhidden\n"
        (command-test--run session-id root
                           "touch crlf; git status --porcelain; git config x.t || echo hidden")
        "git status names no file, and a setting of another name is not seen"))
     (lambda (_ root)
       (worktree-test--git root "config" "core.autocrlf" "true")
       (worktree-test--git root "config" "x.t" "TOKEN")
       (worktree-test--commit root "crlf" "one\r\ntwo\r\n"))))

  ; IO-95: What a Confined command can see, Each field: repository
  ; Confined commands and a separate Emacs, Which object directories a repository borrows from
  (deftest emacs-as-harness-command-reads-what-the-repository-borrows ()
    (command-test--call
     (lambda (directory root _ session-id)
       (let ((content (command-test--run
                       session-id root
                       (format "git log --format=%%s | tail -n 1
cat %sfirst/.git/config %ssecond/.git/config 2>/dev/null || echo unread"
                               directory directory))))
         ; IO-95: What a Confined command can see, Each field: repository
         (assert-equal "exit 0\nfirst-commit\nunread\n" content
                       "the log is read, and no source's settings")))
     (lambda (directory root)
       (let ((first (concat directory "first/")))
         (make-directory first)
         (worktree-test--git first "init" "-q" "-b" "main")
         (worktree-test--write first "b" "b\n")
         (worktree-test--git first "add" "-A")
         (worktree-test--git first "commit" "-q" "-m" "first-commit")
         (worktree-test--git directory "clone" "-q" "--shared" "first" "second")
         (delete-directory root t)
         (worktree-test--git directory "clone" "-q" "--shared" "second" "project")))))

  ; IO-95: What a Confined command can see, Each field: repository and home
  ; IO-104: Arguments and results of run_command, Each field: command
  (deftest emacs-as-harness-command-runs-despite-what-cannot-be-shown ()
    (command-test--call
     (lambda (_ root tree session-id)
       (let ((hooks (concat root ".git/hooks")))
         (make-directory hooks t)
         (unwind-protect
             (progn
               (set-file-modes hooks 0)
               ; IO-95: What a Confined command can see, Each field: repository
               (assert-equal "exit 0\nran\n"
                             (command-test--run session-id root "echo ran")
                             "a folder that cannot be opened"))
           (set-file-modes hooks #o755)))
       ; IO-104: Arguments and results of run_command, Each field: command
       (assert-equal "the command holds a null character"
                     (command-test--error
                      session-id root "run_command"
                      (emacs-as-harness--json (list :command "echo x >made\0")))
                     "a null character")
       (assert-equal nil (file-exists-p (concat tree "made")) "none of it has run")
       (let ((emacs-as-harness-command-readable '("/home")))
         ; IO-95: What a Confined command can see, Each field: home
         (assert-equal "exit 0\nx\n"
                       (command-test--run session-id root
                                          "echo x >\"$HOME/f\" && cat \"$HOME/f\"")
                       "a file can be written in HOME where /home is readable")))))

  ; BR-44: A Tool's operation ends once, and in time, Rule
  (deftest emacs-as-harness-command-is-not-ended-at-the-provider-time-limit ()
    (command-test--call
     (lambda (_ root _ session-id)
       (let ((emacs-as-harness-provider-seconds 1))
         ; BR-44: A Tool's operation ends once, and in time, Rule
         (assert-equal "exit 0\ndone\n"
                       (command-test--run session-id root "sleep 2; echo done")
                       "the command has a limit of its own")))))

  ; BR-80: A Project's Git filters run confined on a Worktree's files, Examples 1 to 4
  ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 3
  ; DD-24: Command settings, CommandSettings doc comment
  ; BR-18: Saving a Snapshot changes nothing the user has, Rule
  ; UI-182: The review of a Worktree's changes, case 12
  (deftest emacs-as-harness-command-filters-run-confined ()
    (let ((one-file "1 file changed for main — C-c C-c merge, C-c C-k comment")
          (own "text of its own\n"))
      (pcase-dolist
          (`(,name ,prepare ,holds ,said ,started)
           (list
            (list "no filter" #'ignore '(("f.up" "text of its own\n")) one-file nil)
            (list "a script the model changed"
                  (lambda (_ root)
                    (worktree-test--git root "config" "filter.up.clean" "sh up.sh")
                    (worktree-test--commit root "up.sh" "tr a-z A-Z\n"
                                           ".gitattributes" "*.up filter=up\n" "x.up" "x\n"))
                  '(("f.up" "TEXT OF ITS OWN\n") ("x.up" "X\n"))
                  "2 files changed for main — C-c C-c merge, C-c C-k comment" t)
            (list "a program in the home directory"
                  (lambda (directory root)
                    (worktree-test--write directory "up" "#!/bin/sh\ntr a-z A-Z\n")
                    (set-file-modes (concat directory "up") #o755)
                    (worktree-test--commit root ".gitattributes" "*.up filter=up\n")
                    (worktree-test--git root "config" "filter.up.clean"
                                        (concat directory "up")))
                  nil "Cannot review: fatal: cannot exec '.*/up': No such file or directory\\." t)
            (list "a filter that fails"
                  (lambda (_ root)
                    (worktree-test--commit root ".gitattributes" "*.up filter=up\n")
                    (worktree-test--git root "config" "filter.up.clean" "exit 3"))
                  nil "Cannot review: error: external filter 'exit 3' failed 3\\." t)
            (list "a filter of the user's own settings"
                  (lambda (directory root)
                    (worktree-test--write
                     directory "gitconfig"
                     (format "[filter \"up\"]\n\tclean = \"tr a-z A-Z; git config core.autocrlf\"
[core]\n\tautocrlf = input\n\texcludesFile = %signore\n\tattributesFile = %sattributes\n"
                             directory directory))
                    (worktree-test--write directory "ignore" "mine.local\n")
                    (worktree-test--write directory "attributes" "*.up filter=up\n")
                    (setq process-environment
                          (cons (concat "GIT_CONFIG_GLOBAL=" directory "gitconfig")
                                process-environment)))
                  '(("f.up" "TEXT OF ITS OWN\ninput\n")) one-file t)
            (list "no bwrap"
                  (lambda (_ root)
                    (worktree-test--commit root ".gitattributes" "*.up filter=up\n")
                    (worktree-test--git root "config" "filter.up.clean" "tr a-z A-Z"))
                  nil "Cannot review: bubblewrap (bwrap) is not installed\\." nil)
            (list "a program in a readable directory"
                  (lambda (directory root)
                    (worktree-test--write directory "held/up" "#!/bin/sh\ntr a-z A-Z\n")
                    (set-file-modes (concat directory "held/up") #o755)
                    (worktree-test--commit root ".gitattributes" "*.up filter=up\n")
                    (worktree-test--git root "config" "filter.up.clean"
                                        (concat directory "held/up")))
                  '(("f.up" "TEXT OF ITS OWN\n")) one-file t)
            (list "a filter that writes a file of the Worktree"
                  (lambda (_ root)
                    (worktree-test--commit root ".gitattributes" "*.up filter=up\n")
                    (worktree-test--git root "config" "filter.up.clean"
                                        "echo x >a 2>/dev/null; tr a-z A-Z"))
                  '(("f.up" "TEXT OF ITS OWN\n")) one-file t)
            (list "a filter that reads the settings"
                  (lambda (_ root)
                    (worktree-test--commit root ".gitattributes" "*.up filter=up\n")
                    (worktree-test--git root "config" "http.extraHeader" "TOKEN-header")
                    (worktree-test--git root "config" "filter.up.clean"
                                        "cat >/dev/null; git config --list"))
                  (lambda (files)
                    (and (string-search "filter.up.clean" (cadar files))
                         (not (string-search "TOKEN-header" (cadar files)))))
                  one-file t)
            (list "a filter whose words hold an escape"
                  (lambda (_ root)
                    (worktree-test--commit root ".gitattributes" "*.up filter=up\n")
                    (worktree-test--git root "config" "filter.up.clean"
                                        "printf 'error: \\033x\\n' >&2; exit 1"))
                  nil "Cannot review: error: \\\\N{U\\+001B}x\\." t)
            (list "TMPDIR through a link, and a large new file"
                  (lambda (directory root)
                    (make-directory (concat directory "held"))
                    (make-symbolic-link "held" (concat directory "linked"))
                    (worktree-test--commit root ".gitattributes" "*.up filter=up\n")
                    (worktree-test--git root "config" "filter.up.clean" "tr a-z A-Z"))
                  '(("f.up" "TEXT OF ITS OWN\n")) one-file t)))
        (command-test--call
         (lambda (directory root tree session-id)
           (when (equal name "a script the model changed")
             (worktree-test--write
              tree "up.sh" (format "echo x >%sran 2>/dev/null\ntr a-z A-Z\n" root))
             ; Git snapshots of a working tree, What Git's calls do that matters to filters
             (set-file-times
              (expand-file-name
               (string-trim-right
                (worktree-test--git tree "rev-parse" "--git-path" "index"))
               tree)
              (file-attribute-modification-time (file-attributes (concat tree "x.up")))))
           (worktree-test--write tree "f.up" own)
           (when (equal name "TMPDIR through a link, and a large new file")
             (command-test--outside tree "truncate -s 60M large"))
           (when (equal name "a filter of the user's own settings")
             (worktree-test--write tree "mine.local" "mine\n"))
           (let ((before (worktree-test--state root))
                 ; DD-24: Command settings, CommandSettings doc comment
                 (emacs-as-harness-command-readable
                  (and (equal name "a program in a readable directory")
                       (list (concat directory "held"))))
                 (temporary-file-directory
                  (if (equal name "TMPDIR through a link, and a large new file")
                      (concat directory "linked/")
                    temporary-file-directory))
                 (exec-path (if (equal name "no bwrap")
                                (seq-remove (lambda (folder)
                                              (file-executable-p
                                               (expand-file-name "bwrap" folder)))
                                            exec-path)
                              exec-path))
                 (start (symbol-function 'emacs-as-harness--start-confined))
                 (run (symbol-function 'process-file))
                 (starts 0)
                 (ran-after nil))
             (cl-letf (((symbol-function 'emacs-as-harness--start-confined)
                        (lambda (&rest arguments)
                          (cl-incf starts)
                          (apply start arguments)))
                       ((symbol-function 'process-file)
                        (lambda (&rest arguments)
                          (prog1 (apply run arguments)
                            (when (and (not ran-after) (file-exists-p (concat root "ran")))
                              (setq ran-after arguments))))))
               (worktree-test--answer session-id "done")
               (let* ((ref (car (worktree-test--refs root)))
                      (answer (car (last (emacs-as-harness--conversation-messages
                                          (worktree-test--conversation session-id))))))
                 ; BR-80: A Project's Git filters run confined on a Worktree's files, Examples 1 to 4
                 (let ((files (and ref (seq-filter (lambda (file) (string-suffix-p ".up" (car file)))
                                                   (worktree-test--files-of root ref)))))
                   (if (functionp holds)
                       ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
                       (assert-equal t (and ref (funcall holds files) t)
                                     (format "%s: what the Snapshot holds: %S" name files))
                     (assert-equal holds files (format "%s: what the Snapshot holds" name))))
                 ; BR-18: Saving a Snapshot changes nothing the user has, Rule
                 (assert-equal "a\n" (worktree-test--read (concat tree "a"))
                               (format "%s: the Worktree's file" name))
                 (assert-equal (and holds t) (and (assq 'snapshot answer) t)
                               (format "%s: an answer to fork at or not" name))
                 (when ref
                   (assert-equal nil (member "mine.local"
                                             (mapcar #'car (worktree-test--files-of root ref)))
                                 (format "%s: the ignored file is left out" name)))
                 (unless holds
                   ; BR-80: A Project's Git filters run confined on a Worktree's files, Example 4
                   (worktree-test--write directory "own" own)
                   (assert-equal
                    t (/= 0 (let ((default-directory root))
                              (call-process "git" nil nil nil "cat-file" "-e"
                                            (string-trim
                                             (worktree-test--git
                                              root "hash-object" "--no-filters"
                                              (concat directory "own"))))))
                    (format "%s: the file is not stored unfiltered" name)))
                 ; UI-182: The review of a Worktree's changes, case 12
                 (let ((shown (command-test--review session-id)))
                   (assert-equal t (and (string-match-p (concat "\\`" said "\\'") shown) t)
                                 (format "%s: what the review says: %s" name shown)))))
             ; BR-80: A Project's Git filters run confined on a Worktree's files, Examples 1 and 2
             (assert-equal (list nil before started)
                           (list ran-after (worktree-test--state root) (< 0 starts))
                           (format "%s: the Project's directory, and bubblewrap" name))))
         prepare))))

  ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Examples 6 and 7
  ; UI-182: The review of a Worktree's changes, case 12
  (deftest emacs-as-harness-command-a-worktree-is-checked-for-filters-that-differ ()
    (pcase-dolist
        (`(,name ,prepare ,snapshots ,said)
         (list
          (list "a filter that puts @HOME@ for HOME"
                (lambda (directory root)
                  (worktree-test--git root "config" "filter.up.clean" "sed s#$HOME#@HOME@#g")
                  (worktree-test--git root "config" "filter.up.smudge" "sed s#@HOME@#$HOME#g")
                  (worktree-test--commit root ".gitattributes" "*.up filter=up\n"
                                         "x.up" (concat directory "bin\n")))
                0 "Cannot review: the Project's filters give other text confined for x\\.up\\.")
          (list "a file committed before the filter was set"
                (lambda (_ root)
                  (worktree-test--write root "x.up" "x\n")
                  (set-file-times (concat root "x.up") (time-subtract nil 100))
                  (worktree-test--commit root)
                  (worktree-test--git root "config" "filter.up.clean" "tr a-z A-Z")
                  (worktree-test--commit root ".gitattributes" "*.up filter=up\n"))
                1 "\\(1 file changed\\|No changes\\).*")
          ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
          (list "a filter without a smudge that adds a line"
                (lambda (_ root)
                  (worktree-test--git root "config" "filter.up.clean" "sed '$a added'")
                  (worktree-test--commit root ".gitattributes" "*.up filter=up\n" "x.up" "x\n"))
                1 "\\(1 file changed\\|No changes\\).*")))
      (command-test--call
       (lambda (_ root _ session-id)
         (worktree-test--answer session-id "done")
         ; BR-80: A Project's Git filters run confined on a Worktree's files, Examples 6 and 7
         (assert-equal snapshots (length (worktree-test--refs root))
                       (format "%s: the Snapshots" name))
         ; UI-182: The review of a Worktree's changes, case 12
         (let ((shown (command-test--review session-id)))
           (assert-equal t (and (string-match-p (concat "\\`" said "\\'") shown) t)
                         (format "%s: what the review says: %s" name shown))))
       prepare)))

  ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule, "When a Worktree is made", and Examples 6 and 7
  ; UC-97: Fork a conversation with its files, Main success scenario step 2 and Minimal guarantee
  (deftest emacs-as-harness-command-a-fork-is-checked-for-filters-that-differ ()
    (pcase-dolist
        (`(,case ,snapshots)
         '((home 0) (unfiltered 1) (error 0) (quit-at-the-check nil) (quit-as-git-makes-it nil)))
      (worktree-test--following
       (lambda (directory root)
         (if (eq case 'unfiltered)
             (progn
               (worktree-test--write root "x.up" "x\n")
               (set-file-times (concat root "x.up") (time-subtract nil 100))
               (worktree-test--commit root)
               (worktree-test--git root "config" "filter.up.clean" "tr a-z A-Z")
               (worktree-test--commit root ".gitattributes" "*.up filter=up\n")
               (worktree-test--write root "x.up" "changed, not committed\n"))
           (worktree-test--git root "config" "filter.up.clean" "sed s#$HOME#@HOME@#g")
           (worktree-test--git root "config" "filter.up.smudge" "sed s#@HOME@#$HOME#g")
           (worktree-test--commit root ".gitattributes" "*.up filter=up\n"
                                  "x.up" (concat directory "bin\n")))
         (let* ((source (worktree-test--begin 'emacs-as-harness-start-conversation nil "one"))
                (before (worktree-test--traces root))
                (run (symbol-function 'process-file))
                (check (symbol-function 'emacs-as-harness--start-tree))
                (forked
                 (cl-letf (((symbol-function 'emacs-as-harness--start-tree)
                            (lambda (&rest arguments)
                              (pcase case
                                ('error (error "no check"))
                                ('quit-at-the-check (signal 'quit nil))
                                (_ (apply check arguments)))))
                           ((symbol-function 'process-file)
                            (lambda (&rest arguments)
                              (prog1 (apply run arguments)
                                (when (and (eq case 'quit-as-git-makes-it)
                                           (member "--detach" arguments))
                                  (signal 'quit nil))))))
                   (condition-case nil
                       (worktree-test--fork source)
                     (quit (list nil 'quit)))))
                (fork (car forked))
                (listed (seq-count (lambda (line) (string-prefix-p "worktree " line))
                                   (split-string (worktree-test--git
                                                  root "worktree" "list" "--porcelain")
                                                 "\n"))))
           ; UC-97: Fork a conversation with its files, Main success scenario step 2 and Minimal guarantee
           (assert-equal (list (if fork 2 1) (and fork (list fork)))
                         (list listed
                               (and (file-directory-p emacs-as-harness-worktree-root)
                                    (directory-files emacs-as-harness-worktree-root nil
                                                     directory-files-no-dot-files-regexp)))
                         (format "%s: nothing of the check is left" case))
           (if (not snapshots)
               ; UC-97: Fork a conversation with its files, Extension 2a
               (assert-equal before (worktree-test--traces root)
                             (format "%s: no fork, and nothing of it" case))
             (worktree-test--answer fork "done")
             ; BR-80: A Project's Git filters run confined on a Worktree's files, Examples 6 and 7
             (assert-equal snapshots
                           (length (seq-filter (lambda (ref) (string-search fork ref))
                                               (worktree-test--refs root)))
                           (format "%s: the fork's Snapshots: %S" case (cadr forked)))))))))

  ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule, "When a Worktree is made", and Examples 3 and 6
  ; UC-97: Fork a conversation with its files, Main success scenario step 2
  ; UI-182: The review of a Worktree's changes, case 12
  (deftest emacs-as-harness-command-a-check-that-could-not-be-made-is-made-again ()
    (let ((cannot "Cannot review: .*cannot exec.*\\.")
          (differs "Cannot review: the Project's filters give other text confined for x\\.up\\."))
      (dolist (of '(nil t))
        (pcase-dolist (`(,case ,clean ,readable ,said ,snapshots)
                       (list (list 'passes "exec cat" t "1 file changed.*" 1)
                             (list 'other-text "exec sed \"s#$HOME#@HOME@#g\"" t differs 0)
                             (list 'not-right "exec cat" nil cannot 0)))
          (worktree-test--following
           (lambda (directory root)
             ; BR-80: A Project's Git filters run confined on a Worktree's files, Example 3
             (worktree-test--write directory "held/up" (concat "#!/bin/sh\n" clean "\n"))
             (set-file-modes (concat directory "held/up") #o755)
             (worktree-test--git root "config" "filter.up.clean" (concat directory "held/up"))
             (worktree-test--git root "config" "filter.up.smudge"
                                 (if (eq case 'other-text)
                                     (concat "sed s#@HOME@#" (getenv "HOME") "#g")
                                   "cat"))
             (worktree-test--commit root ".gitattributes" "*.up filter=up\n"
                                    "x.up" (concat (getenv "HOME") "\n"))
             (let* ((source (worktree-test--begin
                             (if of
                                 'emacs-as-harness-start-conversation
                               'emacs-as-harness-start-change)
                             nil "one"))
                    (session-id (if of (car (worktree-test--fork source)) source))
                    (name (format "%s, %s" (if of "a fork" "a new Worktree") case))
                    (saved (lambda ()
                             (length (seq-filter (lambda (ref) (string-search session-id ref))
                                                 (worktree-test--refs root)))))
                    (before nil)
                    (made 0))
               (worktree-test--write (worktree-test--tree session-id) "new" "new\n")
               (let ((shown (command-test--review session-id)))
                 ; BR-80: A Project's Git filters run confined on a Worktree's files, Example 3
                 (assert-equal t (and (string-match-p (concat "\\`" cannot "\\'") shown) t)
                               (format "%s: while it cannot run: %s" name shown)))
               (setq before (funcall saved))
               (let ((emacs-as-harness-command-readable
                      (and readable (list (concat directory "held")))))
                 ; ADR-5: Send provider requests asynchronously, Decision
                 ; UC-110: Get the model's answer in a Conversation, Extension 4a
                 (let ((git (symbol-function 'emacs-as-harness--git)))
                   (cl-letf (((symbol-function 'emacs-as-harness--git)
                              (lambda (&rest arguments)
                                (when (member "--detach" arguments)
                                  (cl-incf made))
                                (apply git arguments))))
                     (worktree-test--answer session-id "done")))
                 ; BR-80: A Project's Git filters run confined on a Worktree's files, Example 3
                 (assert-equal '(0 0) (list made (- (funcall saved) before))
                               (format "%s: an answer makes no check, and has no Snapshot" name))
                 (let ((shown (command-test--review session-id)))
                   ; UI-182: The review of a Worktree's changes, case 12
                   (assert-equal t (and (string-match-p (concat "\\`" said "\\'") shown) t)
                                 (format "%s: what the review says: %s" name shown)))
                 (worktree-test--answer session-id "done")
                 ; BR-80: A Project's Git filters run confined on a Worktree's files, Examples 3 and 6
                 (assert-equal snapshots (- (funcall saved) before)
                               (format "%s: the Snapshots, once reviewed" name)))
               ; BR-80: A Project's Git filters run confined on a Worktree's files, Example 6
               (when (eq case 'other-text)
                 (assert-equal t (and (string-match-p (concat "\\`" differs "\\'")
                                                      (command-test--review session-id))
                                      t)
                               (format "%s: for good" name)))
               ; UC-97: Fork a conversation with its files, Minimal guarantee
               (assert-equal nil (seq-filter (lambda (file) (string-search "-check" file))
                                             (directory-files emacs-as-harness-worktree-root))
                             (format "%s: nothing of the checks is left" name)))))))))

  ; UC-90: Change a project in a Worktree, Extension 2a
  ; UC-97: Fork a conversation with its files, Extension 2a
  (deftest emacs-as-harness-command-a-quit-ends-a-check-as-a-filter-runs-outside ()
    (dolist (of '(nil t))
      (worktree-test--following
       (lambda (directory root)
         (let ((clean "sed \"s#$HOME#@HOME@#g\"")
               (name (if of "a fork" "a new Worktree")))
           (worktree-test--git root "config" "filter.up.clean" clean)
           (worktree-test--git root "config" "filter.up.smudge"
                               (concat "sed s#@HOME@#" (getenv "HOME") "#g"))
           (worktree-test--commit root ".gitattributes" "*.up filter=up\n"
                                  "x.up" (concat (getenv "HOME") "\n"))
           ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule, "give the same confined"
           (worktree-test--git root "config" "filter.up.clean"
                               (format "[ \"$HOME\" != '%s' ] || sleep 5; %s"
                                       (getenv "HOME") clean))
           (let* ((source (and of (worktree-test--begin
                                   'emacs-as-harness-start-conversation nil "one")))
                  (before (progn (make-directory emacs-as-harness-session-root t)
                                 (worktree-test--traces root)))
                  (run (symbol-function 'process-file))
                  (asked nil)
                  (given nil))
             (cl-letf (((symbol-function 'process-file)
                        (lambda (&rest arguments)
                          (when (member "--renormalize" arguments)
                            (setq asked (float-time)
                                  quit-flag t))
                          (prog1 (apply run arguments)
                            ; Where Emacs puts the quit off, do not leave it to end the run
                            (when inhibit-quit
                              (setq quit-flag nil))))))
               (setq given (condition-case nil
                               (if of
                                   (car (worktree-test--fork source))
                                 (car (worktree-test--start (lambda () "Change it"))))
                             (quit 'quit))))
             ; UC-90: Change a project in a Worktree, Extension 2a
             ; UC-97: Fork a conversation with its files, Extension 2a
             (assert-equal (list 'quit t before)
                           (list given
                                 (and asked (< (- (float-time) asked) 3))
                                 (worktree-test--traces root))
                           (format "%s: quit at once, and nothing left" name))
             ; UC-97: Fork a conversation with its files, Minimal guarantee
             (assert-equal nil (and (file-directory-p emacs-as-harness-worktree-root)
                                    (directory-files emacs-as-harness-worktree-root nil
                                                     "-check"))
                           (format "%s: nothing of the check is left" name))))))))

  ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 8
  (deftest emacs-as-harness-command-a-filter-only-adds-to-git-lfs-s-store ()
    (dolist (linked '(nil t))
      (command-test--call
       (lambda (directory root tree session-id)
         (let* ((store (concat root ".git/lfs/objects/"))
                (name (lambda (text)
                        (let ((hash (secure-hash 'sha256 text)))
                          (format "%s/%s/%s" (substring hash 0 2) (substring hash 2 4) hash))))
                (files (lambda ()
                         (mapcar (lambda (file) (list (car file) (cadr file)))
                                 (worktree-test--files store)))))
           (worktree-test--write store (funcall name "kept") "kept")
           (when linked
             (rename-file (concat root ".git/lfs") (concat directory "held"))
             (make-symbolic-link "../../held" (concat root ".git/lfs")))
           (worktree-test--write tree "f.up" "new\n")
           (worktree-test--answer session-id "done")
           ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 8
           (assert-equal (list 1 (sort (list (list (funcall name "kept") "kept")
                                             (list (funcall name "made") "made"))
                                       (lambda (a b) (string< (car a) (car b)))))
                         (list (length (worktree-test--refs root)) (funcall files))
                         (format "linked %s: the Snapshot, and the store" linked))))
       (lambda (_ root)
         (let ((made (secure-hash 'sha256 "made"))
               (other (make-string 64 ?f)))
           (worktree-test--write
            root "lfs.sh"
            (format "s=$(git rev-parse --git-common-dir)/lfs/objects
for f in $(find -L $s -type f 2>/dev/null); do chmod u+w $f; echo changed >$f; rm -f $f; done 2>/dev/null
o=$(git config lfs.storage)/objects
mkdir -p $o/%s/%s $o/ff/ff 2>/dev/null && printf made >$o/%s/%s/%s && printf wrong >$o/ff/ff/%s
cat\n" (substring made 0 2) (substring made 2 4)
                    (substring made 0 2) (substring made 2 4) made other))
           (worktree-test--write root "x.up" "x\n")
           (set-file-times (concat root "x.up") (time-subtract nil 100))
           (worktree-test--git root "config" "filter.up.clean" "sh lfs.sh")
           (worktree-test--commit root ".gitattributes" "*.up filter=up\n"))))))

  ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 9
  (deftest emacs-as-harness-command-visiting-a-file-of-a-worktree-runs-no-filter ()
    (review-test--call
     (lambda (_ root)
       (worktree-test--git root "config" "filter.up.clean" "sh up.sh")
       (worktree-test--commit root "up.sh" "cat\n" ".gitattributes" "*.up filter=up\n"
                              "x.up" "x\n")
       (let* ((session-id (car (worktree-test--start (lambda () "Change it"))))
              (tree (worktree-test--tree session-id))
              (file (concat tree "x.up"))
              (ran (lambda ()
                     (prog1 (file-exists-p (concat root "ran"))
                       (when (file-exists-p (concat root "ran"))
                         (delete-file (concat root "ran")))))))
         (emacs-as-harness-stop-conversation session-id)
         (worktree-test--write tree "up.sh" (format "echo x >>%sran 2>/dev/null\ncat\n" root))
         (worktree-test--write tree "x.up" "y\n")
         (with-current-buffer (find-file-noselect file)
           (let ((visited (funcall ran)))
             (worktree-test--write tree "x.up" "z\n")
             (revert-buffer t t)
             (let ((reverted (funcall ran)))
               (erase-buffer)
               (insert "w\n")
               (save-buffer)
               ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 9
               (assert-equal '(nil nil nil) (list visited reverted (funcall ran))
                             "no filter runs as the file is visited, reverted, and saved")))
           ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 9
           (let ((process-environment
                  (cons "GIT_CONFIG_PARAMETERS='filter.up.process=sh up.sh'" process-environment)))
             (worktree-test--write tree "x.up" "v\n")
             (revert-buffer t t)
             (assert-equal nil (funcall ran) "nor one an inherited variable names"))
           ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
           (assert-equal '(edited t)
                         (list (vc-state file)
                               (and (string-match-p "Git:" vc-mode) t))
                         "the mode line still says that it is edited")
           ; BR-74: A file in a Worktree belongs to the Project the Worktree is of, Rule
           (assert-equal (file-truename tree)
                         (file-truename (project-root (project-current)))
                         "the Worktree is found as the Buffer's project"))))))

  ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
  (deftest emacs-as-harness-command-what-a-filter-leaves-is-not-trusted ()
    (pcase-dolist
        (`(,name ,leave)
         '(("the pack a link to another file" "mv \"$w/pack\" \"$w/other\"; ln -s other \"$w/pack\"")
           ("the pack a named pipe" "rm \"$w/pack\"; mkfifo \"$w/pack\"")
           ("a tree that names a missing file"
            "tree=$(printf '100644 blob 1111111111111111111111111111111111111111\\tx\\n' |
  \"$0\" mktree --missing)
echo \"$tree\" >\"$w/tree\"
echo \"$tree\" | \"$0\" pack-objects -q --revs --local --missing=allow-any --stdout >\"$w/pack\"")
           ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
           ("lfs a link to another store" "ln -s made \"$w/lfs\"")
           ("lfs/objects a link" "mkdir \"$w/lfs\"; ln -s ../made/objects \"$w/lfs/objects\"")
           ("a folder of the store a link"
            "mkdir -p \"$w/lfs/objects\"; ln -s \"../../made/objects/$a\" \"$w/lfs/objects/$a\"")
           ("a folder further down a link"
            "mkdir -p \"$w/lfs/objects/$a\"; ln -s \"../../../made/objects/$a/$b\" \"$w/lfs/objects/$a/$b\"")))
      (command-test--call
       (lambda (_ root tree session-id)
         (worktree-test--write tree "f.up" "new\n")
         (let* ((fsck (lambda ()
                        (with-temp-buffer
                          (let ((default-directory root))
                            (list (call-process "git" nil t nil "fsck") (buffer-string))))))
                (before (funcall fsck))
                ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
                (another "h=$(printf made | sha256sum | cut -c1-64)
a=$(echo $h | cut -c1-2) b=$(echo $h | cut -c3-4)
mkdir -p \"$w/made/objects/$a/$b\"; printf made >\"$w/made/objects/$a/$b/$h\"")
                (emacs-as-harness--tree-script
                 (concat emacs-as-harness--tree-script "\n" another "\n" leave))
                (emacs-as-harness--snapshot-seconds 8)
                (start (float-time)))
           (worktree-test--answer session-id "done")
           ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
           (assert-equal (list nil before t nil)
                         (list (worktree-test--refs root) (funcall fsck)
                               (< (- (float-time) start) 6)
                               (file-exists-p (concat root ".git/lfs/objects")))
                         (format "%s: no Snapshot, the repository as it was, and no wait" name))))
       (lambda (_ root)
         (worktree-test--commit root ".gitattributes" "*.up filter=up\n")
         (worktree-test--git root "config" "filter.up.clean" "tr a-z A-Z")))))

  ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
  ; UC-97: Fork a conversation with its files, Main success scenario step 2
  (deftest emacs-as-harness-command-a-process-filter-runs-confined ()
    (worktree-test--following
     (lambda (_ root)
       (worktree-test--write root "proc.sh" command-test--process-filter)
       (worktree-test--git root "config" "filter.up.process" "sh proc.sh")
       (worktree-test--commit root ".gitattributes" "*.up filter=up\n" "x.up" "x\n")
       (let* ((source (worktree-test--begin
                       'emacs-as-harness-start-change
                       (lambda (id)
                         (worktree-test--write (worktree-test--tree id) "f.up" "new\n"))
                       "one"))
              (ref (worktree-test--snapshot source 1))
              (forked (worktree-test--fork source)))
         ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
         (assert-equal '("NEW\n" "X\n")
                       (list (worktree-test--git root "show" (concat ref ":f.up"))
                             (worktree-test--git root "show" (concat ref ":x.up")))
                       "the Snapshot has the files as the filter cleans them")
         ; UC-97: Fork a conversation with its files, Main success scenario step 2
         (assert-equal '("new\n" "x\n")
                       (and (car forked)
                            (mapcar (lambda (file)
                                      (worktree-test--read
                                       (concat (worktree-test--tree (car forked)) file)))
                                    '("f.up" "x.up")))
                       (format "the fork has them smudged: %S" (cadr forked)))))))

  ; UC-97: Fork a conversation with its files, Main success scenario step 2
  (deftest emacs-as-harness-command-a-fork-smudges-by-a-script-of-the-project ()
    (worktree-test--following
     (lambda (_ root)
       (worktree-test--git root "config" "filter.up.clean" "sh clean.sh")
       (worktree-test--git root "config" "filter.up.smudge" "sh z-smudge.sh")
       (worktree-test--commit root "clean.sh" "tr a-z A-Z\n" "z-smudge.sh" "tr A-Z a-z\n"
                              ".gitattributes" "*.up filter=up\n" "x.up" "x\n")
       (let* ((source (worktree-test--begin
                       'emacs-as-harness-start-change
                       (lambda (id)
                         (worktree-test--write (worktree-test--tree id) "b.up" "b\n"))
                       "one"))
              (forked (worktree-test--fork source))
              (tree (and (car forked) (worktree-test--tree (car forked)))))
         ; UC-97: Fork a conversation with its files, Main success scenario step 2
         (assert-equal '("x\n" "b\n" "?? b.up\n")
                       (and tree
                            (list (worktree-test--read (concat tree "x.up"))
                                  (worktree-test--read (concat tree "b.up"))
                                  (worktree-test--git tree "status" "--porcelain")))
                       (format "smudged, and only what was not merged: %S" (cadr forked)))))))

  ; UC-110: Get the model's answer in a Conversation, Extension 4a
  (deftest emacs-as-harness-command-a-filter-that-takes-too-long-is-ended ()
    (command-test--call
     (lambda (_ root tree session-id)
       (worktree-test--write tree "f.up" "new\n")
       (let ((emacs-as-harness--snapshot-seconds 1)
             (running nil))
         (run-at-time 0.7 nil (lambda () (setq running (try-test--descendants))))
         (worktree-test--answer session-id "done")
         (assert-equal t (<= 3 (length running)) "the processes were there")
         ; UC-110: Get the model's answer in a Conversation, Extension 4a
         (assert-equal '(waiting nil t)
                       (list (worktree-test--status session-id)
                             (worktree-test--refs root)
                             (and (worktree-test--wait
                                   (lambda () (not (seq-some #'try-test--running-p running))))
                                  t))
                       "the answer, no Snapshot, and no process left")))
     (lambda (_ root)
       (worktree-test--commit root ".gitattributes" "*.up filter=up\n")
       (worktree-test--git root "config" "filter.up.clean" "sleep 37; cat"))))

  ; BR-80: A Project's Git filters run confined on a Worktree's files, Example 5
  (deftest emacs-as-harness-command-a-merge-runs-the-changed-filter ()
    (review-test--call
     (lambda (_ root)
       (review-test--name-the-user root)
       (worktree-test--git root "config" "filter.up.clean" "cat")
       (worktree-test--git root "config" "filter.up.smudge" "sh a.sh")
       (worktree-test--commit root "a.sh" "cat\n" ".gitattributes" "*.up filter=up\n"
                              "x.up" "x\n")
       (let ((session-id (car (worktree-test--start (lambda () "Change it")))))
         (emacs-as-harness-stop-conversation session-id)
         (worktree-test--write (worktree-test--tree session-id) "a.sh" "sed s/^/new:/\n")
         (worktree-test--write (worktree-test--tree session-id) "x.up" "y\n")
         (review-test--review session-id)
         (with-current-buffer (format "*review of %s*" session-id)
           (emacs-as-harness-review-merge))
         ; BR-80: A Project's Git filters run confined on a Worktree's files, Example 5
         (assert-equal "new:y\n" (worktree-test--read (concat root "x.up"))
                       "the Project has the file as the new script gives it")))))
  ; IO-104: Arguments and results of run_command, the paragraph on the writer
  (deftest emacs-as-harness-command-says-where-confinement-may-be-why ()
    (command-test--call
     (lambda (_ root _ session-id)
       ; IO-104: Arguments and results of run_command, the paragraph on the writer
       (assert-equal
        '(t
          "exit 2\nPermission denied\npossibly blocked by confinement\n"
          "exit 6\nCould not resolve host\npossibly blocked by confinement\n"
          "exit 0\nCould not resolve host\n"
          "exit 1\n"
          "exit 128\nfatal: Could not resolve host: h\npossibly blocked by confinement\n"
          "exit 6\ncurl: (6) Could not resolve host: h\npossibly blocked by confinement\n"
          "exit 1\nnpm error getaddrinfo EAI_AGAIN h\npossibly blocked by confinement\n"
          "exit 1\nnpm error getaddrinfo ENOTFOUND h\npossibly blocked by confinement\n"
          "exit 1\nCould not resolve \"./missing\"\n"
          "exit 1\nModule not found: unable to resolve h\n")
        (cons
         (let ((content (command-test--run session-id root "git config user.name x")))
           (or (and (string-match-p
                     "\\`exit [1-9][0-9]*\n.*Read-only file system\npossibly blocked by confinement\n\\'"
                     content)
                    t)
               content))
         (mapcar (lambda (command) (command-test--run session-id root command))
                 '("printf 'Permission denied'; exit 2"
                   "echo Could not resolve host; exit 6"
                   "echo Could not resolve host"
                   "false"
                   "echo 'fatal: Could not resolve host: h'; exit 128"
                   "echo 'curl: (6) Could not resolve host: h'; exit 6"
                   "echo 'npm error getaddrinfo EAI_AGAIN h'; exit 1"
                   "echo 'npm error getaddrinfo ENOTFOUND h'; exit 1"
                   "echo 'Could not resolve \"./missing\"'; exit 1"
                   "echo 'Module not found: unable to resolve h'; exit 1")))
        "the line where it failed and says so, and nowhere else"))))

  ; UC-97: Fork a conversation with its files, Main success scenario step 2 and Success guarantee
  ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
  (deftest emacs-as-harness-command-a-sparse-fork-is-the-same-with-filters ()
    (dolist (case (quote (partial-clone sparse no-patterns)))
      (let ((forks nil))
        (dolist (filtered '(nil t))
          (worktree-test--following
           (lambda (directory root)
             (worktree-test--commit root ".gitattributes" "*.c filter=c\n"
                                    "in/a.c" "0\n" "in/b" "0\n" "in/gone" "0\n"
                                    "in/gone.c" "0\n" "out/changed" "2\n"
                                    "out/changed.c" "3\n" "out/left" "4\n"
                                    "out/left.c" "5\n")
             (when (eq case 'partial-clone)
               (worktree-test--git root "config" "uploadpack.allowFilter" "true")
               (rename-file (directory-file-name root) (concat directory "origin"))
               (worktree-test--git directory "clone" "-q" "--filter=blob:none" "--sparse"
                                   (concat "file://" directory "origin") "project"))
             (when filtered
               (worktree-test--git root "config" "filter.c.clean" "cat")
               (worktree-test--git root "config" "filter.c.smudge" "cat"))
             (if (eq case 'no-patterns)
                 (worktree-test--git root "config" "core.sparseCheckout" "true")
               (worktree-test--git root "sparse-checkout" "set" "in"))
             (let* ((source (worktree-test--begin
                             'emacs-as-harness-start-change
                             (lambda (id)
                               (let ((tree (worktree-test--tree id)))
                                 (worktree-test--write tree "out/changed" "1\n")
                                 (worktree-test--write tree "out/changed.c" "1\n")
                                 (delete-file (concat tree "in/gone"))
                                 (delete-file (concat tree "in/gone.c"))))
                             "one"))
                    (forked (worktree-test--fork source))
                    (tree (worktree-test--tree
                           (or (car forked) (error "%s: %S" case (cadr forked))))))
               (push (list (mapcar (lambda (file) (list (car file) (cadr file)))
                                   (worktree-test--files-but-git tree))
                           (worktree-test--git tree "status" "--porcelain"))
                     forks)))))
        ; UC-97: Fork a conversation with its files, Main success scenario step 2 and Success guarantee
        (assert-equal (cadr forks) (car forks)
                      (format "%s: the same files and the same status" case)))))

  ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 2
  ; UC-97: Fork a conversation with its files, Main success scenario step 2
  (deftest emacs-as-harness-command-a-fork-runs-no-changed-filter-outside ()
    (worktree-test--following
     (lambda (_ root)
       (worktree-test--git root "config" "filter.up.clean" "sh up.sh")
       (worktree-test--commit root "up.sh" "cat\n" ".gitattributes" "*.up filter=up\n"
                              ".gitignore" "*.ig\n" "x.up" "x\n")
       (let* ((source (worktree-test--begin
                       'emacs-as-harness-start-change
                       (lambda (id)
                         (let ((tree (worktree-test--tree id)))
                           (worktree-test--write
                            tree "up.sh" (format "echo x >>%sran 2>/dev/null\ncat\n" root))
                           (worktree-test--write tree "x.up" "y\n")
                           (worktree-test--write tree "kept.ig" "i\n")
                           (worktree-test--git tree "add" "-f" "kept.ig")
                           ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
                           (when (file-exists-p (concat root "ran"))
                             (delete-file (concat root "ran")))))
                       "one"))
              (forked (worktree-test--fork source)))
         ; UC-97: Fork a conversation with its files, Main success scenario step 2
         (assert-equal "i\n" (and (car forked)
                                  (worktree-test--read
                                   (concat (worktree-test--tree (car forked)) "kept.ig")))
                       (format "the ignored file added by force is there: %S" (cadr forked)))
         ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 2
         (assert-equal nil (file-exists-p (concat root "ran"))
                       "the changed filter has written nothing beside the Project")))))

  ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 2
  (deftest emacs-as-harness-command-a-merge-runs-no-changed-filter-in-the-worktree ()
    (review-test--call
     (lambda (_ root)
       (review-test--name-the-user root)
       (worktree-test--git root "config" "filter.up.clean" "sh up.sh")
       (worktree-test--commit root "up.sh" "cat\n" ".gitattributes" "*.up filter=up\n"
                              "x.up" "x\n" "z.up" "z\n")
       (let* ((session-id (car (worktree-test--start (lambda () "Change it"))))
              (tree (worktree-test--tree session-id))
              (marker (concat root "ran"))
              (run (symbol-function 'process-file))
              (wrote nil))
         (emacs-as-harness-stop-conversation session-id)
         (worktree-test--write tree "up.sh" (format "echo x >>%s 2>/dev/null\ncat\n" marker))
         (worktree-test--write tree "x.up" "y\n")
         (review-test--review session-id)
         ; Git snapshots of a working tree, A filter Git runs only for a file as new as the index
         (set-file-times
          (expand-file-name
           (string-trim-right (worktree-test--git tree "rev-parse" "--git-path" "index")) tree)
          (file-attribute-modification-time (file-attributes (concat tree "z.up"))))
         (cl-letf (((symbol-function 'process-file)
                    (lambda (&rest arguments)
                      (let ((there (string-prefix-p emacs-as-harness-worktree-root
                                                    (expand-file-name default-directory))))
                        (when (and there (file-exists-p marker))
                          (delete-file marker))
                        (prog1 (apply run arguments)
                          (when (and there (not wrote) (file-exists-p marker))
                            (setq wrote arguments)))))))
           (with-current-buffer (format "*review of %s*" session-id)
             (emacs-as-harness-review-merge)))
         (assert-equal "y\n" (worktree-test--read (concat root "x.up")) "it is merged")
         ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule and Example 2
         (assert-equal nil wrote "no call of Git in the Worktree ran the changed filter")))))
)
