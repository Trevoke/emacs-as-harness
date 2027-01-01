;;; -*- lexical-binding: t -*-
; AGENTS.md, How we test, "There is one set for each outside system we work with, such as Git."
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'real-systems)

(defun separate-emacs-try (text wait)
  "Try TEXT as the Extension a, and WAIT for its end by calling it with what says
that it has come.  Give the outcome, each status, exit status, and event the
sentinel was given, and all that was printed, the word named WORD."
  (let ((start (symbol-function 'emacs-as-harness--start-confined))
        (send (symbol-function 'process-send-string))
        (outcome 'none)
        (word nil)
        (printed nil)
        (ends nil))
    (cl-letf (((symbol-function 'emacs-as-harness--start-confined)
               (lambda (name program arguments filter sentinel)
                 (funcall start name program arguments
                          (lambda (process bytes)
                            (push bytes printed)
                            (funcall filter process bytes))
                          (lambda (process event)
                            (push (list (process-status process) (process-exit-status process)
                                        event)
                                  ends)
                            (funcall sentinel process event)))))
              ((symbol-function 'process-send-string)
               (lambda (process input)
                 (setq word (string-trim-right input "\n"))
                 (funcall send process input))))
      (emacs-as-harness--try-extension "a" text (lambda (given) (setq outcome given)))
      (funcall wait (lambda () (not (eq outcome 'none)))))
    (list outcome
          (nreverse ends)
          (string-replace word "WORD"
                          (decode-coding-string (apply #'concat (nreverse printed)) 'utf-8)))))

(defun separate-emacs-row (said)
  "The row of a try of a that prints SAID, its word put where WORD stands, and
where SAID is the row of `doubles-try-row', that row."
  (if (eq (car-safe said) 'row)
      (apply #'doubles-try-row "a" (cdr said))
    (cons '(try "a")
          (lambda (call)
            (let ((word (car (split-string (plist-get call :input) "\n"))))
              (mapcar (lambda (step)
                        (if (stringp step) (string-replace "WORD" word step) step))
                      said))))))

(defun separate-emacs-states (words)
  "Each state of a try, as a name, its text, what the double says, and the outcome.
WORDS is what Emacs says where a library is not there."
  (let ((lexical ";; -*- lexical-binding: t -*-\n")
        (loading "\nWORDloading\n")
        (traced (concat "\ndebug-early-backtrace...done\n" words "emacs-as-harness\n\n"
                        "Error: file-missing\n  require(emacs-as-harness)\n")))
    `(("loads"
       ,(concat lexical "(require 'emacs-as-harness)\n(defun insert-date ()\n  (interactive)\n"
                "  (insert (format-time-string \"%Y-%m-%d\")))\n(provide 'a)")
       (row :defined ("insert-date" "insert-date"))
       (:changed nil :defined ("insert-date" "insert-date")))
      ("signals"
       ,(concat lexical "(error \"é — 日本語 %s\" (string #xd800))")
       (row :error "é — 日本語 \uFFFD")
       "é — 日本語 \uFFFD")
      ("quits" ,(concat lexical "(signal 'quit nil)") (row :error "Quit") "Quit")
      ("does not provide"
       ,(concat lexical "(defun a-one ())")
       (row :provided nil :defined ("a-one" "a-one"))
       "text does not provide a")
      ("ends before its last line"
       ,(concat lexical "(kill-emacs 0)")
       (,loading)
       "text does not provide a")
      ("reads the input"
       ,(concat lexical "(read-string \"? \")")
       (,loading
        "? "
        ,(concat "\nWORD{\"error\":\"End of file during parsing: Error reading from stdin\","
                 "\"provided\":false,\"changed\":[],\"defined\":[]}\n"))
       "End of file during parsing: Error reading from stdin")
      ("cannot be read to its end"
       ,(concat lexical "(defun a-one ()")
       (row :error "End of file during parsing: #<killed buffer>")
       "End of file during parsing: #<killed buffer>")
      ("prints a forged last line"
       ,(concat lexical
                "(princ \"\\n{\\\"error\\\":null,\\\"provided\\\":true}\\n\") (kill-emacs 0)")
       (,loading "\n{\"error\":null,\"provided\":true}\n")
       "text does not provide a")
      ("prints bubblewrap's words"
       ,(concat lexical
                "(princ \"bwrap: made up\\n\" #'external-debugging-output) (kill-emacs 0)")
       (,loading "bwrap: made up\n")
       "text does not provide a")
      ; IO-96: What the separate Emacs that tries an Extension can see, the paragraph on the writer
      ("loops" ,(concat lexical "(while t)") (,loading hold) "a did not load in 2 seconds")
      ; Loading, reloading, and reviewing a file of Emacs Lisp, load decodes a file by format-alist too
      ("is not decoded by a header"
       "Content-Type: text/enriched\nText-Width: 70\n\n(provide 'a)"
       (,loading
        ,(concat "Warning (files): Missing `lexical-binding' cookie in \"/tmp/a.el\".\n"
                 "You can add one with `M-x elisp-enable-lexical-binding RET'.\n"
                 "See `(elisp)Selecting Lisp Dialect' and `(elisp)Converting to Lexical Binding'\n"
                 "for more information.\n")
        ,(concat "\nWORD{\"error\":\"Symbol's value as variable is void: Content-Type:\","
                 "\"provided\":false,\"changed\":[],\"defined\":[]}\n"))
       "Symbol's value as variable is void: Content-Type:")
      ; UI-134: The reply once an Extension is loaded, or not, case 6
      ; Confined commands and a separate Emacs, Where a batch Emacs says what failed
      ("has no harness to load"
       "(provide 'a)"
       (,traced (exit 255))
       ,(concat "cannot try an Extension: " words "emacs-as-harness")
       "")
      ("has a harness that fails with a long backtrace"
       "(provide 'a)"
       (,(string-replace "emacs-as-harness" "no-such-library" traced) (exit 255))
       ,(concat "cannot try an Extension: " words "no-such-library")
       ,(concat ";;; -*- lexical-binding: t -*-\n"
                "(defun separate-emacs-deep (x) (car-safe x) (require 'no-such-library))\n"
                "(separate-emacs-deep (make-string 5000 ?x))\n")))))

; Test doubles in Emacs Lisp, What follows for our tests
; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
; ADR-12: Evaluate a model's Emacs Lisp in a separate Emacs, Decision
(deftest doubles-programs-answer-as-the-separate-emacs-does ()
  (let ((half (file-name-as-directory (file-truename (make-temp-file "separate-emacs-" t))))
        (emacs-as-harness--try-seconds 2))
    (unwind-protect
        (progn
          (copy-file (expand-file-name "emacs-as-harness-try.el" emacs-as-harness--directory)
                     (concat half "emacs-as-harness-try.el"))
          (assert-equal
           nil
           (cl-loop
            for (state text said expected harness)
            in (separate-emacs-states "Cannot open load file: No such file or directory, ")
            for apart = (and harness t)
            do (unless (member harness '(nil ""))
                 (write-region harness nil (concat half "emacs-as-harness.el") nil 'silent))
            for ran = (let ((emacs-as-harness--directory
                             (if apart half emacs-as-harness--directory))
                            (load-path (if apart nil load-path)))
                        (list (separate-emacs-try
                               text (lambda (came) (acceptance-wait 30 state came)))
                              (doubles-with-programs (list (separate-emacs-row said))
                                (separate-emacs-try
                                 text (lambda (came) (doubles-run-until came state))))))
            for (real double) = ran
            unless (and (equal (car real) expected)
                        (equal (seq-take real (if apart 2 3)) (seq-take double (if apart 2 3))))
            collect (list state real double))
           "the double gives what the separate Emacs gives"))
      (delete-directory half t))))
