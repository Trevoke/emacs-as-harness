---
carried-out: 4d4c66ae03520485f7c1951e497a1fa594ea5a1e
---

1. Add the helpers and the three tests below at the end of test/emacs-as-harness-test.el, and see the first two fail. The first has another Emacs ended in the middle of its write by a limit on the size of a file. The third passes on the code as it is, and keeps what it asserts. (**BR-50: A Conversation goes on only once its transcript is whole**, Rule and Example 1; **IO-8: Canonical transcript filename**, Format; **Emacs Lisp HTTP and JSON interfaces**, What a write that fails leaves.)

   ```emacs-lisp
   (defun emacs-as-harness-test--call-with-transcript (function)
     "Call FUNCTION with a transcript that is alone in its directory."
     (let ((emacs-as-harness-session-root
            (file-name-as-directory (make-temp-file "transcript-" t))))
       (unwind-protect
           (funcall function
                    (emacs-as-harness--write-canonical-transcript "ses_123" "/p/"))
         (set-file-modes emacs-as-harness-session-root #o700)
         (delete-directory emacs-as-harness-session-root t))))

   (defun emacs-as-harness-test--file-string (path)
     (with-temp-buffer
       (insert-file-contents path)
       (buffer-string)))

   ; BR-50: A Conversation goes on only once its transcript is whole, Rule
   ; Emacs Lisp HTTP and JSON interfaces, What a write that fails leaves
   (deftest emacs-as-harness-append-cut-short-leaves-transcript-whole ()
     (emacs-as-harness-test--call-with-transcript
      (lambda (transcript)
        (let ((before (emacs-as-harness-test--file-string transcript)))
          (assert-equal
           t
           (stringp
            (call-process
             "bash" nil nil nil "-c" "ulimit -c 0 -f 40; exec \"$@\"" "bash"
             (expand-file-name invocation-name invocation-directory)
             "-Q" "--batch"
             "-L" (file-name-directory (locate-library "emacs-as-harness"))
             "-l" "emacs-as-harness" "--eval"
             (format "(emacs-as-harness--append-message %S \"assistant\" (make-string 200000 ?x))"
                     transcript)))
           "a limit on the size of a file ends the other Emacs as it writes")
          (assert-equal before (emacs-as-harness-test--file-string transcript))
          (assert-equal '("ses_123.org")
                        (directory-files (file-name-directory transcript) nil "\\.org\\'")
                        "what is left of the write has no transcript's name")))))

   ; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 1
   ; Emacs Lisp HTTP and JSON interfaces, What a write that fails leaves
   (deftest emacs-as-harness-append-that-fails-changes-nothing ()
     (emacs-as-harness-test--call-with-transcript
      (lambda (transcript)
        (let ((before (emacs-as-harness-test--file-string transcript))
              (directory (file-name-directory transcript))
              (append-fails
               (lambda ()
                 (condition-case nil
                     (progn (emacs-as-harness--append-message transcript "user" "x") nil)
                   ((error quit) t)))))
          (dolist (condition '(file-error quit))
            (let ((write-region-annotate-functions
                   (list (lambda (&rest _) (signal condition nil)))))
              (assert-equal t (funcall append-fails) (format "%s" condition))))
          (set-file-modes transcript #o444)
          (assert-equal t (funcall append-fails) "a read-only transcript")
          (set-file-modes transcript #o644)
          (set-file-modes directory #o500)
          (assert-equal t (funcall append-fails) "a read-only directory")
          (assert-equal before (emacs-as-harness-test--file-string transcript))
          (assert-equal '("ses_123.org")
                        (directory-files directory nil directory-files-no-dot-files-regexp)
                        "nothing else is left")))))

   ; BR-50: A Conversation goes on only once its transcript is whole, Rule
   ; IO-8: Canonical transcript filename, Format
   (deftest emacs-as-harness-append-keeps-link-and-modes ()
     (emacs-as-harness-test--call-with-transcript
      (lambda (transcript)
        (let ((target (expand-file-name "elsewhere" (file-name-directory transcript))))
          (rename-file transcript target)
          (make-symbolic-link target transcript)
          (set-file-modes target #o640)
          (emacs-as-harness--append-message transcript "user" "x")
          (assert-equal target (file-symlink-p transcript))
          (assert-equal #o640 (file-modes target))
          (assert-equal t (and (string-search ":content: x\n"
                                              (emacs-as-harness-test--file-string target))
                               t))))))
   ```

2. In emacs-as-harness.el, put this above `emacs-as-harness--append-message`. The new file gets the transcript's modes before it is written, so that one the user has made read-only cannot be written; the order matters. A failure of `delete-file` is passed over, since the file is gone where the rename was made. (**BR-50: A Conversation goes on only once its transcript is whole**, Rule and Example 1; **IO-8: Canonical transcript filename**, Format; **Emacs Lisp HTTP and JSON interfaces**, What a write that fails leaves.)

   ```emacs-lisp
   ; BR-50: A Conversation goes on only once its transcript is whole, Rule and Example 1
   ; IO-8: Canonical transcript filename, Format
   ; Emacs Lisp HTTP and JSON interfaces, What a write that fails leaves
   (defun emacs-as-harness--replace-file (path)
     "Replace file"
     (let* ((file (file-truename path))
            (new (make-temp-file (concat file ".")))
            (write-region-inhibit-fsync nil))
       (unwind-protect
           (progn
             (set-file-modes new (file-modes file))
             (write-region (point-min) (point-max) new nil 'silent)
             (rename-file new file t))
         (ignore-errors (delete-file new)))))
   ```

3. In `emacs-as-harness--append-message`, put `(emacs-as-harness--replace-file transcript)` in the place of the whole `write-region` form, its lock name with it, and see the three tests pass. The citations stay: no Buffer visits the new file, so Emacs still asks nothing, as `emacs-as-harness-append-asks-nothing-about-open-transcript` asserts. (**BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule; **BR-50: A Conversation goes on only once its transcript is whole**, Rule; **Emacs Lisp HTTP and JSON interfaces**, What asks the user about a file another holds.)
4. Run every test: 62 pass, and 64 with EMACS_AS_HARNESS_TEST_ENDPOINT set as the knowledge base's note says. Byte-compile emacs-as-harness.el with warnings as errors, writing the compiled file outside the repository: it gives no output. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **Local Emacs test tool notes**, E-Unit, Elk, and A real server for the end-to-end tests.)
