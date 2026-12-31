;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'url-parse)
(require 'e-unit)

; Test doubles in Emacs Lisp, Four fakes, tried on the harness's code
(defvar doubles--ahead nil
  "Seconds the clock of the block is ahead, or nil outside `doubles-with-clock'.")

(defvar doubles-address "http://127.0.0.1:1/v1"
  "The one address a block of connections takes a connection to.")

(defconst doubles--list
  "{\"object\": \"list\", \"data\": [{\"id\": \"test-model\", \"object\": \"model\", \"context_length\": 524288}]}")

(defvar doubles--processes nil "The connections made in the block, newest first.")
(defvar doubles--sent nil "Each request sent, with its connection, newest first.")
(defvar doubles--responses nil "The bodies the provider has yet to give.")
(defvar doubles--refused nil "The other address a connection was asked to.")

(defun doubles--call-with-clock (function)
  "Call FUNCTION, no timer but its own, run by `doubles-advance'.
A timer still set as FUNCTION ends is given to Emacs, to be seen there."
  (if doubles--ahead
      (funcall function)
    (let ((left nil))
      (unwind-protect
          (let ((timer-list nil)
                (doubles--ahead 0)
                (float (symbol-function 'float-time))
                (set (symbol-function 'timer-set-time)))
            (cl-letf (((symbol-function 'float-time)
                       (lambda (&optional time)
                         (if time
                             (funcall float time)
                           (+ (funcall float) doubles--ahead))))
                      ((symbol-function 'timer-set-time)
                       (lambda (timer time &optional delta)
                         (funcall set timer (time-add time doubles--ahead) delta))))
              (unwind-protect
                  (funcall function)
                (setq left timer-list))))
        (mapc #'timer-activate left)))))

(defmacro doubles-with-clock (&rest body)
  "Run BODY on a clock that `doubles-advance' moves."
  (declare (indent 0) (debug t))
  `(doubles--call-with-clock (lambda () ,@body)))

(defun doubles-advance (seconds)
  "Let SECONDS pass, and run each timer that comes due, in order."
  (unless doubles--ahead
    (error "doubles: no clock to advance outside `doubles-with-clock'"))
  (let ((end (+ doubles--ahead seconds))
        timer)
    (while (and (setq timer (car timer-list))
                (not (time-less-p (time-add nil end) (timer--time timer))))
      (setq doubles--ahead
            (max doubles--ahead
                 (float-time (time-subtract (timer--time timer) nil))))
      (timer-event-handler timer))
    (setq doubles--ahead end)))

(defun doubles--program-p ()
  "Whether a program that is no double is there."
  (cl-some (lambda (process) (eq (process-type process) 'real)) (process-list)))

(defun doubles-run-until (function what)
  "Advance the clock until FUNCTION gives non-nil, and give what it gave.
After 60 seconds of that clock, fail, naming WHAT was waited for. While a
program is there, each step of the clock takes as long in real time."
  (let ((left 3000)
        value)
    (while (not (setq value (funcall function)))
      (when (= left 0)
        (signal 'e-unit-assertion-error
                (list :message (format "waited 60 seconds for %s" what))))
      (setq left (1- left))
      (when (doubles--program-p)
        (accept-process-output nil 0.02))
      (doubles-advance 0.02))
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

(defun doubles--connect (&rest args)
  "Stand in for `make-network-process'."
  (let ((address (url-generic-parse-url doubles-address))
        (host (plist-get args :host))
        (port (plist-get args :service)))
    (unless (and (equal host (url-host address)) (equal port (url-port address)))
      (setq doubles--refused
            (format "doubles: a connection to %s:%s, and the block names %s"
                    host port doubles-address))
      (error "%s" doubles--refused))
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
  "Give the response with BODY over PROCESS, and close the connection."
  (doubles-output process
                  (format (concat "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\n"
                                  "Content-Length: %d\r\n\r\n%s")
                          (string-bytes body) body))
  (doubles-end process))

; IO-118: OpenAI-style raw API list of models, Format
(defun doubles--list-request-p (request)
  (string-match-p "\\`GET [^ ]*/models " request))

(defun doubles--send (process text)
  "Keep TEXT, a request sent over PROCESS, and have the provider answer it."
  (let ((request (decode-coding-string (encode-coding-string text 'binary) 'utf-8-unix)))
    (push (cons process request) doubles--sent)
    (when doubles--responses
      (run-at-time 0 nil #'doubles-answer process
                   (cond ((doubles--list-request-p request) doubles--list)
                         ((cdr doubles--responses) (pop doubles--responses))
                         (t (car doubles--responses)))))))

(defun doubles--call-with-connections (responses function)
  "Call FUNCTION, no connection opened but a double, which the provider of
RESPONSES answers where there are any."
  (let* ((doubles--processes nil)
         (doubles--sent nil)
         (doubles--responses responses)
         (doubles--refused nil)
         (status (symbol-function 'process-status))
         (exit (symbol-function 'process-exit-status))
         (peer (symbol-function 'gnutls-peer-status))
         (send (symbol-function 'process-send-string))
         (delete (symbol-function 'delete-process))
         (ours (lambda (process) (and (processp process) (process-get process 'doubles)))))
    (unwind-protect
        (prog1 (cl-letf (((symbol-function 'make-network-process) #'doubles--connect)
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
                 (funcall function))
          (when doubles--refused
            (error "%s" doubles--refused)))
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
next of RESPONSES, and the last again once they are used up."
  (declare (indent 1) (debug t))
  `(let ((bodies ,responses))
     (doubles-with-clock
       (doubles--call-with-connections bodies (lambda () ,@body)))))

(defun doubles-requests ()
  "The body of each request so far, in order."
  (cl-loop for (_ . request) in (reverse doubles--sent)
           unless (doubles--list-request-p request)
           collect (substring request (+ 4 (string-search "\r\n\r\n" request)))))

(defun doubles-lists ()
  "Each request for the list of models so far, in order, as (:head TEXT
:shared BOOL), shared where its connection carried another request too."
  (cl-loop for (process . request) in (reverse doubles--sent)
           when (doubles--list-request-p request)
           collect (list :head request
                         :shared (< 1 (cl-count process doubles--sent :key #'car)))))

(provide 'doubles)
