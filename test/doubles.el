;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'url-parse)
(require 'e-unit)

(defvar emacs-as-harness-provider-endpoint)
(defvar emacs-as-harness-model)
(defvar emacs-as-harness-session-root)
(defvar emacs-as-harness--conversations)
(defvar emacs-as-harness--context-lengths)

; Test doubles in Emacs Lisp, Four fakes, tried on the harness's code
(defvar doubles-clock-ahead nil
  "Seconds the clock of the block is ahead, or nil outside `doubles-with-clock'.")

(defvar doubles-address "http://127.0.0.1:1/v1"
  "The one address a block of connections takes a connection to.")

(defconst doubles--list
  "{\"object\": \"list\", \"data\": [{\"id\": \"test-model\", \"object\": \"model\", \"context_length\": 524288}]}")

(defvar doubles--processes nil "The connections made in the block, newest first.")
(defvar doubles--sent nil
  "Each request sent, newest first, as its connection, whether it asks for the
list of models, and its body.")
(defvar doubles--responses nil "The bodies the provider has yet to give.")
(defvar doubles--fault nil "What the harness did that the block is to tell.")
(defvar doubles--directories nil "The folders made in the block.")

(defun doubles--call-with-clock (function)
  "Call FUNCTION, no timer but its own, run by `doubles-advance'.
A timer it cancels is cancelled outside too.  A timer still set as it ends, the
provider's own apart, is given to Emacs, due as long from then as it was."
  (if doubles-clock-ahead
      (funcall function)
    (let ((float (symbol-function 'float-time))
          (set (symbol-function 'timer-set-time))
          (cancel (symbol-function 'cancel-timer))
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
                         (push timer cancelled)
                         (funcall cancel timer))))
              (unwind-protect
                  (funcall function)
                (setq left timer-list
                      ahead doubles-clock-ahead))))
        (mapc #'cancel-timer cancelled)
        (dolist (timer left)
          (unless (memq (timer--function timer) '(doubles-open doubles-answer))
            (cancel-timer timer)
            (timer-set-time timer (time-subtract (timer--time timer) ahead)
                            (timer--repeat-delay timer))
            (timer-activate timer)))))))

(defmacro doubles-with-clock (&rest body)
  "Run BODY on a clock that `doubles-advance' moves."
  (declare (indent 0) (debug t))
  `(doubles--call-with-clock (lambda () ,@body)))

(defun doubles-advance (seconds)
  "Let SECONDS pass, and run each timer that comes due, in order."
  (unless doubles-clock-ahead
    (error "doubles: no clock to advance outside `doubles-with-clock'"))
  (let ((end (+ doubles-clock-ahead seconds))
        (ran 0)
        timer)
    (while (and (setq timer (car timer-list))
                (not (time-less-p (time-add nil end) (timer--time timer))))
      (when (< 10000 (setq ran (1+ ran)))
        (setq timer-list nil)
        (error "doubles: over 10000 timers run in one advance, the last %S"
               (timer--function timer)))
      (setq doubles-clock-ahead
            (max doubles-clock-ahead
                 (float-time (time-subtract (timer--time timer) nil))))
      (timer-event-handler timer))
    (setq doubles-clock-ahead end)))

(defun doubles--program-p ()
  "Whether a program that is no double is there."
  (cl-some (lambda (process) (eq (process-type process) 'real)) (process-list)))

(defun doubles-run-until (function what &optional seconds)
  "Advance the clock until FUNCTION gives non-nil, and give what it gave.
After SECONDS of that clock, 60 unless given, fail, naming WHAT was waited for.
While a program is there, the clock is not advanced: it goes as time does."
  (let ((deadline (+ (float-time) (or seconds 60)))
        value)
    (while (not (setq value (funcall function)))
      (unless (< (float-time) deadline)
        (signal 'e-unit-assertion-error
                (list :message (format "waited %s seconds for %s" (or seconds 60) what))))
      ; Test doubles in Emacs Lisp, The doubles, tried on the suite
      (if (doubles--program-p)
          (progn (accept-process-output nil 0.02)
                 (doubles-advance 0))
        (doubles-advance 0.02)))
    value))

(defun doubles--status (process)
  (plist-get (process-get process 'doubles) :status))

(defun doubles--turn (process status event)
  (process-put process 'doubles (list :status status))
  (funcall (process-sentinel process) process event))

(defun doubles-open (process)
  "Let the connection PROCESS open."
  (when (eq (doubles--status process) 'connect)
    (doubles--turn process 'open "open\n")))

(defun doubles-output (process text)
  "Give TEXT to the filter of PROCESS, as one read."
  (when (eq (doubles--status process) 'open)
    (funcall (process-filter process) process (encode-coding-string text 'utf-8))))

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
    (let ((process (make-pipe-process :name (plist-get args :name) :noquery t
                                      :coding (plist-get args :coding))))
      (set-process-plist process (append (list 'doubles (list :status 'connect))
                                         (plist-get args :plist)))
      (set-process-filter process (plist-get args :filter))
      (set-process-sentinel process (plist-get args :sentinel))
      (push process doubles--processes)
      (when doubles--responses
        (run-at-time 0 nil #'doubles-open process))
      process)))

(defun doubles-answer (process body)
  "Give the response with BODY over PROCESS, and leave the connection open."
  (doubles-output process
                  (format (concat "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\n"
                                  "Content-Length: %d\r\n\r\n%s")
                          (string-bytes body) body)))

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
                     (string-to-number (match-string 1 head))))
         (list (and (doubles--list-request-p head) t)))
    ; Test doubles in Emacs Lisp, The doubles, tried on the suite
    (unless (if given
                (= given (length body))
              (and (equal body "") (string-prefix-p "GET " head)))
      (doubles--fault "doubles: a request with Content-Length %s and %d bytes of body"
                      given (length body)))
    (push (list process list (decode-coding-string body 'utf-8-unix)) doubles--sent)
    (when doubles--responses
      (run-at-time 0 nil #'doubles-answer process
                   (cond (list doubles--list)
                         ((cdr doubles--responses) (pop doubles--responses))
                         (t (car doubles--responses)))))))

(defun doubles--signal (failure)
  "Signal FAILURE, the fault of the block told with it where there is one."
  (cond ((not doubles--fault)
         (signal (car failure) (cdr failure)))
        ((eq (car failure) 'e-unit-assertion-error)
         (let ((data (copy-sequence (cdr failure))))
           (signal (car failure)
                   (plist-put data :message (concat doubles--fault "; and "
                                                    (plist-get data :message))))))
        (t (error "%s; and %s" doubles--fault (error-message-string failure)))))

(defun doubles--clear ()
  "Stop the Conversations of the folders made in the block, and delete them."
  (when doubles--directories
    (mapc #'emacs-as-harness--stop (mapcar #'cdr emacs-as-harness--conversations))
    (dolist (directory doubles--directories)
      (delete-directory directory t))))

(defun doubles--call-with-connections (responses function)
  "Call FUNCTION, no connection opened but a double, which the provider of
RESPONSES answers where there are any."
  (let* ((doubles--processes nil)
         (doubles--sent nil)
         (doubles--responses responses)
         (doubles--fault nil)
         (doubles--directories nil)
         (status (symbol-function 'process-status))
         (exit (symbol-function 'process-exit-status))
         (peer (symbol-function 'gnutls-peer-status))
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
                          ((symbol-function 'process-exit-status)
                           (lambda (process)
                             (if (funcall ours process) 0 (funcall exit process))))
                          ((symbol-function 'gnutls-peer-status)
                           (lambda (process)
                             (unless (funcall ours process) (funcall peer process))))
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
                    (doubles--clear)))
              (error (doubles--signal failure)))
          (when doubles--fault
            (error "%s" doubles--fault)))
      ; Test doubles in Emacs Lisp, A program with a filter and a sentinel
      (dolist (process doubles--processes)
        (set-process-sentinel process #'ignore)
        (funcall delete process)))))

(defmacro doubles-with-connections (&rest body)
  "Run BODY, where a connection is a double that BODY moves."
  (declare (indent 0) (debug t))
  `(doubles--call-with-connections nil (lambda () ,@body)))

(defmacro doubles-with-provider (responses &rest body)
  "Run BODY on the double clock, where the provider answers each request with the
next of RESPONSES, and the last again once they are used up.  The harness is set
to ask it, and starts with no Conversation."
  (declare (indent 1) (debug t))
  `(let ((bodies ,responses)
         (emacs-as-harness-provider-endpoint doubles-address)
         (emacs-as-harness-model "test-model")
         (emacs-as-harness--conversations nil)
         (emacs-as-harness--context-lengths nil))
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

(defun doubles-requests ()
  "The body of each request so far, in order."
  (cl-loop for (_ list body) in (reverse doubles--sent)
           unless list collect body))

(defun doubles-lists ()
  "For each request for the list of models so far, in order, whether its
connection carried another request too."
  (cl-loop for (process list) in (reverse doubles--sent)
           when list
           collect (< 1 (cl-count process doubles--sent :key #'car))))

(provide 'doubles)
