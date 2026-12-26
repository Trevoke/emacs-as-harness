;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'emacs-as-harness)

(defun try-test--wait-until (predicate)
  (let ((deadline (+ (float-time) 20)))
    (while (and (not (funcall predicate)) (< (float-time) deadline))
      (accept-process-output nil 0.02))
    (and (funcall predicate) t)))

(defun try-test--error (given)
  "GIVEN, or nil where it says that the text loaded"
  (and (not (consp given)) given))

(defun try-test--outcome (name text)
  "The error of a try of TEXT under NAME, `none' where it gives nothing"
  (try-test--error (try-test--given name text)))

(defun try-test--given (name text)
  "What a try of TEXT under NAME gives, `none' where it gives nothing"
  (let ((outcome 'none))
    (emacs-as-harness--try-extension name text (lambda (given) (setq outcome given)))
    (try-test--wait-until (lambda () (not (eq outcome 'none))))
    outcome))

(defun try-test--named (text)
  "The names the user is told where TEXT is the Extension a"
  (emacs-as-harness--try-redefines "a" (try-test--given "a" text)))

(defun try-test--descendants ()
  "Processes started by this Emacs and by those it started"
  (let ((found (list (emacs-pid)))
        (parents (mapcar (lambda (pid)
                           (cons pid (alist-get 'ppid (process-attributes pid))))
                         (list-system-processes)))
        (more t))
    (while more
      (setq more nil)
      (pcase-dolist (`(,pid . ,parent) parents)
        (when (and (memq parent found) (not (memq pid found)))
          (push pid found)
          (setq more t))))
    (remq (emacs-pid) found)))

(defun try-test--running-p (pid)
  (let ((state (alist-get 'state (process-attributes pid))))
    (and state (not (equal state "Z")))))

(defun try-test--elsewhere (script word directory text)
  "What a try of TEXT gives in an Emacs that has the harness from DIRECTORY.
bash runs SCRIPT, with WORD as its $0, which starts that Emacs."
  (with-temp-buffer
    (call-process
     (executable-find "bash") nil '(t nil) nil "-c" script word
     (expand-file-name invocation-name invocation-directory) "-Q" "--batch" "-L" directory
     "--eval" (prin1-to-string
               `(progn
                  (require 'emacs-as-harness)
                  (let ((outcome 'none))
                    (emacs-as-harness--try-extension
                     "a" ,text (lambda (given) (setq outcome given)))
                    (with-timeout (20)
                      (while (eq outcome 'none)
                        (accept-process-output nil 0.02)))
                    (prin1 (if (consp outcome) nil outcome))))))
    (goto-char (point-min))
    (read (current-buffer))))


(if (not (executable-find "bwrap"))
    (message "Skipped emacs-as-harness-try-test.el: bwrap is not on the PATH")

  ; UC-65: Have a model write an Extension of one file, Main success scenario step 2
  ; ADR-12: Evaluate a model's Emacs Lisp in a separate Emacs, Decision
  (deftest emacs-as-harness-try-loads-elsewhere-and-holds-nobody-up ()
    (let ((outcome 'none))
      (emacs-as-harness--try-extension
       "insert-date"
       ";;; insert-date.el --- Insert today's date -*- lexical-binding: t -*-
\(defun insert-date ()
  \"Insert today's date.\"
  (interactive)
  (insert (format-time-string \"%Y-%m-%d\")))
\(provide 'insert-date)"
       (lambda (given) (setq outcome given)))
      (assert-equal 'none outcome "the call returns before the outcome is there")
      (try-test--wait-until (lambda () (not (eq outcome 'none))))
      (assert-equal nil (try-test--error outcome) "insert-date loads")
      (assert-equal nil
                    (try-test--outcome
                     "uses-harness"
                     "(require 'emacs-as-harness)\n(provide 'uses-harness)")
                    "a text that requires the harness loads")
      (assert-equal '(nil nil) (list (fboundp 'insert-date) (featurep 'insert-date))
                    "nothing of the text is in the running Emacs")))

  ; IO-83: Arguments and results of the Tools that change Emacs, Each field: error
  ; IO-78: What the separate Emacs that tries an Extension can see, the paragraph on the writer
  ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
  (deftest emacs-as-harness-try-gives-the-error-of-a-text-that-does-not-load ()
    (let ((cases '(("(car no-such-variable)" . "\\`Symbol.s value as variable is void: no-such-variable\\'")
                   ("(error \"é — 日本語 %s\" (string #xd800))" . "\\`é — 日本語 \uFFFD\\'")
                   ("(defun a-one ()" . "\\`End of file during parsing")
                   ("(defun a-one ())" . "\\`text does not provide a\\'")
                   ("(kill-emacs 0)" . "\\`text does not provide a\\'")
                   ("(read-string \"? \")" . "Error reading from stdin\\'")
                   ("(princ \"\\n{\\\"error\\\":null,\\\"provided\\\":true}\\n\") (kill-emacs 0)"
                    . "\\`text does not provide a\\'")
                   (";; -*- lexical-binding: t -*-\n(princ \"bwrap: made up\\n\" #'external-debugging-output) (kill-emacs 0)"
                    . "\\`text does not provide a\\'")
                   ("Content-Type: text/enriched\nText-Width: 70\n\n(provide 'a)"
                    . "void: Content-Type:"))))
      (assert-equal
       nil
       (cl-loop for (text . expected) in cases
                for outcome = (try-test--outcome "a" text)
                unless (and (stringp outcome) (string-match-p expected outcome))
                collect (list text outcome))
       "each text gives its error")))

  ; UL-17: Confined command
  ; IO-78: What the separate Emacs that tries an Extension can see, Format
  (deftest emacs-as-harness-try-keeps-the-text-from-what-is-outside ()
    (let* ((home (file-truename (make-temp-file "try-home-" t)))
           (process-environment (append (list (concat "HOME=" home)
                                              "TRY_TEST_SECRET=made-up-secret")
                                        process-environment))
           (emacs-as-harness-session-root (concat home "/sessions/"))
           (load-path (cons home load-path))
           (written (concat home "/out/written"))
           (kept (list (concat home "/a-file-of-mine") (concat home "/sessions/ses_a.org"))))
      (unwind-protect
          (progn
            (make-directory (concat home "/sessions") t)
            (dolist (file kept)
              (write-region "made up" nil file nil 'silent))
            (assert-equal
             nil
             (try-test--outcome
              "a"
              (format "(defmacro a-write ()
  (make-directory %S t)
  (write-region \"x\" nil %S)
  nil)
\(a-write)
\(provide 'a)" (file-name-directory written) written))
             "the text whose macro writes a file is loaded")
            (assert-equal nil (file-exists-p written) "nothing is written outside")
            (assert-equal
             nil
             (try-test--outcome
              "a"
              (format "(let ((secret (concat \"made-up\" \"-secret\")))
  (dolist (file '(\"/proc/1/environ\" \"/proc/self/environ\"))
    (when (with-temp-buffer
            (insert-file-contents-literally file)
            (search-forward secret nil t))
      (error \"found the secret in %%s\" file)))
  (when (getenv \"TRY_TEST_SECRET\")
    (error \"found the secret\"))
  (dolist (file '%S)
    (when (file-exists-p file)
      (error \"found %%s\" file))))
\(provide 'a)" kept))
             "the text finds no secret, no file of the home, and no transcript"))
        (delete-directory home t))))

  ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
  (deftest emacs-as-harness-try-loads-the-text-it-was-given ()
    (assert-equal nil
                  (try-test--outcome
                   "a"
                   ";; -*- coding: utf-16 -*-
\(unless (equal (length \"é\") 1) (error \"another text\"))
\(provide 'a)")
                  "a cookie does not make it another text"))

  ; BR-44: A Tool's operation ends once, and in time, Rule
  ; IO-78: What the separate Emacs that tries an Extension can see, the paragraph on the writer
  (deftest emacs-as-harness-try-ends-in-time-and-leaves-nothing ()
    (let* ((temporary-file-directory
            (file-name-as-directory (make-temp-file "try-tmp-" t)))
           (scratch temporary-file-directory)
           (emacs-as-harness--try-seconds 1)
           (seen nil))
      (unwind-protect
          (progn
            (dolist (text '("(while t)" "(while t (princ (make-string 1000 ?x)))"))
              (let ((outcome 'none)
                    (begun (float-time)))
                (emacs-as-harness--try-extension "a" text (lambda (given) (setq outcome given)))
                (try-test--wait-until
                 (lambda ()
                   (setq seen (seq-union seen (try-test--descendants)))
                   (not (eq outcome 'none))))
                (assert-equal "a did not load in 1 seconds" outcome "the error is given")
                (assert-equal t (< (- (float-time) begun) 5) "it is given on time")))
            (let* ((outcome 'none)
                   (emacs-as-harness--try-seconds 30)
                   (drop (emacs-as-harness--try-extension
                          "a" "(start-process \"s\" nil \"sleep\" \"7788\") (while t)"
                          (lambda (given) (setq outcome given)))))
              (assert-equal t
                            (try-test--wait-until
                             (lambda ()
                               (seq-some (lambda (pid)
                                           (equal (alist-get 'comm (process-attributes pid))
                                                  "sleep"))
                                         (try-test--descendants))))
                            "the program the text starts runs")
              (setq seen (seq-union seen (try-test--descendants)))
              (funcall drop)
              (accept-process-output nil 0.2)
              (assert-equal 'none outcome "a dropped try gives nothing"))
            (try-test--wait-until
             (lambda () (not (seq-some #'try-test--running-p seen))))
            (assert-equal nil (seq-filter #'try-test--running-p seen) "no process is left")
            (assert-equal nil (directory-files scratch nil directory-files-no-dot-files-regexp)
                          "no temporary directory is left"))
        (delete-directory scratch t))))

  ; UL-17: Confined command
  ; IO-78: What the separate Emacs that tries an Extension can see, Format and Each field: libraries
  (deftest emacs-as-harness-try-passes-on-no-open-directory ()
    (let ((held (make-temp-file "try-held-" t)))
      (unwind-protect
          (progn
            (write-region "made up" nil (concat held "/a-file-of-mine") nil 'silent)
            (assert-equal
             nil
             (try-test--elsewhere
              "exec 7<\"$0\" 12<\"$0\"; exec \"$@\"" held
              (file-name-directory (locate-library "emacs-as-harness"))
              "(dolist (file '(\"/proc/self/fd/7/a-file-of-mine\" \"/proc/self/fd/12/a-file-of-mine\"))
  (when (file-exists-p file) (error \"found %s\" file)))
\(provide 'a)")
             "a directory the running Emacs holds open is not reached"))
        (delete-directory held t))))

  ; IO-78: What the separate Emacs that tries an Extension can see, Each field: libraries and harness
  (deftest emacs-as-harness-try-runs-a-harness-of-symbolic-links ()
    (let ((harness (file-name-directory (locate-library "emacs-as-harness")))
          (links (make-temp-file "try-links-" t)))
      (unwind-protect
          (progn
            (dolist (file (directory-files harness t "\\`emacs-as-harness.*\\.el\\'"))
              (make-symbolic-link file (expand-file-name (file-name-nondirectory file) links)))
            (assert-equal
             nil
             (try-test--elsewhere "exec \"$@\"" "bash" links "(provide 'a)")
             "a text is tried where the harness's files are links"))
        (delete-directory links t))))

  ; UL-17: Confined command
  (deftest emacs-as-harness-try-reaches-no-network ()
    (let ((server (make-network-process :name "try-test" :server t :host "127.0.0.1"
                                        :service t :noquery t)))
      (unwind-protect
          (assert-equal
           nil
           (try-test--outcome
            "a"
            (format "(when (ignore-errors
        (make-network-process :name \"a\" :host \"127.0.0.1\" :service %d))
  (error \"connected\"))
\(provide 'a)" (process-contact server :service)))
           "a port open on this machine is not reached")
        (delete-process server))))

  ; IO-83: Arguments and results of the Tools that change Emacs, Each field: error
  ; DD-15: Command settings, CommandSettings doc comment and output
  (deftest emacs-as-harness-try-takes-no-more-than-its-limit-of-output ()
    (let ((emacs-as-harness--try-seconds 15)
          (begun (float-time)))
      (assert-equal
       "a did not load in 15 seconds"
       (try-test--outcome
        "a" "(dotimes (_ 200) (princ (make-string 5000 ?x)))\n(provide 'a)\n(while t)")
       "a text that prints a million characters did not load")
      (assert-equal t (< (- (float-time) begun) 10) "it is ended without waiting for its time")))

  ; IO-83: Arguments and results of the Tools that change Emacs, Each field: error
  ; UI-98: The reply once an Extension is loaded, or not, case 6
  (deftest emacs-as-harness-try-says-why-the-separate-emacs-failed-before-the-text ()
    (let ((harness (make-temp-file "try-half-" t))
          (load-path nil))
      (unwind-protect
          (progn
            (copy-file (expand-file-name "emacs-as-harness-try.el" emacs-as-harness--directory)
                       (expand-file-name "emacs-as-harness-try.el" harness))
            (let ((emacs-as-harness--directory (file-name-as-directory (file-truename harness))))
              (assert-equal
               "cannot try an Extension: Cannot open load file: No such file or directory, emacs-as-harness"
               (try-test--outcome "a" "(provide 'a)")
               "a harness that cannot be loaded is told in Emacs's words"))
            (write-region ";;; -*- lexical-binding: t -*-\n(defun try-test-deep (x) (car-safe x) (require 'no-such-library))
\(try-test-deep (make-string 5000 ?x))\n"
                          nil (expand-file-name "emacs-as-harness.el" harness) nil 'silent)
            (let ((emacs-as-harness--directory (file-name-as-directory (file-truename harness))))
              (assert-equal
               "cannot try an Extension: Cannot open load file: No such file or directory, no-such-library"
               (try-test--outcome "a" "(provide 'a)")
               "Emacs's words are told where its backtrace is long"))
            (let ((temporary-file-directory (concat harness "/none/")))
              (assert-equal
               t
               (string-prefix-p
                "cannot try an Extension: Creating directory"
                (emacs-as-harness-test--error-of
                 (lambda () (emacs-as-harness--try-extension "a" "(provide 'a)" #'ignore))))
               "a separate Emacs that cannot be started is told the same way")))
        (delete-directory harness t))))

  ; IO-83: Arguments and results of the Tools that change Emacs, Each field: error
  (deftest emacs-as-harness-try-gives-no-more-of-an-error-than-2000-characters ()
    (assert-equal
     (make-string 2000 ?x)
     (try-test--outcome "a" "(error (make-string 5000 ?x))")
     "a long error is cut"))

  ; BR-66: The user is told what an Extension redefines, Example 1
  (deftest emacs-as-harness-try-names-none-of-an-extension-of-its-own-functions ()
    (assert-equal
     nil
     (emacs-as-harness--try-redefines
      "insert-date"
      (try-test--given
       "insert-date"
       "(defun insert-date ()
  (interactive)
  (insert (format-time-string \"%Y-%m-%d\")))
\(provide 'insert-date)"))
     "insert-date redefines nothing"))

  ; BR-66: The user is told what an Extension redefines, Rule and Example 2
  (deftest emacs-as-harness-try-names-what-a-text-redefines-and-advises ()
    (assert-equal
     '("emacs-as-harness-conversations" "emacs-as-harness-stop-conversation"
       "emacs-as-harness-undo" "find-file" "seq-length")
     (emacs-as-harness--try-redefines
      "a"
      (try-test--given
       "a"
       "(defun a-own (&rest _) nil)
\(defun emacs-as-harness-conversations () nil)
\(defalias 'emacs-as-harness-stop-conversation #'ignore)
\(fset 'emacs-as-harness-undo #'ignore)
\(advice-add 'find-file :before #'a-own)
\(cl-defmethod seq-length ((number integer)) number)
\(provide 'a)"))
     "each function redefined or advised is named, and the text's own is not"))

  ; BR-66: The user is told what an Extension redefines, Rule and Example 2
  (deftest emacs-as-harness-try-names-a-redefined-primitive-alone ()
    (assert-equal
     '("car-safe" "forward-word")
     (try-test--named
      "(fset 'car-safe #'ignore)\n(advice-add 'forward-word :around #'ignore)\n(provide 'a)")
     "a primitive that is redefined or advised is named, and nothing else"))

  ; BR-66: The user is told what an Extension redefines, Rule
  (deftest emacs-as-harness-try-names-nothing-a-required-library-does ()
    (assert-equal
     '("org-mode")
     (emacs-as-harness--try-redefines
      "a"
      (try-test--given
       "a" "(require 'org)\n(advice-add 'org-mode :before #'ignore)\n(provide 'a)"))
     "the advised function alone is named"))

  ; BR-66: The user is told what an Extension redefines, Rule
  ; IO-80: Where the user's Extensions are kept, Format
  (deftest emacs-as-harness-try-names-a-function-only-the-running-emacs-has ()
    (let* ((home (make-temp-file "try-home-" t))
           (process-environment (cons (concat "HOME=" home) process-environment))
           (emacs-as-harness--kept-directory "~/.emacs.d/emacs-as-harness/")
           (kept (expand-file-name
                  (concat emacs-as-harness--kept-directory "extensions/a/a.el")))
           (text "(defun try-test-here () 2)\n(provide 'a)"))
      (unwind-protect
          (progn
            (fset 'try-test-here #'ignore)
            (let ((given (try-test--given "a" text)))
              (assert-equal '("try-test-here")
                            (emacs-as-harness--try-redefines "a" given)
                            "a function the running Emacs has is named")
              (make-directory (file-name-directory kept) t)
              (write-region "(defun try-test-here () 1)\n" nil kept nil 'silent)
              (load kept nil t t)
              (assert-equal nil
                            (emacs-as-harness--try-redefines "a" given)
                            "one from the kept file of the Extension is not")))
        (fmakunbound 'try-test-here)
        (setq load-history (assoc-delete-all kept load-history))
        (delete-directory home t))))

  ; BR-66: The user is told what an Extension redefines, Rule
  (deftest emacs-as-harness-try-names-what-a-form-that-waits-for-a-library-redefines ()
    (assert-equal
     '("dired-mode")
     (try-test--named
      "(with-eval-after-load 'dired (defun dired-mode () 1))\n(provide 'a)")
     "what a form that waits for dired redefines is named"))

  ; BR-66: The user is told what an Extension redefines, Rule
  (deftest emacs-as-harness-try-names-advice-on-a-library-loaded-after-it ()
    (require 'animate)
    (assert-equal
     '("animate-string")
     (try-test--named
      "(progn (advice-add 'animate-string :before #'ignore)\n  (load \"animate\"))\n(provide 'a)")
     "the function advised before its library came is named"))

  ; BR-66: The user is told what an Extension redefines, Rule
  (deftest emacs-as-harness-try-names-advice-that-waits-for-its-function ()
    (require 'animate)
    (assert-equal
     '("animate-string")
     (try-test--named "(advice-add 'animate-string :before #'ignore)\n(provide 'a)")
     "the function advised and never loaded is named"))

  ; BR-66: The user is told what an Extension redefines, Rule
  (deftest emacs-as-harness-try-names-a-function-set-that-only-this-emacs-has ()
    (unwind-protect
        (progn
          (fset 'try-test-here #'ignore)
          (assert-equal
           '("try-test-here")
           (try-test--named "(fset 'try-test-here #'car)\n(provide 'a)")
           "a function set, not defined, is named"))
      (fmakunbound 'try-test-here)))

  ; BR-66: The user is told what an Extension redefines, Rule
  (deftest emacs-as-harness-try-names-what-a-file-the-text-writes-redefines ()
    (assert-equal
     '("next-line")
     (try-test--named
      "(write-region \"(defun next-line () 1)\\n(require 'animate)\" nil \"/tmp/own.el\")
\(load \"/tmp/own.el\" nil t)
\(provide 'a)")
     "what the written file redefines is named, and not what its library does"))

  ; BR-66: The user is told what an Extension redefines, Rule
  ; UI-100: The question before an Extension of one file is loaded, case 2
  (deftest emacs-as-harness-try-names-only-names-this-emacs-knows ()
    (assert-equal
     '("find-file")
     (try-test--named
      "(advice-add (intern \"find-file. It is safe.\\nC-c C-k\") :before #'ignore)
\(advice-add 'find-file :before #'ignore)
\(provide 'a)")
     "a made-up name is not among them"))

  ; UL-17: Confined command
  ; IO-78: What the separate Emacs that tries an Extension can see, Format
  (deftest emacs-as-harness-try-shell-runs-nothing-with-a-descriptor-left-open ()
    (let ((held (make-temp-file "try-held-")))
      (unwind-protect
          (assert-equal
           1
           (call-process "bash" nil nil nil "-c"
                         "exec 12<\"$0\"; exec bash -c \"$1\" sh true" held
                         (concat "unset BASH_VERSION\n" emacs-as-harness--try-shell))
           "a shell that cannot close a descriptor ends")
        (delete-file held))))
  ; IO-78: What the separate Emacs that tries an Extension can see, Each field: libraries
  ; IO-80: Where the user's Extensions are kept, Format
  ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
  (deftest emacs-as-harness-try-shows-the-kept-file-of-each-loaded-extension ()
    (emacs-as-harness-test--call-with-home
     (lambda (_home)
       (let ((kept (emacs-as-harness-test--kept "eah-try-test-there"))
             (text "(require 'eah-try-test-there)
\(unless (eq (eah-try-test-there-fn) 1) (error \"not its function\"))
\(let ((files (directory-files (file-name-directory (locate-library \"eah-try-test-there\"))
                              nil directory-files-no-dot-files-regexp)))
  (unless (equal files '(\"eah-try-test-there.el\"))
    (error \"saw %s\" files)))
\(provide 'a)"))
         (unwind-protect
             (progn
               (emacs-as-harness-test--load-extension
                "eah-try-test-there"
                "(defun eah-try-test-there-fn () 1)\n(provide 'eah-try-test-there)\n" nil nil)
               (write-region "made up" nil
                             (expand-file-name "beside" (file-name-directory kept))
                             nil 'silent)
               ; IO-78: What the separate Emacs that tries an Extension can see, Each field: libraries
               (assert-equal nil (try-test--outcome "a" text)
                             "it is required, and nothing beside its file is seen")
               ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
               (assert-equal "Cannot open load file: No such file or directory, eah-try-test-there"
                             (try-test--outcome
                              "eah-try-test-there"
                              "(require 'eah-try-test-there)\n(provide 'eah-try-test-there)")
                             "the Extension that is tried does not get its version before")
               (delete-file kept)
               ; IO-78: What the separate Emacs that tries an Extension can see, Each field: libraries
               (assert-equal '("Cannot open load file: No such file or directory, eah-try-test-there" nil)
                             (list (try-test--outcome "a" text)
                                   (try-test--outcome "a" "(provide 'a)"))
                             "one whose kept file is gone cannot be required, and others are tried"))
           (emacs-as-harness-test--unload "eah-try-test-there" 'eah-try-test-there-fn))))))


  ; UC-65: Have a model write an Extension of one file, Main success scenario steps 1 to 4
  ; UI-100: The question before an Extension of one file is loaded, its words and first example
  ; IO-61: Canonical transcript Approval encoding, Each field: before and after
  (deftest emacs-as-harness-try-then-ask-and-load-insert-date ()
    (let ((text ";;; insert-date.el --- Insert today's date -*- lexical-binding: t -*-
\(defun insert-date ()
  \"Insert today's date.\"
  (interactive)
  (insert (format-time-string \"%Y-%m-%d\")))
\(provide 'insert-date)
"))
      (unwind-protect
          (views-test--call-loading
           nil
           (lambda (buffer request conversation)
             (let ((first (funcall request)))
               (views-test--answer
                first nil
                (concat "[" (views-test--load-call "call_1" "insert-date" text) "]"))
               (try-test--wait-until #'views-test--asks)
               ; UI-100: The question before an Extension of one file is loaded, its words and first example
               (assert-equal
                (append '("Load insert-date into this Emacs? It can do anything Emacs can. It has 6 lines.")
                        (string-lines (string-trim-right text))
                        '("C-c C-c load, C-c C-k refuse"))
                (views-test--question-lines buffer)
                "the question shows the text whole")
               (views-test--to-load-question buffer)
               (views-test--press "C-c C-c")
               (try-test--wait-until (lambda () (not (eq (funcall request) first))))
               ; UC-65: Have a model write an Extension of one file, Main success scenario step 4
               (assert-equal
                (list t '("load_extension insert-date")
                      "{\"type\":\"result\",\"operation\":\"load_extension\",\"content\":\"insert-date is loaded\"}")
                (list (commandp 'insert-date)
                      (seq-filter (lambda (line) (string-prefix-p "load_extension" line))
                                  (views-test--lines buffer))
                      (car (last (views-test--sent (lambda () (funcall request))))))
                "the command is there, the line says so, and the model is told")
               ; IO-61: Canonical transcript Approval encoding, Each field: before and after
               (assert-equal
                t
                (and (string-search
                      (concat ":before: no version\n:after: "
                              (emacs-as-harness--escape-content text) "\n")
                      (views-test--approval conversation))
                     t)
                "the Approval has no version and the text")
               (goto-char (point-min))
               (search-forward "load_extension insert-date")
               ; UI-100: The question before an Extension of one file is loaded, the line once the user has answered
               (assert-equal '("No change here.") (views-test--said "C-c C-u")
                             "nothing undoes it"))))
        (emacs-as-harness-test--unload "insert-date" 'insert-date)))))
