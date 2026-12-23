---
carried-out: 48ecd01dd5655131ed0e24ea51ccd7117d996919
---

This task lets a request go to another machine over an agreement no file holds. Such an agreement gives way to the file wherever the file may speak of its endpoint.

1. In test/raw-api-request-test.el, put this in the place of `raw-api-test--call-with-home`, so that no agreement held in one test reaches another. (**BR-51: Nothing goes to another machine without the user's agreement**, Example 8.)

   ```emacs-lisp
   (defun raw-api-test--call-with-home (function)
     "Call FUNCTION with the path of the file of agreements, in a home directory of
   the test's own: the one there is, or one made for the call, with no agreement
   held in Emacs."
     (let ((path "/.emacs.d/emacs-as-harness/agreed-providers"))
       (if raw-api-test--home
           (funcall function (concat raw-api-test--home path))
         (let* ((raw-api-test--home (make-temp-file "raw-api-home-" t))
                (emacs-as-harness--held nil)
                (emacs-as-harness--not-kept nil)
                (default-directory (expand-file-name default-directory))
                (process-environment (cons (concat "HOME=" raw-api-test--home)
                                           process-environment)))
           (unwind-protect
               (funcall function (concat raw-api-test--home path))
             (delete-directory raw-api-test--home t))))))
   ```

2. Add these at the end of the same file, and see the three tests fail. (**BR-51: Nothing goes to another machine without the user's agreement**, Rule and Example 8; **UI-48: The reply where an agreement to a provider cannot be kept**; **IO-36: Where agreements to providers are kept**, the paragraph on the writer.)

   ```emacs-lisp
   (defun raw-api-test--said (function)
     "What the echo area shows in turn while FUNCTION runs."
     (let ((shown nil))
       (cl-letf (((symbol-function 'message)
                  (lambda (&rest arguments)
                    (push (apply #'format-message arguments) shown)))
                 ((symbol-function 'current-message) (lambda () (car shown))))
         (funcall function))
       (reverse shown)))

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
   ; IO-36: Where agreements to providers are kept, the paragraph on the writer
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
   ```

3. In emacs-as-harness.el, put these above `emacs-as-harness--agreements`. Another message of the harness's stands below the reply for as long as the reply still shows; each is in *Messages* once. (**UI-48: The reply where an agreement to a provider cannot be kept**.)

   ```emacs-lisp
   ; UI-48: The reply where an agreement to a provider cannot be kept
   (defvar emacs-as-harness--not-kept nil
     "Reply that an agreement is not kept")

   ; UI-48: The reply where an agreement to a provider cannot be kept
   (defun emacs-as-harness--say (text)
     "Say, below the reply that an agreement is not kept where it still shows"
     (let ((shown (current-message)))
       (message "%s" text)
       (when (and shown emacs-as-harness--not-kept
                  (string-prefix-p emacs-as-harness--not-kept shown))
         (let ((message-log-max nil))
           (message "%s\n%s" shown text)))))
   ```

   Put these in the place of `emacs-as-harness--notice` and `emacs-as-harness--tell`, whose messages now go through it. (**UI-45: The notice that a Conversation has its answer, or gets none**; **UI-46: The reply where a function that follows events fails**.)

   ```emacs-lisp
   ; UI-45: The notice that a Conversation has its answer, or gets none
   ; UI-44: The reply where the model provider gives no answer, its reasons
   ; UC-50: Get the model's answer in a Conversation, Main success scenario step 4 and Extensions 1a, 3b, and 4b
   (defun emacs-as-harness--notice (conversation type)
     "Notice"
     (let* ((path (abbreviate-file-name
                   (emacs-as-harness--conversation-transcript conversation)))
            (notice (pcase type
                      ('answered (cons "Answered" path))
                      ('failed (cons "No answer"
                                     (emacs-as-harness--conversation-reason conversation)))
                      ('unwritten (cons "Not written" path)))))
       (when notice
         (let* ((first (seq-find (lambda (message)
                                   (equal (cdr (assq 'role message)) "user"))
                                 (emacs-as-harness--conversation-messages conversation)))
                (line (car (split-string (cdr (assq 'content first)) "\n" t "[ \t\r]+"))))
           (emacs-as-harness--say
            (format "%s: %s (%s)"
                    (car notice)
                    (if (> (length line) 40) (concat (substring line 0 40) "…") line)
                    (cdr notice)))))))

   ; IO-47: The events an Extension can follow, Format, Each field, and the paragraph on the writer
   ; UI-46: The reply where a function that follows events fails
   ; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
   (defun emacs-as-harness--tell (conversation type)
     "Tell event"
     (emacs-as-harness--notice conversation type)
     (run-hook-wrapped
      'emacs-as-harness-event-functions
      (lambda (function)
        (condition-case failure
            (funcall function
                     (list :type type
                           :session-id (emacs-as-harness--conversation-session-id
                                        conversation)))
          ((error quit)
           (emacs-as-harness--say
            (format "%s failed: %s"
                    (if (symbolp function) function "unnamed function")
                    (error-message-string failure)))))
        nil)))
   ```

4. Put these in the place of `emacs-as-harness--agreed-p`, `emacs-as-harness--keep-agreement`, and `emacs-as-harness--may-use-p`, and see the tests of step 2 pass. (**BR-51: Nothing goes to another machine without the user's agreement**, Rule and Examples 1 to 4, 7, and 8; **IO-36: Where agreements to providers are kept**; **UI-48: The reply where an agreement to a provider cannot be kept**; **UC-50: Get the model's answer in a Conversation**, Extension 1c.)

   ```emacs-lisp
   ; IO-36: Where agreements to providers are kept, Format and Each field
   ; BR-51: Nothing goes to another machine without the user's agreement, Rule and Examples 3, 4, and 7
   (defun emacs-as-harness--agreed ()
     "Agreed endpoints, or nil where they cannot be read"
     (condition-case nil
         (with-temp-buffer
           (let ((coding-system-for-read 'utf-8-unix))
             (insert-file-contents emacs-as-harness--agreements))
           (split-string (buffer-string) "\r?\n"))
       (file-missing (list ""))
       (error nil)))

   ; IO-36: Where agreements to providers are kept, Format and the paragraph on the writer
   ; UC-50: Get the model's answer in a Conversation, Extension 1c
   ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
   ; Emacs Lisp HTTP and JSON interfaces, What asks the user about a file another holds
   (defun emacs-as-harness--keep-agreement (endpoint)
     "Keep agreement"
     (unless (member endpoint (emacs-as-harness--agreed))
       (let ((coding-system-for-read 'utf-8-unix)
             (coding-system-for-write 'utf-8-unix)
             (file (file-truename emacs-as-harness--agreements)))
         (make-directory (file-name-directory file) t)
         (with-temp-buffer
           (when (file-exists-p file)
             (insert-file-contents file))
           (goto-char (point-max))
           (unless (bolp) (insert "\n"))
           (insert endpoint "\n")
           (emacs-as-harness--replace-file file)))))

   ; BR-51: Nothing goes to another machine without the user's agreement, Rule and Example 8
   (defvar emacs-as-harness--held nil
     "Agreed endpoints not kept, each with whether the file could be read")

   ; BR-51: Nothing goes to another machine without the user's agreement, Rule and Example 8
   ; UI-48: The reply where an agreement to a provider cannot be kept
   ; UC-50: Get the model's answer in a Conversation, Extension 1c
   (defun emacs-as-harness--hold-agreement (endpoint host)
     "Hold agreement"
     (push (cons endpoint (and (emacs-as-harness--agreed) t)) emacs-as-harness--held)
     (setq emacs-as-harness--not-kept
           (format "Your agreement to %s is not kept: %s cannot be written."
                   host emacs-as-harness--agreements))
     (emacs-as-harness--say emacs-as-harness--not-kept))

   ; BR-51: Nothing goes to another machine without the user's agreement, Rule and Examples 1 to 4, 7, and 8
   ; IO-36: Where agreements to providers are kept, the paragraph on the writer
   (defun emacs-as-harness--agreed-p (endpoint)
     "Agreed"
     (let ((agreed (emacs-as-harness--agreed))
           (held (assoc endpoint emacs-as-harness--held)))
       (cond ((member endpoint agreed)
              (setq emacs-as-harness--held (delq held emacs-as-harness--held))
              t)
             ((and held agreed (not (cdr held)))
              (setq emacs-as-harness--held (delq held emacs-as-harness--held))
              nil)
             (held t))))

   ; BR-51: Nothing goes to another machine without the user's agreement, Rule and Examples 1 to 4, 7, and 8
   ; UC-50: Get the model's answer in a Conversation, Extension 1c
   ; DD-20: Conversation status, asking
   (defun emacs-as-harness--may-use-p (endpoint on-status)
     "May use"
     (when-let* ((address (ignore-errors (emacs-as-harness--endpoint-address endpoint)))
                 (host (plist-get address :host)))
       (or (emacs-as-harness--this-machine-p host)
           (emacs-as-harness--agreed-p endpoint)
           (progn
             (funcall on-status 'asking)
             (when (emacs-as-harness--agree-p address)
               (condition-case nil
                   (emacs-as-harness--keep-agreement endpoint)
                 (error (emacs-as-harness--hold-agreement endpoint host)))
               t)))))
   ```

5. Run every test, from the repository's folder as it is under the home directory: 80 pass, and 82 with EMACS_AS_HARNESS_TEST_ENDPOINT set as the knowledge base's note says; no `agreed-providers` file has come or changed under the home directory of whoever runs them. Byte-compile emacs-as-harness.el with warnings as errors, writing the compiled file outside the repository: it gives no output. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **Local Emacs test tool notes**, E-Unit, Elk, and A real server for the end-to-end tests.)
