;;; -*- lexical-binding: t -*-
; AGENTS.md, How we test, "There is one set for each outside system we work with, such as Git."
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'real-systems)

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
