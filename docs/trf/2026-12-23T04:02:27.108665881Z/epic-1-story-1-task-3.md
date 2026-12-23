---
carried-out: 037cb8b87663b3c46a113dd5c1703a349e1be559
---

1. In emacs-as-harness.el and test/, bring the 28 citations of a withdrawn record up to date: `UC-39` cites **UC-44: Get the model's answer in a Conversation**, `UC-40` cites **UC-42: Inspect a project read-only**, `BR-8` cites **BR-38: Session storage root is configurable through a defcustom**, `BR-35` cites **BR-37: Nothing goes to another machine without the user's agreement**, `UI-1` cites **UI-36: The words that ask the user for a Conversation's first message**, and `UI-29` cites **UI-38: The reply where the model provider gives no answer**. The sections they name are the same, and nothing else in them changes. (**UC-44: Get the model's answer in a Conversation**, Main success scenario steps 1 and 4 and Extension 1a; **UC-42: Inspect a project read-only**, Main success scenario steps 1 and 2; **BR-38: Session storage root is configurable through a defcustom**, Rule and Examples 1 and 2; **BR-37: Nothing goes to another machine without the user's agreement**, Rule; **UI-36: The words that ask the user for a Conversation's first message**; **UI-38: The reply where the model provider gives no answer**, cases 1 to 4.)
2. Add the test below at the end of test/raw-api-start-test.el, and see it fail: the answer is looked for under the root set since. (**BR-38: Session storage root is configurable through a defcustom**, Example 3; **UC-44: Get the model's answer in a Conversation**, Main success scenario step 4.)

   ```emacs-lisp
   ; BR-38: Session storage root is configurable through a defcustom, Example 3
   ; UC-44: Get the model's answer in a Conversation, Main success scenario step 4
   (deftest raw-api-start-keeps-the-session-root-it-was-opened-with ()
     (with-mock-fs '(("/project/" . nil) ("/sessions/" . nil) ("/other/" . nil))
       (let ((emacs-as-harness-session-root "/mock:/sessions/")
             (answer nil))
         (cl-letf (((symbol-function 'read-string)
                    (lambda (&rest _) "Inspect this project"))
                   ((symbol-function 'emacs-as-harness--raw-api-request)
                    (lambda (_ on-answer _) (setq answer on-answer) nil)))
           (let ((session-id (emacs-as-harness--start-conversation "/mock:/project/")))
             (setq emacs-as-harness-session-root "/mock:/other/")
             (funcall answer "Inspection complete")
             (assert-equal "#+TITLE: Conversation\n#+PROJECT: /mock:/project/\n* Messages\n:PROPERTIES:\n:role: user\n:content: Inspect this project\n:END:\n:PROPERTIES:\n:role: assistant\n:content: Inspection complete\n:END:\n* Tool calls\n* Approvals\n* Branches\n"
                           (start-test--file-string
                            (concat "/mock:/sessions/" session-id ".org"))
                           "the answer is appended to the transcript where it is")
             (assert-equal nil
                           (file-exists-p (concat "/mock:/other/" session-id ".org"))
                           "nothing is written under the root set since"))))))
   ```

3. In emacs-as-harness.el, have `emacs-as-harness--append-message` take the path of the transcript where it took the session_id, and `emacs-as-harness--start-conversation` keep the path `emacs-as-harness--write-canonical-transcript` returns, as below. Their citations stay; the second has `BR-38: Session storage root is configurable through a defcustom, Example 3` besides. In the seven calls of `emacs-as-harness--append-message` in test/emacs-as-harness-test.el, give `"/mock:/sessions/ses_123.org"` where they give `"ses_123"`; what they assert stays. (**BR-38: Session storage root is configurable through a defcustom**, Rule and Example 3; **IO-26: Canonical transcript message encoding**, Format.)

   ```emacs-lisp
   (defun emacs-as-harness--append-message (transcript role content)
     "Append message"
     (with-temp-buffer
       (insert-file-contents transcript)
       (goto-char (point-min))
       (re-search-forward "^\\* Tool calls$")
       (beginning-of-line)
       (insert (format ":PROPERTIES:\n:role: %s\n" role))
       (when content
         (insert (format ":content: %s\n"
                         (emacs-as-harness--escape-content content))))
       (insert ":END:\n")
       (write-region (point-min) (point-max) transcript))
     transcript)
   ```

   ```emacs-lisp
   (defun emacs-as-harness--start-conversation (&optional project-root)
     "Start conversation"
     (let* ((project-root (or project-root (emacs-as-harness--project-root)))
            (session-id (emacs-as-harness--new-session-id))
            (transcript (emacs-as-harness--write-canonical-transcript
                         session-id project-root))
            (messages (emacs-as-harness--messages-for-user-input
                       project-root (read-string "User message: "))))
       (dolist (message messages)
         (emacs-as-harness--append-message
          transcript
          (cdr (assq 'role message))
          (cdr (assq 'content message))))
       (emacs-as-harness--raw-api-request
        messages
        (lambda (content)
          (emacs-as-harness--append-message transcript "assistant" content))
        #'ignore)
       session-id))
   ```

4. Make test/raw_api_server.pem with the commands below, run in a directory outside the repository, and copy it to test/. It holds the key and the certificate of the test server, for localhost alone, and the certificate of the authority that signed it. The authority's own key, ca.k, is in no file of the repository and is deleted. Nobody is to trust this authority but the test. (**ADR-14: Send provider requests with an HTTP client of the harness's own**, Consequences; **HTTP clients for Emacs**, What checks the certificate of a connection.)

   ```sh
   openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -keyout ca.k -out ca.c -days 36500 -subj "/CN=raw_api_server test authority"
   openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -keyout server.k -out server.c -days 36500 -subj /CN=localhost -addext subjectAltName=DNS:localhost -addext basicConstraints=critical,CA:FALSE -CA ca.c -CAkey ca.k
   cat server.k server.c ca.c > raw_api_server.pem
   rm ca.k
   ```

5. Replace test/raw_api_server.py with the server below. Its record of a request holds the Host and Connection headers too, and is written by one request at a time, since requests come at once. It has three modes more: `drop` answers its first request and closes the connection of each later one without an answer; `raw TEXT [SECONDS]` sends TEXT as it is and closes the connection SECONDS later; `tls FILE` answers over an encrypted connection with the key and certificates in FILE. The tests there are pass on it as they are. (**IO-22: OpenAI-style raw API interaction messages**, Format; **Local Emacs test tool notes**, A test waits for an asynchronous answer.)

   ```python
   import http.server
   import json
   import os
   import ssl
   import sys
   import threading
   import time

   port_file, request_file = sys.argv[1:3]
   mode, *arguments = sys.argv[3:] or ["answer"]
   requests = 0
   lock = threading.Lock()


   def write(path, text):
       with open(path + ".new", "w", encoding="utf-8") as output:
           output.write(text)
       os.replace(path + ".new", path)


   def answer(content):
       return json.dumps({"id": "chatcmpl-test", "choices": [{"message": {"role": "assistant", "content": content}}]}, ensure_ascii=False).encode("utf-8")


   class Handler(http.server.BaseHTTPRequestHandler):
       protocol_version = "HTTP/1.1"

       def do_POST(self):
           global requests
           body = self.rfile.read(int(self.headers.get("Content-Length", "0"))).decode("utf-8")
           with lock:
               requests += 1
               count = requests
               write(request_file, json.dumps({"path": self.path, "host": self.headers.get("Host"), "connection": self.headers.get("Connection"), "content_type": self.headers.get("Content-Type"), "authorization": self.headers.get("Authorization"), "requests": count, "body": body}))
           status, header, response = 200, None, answer("Inspection complete")
           if mode == "echo":
               response = answer(json.loads(body)["messages"][-1]["content"])
           elif mode == "body":
               response = arguments[0].encode("utf-8")
           elif mode == "status":
               status, header = int(arguments[0]), arguments[1:3]
           elif mode == "hold":
               time.sleep(float(arguments[0]))
               write(request_file + ".replied", "")
           elif mode == "close" or (mode == "drop" and count > 1):
               self.close_connection = True
               return
           elif mode == "raw":
               self.wfile.write(arguments[0].encode("utf-8"))
               time.sleep(float(arguments[1]) if arguments[1:] else 0)
               self.close_connection = True
               return
           self.send_response(status)
           if header:
               self.send_header(*header)
           self.send_header("Content-Type", "application/json")
           self.send_header("Content-Length", str(len(response)))
           self.end_headers()
           self.wfile.write(response[:20] if mode == "cut" else response)
           self.close_connection = mode == "cut"

       do_GET = do_POST

       def log_message(self, *args):
           pass


   class Server(http.server.ThreadingHTTPServer):
       def handle_error(self, *args):
           pass


   server = Server(("127.0.0.1", 0), Handler)
   if mode == "tls":
       context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
       context.load_cert_chain(arguments[0])
       server.socket = context.wrap_socket(server.socket, server_side=True)
   write(port_file, str(server.server_port))
   server.serve_forever()
   ```

6. In test/raw-api-request-test.el, put the helpers below in the place of `raw-api-test--request-buffers` and `raw-api-test--ask`. Removed: `raw-api-test--request-buffers`, and the assertion that rests on it, because it looks for the buffers of the url library, which **ADR-14: Send provider requests with an HTTP client of the harness's own**, Decision, has the harness no longer use. `raw-api-test--send` sends one request to an endpoint and asserts that nothing had come when it returned and that no process or timer of it is left; `raw-api-test--ask` gives what it gave. (**ADR-5: Send provider requests asynchronously**, Decision; **Local Emacs test tool notes**, A test waits for an asynchronous answer.)

   ```emacs-lisp
   (defun raw-api-test--call-with-server (server-args function)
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
     (and (file-exists-p request-file) (raw-api-test--read-json request-file)))

   (defun raw-api-test--timers ()
     (seq-remove (lambda (timer) (symbolp (timer--function timer))) timer-list))

   (defun raw-api-test--send (endpoint &optional observe)
     "What the two functions were called with, and what OBSERVE returned."
     (let ((processes (process-list))
           (timers (raw-api-test--timers))
           (ends nil)
           (emacs-as-harness-provider-endpoint endpoint)
           (emacs-as-harness-model (or emacs-as-harness-model "test-model")))
       (emacs-as-harness--raw-api-request
        '(((role . "user") (content . "Inspect this project")))
        (lambda (content) (push (list 'answer content) ends))
        (lambda (reason) (push (list 'no-answer reason) ends)))
       (assert-equal nil ends "nothing has come when the request returns")
       (raw-api-test--wait-until (lambda () ends)
                                 (+ 4 (min 6 emacs-as-harness-provider-seconds)))
       (let ((observed (and observe (funcall observe))))
         (assert-equal nil (seq-difference (process-list) processes)
                       "the request leaves no process")
         (assert-equal nil (seq-difference (raw-api-test--timers) timers)
                       "the request leaves no timer")
         (list ends observed))))

   (defun raw-api-test--ask (server-args &optional observe endpoint)
     "Ends, the server's record of the request, and what OBSERVE returned."
     (raw-api-test--call-with-server
      server-args
      (lambda (server-endpoint request-file)
        (let ((result (raw-api-test--send
                       (or endpoint server-endpoint)
                       (and observe (lambda () (funcall observe request-file))))))
          (list (car result)
                (raw-api-test--record request-file)
                (cadr result))))))

   (defconst raw-api-test--answer
     "{\"id\":\"chatcmpl-test\",\"choices\":[{\"message\":{\"role\":\"assistant\",\"content\":\"café — é\"}}]}")
   ```

7. Read what comes, apart from any connection. Add to the same file the tests and the helper below. In emacs-as-harness.el, first give `emacs-as-harness--endpoint-address` an empty body and have `emacs-as-harness--response-reader` return a function that returns nil, and see each test fail; then write the code below, above `emacs-as-harness--response-content`, a piece at a time as the tests need it. `emacs-as-harness--response-content` now takes the body as a string of bytes, as below, and reads it with `json-parse-string`; until step 9 is done, the tests that send a request fail. (**IO-22: OpenAI-style raw API interaction messages**, Format and Each field: endpoint, choices, and content; **ADR-14: Send provider requests with an HTTP client of the harness's own**, Consequences; **HTTP clients for Emacs**, What ends an HTTP response, and How long a large response takes.)
   - A reader is called with the bytes of each packet, and once with nil where the connection has closed. It returns nil while the response is not whole, and then the body as a string of bytes, a status that is not from 200 to 299 as an integer, or `unreadable`. It keeps the pieces of a body in a list and joins them once.
   - An endpoint that is no http or https address, or holds a space or a line break, has no address.

   ```emacs-lisp
   ; IO-22: OpenAI-style raw API interaction messages, Format and Each field: endpoint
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
                         "http://127.0.0.1/v1\r\nX: y" "http://[::1/v1"))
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
   ; IO-22: OpenAI-style raw API interaction messages, Format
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
                  ("HTTP/1.1 503 Busy\r\n\r\n" "" 503)
                  ("hello\r\n\r\n" "" unreadable)
                  ("" "" unreadable)))
         (let ((response (concat (format (car case) size) (nth 1 case))))
           (dolist (piece (list 1 2 3 7 (max 1 (length response))))
             (assert-equal (nth 2 case) (raw-api-test--read response piece)
                           (format "in pieces of %d: %S" piece response)))))
       (assert-equal '("café — é") (emacs-as-harness--response-content body)
                     "the content is decoded once whole")))

   ; ADR-5: Send provider requests asynchronously, Context
   ; HTTP clients for Emacs, What ends an HTTP response
   (deftest raw-api-request-reads-large-response-in-time ()
     (let* ((size 5000000)
            (body (make-string size ?a))
            (start (float-time)))
       (assert-equal size
                     (length (raw-api-test--read
                              (concat (format "HTTP/1.1 200 OK\r\nContent-Length: %d\r\n\r\n" size) body)
                              65536)))
       (assert-equal t (< (- (float-time) start) 5) "a response of 5 MB is read in seconds")))
   ```

   ```emacs-lisp
   ; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision
   ; IO-22: OpenAI-style raw API interaction messages, Each field: endpoint
   (defun emacs-as-harness--endpoint-address (endpoint)
     "Endpoint address"
     (let ((case-fold-search t))
       (when (string-match "\\`http\\(s\\)?://\\(\\[[0-9a-f:.]+]\\|[a-z0-9._-]+\\)\\(?::\\([0-9]+\\)\\)?\\(/[!-~]*\\)?\\'"
                           endpoint)
         (let ((tls (match-string 1 endpoint))
               (host (match-string 2 endpoint))
               (port (match-string 3 endpoint))
               (path (or (match-string 4 endpoint) "")))
           (list :tls (and tls t)
                 :host (string-trim host "\\[" "]")
                 :port (if port (string-to-number port) (if tls 443 80))
                 :host-header (if port (concat host ":" port) host)
                 :path (string-trim-right path "/"))))))

   ; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
   ; HTTP clients for Emacs, What ends an HTTP response
   (defun emacs-as-harness--response-start (lines)
     "Response start"
     (let* ((values (lambda (name)
                      (mapcan (lambda (line)
                                (when (string-match (concat "\\`" name ":\\(.*\\)\\'") line)
                                  (split-string (downcase (match-string 1 line)) "," t "[ \t]+")))
                              (cdr lines))))
            (codings (funcall values "transfer-encoding"))
            (lengths (delete-dups (funcall values "content-length")))
            (status (and (string-match "\\`HTTP/1\\.[0-9] \\([0-9][0-9][0-9]\\)\\(?: \\|\\'\\)"
                                       (car lines))
                         (string-to-number (match-string 1 (car lines))))))
       (cond
        ((null status) 'unreadable)
        ((and (<= 100 status 199) (/= status 101)) '(head))
        ((not (<= 200 status 299)) status)
        ((= status 204) 'unreadable)
        (codings (if (equal codings '("chunked")) '(size) 'unreadable))
        ((null lengths) '(all))
        ((and (null (cdr lengths)) (string-match-p "\\`[0-9]+\\'" (car lengths)))
         (list 'data (string-to-number (car lengths))))
        (t 'unreadable))))

   ; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
   ; HTTP clients for Emacs, What ends an HTTP response
   (defun emacs-as-harness--response-reader ()
     "Response reader"
     (let ((part '(head)) (chunked nil) (lines nil) (pieces nil) (unread ""))
       (lambda (bytes)
         (let* ((case-fold-search t)
                (input (concat unread bytes))
                (position 0)
                (outcome nil)
                (more t)
                (body (lambda () (apply #'concat (nreverse pieces))))
                (take (lambda (count)
                        (push (substring input position (+ position count)) pieces)
                        (setq position (+ position count))))
                (line (lambda ()
                        (let ((end (string-search "\n" input position)))
                          (if end
                              (prog1 (string-trim-right (substring input position end) "\r")
                                (setq position (1+ end)))
                            (setq more nil))))))
           (while (and more (not outcome))
             (pcase part
               ('(head)
                (when-let* ((text (funcall line)))
                  (if (not (equal text ""))
                      (push text lines)
                    (let ((start (emacs-as-harness--response-start
                                  (or (nreverse lines) '("")))))
                      (setq lines nil)
                      (if (consp start)
                          (setq part start chunked (equal start '(size)))
                        (setq outcome start))))))
               ('(size)
                (when-let* ((text (funcall line)))
                  (if (not (string-match "\\`\\([0-9a-f]+\\)[ \t]*\\(?:;.*\\)?\\'" text))
                      (setq outcome 'unreadable)
                    (let ((size (string-to-number (match-string 1 text) 16)))
                      (if (= size 0)
                          (setq outcome (funcall body))
                        (setq part (list 'data size)))))))
               ('(data-end)
                (when-let* ((text (funcall line)))
                  (if (equal text "")
                      (setq part '(size))
                    (setq outcome 'unreadable))))
               (`(data ,left)
                (let ((count (min left (- (length input) position))))
                  (funcall take count)
                  (cond ((< count left) (setq part (list 'data (- left count)) more nil))
                        (chunked (setq part '(data-end)))
                        (t (setq outcome (funcall body))))))
               ('(all)
                (funcall take (- (length input) position))
                (setq more nil))))
           (setq unread (substring input position))
           (cond (outcome)
                 ((null bytes) (if (equal part '(all)) (funcall body) 'unreadable)))))))

   ; IO-22: OpenAI-style raw API interaction messages, Each field: choices and content
   (defun emacs-as-harness--response-content (body)
     "Response content"
     (condition-case nil
         (let* ((response (json-parse-string (decode-coding-string body 'utf-8)
                                             :object-type 'alist :array-type 'list))
                (message (cdr (assq 'message (car (cdr (assq 'choices response))))))
                (content (cdr (assq 'content message))))
           (cond ((stringp content) (list content))
                 ((eq content :null) (list nil))))
       (error nil)))
   ```

8. In test/raw-api-request-test.el, change these tests, each keeping its citations:
   - `raw-api-request` asserts besides that the record's `connection` is `"close"`. (**ADR-14: Send provider requests with an HTTP client of the harness's own**, Decision.)
   - `raw-api-request-gives-http-error` has the statuses 101, 300, 304, 305, 306, 307, 407, and 600 besides, each without a further header. (**UI-38: The reply where the model provider gives no answer**, second case.)
   - `raw-api-request-gives-unreadable-answer` has `("raw" "HTTP/1.1 100 Continue\r\n\r\n")` and `("status" "204")` besides. (**UI-38: The reply where the model provider gives no answer**, third case.)
   - `raw-api-request-tells-provider-cannot-be-reached` has the endpoints `ftp://127.0.0.1:1/v1`, `127.0.0.1:1/v1`, and the empty string besides. (**UI-38: The reply where the model provider gives no answer**, first case.)
   - `raw-api-request-uses-no-proxy` is replaced by the test of that name below, which cites **BR-37: Nothing goes to another machine without the user's agreement**, Example 6, and also covers a proxy the environment names, SOCKS, and a connection dropped after the url library left it open.
   - `raw-api-request-sends-no-stored-credentials` is replaced by the test of that name below, and `raw-api-test--stored-credentials` is removed. Removed because they set `url-registered-auth-schemes`, which a request of the harness no longer reads, so that the test could pass without testing anything. The new one first sees Emacs send the credentials it has stored for that server.

   Then add the other tests below. Run each new or changed test alone against the code as it is, for no more than 30 seconds, and see it fail: `raw-api-request-answers-each-request-to-one-server` at its second request, `raw-api-request-sends-no-stored-credentials` with the stored credentials in the record, and others by an error in a process filter or by not ending. Those that pass at once are seen to fail after step 9, by taking out for one run the line named here: `raw-api-request-checks-certificates`, `:verify-error t`; `raw-api-request-runs-beside-others`, by having the server answer without `echo`; `raw-api-request-connects-again-where-connection-never-opens`, the `'connect` case; `raw-api-request-keeps-match-data`, `save-match-data`; and `raw-api-request-ends-once-where-server-does-not-read`, `(unless ended`. (**ADR-14: Send provider requests with an HTTP client of the harness's own**, Decision and Consequences; **UC-44: Get the model's answer in a Conversation**, Extension 1a; **BR-37: Nothing goes to another machine without the user's agreement**, Rule and Example 6; **IO-22: OpenAI-style raw API interaction messages**, Each field: key.)

   ```emacs-lisp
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
      '("echo")
      (lambda (endpoint _)
        (let ((emacs-as-harness-provider-endpoint endpoint)
              (emacs-as-harness-model "test-model")
              (sent '("a" "b" "c" "d" "e"))
              (ends nil))
          (dolist (text sent)
            (emacs-as-harness--raw-api-request
             `(((role . "user") (content . ,text)))
             (lambda (content) (push (list text content) ends))
             #'ignore))
          (raw-api-test--wait-until (lambda () (= 5 (length ends))) 5)
          (assert-equal (mapcar (lambda (text) (list text text)) sent)
                        (sort ends (lambda (a b) (string< (car a) (car b))))
                        "each request gets its own answer, once")))))

   ; UC-44: Get the model's answer in a Conversation, Extension 1a
   (deftest raw-api-request-ends-once-where-its-function-signals ()
     (raw-api-test--call-with-server
      nil
      (lambda (answering _)
        (dolist (endpoint (list answering "http://127.0.0.1:1/v1" "ftp://127.0.0.1:1/v1"))
          (let* ((emacs-as-harness-provider-endpoint endpoint)
                 (emacs-as-harness-model "test-model")
                 (emacs-as-harness-provider-seconds 1)
                 (calls 0)
                 (signals (lambda (_) (setq calls (1+ calls)) (error "Signalled"))))
            (emacs-as-harness--raw-api-request
             '(((role . "user") (content . "Inspect this project"))) signals signals)
            (raw-api-test--wait-until #'ignore 1.3)
            (assert-equal 1 calls (format "one call, one time: %s" endpoint)))))))

   ; UC-44: Get the model's answer in a Conversation, Extension 1a
   ; HTTP clients for Emacs, A server that does not read stops Emacs while the request is sent
   (deftest raw-api-request-ends-once-where-server-does-not-read ()
     (let* ((server (make-network-process :name "raw-api-test-unread" :server t
                                          :host "127.0.0.1" :service t :family 'ipv4
                                          :noquery t :filter t))
            (emacs-as-harness-provider-endpoint
             (format "http://127.0.0.1:%d/v1" (process-contact server :service)))
            (emacs-as-harness-model "test-model")
            (emacs-as-harness-provider-seconds 1)
            (ends nil))
       (unwind-protect
           (progn
             (emacs-as-harness--raw-api-request
              `(((role . "user") (content . ,(make-string 8000000 ?a))))
              #'ignore (lambda (reason) (push reason ends)))
             (raw-api-test--wait-until #'ignore 1.5)
             (assert-equal '("no answer in 1 seconds") ends))
         (dolist (process (process-list))
           (when (string-prefix-p "raw-api-test-unread" (process-name process))
             (delete-process process))))))

   ; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
   ; HTTP clients for Emacs, An encrypted connection sometimes never opens
   (deftest raw-api-request-connects-again-where-connection-never-opens ()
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
               (raw-api-test--ask nil))))
       (assert-equal '((answer "Inspection complete")) (car result))
       (assert-equal 1 (cdr (assq 'requests (cadr result))) "the request is sent once")))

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
           (lambda (_) (setq ended (string-match "c" "abc")))
           #'ignore)
          (string-match "b" "ab")
          (raw-api-test--wait-until (lambda () ended) 5)
          (assert-equal '(2 1) (list ended (match-beginning 0))
                        "what other code matched is as it was")))))

   ; BR-37: Nothing goes to another machine without the user's agreement, Example 6
   ; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
   (deftest raw-api-request-uses-no-proxy ()
     (require 'url)
     (require 'socks)
     (raw-api-test--call-with-server
      nil
      (lambda (proxy proxy-file)
        (let* ((port (nth 2 (split-string proxy "[:/]+")))
               (process-environment
                (append (list (concat "http_proxy=http://127.0.0.1:" port)
                              (concat "ALL_PROXY=http://127.0.0.1:" port))
                        process-environment))
               (url-proxy-services (list (cons "http" (concat "127.0.0.1:" port)))))
          (dolist (url-gateway-method '(native socks))
            (let ((socks-server (list "proxy" "127.0.0.1" (string-to-number port) 5)))
              (assert-equal '((answer "Inspection complete"))
                            (car (raw-api-test--ask nil))
                            (format "the answer comes from the endpoint: %s"
                                    url-gateway-method))))
          (raw-api-test--call-with-server
           '("drop")
           (lambda (endpoint request-file)
             (let ((url-proxy-services nil) (process-environment nil)
                   (url-proxy-locator (lambda (&rest _) "DIRECT")))
               (kill-buffer (url-retrieve-synchronously (concat endpoint "/other") t t 5)))
             (assert-equal '((no-answer "unreadable answer"))
                           (car (raw-api-test--send endpoint))
                           "the request ends where the connection is dropped")
             (assert-equal 2 (cdr (assq 'requests (raw-api-test--record request-file)))
                           "the request is sent once")))
          (assert-equal nil (raw-api-test--record proxy-file) "the proxy got nothing")))))

   (defvar url-http-real-basic-auth-storage)

   ; IO-22: OpenAI-style raw API interaction messages, Each field: key
   ; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
   (deftest raw-api-request-sends-no-stored-credentials ()
     (require 'url-http)
     (raw-api-test--call-with-server
      nil
      (lambda (endpoint request-file)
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
                          "the request has no Authorization header"))))))

   ; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
   ; UC-44: Get the model's answer in a Conversation, Main success scenario step 1
   ; HTTP clients for Emacs, What checks the certificate of a connection
   (deftest raw-api-request-checks-certificates ()
     (let ((certificate (expand-file-name "raw_api_server.pem" raw-api-test--directory))
           (questions 0))
       (raw-api-test--call-with-server
        (list "tls" certificate)
        (lambda (endpoint request-file)
          (let ((named (replace-regexp-in-string
                        "http://127.0.0.1" "https://localhost" endpoint))
                (other (replace-regexp-in-string "http" "https" endpoint))
                (noninteractive nil))
            (cl-letf (((symbol-function 'nsm-query-user)
                       (lambda (&rest _) (setq questions (1+ questions)) "no")))
              (assert-equal (list (list 'no-answer (concat "cannot reach " named)))
                            (car (raw-api-test--send named))
                            "a certificate Emacs does not trust ends the request")
              (let ((gnutls-trustfiles (list certificate)))
                (assert-equal (list (list 'no-answer (concat "cannot reach " other)))
                              (car (raw-api-test--send other))
                              "a certificate of another host ends the request")
                (assert-equal nil (raw-api-test--record request-file)
                              "nothing was sent")
                (assert-equal '((answer "Inspection complete"))
                              (car (raw-api-test--send named))
                              "a trusted certificate is answered over"))
              (assert-equal 0 questions "the user is asked nothing")))))))

   ; ADR-14: Send provider requests with an HTTP client of the harness's own, Consequences
   (deftest raw-api-request-ends-before-connection-closes ()
     (dolist (case '(("HTTP/1.1 304 Not Modified\r\n\r\n" (no-answer "HTTP 304"))
                     ("HTTP/1.1 101 Switching Protocols\r\n\r\n" (no-answer "HTTP 101"))
                     ("HTTP/1.1 204 No Content\r\n\r\n" (no-answer "unreadable answer"))
                     ("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n0\r\n\r\n" (no-answer "unreadable answer"))
                     ("HTTP/1.1 100 Continue\r\n\r\n" (no-answer "no answer in 1 seconds"))))
       (let ((emacs-as-harness-provider-seconds 1))
         (assert-equal (list (cadr case))
                       (car (raw-api-test--ask (list "raw" (car case) "3")))
                       (car case)))))
   ```

9. In emacs-as-harness.el, require `gnutls` and `nsm`, and no longer `url`, `url-auth`, or `url-http`; cite `HTTP clients for Emacs, What checks the certificate of a connection` beside the citation above them. Put the code below in the place of `emacs-as-harness--raw-api-request`. Removed: the four `defvar`s of url variables, `emacs-as-harness--discard-request`, `emacs-as-harness--keep-request-unauthenticated`, and the citations of the two url headings of the knowledge base, because **ADR-14: Send provider requests with an HTTP client of the harness's own**, Decision, has each request sent over a connection of the harness's own. (**ADR-14: Send provider requests with an HTTP client of the harness's own**, Decision and Consequences; **ADR-5: Send provider requests asynchronously**, Decision; **UC-44: Get the model's answer in a Conversation**, Main success scenario step 1 and Extension 1a; **UI-38: The reply where the model provider gives no answer**, cases 1 to 4; **DD-17: Provider time limit defcustom**, ProviderSeconds doc comment; **BR-37: Nothing goes to another machine without the user's agreement**, Rule and Example 6.)
   - `end` is the only way a request ends. The first call cancels the timers, silences and deletes the process, and has a timer call the function, so that an error in it neither stops Emacs nor ends the request again, and nothing has come when the request returns. (**HTTP clients for Emacs**, An error in a filter, a sentinel, or a timer.)
   - The timer that runs each second is there for what no sentinel tells: a host that is unknown or a certificate that is refused, where the status is `failed`; and an encrypted connection that is made and never opens, where nothing has been sent and another is opened in its place. (**HTTP clients for Emacs**, A request over a connection of its own, and An encrypted connection sometimes never opens.)
   - `:verify-error t` refuses a certificate Emacs does not trust without a question to the user. Without it, and without `nsm`, any certificate is taken. (**HTTP clients for Emacs**, What checks the certificate of a connection.)
   - A request of more than about 1 MB to a server that reads nothing stops Emacs until the time limit. This is known and left as it is. (**HTTP clients for Emacs**, A server that does not read stops Emacs while the request is sent.)

   ```emacs-lisp
   ; ADR-14: Send provider requests with an HTTP client of the harness's own, Decision and Consequences
   ; ADR-5: Send provider requests asynchronously, Decision
   ; DD-17: Provider time limit defcustom, ProviderSeconds doc comment
   ; HTTP clients for Emacs, A request over a connection of its own
   ; HTTP clients for Emacs, What checks the certificate of a connection
   ; HTTP clients for Emacs, An encrypted connection sometimes never opens
   ; HTTP clients for Emacs, An error in a filter, a sentinel, or a timer
   (defun emacs-as-harness--http-post (endpoint path body seconds on-end)
     "HTTP POST"
     (let* ((reader (emacs-as-harness--response-reader))
            (process nil)
            (timers nil)
            (opened nil)
            (ended nil)
            (disconnect (lambda ()
                          (when process
                            (set-process-sentinel process #'ignore)
                            (set-process-filter process #'ignore)
                            (delete-process process))))
            (end (lambda (outcome)
                   (unless ended
                     (setq ended t)
                     (mapc #'cancel-timer timers)
                     (funcall disconnect)
                     (run-at-time 0 nil (lambda ()
                                          (save-match-data (funcall on-end outcome)))))))
            (closed (lambda ()
                      (funcall end (if opened (funcall reader nil) 'unreachable)))))
       (condition-case nil
           (let* ((address (or (emacs-as-harness--endpoint-address endpoint)
                               (error "No address")))
                  (host (plist-get address :host))
                  (request (concat "POST " (plist-get address :path) path " HTTP/1.1\r\n"
                                   "Host: " (plist-get address :host-header) "\r\n"
                                   "Content-Type: application/json\r\n"
                                   "Content-Length: " (number-to-string (length body)) "\r\n"
                                   "Accept-Encoding: identity\r\n"
                                   "Connection: close\r\n\r\n"
                                   body))
                  (connect
                   (lambda ()
                     (setq process
                           (make-network-process
                            :name "emacs-as-harness"
                            :host host
                            :service (plist-get address :port)
                            :nowait t
                            :noquery t
                            :coding 'binary
                            :tls-parameters
                            (when (plist-get address :tls)
                              (cons 'gnutls-x509pki
                                    (gnutls-boot-parameters :type 'gnutls-x509pki
                                                            :hostname host
                                                            :verify-error t)))
                            :filter (lambda (_ bytes)
                                      (when-let* ((outcome (funcall reader bytes)))
                                        (funcall end outcome)))
                            :sentinel
                            (lambda (process _)
                              (cond
                               ((not (eq (process-status process) 'open)) (funcall closed))
                               ((not opened)
                                (setq opened t)
                                (condition-case nil
                                    (process-send-string process request)
                                  (error (funcall closed)))))))))))
             (funcall connect)
             (setq timers
                   (list (run-at-time seconds nil (lambda () (funcall end 'late)))
                         (run-at-time 1 1 (lambda ()
                                            (pcase (process-status process)
                                              ('failed (funcall closed))
                                              ('connect
                                               (when (gnutls-peer-status process)
                                                 (funcall disconnect)
                                                 (condition-case nil
                                                     (funcall connect)
                                                   (error (funcall closed)))))))))))
         (error (funcall end 'unreachable)))
       nil))

   ; UC-44: Get the model's answer in a Conversation, Main success scenario step 1
   ; UC-44: Get the model's answer in a Conversation, Extension 1a
   ; UI-38: The reply where the model provider gives no answer, cases 1 to 4
   ; IO-22: OpenAI-style raw API interaction messages, Format and Each field
   ; BR-9: Raw API endpoint is configurable through a defcustom, Rule
   ; BR-10: Raw API model is configurable through a defcustom, Rule
   (defun emacs-as-harness--raw-api-request (messages on-answer on-no-answer)
     "Raw API request"
     (let ((endpoint emacs-as-harness-provider-endpoint)
           (seconds emacs-as-harness-provider-seconds))
       (emacs-as-harness--http-post
        endpoint "/chat/completions"
        (encode-coding-string
         (json-encode `((model . ,emacs-as-harness-model) (messages . ,messages)))
         'utf-8)
        seconds
        (lambda (outcome)
          (let ((content (and (stringp outcome)
                              (emacs-as-harness--response-content outcome))))
            (if content
                (funcall on-answer (car content))
              (funcall on-no-answer
                       (pcase outcome
                         ((pred integerp) (format "HTTP %d" outcome))
                         ('unreachable (format "cannot reach %s" endpoint))
                         ('late (format "no answer in %d seconds" seconds))
                         (_ "unreadable answer")))))))))
   ```

10. In test/raw-api-start-test.el, put the helper below in the place of the one of its name, and leave out the argument in its two calls: a request has ended once its function was called, which a timer does after the connection is gone. (**ADR-5: Send provider requests asynchronously**, Decision; **Local Emacs test tool notes**, A test waits for an asynchronous answer.)

   ```emacs-lisp
   (defun start-test--wait-until-request-ends ()
     (let ((deadline (+ (float-time) 5)))
       (while (and (seq-find (lambda (timer) (not (symbolp (timer--function timer))))
                             timer-list)
                   (< (float-time) deadline))
         (accept-process-output nil 0.02))))
   ```

11. Add test/provider-end-to-end-test.el, below. Where EMACS_AS_HARNESS_TEST_ENDPOINT is not set, or its server names no model within 5 seconds, it says so in one message and defines no test. It asserts nothing of the model's words. The address of a server goes in no file but the knowledge base's note. (**IO-22: OpenAI-style raw API interaction messages**, Format; **UC-44: Get the model's answer in a Conversation**, Main success scenario steps 1 and 4; **Local Emacs test tool notes**, A real server for the end-to-end tests, and e-unit runs a test marked to be skipped.)

   ```emacs-lisp
   ;;; -*- lexical-binding: t -*-
   (require 'cl-lib)
   (require 'e-unit)
   (require 'url)
   (e-unit-initialize)
   (require 'emacs-as-harness)

   (defconst provider-test--endpoint
     (or (getenv "EMACS_AS_HARNESS_TEST_ENDPOINT") ""))

   (defun provider-test--first-model ()
     "The first model the server names, or nil where it does not answer."
     (condition-case nil
         (with-current-buffer (url-retrieve-synchronously
                               (concat provider-test--endpoint "/models") t t 5)
           (goto-char (point-min))
           (re-search-forward "\r?\n\r?\n")
           (cdr (assq 'id (car (cdr (assq 'data (json-parse-buffer
                                                 :object-type 'alist
                                                 :array-type 'list)))))))
       (error nil)))

   (defun provider-test--wait-until (predicate)
     (let ((deadline (+ (float-time) 65)))
       (while (and (not (funcall predicate)) (< (float-time) deadline))
         (accept-process-output nil 0.02))))

   (defun provider-test--text-p (content)
     (and (stringp content) (not (equal content ""))))

   (defconst provider-test--model
     (and (not (equal provider-test--endpoint "")) (provider-test--first-model)))

   (if (not provider-test--model)
       (message "Skipped provider-end-to-end-test.el: %s"
                (if (equal provider-test--endpoint "")
                    "EMACS_AS_HARNESS_TEST_ENDPOINT is not set"
                  "the server EMACS_AS_HARNESS_TEST_ENDPOINT names gave no model"))

     ; IO-22: OpenAI-style raw API interaction messages, Format
     ; ADR-5: Send provider requests asynchronously, Consequences
     (deftest provider-answers-two-requests-at-once ()
       (let ((emacs-as-harness-provider-endpoint provider-test--endpoint)
             (emacs-as-harness-model provider-test--model)
             (emacs-as-harness-provider-seconds 60)
             (ends nil))
         (dotimes (_ 2)
           (emacs-as-harness--raw-api-request
            '(((role . "user") (content . "This is a test. Reply with one word.")))
            (lambda (content) (push (provider-test--text-p content) ends))
            (lambda (reason) (push reason ends))))
         (provider-test--wait-until (lambda () (cdr ends)))
         (assert-equal '(t t) ends "each request gets text")))

     ; UC-44: Get the model's answer in a Conversation, Main success scenario steps 1 and 4
     ; IO-26: Canonical transcript message encoding, Format
     (deftest provider-answers-in-the-transcript ()
       (let* ((root (file-name-as-directory (make-temp-file "provider-test-" t)))
              (emacs-as-harness-session-root (concat root "sessions/"))
              (emacs-as-harness-provider-endpoint provider-test--endpoint)
              (emacs-as-harness-model provider-test--model)
              (emacs-as-harness-provider-seconds 60)
              (text nil))
         (unwind-protect
             (let ((transcript
                    (concat emacs-as-harness-session-root
                            (cl-letf (((symbol-function 'read-string)
                                       (lambda (&rest _) "This is a test. Reply with one word: é")))
                              (emacs-as-harness--start-conversation root))
                            ".org")))
               (provider-test--wait-until
                (lambda ()
                  (with-temp-buffer
                    (insert-file-contents transcript)
                    (setq text (buffer-string)))
                  (string-match-p ":role: assistant" text)))
               (assert-equal t (and (string-match-p
                                     ":role: user\n:content: This is a test. Reply with one word: é\n:END:\n:PROPERTIES:\n:role: assistant\n:content: .+\n:END:\n\\* Tool calls\n"
                                     text)
                                    t)
                             "the transcript holds the user's message, then an answer"))
           (delete-directory root t)))))
   ```

12. Run the tests three times with `../e-unit.el/elk/elk test` from the repository's root, without the variable: 46 tests pass each time, in about 25 seconds, with the message that the end-to-end tests are skipped, and three of `Error running timer`, which `raw-api-request-ends-once-where-its-function-signals` makes. Run them once with the variable set as the knowledge base's note says: 48 pass. Byte-compile emacs-as-harness.el with warnings as errors, writing the compiled file outside the repository: it gives no output. Search emacs-as-harness.el for `url-`, and it and test/ for `UC-39`, `UC-40`, `BR-8`, `BR-35`, `UI-1`, and `UI-29`, each as a whole word: none is found. No python3 process that the tests started is left. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **ADR-14: Send provider requests with an HTTP client of the harness's own**, Decision; **Local Emacs test tool notes**, E-Unit, Elk, and A real server for the end-to-end tests.)
