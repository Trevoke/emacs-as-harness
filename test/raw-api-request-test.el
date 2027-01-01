;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(require 'ert-x)
(require 'json)
(e-unit-initialize)
(require 'test-home)
(require 'doubles)
(require 'emacs-as-harness)

(defconst raw-api-test--directory
  (file-name-directory (or load-file-name buffer-file-name)))

(defun raw-api-test--file-string (path)
  (with-temp-buffer
    (insert-file-contents path)
    (buffer-string)))

(defun raw-api-test--wait-for-file (path process)
  (let ((deadline (+ (float-time) 5)))
    (while (and (not (file-exists-p path))
                (< (float-time) deadline))
      (accept-process-output process 0.05))
    (file-exists-p path)))

(defun raw-api-test--json-from-string (string)
  (let ((json-array-type 'list)
        (json-object-type 'alist)
        (json-key-type 'symbol))
    (json-read-from-string string)))

(defun raw-api-test--read-json (path)
  (raw-api-test--json-from-string (raw-api-test--file-string path)))

(defun raw-api-test--wait-until (predicate seconds)
  (let ((deadline (+ (float-time) seconds)))
    (while (and (not (funcall predicate)) (< (float-time) deadline))
      (if doubles-clock-ahead
          (doubles-advance 0.02)
        (accept-process-output nil 0.02)))
    (and (funcall predicate) t)))

(defun raw-api-test--completion (content)
  "The body of a response that answers with CONTENT"
  (raw-api-test--response
   (format "{\"role\":\"assistant\",\"content\":\"%s\"}" content)))

(defun raw-api-test--status (status &optional body &rest headers)
  "A response with STATUS, BODY, and HEADERS, lines of header"
  (list (apply #'doubles-response (concat status " x")
               (or body (raw-api-test--completion "Inspection complete"))
               "Content-Type: application/json" headers)
        'hold))

(defun raw-api-test--held (seconds)
  "A response that answers after SECONDS"
  (cons seconds (raw-api-test--status "200")))

(defun raw-api-test--in-pieces (pause &rest texts)
  "A response that gives each of TEXTS, an empty one being no read, lets PAUSE
seconds pass after each, and then closes"
  (mapcan (lambda (text) (if (equal text "") (list pause) (list text pause)))
          texts))

; Test doubles in Emacs Lisp, The doubles, tried on the suite
(defun raw-api-test--call-with-server (responses function)
  "Call FUNCTION with the endpoint of a provider that gives RESPONSES, as those
of `doubles-with-provider' are, and nil for the file of requests."
  (doubles-with-provider
      (or responses (list (raw-api-test--completion "Inspection complete")))
    (funcall function doubles-address nil)))

(defun raw-api-test--call-with-python-server (server-args function)
  "Call FUNCTION with the server's endpoint and the file it records requests in."
  (let* ((script (expand-file-name "raw_api_server.py" raw-api-test--directory))
         (port-file (make-temp-name "/tmp/opencode/raw-api-port-"))
         (request-file (make-temp-name "/tmp/opencode/raw-api-request-"))
         (server (apply #'start-process "raw-api-test" nil "python3"
                        script port-file request-file server-args)))
    (unwind-protect
        (progn
          (assert-equal t (raw-api-test--wait-for-file port-file server))
          (funcall function
                   (format "http://127.0.0.1:%s/v1"
                           (raw-api-test--file-string port-file))
                   request-file))
      (when (process-live-p server) (delete-process server))
      (dolist (file (list port-file request-file
                          (concat request-file ".replied")))
        (when (file-exists-p file) (delete-file file))))))

(defun raw-api-test--record (request-file)
  "The last request the provider got: as the server wrote it in REQUEST-FILE, or,
where there is no file, as the double holds it."
  (if request-file
      (and (file-exists-p request-file) (raw-api-test--read-json request-file))
    (when-let* ((sent (seq-remove (lambda (sent) (doubles--list-request-p (nth 1 sent)))
                                  (doubles-sent))))
      (pcase-let* ((`(,_ ,head ,body) (car (last sent)))
                   (field (lambda (name)
                            (and (string-match (concat "\r\n" name ": \\([^\r]*\\)\r\n") head)
                                 (match-string 1 head)))))
        (list (cons 'path (nth 1 (split-string head " ")))
              (cons 'host (funcall field "Host"))
              (cons 'connection (funcall field "Connection"))
              (cons 'content_type (funcall field "Content-Type"))
              (cons 'authorization (funcall field "Authorization"))
              (cons 'requests (length sent))
              (cons 'body body))))))

(defun raw-api-test--timers ()
  (seq-remove (lambda (timer) (symbolp (timer--function timer))) timer-list))

(defun raw-api-test--send (endpoint &optional observe)
  "What the two functions were called with, and what OBSERVE returned."
  (let ((processes (process-list))
        (timers (raw-api-test--timers))
        (requests emacs-as-harness--requests)
        (ends nil)
        (emacs-as-harness-provider-endpoint endpoint)
        (emacs-as-harness-model (or emacs-as-harness-model "test-model")))
    (emacs-as-harness--raw-api-request
     '(((role . "user") (content . "Inspect this project")))
     (lambda (content &rest calls) (push (cons 'answer (cons content (delq nil calls))) ends))
     (lambda (reason &rest cut) (push (cons 'no-answer (cons reason (delq nil cut))) ends)))
    (assert-equal nil ends "nothing has come when the request returns")
    (raw-api-test--wait-until (lambda () ends)
                              (+ 4 (min 6 emacs-as-harness-provider-seconds)))
    (let ((observed (and observe (funcall observe))))
      (assert-equal nil (seq-difference (process-list) processes)
                    "the request leaves no process")
      (assert-equal nil (seq-difference (raw-api-test--timers) timers)
                    "the request leaves no timer")
      (assert-equal nil (seq-difference emacs-as-harness--requests requests)
                    "the request is no longer under way")
      (list ends observed))))

(defun raw-api-test--ask (responses &optional observe endpoint)
  "Ends, the provider's record of the request, and what OBSERVE returned."
  (raw-api-test--call-with-server
   responses
   (lambda (server-endpoint request-file)
     (let ((result (raw-api-test--send
                    (or endpoint server-endpoint)
                    (and observe (lambda () (funcall observe request-file))))))
       (list (car result)
             (raw-api-test--record request-file)
             (cadr result))))))

(defconst raw-api-test--answer
  "{\"id\":\"chatcmpl-test\",\"choices\":[{\"message\":{\"role\":\"assistant\",\"content\":\"café — é\"}}]}")

; IO-146: OpenAI-style raw API interaction messages, Format and Each field
; ADR-5: Send provider requests asynchronously, Decision
; BR-9: Raw API endpoint is configurable through a defcustom, Rule
; BR-10: Raw API model is configurable through a defcustom, Rule
; Emacs Lisp HTTP and JSON interfaces, Established facts
(deftest raw-api-request ()
  (assert-equal t (fboundp 'emacs-as-harness--raw-api-request))
  (let* ((result (raw-api-test--ask nil))
         (ends (car result))
         (record (cadr result)))
    (assert-equal '((answer "Inspection complete")) ends "the request ends once, with the content")
    (assert-equal "/v1/chat/completions" (cdr (assq 'path record)))
    (assert-equal "application/json" (cdr (assq 'content_type record)))
    (assert-equal "close" (cdr (assq 'connection record)))
    (assert-equal nil (cdr (assq 'authorization record)) "the request has no Authorization header")
    (let ((body (raw-api-test--json-from-string (cdr (assq 'body record)))))
      (assert-equal "test-model" (cdr (assq 'model body)))
      (assert-equal "Inspect this project"
                    (cdr (assq 'content (car (cdr (assq 'messages body)))))))))

; IO-146: OpenAI-style raw API interaction messages, Each field: content
(deftest raw-api-request-gives-null-content ()
  (assert-equal '((answer nil))
                (car (raw-api-test--ask
                      '("{\"id\":\"chatcmpl-test\",\"choices\":[{\"message\":{\"role\":\"assistant\",\"content\":null}}]}")))
                "the request ends once, with null content"))

; UI-156: The reply where the model provider gives no answer, second case
; IO-146: OpenAI-style raw API interaction messages, Each field: key
(deftest raw-api-request-gives-http-error ()
  (dolist (case '(("500") ("404") ("401")
                  ("101") ("300") ("304") ("305") ("306") ("307") ("407") ("600")
                  ("401" "WWW-Authenticate" "Basic realm=\"x\"")
                  ("401" "WWW-Authenticate" "Bearer")))
    (let ((result (raw-api-test--ask
                   (list (apply #'raw-api-test--status (car case) nil
                                (and (cdr case)
                                     (list (concat (nth 1 case) ": " (nth 2 case)))))))))
      (assert-equal (list (list 'no-answer (concat "HTTP " (car case))))
                    (car result)
                    (format "the request ends once, with the status: %S" case))
      (assert-equal 1 (cdr (assq 'requests (cadr result)))
                    (format "the server got exactly one request: %S" case)))))

; UI-156: The reply where the model provider gives no answer, case 2
; IO-123: OpenAI-style raw API error response, Format and Each field: message
(deftest raw-api-request-gives-the-provider-message ()
  (let ((two-hundred (make-string 200 ?é)))
    (dolist (case `(("This model does not support tools." . ": This model does not support tools.")
                    (" \n\n  First of three \r\nsecond\nthird" . ": First of three")
                    (,two-hundred . ,(concat ": " two-hundred))
                    (,(concat two-hundred "é") . ,(concat ": " two-hundred "…"))
                    (" \n\t\n" . "")
                    ("Raise it by 50%s" . ": Raise it by 50%s")))
      (assert-equal (list (list 'no-answer (concat "HTTP 400" (cdr case))))
                    (car (raw-api-test--ask
                          (list (raw-api-test--status
                                 "400"
                                 (decode-coding-string
                                  (json-serialize `((error (message . ,(car case)))))
                                  'utf-8)))))
                    (format "the reason for the message %S" (car case))))))

(defun raw-api-test--call-with-key (function)
  "Call FUNCTION with the default provider listed as \"work\", its key made up,
and with that key."
  (let ((key (concat "sk-made-" "up")))
    (cl-letf (((symbol-function 'raw-api-test--key-function) (lambda () key))
              ((symbol-function 'emacs-as-harness--default-provider)
               (lambda ()
                 (list "work" :endpoint emacs-as-harness-provider-endpoint
                       :model "test-model" :key-function 'raw-api-test--key-function))))
      (funcall function key))))

(defun raw-api-test--reason-for (message)
  "The ends of a request that a server answers 401 with MESSAGE"
  (car (raw-api-test--ask
        (list (raw-api-test--status
               "401"
               (decode-coding-string
                (json-serialize `((error (message . ,message))))
                'utf-8))))))

; UI-156: The reply where the model provider gives no answer, case 2
; BR-99: A provider's key goes to that provider alone, Rule and Example 2
; IO-123: OpenAI-style raw API error response, Each field: message
(deftest raw-api-request-leaves-the-key-out-of-the-provider-message ()
  (raw-api-test--call-with-key
   (lambda (key)
     (let ((before (make-string 195 ?x)))
       (dolist (case (list (cons (concat "Incorrect API key: " key)
                                 "Incorrect API key: [key]")
                           (cons (concat key " is not " key ".")
                                 "[key] is not [key].")
                           (cons (concat before key " and more")
                                 (concat before "[key]\u2026"))
                           (cons (concat before key) (concat before "[key]"))
                           (cons "This model does not support tools."
                                 "This model does not support tools.")))
         ; BR-99: A provider's key goes to that provider alone, Rule and Example 2
         (assert-equal (list (list 'no-answer (concat "HTTP 401: " (cdr case))))
                       (raw-api-test--reason-for (car case))
                       (format "the reason for the message %S" (car case)))))))
  (let ((message (concat "Incorrect API key: " "sk-made-" "up")))
    ; UI-156: The reply where the model provider gives no answer, case 2
    (assert-equal (list (list 'no-answer (concat "HTTP 401: " message)))
                  (raw-api-test--reason-for message)
                  "a provider that has no key gives its message as it is")))

; BR-51: Nothing goes to another machine without the user's agreement, Rule
; UI-156: The reply where the model provider gives no answer, second case
(deftest raw-api-request-follows-no-redirect ()
  (dolist (code '("302" "307"))
    (let ((result (raw-api-test--ask
                   (list (raw-api-test--status
                          code nil "Location: http://127.0.0.1:2/elsewhere")))))
      (assert-equal (list (list 'no-answer (concat "HTTP " code)))
                    (car result)
                    (format "the request ends once, with the status %s" code))
      (assert-equal 1 (cdr (assq 'requests (cadr result)))
                    (format "the server got exactly one request: %s" code))
      (assert-equal "/v1/chat/completions" (cdr (assq 'path (cadr result)))))))

; UI-156: The reply where the model provider gives no answer, third case
; IO-146: OpenAI-style raw API interaction messages, Format
(deftest raw-api-request-gives-unreadable-answer ()
  (let* ((body (raw-api-test--completion "Inspection complete"))
         (whole (doubles-response "200 OK" body))
         (cut (substring whole 0 (- (+ (length whole) 20) (length body)))))
    (dolist (response (list "hello"
                            "{\"choices\":[]}"
                            "{\"choices\":[{\"message\":{\"content\":7}}]}"
                            nil
                            (list cut)
                            (list "HTTP/1.1 100 Continue\r\n\r\n")
                            (raw-api-test--status "204")))
      (assert-equal '((no-answer "unreadable answer"))
                    (car (raw-api-test--ask (list response)))
                    (format "the request ends once, unreadable: %S" response)))))

(defun raw-api-test--send-unopened (endpoint &optional event)
  "As `raw-api-test--send' to ENDPOINT, where the connection does not open, and
its sentinel is told EVENT, or nothing where there is none."
  (let ((doubles-address endpoint))
    (doubles-with-clock
      (doubles-with-connections
        (run-at-time 0 nil (lambda ()
                             (dolist (connection (doubles-connections))
                               (doubles-fail connection event))))
        (raw-api-test--send endpoint)))))

; UI-156: The reply where the model provider gives no answer, first case
; DD-27: Provider time limit defcustom, ProviderSeconds doc comment
(deftest raw-api-request-tells-provider-cannot-be-reached ()
  (raw-api-test--call-with-home
   (lambda (_)
     (cl-letf (((symbol-function 'yes-or-no-p) (lambda (_) t)))
       (dolist (endpoint '("http://127.0.0.1:1/v1" "http://no-such-host.invalid/v1"
                           "ftp://127.0.0.1:1/v1" "127.0.0.1:1/v1" ""))
         (assert-equal (list (list 'no-answer (concat "cannot reach " endpoint)))
                       (car (raw-api-test--send-unopened
                             endpoint (and (string-search "127.0.0.1" endpoint)
                                           "failed with code 111\n")))
                       (format "the request ends once, unreachable: %s" endpoint)))
       (let ((emacs-as-harness-provider-seconds 1))
         (assert-equal '((no-answer "cannot reach http://no-such-host.invalid/v1"))
                       (car (raw-api-test--send-unopened "http://no-such-host.invalid/v1"))
                       "an unknown host is told before the time limit"))))))

; DD-27: Provider time limit defcustom, "anything that comes starts the time again"
; UC-110: Get the model's answer in a Conversation, Extension 1a
; UI-156: The reply where the model provider gives no answer, case 4
(deftest raw-api-request-time-limit-starts-again-with-whatever-comes ()
  (let* ((body raw-api-test--answer)
         (head (format "HTTP/1.1 200 OK\r\nContent-Length: %d\r\n\r\n"
                       (string-bytes body)))
         (answered '((answer "café — é")))
         (given-up '((no-answer "no answer in 1 seconds"))))
    (dolist (row (list (list "a body in parts, for longer than the limit" answered
                             (cons head (seq-map #'string (string-to-list (substring body 0 7))))
                             (substring body 7))
                       (list "several 1xx responses first" answered
                             (make-list 7 "HTTP/1.1 100 Continue\r\n\r\n")
                             (concat head body))
                       (list "a status line alone" given-up
                             (list "" "HTTP/1.1 200 OK\r\n") "" "" "" "" "")
                       (list "half of a body" given-up
                             (list "" (concat head (substring body 0 20))) "" "" "" "" "")))
      (pcase-let ((`(,name ,ends ,first . ,rest) row)
                  (emacs-as-harness-provider-seconds 1))
        (raw-api-test--call-with-server
         (list (apply #'raw-api-test--in-pieces 0.3 (append first rest)))
         (lambda (endpoint _)
           (let* ((began (float-time))
                  (result (raw-api-test--send endpoint)))
             (assert-equal ends (car result) name)
             ; DD-27: Provider time limit defcustom, "anything that comes starts the time again"
             (assert-equal t (< 1.2 (- (float-time) began))
                           (concat name ": the time starts again")))))))))

; UC-110: Get the model's answer in a Conversation, Extension 3d
; DD-27: Provider time limit defcustom, "anything that comes starts the time again"
(deftest raw-api-request-stopped-between-two-parts-leaves-nothing ()
  (raw-api-test--call-with-server
   (list (raw-api-test--in-pieces
          0.3 "HTTP/1.1 200 OK\r\n" "X: a\r\n" "X: b\r\n"
          (format "Content-Length: %d\r\n\r\n%s"
                  (string-bytes raw-api-test--answer) raw-api-test--answer)))
   (lambda (endpoint _)
     (let* ((processes (process-list))
            (timers (raw-api-test--timers))
            (requests emacs-as-harness--requests)
            (ends nil)
            (emacs-as-harness-provider-endpoint endpoint)
            (emacs-as-harness-model "test-model")
            (stop (emacs-as-harness--raw-api-request
                   '(((role . "user") (content . "Inspect this project")))
                   (lambda (&rest given) (push given ends))
                   (lambda (reason) (push reason ends))))
            (left (lambda ()
                    (list (seq-difference (process-list) processes)
                          (seq-difference (raw-api-test--timers) timers)
                          (seq-difference emacs-as-harness--requests requests)
                          ends))))
       (raw-api-test--wait-until #'ignore 0.45)
       (funcall stop)
       (assert-equal '(nil nil nil nil) (funcall left) "gone at once")
       (raw-api-test--wait-until #'ignore 1.2)
       (assert-equal '(nil nil nil nil) (funcall left) "what comes later changes nothing")))))

; UC-110: Get the model's answer in a Conversation, Extension 1a
; DD-27: Provider time limit defcustom
; UI-156: The reply where the model provider gives no answer, case 4
(deftest raw-api-request-drops-reply-after-time-limit ()
  (let* ((emacs-as-harness-provider-seconds 1)
         (result (raw-api-test--ask
                  (list (raw-api-test--held 2))
                  (lambda (_)
                    (assert-equal 'closed (process-status (car (doubles-connections)))
                                  "the connection is closed at the limit")
                    (raw-api-test--wait-until #'ignore 2)))))
    (assert-equal '((no-answer "no answer in 1 seconds")) (car result)
                  "the request ends once, at the time limit, and the late reply is dropped")))

; DD-27: Provider time limit defcustom
(deftest raw-api-request-ends-once ()
  (let* ((emacs-as-harness-provider-seconds 1)
         (result (raw-api-test--ask
                  nil (lambda (_) (raw-api-test--wait-until #'ignore 1.5)))))
    (assert-equal '((answer "Inspection complete")) (car result)
                  "the request ends once, though the time limit has passed")))

; BR-17: User source state changes only by a change the user approved, Rule
; UL-11: User source state, definition
(deftest raw-api-request-keeps-current-buffer-and-point ()
  (let ((buffer (generate-new-buffer "user-buffer")))
    (unwind-protect
        (with-current-buffer buffer
          (insert "user text")
          (goto-char 3)
          (dolist (case (list (list nil 600)
                              (list (list (raw-api-test--status "500")) 600)
                              (list (list (raw-api-test--held 3)) 1)))
            (let ((emacs-as-harness-provider-seconds (cadr case)))
              (raw-api-test--ask (car case)))
            (assert-equal t (eq buffer (current-buffer))
                          (format "the current buffer is as it was: %S" case))
            (assert-equal "user text" (buffer-string)
                          (format "the buffer's text is as it was: %S" case))
            (assert-equal 3 (point) (format "point is as it was: %S" case))))
      (when (buffer-live-p buffer) (kill-buffer buffer)))))

; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision
(deftest raw-api-request-answers-each-request-to-one-server ()
  (raw-api-test--call-with-server
   nil
   (lambda (endpoint request-file)
     (dotimes (count 3)
       (assert-equal '((answer "Inspection complete"))
                     (car (raw-api-test--send endpoint))
                     (format "request %d is answered" (1+ count))))
     (let ((record (raw-api-test--record request-file)))
       (assert-equal 3 (cdr (assq 'requests record))
                     "the server got each request once")
       (assert-equal endpoint (format "http://%s/v1" (cdr (assq 'host record)))
                     "the request names the server's host and port")))))

; ADR-5: Send provider requests asynchronously, Consequences
(deftest raw-api-request-runs-beside-others ()
  (raw-api-test--call-with-server
   (mapcar #'raw-api-test--completion '("a" "b" "c" "d" "e"))
   (lambda (endpoint _)
     (let ((emacs-as-harness-provider-endpoint endpoint)
           (emacs-as-harness-model "test-model")
           (sent '("a" "b" "c" "d" "e"))
           (ends nil))
       (dolist (text sent)
         (emacs-as-harness--raw-api-request
          `(((role . "user") (content . ,text)))
          (lambda (content &rest _) (push (list text content) ends))
          #'ignore))
       (raw-api-test--wait-until (lambda () (= 5 (length ends))) 5)
       (assert-equal (mapcar (lambda (text) (list text text)) sent)
                     (sort ends (lambda (a b) (string< (car a) (car b))))
                     "each request gets its own answer, once")
       (assert-equal sent
                     (mapcar (lambda (body)
                               (let ((body (raw-api-test--json-from-string body)))
                                 (cdr (assq 'content (car (cdr (assq 'messages body)))))))
                             (doubles-requests))
                     "each request is sent with its own message")))))

; UC-110: Get the model's answer in a Conversation, Extension 1a
(deftest raw-api-request-ends-once-where-its-function-signals ()
  (raw-api-test--call-with-server
   nil
   (lambda (answering _)
     (dolist (endpoint (list answering "http://127.0.0.1:2/v1" "ftp://127.0.0.1:1/v1"))
       (let* ((doubles-address endpoint)
              (emacs-as-harness-provider-endpoint endpoint)
              (emacs-as-harness-model "test-model")
              (emacs-as-harness-provider-seconds 1)
              (calls 0)
              (signals (lambda (&rest _) (setq calls (1+ calls)) (error "Signalled"))))
         (emacs-as-harness--raw-api-request
          '(((role . "user") (content . "Inspect this project"))) signals signals)
         (when (equal endpoint "http://127.0.0.1:2/v1")
           (doubles-fail (car (last (doubles-connections))) "failed with code 111\n"))
         (raw-api-test--wait-until #'ignore 1.3)
         (assert-equal 1 calls (format "one call, one time: %s" endpoint)))))))

; UC-110: Get the model's answer in a Conversation, Extension 1a
; HTTP clients for Emacs, A server that does not read stops Emacs while the request is sent
; UI-156: The reply where the model provider gives no answer, case 4
; DD-27: Provider time limit defcustom, ProviderSeconds doc comment
(deftest raw-api-request-ends-once-where-server-does-not-read ()
  (raw-api-test--call-with-server
   nil
   (lambda (_ _)
     (let ((emacs-as-harness-provider-seconds 1)
           (ends nil))
       ; HTTP clients for Emacs, A server that does not read stops Emacs while the request is sent
       (cl-letf (((symbol-function 'doubles--send)
                  (lambda (&rest _)
                    (doubles-advance 1.5)
                    (error "Output file descriptor of emacs-as-harness is closed"))))
         (emacs-as-harness--raw-api-request
          `(((role . "user") (content . ,(make-string 8000000 ?a))))
          #'ignore (lambda (reason) (push reason ends)))
         (raw-api-test--wait-until #'ignore 1.5)
         (assert-equal '("no answer in 1 seconds") ends)
         ; HTTP clients for Emacs, A server that does not read stops Emacs while the request is sent
         (assert-equal 'closed (process-status (car (doubles-connections)))
                       "the connection the send waits on is closed"))))))

; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
; HTTP clients for Emacs, An encrypted connection sometimes never opens
(deftest raw-api-request-connects-again-where-connection-never-opens ()
  (raw-api-test--call-with-server
   nil
   (lambda (endpoint _)
     (let* ((connect (symbol-function 'make-network-process))
            (status (symbol-function 'process-status))
            (first nil)
            (result
             (cl-letf (((symbol-function 'make-network-process)
                        (lambda (&rest arguments)
                          (if first
                              (apply connect arguments)
                            (setq first (apply connect (plist-put (copy-sequence arguments)
                                                                  :sentinel #'ignore))))))
                       ((symbol-function 'process-status)
                        (lambda (process)
                          (if (eq process first) 'connect (funcall status process))))
                       ((symbol-function 'gnutls-peer-status)
                        (lambda (process) (eq process first))))
               (raw-api-test--send endpoint))))
       (assert-equal '((answer "Inspection complete")) (car result))
       (assert-equal 1 (cdr (assq 'requests (raw-api-test--record nil)))
                     "the request is sent once")))))

; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
(deftest raw-api-request-keeps-match-data ()
  (raw-api-test--call-with-server
   nil
   (lambda (endpoint _)
     (let ((emacs-as-harness-provider-endpoint endpoint)
           (emacs-as-harness-model "test-model")
           (ended nil))
       (emacs-as-harness--raw-api-request
        '(((role . "user") (content . "Inspect this project")))
        (lambda (&rest _) (setq ended (string-match "c" "abc")))
        #'ignore)
       (string-match "b" "ab")
       (raw-api-test--wait-until (lambda () ended) 5)
       (assert-equal '(2 1) (list ended (match-beginning 0))
                     "what other code matched is as it was")))))

; BR-51: Nothing goes to another machine without the user's agreement, Example 6
; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
(deftest raw-api-request-uses-no-proxy ()
  (require 'url)
  (require 'url-http)
  (require 'socks)
  (let* ((port "2")
         ; Test doubles in Emacs Lisp, The doubles, tried on the suite
         (url-http-open-connections (make-hash-table :test 'equal))
         (process-environment
          (append (list (concat "http_proxy=http://127.0.0.1:" port)
                        (concat "ALL_PROXY=http://127.0.0.1:" port))
                  process-environment))
         (url-proxy-services (list (cons "http" (concat "127.0.0.1:" port))))
         (proxy-got-nothing
          (lambda (_) (assert-equal nil doubles--fault "the proxy got nothing"))))
    (dolist (url-gateway-method '(native socks))
      (let ((socks-server (list "proxy" "127.0.0.1" (string-to-number port) 5)))
        (assert-equal '((answer "Inspection complete"))
                      (car (raw-api-test--ask nil proxy-got-nothing))
                      (format "the answer comes from the endpoint: %s"
                              url-gateway-method))))
    (raw-api-test--call-with-server
     (list (raw-api-test--completion "Inspection complete") nil)
     (lambda (endpoint request-file)
       (let ((url-proxy-services nil) (process-environment nil)
             (url-proxy-locator (lambda (&rest _) "DIRECT")))
         (kill-buffer (url-retrieve-synchronously (concat endpoint "/other") t t 5)))
       (assert-equal '((no-answer "unreadable answer"))
                     (car (raw-api-test--send endpoint))
                     "the request ends where the connection is dropped")
       (assert-equal 2 (cdr (assq 'requests (raw-api-test--record request-file)))
                     "the request is sent once")
       (funcall proxy-got-nothing request-file)))))

(defvar url-http-real-basic-auth-storage)

; IO-146: OpenAI-style raw API interaction messages, Each field: key
; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
(deftest raw-api-request-sends-no-stored-credentials ()
  (require 'url-http)
  (raw-api-test--call-with-server
   nil
   (lambda (endpoint request-file)
     ; Test doubles in Emacs Lisp, The doubles, tried on the suite
     (let ((url-http-open-connections (make-hash-table :test 'equal)))
       (kill-buffer (url-retrieve-synchronously (concat endpoint "/other") t t 5))
       (let ((url-http-real-basic-auth-storage
              (list (list (nth 1 (split-string endpoint "/+")) '("/" . "c3RvcmVk")))))
         (kill-buffer (url-retrieve-synchronously (concat endpoint "/other") t t 5))
         (assert-equal "Basic c3RvcmVk"
                       (cdr (assq 'authorization (raw-api-test--record request-file)))
                       "Emacs sends the credentials it has stored for the server")
         (raw-api-test--send endpoint)
         (let ((record (raw-api-test--record request-file)))
           (assert-equal "/v1/chat/completions" (cdr (assq 'path record)))
           (assert-equal nil (cdr (assq 'authorization record))
                         "the request has no Authorization header")))))))

(defvar raw-api-test--questions 0)

(defconst raw-api-test--certificate
  (expand-file-name "raw_api_server.pem" raw-api-test--directory))

(defun raw-api-test--call-with-encrypted-server (server-args function)
  "Call FUNCTION with an https endpoint, its port, and the file of requests."
  (raw-api-test--call-with-python-server
   (append (list "tls" raw-api-test--certificate) server-args)
   (lambda (endpoint request-file)
     (let ((noninteractive nil)
           (nsm-settings-file (make-temp-name "/tmp/opencode/raw-api-nsm-"))
           (nsm-permanent-host-settings nil)
           (nsm-temporary-host-settings nil))
       (cl-letf (((symbol-function 'nsm-query-user)
                  (lambda (&rest _)
                    (setq raw-api-test--questions (1+ raw-api-test--questions))
                    "no")))
         (setq raw-api-test--questions 0)
         (funcall function
                  (replace-regexp-in-string "http://127.0.0.1" "https://localhost" endpoint)
                  (string-to-number (nth 2 (split-string endpoint "[:/]+")))
                  request-file))))))

; UI-156: The reply where the model provider gives no answer, case 7
; BR-42: What the user settled in Emacs about secure connections holds for the harness, Example 3
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
; HTTP clients for Emacs, What asks the user about a connection
(deftest raw-api-request-checks-certificates ()
  (raw-api-test--call-with-encrypted-server
   nil
   (lambda (endpoint port request-file)
     (dolist (case '((medium nil) (low nil) (medium t)))
       (let ((network-security-level (car case))
             (gnutls-verify-error (cadr case)))
         (assert-equal '((no-answer "untrusted certificate"))
                       (car (raw-api-test--send endpoint))
                       (format "a certificate Emacs does not trust: %S" case))))
     (let ((gnutls-trustfiles (list raw-api-test--certificate)))
       (assert-equal '((no-answer "untrusted certificate"))
                     (car (raw-api-test--send (format "https://127.0.0.1:%d/v1" port)))
                     "a certificate of another host")
       (assert-equal nil (raw-api-test--record request-file) "nothing was sent")
       (assert-equal '((answer "Inspection complete"))
                     (car (raw-api-test--send endpoint))
                     "a trusted certificate is answered over"))
     (assert-equal 0 raw-api-test--questions "the user is asked nothing"))))

; BR-42: What the user settled in Emacs about secure connections holds for the harness, Example 2
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Examples 1 and 2
; UI-156: The reply where the model provider gives no answer, case 8
; HTTP clients for Emacs, What asks the user about a connection
(deftest raw-api-request-asks-nothing-about-insecure-connection ()
  (raw-api-test--call-with-encrypted-server
   nil
   (lambda (endpoint port request-file)
     (let* ((gnutls-trustfiles (list raw-api-test--certificate))
            (known (list :id (nsm-id "localhost" port) :fingerprints '("sha1:other"))))
       (setq nsm-permanent-host-settings (list known))
       (assert-equal '((no-answer "insecure connection"))
                     (car (raw-api-test--send endpoint))
                     "a certificate that is not the one Emacs knows")
       (assert-equal nil (raw-api-test--record request-file) "nothing was sent")
       (assert-equal 0 raw-api-test--questions "the user is asked nothing")
       (ignore-errors
         (delete-process (open-network-stream "emacs-as-harness" nil "localhost" port
                                              :type 'tls)))
       (assert-equal 1 raw-api-test--questions
                     "Emacs asks about a connection that is not the harness's")
       (let ((network-security-level 'low))
         (assert-equal '((answer "Inspection complete"))
                       (car (raw-api-test--send endpoint))
                       "the same connection where Emacs looks less closely"))
       (setq nsm-permanent-host-settings
             (list (append known '(:conditions (:same-cert)))))
       (assert-equal '((answer "Inspection complete"))
                     (car (raw-api-test--send endpoint))
                     "a connection the user accepted for good is answered over")
       (assert-equal 1 raw-api-test--questions "the user is asked nothing more")))))

; BR-42: What the user settled in Emacs about secure connections holds for the harness, Rule and Examples 1 and 3
; UI-156: The reply where the model provider gives no answer, case 7
; HTTP clients for Emacs, What asks the user about a connection
(deftest raw-api-request-uses-only-certificate-user-accepted ()
  (raw-api-test--call-with-encrypted-server
   nil
   (lambda (endpoint port request-file)
     (cl-letf (((symbol-function 'nsm-query-user) (lambda (&rest _) "session only")))
       (delete-process (open-network-stream "other" nil "localhost" port :type 'tls)))
     (dolist (case '((medium nil) (low nil) (medium t)))
       (let ((network-security-level (car case))
             (gnutls-verify-error (cadr case)))
         (assert-equal '((answer "Inspection complete"))
                       (car (raw-api-test--send endpoint))
                       (format "the certificate the user accepted: %S" case))))
     (let ((accepted (car nsm-temporary-host-settings)))
       (dolist (known (list (plist-put (copy-sequence accepted) :fingerprints '("sha1:other"))
                            (plist-put (copy-sequence accepted) :conditions nil)))
         (setq nsm-temporary-host-settings (list known))
         (dolist (network-security-level '(medium low))
           (assert-equal '((no-answer "untrusted certificate"))
                         (car (raw-api-test--send endpoint))
                         (format "another certificate or fault, %s: %S"
                                 network-security-level known)))))
     (assert-equal 3 (cdr (assq 'requests (raw-api-test--record request-file)))
                   "nothing more was sent")
     (assert-equal 0 raw-api-test--questions "the user is asked nothing"))))

; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; UI-156: The reply where the model provider gives no answer, case 8
; HTTP clients for Emacs, What asks the user about a connection
(deftest raw-api-request-ends-where-connection-check-fails ()
  (raw-api-test--call-with-encrypted-server
   nil
   (lambda (endpoint _ request-file)
     (let ((gnutls-trustfiles (list raw-api-test--certificate)))
       (dolist (condition '(error quit))
         (let ((nsm-tls-post-check-functions
                (list (lambda (&rest _) (signal condition nil)))))
           (assert-equal '((no-answer "insecure connection"))
                         (car (raw-api-test--send endpoint))
                         (format "Emacs's check ends in: %s" condition))))
       (assert-equal nil (raw-api-test--record request-file) "nothing was sent")))))

; UI-156: The reply where the model provider gives no answer, first case
; HTTP clients for Emacs, An encrypted connection sometimes never opens
(deftest raw-api-request-tells-checked-connection-that-closes-unreachable ()
  (let ((process (make-pipe-process :name "raw-api-test" :noquery t
                                    :plist (list 'emacs-as-harness 'unreachable))))
    (unwind-protect
        (progn
          (assert-equal process (emacs-as-harness--verify-connection
                                 (lambda (process &rest _) process)
                                 process "localhost" 443))
          (assert-equal 'unreachable (process-get process 'emacs-as-harness)))
      (delete-process process))))

; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision
; HTTP clients for Emacs, An encrypted connection sometimes never opens
(deftest raw-api-request-leaves-slow-connection-alone ()
  (raw-api-test--call-with-encrypted-server
   '("2.3")
   (lambda (endpoint _ request-file)
     (let ((gnutls-trustfiles (list raw-api-test--certificate)))
       (assert-equal '((answer "Inspection complete"))
                     (car (raw-api-test--send endpoint)))
       (assert-equal 1 (cdr (assq 'connections (raw-api-test--record request-file)))
                     "one connection is made")))))

; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
; UI-156: The reply where the model provider gives no answer, cases 2 to 4
; DD-27: Provider time limit defcustom, ProviderSeconds doc comment
(deftest raw-api-request-ends-before-connection-closes ()
  (dolist (case '(("HTTP/1.1 304 Not Modified\r\n\r\n" (no-answer "HTTP 304"))
                  ("HTTP/1.1 101 Switching Protocols\r\n\r\n" (no-answer "HTTP 101"))
                  ("HTTP/1.1 204 No Content\r\n\r\n" (no-answer "unreadable answer"))
                  ("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n0\r\n\r\n" (no-answer "unreadable answer"))
                  ("HTTP/1.1 100 Continue\r\n\r\n" (no-answer "no answer in 1 seconds"))
                  ("HTTP/1.1 500 Oops\r\nContent-Length: 9\r\n\r\nwhy." (no-answer "HTTP 500"))
                  ("HTTP/1.1 500 Oops\r\nTransfer-Encoding: chunked\r\n\r\n4\r\nwhy.\r\n" (no-answer "HTTP 500"))
                  ("HTTP/1.1 500 Oops\r\n\r\nwhy." (no-answer "HTTP 500"))))
    (let ((emacs-as-harness-provider-seconds 1))
      (assert-equal (list (cadr case))
                    (car (raw-api-test--ask (list (list (car case) 3))))
                    (car case)))))

; IO-146: OpenAI-style raw API interaction messages, Format and Each field: endpoint
; UI-156: The reply where the model provider gives no answer, first case
(deftest raw-api-request-reads-endpoint-address ()
  (dolist (case '(("http://127.0.0.1:8080/v1" nil "127.0.0.1" 8080 "127.0.0.1:8080" "/v1")
                  ("http://127.0.0.1:8080/v1/" nil "127.0.0.1" 8080 "127.0.0.1:8080" "/v1")
                  ("http://localhost" nil "localhost" 80 "localhost" "")
                  ("HTTPS://api.example.com/a/v1" t "api.example.com" 443 "api.example.com" "/a/v1")
                  ("http://[::1]:8080/v1" nil "::1" 8080 "[::1]:8080" "/v1")))
    (assert-equal (cdr case)
                  (let ((address (emacs-as-harness--endpoint-address (car case))))
                    (mapcar (lambda (key) (plist-get address key))
                            '(:tls :host :port :host-header :path)))
                  (car case)))
  (dolist (endpoint '("ftp://127.0.0.1/v1" "http://" "http://a b/v1"
                      "http://127.0.0.1/v1\r\nX: y" "http://[::1/v1"
                      "http://127.0.0.1:0/v1" "http://127.0.0.1:65536/v1"
                      "http://localhost@example.com/v1"
                      "http://localhost:80@example.com/v1"
                      "http://example.com\\@localhost/v1"))
    (assert-equal nil (emacs-as-harness--endpoint-address endpoint) endpoint)))

(defun raw-api-test--read (response size)
  "What a reader gives for RESPONSE in pieces of SIZE bytes, then closed."
  (let ((reader (emacs-as-harness--response-reader))
        (outcome nil))
    (while (and (not outcome) (not (equal response "")))
      (let ((end (min size (length response))))
        (setq outcome (funcall reader (substring response 0 end))
              response (substring response end))))
    (or outcome (funcall reader nil))))

; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
; IO-146: OpenAI-style raw API interaction messages, Format
; HTTP clients for Emacs, What ends an HTTP response
(deftest raw-api-request-reads-response-split-at-any-byte ()
  (let* ((body (encode-coding-string raw-api-test--answer 'utf-8))
         (size (length body))
         (chunk (lambda (part) (format "%x;a=b\r\n%s\r\n" (length part) part)))
         (chunked (concat (funcall chunk (substring body 0 7))
                          (funcall chunk (substring body 7))
                          "0\r\nTrailer: x\r\n\r\n")))
    (dolist (case
             `(("HTTP/1.1 200 OK\r\nContent-Length: %d\r\n\r\n" ,body ,body)
               ("HTTP/1.1 200\r\nCONTENT-LENGTH:%d\r\n\r\n" ,(concat body "more") ,body)
               ("HTTP/1.1 200 OK\r\nContent-Length: %d, 5\r\n\r\n" ,body unreadable)
               ("HTTP/1.1 200 OK\r\nContent-Length: 1%d\r\n\r\n" ,body unreadable)
               ("HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n" "" "")
               ("HTTP/1.0 200 OK\r\n\r\n" ,body ,body)
               ("HTTP/1.1 100 Continue\r\n\r\nHTTP/1.1 103 Early Hints\r\nLink: x\r\n\r\nHTTP/1.1 200 OK\r\n\r\n" ,body ,body)
               ("HTTP/1.1 200 OK\r\ntransfer-encoding: Chunked\r\nContent-Length: 3\r\n\r\n" ,chunked ,body)
               ("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n" ,(substring chunked 0 20) unreadable)
               ("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n" "x\r\n" unreadable)
               ("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n" "1\r\nab\r\n0\r\n\r\n" unreadable)
               ("HTTP/1.1 200 OK\r\nTransfer-Encoding: gzip, chunked\r\n\r\n" ,chunked unreadable)
               ("HTTP/1.1 503 Busy\r\n\r\n" "" (503 . ""))
               ("hello\r\n\r\n" "" unreadable)
               ("" "" unreadable)))
      (let ((response (concat (format (car case) size) (nth 1 case))))
        (dolist (piece (list 1 2 3 7 (max 1 (length response))))
          (assert-equal (nth 2 case) (raw-api-test--read response piece)
                        (format "in pieces of %d: %S" piece response)))))
    (assert-equal '("café — é" nil nil nil) (emacs-as-harness--response-content body)
                  "the content is decoded once whole")))

; IO-125: OpenAI-style raw API response in pieces, Format and Each field
(defun raw-api-test--pieces (text size)
  "What a reader of pieces gives for TEXT in parts of SIZE bytes, then ended, with
its message, the calls of it as lists of their id, type, name, and arguments."
  (let ((reader (emacs-as-harness--piece-reader))
        (bytes (if (multibyte-string-p text) (encode-coding-string text 'utf-8) text))
        (outcome nil))
    (while (not (equal bytes ""))
      (let ((end (min size (length bytes))))
        (setq outcome (funcall reader (substring bytes 0 end))
              outcome (funcall reader "")
              bytes (substring bytes end))))
    (setq outcome (funcall reader nil))
    (pcase-let ((`(,content ,calls ,tokens ,thinking) (funcall reader 'message)))
      (list outcome content
            (mapcar (lambda (call)
                      (let ((function (gethash "function" call)))
                        (list (gethash "id" call) (gethash "type" call)
                              (gethash "name" function) (gethash "arguments" function))))
                    calls)
            tokens thinking))))

(defun raw-api-test--event (json)
  "The lines of an event of JSON."
  (concat "data: " json "\n\n"))

(defun raw-api-test--delta (delta &optional finish)
  "The event of a piece with the fields DELTA, and the finish_reason FINISH."
  (raw-api-test--event
   (format "{\"choices\":[{\"delta\":{%s}%s}]}" delta
           (if finish (format ",\"finish_reason\":\"%s\"" finish) ""))))

; IO-125: OpenAI-style raw API response in pieces, Format, Each field: comment and event, and the first example
; IO-146: OpenAI-style raw API interaction messages, Each field: reasoning_content and usage
; HTTP clients for Emacs, How a model server sends a response in pieces
(deftest raw-api-request-reads-pieces-split-at-any-byte ()
  (let* ((text
          (concat
           "\ufeffdata:{\"choices\":[{\"delta\":{\"role\":\"assistant\",\"reasoning_content\":\"é € 😀\",\"reasoning\":\"other\"}}],\"usage\":null}\r\n\r\n"
           ": hello\r\n"
           "event: piece\nid: 1\nodd: field\n\n"
           (raw-api-test--delta "\"reasoning\":\" more\",\"content\":null,\"odd\":1")
           (raw-api-test--delta "\"content\":\"é€\"")
           "data: {\"choices\":[{\"delta\":{\"content\":\"😀\"},\"finish_reason\":null}]}\r\n\r\n"
           "data: {\"choices\":[{\"delta\":\ndata: {\"content\":\"!\"}}]}\n\n"
           ; IO-125: OpenAI-style raw API response in pieces, "Any field may be null, and then counts as left out"
           (raw-api-test--event "{\"choices\":null,\"usage\":null,\"error\":null}")
           (raw-api-test--event "{\"choices\":[{\"delta\":null,\"finish_reason\":null,\"error\":null}]}")
           (raw-api-test--delta "\"role\":null,\"content\":null,\"refusal\":null,\"reasoning_content\":null,\"reasoning\":5,\"tool_calls\":null")
           (raw-api-test--delta "\"tool_calls\":[{\"index\":0,\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"f\",\"arguments\":\"x\"}}]")
           (raw-api-test--delta "\"tool_calls\":[{\"index\":null,\"id\":null,\"type\":null,\"function\":{\"name\":null,\"arguments\":null}},{\"index\":0,\"function\":null}]")
           (raw-api-test--event "{\"id\":\"x\"}")
           (raw-api-test--event "{\"choices\":[{}]}")
           (raw-api-test--delta "" "stop")
           (raw-api-test--event "{\"choices\":[],\"usage\":{\"total_tokens\":80}}")
           (raw-api-test--event "[DONE]")))
         (expected '(whole "é€😀!" (("c" "function" "f" "x")) 80 "é € 😀 more")))
    (pcase-dolist (`(,name . ,response)
                   `(("line ends as they are written" . ,text)
                     ("CR alone" . ,(replace-regexp-in-string "\r?\n" "\r" text))
                     ("CRLF" . ,(replace-regexp-in-string "\r?\n" "\r\n" text))))
      (let ((bytes (encode-coding-string response 'utf-8))
            (differing nil))
        (cl-loop for size from 1 to (length bytes)
                 unless (equal expected (raw-api-test--pieces bytes size))
                 do (push size differing))
        (assert-equal expected (raw-api-test--pieces bytes (length bytes)) name)
        (assert-equal nil differing (concat name ": the same at every length"))))))

; IO-125: OpenAI-style raw API response in pieces, Each field: index, id, type, name, and arguments, and the second example
(deftest raw-api-request-joins-the-tool-calls-of-pieces ()
  (dolist (row
           '(("two by index, interleaved, the second first"
              ("{\"index\":1,\"id\":\"b\",\"type\":\"other\",\"function\":{\"name\":\"g\",\"arguments\":\"{\"}}"
               "{\"index\":0,\"id\":\"a\",\"function\":{\"name\":\"f\",\"arguments\":\"\"}}"
               "{\"index\":1,\"function\":{\"arguments\":\"}\"}}"
               "{\"index\":0,\"function\":{\"arguments\":\"[]\"}}")
              whole (("a" "function" "f" "[]") ("b" "other" "g" "{}")))
             ("id, type, and name repeated"
              ("{\"index\":0,\"id\":\"a\",\"type\":\"function\",\"function\":{\"name\":\"f\",\"arguments\":\"x\"}}"
               "{\"index\":0,\"id\":\"a\",\"type\":\"z\",\"function\":{\"name\":\"z\",\"arguments\":\"y\"}}")
              whole (("a" "function" "f" "xy")))
             ; IO-125: OpenAI-style raw API response in pieces, Each field: index
             ("another call at the index of one"
              ("{\"index\":0,\"id\":\"a\",\"function\":{\"name\":\"list_files\"}}"
               "{\"index\":0,\"id\":\"b\",\"function\":{\"name\":\"write_file\"}}"
               "{\"index\":0,\"function\":{\"arguments\":\"{}\"}}")
              whole (("a" "function" "list_files" "") ("b" "function" "write_file" "{}")))
             ; IO-125: OpenAI-style raw API response in pieces, Each field: id and name
             ("an empty id and name in a piece that goes on"
              ("{\"index\":0,\"id\":\"a\",\"function\":{\"name\":\"f\",\"arguments\":\"1\"}}"
               "{\"index\":0,\"id\":\"\",\"function\":{\"name\":\"\",\"arguments\":\"2\"}}"
               "{\"id\":\"\",\"function\":{\"name\":\"\",\"arguments\":\"3\"}}")
              whole (("a" "function" "f" "123")))
             ("an empty id and name before they come"
              ("{\"index\":0,\"id\":\"\",\"function\":{\"name\":\"\"}}"
               "{\"index\":0,\"id\":\"a\",\"function\":{\"name\":\"f\",\"arguments\":\"1\"}}")
              whole (("a" "function" "f" "1")))
             ("two calls without index"
              ("{\"id\":\"a\",\"function\":{\"name\":\"f\",\"arguments\":\"1\"}}"
               "{\"function\":{\"arguments\":\"2\"}}"
               "{\"id\":\"b\",\"function\":{\"name\":\"g\",\"arguments\":\"3\"}}")
              whole (("a" "function" "f" "12") ("b" "function" "g" "3")))
             ("a call without arguments"
              ("{\"index\":0,\"id\":\"a\",\"function\":{\"name\":\"f\"}}")
              whole (("a" "function" "f" "")))
             ("a call without an id"
              ("{\"index\":0,\"function\":{\"name\":\"f\"}}")
              unreadable ((nil "function" "f" "")))
             ("a call without a name"
              ("{\"index\":0,\"id\":\"a\"}")
              unreadable (("a" "function" nil "")))
             ("one that goes on where none began"
              ("{\"function\":{\"arguments\":\"x\"}}")
              unreadable nil)))
    (pcase-let ((`(,name ,pieces ,outcome ,calls) row))
      (assert-equal
       (list outcome nil calls nil nil)
       (raw-api-test--pieces
        (concat (mapconcat (lambda (piece)
                             (raw-api-test--delta (format "\"tool_calls\":[%s]" piece)))
                           pieces "")
                (raw-api-test--delta "" "tool_calls"))
        7)
       name))))

; IO-125: OpenAI-style raw API response in pieces, Each field: error, and "The message is whole once a finish_reason or [DONE] has come"
; BR-87: A model's message counts only once it is whole, Rule
(deftest raw-api-request-ends-a-message-in-pieces ()
  (let ((text (raw-api-test--delta "\"content\":\"t\""))
        (finish (raw-api-test--delta "" "stop"))
        (more (raw-api-test--delta "\"content\":\"u\",\"reasoning_content\":\"v\""))
        (error "{\"error\":{\"message\":\"no\"}}")
        (in-choice "{\"choices\":[{\"delta\":{\"content\":\"u\"},\"error\":{\"message\":\"no\"}}]}")
        (bad "{\"error\":\"boom\",\"choices\":[{\"delta\":{\"content\":5}}]}")
        (bad-in-choice "{\"choices\":[{\"delta\":[],\"error\":{\"message\":\"boom\"}}]}")
        (beside "{\"error\":{\"message\":\"no\"},\"choices\":[{\"delta\":{\"content\":\"u\"},\"finish_reason\":\"error\"}]}"))
    (pcase-dolist
        (`(,name ,response ,outcome ,content)
         `(("[DONE] alone, and more after it" (,text "data: [DONE]\r\n\r\n" ,more) whole "t")
           ("a finish_reason, the end" (,text ,finish) whole "t")
           ("a finish_reason, an error" (,text ,finish ,(raw-api-test--event error)) whole "t")
           ("a finish_reason, no JSON" (,text ,finish ,(raw-api-test--event "{")) whole "t")
           ("a finish_reason, more text" (,text ,finish ,more) whole "t")
           ("the end before either" (,text) cut-off "t")
           ("an error before either" (,text ,(raw-api-test--event error) ,more)
            (error . ,error) "t")
           ("an error that is null"
            (,text ,(raw-api-test--event "{\"error\":null,\"choices\":[{\"delta\":{\"content\":\"u\"}}]}"))
            cut-off "tu")
           ("[DONE] without an empty line" (,text "data: [DONE]\n") cut-off "t")
           ("half an event" (,text "data: {\"choices\":[{\"del") cut-off "t")
           ("an error that is a string" (,text ,(raw-api-test--event "{\"error\":\"no\"}"))
            (error . "{\"error\":\"no\"}") "t")
           ; IO-125: OpenAI-style raw API response in pieces, Each field: error
           ("an error in a choice" (,text ,(raw-api-test--event in-choice) ,more)
            (error . ,in-choice) "tu")
           ("an error beside a finish_reason" (,text ,(raw-api-test--event beside) ,more)
            (error . ,beside) "tu")
           ; IO-125: OpenAI-style raw API response in pieces, Each field: refusal
           ("an error beside content that is out of its form"
            (,text ,(raw-api-test--event bad) ,more) (error . ,bad) "t")
           ("an error in a choice whose delta is out of its form"
            (,text ,(raw-api-test--event bad-in-choice) ,more) (error . ,bad-in-choice) "t")
           ("a refusal after content"
            (,text ,(raw-api-test--delta "\"refusal\":\"r\",\"content\":\"u\"") ,finish)
            whole "tur")
           ("a refusal that is a number"
            (,text ,(raw-api-test--delta "\"content\":\"u\",\"refusal\":1") ,finish)
            whole "tu")
           ; IO-125: OpenAI-style raw API response in pieces, Each field: finish_reason
           ("an empty finish_reason in each piece but the last"
            (,(raw-api-test--delta "\"content\":\"t\"" "")
             ,(raw-api-test--delta "\"content\":\"u\"" "")
             ,finish)
            whole "tu")
           ("an empty finish_reason in each, then [DONE]"
            (,(raw-api-test--delta "\"content\":\"t\"" "")
             ,(raw-api-test--delta "\"content\":\"u\"" "")
             "data: [DONE]\n\n")
            whole "tu")
           ,@(mapcar (lambda (reason)
                       (list reason (list text (raw-api-test--delta "" reason) more finish)
                             'broke-off "t"))
                     '("error" "network_error" "abort" "aborted" "server_interrupted"
                       "insufficient_system_resource"))
           ("the provider broke off, and nothing before it"
            (,(raw-api-test--delta "" "abort") ,more)
            broke-off nil)))
      (assert-equal (list outcome content nil nil nil)
                    (raw-api-test--pieces (apply #'concat response) 5)
                    name)))
  (let ((reader (emacs-as-harness--piece-reader)))
    (funcall reader (encode-coding-string (raw-api-test--delta "" "stop") 'utf-8))
    ; BR-87: A model's message counts only once it is whole, Rule
    (assert-equal '(whole whole whole)
                  (list (funcall reader 'whole) (funcall reader nil) (funcall reader nil))
                  "whole while more may come, and the same however often it is ended")))

; IO-146: OpenAI-style raw API interaction messages, Each field: finish_reason
; IO-125: OpenAI-style raw API response in pieces, Each field: finish_reason, and "after the finish_reason \"length\" too, waits for the usage"
; UI-156: The reply where the model provider gives no answer, case 11, "whatever came after"
; BR-87: A model's message counts only once it is whole, Rule
(deftest raw-api-request-tells-what-a-length-makes-of-pieces ()
  (let* ((text (raw-api-test--delta "\"content\":\"t\""))
         (length (raw-api-test--delta "" "length"))
         (usage (raw-api-test--event "{\"choices\":[],\"usage\":{\"total_tokens\":80}}"))
         (done (raw-api-test--event "[DONE]"))
         (call (lambda (arguments)
                 (raw-api-test--delta
                  (format "\"tool_calls\":[{\"index\":0,\"id\":\"c\",\"function\":{\"name\":\"f\",\"arguments\":\"%s\"}}]"
                          arguments)))))
    (pcase-dolist
        (`(,name ,response ,expected)
         `(("text" (,text ,length) (out-of-tokens "t" nil nil nil))
           ("half a Tool request" (,(funcall call "{") ,length) (out-of-tokens nil nil nil nil))
           ("a Tool request without a name"
            (,(raw-api-test--delta "\"tool_calls\":[{\"index\":0}]") ,length)
            (out-of-tokens nil nil nil nil))
           ("a whole Tool request" (,(funcall call "{}") ,length) (out-of-tokens nil nil nil nil))
           ("a refusal" (,(raw-api-test--delta "\"refusal\":\"r\"" "length")) (out-of-tokens "r" nil nil nil))
           ("only thinking" (,(raw-api-test--delta "\"reasoning_content\":\"v\"" "length"))
            (whole nil nil nil "v"))
           ("only blanks" (,(raw-api-test--delta "\"content\":\" \\n \"" "length"))
            (whole " \n " nil nil nil))
           ("nothing" (,length) (whole nil nil nil nil))
           ("then usage and [DONE]" (,text ,length ,usage ,done) (out-of-tokens "t" nil 80 nil))
           ("then [DONE]" (,text ,length ,done) (out-of-tokens "t" nil nil nil))
           ("then an error" (,text ,length ,(raw-api-test--event "{\"error\":{\"message\":\"no\"}}"))
            (out-of-tokens "t" nil nil nil))
           ("then no JSON" (,text ,length ,(raw-api-test--event "{")) (out-of-tokens "t" nil nil nil))
           ("then another finish_reason"
            (,text ,length ,(raw-api-test--delta "\"content\":\"u\"" "stop"))
            (out-of-tokens "t" nil nil nil))))
      (assert-equal expected (raw-api-test--pieces (apply #'concat response) 5) name))
    (let ((reader (emacs-as-harness--piece-reader)))
      (funcall reader (encode-coding-string text 'utf-8))
      (assert-equal nil (funcall reader 'whole) "not yet settled")
      (funcall reader (encode-coding-string length 'utf-8))
      (assert-equal '(out-of-tokens out-of-tokens)
                    (list (funcall reader 'whole) (funcall reader nil))
                    "settled as out of tokens, and ended so"))))

; IO-146: OpenAI-style raw API interaction messages, Each field: finish_reason and content
; UI-156: The reply where the model provider gives no answer, cases 11 and 13
(deftest raw-api-request-reads-what-a-finish-reason-makes ()
  (let ((call "[{\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"look\",\"arguments\":\"{}\"}}]")
        (cut '((role . "assistant") (content . "x") (cut_off . t)))
        (choice (lambda (reason message &optional more)
                  (format "{\"choices\":[{\"finish_reason\":%s,\"message\":%s}]%s}"
                          reason message (or more "")))))
    (pcase-dolist
        (`(,name ,body ,end)
         `(,@(mapcar (lambda (reason)
                       (list reason (funcall choice (format "\"%s\"" reason) "{\"content\":\"x\"}")
                             `(no-answer "the provider broke it off" ,cut)))
                     '("error" "network_error" "abort" "aborted" "server_interrupted"
                       "insufficient_system_resource"))
           ("the provider broke off, and says why"
            ,(funcall choice "\"error\"" "{\"content\":\"x\"}" ",\"error\":{\"message\":\"no\"}")
            (no-answer "no" ,cut))
           ("length, with text" ,(funcall choice "\"length\"" "{\"content\":\"x\"}")
            (no-answer "the model ran out of tokens" ,cut))
           ("length, with a Tool request"
            ,(funcall choice "\"length\"" (format "{\"content\":\"x\",\"tool_calls\":%s}" call))
            (no-answer "the model ran out of tokens" ,cut))
           ("length, with half a Tool request"
            ,(funcall choice "\"length\"" "{\"tool_calls\":[{\"id\":\"c\"}]}")
            (no-answer "the model ran out of tokens"
                       ((role . "assistant") (content) (cut_off . t))))
           ("length, with thinking alone"
            ,(funcall choice "\"length\"" "{\"reasoning_content\":\"v\"}") (answer nil "v"))
           ("length, with blanks" ,(funcall choice "\"length\"" "{\"content\":\" \"}") (answer " "))
           ("length, with nothing" ,(funcall choice "\"length\"" "{}") (answer nil))
           ,@(mapcar (lambda (reason)
                       (list reason (funcall choice reason "{\"content\":\"x\"}") '(answer "x")))
                     '("null" "\"\"" "\"stop\"" "\"tool_calls\"" "\"odd\""))))
      (assert-equal (list end) (car (raw-api-test--ask (list body))) name))))

; IO-125: OpenAI-style raw API response in pieces, Format and Example, refused
; BR-87: A model's message counts only once it is whole, Rule
(deftest raw-api-request-takes-no-piece-out-of-its-form ()
  (pcase-dolist
      (`(,name . ,event)
       `(("an array" . ,(raw-api-test--event "[1]"))
         ("a number" . ,(raw-api-test--event "1"))
         ("a number as content" . ,(raw-api-test--delta "\"content\":1"))
         ("arguments that are an object"
          . ,(raw-api-test--delta "\"tool_calls\":[{\"index\":0,\"function\":{\"arguments\":{}}}]"))
         ("bytes that are no UTF-8" . ,(raw-api-test--delta "\"content\":\"\xff\""))
         ("data alone" . "data:\n\n")
         ; IO-125: OpenAI-style raw API response in pieces, Each field: event
         ("a string over two data lines"
          . "data: {\"choices\":[{\"delta\":{\"content\":\"a\ndata: b\"}}]}\n\n")))
    (let ((got (raw-api-test--pieces
                (concat (encode-coding-string (raw-api-test--delta "\"content\":\"t\"") 'utf-8)
                        (if (multibyte-string-p event) (encode-coding-string event 'utf-8) event))
                4096)))
      (assert-equal '(unreadable "t" nil nil) (list (nth 0 got) (nth 1 got) (nth 3 got) (nth 4 got))
                    name))))

; IO-125: OpenAI-style raw API response in pieces, "A line, or the data of an event, of more than 16 MiB"
(deftest raw-api-request-bounds-a-line-and-an-event-of-pieces ()
  (assert-equal (* 16 1024 1024) emacs-as-harness--piece-bytes)
  (let* ((emacs-as-harness--piece-bytes 60)
         (text (raw-api-test--delta "\"content\":\"t\""))
         (finish (raw-api-test--delta "" "stop"))
         (comment (lambda (length) (concat ":" (make-string (1- length) ?x) "\n")))
         (event (lambda (spaces)
                  (concat "data: {\"choices\":[]" (make-string 17 ?\s) "\n"
                          "data: " (make-string spaces ?\s) "}\n\n"))))
    (pcase-dolist
        (`(,name ,response ,outcome)
         `(("a line at the bound" (,text ,(funcall comment 60) ,finish) whole)
           ("a line one byte over" (,text ,(funcall comment 61) ,finish) unreadable)
           ("an event at the bound" (,text ,(funcall event 28) ,finish) whole)
           ("one byte over with its line feed" (,text ,(funcall event 29) ,finish) unreadable)
           ("a line over once whole" (,text ,finish ,(funcall comment 61)) whole)
           ("an event over once whole" (,text ,finish ,(funcall event 29)) whole)))
      (dolist (size (list 7 4096))
        (assert-equal (list outcome "t" nil nil nil)
                      (raw-api-test--pieces (apply #'concat response) size)
                      (format "%s, in parts of %d" name size))))
    (assert-equal 'unreadable
                  (funcall (emacs-as-harness--piece-reader) (concat ":" (make-string 60 ?x)))
                  "before the line has ended")))

(defun raw-api-test--stream (response &optional size)
  "What a reader of a response with a reader of pieces gives for RESPONSE in
parts of SIZE bytes, or in one. Return the outcome, or nil while more is to
come, and both readers."
  (let* ((pieces (emacs-as-harness--piece-reader))
         (reader (emacs-as-harness--response-reader pieces))
         (size (or size (max 1 (length response))))
         (outcome nil))
    (while (and (not outcome) (not (equal response "")))
      (let ((end (min size (length response))))
        (setq outcome (funcall reader (substring response 0 end))
              response (substring response end))))
    (list outcome reader pieces)))

; IO-125: OpenAI-style raw API response in pieces, Format and "The message is whole once a finish_reason or [DONE] has come"
; BR-87: A model's message counts only once it is whole, Rule
; HTTP clients for Emacs, What ends an HTTP response
(deftest raw-api-request-takes-a-response-in-pieces-for-whole-from-its-finish-reason ()
  (let* ((until (concat (raw-api-test--delta "\"content\":\"t\"")
                        (raw-api-test--delta "\"tool_calls\":[{\"index\":0,\"id\":\"c\",\"function\":{\"name\":\"f\",\"arguments\":\"{}\"}}]")
                        (raw-api-test--delta "" "tool_calls")))
         (body (concat until
                       (raw-api-test--event "{\"choices\":[],\"usage\":{\"total_tokens\":80}}")
                       (raw-api-test--event "[DONE]")))
         (head "HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\n")
         (chunk (lambda (part) (format "%x\r\n%s\r\n" (length part) part)))
         (chunked (concat head "Transfer-Encoding: chunked\r\n\r\n")))
    (pcase-dolist
        (`(,name ,response ,from)
         (list (list "until the end" (concat head "\r\n" body)
                     (+ (length head) 2 (length until)))
               (list "by length"
                     (format "%sContent-Length: %d\r\n\r\n%s" head (length body) body)
                     (+ (length (format "%sContent-Length: %d\r\n\r\n" head (length body)))
                        (length until)))
               (list "in chunks"
                     (concat chunked
                             (mapconcat chunk (seq-partition body 7) "")
                             "0\r\n\r\n")
                     (let ((last (1- (length until))))
                       (+ (length chunked) (* 12 (/ last 7)) 3 (% last 7) 1)))))
      (dolist (ending '(nil late))
        (let ((wrong nil))
          (dotimes (cut (1+ (length response)))
            (pcase-let ((`(,outcome ,reader ,_)
                         (raw-api-test--stream (substring response 0 cut))))
              (unless (eq (eq (or outcome (funcall reader ending)) 'whole) (<= from cut))
                (push cut wrong))))
          (assert-equal nil wrong (format "%s, then %S: whole from byte %d on" name ending from))))
      (pcase-let ((`(,outcome ,_ ,pieces) (raw-api-test--stream response 1)))
        (assert-equal '(whole "t" 80)
                      (list outcome
                            (car (funcall pieces 'message))
                            (nth 2 (funcall pieces 'message)))
                      (concat name ", byte by byte"))))
    (let ((late (raw-api-test--delta "\"content\":\"t\"")))
      (pcase-dolist
          (`(,name ,response ,expected)
           `(("a bad chunk size before the finish_reason"
              ,(concat chunked (funcall chunk late) "zz\r\n") unreadable)
             ("a bad chunk size after it"
              ,(concat chunked (funcall chunk until) "zz\r\n") whole)
             ("no line end after a chunk before it" ,(concat chunked "1\r\nab\r\n") unreadable)
             ("no line end after a chunk after it"
              ,(concat chunked (funcall chunk until) "1\r\nab\r\n") whole)
             ("no line end after a chunk, out of tokens"
              ,(concat chunked (funcall chunk (concat late (raw-api-test--delta "" "length")))
                       "1\r\nab\r\n")
              out-of-tokens)
             ("a Content-Type that only begins like it"
              ,(format "HTTP/1.1 200 OK\r\nContent-Type: text/event-streams\r\nContent-Length: %d\r\n\r\n%s"
                       (length body) body)
              ,body)
             ("Content-Type in capitals, with a charset"
              ,(concat "HTTP/1.1 200 OK\r\ncontent-TYPE:TEXT/Event-Stream; charset=UTF-8\r\n\r\n" body)
              whole)
             ("status 500"
              "HTTP/1.1 500 No\r\nContent-Type: text/event-stream\r\nContent-Length: 4\r\n\r\nwhy."
              (500 . "why."))
             ("JSON"
              "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 2\r\n\r\n{}"
              "{}")))
        (assert-equal expected (car (raw-api-test--stream response)) name)))))

; DD-26: Streaming defcustom
; IO-146: OpenAI-style raw API interaction messages, Format and Each field: stream
(deftest raw-api-request-asks-for-pieces-by-the-setting ()
  (assert-equal t (default-value 'emacs-as-harness-streaming) "pieces are asked for by default")
  (let ((emacs-as-harness-enabled-tools nil)
        (messages '(((role . "user") (content . "Look"))))
        (plain "{\"model\":\"test-model\",\"messages\":[{\"role\":\"user\",\"content\":\"Look\"}]"))
    (let ((emacs-as-harness-streaming t))
      (assert-equal (concat plain ",\"stream\":true,\"stream_options\":{\"include_usage\":true}}")
                    (raw-api-test--body-of messages)))
    (let ((emacs-as-harness-streaming nil))
      (assert-equal (concat plain "}") (raw-api-test--body-of messages)))))

; IO-133: The events an Extension can follow, Each field: type
(deftest raw-api-request-tells-as-text-or-thinking-comes-in-pieces ()
  (let* ((told 0)
         (reader (emacs-as-harness--piece-reader (lambda () (cl-incf told))))
         (other (emacs-as-harness--piece-reader)))
    (pcase-dolist
        (`(,name ,input ,calls)
         `(("a role" ,(raw-api-test--delta "\"role\":\"assistant\"") 0)
           ("an empty text" ,(raw-api-test--delta "\"content\":\"\",\"reasoning_content\":\"\"") 0)
           ("a part of a Tool request"
            ,(raw-api-test--delta "\"tool_calls\":[{\"index\":0,\"id\":\"c\",\"function\":{\"name\":\"f\",\"arguments\":\"{}\"}}]")
            0)
           ("a comment" ":still here\n\n" 0)
           ("the usage" ,(raw-api-test--event "{\"choices\":[],\"usage\":{\"total_tokens\":8}}") 0)
           ("thinking" ,(raw-api-test--delta "\"reasoning_content\":\"h\"") 1)
           ("text" ,(raw-api-test--delta "\"content\":\"a\"") 1)
           ("both" ,(raw-api-test--delta "\"content\":\"b\",\"reasoning_content\":\"m\"") 1)
           ("a refusal" ,(raw-api-test--delta "\"refusal\":\"c\"") 1)))
      (setq told 0)
      (funcall reader input)
      (funcall other input)
      (assert-equal calls told name)
      (funcall reader 'message)
      (funcall reader 'text))
    (assert-equal '("abc" "hm") (funcall reader 'text) "what came, asked for in between")
    (assert-equal (prin1-to-string (funcall other 'message)) (prin1-to-string (funcall reader 'message))
                  "a reader asked in between gives the same as one not asked")))

; BR-99: A provider's key goes to that provider alone, Rule and Example 3
; HTTP clients for Emacs, Where a key shows that a response repeats
(deftest raw-api-request-writes-no-key-with-a-reader-of-pieces ()
  (let* ((key (concat "sk-made-" "up"))
         (one (emacs-as-harness--piece-reader))
         (two (emacs-as-harness--piece-reader)))
    (funcall one (raw-api-test--delta (format "\"content\":\"%s\"" key)))
    (funcall one (concat "data: {\"" key))
    (assert-equal (cons 'error (format "{\"error\":\"%s\"}" key))
                  (funcall two (raw-api-test--event (format "{\"error\":\"%s\"}" key))))
    (let ((print-circle t))
      (assert-equal nil (string-search key (prin1-to-string
                                            (lambda () (list (funcall one nil)
                                                             (funcall two nil)))))
                    "what holds the readers is written without it"))))

; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
; UI-156: The reply where the model provider gives no answer, case 2
; HTTP clients for Emacs, What ends an HTTP response
(deftest raw-api-request-reads-body-of-http-error ()
  (dolist (case
           '(("HTTP/1.1 400 Bad\r\nContent-Length: 4\r\n\r\nwhy.more" (400 . "why."))
             ("HTTP/1.1 500 Oops\r\nTransfer-Encoding: chunked\r\n\r\n2\r\nwh\r\n2\r\ny.\r\n0\r\n\r\n" (500 . "why."))
             ("HTTP/1.1 100 Continue\r\n\r\nHTTP/1.1 404 No\r\n\r\nwhy." (404 . "why."))
             ("HTTP/1.1 400 Bad\r\nContent-Length: 9\r\n\r\nwhy." 400)
             ("HTTP/1.1 400 Bad\r\nTransfer-Encoding: chunked\r\n\r\n4\r\nwhy.\r\n" 400)
             ("HTTP/1.1 400 Bad\r\nTransfer-Encoding: chunked\r\n\r\nx\r\n" 400)
             ("HTTP/1.1 400 Bad\r\nTransfer-Encoding: gzip\r\n\r\nwhy." 400)))
    (dolist (piece (list 1 2 3 7 (length (car case))))
      (assert-equal (cadr case) (raw-api-test--read (car case) piece)
                    (format "in pieces of %d: %S" piece (car case))))))

; IO-123: OpenAI-style raw API error response, Format, Each field: message, and the paragraph on the writer
; Emacs Lisp HTTP and JSON interfaces, What json-parse-string refuses
(deftest raw-api-request-reads-error-message ()
  (dolist (case
           `(("{\"error\":{\"message\":\"This model does not support tools.\"}}"
              "This model does not support tools.")
             (,(encode-coding-string "{\"error\":{\"message\":\"café\",\"code\":400},\"id\":1}" 'utf-8)
              "café")
             ("<h1>Bad Request</h1>" nil)
             ("" nil)
             ("{\"error\":\"This model does not support tools.\"}"
              "This model does not support tools.")
             ("{\"error\":{\"message\":7}}" nil)
             ("{\"error\":{\"message\":\"caf\xe9\"}}" nil)))
    (assert-equal (cadr case) (emacs-as-harness--error-message (car case))
                  (format "the message of: %S" (car case)))))

; BR-42: What the user settled in Emacs about secure connections holds for the harness, Example 3
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision and Consequences
(deftest raw-api-request-ends-where-harness-is-unloaded ()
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

(defvar raw-api-test--home nil
  "The home directory of the test's own, where there is one.")

(defun raw-api-test--call-with-home (function)
  "Call FUNCTION with the path of the file of agreements, in a home directory of
the test's own: the one there is, or one made for the call, with no agreement
held in Emacs."
  (cl-flet ((call ()
              (funcall function (expand-file-name
                                 (concat emacs-as-harness--kept-directory "agreed-providers")))))
    (if raw-api-test--home
        (call)
      (let* ((raw-api-test--home (make-temp-file "raw-api-home-" t))
             (emacs-as-harness--kept-directory "~/.emacs.d/emacs-as-harness/")
             (emacs-as-harness--held nil)
             (emacs-as-harness--not-kept nil)
             (default-directory (expand-file-name default-directory))
             (process-environment (cons (concat "HOME=" raw-api-test--home)
                                        process-environment)))
        (unwind-protect
            (call)
          (delete-directory raw-api-test--home t))))))

(defun raw-api-test--call-with-question (endpoint answer &optional provider)
  "The questions asked, what was then sent, and why nothing came, for PROVIDER,
or where there is none, for the one the defcustoms give, whose endpoint is
ENDPOINT. ANSWER is called with nothing for the user's answer."
  (let ((emacs-as-harness-provider-endpoint endpoint)
        (emacs-as-harness-model "test-model")
        (questions nil)
        (sent nil)
        (reasons nil))
    (cl-letf (((symbol-function 'yes-or-no-p)
               (lambda (question)
                 (push question questions)
                 (assert-equal nil use-dialog-box "it is asked in the minibuffer")
                 (assert-equal nil sent "nothing is sent before the answer")
                 (funcall answer)))
              ((symbol-function 'emacs-as-harness--http-request)
               (lambda (endpoint _ body &rest _)
                 (push (list endpoint
                             (cdr (assq 'model (raw-api-test--json-from-string body))))
                       sent))))
      (raw-api-test--call-with-home
       (lambda (_)
         (emacs-as-harness--raw-api-request
          '(((role . "user") (content . "Inspect this project")))
          #'ignore (lambda (reason) (push reason reasons)) nil provider))))
    (list questions sent reasons)))

; UC-110: Get the model's answer in a Conversation, Main success scenario step 1
; DD-18: Model provider, Provider doc comment
; BR-51: Nothing goes to another machine without the user's agreement, Example 1
(deftest raw-api-request-goes-to-the-provider-it-is-made-for ()
  (assert-equal '(nil (("http://127.0.0.1:2/v1" "example-model")) nil)
                (raw-api-test--call-with-question
                 "https://api.example.com/v1" #'ignore
                 '("work" :endpoint "http://127.0.0.1:2/v1" :model "example-model"))
                "it goes to that provider, for its model, and nothing is asked"))

; BR-51: Nothing goes to another machine without the user's agreement, Example 1
(deftest raw-api-request-asks-nothing-about-this-machine ()
  (dolist (host '("localhost" "LocalHost:8080" "127.0.0.1" "127.255.255.254:8080" "[::1]"))
    (let ((endpoint (format "http://%s/v1" host)))
      (assert-equal `(nil ((,endpoint "test-model")) nil)
                    (raw-api-test--call-with-question endpoint #'ignore)
                    host))))

; BR-51: Nothing goes to another machine without the user's agreement, Rule and Example 2
; UI-156: The reply where the model provider gives no answer, case 5
; DD-18: Model provider, name
(deftest raw-api-request-sends-nothing-without-agreement ()
  (dolist (host '("api.example.com" "localhost." "localhost.example.com" "127.0.0.1.example.com"
                  "127.1" "127.0.0.256" "0x7f000001" "2130706433" "0.0.0.0" "10.127.0.0.1"
                  "[::ffff:127.0.0.1]" "[::]" "[::1:1]"))
    (dolist (answer (list #'ignore
                          (lambda () (signal 'quit nil))
                          (lambda () (error "No terminal"))))
      (let ((given (raw-api-test--call-with-question (format "http://%s/v1" host) answer)))
        (assert-equal 1 (length (car given)) host)
        (assert-equal (list nil (list (concat "you did not agree to use "
                                              (string-trim host "\\[" "]"))))
                      (cdr given) host)))))

; UI-165: The question before a provider on another machine is used, cases 1 and 2
; BR-51: Nothing goes to another machine without the user's agreement, Rule
(deftest raw-api-request-sends-to-what-the-user-agreed-to ()
  (dolist (case '(("https://api.example.com/v1"
                   "api.example.com is another machine. It is told the name of every Buffer, and can be sent any Buffer, variable, library, or Project file. Use it? ")
                  ("http://models.example.com:8080/v1"
                   "models.example.com is another machine. It is told the name of every Buffer, and can be sent any Buffer, variable, library, or Project file. The connection is not encrypted. Use it? ")))
    (assert-equal `((,(cadr case)) ((,(car case) "test-model")) nil)
                  (raw-api-test--call-with-question
                   (car case)
                   (lambda ()
                     (setq emacs-as-harness-provider-endpoint "http://other.example.com/v1"
                           emacs-as-harness-model "other-model")
                     t)))))

; UI-165: The question before a provider on another machine is used, its words and case 2
; BR-51: Nothing goes to another machine without the user's agreement, Rule and Example 2
(deftest raw-api-request-asks-about-a-listed-provider-by-its-name ()
  (dolist (case '(("https://api.example.com/v1"
                   "work is on api.example.com. It is told the name of every Buffer, and can be sent any Buffer, variable, library, or Project file. Use it? ")
                  ("http://api.example.com/v1"
                   "work is on api.example.com. It is told the name of every Buffer, and can be sent any Buffer, variable, library, or Project file. The connection is not encrypted. Use it? ")))
    (assert-equal `((,(cadr case)) ((,(car case) "example-model")) nil)
                  (raw-api-test--call-with-question
                   "http://127.0.0.1:9/v1" (lambda () t)
                   (list "work" :endpoint (car case) :model "example-model")))))

; UI-156: The reply where the model provider gives no answer, case 5
; DD-18: Model provider, name
; BR-51: Nothing goes to another machine without the user's agreement, Rule and Example 2
(deftest raw-api-request-names-a-listed-provider-where-user-does-not-agree ()
  (dolist (answer (list #'ignore (lambda () (signal 'quit nil))))
    (assert-equal '(nil ("you did not agree to use work"))
                  (cdr (raw-api-test--call-with-question
                        "http://127.0.0.1:9/v1" answer
                        '("work" :endpoint "https://api.example.com/v1"
                          :model "example-model"))))))

(defun raw-api-test--asked-p (endpoint &optional answer)
  "Whether the user is asked about ENDPOINT, where ANSWER is the answer."
  (let ((given (raw-api-test--call-with-question endpoint (lambda () answer))))
    (assert-equal (and (or answer (null (car given))) (list (list endpoint "test-model")))
                  (nth 1 given))
    (and (car given) t)))

; BR-51: Nothing goes to another machine without the user's agreement, Examples 3, 4, and 7
; IO-81: Where agreements to providers are kept, Format and the paragraph on the writer
(deftest raw-api-request-keeps-agreement-until-withdrawn ()
  (raw-api-test--call-with-home
   (lambda (file)
     (let ((one "https://api.example.com/v1") (other "https://api.example.com/v2"))
       (assert-equal t (raw-api-test--asked-p one))
       (assert-equal nil (file-exists-p file) "no agreement is kept where none is given")
       (assert-equal t (raw-api-test--asked-p one t))
       (assert-equal nil (raw-api-test--asked-p one))
       (assert-equal t (raw-api-test--asked-p other t))
       (assert-equal nil (raw-api-test--asked-p one) "changed back")
       (assert-equal (concat one "\n" other "\n") (raw-api-test--file-string file))
       (write-region (concat other "\n") nil file nil 'quiet)
       (assert-equal t (raw-api-test--asked-p one) "its line is removed")
       (assert-equal nil (raw-api-test--asked-p other))))))

; IO-81: Where agreements to providers are kept, Format and Each field
; BR-51: Nothing goes to another machine without the user's agreement, Rule
(deftest raw-api-request-reads-agreements-edited-by-hand ()
  (raw-api-test--call-with-home
   (lambda (file)
     (make-directory (file-name-directory file) t)
     (dolist (case '((nil "https://a.example/v1")
                     (nil "https://b.example/v1\r\nhttps://a.example/v1\r\n")
                     (nil "\n\xff\nhttps://a.example/v1\nwork\n")
                     (t "")
                     (t "a.example\n")
                     (t "#https://a.example/v1\n")
                     (t "https://a.example/v1/\nhttps://a.example/v10\nHTTPS://a.example/v1\n")))
       (let ((coding-system-for-write 'no-conversion))
         (write-region (cadr case) nil file nil 'quiet))
       (assert-equal (car case) (raw-api-test--asked-p "https://a.example/v1")
                     (format "%S" (cadr case)))))))

; IO-81: Where agreements to providers are kept, the paragraph on the writer
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
(deftest raw-api-request-keeps-the-other-agreements ()
  (raw-api-test--call-with-home
   (lambda (file)
     (make-directory (file-name-directory file) t)
     (let ((text (string-to-multibyte
                  "https://b.example/v1\r\n\xff\r\nhttps://c.example/v1"))
           (one "https://a.example/v1")
           (bytes (lambda ()
                    (let ((coding-system-for-read 'no-conversion))
                      (raw-api-test--file-string file)))))
       (let ((coding-system-for-write 'no-conversion))
         (write-region text nil file nil 'quiet))
       (let ((buffer (find-file-noselect file)))
         (unwind-protect
             (progn
               (with-current-buffer buffer (insert "not saved"))
               (let ((coding-system-for-write 'no-conversion))
                 (write-region text nil file nil 'quiet))
               (set-file-times file (time-add nil 60))
               (cl-letf (((symbol-function 'userlock--ask-user-about-supersession-threat)
                          (lambda (&rest _) (error "Emacs asks about the open file"))))
                 (assert-equal t (raw-api-test--asked-p one t))))
           (with-current-buffer buffer (set-buffer-modified-p nil))
           (kill-buffer buffer)))
       (assert-equal (concat text "\n" one "\n") (funcall bytes))
       (assert-equal (list file) (directory-files (file-name-directory file) t "[a-z]"))
       (emacs-as-harness--keep-agreement one)
       (assert-equal (concat text "\n" one "\n") (funcall bytes)
                     "an agreement is there once, so that one line withdraws it")
       (set-file-modes file 0)
       (assert-equal t (raw-api-test--asked-p one t) "the file cannot be read")
       (set-file-modes file #o600)
       (assert-equal (concat text "\n" one "\n") (funcall bytes)
                     "what cannot be read is not written over")))))

(defun raw-api-test--said (function)
  "What the echo area shows in turn while FUNCTION runs."
  (let ((shown nil))
    (cl-letf (((symbol-function 'message)
               (lambda (&rest arguments)
                 (push (apply #'format-message arguments) shown)))
              ((symbol-function 'current-message) (lambda () (car shown))))
      (funcall function))
    (reverse shown)))

(defun raw-api-test--asked-of-work-p (endpoint)
  "Whether the user, who agrees, is asked about a provider named work at
ENDPOINT, which the request then goes to."
  (let ((given (raw-api-test--call-with-question
                "http://127.0.0.1:9/v1" (lambda () t)
                (list "work" :endpoint endpoint :model "example-model"))))
    (assert-equal (list (list endpoint "example-model")) (nth 1 given))
    (and (car given) t)))

; BR-51: Nothing goes to another machine without the user's agreement, Rule and Example 4
; IO-81: Where agreements to providers are kept, Format and the paragraph on the writer
; UI-48: The reply where an agreement to a provider cannot be kept
(deftest raw-api-request-keeps-agreement-to-an-endpoint-not-a-name ()
  (raw-api-test--call-with-home
   (lambda (file)
     (let ((one "https://api.example.com/v1") (other "https://api.example.com/v2"))
       (assert-equal t (raw-api-test--asked-p one t))
       (assert-equal nil (raw-api-test--asked-of-work-p one) "the same endpoint")
       (assert-equal t (raw-api-test--asked-of-work-p other) "another endpoint")
       (assert-equal (concat one "\n" other "\n") (raw-api-test--file-string file)
                     "the file holds endpoints, and no name")
       (set-file-modes file #o400)
       (assert-equal
        '("Your agreement to api.example.com is not kept: ~/.emacs.d/emacs-as-harness/agreed-providers cannot be written.")
        (raw-api-test--said
         (lambda ()
           (assert-equal t (raw-api-test--asked-of-work-p
                            "https://api.example.com/v3")))))
       (set-file-modes file #o600)))))

; BR-51: Nothing goes to another machine without the user's agreement, Rule and Example 8
; UI-48: The reply where an agreement to a provider cannot be kept
(deftest raw-api-request-holds-agreement-it-cannot-keep ()
  (raw-api-test--call-with-home
   (lambda (file)
     (let ((one "https://api.example.com/v1") (other "https://api.example.com/v2"))
       (make-directory (file-name-directory file) t)
       (write-region "https://b.example/v1\n" nil file nil 'quiet)
       (set-file-modes file #o400)
       (assert-equal
        '("Your agreement to api.example.com is not kept: ~/.emacs.d/emacs-as-harness/agreed-providers cannot be written.")
        (raw-api-test--said
         (lambda () (assert-equal t (raw-api-test--asked-p one t)))))
       (assert-equal nil (raw-api-test--asked-p one))
       (assert-equal t (raw-api-test--asked-p other) "another endpoint is asked about")
       (set-file-modes file #o600)
       (assert-equal nil (raw-api-test--asked-p one) "it holds until Emacs ends")
       (assert-equal "https://b.example/v1\n" (raw-api-test--file-string file)
                     "it is not written later by itself")
       (let ((emacs-as-harness--held nil))
         (assert-equal t (raw-api-test--asked-p one) "a later Emacs asks again"))
       (delete-file file)
       (set-file-modes (file-name-directory file) #o500)
       (raw-api-test--said
        (lambda () (assert-equal t (raw-api-test--asked-p other t))))
       (set-file-modes (file-name-directory file) #o700)
       (write-region "https://b.example/v1\n" nil file nil 'quiet)
       (assert-equal nil (raw-api-test--asked-p other) "there was no file")))))

; BR-51: Nothing goes to another machine without the user's agreement, Rule
; IO-81: Where agreements to providers are kept, the paragraph on the writer
(deftest raw-api-request-sends-nothing-over-withdrawn-agreement-it-held ()
  (raw-api-test--call-with-home
   (lambda (file)
     (let ((one "https://api.example.com/v1"))
       (make-directory (file-name-directory file) t)
       (dolist (modes '(#o400 0))
         (write-region "" nil file nil 'quiet)
         (set-file-modes file modes)
         (raw-api-test--said
          (lambda () (assert-equal t (raw-api-test--asked-p one t))))
         (assert-equal nil (raw-api-test--asked-p one))
         (set-file-modes file #o600)
         (write-region (concat one "\n") nil file nil 'quiet)
         (assert-equal nil (raw-api-test--asked-p one))
         (write-region "" nil file nil 'quiet)
         (assert-equal t (raw-api-test--asked-p one) "its line was there, and is removed"))
       (set-file-modes file 0)
       (raw-api-test--said
        (lambda () (assert-equal t (raw-api-test--asked-p one t))))
       (set-file-modes file #o600)
       (assert-equal t (raw-api-test--asked-p one)
                     "its line may have been there while the file could not be read")
       (set-file-modes file 0)
       (assert-equal t (raw-api-test--asked-p one) "the user did not agree again")
       (set-file-modes file #o600)))))

; UI-48: The reply where an agreement to a provider cannot be kept
(deftest raw-api-request-keeps-reply-in-sight ()
  (let ((emacs-as-harness--not-kept "Not kept."))
    (assert-equal '("Not kept." "Answered" "Not kept.\nAnswered" "f failed" "Not kept.\nAnswered\nf failed"
                    "Another package's" "Answered")
                  (raw-api-test--said
                   (lambda ()
                     (mapc #'emacs-as-harness--say '("Not kept." "Answered" "f failed"))
                     (message "Another package's")
                     (emacs-as-harness--say "Answered"))))))

; BR-51: Nothing goes to another machine without the user's agreement, Rule and Example 8
; IO-81: Where agreements to providers are kept, the paragraph on the writer
(deftest raw-api-request-sends-nothing-over-agreement-given-twice-and-withdrawn ()
  (raw-api-test--call-with-home
   (lambda (file)
     (let ((one "https://api.example.com/v1"))
       (make-directory (file-name-directory file) t)
       (dolist (written '(nil t))
         (write-region "" nil file nil 'quiet)
         (set-file-modes file #o400)
         (raw-api-test--said
          (lambda ()
            (raw-api-test--call-with-question
             one
             (lambda ()
               (raw-api-test--call-with-question one (lambda () t))
               (when written (set-file-modes file #o600))
               t))))
         (set-file-modes file #o600)
         (unless written
           (write-region (concat one "\n") nil file nil 'quiet)
           (assert-equal nil (raw-api-test--asked-p one)))
         (assert-equal (concat one "\n") (raw-api-test--file-string file))
         (write-region "" nil file nil 'quiet)
         (assert-equal t (raw-api-test--asked-p one) "its line is removed"))))))

(defun raw-api-test--call-dropping (responses moment)
  "Drop a request at MOMENT, and give whether it came that far, what then was
called and left, and whether a request dropped while connecting was sent. A
connection dropped while connecting is waited for, to open and be gone."
  (raw-api-test--call-with-server
   responses
   (lambda (endpoint _)
     (let ((processes (process-list))
           (timers (raw-api-test--timers))
           (requests emacs-as-harness--requests)
           (emacs-as-harness-provider-endpoint endpoint)
           (emacs-as-harness-model "test-model")
           (at-once (symbol-function 'run-at-time))
           (come nil)
           (ends nil))
       (cl-letf (((symbol-function 'run-at-time)
                  (lambda (time repeat function &rest arguments)
                    (when (and (eql time 0)
                               ; Test doubles in Emacs Lisp, The doubles, tried on the suite
                               (not (memq function '(doubles-open doubles--give))))
                      (setq come t time 0.5))
                    (apply at-once time repeat function arguments))))
         (let ((drop (emacs-as-harness--raw-api-request
                      '(((role . "user") (content . "Inspect this project")))
                      (lambda (content &rest _) (push content ends))
                      (lambda (reason) (push reason ends))))
               (there (pcase moment
                        ('connecting t)
                        ('working (raw-api-test--wait-until #'doubles-sent 5))
                        ('come (raw-api-test--wait-until (lambda () come) 5)))))
           (assert-equal t (functionp drop) "the request gives a function that drops it")
           (funcall drop)
           (when (eq moment 'connecting)
             (raw-api-test--wait-until
              (lambda () (not (seq-difference (process-list) processes))) 5))
           (let ((left (list (seq-difference (process-list) processes)
                             (seq-difference (raw-api-test--timers) timers)
                             (seq-difference emacs-as-harness--requests requests))))
             (raw-api-test--wait-until #'ignore 1.5)
             (list there ends left
                   (and (eq moment 'connecting) (doubles-sent) t)))))))))

; UC-110: Get the model's answer in a Conversation, Extension 1b
; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision
(deftest raw-api-request-leaves-nothing-where-dropped ()
  (dolist (case (list (list 'connecting nil)
                      (list 'working (list (raw-api-test--held 1)))
                      (list 'come nil)))
    (assert-equal '(t nil (nil nil nil) nil)
                  (raw-api-test--call-dropping (cadr case) (car case))
                  (format "nothing is left or called: %s" (car case)))))

; UC-110: Get the model's answer in a Conversation, Extension 1b
; HTTP clients for Emacs, Deleting a connection that is still opening can hang Emacs
(deftest raw-api-request-deletes-no-connection-still-opening ()
  (raw-api-test--call-with-server
   nil
   (lambda (endpoint _)
     (let ((processes (process-list))
           (delete (symbol-function 'delete-process))
           (deleted nil)
           (emacs-as-harness-provider-endpoint endpoint)
           (emacs-as-harness-model "test-model"))
       (cl-letf (((symbol-function 'delete-process)
                  (lambda (process)
                    (push (process-status process) deleted)
                    (funcall delete process))))
         (funcall (emacs-as-harness--raw-api-request
                   '(((role . "user") (content . "Inspect this project")))
                   #'ignore #'ignore))
         (raw-api-test--wait-until
          (lambda () (not (seq-difference (process-list) processes))) 5))
       (assert-equal nil (memq 'connect deleted)
                     "no connection is deleted while it opens")
       (assert-equal nil (seq-difference (process-list) processes)
                     "the connection is gone once it has opened")))))

; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision
; UC-110: Get the model's answer in a Conversation, Extensions 1a and 1b
; HTTP clients for Emacs, Deleting a connection that is still opening can hang Emacs
(deftest raw-api-request-closes-a-connection-dropped-while-it-opens ()
  (dolist (row '((dropped not-found) (dropped refused) (dropped opens) (dropped goes-on)
                 (limit not-found) (limit refused) (limit opens) (limit goes-on)))
    (pcase-let ((`(,how ,then) row)
                (emacs-as-harness--requests nil))
      (doubles-with-clock
        (doubles-with-connections
          (let ((delete (symbol-function 'delete-process))
                (deleted nil))
            (cl-letf (((symbol-function 'delete-process)
                       (lambda (process)
                         (push (process-status process) deleted)
                         (funcall delete process))))
              (let* ((drop (emacs-as-harness--http-request
                            doubles-address "/chat/completions" "{}" 1 #'ignore))
                     (connection (car (doubles-connections)))
                     (left (lambda ()
                             (list (and (memq connection (process-list)) t)
                                   (and timer-list t)))))
                (pcase how
                  ('dropped (funcall drop)
                            (funcall drop))
                  ('limit (doubles-advance 1)
                          (doubles-advance 0)))
                (pcase then
                  ('not-found (doubles-fail connection))
                  ('refused (doubles-fail connection "failed with code 111\n"))
                  ('opens (doubles-open connection)))
                (doubles-advance 0)
                (when (memq then '(refused opens))
                  (assert-equal '(nil nil) (funcall left)
                                (format "gone as soon as it is told: %S" row)))
                (doubles-advance 1.5)
                (if (eq then 'goes-on)
                    (progn
                      (assert-equal '(t connect)
                                    (list (car (funcall left)) (process-status connection))
                                    (format "one still opening is let be: %S" row))
                      (doubles-fail connection)
                      (doubles-advance 1)
                      (assert-equal '(nil nil) (funcall left)
                                    (format "it is looked at until it has opened or failed: %S" row)))
                  (assert-equal '(nil nil) (funcall left)
                                (format "no connection and no timer is left: %S" row)))
                (assert-equal nil (memq 'connect deleted)
                              (format "none is deleted while it opens: %S" row))
                (assert-equal nil (doubles-sent) (format "nothing is sent: %S" row))))))))))

(defun raw-api-test--body-of (messages)
  "The body of the request that sends MESSAGES."
  (raw-api-test--call-with-server
   nil
   (lambda (endpoint request-file)
     (let ((emacs-as-harness-provider-endpoint endpoint)
           (emacs-as-harness-model "test-model")
           (ends nil))
       (emacs-as-harness--raw-api-request
        messages
        (lambda (&rest _) (setq ends t))
        (lambda (_) (setq ends t)))
       (raw-api-test--wait-until (lambda () ends) 5)
       (cdr (assq 'body (raw-api-test--record request-file)))))))

; IO-146: OpenAI-style raw API interaction messages, Format and Each field: content and tool_calls
; Emacs Lisp HTTP and JSON interfaces, What json-serialize gives
(deftest raw-api-request-sends-messages-as-they-are ()
  ; IO-146: OpenAI-style raw API interaction messages, Each field: stream
  (let ((emacs-as-harness-streaming nil))
    (let ((emacs-as-harness-enabled-tools nil)
          (calls (concat "[{\"id\":\"call_1\",\"type\":\"function\",\"x\":null,\"y\":false,\"z\":{},\"w\":[],\"function\":"
                         "{\"name\":\"look\",\"arguments\":\"{\\\"target\\\":\\\"é\\\"}\"}}]")))
      (assert-equal
       (concat "{\"model\":\"test-model\",\"messages\":["
               "{\"role\":\"system\",\"content\":\"é\ufffd\ufffd\"},"
               "{\"role\":\"assistant\",\"content\":null,\"tool_calls\":" calls "},"
               "{\"role\":\"tool\",\"tool_call_id\":\"call_1\",\"content\":\"a\\nb\"}]}")
       (raw-api-test--body-of
        `(((role . "system") (content . ,(concat (string-to-multibyte "é") (string-to-multibyte "\xff") (string #xd800))))
          ((role . "assistant") (content . nil) (tool_calls . ,(json-parse-string calls)))
          ((role . "tool") (tool_call_id . "call_1") (content . "a\nb"))))
       "the messages go out as they are, what is no Unicode character as U+FFFD"))))

; BR-15: Only enabled Tools are offered to a model, Examples 1 and 2
; IO-146: OpenAI-style raw API interaction messages, Each field: tools
; IO-150: The form that declares a Tool, Each field: parameters
(deftest raw-api-request-offers-the-enabled-tools ()
  ; IO-146: OpenAI-style raw API interaction messages, Each field: stream
  (let ((emacs-as-harness-streaming nil))
    (let ((emacs-as-harness--tools nil)
          (messages '(((role . "user") (content . "Look")))))
      (emacs-as-harness-define-tool "look"
        :description "Look at it" :effect 'reads :function #'ignore
        :parameters '(("target" :type string :description "What")
                      ("count" :type integer :description "How many" :optional t)
                      ("all" :type boolean :description "All of it")))
      (emacs-as-harness-define-tool "now"
        :description "Tell the time" :effect 'reads :function #'ignore)
      (emacs-as-harness-define-tool "other"
        :description "Not enabled" :effect 'reads :function #'ignore)
      (let ((emacs-as-harness-enabled-tools '("look" "no_tool" "now")))
        (assert-equal
         (concat "{\"model\":\"test-model\",\"messages\":[{\"role\":\"user\",\"content\":\"Look\"}],\"tools\":["
                 "{\"type\":\"function\",\"function\":{\"name\":\"look\",\"description\":\"Look at it\","
                 "\"parameters\":{\"type\":\"object\",\"properties\":{"
                 "\"target\":{\"type\":\"string\",\"description\":\"What\"},"
                 "\"count\":{\"type\":\"integer\",\"description\":\"How many\"},"
                 "\"all\":{\"type\":\"boolean\",\"description\":\"All of it\"}},"
                 "\"required\":[\"target\",\"all\"]}}},"
                 "{\"type\":\"function\",\"function\":{\"name\":\"now\",\"description\":\"Tell the time\","
                 "\"parameters\":{\"type\":\"object\",\"properties\":{},\"required\":[]}}}]}")
         (raw-api-test--body-of messages)
         "each enabled Tool is offered as it is declared"))
      (dolist (enabled '(nil ("no_tool")))
        (let ((emacs-as-harness-enabled-tools enabled))
          (assert-equal "{\"model\":\"test-model\",\"messages\":[{\"role\":\"user\",\"content\":\"Look\"}]}"
                        (raw-api-test--body-of messages)
                        (format "there is no tools field: %S" enabled)))))))

(defun raw-api-test--response (message)
  "A response whose choice has MESSAGE, the text of a JSON object."
  (format "{\"id\":\"chatcmpl-test\",\"choices\":[{\"message\":%s}]}" message))

; IO-146: OpenAI-style raw API interaction messages, Format and Each field: tool_calls
(deftest raw-api-request-gives-the-tool-calls ()
  (let* ((calls (concat "[{\"id\":\"call_1\",\"type\":\"function\",\"x\":null,\"y\":false,\"z\":{},\"function\":"
                        "{\"name\":\"look\",\"arguments\":\"{\\\"target\\\":\\\"é\\\"}\"}},"
                        "{\"id\":\"call_2\",\"type\":\"function\",\"function\":{\"name\":\"look\",\"arguments\":\"\"}}]"))
         (ends (car (raw-api-test--ask
                     (list (raw-api-test--response
                            (format "{\"role\":\"assistant\",\"content\":null,\"tool_calls\":%s}" calls))))))
         (given (nth 2 (car ends))))
    (assert-equal '(1 answer nil) (list (length ends) (car (car ends)) (cadr (car ends)))
                  "the request ends once, with the content")
    (assert-equal t (and (vectorp given) (hash-table-p (aref given 0))) "the calls are hash tables")
    (assert-equal calls (emacs-as-harness--json given) "the calls are as they came"))
  (assert-equal '((answer "I look"))
                (car (raw-api-test--ask
                      (list (raw-api-test--response
                             "{\"role\":\"assistant\",\"content\":\"I look\",\"tool_calls\":[]}"))))
                "an empty list is none"))

; IO-146: OpenAI-style raw API interaction messages, Format and Each field: tool_calls
; UI-156: The reply where the model provider gives no answer, case 3
(deftest raw-api-request-gives-unreadable-tool-calls ()
  (dolist (calls (list "{}" "\"call\"" "[7]"
                   (concat "[{\"id\":\"call_1\",\"x\":" (make-string 60 ?\[) (make-string 60 ?\])
                           ",\"function\":{\"name\":\"look\",\"arguments\":\"{}\"}}]")
                   (concat "[{\"id\":\"call_1\",\"x\":" (make-string 46 ?\[) (make-string 46 ?\])
                           ",\"function\":{\"name\":\"look\",\"arguments\":\"{}\"}}]")
                   "[{\"type\":\"function\",\"function\":{\"name\":\"look\",\"arguments\":\"{}\"}}]"
                   "[{\"id\":1,\"function\":{\"name\":\"look\",\"arguments\":\"{}\"}}]"
                   "[{\"id\":\"call_1\",\"type\":\"function\"}]"
                   "[{\"id\":\"call_1\",\"function\":{\"arguments\":\"{}\"}}]"
                   "[{\"id\":\"call_1\",\"function\":{\"name\":\"look\"}}]"
                   "[{\"id\":\"call_1\",\"function\":{\"name\":\"look\",\"arguments\":{}}}]"))
    (assert-equal '((no-answer "unreadable answer"))
                  (car (raw-api-test--ask
                        (list (raw-api-test--response
                               (format "{\"role\":\"assistant\",\"content\":null,\"tool_calls\":%s}" calls)))))
                  (format "the request ends once, unreadable: %s" calls))))

; IO-146: OpenAI-style raw API interaction messages, Each field: content, refusal, and error
; IO-123: OpenAI-style raw API error response, Format and Each field: message
; UI-156: The reply where the model provider gives no answer, cases 2 and 12
; BR-99: A provider's key goes to that provider alone, Rule and Example 2
(deftest raw-api-request-reads-what-a-response-may-leave-out ()
  (let ((call "[{\"id\":\"c\",\"type\":\"function\",\"function\":{\"name\":\"look\",\"arguments\":\"{}\"}}]")
        (choice (lambda (message &optional more)
                  (format "{\"choices\":[{\"message\":%s%s}]}" message (or more "")))))
    (pcase-dolist
        (`(,name ,body ,end)
         `(("tool_calls and error null"
            "{\"error\":null,\"choices\":[{\"message\":{\"content\":\"x\",\"tool_calls\":null},\"error\":null}]}"
            (answer "x"))
           ("content left out" ,(funcall choice "{\"role\":\"assistant\"}") (answer nil))
           ("a refusal after content"
            ,(funcall choice "{\"content\":\"a\",\"refusal\":\"r\"}") (answer "ar"))
           ("a refusal without content"
            ,(funcall choice "{\"content\":null,\"refusal\":\"r\"}") (answer "r"))
           ("a refusal that is false"
            ,(funcall choice "{\"content\":null,\"refusal\":false}") (answer nil))
           ("an error as an object"
            "{\"error\":{\"message\":\"Rate limit exceeded.\"}}"
            (no-answer "Rate limit exceeded."))
           ("an error as a string"
            "{\"error\":\"\\nOverloaded\\nmore\",\"choices\":[]}"
            (no-answer "Overloaded"))
           ("an error without a message, beside an answer"
            ,(concat "{\"error\":{\"code\":1}," (substring (funcall choice "{\"content\":\"x\"}") 1))
            (no-answer "unreadable answer" ((role . "assistant") (content . "x") (cut_off . t))))
           ("an error beside content that is out of its form"
            "{\"error\":\"boom\",\"choices\":[{\"message\":{\"content\":5}}]}"
            (no-answer "boom"))
           ("an error in the choice, beside a Tool request"
            ,(funcall choice (format "{\"content\":\"x\",\"tool_calls\":%s}" call)
                      ",\"error\":{\"message\":\"no\"}")
            (no-answer "no" ((role . "assistant") (content . "x") (cut_off . t))))))
      (assert-equal (list end) (car (raw-api-test--ask (list body))) name)))
  (raw-api-test--call-with-key
   (lambda (key)
     (assert-equal
      '((no-answer "Incorrect key: [key]"))
      (car (raw-api-test--ask
            (list (format "{\"error\":{\"message\":\"Incorrect key: %s\"}}" key))))
      "the key is left out"))))

; BR-44: A Tool's operation ends once, and in time, Rule
(deftest raw-api-request-drops-a-tools-operation-where-harness-is-unloaded ()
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

(defun raw-api-test--key-of (value)
  "What is held of a key function that returns VALUE"
  (cl-letf (((symbol-function 'raw-api-test--key-function) (lambda () value)))
    (emacs-as-harness--provider-key
     '("work" :key-function raw-api-test--key-function))))

; IO-134: The form of an entry in the list of providers, Each field: key-function
; DD-18: Model provider, keyFunction
; Emacs Lisp HTTP and JSON interfaces, Whether a key is multibyte
(deftest raw-api-request-holds-the-key-its-function-returns ()
  (assert-equal t (fboundp 'emacs-as-harness--provider-key)
                "there is a function that gives a provider's key")
  (dolist (case (list '("sk-made-up" . "sk-made-up")
                      '(" \t\r\nsk-made-up \t\r\n" . "sk-made-up")
                      (cons (string-to-multibyte "sk-made-up") "sk-made-up")
                      '("!~" . "!~")))
    (let ((held (raw-api-test--key-of (car case))))
      ; IO-134: The form of an entry in the list of providers, Each field: key-function
      (assert-equal (cdr case) (and held (symbol-value held))
                    (format "the key of %S" (car case)))
      ; Emacs Lisp HTTP and JSON interfaces, What Emacs writes of a key that is held
      (assert-equal nil (intern-soft held) "it is held by an uninterned symbol")
      ; Emacs Lisp HTTP and JSON interfaces, Whether a key is multibyte
      (assert-equal nil (multibyte-string-p (symbol-value held))
                    "it is held as a unibyte string")))
  (dolist (value (list nil 7 '("sk-made-up") 'sk-made-up
                       "" " \t\r\n" "sk made-up" "sk-made\nup" "sk-made\tup"
                       "sk-made-up\f" "sk-made-up\u00a0" "sk-made-\u00e9"
                       "sk-made-\u212a" "sk-made-up\177" "sk-made-up\0"))
    ; IO-134: The form of an entry in the list of providers, Each field: key-function
    (assert-equal nil (raw-api-test--key-of value)
                  (format "there is no key in %S" value))))

; BR-99: A provider's key goes to that provider alone, Rule
; Emacs Lisp HTTP and JSON interfaces, What Emacs writes of a key that is held
(deftest raw-api-request-holds-the-key-so-that-nothing-writes-it ()
  (assert-equal t (fboundp 'emacs-as-harness--provider-key)
                "there is a function that gives a provider's key")
  (require 'cl-print)
  (let* ((held (raw-api-test--key-of (concat "sk-made-" "up\n")))
         (waiting (run-at-time 1000 nil #'ignore held))
         (written nil))
    (unwind-protect
        (progn
          (run-at-time 0 nil (lambda ()
                               (let ((all (list held (lambda () held) timer-list))
                                     (print-circle t))
                                 (setq written (concat (prin1-to-string all)
                                                       (cl-prin1-to-string all))))))
          (assert-equal t (raw-api-test--wait-until (lambda () written) 4))
          ; BR-99: A provider's key goes to that provider alone, Rule
          (assert-equal nil (string-search (concat "sk-made-" "up") written)
                        "no printer writes the key"))
      (cancel-timer waiting))))

(defun raw-api-test--send-from (directory)
  "The ends of a request sent from DIRECTORY, whose provider's key function runs
a shell command, and the Authorization header the server got."
  (let ((key (concat "sk-made-" "up")))
    (cl-letf (((symbol-function 'raw-api-test--key-function)
               (lambda ()
                 (shell-command-to-string (concat "echo " key))))
              ((symbol-function 'emacs-as-harness--default-provider)
               (lambda ()
                 (list "work" :endpoint emacs-as-harness-provider-endpoint
                       :model "test-model" :key-function 'raw-api-test--key-function))))
      (let ((result nil))
        (raw-api-test--call-with-server
         nil
         (lambda (endpoint request-file)
           (setq result
                 (list (car (let ((default-directory directory))
                              (raw-api-test--send endpoint)))
                       (cdr (assq 'authorization
                                  (raw-api-test--record request-file)))))))
        result))))

; BR-51: Nothing goes to another machine without the user's agreement, Rule
; IO-134: The form of an entry in the list of providers, Each field: key-function
; BR-99: A provider's key goes to that provider alone, Rule and Example 1
(deftest raw-api-request-asks-nothing-of-another-machine-for-the-key ()
  (let* ((asked nil)
         (handled (list "\\`/eahtest:"))
         (file-name-handler-alist (cons handled file-name-handler-alist)))
    (setcdr handled
            (lambda (operation &rest arguments)
              (push operation asked)
              (let ((inhibit-file-name-handlers
                     (cons (cdr handled)
                           (and (eq operation inhibit-file-name-operation)
                                inhibit-file-name-handlers)))
                    (inhibit-file-name-operation operation))
                (apply operation arguments))))
    (let ((result (raw-api-test--send-from "/eahtest:/srv/project/")))
      (assert-equal nil (delete-dups asked)
                    "nothing is asked of the machine the Project is on")
      (assert-equal (list '((answer "Inspection complete"))
                          (concat "Bearer sk-made-" "up"))
                    result))))

; IO-134: The form of an entry in the list of providers, Each field: key-function
; BR-99: A provider's key goes to that provider alone, Rule and Example 1
(deftest raw-api-request-has-the-key-where-the-project-is-gone ()
  (let ((gone (file-name-as-directory (make-temp-file "gone-" t))))
    (delete-directory gone)
    (assert-equal (list '((answer "Inspection complete"))
                        (concat "Bearer sk-made-" "up"))
                  (raw-api-test--send-from gone))))

(defun raw-api-test--key-called (how function)
  "What is held of the key FUNCTION, asked HOW: `now', in a `timer', or in a
process's `filter'; `left' where an error or a quit got out."
  (let* ((given 'none)
         (ask (lambda (&rest _)
                (setq given (condition-case nil
                                (prog1 (emacs-as-harness--provider-key
                                        (list "work" :key-function function))
                                  (setq quit-flag nil))
                              ((error quit) 'left)))))
         (process nil))
    (pcase how
      ('now (funcall ask))
      ('timer (run-at-time 0 nil ask))
      ('filter (setq process (make-process :name "raw-api-filter" :noquery t
                                           :connection-type 'pipe
                                           :command '("echo" "go")
                                           :filter ask :sentinel #'ignore))))
    (raw-api-test--wait-until (lambda () (not (eq given 'none))) 4)
    (when process (delete-process process))
    given))

(defun raw-api-test--buffers-holding (text)
  "The names of the Buffers that hold TEXT"
  (mapcar #'buffer-name
          (seq-filter (lambda (buffer)
                        (with-current-buffer buffer
                          (save-excursion
                            (save-restriction
                              (widen)
                              (goto-char (point-min))
                              (search-forward text nil t)))))
                      (buffer-list))))

; UI-156: The reply where the model provider gives no answer, case 6
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule and Example 6
; BR-99: A provider's key goes to that provider alone, Rule
; Emacs Lisp HTTP and JSON interfaces, What leaves a function called from a timer or a process filter
(deftest raw-api-request-gets-no-key-where-the-function-fails ()
  (let* ((debug-on-error t)
         (debug-on-signal t)
         (debug-on-quit t)
         (debugger (lambda (&rest arguments)
                     (with-current-buffer (get-buffer-create "*Backtrace*")
                       (insert (format "%S" arguments)))))
         (quit-flag nil)
         (cases (list (cons "an error"
                            (lambda () (error "Bad %s" (concat "sk-made-" "quiet"))))
                      (cons "a quit"
                            (lambda ()
                              (setq quit-flag t)
                              (ignore)
                              (concat "sk-made-" "quiet")))
                      (cons "not defined" 'raw-api-test--no-such-function))))
    (unwind-protect
        (dolist (how '(now timer filter))
          (dolist (case cases)
            ; UI-156: The reply where the model provider gives no answer, case 6
            ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Example 6
            (assert-equal nil (raw-api-test--key-called how (cdr case))
                          (format "no key where there is %s, %s" (car case) how))
            ; BR-99: A provider's key goes to that provider alone, Rule
            (assert-equal nil (raw-api-test--buffers-holding (concat "sk-made-" "quiet"))
                          (format "no Buffer holds the key after %s, %s" (car case) how))))
      (when (get-buffer "*Backtrace*") (kill-buffer "*Backtrace*")))))

; BR-17: User source state changes only by a change the user approved, Rule
; UL-11: User source state, definition
(deftest raw-api-request-asks-for-the-key-keeping-buffer-and-match-data ()
  (let ((other (generate-new-buffer "raw-api-other")))
    (unwind-protect
        (with-temp-buffer
          (let ((buffer (current-buffer)))
            (string-match "b\\(c\\)" "abcd")
            (let ((matched (match-data)))
              (emacs-as-harness--provider-key
               (list "work" :key-function
                     (lambda ()
                       (set-buffer other)
                       (string-match "y" "xy")
                       " sk-made-up ")))
              (let ((left (match-data)))
                ; BR-17: User source state changes only by a change the user approved, Rule
                (assert-equal matched left "the match data are kept")
                (assert-equal t (eq buffer (current-buffer))
                              "the current Buffer is kept")))))
      (kill-buffer other))))

; DD-25: Conversation status, asking and running
; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule and Examples 4 and 6
(deftest raw-api-request-is-asking-while-the-key-function-asks ()
  (assert-equal 2 (cdr (func-arity 'emacs-as-harness--provider-key))
                "there is a function that sets the status as the key is asked for")
  (dolist (case '(("sk-made-up\r" answered "sk-made-up") ("\C-g" nil nil)))
    (let* ((told nil)
           (hooks-seen nil)
           (minibuffer-setup-hook
            (list (lambda () (push (list 'open (car told)) told))))
           (hooks (list minibuffer-setup-hook minibuffer-exit-hook))
           (held nil))
      (cl-letf (((symbol-function 'raw-api-test--key-function)
                 (lambda ()
                   (prog1 (read-passwd "Passphrase: ")
                     (push 'answered told)))))
        (ert-simulate-keys (car case)
          (setq held (emacs-as-harness--provider-key
                      '("work" :key-function raw-api-test--key-function)
                      (lambda (status) (push status told))))))
      (setq hooks-seen (list minibuffer-setup-hook minibuffer-exit-hook))
      ; DD-25: Conversation status, asking and running
      (assert-equal (append '(asking (open asking) running)
                            (and (nth 1 case) (list (nth 1 case))))
                    (reverse told)
                    (format "asking while the question is open: %S" (car case)))
      ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Examples 4 and 6
      (assert-equal (nth 2 case) (and held (symbol-value held))
                    (format "the key given at the question: %S" (car case)))
      (assert-equal hooks hooks-seen "no hook function is left"))))

; UC-110: Get the model's answer in a Conversation, Extensions 1a and 1c
; UI-156: The reply where the model provider gives no answer, case 6
; BR-51: Nothing goes to another machine without the user's agreement, Rule
(deftest raw-api-request-asks-for-the-key-once-the-provider-is-agreed-to ()
  (let ((calls 0)
        (key "sk-made-up")
        (provider (lambda (endpoint)
                    (list "work" :endpoint endpoint :model "example-model"
                          :key-function 'raw-api-test--key-function))))
    (cl-letf (((symbol-function 'raw-api-test--key-function)
               (lambda () (setq calls (1+ calls)) key)))
      (let ((remote (funcall provider "https://api.example.com/v1")))
        ; BR-51: Nothing goes to another machine without the user's agreement, Rule
        (assert-equal '(nil ("you did not agree to use work"))
                      (cdr (raw-api-test--call-with-question
                            "http://127.0.0.1:9/v1" #'ignore remote)))
        (assert-equal 0 calls "the key is not asked for without agreement")
        ; UC-110: Get the model's answer in a Conversation, Main success scenario step 1
        (assert-equal '((("https://api.example.com/v1" "example-model")) nil)
                      (cdr (raw-api-test--call-with-question
                            "http://127.0.0.1:9/v1"
                            (lambda ()
                              (assert-equal 0 calls "the user is asked before the key is")
                              t)
                            remote))
                      "once agreed to, the message is sent")
        (assert-equal 1 calls "and the key was asked for"))
      (setq key nil)
      ; UI-156: The reply where the model provider gives no answer, case 6
      (assert-equal '(nil nil ("no key for work"))
                    (raw-api-test--call-with-question
                     "http://127.0.0.1:9/v1" #'ignore
                     (funcall provider "http://127.0.0.1:2/v1"))
                    "without a key nothing is sent"))))

; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule and Example 4
; DD-25: Conversation status, asking and running
; DD-27: Provider time limit defcustom, ProviderSeconds doc comment
(deftest raw-api-request-counts-no-time-for-the-key-functions-question ()
  (raw-api-test--call-with-server
   nil
   (lambda (endpoint _)
     (let ((emacs-as-harness-provider-seconds 1)
           (minibuffer-setup-hook (list (lambda () (doubles-advance 1.2))))
           (statuses nil)
           (ends nil))
       (cl-letf (((symbol-function 'raw-api-test--key-function)
                  (lambda () (read-passwd "Passphrase: "))))
         (ert-simulate-keys "sk-made-up\r"
           (emacs-as-harness--raw-api-request
            '(((role . "user") (content . "Inspect this project")))
            (lambda (content &rest _) (push content ends))
            (lambda (reason) (push reason ends))
            (lambda (status) (push status statuses) status)
            (list "work" :endpoint endpoint :model "example-model"
                  :key-function 'raw-api-test--key-function))))
       (raw-api-test--wait-until (lambda () ends) 5)
       ; DD-27: Provider time limit defcustom, ProviderSeconds doc comment
       (assert-equal '("Inspection complete") ends
                     "the time the question was open counts toward no limit")
       ; DD-25: Conversation status, asking and running
       (assert-equal '(running asking running) (seq-take (reverse statuses) 3))))))

(defun raw-api-test--authorization (request-file)
  "The Authorization header of the request recorded in REQUEST-FILE"
  (cdr (assq 'authorization (raw-api-test--record request-file))))

; BR-99: A provider's key goes to that provider alone, Rule and Example 1
; BR-42: What the user settled in Emacs about secure connections holds for the harness, Rule
; UI-156: The reply where the model provider gives no answer, case 7
(deftest raw-api-request-sends-no-key-to-a-server-emacs-does-not-trust ()
  (raw-api-test--call-with-key
   (lambda (key)
     (raw-api-test--call-with-encrypted-server
      nil
      (lambda (endpoint _ request-file)
        ; UI-156: The reply where the model provider gives no answer, case 7
        (assert-equal '((no-answer "untrusted certificate"))
                      (car (raw-api-test--send endpoint))
                      "a certificate Emacs does not trust")
        ; BR-99: A provider's key goes to that provider alone, Rule
        (assert-equal nil (raw-api-test--record request-file)
                      "the server got no request")
        (let ((gnutls-trustfiles (list raw-api-test--certificate)))
          (raw-api-test--send endpoint))
        ; BR-99: A provider's key goes to that provider alone, Example 1
        (assert-equal (concat "Bearer " key)
                      (raw-api-test--authorization request-file)
                      "the same server, once trusted, gets the key"))))))

; BR-99: A provider's key goes to that provider alone, Rule and Example 1
; BR-51: Nothing goes to another machine without the user's agreement, Rule
; UI-156: The reply where the model provider gives no answer, case 2
(deftest raw-api-request-takes-no-key-where-a-redirect-leads ()
  (raw-api-test--call-with-key
   (lambda (key)
     (dolist (code '("302" "307"))
       (let ((result (raw-api-test--ask
                      (list (raw-api-test--status
                             code nil "Location: http://127.0.0.1:2/v1/chat/completions"))
                      ; BR-99: A provider's key goes to that provider alone, Rule
                      (lambda (_)
                        (assert-equal nil doubles--fault "the other server got nothing")))))
         ; UI-156: The reply where the model provider gives no answer, case 2
         (assert-equal (list (list 'no-answer (concat "HTTP " code)))
                       (car result)
                       "the reason is the status")
         ; BR-99: A provider's key goes to that provider alone, Example 1
         (assert-equal (concat "Bearer " key)
                       (cdr (assq 'authorization (cadr result)))
                       "the provider got the key"))))))

; BR-99: A provider's key goes to that provider alone, Rule and Example 1
; BR-51: Nothing goes to another machine without the user's agreement, Example 6
(deftest raw-api-request-takes-no-key-to-a-proxy ()
  (require 'url)
  (require 'socks)
  (raw-api-test--call-with-key
   (lambda (key)
     (let* ((port "2")
            (process-environment
             (append (list (concat "http_proxy=http://127.0.0.1:" port)
                           (concat "ALL_PROXY=http://127.0.0.1:" port))
                     process-environment))
            (url-proxy-services (list (cons "http" (concat "127.0.0.1:" port)))))
       (dolist (url-gateway-method '(native socks))
         (let* ((socks-server (list "proxy" "127.0.0.1" (string-to-number port) 5))
                (result (raw-api-test--ask
                         nil
                         ; BR-51: Nothing goes to another machine without the user's agreement, Example 6
                         (lambda (_)
                           (assert-equal nil doubles--fault "the proxy got nothing")))))
           (assert-equal '((answer "Inspection complete")) (car result)
                         "the answer comes from the endpoint")
           ; BR-99: A provider's key goes to that provider alone, Example 1
           (assert-equal (concat "Bearer " key)
                         (cdr (assq 'authorization (cadr result)))
                         (format "the provider got the key: %s" url-gateway-method))))))))

; BR-99: A provider's key goes to that provider alone, Rule and Example 1
; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
; HTTP clients for Emacs, An encrypted connection sometimes never opens
(deftest raw-api-request-sends-the-key-once-where-connection-never-opens ()
  (raw-api-test--call-with-key
   (lambda (key)
     (raw-api-test--call-with-encrypted-server
      nil
      (lambda (endpoint _ request-file)
        (let* ((gnutls-trustfiles (list raw-api-test--certificate))
               (connect (symbol-function 'make-network-process))
               (status (symbol-function 'process-status))
               (peer (symbol-function 'gnutls-peer-status))
               (first nil)
               (ends
                (cl-letf (((symbol-function 'make-network-process)
                           (lambda (&rest arguments)
                             (if first
                                 (apply connect arguments)
                               (setq arguments (copy-sequence arguments))
                               (setq arguments (plist-put arguments :sentinel #'ignore))
                               (setq arguments (plist-put arguments :tls-parameters nil))
                               (setq first (apply connect arguments)))))
                          ((symbol-function 'process-status)
                           (lambda (process)
                             (if (eq process first) 'connect (funcall status process))))
                          ((symbol-function 'gnutls-peer-status)
                           (lambda (process)
                             (if (eq process first) t (funcall peer process)))))
                  (car (raw-api-test--send endpoint))))
               (record (raw-api-test--record request-file)))
          (assert-equal '((answer "Inspection complete")) ends)
          (assert-equal 1 (cdr (assq 'requests record))
                        "the server got one request")
          ; BR-99: A provider's key goes to that provider alone, Example 1
          (assert-equal (list (concat "Bearer " key))
                        (append (cdr (assq 'authorizations record)) nil)
                        "with the key")))))))
