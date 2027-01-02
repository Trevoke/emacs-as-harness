;;; -*- lexical-binding: t -*-
(require 'cl-lib)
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

; How to write tests here, and how not to, A test whose own Git runs what the test looks for
(defconst acceptance-events
  '("post-checkout" "reference-transaction" "post-index-change" "post-merge")
  "The events of the hooks of the test's repository")

(defconst acceptance-filter "tr a-z A-Z\n"
  "The clean filter of the test's repository, as committed")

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

(defun acceptance-working-in (folder)
  "The processes but this one whose working directory is in FOLDER"
  (seq-filter (lambda (pid)
                (and (/= pid (emacs-pid))
                     (when-let* ((directory (ignore-errors
                                              (file-symlink-p (format "/proc/%d/cwd" pid)))))
                       (string-prefix-p folder (file-name-as-directory directory)))))
              (list-system-processes)))

(defun acceptance-recording (function)
  "Call FUNCTION with one that gives all that confined programs have printed so
far.  Give what FUNCTION gave, each status, exit status, and event a sentinel of
theirs was given, and all that was printed, as bytes."
  (let ((start (symbol-function 'emacs-as-harness--start-confined))
        (printed nil)
        (ends nil))
    (cl-letf (((symbol-function 'emacs-as-harness--start-confined)
               (lambda (name program arguments filter sentinel)
                 (funcall start name program arguments
                          (lambda (process bytes)
                            (push bytes printed)
                            (funcall filter process bytes))
                          (lambda (process event)
                            (push (list (process-status process) (process-exit-status process)
                                        event)
                                  ends)
                            (funcall sentinel process event))))))
      (let ((given (funcall function (lambda () (apply #'concat (reverse printed))))))
        (list given (nreverse ends) (apply #'concat (nreverse printed)))))))

(provide 'real-systems)
