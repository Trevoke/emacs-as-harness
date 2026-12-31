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
