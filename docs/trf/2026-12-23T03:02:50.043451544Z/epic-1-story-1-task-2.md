---
carried-out: false
---

1. In emacs-as-harness.el and test/, bring the ten citations of a withdrawn record up to date, changing nothing else in them: the eight of `UC-27: Inspect a project read-only` cite **UC-40: Inspect a project read-only**, with the steps they name now; `UC-29: Get the model's answer in a Conversation` cites **UC-39: Get the model's answer in a Conversation**, with the steps it names now; and `UI-2: The command that starts a Conversation` cites **UI-31: The command that starts a Conversation**. (**UC-40: Inspect a project read-only**, Main success scenario steps 1 and 2; **UC-39: Get the model's answer in a Conversation**, Main success scenario steps 1 and 4; **UI-31: The command that starts a Conversation**.)
2. Replace test/raw_api_server.py with the server below, a real HTTP server on 127.0.0.1 that runs until the test ends it. It counts its requests, writes each file whole, keeps connections open as HTTP/1.1 does, and takes a mode after its two file names: none, `echo`, `body TEXT`, `status CODE [HEADER VALUE]`, `hold SECONDS`, `close` (no reply), or `cut` (a reply broken off). The tests there are pass on it as they are. (**IO-22: OpenAI-style raw API interaction messages**, Format; **Local Emacs test tool notes**, A test waits for an asynchronous answer.)

   ```python
   import http.server
   import json
   import os
   import sys
   import time

   port_file, request_file = sys.argv[1:3]
   mode, *arguments = sys.argv[3:] or ["answer"]
   requests = 0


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
           requests += 1
           body = self.rfile.read(int(self.headers.get("Content-Length", "0"))).decode("utf-8")
           write(request_file, json.dumps({"path": self.path, "content_type": self.headers.get("Content-Type"), "authorization": self.headers.get("Authorization"), "requests": requests, "body": body}))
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
           elif mode == "close":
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
   write(port_file, str(server.server_port))
   server.serve_forever()
   ```

3. In test/raw-api-request-test.el, define `raw-api-test--directory` before the other helpers as `(file-name-directory (or load-file-name buffer-file-name))`, and add the helpers below after them. Every wait has a bound: 5 seconds for the answer, and a test that waits for nothing to happen says for how long. `raw-api-test--ask` sends one request to the real server, gives back what the two functions were called with, the server's record of the request, and what `observe` returned, and itself asserts that nothing had come when the request returned, and that no process, buffer, or timer of the request is left. Nothing in this file stands in for the request. (**ADR-5: Send provider requests asynchronously**, Decision; **Local Emacs test tool notes**, A test waits for an asynchronous answer.)

   ```emacs-lisp
   (defun raw-api-test--wait-until (predicate seconds)
     (let ((deadline (+ (float-time) seconds)))
       (while (and (not (funcall predicate)) (< (float-time) deadline))
         (accept-process-output nil 0.02))
       (and (funcall predicate) t)))

   (defun raw-api-test--request-buffers ()
     (seq-filter (lambda (buffer) (string-prefix-p " *http" (buffer-name buffer)))
                 (buffer-list)))

   (defun raw-api-test--ask (server-args &optional observe endpoint)
     "Ends, the server's record of the request, and what OBSERVE returned."
     (let* ((script (expand-file-name "raw_api_server.py" raw-api-test--directory))
            (port-file (make-temp-name "/tmp/opencode/raw-api-port-"))
            (request-file (make-temp-name "/tmp/opencode/raw-api-request-"))
            (server (apply #'start-process "raw-api-test" nil "python3"
                           script port-file request-file server-args))
            (processes (process-list))
            (timers (copy-sequence timer-list))
            (ends nil))
       (unwind-protect
           (progn
             (assert-equal t (raw-api-test--wait-for-file port-file server))
             (let ((emacs-as-harness-provider-endpoint
                    (or endpoint
                        (format "http://127.0.0.1:%s/v1"
                                (raw-api-test--file-string port-file))))
                   (emacs-as-harness-model "test-model"))
               (emacs-as-harness--raw-api-request
                '(((role . "user") (content . "Inspect this project")))
                (lambda (content) (push (list 'answer content) ends))
                (lambda (reason) (push (list 'no-answer reason) ends)))
               (assert-equal nil ends "nothing has come when the request returns")
               (raw-api-test--wait-until (lambda () ends) 5)
               (let ((observed (and observe (funcall observe request-file))))
                 (assert-equal nil (seq-difference (process-list) processes)
                               "the request leaves no process")
                 (assert-equal nil (raw-api-test--request-buffers)
                               "the request leaves no buffer")
                 (assert-equal nil (seq-remove (lambda (timer) (symbolp (timer--function timer)))
                                               (seq-difference timer-list timers))
                               "the request leaves no timer")
                 (list ends
                       (and (file-exists-p request-file)
                            (raw-api-test--read-json request-file))
                       observed))))
         (when (process-live-p server) (delete-process server))
         (dolist (file (list port-file request-file
                             (concat request-file ".replied")))
           (when (file-exists-p file) (delete-file file))))))
   ```

4. In the same file, remove the test `raw-api-request-without-response-buffer-keeps-current-buffer`, with its citations. Removed because it stands in for `url-retrieve-synchronously`, which **ADR-5: Send provider requests asynchronously**, Decision, has the harness no longer call; `raw-api-request-keeps-current-buffer-and-point` below asserts the behaviour **BR-17: User source state changes only by a change the user approved** gives. Rewrite `raw-api-request` to use `raw-api-test--ask`, keeping what it asserts of the path, the content type, the model, and the messages. Before the first of them, add step 5's defcustom with a default of nil, and give `emacs-as-harness--raw-api-request` its three arguments and an empty body, so that the tests fail and do not signal an error. Then write these tests, one at a time, each cited to what stands after it, and see each fail before the part of step 5's code that passes it; one that passes at once on code written for an earlier one is seen to fail by taking out, for one run, the line it rests on:
   - `raw-api-request`: ends once, `((answer "Inspection complete"))`, and the request had no Authorization header. (**IO-22: OpenAI-style raw API interaction messages**, Format and Each field; **ADR-5: Send provider requests asynchronously**, Decision.)
   - `raw-api-request-gives-null-content`: `body` with a message whose content is null ends `((answer nil))`. (**IO-22: OpenAI-style raw API interaction messages**, Each field: content.)
   - `raw-api-request-gives-http-error`: `status` 500, 404, 401, 401 with `WWW-Authenticate` `Basic realm="x"`, and 401 with `WWW-Authenticate` `Bearer` each end `((no-answer "HTTP [code]"))` after exactly one request. (**UI-29: The reply where the model provider gives no answer**, second case; **IO-22: OpenAI-style raw API interaction messages**, Each field: key.)
   - `raw-api-request-follows-no-redirect`: `status` 302 and 307, each with `Location` `/elsewhere`, end `((no-answer "HTTP [code]"))`; the server got exactly one request, for `/v1/chat/completions`. (**BR-35: Nothing goes to another machine without the user's agreement**, Rule; **UI-29: The reply where the model provider gives no answer**, second case.)
   - `raw-api-request-gives-unreadable-answer`: `body hello`, `body {"choices":[]}`, `body {"choices":[{"message":{"content":7}}]}`, `close`, and `cut` each end `((no-answer "unreadable answer"))`. (**UI-29: The reply where the model provider gives no answer**, third case; **IO-22: OpenAI-style raw API interaction messages**, Format.)
   - `raw-api-request-tells-provider-cannot-be-reached`: the endpoints `http://127.0.0.1:1/v1`, where nothing listens, and `http://no-such-host.invalid/v1` each end `((no-answer "cannot reach [endpoint]"))`. (**UI-29: The reply where the model provider gives no answer**, first case.)
   - `emacs-as-harness-provider-seconds-default`, in test/emacs-as-harness-test.el: the defcustom is 600. (**DD-17: Provider time limit defcustom**, ProviderSeconds doc comment.)
   - `raw-api-request-drops-reply-after-time-limit`: with `emacs-as-harness-provider-seconds` 1 and `hold 2`, `observe` waits up to 5 seconds for the file `[request-file].replied`, asserts that it came, and waits 0.3 seconds more; the ends are still `((no-answer "no answer in 1 seconds"))` and nothing else. (**UC-39: Get the model's answer in a Conversation**, Extension 1a; **DD-17: Provider time limit defcustom**, ProviderSeconds doc comment; **UI-29: The reply where the model provider gives no answer**, fourth case.)
   - `raw-api-request-ends-once`: with the time limit 1 and a server that answers at once, `observe` waits 1.5 seconds; the ends are still `((answer "Inspection complete"))`. (**DD-17: Provider time limit defcustom**, ProviderSeconds doc comment.)
   - `raw-api-request-keeps-current-buffer-and-point`: in a buffer holding `user text` with point at 3, after an answer, after `status 500`, and after `hold 3` with the time limit 1, the current buffer, its text, and point are as they were. (**BR-17: User source state changes only by a change the user approved**, Rule; **UL-11: User source state**, definition.)
   - `raw-api-request-uses-no-proxy`: with `url-proxy-services` bound to `(("http" . "127.0.0.1:1"))`, the answer comes from the endpoint. (**BR-35: Nothing goes to another machine without the user's agreement**, Example 1.)
   - `raw-api-request-sends-no-stored-credentials`: with `url-registered-auth-schemes` bound to a `"basic"` scheme whose function returns `"Basic stored"`, the request had no Authorization header. (**IO-22: OpenAI-style raw API interaction messages**, Each field: key.)
5. In emacs-as-harness.el, require `url-auth` and `url-http` after `url`, add the defcustom, and replace `emacs-as-harness--raw-api-request` with what is below. The synchronous request goes, with its giving an error reply as an empty answer: **ADR-5: Send provider requests asynchronously**, Decision, and **UC-39: Get the model's answer in a Conversation**, step 1a1, say otherwise. The function returns nil at once, and calls exactly one of `on-answer`, with the content, which may be nil, and `on-no-answer`, with the reason: later, or before it returns where Emacs cannot use the endpoint at all, as with one that is no URL. Whichever way a request ends, `end` first cancels both timers, then silences and deletes the process and kills its buffer, and only then calls the function; so a reply that comes after the time limit has nothing to reach. The timer that runs each second is there because Emacs tells of an unknown host by the process's status alone. (**ADR-5: Send provider requests asynchronously**, Decision; **UC-39: Get the model's answer in a Conversation**, Main success scenario step 1 and Extension 1a; **UI-29: The reply where the model provider gives no answer**, cases 1 to 4; **DD-17: Provider time limit defcustom**, ProviderSeconds doc comment; **IO-22: OpenAI-style raw API interaction messages**, Format and Each field; **BR-35: Nothing goes to another machine without the user's agreement**, Rule; **Emacs Lisp HTTP and JSON interfaces**, What ends a request url-retrieve sent, and what does not, and What url-retrieve sends that it was not told to.)

   ```emacs-lisp
   ; DD-17: Provider time limit defcustom, ProviderSeconds doc comment
   (defcustom emacs-as-harness-provider-seconds 600
     "Provider time limit"
     :type 'natnum
     :group 'emacs-as-harness)
   ```

   ```emacs-lisp
   ; Emacs Lisp HTTP and JSON interfaces, What ends a request url-retrieve sent, and what does not
   (defvar url-http-end-of-headers)
   (defvar url-http-extra-headers)
   (defvar url-http-process)
   (defvar url-http-response-status)

   ; IO-22: OpenAI-style raw API interaction messages, Each field: choices and content
   (defun emacs-as-harness--response-content ()
     "Response content"
     (condition-case nil
         (let* ((json-array-type 'list)
                (json-object-type 'alist)
                (json-key-type 'symbol)
                (json-null :null)
                (response (json-read-from-string
                           (decode-coding-string
                            (buffer-substring-no-properties
                             url-http-end-of-headers (point-max))
                            'utf-8)))
                (message (cdr (assq 'message (car (cdr (assq 'choices response))))))
                (content (cdr (assq 'content message))))
           (cond ((stringp content) (list content))
                 ((eq content :null) (list nil))))
       (error nil)))

   ; Emacs Lisp HTTP and JSON interfaces, What ends a request url-retrieve sent, and what does not
   (defun emacs-as-harness--discard-request (buffer)
     "Discard request"
     (when (buffer-live-p buffer)
       (let ((process (buffer-local-value 'url-http-process buffer))
             (kill-buffer-query-functions nil))
         (when (processp process)
           (set-process-sentinel process #'ignore)
           (set-process-filter process #'ignore)
           (delete-process process))
         (kill-buffer buffer))))

   ; IO-22: OpenAI-style raw API interaction messages, Each field: key
   ; Emacs Lisp HTTP and JSON interfaces, What ends a request url-retrieve sent, and what does not
   ; Emacs Lisp HTTP and JSON interfaces, What url-retrieve sends that it was not told to
   (defun emacs-as-harness--keep-request-unauthenticated (buffer)
     "Keep request unauthenticated"
     (with-current-buffer buffer
       (setq-local url-registered-auth-schemes nil)
       (add-function :before (process-filter url-http-process)
                     (lambda (&rest _)
                       (when (buffer-live-p buffer)
                         (with-current-buffer buffer
                           (unless (assoc "Authorization" url-http-extra-headers)
                             (push (cons "Authorization" "")
                                   url-http-extra-headers))))))))

   ; ADR-5: Send provider requests asynchronously, Decision
   ; UC-39: Get the model's answer in a Conversation, Extension 1a
   ; UI-29: The reply where the model provider gives no answer, cases 1 to 4
   ; DD-17: Provider time limit defcustom, ProviderSeconds doc comment
   ; IO-22: OpenAI-style raw API interaction messages, Format and Each field
   ; BR-9: Raw API endpoint is configurable through a defcustom, Rule
   ; BR-10: Raw API model is configurable through a defcustom, Rule
   ; BR-35: Nothing goes to another machine without the user's agreement, Rule
   ; Emacs Lisp HTTP and JSON interfaces, What ends a request url-retrieve sent, and what does not
   ; Emacs Lisp HTTP and JSON interfaces, What url-retrieve sends that it was not told to
   (defun emacs-as-harness--raw-api-request (messages on-answer on-no-answer)
     "Raw API request"
     (let* ((endpoint emacs-as-harness-provider-endpoint)
            (seconds emacs-as-harness-provider-seconds)
            (unreachable (format "cannot reach %s" endpoint))
            (buffer nil)
            (timers nil)
            (end (lambda (function argument)
                   (mapc #'cancel-timer timers)
                   (emacs-as-harness--discard-request buffer)
                   (funcall function argument)))
            (url-request-method "POST")
            (url-request-extra-headers '(("Content-Type" . "application/json")))
            (url-request-data (encode-coding-string
                               (json-encode `((model . ,emacs-as-harness-model)
                                              (messages . ,messages)))
                               'utf-8))
            (url-request-noninteractive t)
            (url-max-redirections 0)
            (url-proxy-locator (lambda (&rest _) "DIRECT")))
       (condition-case nil
           (progn
             (setq buffer
                   (url-retrieve
                    (concat endpoint "/chat/completions")
                    (lambda (status)
                      (let ((code url-http-response-status)
                            (content (emacs-as-harness--response-content)))
                        (cond
                         ((and code (not (<= 200 code 299)))
                          (funcall end on-no-answer (format "HTTP %d" code)))
                         ((and (null code) (plist-get status :error))
                          (funcall end on-no-answer unreachable))
                         (content (funcall end on-answer (car content)))
                         (t (funcall end on-no-answer "unreadable answer")))))
                    nil t t))
             (emacs-as-harness--keep-request-unauthenticated buffer)
             (let ((process (buffer-local-value 'url-http-process buffer)))
               (setq timers
                     (list
                      (run-at-time seconds nil
                                   (lambda ()
                                     (funcall end on-no-answer
                                              (format "no answer in %d seconds"
                                                      seconds))))
                      (run-at-time 1 1
                                   (lambda ()
                                     (when (eq (process-status process) 'failed)
                                       (funcall end on-no-answer unreachable))))))))
         (error (funcall end on-no-answer unreachable)))
       nil))
   ```

6. In test/raw-api-start-test.el, add the helper below before `start-test--invoke`, and have `start-test--invoke` call it with the server's process where it now waits for the request file, before it reads that file and before it deletes the server. In the three tests that stand in for `emacs-as-harness--raw-api-request`, have the stand-in take the three arguments and return nothing of use; they assert what comes before the request. Then write two tests:
   - `raw-api-start-appends-nothing-where-no-answer-comes`: with `status 500`, the transcript, compared whole, ends its Messages section with the user's message. (**UC-39: Get the model's answer in a Conversation**, Extension 1a; **IO-26: Canonical transcript message encoding**, Format.)
   - `raw-api-start-returns-before-the-answer`: with `hold 0.5`, the transcript read as soon as `emacs-as-harness--start-conversation` returns holds the user's message and no `:role: assistant`; once the request has ended it holds the answer. (**UC-39: Get the model's answer in a Conversation**, Main success scenario steps 1 and 4; **ADR-5: Send provider requests asynchronously**, Decision.)

   ```emacs-lisp
   (defun start-test--wait-until-request-ends (server)
     (let ((deadline (+ (float-time) 5)))
       (while (and (seq-find (lambda (process)
                               (and (not (eq process server))
                                    (process-contact process :host)))
                             (process-list))
                   (< (float-time) deadline))
         (accept-process-output nil 0.02))))
   ```

7. In `emacs-as-harness--start-conversation`, append the user's messages as now, then call `emacs-as-harness--raw-api-request` with the messages, a function that appends an assistant message with the content it is given to this Conversation's transcript, and `ignore`; the reason is kept with the Conversation's status in task 3. Return the session_id at once, as now. Cite **UC-39: Get the model's answer in a Conversation**, Extension 1a, beside its steps. (**UC-39: Get the model's answer in a Conversation**, Main success scenario steps 1 and 4 and Extension 1a; **IO-26: Canonical transcript message encoding**, Each field: content; **ADR-5: Send provider requests asynchronously**, Decision.)
8. Run the tests three times with `../e-unit.el/elk/elk test` from the repository's root, since their order changes from run to run: 34 tests pass each time. Byte-compile emacs-as-harness.el with warnings as errors, writing the compiled file outside the repository: it gives no output. Search emacs-as-harness.el and test/ for `UC-27`, `UC-29`, `UI-2` and `url-retrieve-synchronously`, each as a whole word: none is found. No python3 process that the tests started is left. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **Local Emacs test tool notes**, E-Unit and Elk.)
