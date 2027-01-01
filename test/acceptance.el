;;; -*- lexical-binding: t -*-
; AGENTS.md, How we test, "A few acceptance tests prove that the whole works on real systems."
; AGENTS.md, How we test, "A new one needs the record keeper's agreement."
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'project)
(require 'test-home)
(require 'doubles)
(require 'emacs-as-harness)
(require 'emacs-as-harness-review)
(require 'emacs-as-harness-fork)

(defvar acceptance-step 0
  "The number of the step under way")

; Confined commands and a separate Emacs, A named pipe holds a listing of Git's
(defun acceptance-bytes (file)
  "The bytes of FILE, a regular file and no link."
  (when (or (file-symlink-p file) (not (file-regular-p file)))
    (error "%d: %s is a link, or no regular file" acceptance-step file))
  (with-temp-buffer
    (set-buffer-multibyte nil)
    (insert-file-contents-literally file)
    (buffer-string)))

(defun acceptance-call-with-sessions (function)
  "Call FUNCTION with the root of a new Project, which is `default-directory',
with a new Session storage root apart from it, and no Conversation opened."
  (doubles-with-clock
    ; BR-93: The model is told the names of the open Buffers with each message, Rule
    (cl-letf (((symbol-function 'emacs-as-harness--buffers-line) #'ignore))
      (let* ((home (file-name-as-directory (make-temp-file "acceptance-sessions-" t)))
             (root (concat home "project/"))
             (default-directory root)
             (emacs-as-harness-session-root (concat home "sessions/"))
             (emacs-as-harness--conversations nil)
             (emacs-as-harness-event-functions nil)
             (emacs-as-harness-providers nil)
             (emacs-as-harness-model "test-model"))
        (unwind-protect
            (progn
              (make-directory (concat root ".git") t)
              (funcall function root))
          (delete-directory home t))))))

(defun acceptance-messages (function)
  "What the user is told in the echo area while FUNCTION runs, in order."
  ; BR-93: The model is told the names of the open Buffers with each message, Rule
  (cl-letf (((symbol-function 'emacs-as-harness--buffers-line) #'ignore))
    (let ((messages nil))
      (cl-letf (((symbol-function 'message)
                 (lambda (&rest arguments)
                   (push (apply #'format-message arguments) messages))))
        (funcall function))
      (reverse messages))))

(defun acceptance-after-the-first (conversation)
  "The messages of CONVERSATION after its first, each a list of what it holds"
  (mapcar (lambda (message)
            (mapcar (lambda (field) (cdr (assq field message)))
                    '(role content thinking cut_off tool_calls snapshot)))
          (cdr (emacs-as-harness--conversation-messages conversation))))

(defconst acceptance-quit-script
  '(progn
     (require 'doubles)
     (require 'emacs-as-harness)
     (doubles-with-provider (list (list (nth 4 argv) 'hold))
       (setq emacs-as-harness-session-root (nth 0 argv)
             emacs-as-harness-enabled-tools nil)
       (let ((root (nth 1 argv))
             (marks (nth 2 argv))
             (conversations nil))
         (setq default-directory root)
         (dolist (name '("first" "second" "third"))
           (cl-letf (((symbol-function 'read-string) (lambda (&rest _) name)))
             (emacs-as-harness--start-conversation root))
           (push (cdar emacs-as-harness--conversations) conversations))
         (doubles-run-until
          (lambda ()
            (seq-every-p (lambda (conversation)
                           (let ((coming (emacs-as-harness--conversation-coming
                                          conversation)))
                             (and coming (funcall coming 'came))))
                         conversations))
          "the three messages" 10)
         (set-file-modes (emacs-as-harness--conversation-transcript
                          (car (last conversations)))
                         #o444)
         (add-hook 'emacs-as-harness-event-functions
                   (lambda (event)
                     (unless (eq (plist-get event :type) 'writing)
                       (write-region (format "%s\n" (plist-get event :type)) nil
                                     (concat marks "told") t 'silent)
                       (read-string "Go on? "))))
         (write-region "" nil (concat marks "ready") nil 'silent)
         (if (equal (nth 3 argv) "kill")
             (kill-emacs 0)
           (dotimes (_ 500)
             (accept-process-output nil 0.02))))))
  "What an Emacs runs that is ended as the model of three Conversations writes")

; IO-153: What an Extension can do with a Conversation, Each field: at
(deftest list-unloaded-follows-nothing ()
  :tags (acceptance)
  (assert-equal
   "nil"
   (with-temp-buffer
     (apply #'call-process
            (expand-file-name invocation-name invocation-directory)
            nil '(t nil) nil "-Q" "--batch"
            (append
             (mapcan (lambda (directory) (list "-L" directory))
                     (copy-sequence load-path))
             (list "--eval"
                   (prin1-to-string
                    '(progn
                       (require 'emacs-as-harness-list)
                       (unload-feature 'emacs-as-harness-list t)
                       (prin1
                        (seq-filter
                         (lambda (hook)
                           (seq-some
                            (lambda (function)
                              (and (symbolp function)
                                   (string-prefix-p "emacs-as-harness-list"
                                                    (symbol-name function))))
                            (default-value hook)))
                         '(window-size-change-functions window-buffer-change-functions after-delete-frame-functions emacs-as-harness-event-functions))))))))
     (buffer-string))))

; IO-153: What an Extension can do with a Conversation, Each field: at
; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
(deftest list-unloaded-leaves-no-list-behind ()
  :tags (acceptance)
  (assert-equal
   "nil"
   (with-temp-buffer
     (apply #'call-process
            (expand-file-name invocation-name invocation-directory)
            nil '(t nil) nil "-Q" "--batch"
            (append
             (mapcan (lambda (directory) (list "-L" directory))
                     (copy-sequence load-path))
             (list "--eval"
                   (prin1-to-string
                    '(progn
                       (require 'emacs-as-harness-list)
                       (emacs-as-harness-list-conversations)
                       (let ((list (current-buffer)))
                         (unload-feature 'emacs-as-harness-list t)
                         (prin1 (buffer-live-p list))))))))
     (buffer-string))))

; IO-153: What an Extension can do with a Conversation, Each field: view
; IO-133: The events an Extension can follow
(deftest views-unloaded-follows-nothing ()
  :tags (acceptance)
  (assert-equal
   "nil"
   (with-temp-buffer
     (apply #'call-process
            (expand-file-name invocation-name invocation-directory)
            nil '(t nil) nil "-Q" "--batch"
            (append
             (mapcan (lambda (directory) (list "-L" directory))
                     (copy-sequence load-path))
             (list "--eval"
                   (prin1-to-string
                    '(progn
                       (require 'emacs-as-harness-views)
                       (unload-feature 'emacs-as-harness-views t)
                       (prin1
                        (seq-filter
                         (lambda (hook)
                           (seq-some
                            (lambda (function)
                              (and (symbolp function)
                                   (string-prefix-p "emacs-as-harness-views"
                                                    (symbol-name function))))
                            (default-value hook)))
                         '(emacs-as-harness-event-functions post-command-hook pre-redisplay-functions kill-emacs-query-functions))))))))
     (buffer-string))))

; HTTP clients for Emacs, What asks the user about a connection
(deftest emacs-as-harness-unload-takes-advice-away ()
  :tags (acceptance)
  (assert-equal
   "nil"
   (with-temp-buffer
     (call-process (expand-file-name invocation-name invocation-directory)
                   nil '(t nil) nil "-Q" "--batch"
                   "-L" (file-name-directory (locate-library "emacs-as-harness"))
                   "--eval"
                   (prin1-to-string
                    '(progn
                       (require 'emacs-as-harness)
                       (unload-feature 'emacs-as-harness t)
                       (prin1 (delq nil
                                    (mapcar
                                     (lambda (pair) (advice-member-p (cdr pair) (car pair)))
                                     '((nsm-verify-connection . emacs-as-harness--verify-connection)
                                       (vc-git-state . emacs-as-harness--vc-git-state)
                                       (vc-git--call . emacs-as-harness--vc-git-call)
                                       (vc-do-command . emacs-as-harness--vc-do-command)
                                       (vc-call-backend . emacs-as-harness--vc-call-backend)
                                       (vc-git-resolve-when-done
                                        . emacs-as-harness--vc-git-resolve-when-done)
                                       (compilation-start
                                        . emacs-as-harness--compilation-start))))))))
     (buffer-string))))

; IO-154: Where the user's Extensions are kept, Format
; IO-81: Where agreements to providers are kept, Format
; IO-98: Which Extensions are loaded when Emacs starts, Format
; DD-22: Session storage root defcustom, SessionStorageRoot doc comment
; Loading, reloading, and reviewing a file of Emacs Lisp, Which directory Emacs uses, and what making .emacs.d does to it
(deftest emacs-as-harness-keeps-in-the-directory-emacs-uses ()
  :tags (acceptance)
  (let* ((home (file-name-as-directory (make-temp-file "home-" t)))
         (directory (concat home ".config/emacs/"))
         (out (concat home "out"))
         (kept (concat directory "emacs-as-harness/"))
         ; Writing tests, A process started under another HOME
         (default-directory home)
         (process-environment (append (list "XDG_CONFIG_HOME" "TERM=xterm"
                                            (concat "HOME=" home))
                                      process-environment)))
    (cl-flet ((start (&rest forms)
                ; Loading, reloading, and reviewing a file of Emacs Lisp, Which directory Emacs uses, and what making .emacs.d does to it
                (let ((process (make-process
                                :name "emacs" :connection-type 'pty :noquery t
                                :command (list (expand-file-name invocation-name invocation-directory)
                                               "-nw" "--eval"
                                               (prin1-to-string
                                                `(progn ,@forms
                                                        (write-region
                                                         (format "%S" (bound-and-true-p eah-test-init-read))
                                                         nil ,out nil 0)
                                                        (kill-emacs)))))))
                  (set-process-window-size process 24 80)
                  (with-timeout (30 (delete-process process))
                    (while (process-live-p process)
                      (accept-process-output process 0.1)))
                  (and (file-exists-p out)
                       (prog1 (acceptance-bytes out)
                         (delete-file out))))))
      (unwind-protect
          (progn
            (make-directory directory t)
            (write-region
             (format "%S\n%S\n%S\n"
                     `(add-to-list 'load-path ,emacs-as-harness--directory)
                     '(require 'emacs-as-harness)
                     '(setq eah-test-init-read t))
             nil (concat directory "init.el") nil 'silent)
            (let ((first (start
                          '(emacs-as-harness--keep-agreement "https://api.example.com/v1")
                          '(emacs-as-harness--load-extension
                            '(:tried (:changed nil :defined nil))
                            '(:name "eah-test-kept" :text ";; -*- lexical-binding: t -*-\n(provide 'eah-test-kept)\n")
                            #'ignore)
                          '(emacs-as-harness--write-canonical-transcript "ses_kept" "/tmp/"))))
              ; IO-154: Where the user's Extensions are kept, Format
              ; IO-81: Where agreements to providers are kept, Format
              ; IO-98: Which Extensions are loaded when Emacs starts, Format
              ; DD-22: Session storage root defcustom, SessionStorageRoot doc comment
              (assert-equal
               '("t" (t t t t) nil "t")
               (list first
                     (mapcar (lambda (file) (file-exists-p (concat kept file)))
                             '("agreed-providers"
                               "extensions/eah-test-kept/eah-test-kept.el"
                               "loaded-extensions"
                               "sessions/ses_kept.org"))
                     (file-exists-p (concat home ".emacs.d"))
                     (start))
               "all is kept in .config/emacs, no .emacs.d is made, and the init file is read again")))
        (delete-directory home t)))))

; BR-42: What the user settled in Emacs about secure connections holds for the harness, Example 3
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision and Consequences
(deftest raw-api-request-ends-where-harness-is-unloaded ()
  :tags (acceptance)
  (assert-equal
   "(3 (\"other\") (other))"
   (with-temp-buffer
     (call-process
      (expand-file-name invocation-name invocation-directory)
      nil t nil "-Q" "--batch"
      "-L" (file-name-directory (locate-library "emacs-as-harness"))
      "--eval"
      (prin1-to-string
       '(progn
          (require 'emacs-as-harness)
          (setq timer-list nil)
          (defalias 'other #'ignore)
          (run-at-time 60 nil 'other)
          (let* ((server (make-network-process :name "other" :server t :noquery t
                                               :host "127.0.0.1" :service t))
                 (port (process-contact server :service)))
            (dolist (endpoint (list (format "http://127.0.0.1:%d/v1" port)
                                    (format "https://127.0.0.1:%d/v1" port)
                                    "no address"))
              (emacs-as-harness--http-request endpoint "" "{}" 60 #'ignore))
            (let ((requests (length emacs-as-harness--requests)))
              (unload-feature 'emacs-as-harness t)
              ; HTTP clients for Emacs, Deleting a connection that is still opening can hang Emacs
              (dotimes (_ 20) (accept-process-output nil 0.02))
              (dolist (process (process-list))
                (when (string-prefix-p "other <" (process-name process))
                  (delete-process process)))
              (let ((deadline (+ (float-time) 5)))
                (while (and (cl-some (lambda (process)
                                       (string-prefix-p "emacs-as-harness" (process-name process)))
                                     (process-list))
                            (< (float-time) deadline))
                  (accept-process-output nil 0.02)))
              (prin1 (list requests
                           (mapcar #'process-name (process-list))
                           (remq 'undo-auto--boundary-timer
                                 (mapcar #'timer--function timer-list)))))))))
     (buffer-string))))

; BR-44: A Tool's operation ends once, and in time, Rule
(deftest raw-api-request-drops-a-tools-operation-where-harness-is-unloaded ()
  :tags (acceptance)
  (assert-equal
   "((1 nil nil) (1 nil nil) (1 nil nil))"
   (with-temp-buffer
     (call-process
      (expand-file-name invocation-name invocation-directory)
      nil t nil "-Q" "--batch"
      "-L" (file-name-directory (locate-library "emacs-as-harness"))
      "--eval"
      (prin1-to-string
       '(prin1
         (mapcar
          (lambda (case)
            (require 'emacs-as-harness)
            (setq timer-list nil
                  emacs-as-harness-enabled-tools '("one"))
            (let ((given nil))
              (emacs-as-harness-define-tool "one"
                :description "d" :effect 'reads
                :function (if (eq case 'given)
                              (lambda (_ _ end) (funcall end '(result "text")))
                            #'ignore))
              (emacs-as-harness--carry-out
               '(:root "/made-up/project/") (if (eq case 'refused) "two" "one") "{}"
               (lambda (message) (push message given)))
              (let ((requests (min 1 (length emacs-as-harness--requests))))
                (unload-feature 'emacs-as-harness t)
                (let ((timers (remq 'undo-auto--boundary-timer
                                    (mapcar #'timer--function timer-list))))
                  (dotimes (_ 20) (accept-process-output nil 0.01))
                  (list requests given timers)))))
          '(nothing given refused)))))
     (buffer-string))))

; UC-110: Get the model's answer in a Conversation, Extensions 1e and 3b
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; DD-25: Conversation status, failed
(deftest raw-api-start-keeps-what-came-as-emacs-is-quit ()
  :tags (acceptance)
  (dolist (end '("kill" "term"))
    (acceptance-call-with-sessions
     (lambda (root)
       (let* ((marks (file-name-directory (directory-file-name root)))
              (response "HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\n\r\ndata: {\"choices\":[{\"delta\":{\"content\":\"part\"}}]}\n\n")
              (emacs nil))
         (unwind-protect
             (progn
               (with-temp-buffer
                 (setq emacs
                       (make-process
                        :name "acceptance-emacs" :buffer (current-buffer) :noquery t
                        :command
                        (append
                         (list (expand-file-name invocation-name invocation-directory)
                               "-Q" "--batch")
                         (mapcan (lambda (library)
                                   (list "-L" (file-name-directory
                                               (locate-library library))))
                                 '("emacs-as-harness.el" "doubles.el" "e-unit.el"))
                         (list "--eval"
                               (prin1-to-string
                                `(let ((argv (list ,emacs-as-harness-session-root
                                                   ,root ,marks ,end ,response)))
                                   ,acceptance-quit-script))))))
                 (let ((deadline (+ (float-time) 20)))
                   (while (and (not (file-exists-p (concat marks "ready")))
                               (process-live-p emacs)
                               (< (float-time) deadline))
                     (accept-process-output emacs 0.02))
                   (when (and (equal end "term") (process-live-p emacs))
                     (signal-process emacs 'TERM))
                   (while (and (process-live-p emacs) (< (float-time) deadline))
                     (accept-process-output emacs 0.02)))
                 (assert-equal (list t nil (if (equal end "kill") 0 15) nil)
                               (list (file-exists-p (concat marks "ready"))
                                     (process-live-p emacs)
                                     (process-exit-status emacs)
                                     (file-exists-p (concat marks "told")))
                               (format "%s: Emacs ended, nothing told: %s" end
                                       (buffer-string))))
               (let ((kept nil))
                 (dolist (path (directory-files emacs-as-harness-session-root t "\\.org\\'"))
                   (set-file-modes path #o644)
                   (let ((emacs-as-harness--conversations nil))
                     (acceptance-messages
                      (lambda ()
                        (emacs-as-harness--resume path (emacs-as-harness--default-provider))))
                     (let ((conversation (cdar emacs-as-harness--conversations)))
                       (push (list (cdr (assq 'content
                                              (car (emacs-as-harness--conversation-messages
                                                    conversation))))
                                   (emacs-as-harness--conversation-status conversation)
                                   (emacs-as-harness--conversation-reason conversation)
                                   (acceptance-after-the-first conversation))
                             kept))))
                 (let ((part '(("assistant" "part" nil t nil nil))))
                   (assert-equal
                    (list (list "first" 'failed nil nil)
                          (list "second" 'failed nil part)
                          (list "third" 'failed nil part))
                    (sort kept (lambda (one other) (string< (car one) (car other))))
                    (concat end ": what came is kept, but where it cannot be written")))))
           (when (process-live-p emacs) (delete-process emacs))))))))

; How to write tests here, and how not to, A test whose own Git runs what the test looks for
(defconst acceptance-events
  '("post-checkout" "reference-transaction" "post-index-change" "post-merge")
  "The events of the hooks of the test's repository")

(defconst acceptance-token "made-up-token-7d1f"
  "The token in the address of the test's remote, which is nowhere else")

(defconst acceptance-filter "tr a-z A-Z\n"
  "The clean filter of the test's repository, as committed")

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

(defun acceptance-wait (seconds what predicate)
  "Wait until PREDICATE holds, for SECONDS at most, then say WHAT did not come"
  (let ((deadline (+ (float-time) seconds)))
    (while (and (not (funcall predicate)) (< (float-time) deadline))
      (accept-process-output nil 0.02))
    (unless (funcall predicate)
      (error "%d: %s did not come in %d seconds" acceptance-step what seconds))))

; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
(defun acceptance-git (directory &rest arguments)
  "What the test's own Git, which runs no hook, gives for ARGUMENTS in DIRECTORY"
  (with-temp-buffer
    (let* ((default-directory (file-name-as-directory directory))
           (process-environment (cons "GIT_OPTIONAL_LOCKS=0" process-environment))
           (status (apply #'call-process "git" nil t nil
                          "-c" "core.hooksPath=/dev/null" "-c" "core.fsmonitor=false"
                          "-c" "diff.ignoreSubmodules=all"
                          "-c" (concat "filter.up.clean=" acceptance-filter)
                          "-c" "filter.up.smudge=tr A-Z a-z"
                          (append
                           (mapcan (lambda (event)
                                     (list "-c" (format "hook.%s.enabled=false" event)))
                                   acceptance-events)
                           arguments))))
      (unless (eql status 0)
        (error "%d: the test's git %s: %s" acceptance-step arguments (buffer-string)))
      (buffer-string))))

(defun acceptance-write (directory file text)
  "Give FILE of DIRECTORY the TEXT, through no link that a model left there"
  (let ((path (concat directory file)))
    (make-directory (file-name-directory path) t)
    (unless (equal (file-truename (file-name-directory path)) (file-name-directory path))
      (error "%d: a link is in the way of %s" acceptance-step path))
    (when (or (file-symlink-p path) (file-exists-p path))
      (delete-file path))
    (write-region text nil path nil 'silent)))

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

(defun acceptance-review (session-id)
  "Run the command that reviews the Worktree of SESSION-ID; return its Buffer"
  (with-temp-buffer
    (setq emacs-as-harness-view-session-id session-id)
    (emacs-as-harness-review))
  (get-buffer (format "*review of %s*" session-id)))

(defun acceptance-merge (session-id)
  "Review, then merge SESSION-ID; return what the user is told of the merge"
  (let ((buffer (acceptance-review session-id))
        (told nil)
        (say (symbol-function 'message)))
    (cl-letf (((symbol-function 'message)
               (lambda (format &rest arguments)
                 (when format
                   (push (apply #'format-message format arguments) told))
                 (apply say format arguments))))
      (with-current-buffer buffer
        (emacs-as-harness-review-merge)))
    (seq-find (lambda (words) (string-match-p "\\`\\(?:Not merged\\|Merged\\)" words))
              told)))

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

; AGENTS.md, How we test, "A few acceptance tests prove that the whole works on real systems."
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

(defun acceptance-project-files (project)
  "Each file of PROJECT but Git's own, with its text."
  (mapcar (lambda (file)
            (list (file-relative-name file project)
                  (with-temp-buffer
                    (insert-file-contents file)
                    (buffer-string))))
          (seq-remove (lambda (file)
                        (string-prefix-p ".git/" (file-relative-name file project)))
                      (directory-files-recursively project ""))))

(defun acceptance-worktree-calls (session-id project done &optional between)
  "Review the Worktree of SESSION-ID, call BETWEEN, and do DONE in the review,
`remove' or `merge'.  Give the reply, each call of Git with its answer, but for
the question for the names of filters, and after them the files of PROJECT that
were changed, with their texts."
  (let ((run (symbol-function 'emacs-as-harness--run-git))
        (command (symbol-function 'vc-git--run-command-string))
        (files nil)
        (calls nil)
        (told nil))
    ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
    (cl-letf (((symbol-function 'emacs-as-harness--run-git)
               (lambda (folder environment &rest arguments)
                 (let ((answer (apply run folder environment arguments)))
                   (unless (member "--get-regexp" arguments)
                     (push (list folder arguments
                                 (if (member "--list" arguments)
                                     (list (car answer)
                                           (replace-regexp-in-string
                                            "\\(\\`\\|\0\\)\\(?:user\\.[^\0]*\0\\)+" "\\1"
                                            (cadr answer))
                                           (caddr answer))
                                   answer))
                           calls))
                   answer)))
              ((symbol-function 'vc-git--run-command-string)
               (lambda (file &rest arguments)
                 (let ((answer (apply command file arguments)))
                   (push (list default-directory arguments answer) calls)
                   answer)))
              ((symbol-function 'yes-or-no-p) (lambda (_) t))
              ((symbol-function 'message)
               (lambda (format &rest arguments)
                 (when format (push (apply #'format-message format arguments) told))
                 nil)))
      (save-window-excursion
        (with-temp-buffer
          (setq emacs-as-harness-view-session-id session-id)
          (emacs-as-harness-review)
          (when between (funcall between))
          (setq files (acceptance-project-files project))
          (if (eq done 'remove)
              (emacs-as-harness-remove-worktree)
            (with-current-buffer (format "*review of %s*" session-id)
              (emacs-as-harness-review-merge))))))
    (append (cons (car told) (nreverse calls))
            (list (seq-difference (acceptance-project-files project) files)))))

(defun acceptance-named (home session-id calls)
  "CALLS, with HOME, SESSION-ID, and the temporary folder of the index given
names, each object id numbered in the order they come, and an abbreviated one as
the id it begins, or as \"<short>\" where its whole id never comes."
  (let* ((case-fold-search nil)
         (text (let ((print-escape-newlines t)
                     (print-escape-control-characters t))
                 (prin1-to-string calls)))
         (ids nil))
    (setq text (string-replace session-id "SESSION"
                               (string-replace home "HOME/" text)))
    (setq text (replace-regexp-in-string
                "\"[^\"]*/emacs-as-harness-message-[^/\"]*\"" "\"MESSAGE\"" text t t))
    (setq text (replace-regexp-in-string
                "--pathspec-from-file=[^\"]*/emacs-as-harness-index-[^/\"]*/"
                "--pathspec-from-file=INDEX/" text t t))
    (with-temp-buffer
      (insert text)
      (goto-char (point-min))
      (while (re-search-forward "[0-9a-f]\\{40\\}" nil t)
        (unless (member (match-string 0) ids)
          (setq ids (append ids (list (match-string 0))))))
      (cl-loop for id in ids
               for number from 1
               do (dolist (written (list (cons id (format "<%d>" number))
                                         (cons (substring id 0 7) (format "<%d short>" number))))
                    (goto-char (point-min))
                    (while (search-forward (car written) nil t)
                      (replace-match (cdr written) t t))))
      (goto-char (point-min))
      (while (re-search-forward "\"--short\" \"HEAD\") (0 \"\\([0-9a-f]+\\)" nil t)
        (replace-match "<short>" t t nil 1))
      (goto-char (point-min))
      (read (current-buffer)))))

(defun acceptance-call-with-worktree (files function &optional ignored)
  "Commit FILES, each a name and a text, in a new repository, write the files of
IGNORED there, start a Conversation that is answered, make its Worktree, and call
FUNCTION with the test's Git, the session_id, the Project, and the Worktree."
  (acceptance-call-with-sessions
   (lambda (root)
     (delete-directory (concat root ".git"))
     (let* ((home (file-name-directory (directory-file-name root)))
            (emacs-as-harness-worktree-root (concat home "worktrees/"))
            (process-environment (append (list "GIT_CONFIG_GLOBAL=/dev/null"
                                               "GIT_CONFIG_NOSYSTEM=1")
                                         process-environment))
            (git (lambda (directory &rest arguments)
                   (apply #'acceptance-git directory "-c" "user.name=t"
                          "-c" "user.email=t@t.invalid" arguments))))
       (funcall git root "init" "-q" "-b" "main")
       (cl-loop for (file text) on files by #'cddr
                do (acceptance-write root file text))
       (funcall git root "add" "-A")
       (funcall git root "commit" "-q" "-m" "c")
       (cl-loop for (file text) on ignored by #'cddr
                do (acceptance-write root file text))
       (doubles-with-provider
           (list (json-serialize
                  '((choices . [((message (role . "assistant") (content . "Done")))]))))
         (let ((session-id (cl-letf (((symbol-function 'read-string)
                                      (lambda (&rest _) "Change it")))
                             (emacs-as-harness--start-conversation root))))
           (unwind-protect
               (progn
                 (doubles-run-until
                  (lambda ()
                    (eq 'waiting (plist-get (emacs-as-harness-conversation session-id)
                                            :status)))
                  "the answer")
                 (funcall function git session-id root
                          (file-name-as-directory
                           (emacs-as-harness--make-worktree session-id root))))
             (mapc #'emacs-as-harness--stop
                   (mapcar #'cdr emacs-as-harness--conversations)))))))))

(defun acceptance-calls-on-git (change &optional done)
  "The calls of the review and what is DONE after it, `remove' unless given, in a
real repository, after CHANGE has been called with it.  What CHANGE returns, where
it is a function, is called between the two."
  (let ((found nil)
        ; UC-116: Merge a Worktree's changes into the project, Extension 3c
        (process-environment
         (append '("GIT_AUTHOR_NAME" "GIT_AUTHOR_EMAIL" "GIT_COMMITTER_NAME"
                   "GIT_COMMITTER_EMAIL" "EMAIL")
                 process-environment)))
    (acceptance-call-with-worktree
     '("a.txt" "one\n" ".gitignore" "*.local\n")
     (lambda (git session-id root tree)
       (let ((between (funcall change git tree root)))
         (setq found (acceptance-named
                      (file-name-directory (directory-file-name root)) session-id
                      (acceptance-worktree-calls session-id root (or done 'remove)
                                                 (and (functionp between) between)))))))
    found))

(defun acceptance-calls-on-the-double (rows &optional done files)
  "The calls of the same on the double, its first rows ROWS, and FILES written in
the Project, each a name and a text."
  (let ((found nil))
    (doubles-call-with-worktree
     rows
     (lambda (session-id project _)
       (cl-loop for (file text) on files by #'cddr
                do (acceptance-write project file text))
       (setq found (acceptance-named
                    (file-name-directory (directory-file-name project)) session-id
                    (acceptance-worktree-calls session-id project (or done 'remove))))))
    found))

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
(defun acceptance-to-merge (git tree project)
  "Have GIT know the user in PROJECT, and change a.txt and make new.txt in TREE."
  (funcall git project "config" "user.name" "t")
  (funcall git project "config" "user.email" "t@t.invalid")
  (acceptance-write tree "a.txt" "two\n")
  (acceptance-write tree "new.txt" "n\n"))

(defun acceptance-commit (git project file text)
  "Have GIT commit TEXT as FILE in PROJECT."
  (acceptance-write project file text)
  (funcall git project "add" file)
  (funcall git project "commit" "-q" "-m" "c"))

(defun acceptance-git-fails (project &rest arguments)
  "Run Git with ARGUMENTS in PROJECT, where it stops part way."
  (with-temp-buffer
    (let ((default-directory project))
      (apply #'call-process "git" nil t nil "-c" "user.name=t"
             "-c" "user.email=t@t.invalid" arguments))))

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
(defun acceptance-refused (state rows change &rest written)
  "The STATE of a Project into which a merge is tried: ROWS for the double, CHANGE
for real Git, and WRITTEN, the files the double's Project has."
  (apply #'list state (append rows doubles-git-mergeable)
         (lambda (git tree project)
           (acceptance-to-merge git tree project)
           (acceptance-commit git project "b.txt" "b\n")
           (funcall change git tree project))
         written))

; Test doubles in Emacs Lisp, What follows for our tests
(defun acceptance-assert-same-removal (state on-git on-the-double)
  "Assert that ON-GIT and ON-THE-DOUBLE, a reply and then each call, are equal.
Only the first of them that differs is shown, with STATE and its number."
  (let ((number (cl-loop for number below (max (length on-git) (length on-the-double))
                         unless (equal (nth number on-git) (nth number on-the-double))
                         return number)))
    (cl-flet ((shown (removal)
                (let ((print-escape-newlines t))
                  (string-replace "\0" "\\0" (prin1-to-string (and number (nth number removal)))))))
      (assert-equal (shown on-git) (shown on-the-double)
                    (format "%s, %s: the double answers as Git does"
                            state
                            (if (eql number 0) "the reply" (format "call %s" number)))))))

; AGENTS.md, How we test, "A few acceptance tests prove that the whole works on real systems."
; Test doubles in Emacs Lisp, What follows for our tests
(deftest doubles-git-answers-as-git-does ()
  :tags (acceptance)
  (pcase-dolist
      (`(,state ,rows ,change)
       (list (list "a file changed" doubles-git-changed
                   (lambda (_ tree _)
                     (acceptance-write tree "a.txt" "two\n")
                     (acceptance-write tree "new.txt" "n\n")))
             (list "a file left out" doubles-git-left-out
                   (lambda (_ tree _) (acceptance-write tree "paths.local" "p\n")))
             (list "a commit on no branch" doubles-git-commit
                   (lambda (git tree _)
                     (acceptance-write tree "w.txt" "w\n")
                     (funcall git tree "add" "w.txt")
                     (funcall git tree "commit" "-q" "-m" "Work")
                     (funcall git tree "reset" "-q" "--hard" "HEAD~1")))
             (list "a staged file" doubles-git-staged
                   (lambda (git tree _)
                     (acceptance-write tree "a.txt" "two\n")
                     (funcall git tree "add" "a.txt")
                     (acceptance-write tree "a.txt" "one\n")))
             (list "the harness's commit amended" doubles-git-amended
                   (lambda (git tree _)
                     (acceptance-write tree "a.txt" "two\n")
                     (funcall git tree "commit" "-q" "-a" "--amend" "--no-edit")))
             (list "no commit on the branch" doubles-git-no-commit
                   (lambda (git tree _)
                     (funcall git tree "update-ref" "-d" "HEAD")))
             (list "no branch checked out in the Project" doubles-git-detached
                   (lambda (git _ project)
                     (funcall git project "checkout" "-q" "--detach")))
             (list "an auto-save file" doubles-git-auto-save
                   (lambda (_ tree _) (acceptance-write tree "#a.txt#" "x\n")))))
    (acceptance-assert-same-removal state
                                    (acceptance-calls-on-git change)
                                    (acceptance-calls-on-the-double rows)))
  (pcase-dolist
      (`(,state ,rows ,change . ,written)
       (list
         (list "merged" doubles-git-mergeable
               (lambda (git tree project)
                 (acceptance-to-merge git tree project)
                 (lambda () (acceptance-commit git project "b.txt" "b\n")))
               "a.txt" "one\n" "b.txt" "b\n")
         ; UC-116: Merge a Worktree's changes into the project, Extension 3a
         (acceptance-refused "a conflict" (list (doubles-git-conflict-row "a.txt"))
               (lambda (git _ project) (acceptance-commit git project "a.txt" "mine\n")))
         ; UC-116: Merge a Worktree's changes into the project, Extension 3b
         (acceptance-refused "a.txt changed and new.txt untracked"
               (list (doubles-git-status-row " M a.txt" "?? new.txt"))
               (lambda (_ _ project)
                 (acceptance-write project "a.txt" "mine\n")
                 (acceptance-write project "new.txt" "mine\n")))
         (acceptance-refused "a.txt staged" (list (doubles-git-status-row "M  a.txt"))
               (lambda (git _ project)
                 (acceptance-write project "a.txt" "mine\n")
                 (funcall git project "add" "a.txt")))
         (acceptance-refused "a.txt deleted, b.txt changed and c.txt untracked"
               (list (doubles-git-status-row " D a.txt" " M b.txt" "?? c.txt"))
               (lambda (_ _ project)
                 (delete-file (concat project "a.txt"))
                 (acceptance-write project "b.txt" "mine\n")
                 (acceptance-write project "c.txt" "mine\n")))
         (acceptance-refused "a.txt assumed unchanged and new.txt ignored"
               (list (doubles-git-status-row " M .gitignore"))
               (lambda (git _ project)
                 (funcall git project "update-index" "--assume-unchanged" "a.txt")
                 (acceptance-write project "a.txt" "mine\n")
                 (acceptance-write project ".gitignore" "new.txt\n")
                 (acceptance-write project "new.txt" "mine\n"))
               "a.txt" "mine\n" "new.txt" "mine\n")
         (acceptance-refused "a folder in place of new.txt"
               (list (doubles-git-status-row "?? new.txt/mine"))
               (lambda (_ _ project) (acceptance-write project "new.txt/mine" "mine\n"))
               "a.txt" "one\n" "new.txt/mine" "mine\n")
         (acceptance-refused "no name for the user" doubles-git-no-name
               (lambda (git _ project)
                 (funcall git project "config" "--unset" "user.name")
                 (funcall git project "config" "--unset" "user.email")
                 (funcall git project "config" "user.useConfigOnly" "true")))
         (acceptance-refused "no commit in the Project" doubles-git-unborn
               (lambda (git _ project) (funcall git project "update-ref" "-d" "HEAD")))
         (acceptance-refused "no branch checked out in the Project" doubles-git-detached
               (lambda (git _ project) (funcall git project "checkout" "-q" "--detach")))
         (acceptance-refused "a revert begun" nil
               (lambda (git _ project)
                 (acceptance-commit git project "other.txt" "1\n")
                 (acceptance-commit git project "other.txt" "2\n")
                 (acceptance-git-fails project "revert" "--no-edit" "HEAD^"))
               ".git/REVERT_HEAD" "")
         (acceptance-refused "an am begun" nil
               (lambda (_ _ project)
                 (acceptance-write
                  (file-name-directory (directory-file-name project)) "patch"
                  (concat "From: a <a@a.invalid>\nSubject: s\n\n---\n"
                          "diff --git a/absent b/absent\n--- a/absent\n+++ b/absent\n"
                          "@@ -1 +1 @@\n-x\n+y\n"))
                 (acceptance-git-fails project "am" "../patch"))
               ".git/rebase-apply/applying" "")
         (acceptance-refused "a rebase begun" doubles-git-detached
               (lambda (git _ project)
                 (acceptance-commit git project "other.txt" "1\n")
                 (acceptance-git-fails project "rebase" "--exec" "false" "HEAD~1"))
               ".git/rebase-merge/done" "")
         ; UC-116: Merge a Worktree's changes into the project, Extension 3c
         (acceptance-refused "the Worktree on another branch" doubles-git-other-branch
               (lambda (git tree _) (funcall git tree "checkout" "-q" "-b" "other")))))
    (acceptance-assert-same-removal state
                                    (acceptance-calls-on-git change 'merge)
                                    (acceptance-calls-on-the-double rows 'merge written))))

(defun acceptance-timed-git (git)
  "GIT, each commit it makes a second after the one before"
  (let ((time (float-time)))
    (lambda (directory &rest arguments)
      (let ((process-environment
             (cons (concat "GIT_COMMITTER_DATE="
                           (format-time-string "%FT%T%:z" (setq time (1+ time))))
                   process-environment)))
        (apply git directory arguments)))))

(defun acceptance-removed (session-id)
  "Remove the Worktree of SESSION-ID, answering yes.  Give what is told, each
question, and the two lines under the first of the review."
  (let ((questions nil)
        (lost nil)
        (told nil))
    (cl-letf (((symbol-function 'yes-or-no-p)
               (lambda (question)
                 (push question questions)
                 (with-current-buffer (format "*review of %s*" session-id)
                   (setq lost (seq-take (cdr (split-string (buffer-string) "\n")) 2)))
                 t)))
      (cl-letf (((symbol-function 'message)
                 (lambda (format &rest arguments)
                   (when format (push (apply #'format-message format arguments) told))
                   nil)))
        (save-window-excursion
          (with-temp-buffer
            (setq emacs-as-harness-view-session-id session-id)
            (emacs-as-harness-remove-worktree)))))
    (list (remove "Preparing the review; C-g gives up." (reverse told))
          (reverse questions)
          lost)))

(defun acceptance-gone (git root session-id tree)
  "Whether the Worktree TREE and its branch are gone"
  (list (file-exists-p tree)
        (funcall git root "for-each-ref" (concat "refs/heads/harness/" session-id))))

; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule and Examples 1 and 4 to 8
; UI-182: The review of a Worktree's changes, cases 14 and 16
; BR-69: A Worktree's branch goes with it once merged, Rule
(deftest emacs-as-harness-remove-names-what-nothing-else-holds ()
  :tags (acceptance)
  (acceptance-call-with-worktree
   '("a.txt" "one\n" "d.txt" "d\n" "e.txt" "e\n" "s.txt" "one\n" "sw.txt" "one\n"
     "au.txt" "one\n" "gone.txt" "one\n" "f.txt" "one\n" ".gitignore" "*.local\n.env\n"
     ".worktreeinclude" ".env\n")
   (lambda (plain session-id root tree)
     (let* ((git (acceptance-timed-git plain))
            (own (concat "harness/" session-id))
            (commit (lambda (file subject)
                      (acceptance-write tree file (concat subject "\n"))
                      (funcall git tree "add" file)
                      (funcall git tree "commit" "-q" "-m" subject)))
            (drop (lambda (file subject hold)
                    (funcall commit file subject)
                    (funcall hold)
                    (funcall git tree "reset" "-q" "--hard" "HEAD~1"))))
       (funcall drop "tagged.txt" "Tagged" (lambda () (funcall git tree "tag" "keep")))
       (funcall drop "branched.txt" "Branched" (lambda () (funcall git tree "branch" "keep-b")))
       (funcall drop "remote.txt" "Remote"
                (lambda () (funcall git tree "update-ref" "refs/remotes/o/keep" "HEAD")))
       (funcall drop "snapshot.txt" "Snapshot"
                (lambda () (funcall git tree "update-ref" "refs/emacs-as-harness/keep" "HEAD")))
       (funcall commit "stashed.txt" "Stashed")
       (acceptance-write tree "a.txt" "older\n")
       (funcall git tree "stash" "-q")
       (funcall git tree "reset" "-q" "--hard" "HEAD~1")
       (acceptance-write tree "a.txt" "newer\n")
       (funcall git tree "stash" "-q")
       (funcall drop "work.txt" "Work" #'ignore)
       (funcall git tree "checkout" "-q" "--detach")
       (funcall commit "detached.txt" "Detached")
       (funcall git tree "checkout" "-q" own)
       (funcall git tree "checkout" "-q" "-b" "mine")
       (acceptance-write tree "log.txt" "l\n")
       (funcall git tree "add" "log.txt")
       (funcall git tree "update-ref" (concat "refs/heads/" own)
                (string-trim (funcall git tree "commit-tree" "-p" "HEAD" "-m" "Own log"
                                      (string-trim (funcall git tree "write-tree")))))
       (funcall git tree "update-ref" (concat "refs/heads/" own) "HEAD")
       (funcall git tree "rm" "-q" "-f" "log.txt")
       (funcall git tree "checkout" "-q" own)
       (funcall git tree "checkout" "-q" "-b" "side")
       (funcall commit "side.txt" "Side")
       (funcall git tree "checkout" "-q" own)
       (funcall git tree "merge" "-q" "--no-ff" "--no-commit" "side")
       (funcall drop "merged.txt" "Merge" #'ignore)
       (funcall git tree "checkout" "-q" "--orphan" "alone")
       (funcall commit "root.txt" "Root")
       (funcall git tree "checkout" "-q" "-f" own)
       (funcall git tree "branch" "-q" "-D" "alone")
       (funcall git tree "rm" "-q" "d.txt")
       (funcall git tree "commit" "-q" "-m" "Delete")
       (funcall commit "d.txt" "d")
       (funcall commit "kept.txt" "Kept")
       (funcall git tree "reset" "-q" "HEAD~1")
       (funcall git tree "rm" "-q" "--cached" "e.txt")
       (acceptance-write tree "intended.txt" "k\n")
       (funcall git tree "add" "-N" "intended.txt")
       (acceptance-write tree "s.txt" "two\n")
       (funcall git tree "add" "s.txt")
       (acceptance-write tree "a.txt" "two\n")
       (funcall git tree "add" "a.txt")
       (acceptance-write tree "a.txt" "one\n")
       (acceptance-write tree "f.txt" "two\n")
       (funcall git tree "add" "f.txt")
       (acceptance-write tree "f.txt" "three\n")
       (dolist (file '("new.txt" "newer.txt"))
         (acceptance-write tree file "n\n")
         (funcall git tree "add" file)
         (delete-file (concat tree file)))
       (funcall git tree "update-index" "--assume-unchanged" "au.txt" "gone.txt")
       (acceptance-write tree "au.txt" "two\n")
       (delete-file (concat tree "gone.txt"))
       (funcall git tree "config" "sparse.expectFilesOutsideOfPatterns" "true")
       (funcall git tree "update-index" "--skip-worktree" "sw.txt")
       (acceptance-write tree "sw.txt" "two\n")
       (assert-equal t (file-exists-p (concat tree ".env")) "the copy is there")
       (assert-equal
        '(("Worktree removed.")
          ("This loses unmerged changes in 10 files. Remove it? ")
          ("Also lost: commits on no other branch: Root, Merge, Own log, Detached, Work"
           "Also lost: staged files: a.txt, f.txt, new.txt, newer.txt"))
        (acceptance-removed session-id)
        "what nothing else holds is named, and no more")
       (assert-equal '(nil "") (acceptance-gone git root session-id tree)
                     "the Worktree and its branch are gone")))
   '(".env" "E=made-up\n")))

; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule and Examples 1 and 4 to 8
; UI-182: The review of a Worktree's changes, cases 14 and 16
; BR-69: A Worktree's branch goes with it once merged, Rule
(deftest emacs-as-harness-remove-counts-from-the-last-merge ()
  :tags (acceptance)
  (acceptance-call-with-worktree
   '("a.txt" "one\n" "x.txt" "one\n" "c.txt" "one\n")
   (lambda (plain session-id root tree)
     (funcall plain root "config" "user.name" "U")
     (funcall plain root "config" "user.email" "u@u.invalid")
     (let* ((git (acceptance-timed-git plain))
            (commit (lambda (file text subject)
                      (acceptance-write tree file text)
                      (funcall git tree "add" file)
                      (funcall git tree "commit" "-q" "-m" subject "--" file)))
            (merge (lambda ()
                     (assert-equal "Merged into main." (acceptance-merge session-id)
                                   "the merge is made"))))
       (save-window-excursion
         (funcall commit "x.txt" "two\n" "Two")
         (funcall commit "x.txt" "three\n" "Three")
         (funcall merge)
         (acceptance-write tree "m.txt" "m\n")
         (funcall git tree "add" "m.txt")
         (funcall git tree "commit" "-q" "--amend" "--no-edit")
         (funcall git tree "reset" "-q" "--hard" "HEAD@{1}")
         (acceptance-write tree "y.txt" "y\n")
         (funcall merge)
         (funcall git tree "reset" "-q" "--hard" "HEAD~1")
         (acceptance-write tree "a.txt" "two\n")
         (funcall git tree "add" "a.txt")
         (acceptance-write tree "a.txt" "one\n")
         (acceptance-write tree "d" "staged\n")
         (funcall git tree "add" "d")
         (delete-file (concat tree "d"))
         (acceptance-write tree "d/e.txt" "e\n")
         (dolist (text '("n\n" "o\n"))
           (acceptance-write tree "n.txt" text)
           (funcall merge)))
       (funcall commit "w.txt" "w\n" "Add it")
       (funcall git tree "rm" "-q" "w.txt")
       (funcall git tree "commit" "-q" "-m" "Remove it" "--" "w.txt")
       (funcall commit "c.txt" "two\n" "Change")
       (funcall commit "c.txt" "one\n" "Back")
       (acceptance-write tree "c.txt" "three\n")
       (funcall git tree "config" "sparse.expectFilesOutsideOfPatterns" "true")
       (funcall git tree "update-index" "--skip-worktree" "x.txt")
       (acceptance-write tree "x.txt" "four\n")
       (assert-equal
        '(("Worktree removed.")
          ("This loses unmerged changes in 4 files. Remove it? ")
          ("Also lost: commits on no other branch: Change, Add it, The files as they were"
           "Also lost: staged files: a.txt, d"))
        (acceptance-removed session-id)
        "what came before the last merge, or is in it, is not named")
       (assert-equal '(nil "") (acceptance-gone git root session-id tree)
                     "the Worktree and its branch are gone"))))
  (acceptance-call-with-worktree
   '("a.txt" "one\n")
   (lambda (git session-id root tree)
     (funcall git root "config" "user.name" "U")
     (funcall git root "config" "user.email" "u@u.invalid")
     (acceptance-write tree "w.txt" "w\n")
     (funcall git tree "add" "w.txt")
     (funcall git tree "commit" "-q" "-m" "Work")
     (funcall git tree "reset" "-q" "--hard" "HEAD~1")
     (acceptance-write tree "a.txt" "staged\n")
     (funcall git tree "add" "a.txt")
     (acceptance-write tree "a.txt" "two\n")
     (save-window-excursion
       (cl-letf (((symbol-function 'yes-or-no-p) #'ignore))
         (with-temp-buffer
           (setq emacs-as-harness-view-session-id session-id)
           (emacs-as-harness-remove-worktree)))
       (let ((review (get-buffer (format "*review of %s*" session-id)))
             (told nil))
         (unwind-protect
             (progn
               (cl-letf (((symbol-function 'message)
                          (lambda (format &rest arguments)
                            (when format
                              (push (apply #'format-message format arguments) told)))))
                 (with-current-buffer review
                   (emacs-as-harness-review-merge)))
               ; UI-133: The question before unmerged work is removed, "with the review shown beside the question"
               ; UI-182: The review of a Worktree's changes, "The user merges with C-c C-c"
               (assert-equal '("Merged into main." "two\n")
                             (list (car told) (acceptance-bytes (concat root "a.txt")))
                             "the review beside the question can be merged from")
               ; UI-182: The review of a Worktree's changes, cases 14 and 16, "and only there"
               (assert-equal nil (with-current-buffer (acceptance-review session-id)
                                   (seq-filter (lambda (line) (string-prefix-p "Also lost" line))
                                               (split-string (buffer-string) "\n")))
                             "no other review has the lines"))
           (kill-buffer review)))))))

; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule and Examples 5 and 6
; Git snapshots of a working tree, Which commits go with a Worktree
(deftest emacs-as-harness-remove-finds-what-git-put-aside ()
  :tags (acceptance)
  (let ((home (file-name-as-directory (make-temp-file "acceptance-aside-" t))))
    (unwind-protect
        (let ((process-environment (append (list "GIT_CONFIG_GLOBAL=/dev/null"
                                                 "GIT_CONFIG_NOSYSTEM=1")
                                           process-environment))
              (root (concat home "project/"))
              (given nil))
          (cl-flet ((git (directory &rest arguments)
                      (apply #'acceptance-git directory "-c" "user.name=t"
                             "-c" "user.email=t@t.invalid" arguments))
                    (stop (directory &rest arguments)
                      (let ((default-directory directory))
                        (apply #'call-process "git" nil nil nil "-c" "user.name=t"
                               "-c" "user.email=t@t.invalid" arguments))))
            (make-directory root)
            (git root "init" "-q" "-b" "main")
            (acceptance-write root "a.txt" "one\n")
            (git root "add" "-A")
            (git root "commit" "-q" "-m" "c")
            (pcase-dolist (`(,name . ,how)
                           '(("applies" "rebase" "-q" "--apply" "--autostash")
                             ("rebases" "rebase" "-q" "--autostash")
                             ("merges" "merge" "-q" "--autostash")))
              (let ((tree (concat home name "/"))
                    (other (concat name "-other")))
                (git root "worktree" "add" "-q" "-b" name tree)
                (git tree "checkout" "-q" "-b" other)
                (acceptance-write tree "b.txt" "o\n")
                (git tree "add" "b.txt")
                (git tree "commit" "-q" "-m" "O")
                (git tree "checkout" "-q" name)
                (acceptance-write tree "b.txt" "t\n")
                (git tree "add" "b.txt")
                (git tree "commit" "-q" "-m" "T")
                (acceptance-write tree "a.txt" "aside\n")
                (apply #'stop tree (append how (list other)))
                (push (list name (mapcar (lambda (id) (git tree "show" (concat id ":a.txt")))
                                         (emacs-as-harness-review--put-aside tree)))
                      given))))
          ; BR-81: No Worktree with unmerged work is removed without the user's agreement, Rule and Examples 5 and 6
          (assert-equal '(("applies" ("aside\n")) ("rebases" ("aside\n")) ("merges" ("aside\n")))
                        (nreverse given)
                        "the commit that holds what was put aside is found"))
      (delete-directory home t))))

; UC-116: Merge a Worktree's changes into the project, Minimal guarantee and Success guarantee
; Git snapshots of a working tree, A merge goes on where Emacs is killed
(deftest emacs-as-harness-merge-is-whole-where-emacs-is-killed ()
  :tags (acceptance)
  (acceptance-call-with-worktree
   '("a.txt" "a\n" "b.txt" "b\n" "c.txt" "c\n")
   (lambda (git id root tree)
     (funcall git root "config" "user.name" "U")
     (funcall git root "config" "user.email" "u@u.invalid")
     (let* ((directory (file-name-directory (directory-file-name root)))
            (transcript (plist-get (emacs-as-harness-conversation id) :transcript))
            (head (lambda (folder &optional revision)
                    (string-trim (funcall git folder "rev-parse" (or revision "HEAD")))))
            (before (funcall head root))
            (made (funcall head tree))
            (new (lambda ()
                   (mapcar (lambda (name)
                             (ignore-errors (acceptance-bytes (concat root name))))
                           '("a.txt" "b.txt" "c.txt")))))
       (dolist (name '("a" "b" "c"))
         (acceptance-write tree (concat name ".txt") (concat name name "\n")))
       (acceptance-write root ".git/info/attributes" "*.txt filter=slow\n")
       (funcall git root "config" "filter.slow.clean" "cat")
       (funcall git root "config" "filter.slow.smudge" "sleep 1; cat")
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
               (ignore-errors
                 (acceptance-wait 30 "a.txt"
                                  (lambda () (equal (car (funcall new)) "aa\n"))))
               ; Git snapshots of a working tree, A merge goes on where Emacs is killed
               (assert-equal t (and (equal (car (funcall new)) "aa\n")
                                    (process-live-p child)
                                    t)
                             (format "Git is writing: %s"
                                     (with-current-buffer (process-buffer child)
                                       (buffer-string))))
               (signal-process (process-id child) 'TERM)
               (ignore-errors
                 (acceptance-wait 30 "the end of Emacs"
                                  (lambda () (not (process-live-p child)))))
               (ignore-errors
                 (acceptance-wait 30 "the commit"
                                  (lambda () (not (equal (funcall head root "main") before)))))
               ; UC-116: Merge a Worktree's changes into the project, Minimal guarantee
               (assert-equal (list '("aa\n" "bb\n" "cc\n") "" nil made)
                             (list (funcall new)
                                   (funcall git root "status" "--porcelain")
                                   (file-exists-p (concat root ".git/index.lock"))
                                   (funcall head tree))
                             "the merge is whole, and the Worktree not yet told of it"))
           (when (process-live-p child)
             (signal-process (process-id child) 'KILL))
           (kill-buffer (process-buffer child))))
       (let ((merged (funcall head root "main")))
         (setq emacs-as-harness--conversations nil)
         (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                    (lambda (&rest _) #'ignore)))
           (emacs-as-harness--resume transcript (emacs-as-harness--default-provider)))
         (save-window-excursion
           (let ((review (acceptance-review id)))
             (unwind-protect
                 (let ((text (with-current-buffer review (buffer-string))))
                   ; UC-116: Merge a Worktree's changes into the project, Success guarantee
                   (assert-equal (list t "Merged into main." merged "No changes.\n")
                                 (list (string-prefix-p "3 files changed" text)
                                       (acceptance-merge id)
                                       (funcall head root "main")
                                       (with-current-buffer review
                                         (buffer-substring-no-properties
                                          (point-min) (point-max))))
                                 "the next Emacs makes no second commit"))
               (kill-buffer review)))))))))
