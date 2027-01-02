;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'url-parse)
(require 'seq)
(require 'subr-x)
(require 'e-unit)

(defvar emacs-as-harness-provider-endpoint)
(defvar emacs-as-harness-model)
(defvar emacs-as-harness-session-root)
(defvar emacs-as-harness--conversations)
(defvar emacs-as-harness--context-lengths)
(defvar emacs-as-harness--requests)
(defvar emacs-as-harness--writing)
(defvar emacs-as-harness--writing-timer)
(defvar emacs-as-harness-providers)
(defvar emacs-as-harness-event-functions)
(defvar emacs-as-harness-worktree-root)
(defvar vc-git-program)
(defvar emacs-as-harness--try-shell)

; Test doubles in Emacs Lisp, Four fakes, tried on the harness's code
(defvar doubles-clock-ahead nil
  "Seconds the clock of the block is ahead, or nil outside `doubles-with-clock'.")

(defvar doubles-address "http://127.0.0.1:1/v1"
  "The one address a block of connections takes a connection to.")

; IO-118: OpenAI-style raw API list of models, Format
(defvar doubles-models
  "{\"object\": \"list\", \"data\": [{\"id\": \"test-model\", \"object\": \"model\", \"context_length\": 524288}]}"
  "The response to a request for the list of models, as one of
`doubles-with-provider' is.")

(defvar doubles--processes nil "The connections made in the block, newest first.")
(defvar doubles--sent nil
  "Each request sent, newest first, as its connection, its head, and its body.")
(defvar doubles--responses nil "The responses the provider has yet to give.")
(defvar doubles--fault nil "What the harness did that the block is to tell.")
(defvar doubles--directories nil "The folders made in the block.")
(defvar doubles--git-rows nil "The rows that answer Git in the block, the first first.")
(defvar doubles--git-calls nil "Each call of Git in the block, newest first.")
(defvar doubles--git-added nil "The index of each add in the block.")
(defvar doubles--program-rows nil "The rows that answer confined programs in the block.")
(defvar doubles--programs nil "The programs started in the block, newest first.")
(defvar doubles--kept nil
  "The folders nothing may bind, as they were when bwrap was last looked for.")

(defun doubles--call-with-clock (function)
  "Call FUNCTION, no timer but its own, run by `doubles-advance'.
A timer it cancels is cancelled outside too.  A timer still set as it ends, the
provider's own apart, is given to Emacs, due as long from then as it was."
  (if doubles-clock-ahead
      (funcall function)
    (let ((float (symbol-function 'float-time))
          (set (symbol-function 'timer-set-time))
          (cancel (symbol-function 'cancel-timer))
          (suspend (symbol-function 'with-timeout-suspend))
          (cancelled nil)
          (left nil)
          (ahead 0))
      ; Test doubles in Emacs Lisp, The doubles, tried on the suite
      (unwind-protect
          (let ((timer-list nil)
                (doubles-clock-ahead 0))
            (cl-letf (((symbol-function 'float-time)
                       (lambda (&optional time)
                         (if time
                             (funcall float time)
                           (+ (funcall float) doubles-clock-ahead))))
                      ((symbol-function 'timer-set-time)
                       (lambda (timer time &optional delta)
                         (funcall set timer (time-add time doubles-clock-ahead) delta)))
                      ((symbol-function 'cancel-timer)
                       (lambda (timer)
                         (funcall cancel timer)
                         (push timer cancelled)))
                      ; Test doubles in Emacs Lisp, The clock
                      ; Emacs Lisp HTTP and JSON interfaces, What ends a function that takes too long
                      ((symbol-function 'with-timeout-suspend)
                       (lambda ()
                         (mapcar (lambda (stopped)
                                   (list (car stopped)
                                         (time-subtract (cadr stopped) doubles-clock-ahead)))
                                 (funcall suspend)))))
              (unwind-protect
                  (funcall function)
                (setq left timer-list
                      ahead doubles-clock-ahead))))
        (mapc #'cancel-timer cancelled)
        (dolist (timer left)
          (unless (memq (timer--function timer) '(doubles-open doubles--give doubles--step))
            (cancel-timer timer)
            (timer-set-time timer (time-subtract (timer--time timer) ahead)
                            (timer--repeat-delay timer))
            (timer-activate timer)))))))

(defmacro doubles-with-clock (&rest body)
  "Run BODY on a clock that `doubles-advance' moves."
  (declare (indent 0) (debug t))
  `(doubles--call-with-clock (lambda () ,@body)))

(defun doubles-advance (seconds &optional once)
  "Let SECONDS pass, and run each timer that comes due, in order.  Where ONCE is
non-nil, run only those that were set as it began, each once."
  (unless doubles-clock-ahead
    (error "doubles: no clock to advance outside `doubles-with-clock'"))
  (let ((end (+ doubles-clock-ahead seconds))
        (ran 0)
        ; Test doubles in Emacs Lisp, The doubles, tried on the suite
        (before (and once (copy-sequence timer-list)))
        timer)
    (while (and (setq timer (if once
                               (seq-find (lambda (timer) (memq timer before)) timer-list)
                             (car timer-list)))
                (not (time-less-p (time-add nil end) (timer--time timer))))
      (when (< 10000 (setq ran (1+ ran)))
        (setq timer-list nil)
        (error "doubles: over 10000 timers run in one advance, the last %S"
               (timer--function timer)))
      (setq doubles-clock-ahead
            (max doubles-clock-ahead
                 (float-time (time-subtract (timer--time timer) nil))))
      (setq before (delq timer before))
      (timer-event-handler timer))
    (setq doubles-clock-ahead (max doubles-clock-ahead end))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(defun doubles--program-p ()
  "Whether a program that is no double, or a pipe of one, is there."
  (cl-some (lambda (process)
             (and (memq (process-type process) '(real pipe))
                  (not (process-get process 'doubles))
                  (not (process-get process 'doubles-program))))
           (process-list)))

(defun doubles-run-until (function what &optional seconds)
  "Advance the clock until FUNCTION gives non-nil, and give what it gave.
After SECONDS of that clock, 60 unless given, fail, naming WHAT was waited for.
While a program is there, the clock is not advanced: it goes as time does.
FUNCTION is looked at before a timer set by a timer runs."
  (let ((deadline (+ (float-time) (or seconds 60)))
        value)
    (while (not (setq value (funcall function)))
      (unless (< (float-time) deadline)
        (signal 'e-unit-assertion-error
                (list :message (format "waited %s seconds for %s" (or seconds 60) what))))
      ; Test doubles in Emacs Lisp, The doubles, tried on the suite
      (if (doubles--program-p)
          (progn (accept-process-output nil 0.02)
                 (doubles-advance 0 t))
        (doubles-advance 0.02 t)))
    value))

(defun doubles--status (process)
  (plist-get (process-get process 'doubles) :status))

(defun doubles--turn (process status event)
  (process-put process 'doubles (list :status status))
  (when (eq status 'closed)
    (process-put process 'doubles-left nil)
    (when-let* ((timer (process-get process 'doubles-timer)))
      (cancel-timer timer)))
  ; Test doubles in Emacs Lisp, The doubles, tried on the suite
  (save-match-data
    (funcall (process-sentinel process) process event)))

(defun doubles-open (process)
  "Let the connection PROCESS open."
  (when (eq (doubles--status process) 'connect)
    (doubles--turn process 'open "open\n")))

; HTTP clients for Emacs, Deleting a connection that is still opening can hang Emacs
(defun doubles-fail (process &optional event)
  "Let the connection PROCESS not open, and tell its sentinel EVENT where one
is given: a name that is not found tells it nothing."
  (when (eq (doubles--status process) 'connect)
    (if event
        (doubles--turn process 'failed event)
      (process-put process 'doubles (list :status 'failed)))))

(defun doubles-output (process text)
  "Give TEXT to the filter of PROCESS, as one read."
  (when (eq (doubles--status process) 'open)
    (let ((bytes (encode-coding-string text 'utf-8)))
      ; Test doubles in Emacs Lisp, The doubles, tried on the suite
      (save-match-data
        (funcall (process-filter process) process
                 (if (eq (process-get process 'doubles-coding) 'binary)
                     bytes
                   (decode-coding-string bytes 'utf-8-unix)))))))

(defun doubles-end (process)
  "Let the other side close the connection PROCESS."
  (when (memq (doubles--status process) '(connect open))
    (doubles--turn process 'closed "connection broken by remote peer\n")))

(defun doubles-connections ()
  "The connections made in the block, in order."
  (reverse doubles--processes))

(defun doubles--fault (format &rest arguments)
  "Signal an error, and have the block tell it as it ends, caught or not."
  (let ((told (apply #'format format arguments)))
    (setq doubles--fault (or doubles--fault told))
    (error "%s" told)))

(defun doubles--connect (&rest args)
  "Stand in for `make-network-process'."
  (let ((address (url-generic-parse-url doubles-address))
        (host (plist-get args :host))
        (port (plist-get args :service)))
    (unless (and (equal host (url-host address)) (equal port (url-port address)))
      (doubles--fault "doubles: a connection to %s:%s, and the block names %s"
                      host port doubles-address))
    (unless (eq (equal (url-type address) "https")
                (and (plist-get args :tls-parameters) t))
      (doubles--fault "doubles: a connection to %s with%s TLS parameters" doubles-address
                      (if (plist-get args :tls-parameters) "" "out")))
    (let ((process (make-pipe-process :name (plist-get args :name) :buffer nil :noquery t)))
      (set-process-plist process (append (list 'doubles (list :status 'connect))
                                         (plist-get args :plist)))
      (process-put process 'doubles-coding (plist-get args :coding))
      (set-process-filter process (plist-get args :filter))
      (set-process-sentinel process (plist-get args :sentinel))
      (push process doubles--processes)
      (when doubles--responses
        (run-at-time 0 nil #'doubles-open process))
      process)))

(defun doubles-response (status body &rest headers)
  "The text of a whole response with STATUS, BODY, and HEADERS, lines of header."
  (format "HTTP/1.1 %s\r\n%sContent-Length: %d\r\n\r\n%s"
          status (mapconcat (lambda (line) (concat line "\r\n")) headers "")
          (string-bytes body) body))

(defun doubles--whole (body)
  (doubles-response "200 OK" body "Content-Type: application/json"))

(defun doubles-answer (process body)
  "Give the response with BODY over PROCESS, and leave the connection open."
  (doubles-output process (doubles--whole body)))

; Test doubles in Emacs Lisp, An answer over HTTP, in pieces
(defun doubles--give (process)
  "Give what is left of the response of PROCESS, up to the next wait."
  (let (part)
    (while (stringp (setq part (pop (process-get process 'doubles-left))))
      (doubles-output process part))
    (cond ((numberp part)
           (process-put process 'doubles-timer
                        (run-at-time part nil #'doubles--give process)))
          ((not (eq part 'hold)) (doubles-end process)))))

; IO-118: OpenAI-style raw API list of models, Format
(defun doubles--list-request-p (head)
  (string-match-p "\\`GET [^ ]*/models " head))

(defun doubles--send (process text)
  "Keep TEXT, a request sent over PROCESS, and have the provider answer it."
  (when (eq (doubles--status process) 'closed)
    (error "Process %s not running" (process-name process)))
  (let* ((bytes (encode-coding-string text 'binary))
         (end (string-search "\r\n\r\n" bytes))
         (head (if end
                   (substring bytes 0 (+ end 4))
                 (doubles--fault "doubles: a request whose head has no end")))
         (body (substring bytes (+ end 4)))
         (given (and (string-match "\r\nContent-Length: \\([0-9]+\\)\r\n" head)
                     (string-to-number (match-string 1 head)))))
    ; Test doubles in Emacs Lisp, The doubles, tried on the suite
    (unless (if given
                (= given (length body))
              (and (equal body "") (string-prefix-p "GET " head)))
      (doubles--fault "doubles: a request with Content-Length %s and %d bytes of body"
                      given (length body)))
    (push (list process (decode-coding-string head 'utf-8-unix)
                (decode-coding-string body 'utf-8-unix))
          doubles--sent)
    (when doubles--responses
      (let ((response (cond ((doubles--list-request-p head) doubles-models)
                            ((cdr doubles--responses) (pop doubles--responses))
                            (t (car doubles--responses)))))
        (unless (stringp response)
          (dolist (step response)
            (unless (or (stringp step) (numberp step) (eq step 'hold))
              (doubles--fault "doubles: a response has the step %S" step))))
        ; Test doubles in Emacs Lisp, An answer over HTTP, in pieces
        (process-put process 'doubles-left
                     (if (stringp response)
                         (list (doubles--whole response) 'hold)
                       response)))
      (run-at-time 0 nil #'doubles--give process))))

(defun doubles--signal (failure)
  "Signal FAILURE, the fault of the block told with it where there is one."
  (cond ((or (not doubles--fault) (equal (cdr failure) (list doubles--fault)))
         (signal (car failure) (cdr failure)))
        ((eq (car failure) 'e-unit-assertion-error)
         (let ((data (copy-sequence (cdr failure))))
           (signal (car failure)
                   (plist-put data :message (concat doubles--fault "; and "
                                                    (plist-get data :message))))))
        (t (error "%s; and %s" doubles--fault (error-message-string failure)))))

(defun doubles--clear (before)
  "Stop the Conversations of the folders made in the block, and delete them, and
end each request the harness has under way that is not among BEFORE."
  (when doubles--directories
    (mapc #'emacs-as-harness--stop (mapcar #'cdr emacs-as-harness--conversations))
    (dolist (directory doubles--directories)
      (delete-directory directory t)))
  (when (boundp 'emacs-as-harness--requests)
    (dolist (end (seq-difference emacs-as-harness--requests before #'eq))
      (funcall end)
      (setq emacs-as-harness--requests (delq end emacs-as-harness--requests)))))

(defun doubles--call-with-connections (responses function)
  "Call FUNCTION, no connection opened but a double, which the provider of
RESPONSES answers where there are any."
  (let* ((doubles--processes nil)
         (doubles--sent nil)
         (doubles--responses responses)
         (doubles--fault nil)
         (doubles--directories nil)
         (requests (bound-and-true-p emacs-as-harness--requests))
         (status (symbol-function 'process-status))
         (send (symbol-function 'process-send-string))
         (delete (symbol-function 'delete-process))
         (ours (lambda (process) (and (processp process) (process-get process 'doubles)))))
    (unwind-protect
        (prog1
            (condition-case failure
                (cl-letf (((symbol-function 'make-network-process) #'doubles--connect)
                          ((symbol-function 'process-status)
                           (lambda (process)
                             (if (funcall ours process)
                                 (doubles--status process)
                               (funcall status process))))
                          ((symbol-function 'process-send-string)
                           (lambda (process text)
                             (if (funcall ours process)
                                 (doubles--send process text)
                               (funcall send process text))))
                          ((symbol-function 'delete-process)
                           (lambda (&optional process)
                             (when (funcall ours process)
                               (when (memq (doubles--status process) '(connect open))
                                 (doubles--turn process 'closed "deleted\n"))
                               (set-process-sentinel process #'ignore))
                             (funcall delete process))))
                  (unwind-protect
                      (funcall function)
                    (doubles--clear requests)))
              (error (doubles--signal failure)))
          (when doubles--fault
            (error "%s" doubles--fault)))
      ; Test doubles in Emacs Lisp, A program with a filter and a sentinel
      (dolist (process doubles--processes)
        (set-process-sentinel process #'ignore)
        (doubles-end process)
        (funcall delete process)))))

(defmacro doubles-with-connections (&rest body)
  "Run BODY, where a connection is a double that BODY moves."
  (declare (indent 0) (debug t))
  `(doubles--call-with-connections nil (lambda () ,@body)))

(defmacro doubles-with-provider (responses &rest body)
  "Run BODY on the double clock, where the provider answers each request with the
next of RESPONSES, and the last again once they are used up.  A response is the
text of a body, or a list: each text of it is given as it is, as one read, a
number is that many seconds that pass, and at its end the connection closes,
unless its last is `hold'.  The harness is set to ask it, and starts with no
Conversation."
  (declare (indent 1) (debug t))
  `(let ((bodies ,responses)
         (emacs-as-harness-provider-endpoint doubles-address)
         (emacs-as-harness-model "test-model")
         (emacs-as-harness--conversations nil)
         (emacs-as-harness--context-lengths nil)
         (emacs-as-harness--requests nil)
         (emacs-as-harness--writing nil)
         (emacs-as-harness--writing-timer nil))
     (doubles-with-clock
       (doubles--call-with-connections bodies (lambda () ,@body)))))

(defun doubles-start-conversation (&optional directory message)
  "Start a Conversation with MESSAGE, and give its session_id.
Its Project and its transcript are in DIRECTORY, or else in a folder that is
deleted as the block ends."
  (unless directory
    (setq directory (file-name-as-directory (make-temp-file "doubles-" t)))
    (push directory doubles--directories))
  (let ((emacs-as-harness-session-root directory))
    (cl-letf (((symbol-function 'read-string)
               (lambda (&rest _) (or message "Go on"))))
      (emacs-as-harness--start-conversation directory))))

(defun doubles-sent ()
  "Each request so far, in order, as its connection, its head, and its body."
  (reverse doubles--sent))

(defun doubles-requests ()
  "The body of each request so far, in order."
  (cl-loop for (_ head body) in (doubles-sent)
           unless (doubles--list-request-p head) collect body))

(defun doubles-lists ()
  "For each request for the list of models so far, in order, whether its
connection carried another request too."
  (cl-loop for (process head) in (doubles-sent)
           when (doubles--list-request-p head)
           collect (< 1 (cl-count process doubles--sent :key #'car))))

; Test doubles in Emacs Lisp, What our code offers to stand in for
; Test doubles in Emacs Lisp, What follows for our tests
(defun doubles-git-bare (arguments)
  "ARGUMENTS of a call of Git without the settings by -c before the command"
  (while (equal (car arguments) "-c")
    (setq arguments (cddr arguments)))
  arguments)

(defun doubles--git-worktree-p (folder)
  "Whether FOLDER is a Worktree, whose .git is a file."
  (file-regular-p (expand-file-name ".git" folder)))

(defconst doubles--harness
  '("GIT_AUTHOR_NAME=emacs-as-harness" "GIT_AUTHOR_EMAIL=emacs-as-harness"
    "GIT_COMMITTER_NAME=emacs-as-harness" "GIT_COMMITTER_EMAIL=emacs-as-harness")
  "The environment that has a commit made in the harness's name.")

; ADR-10: Let the harness, not a model's command, write to Git, Decision
; BR-18: Saving a Snapshot changes nothing the user has, Rule
(defun doubles--check-git (folder environment bare)
  "Fault where Git would refuse BARE in FOLDER with ENVIRONMENT, or where the
call would touch what is not to be touched."
  (let ((index (seq-find (lambda (entry) (string-prefix-p "GIT_INDEX_FILE=" entry))
                         environment)))
    (cond
     ((not (file-exists-p (expand-file-name ".git" folder)))
      (doubles--fault "doubles: git %S is run in %s, which has no .git" bare folder))
     ((and (member (car bare) '("add" "write-tree")) (not index))
      (doubles--fault "doubles: git %s without GIT_INDEX_FILE=, on the user's own index"
                      (car bare)))
     ((equal (car bare) "add")
      (push index doubles--git-added))
     ((and (equal (car bare) "write-tree") (not (member index doubles--git-added)))
      (doubles--fault "doubles: git write-tree with no add before it on %s" index))
     ; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
     ((and (equal (seq-take bare 2) '("config" "--get"))
           (not (doubles--git-worktree-p folder)))
      (doubles--fault "doubles: a filter's settings are asked for in %s, no Worktree"
                      folder))
     ; ADR-10: Let the harness, not a model's command, write to Git, Decision
     ((and (or (member (car bare) '("read-tree" "update-index"))
               (equal (seq-take bare 2) '("update-ref" "HEAD")))
           (not (doubles--git-worktree-p folder)))
      (doubles--fault "doubles: git %s is run in %s, no Worktree" (car bare) folder))
     ; ADR-10: Let the harness, not a model's command, write to Git, Decision
     ((and (member (car bare) '("status" "merge-tree" "merge"))
           (doubles--git-worktree-p folder))
      (doubles--fault "doubles: git %s is run in %s, a Worktree" (car bare) folder))
     ; ADR-10: Let the harness, not a model's command, write to Git, Decision
     ((and (equal (car bare) "commit-tree")
           (member "The files as they were" bare)
           (seq-difference doubles--harness environment))
      (doubles--fault "doubles: the commit of the files as they are is not in the harness's name"))
     ; ADR-10: Let the harness, not a model's command, write to Git, Decision
     ((and (equal (car bare) "commit-tree")
           (not (member "The files as they were" bare))
           (seq-intersection doubles--harness environment))
      (doubles--fault "doubles: a commit of the user's is in the harness's name")))))

(defun doubles--run-git (folder environment &rest arguments)
  "Stand in for `emacs-as-harness--run-git'."
  (push (cons folder arguments) doubles--git-calls)
  (let* ((bare (doubles-git-bare arguments))
         (row (seq-find (lambda (row)
                          (let ((call (if (equal (caar row) "-c") arguments bare)))
                            (equal (car row)
                                   ; Test doubles in Emacs Lisp, What follows for our tests
                                   (if (member (car bare) '("merge" "update-ref" "read-tree"))
                                       call
                                     (seq-take call (length (car row)))))))
                        doubles--git-rows)))
    (doubles--check-git folder environment bare)
    (unless row
      (doubles--fault "doubles: no row answers git %S in %s" arguments folder))
    (let ((answer (cdr row)))
      (when (functionp answer)
        (setq answer (funcall answer folder bare)))
      (if (stringp answer)
          (list 0 answer "")
        (copy-sequence answer)))))

; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(defun doubles--with-git-on (root function)
  "Stand in for `emacs-as-harness--call-with-git'."
  (let ((default-directory (file-name-as-directory (expand-file-name root))))
    (funcall function)))

(defun doubles--git-command-string (_file &rest arguments)
  "Stand in for `vc-git--run-command-string'."
  (pcase-let ((`(,status ,output ,_)
               (apply #'doubles--run-git default-directory nil arguments)))
    (and (eql 0 status) output)))

(defun doubles--call-with-git (rows function)
  "Call FUNCTION, Git answered by ROWS."
  (let ((doubles--git-rows rows)
        (doubles--git-calls nil)
        (doubles--git-added nil)
        (doubles--fault nil)
        (vc-git-program "doubles-no-git"))
    (prog1
        (condition-case failure
            (cl-letf (((symbol-function 'emacs-as-harness--run-git) #'doubles--run-git)
                      ((symbol-function 'emacs-as-harness--call-with-git) #'doubles--with-git-on)
                      ((symbol-function 'vc-git--run-command-string)
                       #'doubles--git-command-string)
                      ; Confined commands and a separate Emacs, A named pipe holds a listing of Git's
                      ((symbol-function 'emacs-as-harness--refuse-pipes) #'ignore))
              (funcall function))
          (error (doubles--signal failure)))
      (when doubles--fault
        (error "%s" doubles--fault)))))

(defmacro doubles-with-git (rows &rest body)
  "Run BODY, where Git is a double that answers by ROWS.
A row is (ARGUMENTS . ANSWER).  The first whose ARGUMENTS begin those of a call,
the settings by -c before the command apart unless ARGUMENTS begin with one,
answers it.  A call of merge, update-ref, or read-tree is answered only by a row
that has the whole of it.  ANSWER is what Git
says, or a list of status, output, and errors, or a function of the folder and
the arguments that gives either."
  (declare (indent 1) (debug t))
  `(doubles--call-with-git ,rows (lambda () ,@body)))

(defun doubles-git-calls ()
  "Each call of Git so far, in order, as its folder and its arguments."
  (reverse doubles--git-calls))

(defun doubles-git-answer (row)
  "Put ROW before the rows of the block."
  (push row doubles--git-rows))

(defun doubles-git-id (name)
  "An object id for NAME."
  (secure-hash 'sha1 name))

(defun doubles--git-short (name)
  (substring (doubles-git-id name) 0 7))

(defun doubles-git-entry (old new)
  "What Git says of a file whose blob was that of OLD and is that of NEW, nil
for no file."
  (cl-flet ((mode (name) (if name "100644" "000000"))
            (blob (name) (if name (doubles-git-id name) (make-string 40 ?0))))
    (format ":%s %s %s %s %s\0" (mode old) (mode new) (blob old) (blob new)
            (cond ((not old) "A") ((not new) "D") (t "M")))))

(defun doubles--git-index (name)
  "What Git says of the index, in which the blob of a.txt is that of NAME."
  (format "100644 %s 0\t.gitignore\000100644 %s 0\ta.txt\0"
          (doubles-git-id "ignore") (doubles-git-id name)))

; Test doubles in Emacs Lisp, What follows for our tests
(defun doubles--git-dir (folder)
  "Git's folder of the Worktree FOLDER, as its .git names it."
  (with-temp-buffer
    (insert-file-contents (expand-file-name ".git" folder))
    (string-trim (string-remove-prefix "gitdir: " (buffer-string)))))

(defun doubles--git-own-branch (entries)
  "The answer to the log of a ref that has ENTRIES, none for the stashes."
  (lambda (_ arguments)
    (if (member "refs/stash" arguments)
        (list 128 "" "fatal: bad revision 'refs/stash'\n")
      (mapconcat (lambda (name) (concat (doubles-git-id name) "\n")) entries ""))))

; IO-93: Where a Worktree and its branch are, Format
(defun doubles--git-branch (folder _)
  "The branch checked out in FOLDER: a Worktree's own, named for the folder that
holds it, and \"main\" elsewhere."
  (if (doubles--git-worktree-p folder)
      (format "harness/%s\n"
              (file-name-nondirectory
               (directory-file-name
                (file-name-directory (directory-file-name folder)))))
    "main\n"))

; UC-94: Remove a Worktree, Success guarantee
(defun doubles--git-remove (_ arguments)
  "Delete the folder Git is asked to remove, as Git does."
  (delete-directory (car (last arguments)) t)
  "")

(defun doubles--git-checked-out (folder _)
  "The commit checked out in FOLDER: \"base\" in a Worktree, \"project\" elsewhere."
  (concat (doubles-git-id (if (doubles--git-worktree-p folder) "base" "project")) "\n"))

; Test doubles in Emacs Lisp, What follows for our tests
(defconst doubles-git-worktree
  `((("rev-parse" "-q" "--verify") . doubles--git-checked-out)
    (("rev-parse" "--verify" "HEAD") . doubles--git-checked-out)
    (("rev-parse" "--git-dir")
     . ,(lambda (folder _)
          (concat (if (doubles--git-worktree-p folder) (doubles--git-dir folder) ".git") "\n")))
    (("symbolic-ref" "-q" "HEAD")
     . ,(lambda (folder arguments)
          (concat "refs/heads/" (doubles--git-branch folder arguments))))
    (("rev-list" "-1")
     . ,(lambda (folder _)
          (if (doubles--git-worktree-p folder) (concat (doubles-git-id "base") "\n") "")))
    (("rev-parse" "--absolute-git-dir")
     . ,(lambda (folder _) (concat (doubles--git-dir folder) "\n")))
    (("rev-parse" "--git-path")
     . ,(lambda (folder arguments)
          (format "%s/%s\n" (doubles--git-dir folder) (car (last arguments)))))
    (("ls-files" "-v") . "H .gitignore\0H a.txt\0")
    (("ls-files" "-s") . ,(doubles--git-index "one"))
    (("ls-files" "-o" "--exclude-standard" "-z") . "")
    (("ls-files" "-o" "-i" "--exclude-standard" "-z") . "")
    ; IO-95: What a Confined command can see, Each field: repository
    (("rev-parse" "--path-format=absolute" "--git-common-dir")
     . ,(lambda (folder _)
          (concat (expand-file-name "../.." (doubles--git-dir folder)) "\n")))
    (("count-objects" "-v")
     . "count: 0\nsize: 0\nin-pack: 0\npacks: 0\nsize-pack: 0\nprune-packable: 0\ngarbage: 0\nsize-garbage: 0\n")
    (("config" "-f") . "")
    (("config" "--list")
     . ,(concat "core.repositoryformatversion\n0\0core.filemode\ntrue\0core.bare\nfalse\0"
                "core.logallrefupdates\ntrue\0core.fsmonitor\nfalse\0core.hookspath\n/dev/null\0"
                "hook.post-checkout.enabled\nfalse\0hook.reference-transaction.enabled\nfalse\0"
                "hook.post-index-change.enabled\nfalse\0worktree.userelativepaths\nfalse\0"
                "core.ignorestat\nfalse\0hook.post-merge.enabled\nfalse\0submodule.recurse\nfalse\0"
                "maintenance.auto\nfalse\0hook.pre-commit.enabled\nfalse\0hook.prepare-commit-msg.enabled\nfalse\0"
                "hook.commit-msg.enabled\nfalse\0hook.post-commit.enabled\nfalse\0"))
    (("add" "-A" "--sparse") . "")
    (("write-tree") . ,(concat (doubles-git-id "tree") "\n"))
    (("diff" "--no-renames" "--ignore-submodules=none" "--name-only" "-z") . "")
    (("diff-tree") . "")
    (("diff-index") . "")
    (("symbolic-ref" "-q" "--short" "HEAD") . doubles--git-branch)
    (("rev-list" "-g" "HEAD") . ,(doubles--git-own-branch '("base" "base")))
    (("rev-list" "-g") . ,(doubles--git-own-branch '("base")))
    (("rev-list" "--no-commit-header") . "")
    (("worktree" "remove" "--force" "--force")
     . ,(lambda (_ arguments)
          (list 128 "" (format "fatal: '%s' is not a working tree\n" (car (last arguments))))))
    (("worktree" "remove") . doubles--git-remove)
    (("branch" "-D")
     . ,(lambda (_ arguments)
          (format "Deleted branch %s (was %s).\n"
                  (car (last arguments)) (doubles--git-short "base")))))
  "The answers of Git for a Worktree in which nothing was changed.")

(defun doubles-git-names-row (trees &rest files)
  "A row that answers with FILES which files differ, TREES naming what is compared."
  `(("diff" "--no-renames" "--ignore-submodules=none" "--name-only" "-z"
     ,@(mapcar #'doubles-git-id trees))
    . ,(mapconcat (lambda (file) (concat file "\0")) files "")))

; UI-182: The review of a Worktree's changes, "as one diff"
(defun doubles-git-diff-row (text &optional tree)
  "A row that answers with TEXT the diff shown of TREE, \"present\" unless given,
against \"base\"."
  `(("diff" "--no-renames" "--ignore-submodules=none" "--no-ext-diff" "--no-textconv"
     "--no-color" "--unified=3" "--submodule=short" "--src-prefix=a/" "--dst-prefix=b/"
     ,(doubles-git-id "base") ,(doubles-git-id (or tree "present")) "--")
    . ,text))

; Git snapshots of a working tree, What leaving a new file out of a tree takes
(defun doubles-git-add-row (function)
  "A row for add that calls FUNCTION with the arguments, and with the names in
the file of --pathspec-from-file=, which the caller soon deletes."
  `(("add" "-A" "--sparse")
    . ,(lambda (_ arguments)
         (when (and (seq-some (lambda (argument)
                                (string-prefix-p "--pathspec-from-file=" argument))
                              arguments)
                    (not (member "--pathspec-file-nul" arguments)))
           (doubles--fault "doubles: git add has names that end in NUL, and not --pathspec-file-nul"))
         (funcall function arguments
                  (when-let* ((option (seq-find (lambda (argument)
                                                  (string-prefix-p "--pathspec-from-file="
                                                                   argument))
                                                arguments)))
                    (with-temp-buffer
                      (insert-file-contents
                       (string-remove-prefix "--pathspec-from-file=" option))
                      (split-string (buffer-string) "\0" t))))
         "")))

(defconst doubles-git-changed
  `((("ls-files" "-o" "--exclude-standard" "-z") . "new.txt\0")
    (("write-tree") . ,(concat (doubles-git-id "present") "\n"))
    ,(doubles-git-names-row '("base" "present") "a.txt" "new.txt")
    (("diff-tree" ,(doubles-git-id "base") ,(doubles-git-id "present"))
     . ,(concat (doubles-git-entry "one" "two") "a.txt\0"
                (doubles-git-entry nil "new") "new.txt\0"))
    (("diff-index" "--cached" "--ita-invisible-in-index" ,(doubles-git-id "present"))
     . ,(concat (doubles-git-entry "two" "one") "a.txt\0"
                (doubles-git-entry "new" nil) "new.txt\0"))
    (("check-attr" "-z" "filter" "--")
     . ,(lambda (_ arguments)
          (mapconcat (lambda (file) (concat file "\0filter\0unspecified\0"))
                     (cdr (member "--" arguments)) "")))
    (("config" "--get") 1 "" "")
    (("hash-object") . ,(concat (doubles-git-id "empty") "\n"))
    ,(doubles-git-diff-row
      (format (concat "diff --git a/a.txt b/a.txt\nindex %s..%s 100644\n"
                      "--- a/a.txt\n+++ b/a.txt\n@@ -1 +1 @@\n-one\n+two\n"
                      "diff --git a/new.txt b/new.txt\nnew file mode 100644\n"
                      "index 0000000..%s\n--- /dev/null\n+++ b/new.txt\n@@ -0,0 +1 @@\n+n\n")
              (doubles--git-short "one") (doubles--git-short "two")
              (doubles--git-short "new"))))
  "The answers of Git where a.txt was changed and new.txt is new, before those of
`doubles-git-worktree'.")

(defconst doubles-git-left-out
  '((("ls-files" "-o" "-i" "--exclude-standard" "-z") . "paths.local\0"))
  "The answers of Git where a file is left out.")

(defconst doubles-git-commit
  `((("rev-list" "-g" "HEAD") . ,(doubles--git-own-branch '("base" "work" "base" "base")))
    (("rev-list" "-g") . ,(doubles--git-own-branch '("base" "work" "base")))
    (("rev-list" "--no-commit-header")
     . ,(concat (doubles-git-id "work") "\0t <t@t.invalid>\0Work\n"))
    (("diff-tree" "--no-commit-id")
     . ,(concat (doubles-git-entry nil "w") "w.txt\0"))
    ,(doubles-git-names-row '("work") "w.txt")
    ,(doubles-git-names-row '("base" "work") "w.txt"))
  "The answers of Git where a commit \"Work\" is on no branch.")

(defconst doubles-git-staged
  `((("ls-files" "-s") . ,(doubles--git-index "two"))
    (("diff-index") . ,(concat (doubles-git-entry "one" "two") "a.txt\0")))
  "The answers of Git where a.txt is staged as \"two\" and is \"one\" again.")

(defconst doubles-git-amended
  '((("rev-list" "-1") . ""))
  "The answers of Git where the harness's commit was amended.")

(defconst doubles-git-no-commit
  `((("rev-parse" "-q" "--verify") 1 "" "")
    (("branch" "-D")
     . ,(lambda (_ arguments)
          (list 1 "" (format "error: branch '%s' not found\n" (car (last arguments)))))))
  "The answers of Git where the Worktree's branch has no commit.")

(defconst doubles-git-detached
  `((("symbolic-ref" "-q" "--short" "HEAD")
     . ,(lambda (folder arguments)
          (if (doubles--git-worktree-p folder)
              (doubles--git-branch folder arguments)
            (list 1 "" ""))))
    (("symbolic-ref" "-q" "HEAD")
     . ,(lambda (folder arguments)
          (if (doubles--git-worktree-p folder)
              (concat "refs/heads/" (doubles--git-branch folder arguments))
            (list 1 "" ""))))
    (("rev-parse" "--short" "HEAD") . ,(concat (doubles--git-short "project") "\n")))
  "The answers of Git where no branch is checked out in the Project.")

(defconst doubles-git-auto-save
  '((("ls-files" "-o" "--exclude-standard" "-z") . "#a.txt#\0"))
  "The answers of Git where an auto-save file is new.")

; Git snapshots of a working tree, What a fast-forward keeps of the user's
(defun doubles--git-merge (folder files)
  "Do to FOLDER what Git's fast-forward that changes FILES does, or refuse it."
  (let (changed folders untracked)
    (pcase-dolist (`(,name ,before ,_) files)
      (let ((path (expand-file-name name folder)))
        (cond ((file-directory-p path) (push name folders))
              ((and (file-exists-p path)
                    (not (equal before (with-temp-buffer
                                         (let ((coding-system-for-read 'utf-8-unix))
                                           (insert-file-contents path))
                                         (buffer-string)))))
               (if before (push name changed) (push name untracked))))))
    (if (or changed folders untracked)
        (cl-flet ((named (words names after)
                    (if names
                        (concat "error: " words ":\n"
                                (mapconcat (lambda (name) (concat "\t" name "\n"))
                                           (reverse names) "")
                                after "\n")
                      "")))
          (list 1 ""
                (concat (named "Your local changes to the following files would be overwritten by merge"
                               changed
                               "Please commit your changes or stash them before you merge.")
                        (named "Updating the following directories would lose untracked files in them"
                               folders "")
                        (named "The following untracked working tree files would be overwritten by merge"
                               untracked "Please move or remove them before you merge.")
                        "Aborting\n")))
      (pcase-dolist (`(,name ,_ ,after) files)
        (let ((path (expand-file-name name folder)))
          (if after
              (let ((coding-system-for-write 'utf-8-unix))
                (make-directory (file-name-directory path) t)
                (write-region after nil path nil 'silent))
            (delete-file path))))
      "")))

(defun doubles-git-merge-row (&rest files)
  "The row of the merge into the Project of the user's commit, which changes FILES.
Each is a name, its text before, and its text after, nil for no file."
  `(("-c" "core.quotePath=false" "merge" "-q" "--ff-only" "--commit" "--no-squash"
     "--no-autostash" "--no-verify-signatures" "--no-overwrite-ignore" "--no-stat"
     ,(doubles-git-id "user"))
    . ,(lambda (folder _) (doubles--git-merge folder files))))

; UC-116: Merge a Worktree's changes into the project, Main success scenario step 3
(defun doubles-git-commit-row (function)
  "The row of the user's commit, which calls FUNCTION with its message."
  `(("commit-tree" ,(doubles-git-id "merged") "-p" ,(doubles-git-id "project") "-F")
    . ,(lambda (_ arguments)
         (funcall function (with-temp-buffer
                             (let ((coding-system-for-read 'utf-8-unix))
                               (insert-file-contents (car (last arguments))))
                             (buffer-string)))
         (concat (doubles-git-id "user") "\n"))))

; Git snapshots of a working tree, Finding what a Worktree was last merged at
(defun doubles--git-merged (_ _)
  "Make the rows those of a Worktree just merged."
  (let ((checked-out (lambda (folder _)
                       (concat (doubles-git-id (if (doubles--git-worktree-p folder)
                                                   "theirs"
                                                 "user"))
                               "\n"))))
    (mapc #'doubles-git-answer
          `((("rev-parse" "-q" "--verify") . ,checked-out)
            (("rev-parse" "--verify" "HEAD") . ,checked-out)
            (("rev-list" "-1")
             . ,(lambda (folder _)
                  (if (doubles--git-worktree-p folder)
                      (concat (doubles-git-id "theirs") "\n")
                    ""))))))
  "")

; Git snapshots of a working tree, Finding what a Worktree was last merged at
(defun doubles--git-read-tree (_ _)
  "Make the index that of the commit merged."
  (doubles-git-answer '(("ls-files" "-o" "--exclude-standard" "-z") . ""))
  (doubles-git-answer '(("diff-index") . ""))
  (doubles-git-answer '(("ls-files" "-v") . "H .gitignore\0H a.txt\0H new.txt\0"))
  (doubles-git-answer `(("ls-files" "-s")
                        . ,(concat (doubles--git-index "two")
                                   (format "100644 %s 0\tnew.txt\0" (doubles-git-id "new")))))
  "")

(defconst doubles-git-mergeable
  `((("status" "--porcelain" "-z" "--no-renames" "--untracked-files=all") . "")
    (("commit-tree" ,(doubles-git-id "present") "-m" "The files as they were"
      "-p" ,(doubles-git-id "base"))
     . ,(concat (doubles-git-id "theirs") "\n"))
    (("-c" "merge.renames=false" "merge-tree" "--write-tree" "--name-only"
      "--no-messages" "-z" ,(concat "--merge-base=" (doubles-git-id "base"))
      ,(doubles-git-id "project") ,(doubles-git-id "theirs"))
     . ,(concat (doubles-git-id "merged") "\0"))
    ,(doubles-git-names-row '("project" "merged") "a.txt" "new.txt")
    (("ls-tree" "-r" "-z" "--name-only" "--full-tree" ,(doubles-git-id "project"))
     . ".gitignore\0a.txt\0b.txt\0")
    (("ls-tree" "-r" "-z" "--name-only" "--full-tree" ,(doubles-git-id "merged"))
     . ".gitignore\0a.txt\0b.txt\0new.txt\0")
    (("config" "--type=bool" "core.ignorecase") 1 "" "")
    ,(doubles-git-commit-row #'ignore)
    ,(doubles-git-merge-row '("a.txt" "one\n" "two\n") '("new.txt" nil "n\n"))
    (("update-ref" "HEAD" ,(doubles-git-id "theirs") ,(doubles-git-id "base"))
     . doubles--git-merged)
    (("read-tree" "--reset" ,(doubles-git-id "theirs")) . doubles--git-read-tree)
    ,@doubles-git-changed)
  "The answers of Git where `doubles-git-changed' is merged into a Project that
has one commit more.")

; Git snapshots of a working tree, What a fast-forward keeps of the user's
(defun doubles-git-status-row (&rest entries)
  "A row that answers with ENTRIES what the user has not committed in the Project."
  `(("status" "--porcelain" "-z" "--no-renames" "--untracked-files=all")
    . ,(mapconcat (lambda (entry) (concat entry "\0")) entries "")))

; Git snapshots of a working tree, Merging only what changed since a commit the Worktree began with
(defun doubles-git-conflict-row (&rest files)
  "A row that has merging the trees find that FILES conflict."
  `(("-c" "merge.renames=false" "merge-tree")
    1 ,(mapconcat (lambda (name) (concat name "\0")) (cons (doubles-git-id "merged") files) "")
    ""))

; UI-120: The reply to a merge, case 3
(defconst doubles-git-no-name
  `((("commit-tree" ,(doubles-git-id "merged"))
     128 ""
     ,(concat "Author identity unknown\n\n*** Please tell me who you are.\n\nRun\n\n"
              "  git config --global user.email \"you@example.com\"\n"
              "  git config --global user.name \"Your Name\"\n\n"
              "to set your account's default identity.\n"
              "Omit --global to set the identity only in this repository.\n\n"
              "fatal: no email was given and auto-detection is disabled\n")))
  "The answers of Git where it has no name for the user.")

(defconst doubles-git-unborn
  `((("rev-parse" "-q" "--verify")
     . ,(lambda (folder arguments)
          (if (doubles--git-worktree-p folder)
              (doubles--git-checked-out folder arguments)
            (list 1 "" "")))))
  "The answers of Git where the Project has no commit.")

(defconst doubles-git-other-branch
  `((("symbolic-ref" "-q" "HEAD")
     . ,(lambda (folder arguments)
          (concat "refs/heads/"
                  (if (doubles--git-worktree-p folder)
                      "other\n"
                    (doubles--git-branch folder arguments))))))
  "The answers of Git where the Worktree is on the branch \"other\".")

; Test doubles in Emacs Lisp, What follows for our tests
(defun doubles-call-with-worktree (rows function &optional message)
  "Start a Conversation with MESSAGE that is answered, make the folders of its
Worktree, and call FUNCTION with its session_id, the Project, and the Worktree,
Git answered by ROWS, and where none of them answers, by `doubles-git-worktree'."
  (let* ((home (file-truename (file-name-as-directory (make-temp-file "doubles-" t))))
         (project (concat home "project/"))
         (emacs-as-harness-session-root (concat home "sessions/"))
         (emacs-as-harness-worktree-root (concat home "worktrees/"))
         (emacs-as-harness-providers nil)
         (emacs-as-harness-event-functions nil)
         ; Test doubles in Emacs Lisp, What follows for our tests
         (vc-git-program "doubles-no-git"))
    (unwind-protect
        (doubles-with-provider
            (list (json-serialize
                   '((choices . [((message (role . "assistant") (content . "Done")))]))))
          (make-directory project)
          (let ((session-id (cl-letf (((symbol-function 'read-string)
                                       (lambda (&rest _) (or message "Change it"))))
                              (emacs-as-harness--start-conversation project))))
            (doubles-run-until
             (lambda ()
               (eq 'waiting (plist-get (emacs-as-harness-conversation session-id) :status)))
             "the answer")
            (let* ((tree (file-name-as-directory
                          (emacs-as-harness--worktree-directory session-id project)))
                   (git-dir (concat project ".git/worktrees/project")))
              (make-directory tree t)
              (make-directory git-dir t)
              (write-region (format "gitdir: %s\n" git-dir) nil (concat tree ".git")
                            nil 'silent)
              (unwind-protect
                  (doubles-with-git (append rows doubles-git-worktree)
                    (funcall function session-id project tree))
                (mapc #'emacs-as-harness--stop
                      (mapcar #'cdr emacs-as-harness--conversations))))))
      (delete-directory home t))))

(defconst doubles--bwrap "/doubles/bwrap"
  "What stands for the path of bwrap.")

(defconst doubles--confined-names
  '("emacs-as-harness-try" "emacs-as-harness-command" "emacs-as-harness-filters")
  "The names the harness starts a confined program under.")

; IO-96: What the separate Emacs that tries an Extension can see, Format
(defconst doubles--first-options
  '("--unshare-all" "--die-with-parent" "--new-session" "--clearenv"
    "--proc" "/proc" "--dev" "/dev")
  "The options bwrap is given before any other.")

(defconst doubles--options
  '(("--unshare-all" . 0) ("--die-with-parent" . 0) ("--new-session" . 0)
    ("--clearenv" . 0) ("--proc" . 1) ("--dev" . 1) ("--tmpfs" . 1) ("--dir" . 1)
    ("--chdir" . 1) ("--ro-bind" . 2) ("--bind" . 2) ("--setenv" . 2))
  "The options of bwrap the double knows, each with the number of its arguments.")

(defun doubles--keep-folders ()
  "Keep where HOME and the Session storage root are now."
  (setq doubles--kept
        (delq nil (list (expand-file-name "~")
                        (and (fboundp 'emacs-as-harness--session-root)
                             (expand-file-name (emacs-as-harness--session-root)))))))

(defun doubles--options (arguments)
  "Split ARGUMENTS of bwrap into its options and the program with its own.
Fault where bwrap would refuse an option, or a path to bind."
  (unless (equal (seq-take arguments (length doubles--first-options)) doubles--first-options)
    (doubles--fault "doubles: bwrap's first options are not %s, in order, but %s"
                    (string-join doubles--first-options " ")
                    (string-join (seq-take arguments (length doubles--first-options)) " ")))
  (let ((rest arguments)
        (options nil)
        (file-name-handler-alist nil))
    (while (string-prefix-p "--" (or (car rest) ""))
      (let* ((option (car rest))
             (count (cdr (assoc option doubles--options))))
        (unless count
          (doubles--fault "doubles: bwrap does not know the option %s" option))
        (unless (< count (length rest))
          (doubles--fault "doubles: the option %s of bwrap has too few arguments" option))
        (when (member option '("--ro-bind" "--bind"))
          (let ((source (nth 1 rest)))
            (unless (file-exists-p source)
              (doubles--fault "doubles: bwrap cannot find the path it is to bind, %s" source))
            (dolist (folder doubles--kept)
              (when (file-in-directory-p folder source)
                (doubles--fault "doubles: %s is bound, which is or holds %s" source folder)))))
        (push (seq-take rest (1+ count)) options)
        (setq rest (nthcdr (1+ count) rest))))
    (doubles--check-chdir options)
    (cons (nreverse options) rest)))

(defun doubles--check-chdir (options)
  "Fault where a --chdir of OPTIONS is to a folder they do not make."
  (when-let* ((folder (cadr (assoc "--chdir" options))))
    (unless (seq-some
             (lambda (option)
               (pcase option
                 (`(,(or "--ro-bind" "--bind") ,_ ,inside)
                  (string-prefix-p (file-name-as-directory inside)
                                   (file-name-as-directory folder)))
                 (`(,(or "--tmpfs" "--dir" "--proc" "--dev") ,made) (equal made folder))))
             options)
      (doubles--fault "doubles: bwrap cannot chdir to %s, which nothing binds" folder))))

; IO-96: What the separate Emacs that tries an Extension can see, Format and Each field: file
(defun doubles--try-call (options program)
  "The run and the text of a try with OPTIONS that runs PROGRAM."
  (let* ((file-name-handler-alist nil)
         (inside (or (car (last program)) ""))
         (bound (seq-find (lambda (option)
                            (and (equal (car option) "--ro-bind")
                                 (equal (nth 2 option) inside)))
                          options)))
    (when (assoc "--bind" options)
      (doubles--fault "doubles: a try has a --bind, and is to write nothing outside"))
    (unless (and (equal (cadr (assoc "--chdir" options)) "/tmp")
                 (equal (file-name-directory inside) "/tmp/"))
      (doubles--fault "doubles: a try is not run in /tmp"))
    (unless bound
      (doubles--fault "doubles: a try has no text bound at %s" inside))
    (unless (and (= (length program) 7)
                 (equal (seq-take program 4)
                        (list (file-truename
                               (expand-file-name invocation-name invocation-directory))
                              "-Q" "--batch" "-l"))
                 (equal (file-name-nondirectory (nth 4 program)) "emacs-as-harness-try.el")
                 (file-exists-p (nth 4 program))
                 (equal (nth 5 program) "-l"))
      (doubles--fault "doubles: a try runs %S, not Emacs with the harness and the text"
                      program))
    (list (list 'try (file-name-base inside))
          (with-temp-buffer
            (let ((coding-system-for-read 'utf-8-unix)
                  (format-alist nil))
              (insert-file-contents (nth 1 bound)))
            (buffer-string)))))

(defun doubles--program-state (process key)
  (plist-get (process-get process 'doubles-program) key))

(defun doubles--program-put (process key value)
  (process-put process 'doubles-program
               (plist-put (process-get process 'doubles-program) key value)))

(defun doubles--start (real arguments)
  "Stand in for `make-process' with ARGUMENTS, REAL starting any other program."
  (let ((name (plist-get arguments :name)))
    (if (not (member name doubles--confined-names))
        (apply real arguments)
      (let ((command (plist-get arguments :command)))
        (unless (and (equal (nth 1 command) "-c")
                     (equal (nth 2 command) (bound-and-true-p emacs-as-harness--try-shell))
                     (equal (nth 3 command) "sh"))
          (doubles--fault "doubles: %s is not started through emacs-as-harness--try-shell" name))
        (unless (equal (nth 4 command) doubles--bwrap)
          (doubles--fault "doubles: %s runs %s, and not bwrap" name (nth 4 command)))
        (when process-environment
          (doubles--fault "doubles: %s is started with an environment" name))
        (pcase-let*
            ((`(,options . ,program) (doubles--options (nthcdr 5 command)))
             (`(,run ,text)
              (if (equal name "emacs-as-harness-try")
                  (doubles--try-call options program)
                (let ((text (and (= (length program) 3)
                                 (equal (seq-take program 2) '("sh" "-c"))
                                 (nth 2 program))))
                  (list (or text program) text))))
             (row (assoc run doubles--program-rows)))
          (unless row
            (doubles--fault "doubles: no row answers the program %S" run))
          (let ((process (make-pipe-process :name name :buffer nil :noquery t :coding 'binary)))
            (set-process-filter process (plist-get arguments :filter))
            (set-process-sentinel process (plist-get arguments :sentinel))
            (process-put process 'doubles-program
                         (list :status 'run :code 0 :steps (cdr row) :input ""
                               :text text :options (apply #'append options)))
            (push process doubles--programs)
            process))))))

(defun doubles--ended (process status code event)
  "End the program PROCESS with STATUS and CODE, and tell its sentinel EVENT."
  (when (eq (doubles--program-state process :status) 'run)
    (doubles--program-put process :status status)
    (doubles--program-put process :code code)
    (unless (doubles--program-state process :begun)
      (setq doubles--fault
            (or doubles--fault
                (format "doubles: a program is stopped, its input never closed: %s"
                        (process-name process)))))
    (save-match-data
      (funcall (process-sentinel process) process event))))

(defun doubles--exit (process code)
  (doubles--ended process 'exit code
                  (if (eql code 0)
                      "finished\n"
                    (format "exited abnormally with code %d\n" code))))

(defun doubles--refuse-more (process step)
  "Fault where PROCESS has steps after STEP, which none follows."
  (when-let* ((more (doubles--program-state process :steps)))
    (doubles--fault "doubles: a program has steps after %S: %S" step more)))

; Test doubles in Emacs Lisp, A program with a filter and a sentinel
(defun doubles--step (process)
  "Give what the program PROCESS does next, up to the next wait or its end."
  (let (step)
    (while (and (eq (doubles--program-state process :status) 'run)
                (stringp (setq step (car (doubles--program-state process :steps)))))
      (doubles--program-put process :steps (cdr (doubles--program-state process :steps)))
      (save-match-data
        (funcall (process-filter process) process (encode-coding-string step 'utf-8-unix))))
    (when (eq (doubles--program-state process :status) 'run)
      (doubles--program-put process :steps (cdr (doubles--program-state process :steps)))
      (pcase step
        ('nil (doubles--exit process 0))
        ('hold (doubles--refuse-more process step))
        ((pred numberp) (run-at-time step nil #'doubles--step process))
        (`(exit ,code)
         (doubles--refuse-more process step)
         (doubles--exit process code))
        (_ (doubles--fault "doubles: a program has the step %S" step))))))

(defun doubles--begin (process)
  "Take up the steps of PROCESS, whose input is closed."
  (unless (doubles--program-state process :begun)
    (doubles--program-put process :begun t)
    (let ((steps (doubles--program-state process :steps)))
      (when (functionp steps)
        (doubles--program-put
         process :steps
         (condition-case failure
             (funcall steps (list :input (doubles--program-state process :input)
                                  :text (doubles--program-state process :text)
                                  :options (doubles--program-state process :options)))
           (error (ignore-errors
                    (doubles--fault "doubles: the row of a program failed: %s"
                                    (error-message-string failure)))
                  '((exit 1)))))))
    (run-at-time 0 nil #'doubles--step process)))

(defun doubles--call-with-programs (rows function)
  "Call FUNCTION, the programs the harness confines answered by ROWS."
  (let* ((doubles--program-rows rows)
         (doubles--programs nil)
         (doubles--kept nil)
         (doubles--fault nil)
         (start (symbol-function 'make-process))
         (status (symbol-function 'process-status))
         (code (symbol-function 'process-exit-status))
         (send (symbol-function 'process-send-string))
         (eof (symbol-function 'process-send-eof))
         (kill (symbol-function 'kill-process))
         (delete (symbol-function 'delete-process))
         (find (symbol-function 'executable-find))
         (ours (lambda (process)
                 (and (processp process) (process-get process 'doubles-program))))
         (running (lambda (process)
                    (unless (eq (doubles--program-state process :status) 'run)
                      (error "Process %s not running" (process-name process))))))
    (doubles--keep-folders)
    (prog1
        (condition-case failure
            (cl-letf
                (((symbol-function 'make-process)
                  (lambda (&rest arguments) (doubles--start start arguments)))
                 ((symbol-function 'process-status)
                  (lambda (process)
                    (if (funcall ours process)
                        (doubles--program-state process :status)
                      (funcall status process))))
                 ((symbol-function 'process-exit-status)
                  (lambda (process)
                    (if (funcall ours process)
                        (doubles--program-state process :code)
                      (funcall code process))))
                 ((symbol-function 'process-send-string)
                  (lambda (process text)
                    (if (not (funcall ours process))
                        (funcall send process text)
                      (funcall running process)
                      (doubles--program-put
                       process :input
                       (concat (doubles--program-state process :input) text)))))
                 ((symbol-function 'process-send-eof)
                  (lambda (&optional process)
                    (if (not (funcall ours process))
                        (funcall eof process)
                      (funcall running process)
                      (doubles--begin process)
                      process)))
                 ((symbol-function 'kill-process)
                  (lambda (&optional process current-group)
                    (if (not (funcall ours process))
                        (funcall kill process current-group)
                      (funcall running process)
                      (run-at-time 0 nil #'doubles--ended process 'signal 9 "killed\n")
                      process)))
                 ((symbol-function 'delete-process)
                  (lambda (&optional process)
                    (when (funcall ours process)
                      (doubles--ended process 'signal 9 "killed\n")
                      (set-process-sentinel process #'ignore))
                    (funcall delete process)))
                 ((symbol-function 'executable-find)
                  (lambda (program &rest arguments)
                    (if (not (equal program "bwrap"))
                        (apply find program arguments)
                      (doubles--keep-folders)
                      doubles--bwrap))))
              (let ((ended nil))
                (unwind-protect
                    (prog1 (funcall function)
                      (setq ended t))
                  (dolist (process (reverse doubles--programs))
                    (when (and ended (eq (doubles--program-state process :status) 'run))
                      (setq doubles--fault
                            (or doubles--fault
                                (format "doubles: a program still runs as the block ends%s: %s"
                                        (if (doubles--program-state process :begun)
                                            ""
                                          ", its input never closed")
                                        (process-name process)))))
                    (delete-process process)))))
          (error (doubles--signal failure)))
      (when doubles--fault
        (error "%s" doubles--fault)))))

(defmacro doubles-with-programs (rows &rest body)
  "Run BODY on the double clock, where a program the harness confines is a double
that answers by ROWS.  A row is (RUN . STEPS).  RUN is the whole text of a
command, or (try NAME).  STEPS begin once the input is closed: a text is one
read, a number is that many seconds that pass, and `hold' goes on until the
program is stopped.  (exit CODE) ends it, and with neither it ends with 0.
STEPS may be a function that gives them, from a plist of the call's :input,
:text, and :options.  Any other program is started for real."
  (declare (indent 1) (debug t))
  `(doubles-with-clock
     (doubles--call-with-programs ,rows (lambda () ,@body))))

; IO-96: What the separate Emacs that tries an Extension can see, the paragraph on the writer
(cl-defun doubles-try-row (name &key text error changed defined (provided (not error)))
  "The row of a try of the Extension NAME that says ERROR, CHANGED, DEFINED, and
PROVIDED, under the word the harness sent it.  With TEXT, the try is of it."
  (cons (list 'try name)
        (lambda (call)
          (when (and text (not (equal text (plist-get call :text))))
            (doubles--fault "doubles: the try of %s is of %S, not of %S"
                            name (plist-get call :text) text))
          (let ((word (car (split-string (plist-get call :input) "\n"))))
            (list (concat "\n" word "loading\n")
                  (concat "\n" word
                          (decode-coding-string
                           (json-serialize
                            (list :error (or error :null)
                                  :provided (if provided t :false)
                                  :changed (vconcat changed)
                                  :defined (vconcat defined)))
                           'utf-8)
                          "\n"))))))

(provide 'doubles)
