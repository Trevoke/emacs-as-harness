;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'test-home)
(require 'doubles)
(require 'emacs-as-harness)

(defun doubles-test--connect ()
  "A connection to the address of the block"
  (make-network-process :name "doubles-test" :host "127.0.0.1" :service 1 :nowait t
                        :filter #'ignore :sentinel #'ignore))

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

; Test doubles in Emacs Lisp, The clock
; Emacs Lisp HTTP and JSON interfaces, What ends a function that takes too long
(deftest doubles-stop-a-time-limit-while-it-is-suspended ()
  (let ((passed nil))
    (doubles-with-clock
      (assert-equal 'ended
                    (with-timeout (1 'ended)
                      (doubles-advance 0.7)
                      (let ((stopped (with-timeout-suspend)))
                        (doubles-advance 5)
                        (with-timeout-unsuspend stopped))
                      (doubles-advance 0.2)
                      (push 'before passed)
                      (doubles-advance 0.2)
                      (push 'after passed))
                    "the limit ends what it was set around"))
    (assert-equal '(before) passed "it ends 0.3 seconds after it goes on, not before")))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-look-between-a-timer-and-the-one-it-sets ()
  (doubles-with-clock
    (let ((ran nil))
      (run-at-time 0 nil (lambda ()
                           (push 'first ran)
                           (run-at-time 0 nil (lambda () (push 'second ran)))))
      (assert-equal '(first)
                    (doubles-run-until (lambda () (copy-sequence ran)) "the first timer")
                    "the one it set has not run")
      (doubles-run-until (lambda () (memq 'second ran)) "the second timer")
      (assert-equal '(second first) ran))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-wait-for-what-a-program-leaves-open ()
  (doubles-with-clock
    (let* ((open 2)
           (end (lambda (&rest _) (cl-decf open)))
           (errors (make-pipe-process :name "doubles-test-errors" :filter #'ignore
                                      :sentinel end)))
      (unwind-protect
          (progn
            (make-process :name "doubles-test" :connection-type 'pipe :stderr errors
                          :command '("sh" "-c" "sleep 0.2 >/dev/null </dev/null & exit 0")
                          :sentinel end)
            (doubles-run-until (lambda () (zerop open)) "both ends")
            (assert-equal 0 doubles-clock-ahead "the clock is not moved on meanwhile"))
        (delete-process errors)))))

; Test doubles in Emacs Lisp, Four fakes, tried on the harness's code
(deftest doubles-never-set-the-clock-back ()
  (doubles-with-clock
    (run-at-time 1 nil (lambda () (cl-incf doubles-clock-ahead 10)))
    (doubles-advance 2)
    (assert-equal 11 (round doubles-clock-ahead) "where a timer moved it on, it stays")))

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
          (let ((real (current-time)))
            (doubles-run-until (lambda () (<= 0.4 (float-time (time-since real)))) "0.4 seconds")
            (assert-equal 0 doubles-clock-ahead)))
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

(defun doubles-test--given (response &optional seconds)
  "How a request that a double answers with RESPONSE ends, with a time limit of
SECONDS, 5 unless given, and the text that came in pieces."
  (let ((pieces (emacs-as-harness--piece-reader))
        (got nil))
    (doubles-with-provider (list response)
      (emacs-as-harness--http-request
       doubles-address "/chat/completions" "{}" (or seconds 5)
       (lambda (outcome) (setq got (list outcome (car (funcall pieces 'text)))))
       nil nil pieces)
      (doubles-run-until (lambda () got) "the end of the request"))
    got))

; Test doubles in Emacs Lisp, An answer over HTTP, in pieces
(deftest doubles-give-a-response-in-parts-and-close ()
  (assert-equal '(whole "one two") (doubles-test--given doubles-test--response))
  (assert-equal '(cut-off "one ")
                (doubles-test--given (list (car doubles-test--response))))
  (assert-equal '(unreadable nil) (doubles-test--given ())))

; Test doubles in Emacs Lisp, An answer over HTTP, in pieces
(deftest doubles-hold-a-response-open ()
  (assert-equal '(late "one ")
                (doubles-test--given (list (car doubles-test--response) 'hold))))

; Test doubles in Emacs Lisp, An answer over HTTP, in pieces
(deftest doubles-let-seconds-pass-within-a-response ()
  (pcase-let ((`(,one ,two) doubles-test--response))
    (assert-equal '(whole "one two")
                  (doubles-test--given (list one 4 ": a\n\n" 4 two)))
    (assert-equal '(late "one ") (doubles-test--given (list one 6 two)))))

; Test doubles in Emacs Lisp, An answer over HTTP, in pieces
(deftest doubles-keep-what-is-left-with-its-connection ()
  (let ((waiting (lambda ()
                   (seq-filter (lambda (timer) (eq (timer--function timer) 'doubles--give))
                               timer-list)))
        (printed nil))
    (doubles-with-provider '(("one" 10 "left over" hold))
      (let ((stop (emacs-as-harness--http-request
                   doubles-address "/chat/completions" "{}" 60 #'ignore)))
        (doubles-advance 1)
        (setq printed (prin1-to-string timer-list))
        (assert-equal 1 (length (funcall waiting)) "the rest is waited for")
        (funcall stop)
        (assert-equal '(nil nil)
                      (list (process-get (car (doubles-connections)) 'doubles-left)
                            (funcall waiting))
                      "it is dropped as the connection closes")))
    (assert-equal nil (string-search "left over" printed) "no timer holds it")
    (doubles-with-provider '((10))
      (let ((connection (doubles-test--connect)))
        (doubles-open connection)
        (process-send-string connection "GET /v1 HTTP/1.1\r\n\r\n")
        (doubles-advance 1)))
    (assert-equal nil (funcall waiting) "no timer of a response is given to Emacs")))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-give-a-status-and-lines-of-header ()
  (assert-equal
   "HTTP/1.1 302 Found\r\nLocation: /v2\r\nContent-Length: 3\r\n\r\né!"
   (doubles-response "302 Found" "é!" "Location: /v2"))
  (assert-equal '((500 . "{}") nil)
                (doubles-test--given
                 (list (doubles-response "500 No" "{}") 'hold))))

; IO-118: OpenAI-style raw API list of models, Format
(deftest doubles-answer-the-list-of-models-as-the-block-has-it ()
  (let ((got nil)
        (doubles-models (list (doubles-response "500 No" "") 'hold)))
    (doubles-with-provider '("chat")
      (emacs-as-harness--http-request
       doubles-address "/models" nil 5 (lambda (outcome) (setq got outcome)))
      (doubles-run-until (lambda () got) "the list"))
    (assert-equal 500 (car got))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-tell-each-request-with-its-connection-and-head ()
  (doubles-with-provider '("one")
    (let ((ended 0))
      (dolist (request '(("/models" nil) ("/chat/completions" "{}")))
        (emacs-as-harness--http-request
         doubles-address (car request) (cadr request) 5
         (lambda (_) (setq ended (1+ ended)))))
      (doubles-run-until (lambda () (= ended 2)) "both ends"))
    (assert-equal (list (car (doubles-connections)) (cadr (doubles-connections)))
                  (mapcar #'car (doubles-sent)))
    (assert-equal '("GET /v1/models HTTP/1.1" "POST /v1/chat/completions HTTP/1.1")
                  (mapcar (lambda (sent) (car (split-string (nth 1 sent) "\r\n")))
                          (doubles-sent)))
    (assert-equal '("" "{}") (mapcar (lambda (sent) (nth 2 sent)) (doubles-sent)))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-leave-no-writing-timer-to-the-next-block ()
  (let ((writing emacs-as-harness--writing)
        (timer emacs-as-harness--writing-timer))
    (doubles-with-provider '("")
      (setq emacs-as-harness--writing 'left
            emacs-as-harness--writing-timer 'left))
    (assert-equal (list writing timer)
                  (list emacs-as-harness--writing emacs-as-harness--writing-timer))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-tell-a-fault-nobody-catches-once ()
  (let ((told (doubles-test--told
               (lambda ()
                 (doubles-with-connections
                   (make-network-process :name "doubles-test" :host "127.0.0.1" :service 2))))))
    (assert-equal 2 (length (split-string told "127\\.0\\.0\\.1:2")))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-end-a-request-still-under-way-as-the-block-fails ()
  (let ((timers (copy-sequence timer-list))
        (requests emacs-as-harness--requests)
        (doubles-models '(hold)))
    (doubles-test--told
     (lambda ()
       (doubles-with-provider '("")
         (emacs-as-harness--http-request doubles-address "/models" nil 5 #'ignore)
         (doubles-advance 0)
         (error "Failed"))))
    (assert-equal '(nil nil)
                  (list (seq-difference timer-list timers #'eq)
                        (seq-difference emacs-as-harness--requests requests #'eq)))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-give-the-filter-what-the-coding-makes-of-it ()
  (let ((given nil))
    (doubles-with-connections
      (dolist (coding '(binary nil utf-8-unix))
        (let ((process (make-network-process
                        :name "doubles-test" :host "127.0.0.1" :service 1 :nowait t
                        :coding coding :sentinel #'ignore
                        :filter (lambda (_ text) (push text given)))))
          (doubles-open process)
          (doubles-output process "é\r\n"))))
    (assert-equal (list "\303\251\r\n" "é\r\n" "é\r\n") (nreverse given))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-take-tls-parameters-with-an-https-address-only ()
  (dolist (row '(("http" nil nil) ("http" (gnutls-x509pki) t)
                 ("https" nil t) ("https" (gnutls-x509pki) nil)))
    (pcase-let* ((`(,scheme ,parameters ,fault) row)
                 (doubles-address (concat scheme "://127.0.0.1:1/v1"))
                 (told (doubles-test--told
                        (lambda ()
                          (doubles-with-connections
                            (make-network-process
                             :name "doubles-test" :host "127.0.0.1" :service 1
                             :nowait t :tls-parameters parameters))))))
      (assert-equal fault (and told (string-search "TLS" told) t)
                    (format "%s %S: %s" scheme parameters told)))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-drop-a-response-with-its-block-under-an-outer-clock ()
  (doubles-with-clock
    (doubles-with-provider (list (list "one" 5 "two"))
      (let ((process (doubles-test--connect)))
        (doubles-advance 0)
        (process-send-string process "GET /v1 HTTP/1.1\r\n\r\n")
        (doubles-advance 1)))
    (assert-equal nil (seq-filter (lambda (timer)
                                    (eq (timer--function timer) 'doubles--give))
                                  timer-list))))

; Test doubles in Emacs Lisp, An answer over HTTP, in pieces
(deftest doubles-name-a-step-they-do-not-know ()
  (dolist (step '(hodl :hold (hold)))
    (let ((told (doubles-test--told
                 (lambda ()
                   (doubles-with-provider (list (list "one" step))
                     (let ((process (doubles-test--connect)))
                       (doubles-advance 0)
                       (ignore-errors
                         (process-send-string process "GET /v1 HTTP/1.1\r\n\r\n"))
                       (doubles-advance 1)))))))
      (assert-equal t (and told (string-search (format "step %S" step) told) t)
                    (format "%S: %s" step told)))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
; HTTP clients for Emacs, Deleting a connection that is still opening can hang Emacs
(deftest doubles-let-a-connection-not-open ()
  (dolist (event '(nil "failed with code 111\n"))
    (let ((told nil))
      (doubles-with-connections
        (let ((process (make-network-process
                        :name "doubles-test" :host "127.0.0.1" :service 1 :nowait t
                        :sentinel (lambda (_ event) (push event told)))))
          (doubles-fail process event)
          (assert-equal (list 'failed (and event (list event)))
                        (list (process-status process) told)
                        (format "with the event %S" event)))))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-end-a-block-that-failed-to-cancel-what-is-no-timer ()
  (assert-equal nil (doubles-test--told
                     (lambda ()
                       (doubles-with-clock
                         (ignore-errors (cancel-timer nil)))))))

(defun doubles-test--call-with-repositories (function)
  "Call FUNCTION with two folders that have a .git."
  (let ((top (file-name-as-directory (make-temp-file "doubles-" t))))
    (unwind-protect
        (let ((one (concat top "r/"))
              (other (concat top "s/")))
          (make-directory (concat one ".git") t)
          (make-directory (concat other ".git") t)
          (funcall function one other))
      (delete-directory top t))))

(defun doubles-test--git (folder &rest arguments)
  "What the seam of Git gives for ARGUMENTS in FOLDER"
  (apply #'emacs-as-harness--run-git folder nil arguments))

; Test doubles in Emacs Lisp, What follows for our tests
(deftest doubles-answer-git-by-the-first-row-that-fits ()
  (doubles-test--call-with-repositories
   (lambda (r _)
     (doubles-with-git '((("a" "b") . "first") (("a") . "second"))
       (assert-equal '(0 "first" "") (doubles-test--git r "a" "b" "c"))
       (assert-equal '(0 "first" "") (doubles-test--git r "-c" "k=v" "a" "b"))
       (assert-equal '(0 "second" "") (doubles-test--git r "a" "x"))
       (doubles-git-answer '(("a") . "third"))
       (assert-equal '(0 "third" "") (doubles-test--git r "a" "b"))))))

; Test doubles in Emacs Lisp, What follows for our tests
(deftest doubles-answer-merge-update-ref-and-read-tree-to-the-whole-call-only ()
  (doubles-test--call-with-repositories
   (lambda (_ s)
     ; IO-93: Where a Worktree and its branch are, Format
     (delete-directory (concat s ".git") t)
     (write-region "gitdir: /g\n" nil (concat s ".git") nil 'silent)
     (let ((r (concat (file-name-directory (directory-file-name s)) "r/")))
       (cl-flet ((answered (folder row &rest arguments)
                   (not (doubles-test--told
                         (lambda ()
                           (doubles-with-git (list row)
                             (apply #'doubles-test--git folder arguments)))))))
         (assert-equal
          '(t nil t nil t nil)
          (list (answered r '(("merge" "c") . "") "merge" "c")
                (answered r '(("merge" "c") . "") "merge" "c" "d")
                (answered s '(("update-ref" "HEAD" "a" "b") . "") "update-ref" "HEAD" "a" "b")
                (answered s '(("update-ref" "HEAD" "a" "b") . "") "update-ref" "HEAD" "a" "b" "c")
                (answered s '(("read-tree" "--reset" "a") . "") "read-tree" "--reset" "a")
                (answered s '(("read-tree" "--reset" "a") . "") "read-tree" "--reset" "a" "b"))
          "a call with an argument more than the row has is not answered"))))))

; Test doubles in Emacs Lisp, What follows for our tests
(deftest doubles-give-a-failure-of-git-its-status-and-its-words ()
  (doubles-test--call-with-repositories
   (lambda (r _)
     (doubles-with-git '((("a") 128 "" "fatal: no\n"))
       (assert-equal '(128 "" "fatal: no\n") (doubles-test--git r "a"))
       (assert-equal "(error \"fatal: no\")"
                     (doubles-test--told
                      (lambda () (emacs-as-harness--git r nil "a"))))))))

; Test doubles in Emacs Lisp, What follows for our tests
(deftest doubles-fail-the-block-where-no-row-answers-git ()
  (doubles-test--call-with-repositories
   (lambda (r _)
     (let ((told (doubles-test--told
                  (lambda ()
                    (doubles-with-git '((("a") . ""))
                      (ignore-errors (doubles-test--git r "frobnicate" "x")))))))
       (assert-equal t (and told (string-search "frobnicate" told)
                            (string-search "x" told) t))))))

; Test doubles in Emacs Lisp, What follows for our tests
(deftest doubles-keep-each-call-of-git-whole-and-in-order ()
  (doubles-test--call-with-repositories
   (lambda (r s)
     (doubles-with-git '((("a") . "") (("b") . ""))
       (doubles-test--git r "-c" "k=v" "a")
       (doubles-test--git s "b" "c")
       (assert-equal (list (list r "-c" "k=v" "a") (list s "b" "c")) (doubles-git-calls))))))

; ADR-10: Let the harness, not a model's command, write to Git, Decision
; BR-18: Saving a Snapshot changes nothing the user has, Rule
; BR-80: A Project's Git filters run confined on a Worktree's files, Rule
(deftest doubles-fail-the-block-where-git-would-refuse-a-call ()
  (doubles-test--call-with-repositories
   (lambda (r s)
     ; IO-93: Where a Worktree and its branch are, Format
     (delete-directory (concat s ".git") t)
     (write-region "gitdir: /g\n" nil (concat s ".git") nil 'silent)
     (let ((told (lambda (&rest calls)
                   (doubles-test--told
                    (lambda ()
                      (doubles-with-git (list '(("config") . "") (doubles-git-add-row #'ignore)
                                              '(("write-tree") . ""))
                        (pcase-dolist (`(,folder ,environment . ,arguments) calls)
                          (ignore-errors
                            (apply #'emacs-as-harness--run-git
                                   folder environment arguments))))))))
           (index '("GIT_INDEX_FILE=/i"))
           (above (file-name-directory (directory-file-name r))))
       (assert-equal
        '(t t t t t t t t t t t t t t nil)
        (cl-mapcar
         (lambda (words said) (if words (and said (string-search words said) t) said))
         '("has no .git" "without GIT_INDEX_FILE=" "without GIT_INDEX_FILE="
           "with no add before it" "not --pathspec-file-nul" "no Worktree"
           "read-tree is run in" "update-index is run in" "update-ref is run in"
           "status is run in" "merge-tree is run in" "merge is run in"
           "is not in the harness's name" "is in the harness's name" nil)
         (list (funcall told (list above nil "config" "x"))
               (funcall told (list r nil "add" "-A" "--sparse"))
               (funcall told (list r nil "write-tree"))
               (funcall told (list r index "write-tree"))
               (funcall told (list r index "add" "-A" "--sparse"
                                   (concat "--pathspec-from-file=" null-device)))
               (funcall told (list r nil "config" "--get" "filter.x.clean"))
               (funcall told (list r nil "read-tree" "--reset" "x"))
               (funcall told (list r index "update-index" "--add" "x"))
               (funcall told (list r nil "update-ref" "HEAD" "x" "y"))
               (funcall told (list s nil "status" "--porcelain"))
               (funcall told (list s nil "-c" "merge.renames=false" "merge-tree" "x"))
               (funcall told (list s nil "-c" "core.quotePath=false" "merge" "x"))
               (funcall told (list s nil "commit-tree" "x" "-m" "The files as they were"))
               (funcall told (list r doubles--harness "commit-tree" "x" "-F" "f"))
               (funcall told (list r index "add" "-A" "--sparse")
                        (list r index "write-tree"))))
        "each is told what was wrong with it, and a call Git takes is answered")))))

; Test doubles in Emacs Lisp, What follows for our tests
(deftest doubles-call-with-worktree-starts-no-program ()
  (let ((started nil))
    (cl-flet ((noting (function)
                (let ((original (symbol-function function)))
                  (lambda (&rest arguments)
                    (let ((program (if (eq function 'make-process)
                                       (car (plist-get arguments :command))
                                     (car arguments))))
                      (when (executable-find program)
                        (push program started)))
                    (apply original arguments)))))
      (cl-letf (((symbol-function 'process-file) (noting 'process-file))
                ((symbol-function 'call-process) (noting 'call-process))
                ((symbol-function 'make-process) (noting 'make-process)))
        (doubles-call-with-worktree
         nil
         (lambda (_ project _)
           ; AGENTS.md, How we test, "no Git, no started program"
           (assert-equal nil (emacs-as-harness--call-with-git
                              project #'vc-git--cmds-in-progress))))))
    ; AGENTS.md, How we test, "no Git, no started program"
    (assert-equal nil started)))

; Test doubles in Emacs Lisp, What follows for our tests
(deftest doubles-merge-writes-and-deletes-what-it-is-told-or-refuses ()
  (doubles-test--call-with-repositories
   (lambda (r _)
     (let ((merge (doubles-git-merge-row '("a" "one\n" "two\n") '("gone" "g\n" nil)
                                         '("d/new" nil "n\n")))
           (read (lambda (name)
                   (let ((path (concat r name)))
                     (cond ((file-directory-p path) t)
                           ((file-exists-p path)
                            (with-temp-buffer
                              (insert-file-contents path)
                              (buffer-string))))))))
       (cl-flet ((merged (&rest files)
                   (cl-loop for (name text) on files by #'cddr
                            do (make-directory (file-name-directory (concat r name)) t)
                            (write-region text nil (concat r name) nil 'silent))
                   (doubles-with-git (list merge)
                     (list (apply #'doubles-test--git r (car merge))
                           (mapcar read '("a" "gone" "d/new"))))))
         ; Git snapshots of a working tree, What a fast-forward keeps of the user's
         (assert-equal '((0 "" "") ("two\n" nil "n\n"))
                       (merged "a" "one\n" "gone" "g\n")
                       "the files named are written and deleted")
         (delete-directory (concat r "d") t)
         ; Git snapshots of a working tree, What a fast-forward keeps of the user's
         (assert-equal
          (list (list 1 "" (concat "error: Your local changes to the following files would be"
                                   " overwritten by merge:\n\ta\n\tgone\n"
                                   "Please commit your changes or stash them before you merge.\n"
                                   "error: The following untracked working tree files would be"
                                   " overwritten by merge:\n\td/new\n"
                                   "Please move or remove them before you merge.\nAborting\n"))
                '("mine\n" "also\n" "own\n"))
          (merged "a" "mine\n" "gone" "also\n" "d/new" "own\n")
          "a changed file and a new one are named, and nothing is written")
         (delete-file (concat r "d/new"))
         ; Git snapshots of a working tree, What a fast-forward keeps of the user's
         (assert-equal
          (list (list 1 "" (concat "error: Updating the following directories would lose"
                                   " untracked files in them:\n\td/new\n\nAborting\n"))
                '("one\n" "g\n" t))
          (merged "a" "one\n" "gone" "g\n" "d/new/mine" "m\n")
          "a folder is named, and nothing is written"))))))

; Test doubles in Emacs Lisp, What follows for our tests
(deftest doubles-let-vc-git-start-no-program ()
  (doubles-with-git nil
    (assert-equal 'file-missing
                  (condition-case failure
                      (vc-git-command nil 0 nil "version")
                    (file-missing (car failure))))))

(defun doubles-test--start (name arguments &optional bwrap)
  "Start the confined program NAME with ARGUMENTS of bwrap, and give it and what
gives all it was told so far: each read, and each status, exit status, and event."
  (let* ((told nil)
         (process (emacs-as-harness--start-confined
                   name (or bwrap (executable-find "bwrap")) arguments
                   (lambda (_ bytes) (push (decode-coding-string bytes 'utf-8) told))
                   (lambda (process event)
                     (push (list (process-status process) (process-exit-status process) event)
                           told)))))
    (cons process (lambda () (reverse told)))))

(defun doubles-test--command (&rest program)
  "The arguments of bwrap that run PROGRAM, or the command PROGRAM where it is one"
  (append (emacs-as-harness--confined-binds)
          (if (cdr program) program (cons "sh" (cons "-c" program)))))

; Test doubles in Emacs Lisp, A program with a filter and a sentinel
(deftest doubles-give-the-steps-of-a-program-in-order ()
  (doubles-with-programs
      `(("make" "begun é\n" 40 "done\n" (exit 2))
        ("quiet")
        ("shot" (exit 137))
        ("say" . ,(lambda (call)
                    (list (plist-get call :input) (plist-get call :text)
                          (car (plist-get call :options))))))
    (pcase-let ((`(,process . ,told)
                 (doubles-test--start "emacs-as-harness-command" (doubles-test--command "make"))))
      (doubles-advance 100)
      (assert-equal nil (funcall told) "nothing begins before the input is closed")
      (process-send-eof process)
      (doubles-advance 0)
      (assert-equal '("begun é\n") (funcall told))
      (doubles-advance 39)
      (assert-equal '(("begun é\n") run) (list (funcall told) (process-status process)))
      (doubles-advance 1)
      (assert-equal '("begun é\n" "done\n" (exit 2 "exited abnormally with code 2\n"))
                    (funcall told)))
    (assert-equal
     '(((exit 0 "finished\n"))
       ((exit 137 "exited abnormally with code 137\n"))
       ("in\n" "say" "--unshare-all" (exit 0 "finished\n")))
     (cl-loop for command in '("quiet" "shot" "say")
              collect (pcase-let ((`(,process . ,told)
                                   (doubles-test--start "emacs-as-harness-command"
                                                        (doubles-test--command command))))
                        (process-send-string process "in\n")
                        (process-send-eof process)
                        (doubles-advance 0)
                        (funcall told))))))

; Test doubles in Emacs Lisp, A program with a filter and a sentinel
; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-stop-a-program-as-emacs-does ()
  (doubles-with-programs '(("make" hold))
    (let ((start (lambda ()
                   (let ((started (doubles-test--start "emacs-as-harness-command"
                                                       (doubles-test--command "make"))))
                     (process-send-eof (car started))
                     (doubles-advance 0)
                     started))))
      (pcase-let ((`(,process . ,told) (funcall start)))
        (delete-process process)
        (assert-equal '((signal 9 "killed\n")) (funcall told) "deleted, it is told at once")
        (assert-equal t (condition-case nil
                            (process-send-string process "late")
                          (error t))
                      "and takes nothing more"))
      (pcase-let ((`(,process . ,told) (funcall start)))
        (kill-process process)
        (assert-equal '(nil run) (list (funcall told) (process-status process))
                      "killed, it is told by a timer")
        (doubles-advance 0)
        (assert-equal '((signal 9 "killed\n")) (funcall told)))
      (pcase-let ((`(,process . ,_) (funcall start))
                  (came nil)
                  (begun (float-time (current-time))))
        (run-at-time 50 nil (lambda () (setq came t)))
        (doubles-with-connections
          (assert-equal 'run (process-status process) "a block of connections knows it too")
          (doubles-run-until (lambda () came) "the timer"))
        (assert-equal t (< (- (float-time (current-time)) begun) 5)
                      "the clock goes on while it runs, and waits for nothing")
        (delete-process process)))))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
; IO-96: What the separate Emacs that tries an Extension can see, Format
(deftest doubles-tell-what-the-programs-would-refuse ()
  (let* ((folder (file-name-as-directory (file-truename (make-temp-file "doubles-" t))))
         (file (concat folder "a.el"))
         (command (lambda (&rest arguments)
                    (doubles-test--start "emacs-as-harness-command" arguments)))
         (with (lambda (&rest more)
                 (apply command (append (emacs-as-harness--confined-binds) more
                                        (list "sh" "-c" "make")))))
         (try (lambda (change)
                (doubles-test--start
                 "emacs-as-harness-try"
                 (funcall change (emacs-as-harness--try-arguments file)))))
         (swap (lambda (from to)
                 (lambda (arguments) (cl-substitute to from arguments :test #'equal))))
         (made (lambda (environment shell)
                 (let ((process-environment environment))
                   (make-process :name "emacs-as-harness-command"
                                 :command (list "sh" "-c" shell "sh" "/doubles/bwrap"))))))
    (unwind-protect
        (progn
          (write-region "(provide 'a)\n" nil file nil 'silent)
          (assert-equal
           nil
           (cl-loop
            for (words call) in
            `(("is not started through" ,(lambda () (funcall made nil "true")))
              ("and not bwrap" ,(lambda () (doubles-test--start
                                            "emacs-as-harness-command" nil "/bin/true")))
              ("with an environment" ,(lambda () (funcall made '("A=b")
                                                          emacs-as-harness--try-shell)))
              ("first options are not" ,(lambda () (apply command
                                                          (cdr (doubles-test--command "make")))))
              ("first options are not"
               ,(lambda () (apply command (remove "--clearenv" (doubles-test--command "make")))))
              ("does not know the option --share-net" ,(lambda () (funcall with "--share-net")))
              ("too few arguments" ,(lambda () (apply command (append
                                                               (emacs-as-harness--confined-binds)
                                                               '("--ro-bind" "/")))))
              ("cannot find the path" ,(lambda () (funcall with "--ro-bind" "/doubles/none" "/n")))
              ("is or holds" ,(lambda () (funcall with "--ro-bind" (getenv "HOME") "/h")))
              ("is or holds"
               ,(lambda () (let ((home (file-name-directory (getenv "HOME"))))
                             (funcall with "--bind" home home))))
              ("is or holds" ,(lambda ()
                                (let ((emacs-as-harness-session-root (concat folder "sessions/")))
                                  (executable-find "bwrap")
                                  (funcall with "--ro-bind" folder folder))))
              ("has a --bind" ,(lambda ()
                                 (funcall try (lambda (arguments)
                                                (append (emacs-as-harness--confined-binds)
                                                        (list "--bind" folder folder)
                                                        (nthcdr 8 arguments))))))
              ("no text bound"
               ,(lambda () (funcall try (lambda (arguments)
                                          (let ((at (seq-position arguments file)))
                                            (append (seq-take arguments (1- at))
                                                    (nthcdr (+ at 2) arguments)))))))
              ("is not run in /tmp" ,(lambda () (funcall try (funcall swap "/tmp" "/"))))
              ("not Emacs with the harness" ,(lambda () (funcall try (funcall swap "-Q" "-q"))))
              ("no row answers" ,(lambda () (apply command (doubles-test--command "make all"))))
              ("no row answers"
               ,(lambda () (apply command (doubles-test--command "sh" "-c" "make" "all"))))
              ("still runs" ,(lambda () (process-send-eof
                                         (car (apply #'doubles-test--start
                                                     (list "emacs-as-harness-command"
                                                           (doubles-test--command "held")))))))
              ("stopped, its input never closed"
               ,(lambda () (delete-process (car (doubles-test--start
                                                 "emacs-as-harness-command"
                                                 (doubles-test--command "held"))))))
              ("ends, its input never closed"
               ,(lambda () (doubles-test--start "emacs-as-harness-command"
                                                (doubles-test--command "held"))))
              ("cannot chdir to /doubles/none"
               ,(lambda () (funcall with "--chdir" "/doubles/none")))
              ("steps after hold"
               ,(lambda ()
                  (process-send-eof
                   (car (doubles-test--start "emacs-as-harness-command"
                                             (doubles-test--command "late"))))
                  (doubles-advance 0)))
              ("steps after (exit 0)"
               ,(lambda ()
                  (process-send-eof
                   (car (doubles-test--start "emacs-as-harness-command"
                                             (doubles-test--command "gone"))))
                  (doubles-advance 0)))
              ("the step boom" ,(lambda ()
                                  (process-send-eof
                                   (car (doubles-test--start "emacs-as-harness-command"
                                                             (doubles-test--command "odd"))))
                                  (doubles-advance 0))))
            for told = (doubles-test--told
                        (lambda ()
                          (doubles-with-programs '(("held" hold) ("odd" boom) ("other")
                                                  ("late" hold 1) ("gone" (exit 0) "x"))
                            (condition-case nil
                                (funcall call)
                              (error nil)))))
            unless (and told (string-search words told))
            collect (list words told))
           "each is told as the block ends, caught or not"))
      (delete-directory folder t))))

; BR-93: The model is told the names of the open Buffers with each message, Rule
(deftest doubles-leave-no-buffer ()
  (let ((names '("doubles-test" "emacs-as-harness-command")))
    (dolist (name names)
      (when (get-buffer name)
        (kill-buffer name)))
    (doubles-with-programs '(("make"))
      (doubles-with-connections
        (make-network-process :name "doubles-test" :host "127.0.0.1" :service 1)
        (pcase-let ((`(,process . ,_)
                     (doubles-test--start "emacs-as-harness-command"
                                          (doubles-test--command "make"))))
          (process-send-eof process)
          (doubles-advance 0))))
    (assert-equal nil (seq-filter #'get-buffer names) "no Buffer is left")))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(deftest doubles-start-a-program-of-another-name-for-real ()
  (doubles-with-programs nil
    (let ((process (make-process :name "doubles-test" :command '("true"))))
      (assert-equal 'real (process-type process))
      (delete-process process))))
