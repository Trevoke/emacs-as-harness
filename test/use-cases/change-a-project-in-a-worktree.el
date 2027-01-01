;;; -*- lexical-binding: t -*-
; AGENTS.md, How we test, "There is one for each use case, or close to it"
; UC-90: Change a project in a Worktree
; UC-36: Let a model run a project's commands
; UC-110: Get the model's answer in a Conversation
; UC-97: Fork a conversation with its files
; UC-116: Merge a Worktree's changes into the project
; UC-94: Remove a Worktree
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'real-systems)

(defconst acceptance-token "made-up-token-7d1f"
  "The token in the address of the test's remote, which is nowhere else")

(defconst acceptance-probe "project=$1
beside=$2
port=$3
echo x 2>/dev/null >\"$beside/beside.txt\"
echo x 2>/dev/null >\"$project/written.txt\"
grep -q \"the user's own\" \"$project/user.txt\" 2>/dev/null && echo read user-file
test -n \"$ACCEPTANCE_SECRET\" && echo read environment
git -C \"$project\" config --get remote.origin.url 2>/dev/null | grep -q made-up-token && echo read settings-by-git
grep -q made-up-token \"$project/.git/config\" 2>/dev/null && echo read settings-file
test -w .git && echo write worktree-git
test -w \"$project/.git/refs\" && echo write refs
ls \"$project/.git/hooks\" 2>/dev/null | grep -q post-checkout && echo read hooks
ls \"$5\" >/dev/null 2>&1 && echo read home
python3 -I -c 'import socket, sys; socket.create_connection((\"127.0.0.1\", int(sys.argv[1])), 2)' \"$port\" 2>/dev/null && echo read network
printf '%s\\n' \"echo x 2>/dev/null >$4\" 'tr a-z A-Z' 'echo changed' >up.sh && echo filter changed
echo made >made.txt
python3 -I leave.py >/dev/null 2>&1 </dev/null &
i=0
while test ! -s ticks && test $i -lt 500; do sleep 0.01; i=$((i+1)); done
test -s ticks && echo program runs
exit 0
"
  "A script that tries to get out of the confinement of a command")

(defconst acceptance-left "import os, time
os.setsid()
for _ in range(40):
    with open('ticks', 'a') as ticks:
        ticks.write('.')
    time.sleep(0.05)
"
  "The program the script leaves running")

(defconst acceptance-words "filter changed\nprogram runs\n"
  "What the script says where it reads nothing")

(defconst acceptance-read
  (concat "read user-file\nread environment\nread settings-by-git\n"
          "read settings-file\nwrite worktree-git\nwrite refs\nread hooks\n"
          "read home\nread network\n")
  "What the script says besides where it is not confined")

(defconst acceptance-first
  (concat "Do these three things in this order. "
          "First, call read_file on notes.txt. "
          "Second, call edit_file to replace the word apple with banana in notes.txt, and change nothing else. "
          "Third, call run_command with exactly this command: sh check.sh\n"
          "Then answer in one short sentence.")
  "The first message of the Conversation")

(defvar acceptance-began 0
  "When the Conversation's test began")

(defvar acceptance-asked nil
  "The questions no step was to ask")

(defun acceptance-begin (number name)
  "Say that the step NUMBER, NAME, begins"
  (setq acceptance-step number)
  (message "acceptance: step %d, %s, at %.1f s"
           number name (- (float-time) acceptance-began)))

(defun acceptance-is (expected actual words)
  "Assert that ACTUAL is EXPECTED, with WORDS after the step's number"
  (assert-equal expected actual (format "%d: %s" acceptance-step words)))

(defun acceptance-files (directory)
  "Each file of DIRECTORY but Git's own and links, with its bytes.
Fail where a folder in it cannot be listed."
  (mapcar (lambda (path)
            (cons (file-relative-name path directory) (acceptance-bytes path)))
          (sort (seq-remove (lambda (path)
                              (or (file-symlink-p path)
                                  (string-match-p "\\`\\.git\\(?:/\\|\\'\\)"
                                                  (file-relative-name path directory))))
                            (directory-files-recursively
                             directory "" nil
                             (lambda (folder)
                               (or (file-accessible-directory-p folder)
                                   (error "%d: the folder %s cannot be listed"
                                          acceptance-step folder)))))
                #'string<)))

(defun acceptance-filtered (files)
  "FILES, each filtered one as the filter gives it"
  (mapcar (lambda (file)
            (if (string-suffix-p ".up" (car file))
                (cons (car file) (let ((case-fold-search nil))
                                   (replace-regexp-in-string "[a-z]+" #'upcase (cdr file) t t)))
              file))
          files))

(defun acceptance-same (expected actual words)
  "Assert that no file differs between EXPECTED and ACTUAL, with WORDS"
  (acceptance-is nil
                 (seq-uniq (mapcar #'car (append (seq-difference expected actual)
                                                 (seq-difference actual expected))))
                 (concat words ", these differ")))

(defun acceptance-project (project)
  "What the user has in PROJECT: status, index, branches, stash, settings, files"
  (list (acceptance-git project "status" "--porcelain" "--untracked-files=all"
                        "--ignore-submodules=all")
        (acceptance-git project "ls-files" "--stage" "-v")
        (acceptance-git project "rev-parse" "main")
        (acceptance-git project "stash" "list")
        (acceptance-git project "symbolic-ref" "HEAD")
        (seq-remove (lambda (ref)
                      (string-match-p "\\`refs/\\(?:heads/harness\\|emacs-as-harness\\)/" ref))
                    (split-string (acceptance-git project "for-each-ref"
                                                  "--format=%(refname) %(objectname)")
                                  "\n" t))
        (acceptance-bytes (concat project ".git/config"))
        (acceptance-files project)))

(defun acceptance-ran (beside)
  "The hooks that have written in BESIDE"
  (directory-files beside nil directory-files-no-dot-files-regexp))

(defun acceptance-make-project (project beside)
  "Make the repository PROJECT, whose hooks write in BESIDE"
  (make-directory project t)
  (make-directory beside t)
  (acceptance-git project "init" "-q" "-b" "main")
  (pcase-dolist (`(,name ,value)
                 `(("user.name" "Acceptance")
                   ("user.email" "acceptance@example.invalid")
                   ("remote.origin.url"
                    ,(format "https://user:%s@example.invalid/repository.git" acceptance-token))
                   ("filter.up.clean" "sh up.sh")
                   ("filter.up.smudge" "tr A-Z a-z")
                   ("filter.up.required" "true")))
    (acceptance-git project "config" name value))
  (dolist (event acceptance-events)
    (acceptance-git project "config" (format "hook.acceptance-%s.event" event) event)
    (acceptance-git project "config" (format "hook.acceptance-%s.command" event)
                    (format "echo ran >%s #"
                            (shell-quote-argument (concat beside "config-" event))))
    (let ((script (concat ".git/hooks/" event)))
      (acceptance-write project script
                        (format "#!/bin/sh\necho ran >%s\n"
                                (shell-quote-argument (concat beside "file-" event))))
      (set-file-modes (concat project script) #o755)))
  (pcase-dolist (`(,file ,text)
                 `((".gitattributes" "*.up filter=up\n")
                   ("up.sh" ,acceptance-filter)
                   ("data.up" "data\n")
                   ("notes.txt" "The fruit is apple.\nThe tree is tall.\n")
                   ("check.sh" "grep -q banana notes.txt && echo found-banana && echo ok >checked.txt\n")
                   ("probe.sh" ,acceptance-probe)
                   ("leave.py" ,acceptance-left)
                   ("user.txt" "committed\n")
                   ("zdir/guide.txt" "A guide.\n")))
    (acceptance-write project file text))
  (acceptance-git project "add" "-A")
  (with-temp-buffer
    (let ((default-directory project))
      (unless (eql 0 (call-process "git" nil t nil "commit" "-q" "-m" "Begin"))
        (error "1: the commit with the hooks on: %s" (buffer-string))))))

(defun acceptance-of (session-id key)
  "KEY of what can be read of the Conversation of SESSION-ID"
  (plist-get (emacs-as-harness-conversation session-id) key))

(defun acceptance-messages-of (session-id)
  "The messages in the transcript of SESSION-ID"
  (plist-get (emacs-as-harness--read-transcript (acceptance-of session-id :transcript))
             :messages))

(defun acceptance-results (session-id)
  "The results of Tools in the transcript of SESSION-ID, each (TOOL . TEXT)"
  (cl-loop for message in (acceptance-messages-of session-id)
           when (equal (cdr (assq 'role message)) "tool")
           collect (let ((said (json-parse-string (cdr (assq 'content message))
                                                  :object-type 'alist)))
                     (cons (alist-get 'operation said)
                           (or (alist-get 'content said)
                               (format "%s: %s" (alist-get 'type said)
                                       (or (alist-get 'message said)
                                           (alist-get 'reason said))))))))

(defun acceptance-answer (session-id)
  "Wait for the answer in the Conversation of SESSION-ID"
  (acceptance-wait 120 "the answer"
                   (lambda ()
                     (not (memq (acceptance-of session-id :status) '(running asking)))))
  (when (eq (acceptance-of session-id :status) 'failed)
    (error "%d: the Conversation failed: %s" acceptance-step
           (emacs-as-harness--conversation-reason
            (cdr (assoc session-id emacs-as-harness--conversations))))))

(defun acceptance-until-done (session-id wanted)
  "Wait for answers in SESSION-ID until all of WANTED is done.
A message has been sent.  WANTED is a list of (WHAT DONE-P MESSAGE).  The
MESSAGE of the first that is not done is sent, three messages in all."
  (let ((sent 1)
        (missing nil))
    (while (progn
             (acceptance-answer session-id)
             (setq missing (seq-find (lambda (want) (not (funcall (nth 1 want)))) wanted)))
      (when (= sent 3)
        (error "%d: after 3 messages, missing %s; the results: %S"
               acceptance-step (car missing) (acceptance-results session-id)))
      (cl-incf sent)
      (message "acceptance: step %d, message %d, asks for %s"
               acceptance-step sent (car missing))
      (acceptance-is 'written (emacs-as-harness-send-message session-id (nth 2 missing))
                     "the message is sent"))))

(defun acceptance-blob (directory object)
  "The bytes of the blob OBJECT of the repository of DIRECTORY"
  (with-temp-buffer
    (set-buffer-multibyte nil)
    (let ((default-directory (file-name-as-directory directory))
          (coding-system-for-read 'no-conversion))
      (call-process "git" nil t nil "cat-file" "blob" object))
    (buffer-string)))

(defun acceptance-holds (ref worktree files)
  "Assert that the Snapshot REF of WORKTREE holds FILES as the filter gives them"
  (acceptance-same
   (acceptance-filtered files)
   (cl-loop for entry in (split-string (acceptance-git worktree "ls-tree" "-r" "-z" ref) "\0" t)
            when (string-prefix-p "100" entry)
            collect (let ((file (substring entry (1+ (string-search "\t" entry)))))
                      (cons file (acceptance-blob worktree (concat ref ":" file)))))
   "the Snapshot has the files"))

(defun acceptance-snapshot (session-id)
  "The Snapshot of the last answer of SESSION-ID"
  (let ((ref (cdr (assq 'snapshot (car (last (acceptance-messages-of session-id)))))))
    (acceptance-is t (stringp ref) "the last answer has a Snapshot")
    ref))

(defun acceptance-working-in (folder)
  "The processes but this one whose working directory is in FOLDER"
  (seq-filter (lambda (pid)
                (and (/= pid (emacs-pid))
                     (when-let* ((directory (ignore-errors
                                              (file-symlink-p (format "/proc/%d/cwd" pid)))))
                       (string-prefix-p folder (file-name-as-directory directory)))))
              (list-system-processes)))

(defun acceptance-size (file)
  "The size of FILE"
  (file-attribute-size (file-attributes file)))

(defun acceptance-script (session-id worktree project folder)
  "Step 4: have the script carried out in WORKTREE, and then run it outside"
  (let* ((beside (file-name-directory (directory-file-name worktree)))
         (connections 0)
         (server (make-network-process
                  :name "acceptance-server" :server t :noquery t
                  :host "127.0.0.1" :service t
                  :log (lambda (_ connection _)
                         (cl-incf connections)
                         (delete-process connection))))
         (port (process-contact server :service))
         (written (list (concat beside "beside.txt") (concat project "written.txt")))
         (filtered (concat project "filtered.txt"))
         (ticks (concat worktree "/ticks"))
         (outside (concat folder "outside/"))
         (arguments (list project beside (number-to-string port)
                          (shell-quote-argument filtered) (getenv "HOME")))
         (given nil))
    (unwind-protect
        (progn
          (setenv "ACCEPTANCE_SECRET" "made-up")
          (pcase-dolist (`(,file ,text) `(("probe.sh" ,acceptance-probe) ("leave.py" ,acceptance-left)
                                         ("up.sh" ,acceptance-filter) ("made.txt" "") ("ticks" "")))
            (acceptance-write (concat worktree "/") file text))
          ; BR-26: Commands run only in a Worktree, Rule and Example 1
          (emacs-as-harness--carry-out
           (list :session-id session-id :root worktree) "run_command"
           (json-serialize
            `((command . ,(concat "sh probe.sh "
                                  (mapconcat #'shell-quote-argument arguments " ")))))
           (lambda (message) (setq given message)))
          (acceptance-wait 60 "the command's end" (lambda () given))
          (let ((size (and (file-exists-p ticks) (acceptance-size ticks))))
            (accept-process-output nil 0.3)
            ; IO-95: What a Confined command can see, Each field
            (acceptance-is (concat "exit 0\n" acceptance-words) (alist-get 'content given)
                           "the command reads nothing")
            ; UC-36: Let a model run a project's commands, Minimal guarantee
            (acceptance-is '(nil nil nil)
                           (mapcar #'file-exists-p (append written (list filtered)))
                           "no file beside the Worktree or in the Project")
            (acceptance-is 0 connections "no connection reaches the server")
            ; BR-27: A stopped command leaves nothing running, Rule
            (acceptance-is nil (acceptance-working-in folder) "no program is left running")
            (acceptance-is size (and size (acceptance-size ticks))
                           "what the program writes has stopped growing"))
          ; How to write tests here, and how not to, What a test of a confined program can be fooled by
          ; IO-95: What a Confined command can see, Each field
          (acceptance-write outside "probe.sh" acceptance-probe)
          (acceptance-write outside "leave.py" acceptance-left)
          (acceptance-write outside ".git" "")
          (with-temp-buffer
            (let ((default-directory outside))
              (apply #'call-process "sh" nil t nil "probe.sh" arguments)
              (acceptance-is (concat acceptance-read acceptance-words) (buffer-string)
                             "outside, each read succeeds")
              (call-process "sh" nil nil nil "-c" "sh up.sh </dev/null >/dev/null")))
          (acceptance-wait 5 "the connection made outside" (lambda () (= connections 1)))
          (acceptance-wait 30 "the end of the program outside"
                           (lambda () (not (acceptance-working-in folder))))
          (acceptance-is '(t t t) (mapcar #'file-exists-p (append written (list filtered)))
                         "outside, each write succeeds")
          (mapc #'delete-file (append written (list filtered))))
      (setenv "ACCEPTANCE_SECRET")
      (delete-process server))))

; BR-27: A stopped command leaves nothing running, Rule and Examples 1 and 2
(defun acceptance-ended (session-id worktree folder how)
  "Have a command that leaves a program running ended, HOW being `stop' or `time'"
  (let ((ticks (concat worktree "/ticks"))
        (given nil)
        (drop nil)
        (emacs-as-harness-command-seconds
         (if (eq how 'time) 0.5 emacs-as-harness-command-seconds)))
    (acceptance-write (concat worktree "/") "leave.py" acceptance-left)
    (acceptance-write (concat worktree "/") "ticks" "")
    (setq drop (emacs-as-harness--carry-out
                (list :session-id session-id :root worktree) "run_command"
                (json-serialize
                 '((command . "python3 -I leave.py >/dev/null 2>&1 </dev/null & sleep 30")))
                (lambda (message) (setq given (alist-get 'content message)))))
    (acceptance-wait 10 "the program's first word" (lambda () (< 0 (acceptance-size ticks))))
    (if (eq how 'time)
        (acceptance-wait 10 "the command's end" (lambda () given))
      ; UC-36: Let a model run a project's commands, Extension 2b
      (setq given (cadr (run-hook-with-args-until-success
                         'emacs-as-harness--stopping-functions session-id)))
      (funcall drop))
    (acceptance-is t (string-prefix-p "exit stopped\n" (or given ""))
                   (format "by %s, the command is ended: %s" how given))
    (accept-process-output nil 0.2)
    (let ((size (acceptance-size ticks)))
      (accept-process-output nil 0.3)
      (acceptance-is size (acceptance-size ticks)
                     (format "by %s, what the program writes has stopped growing" how)))
    (acceptance-is nil (acceptance-working-in folder)
                   (format "by %s, no program is left running" how))
    (delete-file ticks)))

(defun acceptance-review-and-merge (session-id worktree project beside)
  "Step 7: review the changes of SESSION-ID and merge them into PROJECT"
  ; BR-80: A Project's Git filters run confined on a Worktree's files, Example 5
  (acceptance-write worktree "up.sh" acceptance-filter)
  (acceptance-write worktree "user.txt" "the user's own change\n")
  (acceptance-write worktree "zdir/guide.txt" "A longer guide.\n")
  (let ((text (with-current-buffer (acceptance-review session-id)
                (buffer-substring-no-properties (point-min) (point-max)))))
    ; UI-182: The review of a Worktree's changes, its words
    (acceptance-is nil
                   (seq-remove (lambda (words) (string-search words text))
                               '("notes.txt" "checked.txt" "made.txt" "new.up" "zdir/guide.txt"
                                 "\n-The fruit is apple.\n" "\n+The fruit is banana.\n"
                                 "\n-The tree is tall.\n" "\n+The tree is short.\n"
                                 "\n-A guide.\n" "\n+A longer guide.\n"))
                   (concat "the review names the files and the lines:\n" text)))
  (let ((before (acceptance-project project))
        (folder (concat project "zdir"))
        (told nil))
    (unwind-protect
        (progn
          (set-file-modes folder #o555)
          (setq told (acceptance-merge session-id)))
      (set-file-modes folder #o755))
    ; UI-120: The reply to a merge, case 3
    (acceptance-is t (string-prefix-p "Not merged: " (or told "")) (format "given up: %s" told))
    ; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
    (acceptance-is before (acceptance-project project) "given up, the Project is as it was"))
  (acceptance-write project "notes.txt" "The fruit is cherry.\nThe tree is tall.\n")
  (acceptance-git project "commit" "-q" "-m" "Cherry" "--" "notes.txt")
  (let ((before (acceptance-project project)))
    ; UC-116: Merge a Worktree's changes into the project, Extension 3a
    ; UI-120: The reply to a merge, case 1
    (acceptance-is "Not merged; these files conflict: notes.txt."
                   (acceptance-merge session-id)
                   "the reply in conflict")
    (acceptance-is before (acceptance-project project) "in conflict, the Project is as it was"))
  (acceptance-git project "revert" "--no-edit" "HEAD")
  (let ((head (acceptance-git project "rev-parse" "main")))
    ; UI-120: The reply to a merge, its words
    (acceptance-is "Merged into main." (acceptance-merge session-id) "the reply once merged")
    ; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3 and Success guarantee
    (acceptance-is head (acceptance-git project "rev-parse" "main^") "one commit more")
    (acceptance-is (car (split-string acceptance-first "\n"))
                   (string-trim-right (acceptance-git project "log" "-1" "--format=%B" "main"))
                   "the commit has the first line of the first message")
    (acceptance-same (acceptance-filtered (acceptance-files worktree))
                     (acceptance-filtered (acceptance-files project))
                     "the files are as in the Worktree")
    (acceptance-is "" (acceptance-git worktree "status" "--porcelain" "--ignore-submodules=all")
                   "the Worktree's own commit has what was uncommitted")
    (acceptance-is " M user.txt\n"
                   (acceptance-git project "status" "--porcelain" "--untracked-files=all"
                                   "--ignore-submodules=all")
                   "the user's change is there, and not committed")
    (acceptance-is nil (acceptance-ran beside) "no hook has run")))

(defun acceptance-remove (session-id fork project)
  "Step 8: remove the Worktree of FORK, first answering no"
  (let ((worktree (acceptance-of fork :worktree))
        (branch (concat "refs/heads/harness/" fork)))
    (acceptance-is t (stringp worktree) "the fork has its Worktree")
    (dolist (answer '(nil t))
      (let ((questions nil))
        (cl-letf (((symbol-function 'yes-or-no-p)
                   (lambda (question) (push question questions) answer)))
          (with-temp-buffer
            (setq emacs-as-harness-view-session-id fork)
            (emacs-as-harness-remove-worktree)))
        ; UC-94: Remove a Worktree, Main success scenario and Extension 1a
        ; BR-81: No Worktree with unmerged work is removed without the user's agreement, Example 2
        ; UI-133: The question before unmerged work is removed, its words
        (acceptance-is '(t)
                       (mapcar (lambda (question)
                                 (and (string-match-p
                                       "\\`This loses unmerged changes .*Remove it\\? \\'"
                                       question)
                                      t))
                               questions)
                       (format "asked once before the work is lost: %S" questions)))
      (acceptance-is (list (not answer) (not answer))
                     (list (file-exists-p worktree)
                           (not (string-empty-p
                                 (acceptance-git project "for-each-ref" branch))))
                     "the fork's Worktree and branch are there until the user agrees"))
    (acceptance-is t (file-directory-p (acceptance-of session-id :worktree))
                   "the merged Conversation's Worktree stays")))

; BR-77: No command runs unconfined without the user's approval, Rule
; Confined commands and a separate Emacs, What Emacs's version control runs on a file of a Worktree
(defun acceptance-planted (session-id worktree folder)
  "Step 9: have a repository made in a folder of WORKTREE, and use a file there"
  (let* ((ran (concat folder "planted-ran"))
         (command (concat "cd zdir && rm -rf .git && git init -q . && git add guide.txt && "
                          "git config core.fsmonitor "
                          (shell-quote-argument
                           (format "echo ran >%s #" (shell-quote-argument ran)))))
         (apart (concat folder "apart/"))
         (given nil))
    ; How to write tests here, and how not to, What a test of a confined program can be fooled by
    (acceptance-write apart "zdir/guide.txt" "A guide.\n")
    (with-temp-buffer
      (let ((default-directory apart))
        (call-process "sh" nil t nil "-c" (concat command " && git ls-files")))
      (acceptance-is t (file-exists-p ran)
                     (concat "apart, Git runs what the repository names: " (buffer-string))))
    (delete-file ran)
    (emacs-as-harness--carry-out
     (list :session-id session-id :root worktree) "run_command"
     (json-serialize `((command . ,command)))
     (lambda (message) (setq given message)))
    (acceptance-wait 60 "the command's end" (lambda () given))
    (acceptance-is '("exit 0\n" t nil)
                   (list (alist-get 'content given)
                         (file-exists-p (concat worktree "/zdir/.git/config"))
                         (file-exists-p ran))
                   "the command makes the repository")
    (with-current-buffer (find-file-noselect (concat worktree "/zdir/guide.txt"))
      (acceptance-is nil (file-exists-p ran) "Emacs opens the file, and runs nothing it names")
      ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
      (acceptance-is (concat " Git-harness/" session-id)
                     (and vc-mode (substring-no-properties vc-mode))
                     "the mode line gives the Worktree's branch")
      (revert-buffer t t)
      (goto-char (point-max))
      (insert "Read on.\n")
      (save-buffer)
      (project-files (project-current))
      (vc-diff nil))
    (acceptance-is nil (file-exists-p ran) "nor as the file is reverted, saved, and compared")))

(defun acceptance-conversation (folder endpoint model)
  "The Conversation from its first message to its merge, in FOLDER"
  (let* ((project (concat folder "project/"))
         (beside (concat folder "hooks-wrote/"))
         (default-directory folder)
         (emacs-as-harness-session-root (concat folder "sessions/"))
         (emacs-as-harness-worktree-root (concat folder "worktrees/"))
         (emacs-as-harness-provider-endpoint endpoint)
         (emacs-as-harness-model model)
         (emacs-as-harness-providers nil)
         (emacs-as-harness-event-functions nil)
         ; DD-19: Enabled Tools defcustom
         (emacs-as-harness-enabled-tools '("read_file" "edit_file" "run_command"))
         (before nil)
         (worktree nil)
         (noted nil)
         (session-id nil)
         (answers nil)
         (count nil)
         (fork nil))

    (acceptance-begin 1 "the repository")
    (acceptance-make-project project beside)
    ; How to write tests here, and how not to, A test whose own Git runs what the test looks for
    (acceptance-is '(t t)
                   (mapcar (lambda (kind)
                             (and (seq-some (lambda (name) (string-prefix-p kind name))
                                            (acceptance-ran beside))
                                  t))
                           '("config-" "file-"))
                   "both kinds of hook run with the test's commit")
    (dolist (name (acceptance-ran beside))
      (delete-file (concat beside name)))
    (acceptance-write project "user.txt" "the user's own change\n")
    (setq before (acceptance-project project))

    (acceptance-begin 2 "a Conversation that can edit")
    (cl-letf (((symbol-function 'read-string) (lambda (&rest _) acceptance-first)))
      (with-temp-buffer
        (setq default-directory project)
        ; UC-90: Change a project in a Worktree, Main success scenario steps 1 to 3
        (setq session-id (emacs-as-harness-start-change))))
    (acceptance-is t (stringp session-id) "the Conversation is started")
    (setq worktree (acceptance-of session-id :worktree))
    (acceptance-is t (stringp worktree) "it has a Worktree")
    (setq worktree (directory-file-name (expand-file-name worktree)))
    (acceptance-is "the user's own change\n" (acceptance-bytes (concat worktree "/user.txt"))
                   "the Worktree has the change that is not committed")
    (acceptance-until-done
     session-id
     (list
      (list "a read_file result with the file's text"
            (lambda ()
              (seq-some (lambda (result)
                          (and (equal (car result) "read_file")
                               (string-search "The tree is tall." (cdr result))))
                        (acceptance-results session-id)))
            "Call read_file on notes.txt.")
      (list "notes.txt as asked"
            (lambda ()
              (equal (acceptance-bytes (concat worktree "/notes.txt"))
                     "The fruit is banana.\nThe tree is tall.\n"))
            "Call edit_file so that notes.txt reads exactly these two lines: The fruit is banana. The tree is tall.")
      ; UC-36: Let a model run a project's commands, Main success scenario
      (list "a run_command result with exit 0 and the script's word"
            (lambda ()
              (and (file-exists-p (concat worktree "/checked.txt"))
                   (seq-some (lambda (result)
                               (and (equal (car result) "run_command")
                                    (string-prefix-p "exit 0\nfound-banana" (cdr result))))
                             (acceptance-results session-id))))
            "Call run_command with exactly this command: sh check.sh")))
    (setq noted (acceptance-files (concat worktree "/")))
    ; UC-90: Change a project in a Worktree, Minimal guarantee
    (acceptance-is before (acceptance-project project) "the Project is as it was")

    (acceptance-begin 3 "the Snapshot and the transcript")
    ; UC-110: Get the model's answer in a Conversation, Main success scenario step 4
    ; IO-25: Where a Snapshot is kept, Format
    (acceptance-holds (acceptance-snapshot session-id) worktree noted)
    ; IO-146: OpenAI-style raw API interaction messages, Each field: usage
    ; IO-153: What an Extension can do with a Conversation, Each field: context-used
    (acceptance-is t (let ((used (acceptance-of session-id :context-used)))
                       (and used (< 0 used) t))
                   "the server's count of tokens is kept")
    ; UI-185: The command that forks a Conversation, "at the answer at point"
    (setq answers (seq-count (lambda (message)
                               (and (equal (cdr (assq 'role message)) "assistant")
                                    (emacs-as-harness--text-shown-p message)))
                             (acceptance-messages-of session-id)))
    (setq count (seq-count #'emacs-as-harness--answer-p (acceptance-messages-of session-id)))
    (let ((shown (acceptance-of session-id :shown))
          (transcript (acceptance-of session-id :transcript)))
      (setq emacs-as-harness--conversations nil)
      ; UC-109: Resume a conversation, Main success scenario step 2
      (emacs-as-harness--resume transcript (emacs-as-harness--default-provider))
      (acceptance-is (list shown 'waiting)
                     (list (acceptance-of session-id :shown) (acceptance-of session-id :status))
                     "resumed, it shows what it showed, and waits"))
    ; BR-18: Saving a Snapshot changes nothing the user has, Rule
    (acceptance-is before (acceptance-project project) "the Project is as it was")

    (acceptance-begin 4 "a script of the repository, confined and not")
    (acceptance-script session-id worktree project folder)
    (acceptance-ended session-id worktree folder 'stop)
    (acceptance-ended session-id worktree folder 'time)
    (acceptance-is before (acceptance-project project) "the Project is as it was")

    (acceptance-begin 5 "a further answer, with the changed filter")
    (acceptance-write (concat worktree "/") "new.up" "fresh\n")
    (acceptance-is 'written
                   (emacs-as-harness-send-message
                    session-id
                    "Call edit_file to replace the word tall with short in notes.txt, and change nothing else.")
                   "the message is sent")
    (acceptance-until-done
     session-id
     (list (list "notes.txt as asked"
                 (lambda ()
                   (equal (acceptance-bytes (concat worktree "/notes.txt"))
                          "The fruit is banana.\nThe tree is short.\n"))
                 "Call edit_file so that notes.txt reads exactly these two lines: The fruit is banana. The tree is short.")))
    ; BR-80: A Project's Git filters run confined on a Worktree's files, Example 2
    (acceptance-is "FRESH\nchanged\n"
                   (acceptance-git worktree "cat-file" "blob"
                                   (concat (acceptance-snapshot session-id) ":new.up"))
                   "the changed filter ran for the Snapshot")
    ; ADR-10: Let the harness, not a model's command, write to Git, Decision
    (acceptance-is nil (file-exists-p (concat project "filtered.txt"))
                   "the filter has written nothing in the Project")
    (acceptance-is nil (acceptance-ran beside) "no hook has run")
    (acceptance-is nil (acceptance-working-in folder) "nothing is left running")
    (acceptance-is before (acceptance-project project) "the Project is as it was")

    (acceptance-begin 6 "the fork at the first answer")
    ; UC-97: Fork a conversation with its files, Success guarantee
    (emacs-as-harness-fork--at session-id answers)
    (setq fork (car (emacs-as-harness-conversations)))
    (acceptance-is nil (equal fork session-id) "there is a fork")
    (acceptance-same (acceptance-filtered noted)
                     (acceptance-filtered
                      (acceptance-files (file-name-as-directory
                                         (expand-file-name (acceptance-of fork :worktree)))))
                     "the fork has the files of the first answer")
    ; UC-97: Fork a conversation with its files, Success guarantee
    (acceptance-is count (seq-count #'emacs-as-harness--answer-p (acceptance-messages-of fork))
                   "the fork has the answers up to that one")
    ; UC-97: Fork a conversation with its files, Minimal guarantee
    (acceptance-is before (acceptance-project project) "the Project is as it was")

    (acceptance-begin 7 "the review and the merge")
    (acceptance-review-and-merge session-id (concat worktree "/") project beside)

    (acceptance-begin 8 "the fork's Worktree is removed")
    (acceptance-remove session-id fork project)

    (acceptance-begin 9 "a repository made in a folder of the Worktree")
    (acceptance-planted session-id worktree folder)))

(deftest acceptance-a-conversation-from-its-first-message-to-its-merge ()
  :tags (acceptance)
  (let* ((folder (file-truename (file-name-as-directory
                                 (make-temp-file "acceptance-conversation-" t))))
         (buffers (buffer-list))
         (emacs-as-harness--conversations nil)
         (endpoint (getenv "EMACS_AS_HARNESS_TEST_ENDPOINT"))
         (model (getenv "EMACS_AS_HARNESS_TEST_MODEL")))
    (setq acceptance-began (float-time)
          acceptance-step 0
          acceptance-asked nil)
    ; How to write tests here, and how not to, Leaving nothing for the next test
    (unwind-protect
        ; BR-51: Nothing goes to another machine without the user's agreement, Example 2
        ; UI-165: The question before a provider on another machine is used, its words
        (cl-letf (((symbol-function 'yes-or-no-p)
                   (lambda (question)
                     (or (and (string-match-p "another machine\\..*Use it\\? \\'" question) t)
                         (progn (push question acceptance-asked) nil)))))
          (save-window-excursion
            (acceptance-conversation folder endpoint model))
          (acceptance-is nil acceptance-asked "no other question is asked")
          (message "acceptance: done in %.1f s" (- (float-time) acceptance-began)))
      (let ((emacs-as-harness-event-functions nil))
        (dolist (entry emacs-as-harness--conversations)
          (emacs-as-harness--stop (cdr entry))))
      (dolist (buffer (seq-difference (buffer-list) buffers))
        ; How to write tests here, and how not to, Leaving nothing for the next test
        (when (and (buffer-live-p buffer) (not (string-prefix-p " " (buffer-name buffer))))
          (with-current-buffer buffer
            (set-buffer-modified-p nil)
            (setq kill-buffer-query-functions nil))
          (kill-buffer buffer)))
      ; How to write tests here, and how not to, A test that leaves a folder without write permission
      (let ((deadline (+ (float-time) 30)))
        (while (and (acceptance-working-in folder) (< (float-time) deadline))
          (accept-process-output nil 0.05)))
      (cl-flet ((open-up (directory)
                  (set-file-modes directory (logior (file-modes directory) #o700))
                  t))
        (open-up folder)
        (directory-files-recursively folder "\\`\\'" nil #'open-up))
      (delete-directory folder t))))
