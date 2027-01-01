;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'url-parse)
(require 'seq)
(require 'e-unit)

(defvar emacs-as-harness-provider-endpoint)
(defvar emacs-as-harness-model)
(defvar emacs-as-harness-session-root)
(defvar emacs-as-harness--conversations)
(defvar emacs-as-harness--context-lengths)
(defvar emacs-as-harness--requests)
(defvar emacs-as-harness--writing)
(defvar emacs-as-harness--writing-timer)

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
          (unless (memq (timer--function timer) '(doubles-open doubles--give))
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
                  (not (process-get process 'doubles))))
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
    (let ((process (make-pipe-process :name (plist-get args :name) :noquery t)))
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

(provide 'doubles)
