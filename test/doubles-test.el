;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'test-home)
(require 'doubles)
(require 'emacs-as-harness)

(defconst doubles-test--response
  (list (concat "HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\n\r\n"
                "data: {\"choices\":[{\"delta\":{\"content\":\"one \"}}]}\n\n")
        (concat "data: {\"choices\":[{\"delta\":{\"content\":\"two\"},\"finish_reason\":\"stop\"}]}\n\n"
                "data: [DONE]\n\n"))
  "A response in pieces, as the two parts it comes in")

(defun doubles-test--ask (move)
  "Ask for a response in pieces with a time limit of 5 seconds, and call MOVE with
the connection, open. Give how the request ended, and the text that came."
  (let ((pieces (emacs-as-harness--piece-reader))
        (got nil))
    (doubles-with-clock
      (doubles-with-connections
        (emacs-as-harness--http-request
         doubles-address "/chat/completions" "{}" 5
         (lambda (outcome) (setq got (list outcome (car (funcall pieces 'text)))))
         nil nil pieces)
        (let ((connection (car (doubles-connections))))
          (doubles-open connection)
          (funcall move connection))
        (doubles-advance 0)))
    got))

; Test doubles in Emacs Lisp, An answer over HTTP, in pieces
(deftest doubles-give-a-response-whole ()
  (assert-equal '(whole "one two")
                (doubles-test--ask
                 (lambda (connection)
                   (dolist (part doubles-test--response)
                     (doubles-output connection part))
                   (doubles-end connection)))))

; Test doubles in Emacs Lisp, An answer over HTTP, in pieces
(deftest doubles-cut-a-response-off-before-its-end ()
  (assert-equal '(cut-off "one ")
                (doubles-test--ask
                 (lambda (connection)
                   (doubles-output connection (car doubles-test--response))
                   (doubles-end connection)))))

; Test doubles in Emacs Lisp, An answer over HTTP, in pieces
(deftest doubles-let-the-time-limit-pass-with-nothing ()
  (assert-equal '(late nil)
                (doubles-test--ask (lambda (_) (doubles-advance 6)))))

; Test doubles in Emacs Lisp, Four fakes, tried on the harness's code
(deftest doubles-answer-a-second-request-with-the-second-response ()
  (doubles-with-provider '("first" "second")
    (let ((got nil))
      (dolist (body '("one" "two"))
        (emacs-as-harness--http-request
         doubles-address "/chat/completions" body 5
         (lambda (outcome) (push outcome got)))
        (let ((before (length got)))
          (doubles-run-until (lambda () (< before (length got))) "the response")))
      (assert-equal '("first" "second") (reverse got))
      (assert-equal '("one" "two") (doubles-requests)))))

(defun doubles-test--connect ()
  "A connection to the address of the block"
  (make-network-process :name "doubles-test" :host "127.0.0.1" :service 1 :nowait t
                        :filter #'ignore :sentinel #'ignore))

(defun doubles-test--told (function)
  "What the error FUNCTION signals says, or nil where it signals none"
  (condition-case failure
      (progn (funcall function) nil)
    (error (format "%S" failure))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-take-a-body-by-its-length ()
  (dolist (head '("Content-Length: 1\r\n" "Content-Length: 3\r\n" ""))
    (assert-equal t (and (string-search
                          "Content-Length"
                          (or (doubles-test--told
                               (lambda ()
                                 (doubles-with-connections
                                   (let ((process (doubles-test--connect)))
                                     (doubles-open process)
                                     (process-send-string
                                      process (concat "POST /v1 HTTP/1.1\r\n" head "\r\n{}"))))))
                              ""))
                         t)
                  head)))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-leave-a-connection-open-after-the-answer ()
  (doubles-with-connections
    (let ((process (doubles-test--connect)))
      (doubles-open process)
      (doubles-answer process "{}")
      (assert-equal 'open (process-status process)))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-wait-no-longer-than-asked ()
  (doubles-with-clock
    (let ((began (float-time)))
      (assert-equal t (and (doubles-test--told
                            (lambda () (doubles-run-until #'ignore "nothing" 5)))
                           t))
      (assert-equal 5 (round (- (float-time) began))))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-move-the-clock-no-faster-than-time-while-a-program-runs ()
  (let ((program (start-process "doubles-test" nil "sleep" "5")))
    (unwind-protect
        (doubles-with-clock
          (let ((began (float-time))
                (real (current-time)))
            (doubles-run-until (lambda () (<= 0.4 (float-time (time-since real)))) "0.4 seconds")
            (assert-equal t (< (- (float-time) began) 0.6))))
      (delete-process program))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-cancel-a-timer-from-outside-the-block ()
  (let ((timer (run-at-time 100 nil #'ignore)))
    (unwind-protect
        (progn
          (doubles-with-clock (cancel-timer timer))
          (assert-equal nil (memq timer timer-list)))
      (cancel-timer timer))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-give-back-a-timer-with-the-time-it-has-left ()
  (let (timer)
    (unwind-protect
        (progn
          (doubles-with-clock
            (setq timer (run-at-time 100 nil #'ignore))
            (doubles-advance 60))
          (assert-equal t (and (memq timer timer-list) t))
          (assert-equal 40 (round (float-time (time-subtract (timer--time timer) nil)))))
      (cancel-timer timer))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-keep-their-own-timers-in-the-block ()
  (let ((timers (copy-sequence timer-list)))
    (doubles-test--told (lambda ()
                          (doubles-with-provider '("")
                            (doubles-test--connect)
                            (error "Failed"))))
    (assert-equal nil (seq-difference timer-list timers #'eq))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-stop-a-timer-that-sets-itself-for-ever ()
  (assert-equal t (and (doubles-test--told
                        (lambda ()
                          (doubles-with-clock
                            (letrec ((again (lambda () (run-at-time 0 nil again))))
                              (funcall again)
                              (doubles-advance 1)))))
                       t)))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-tell-another-address-where-the-block-fails ()
  (let ((told (doubles-test--told
               (lambda ()
                 (doubles-with-connections
                   (ignore-errors
                     (make-network-process :name "doubles-test" :host "127.0.0.1" :service 2))
                   (assert-equal 1 2 "the block's own failure"))))))
    (assert-equal '(t t) (list (and (string-search "127.0.0.1:2" told) t)
                               (and (string-search "the block's own failure" told) t)))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-send-nothing-over-a-closed-connection ()
  (doubles-with-connections
    (let ((process (doubles-test--connect)))
      (doubles-open process)
      (doubles-end process)
      (assert-equal t (and (string-search
                            "not running"
                            (or (doubles-test--told
                                 (lambda () (process-send-string process "GET / HTTP/1.1\r\n\r\n")))
                                ""))
                           t)))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-start-a-conversation-in-a-line-or-two ()
  (doubles-with-provider
      '("{\"choices\":[{\"message\":{\"role\":\"assistant\",\"content\":\"Done\"}}]}")
    (let ((id (doubles-start-conversation)))
      (doubles-run-until
       (lambda () (eq 'waiting (plist-get (emacs-as-harness-conversation id) :status)))
       "the answer")
      (assert-equal 1 (length (doubles-requests))))))
