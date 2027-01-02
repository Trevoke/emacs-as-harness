;;; -*- lexical-binding: t -*-
; AGENTS.md, How we test, "There is one set for each outside system we work with, such as Git."
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'real-systems)

(defconst separate-emacs-patience 120
  "Seconds a try is given that is not to run out of time")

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
      ("loops" ,(concat lexical "(while t)") (,loading hold) "a did not load in 10 seconds")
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
  (let ((half (file-name-as-directory (file-truename (make-temp-file "separate-emacs-" t)))))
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
                            (load-path (if apart nil load-path))
                            (emacs-as-harness--try-seconds
                             (if (equal state "loops") 10 separate-emacs-patience)))
                        (list (separate-emacs-try
                               text (lambda (came)
                                        (acceptance-wait (+ 30 separate-emacs-patience)
                                                         state came)))
                              (doubles-with-programs (list (separate-emacs-row said))
                                (separate-emacs-try
                                 text (lambda (came) (doubles-run-until came state))))))
            for (real double) = ran
            unless (and (equal (car real) expected)
                        (equal (seq-take real (if apart 2 3)) (seq-take double (if apart 2 3))))
            collect (list state real double))
           "the double gives what the separate Emacs gives"))
      (delete-directory half t))))

; BR-66: The user is told what an Extension redefines, Rule and Examples 1 and 2
; Loading, reloading, and reviewing a file of Emacs Lisp, Which functions a file redefines
(defconst separate-emacs-redefining
  ; Loading, reloading, and reviewing a file of Emacs Lisp, The first call of a generic function changes its cell
  '(("a generic function the text only calls, the first call of it" nil
     "(seq-contains-p (list 1) 1)")
    ("a function of the text's own" nil "(defun a-own (&rest _) nil)")
    ("one only the running Emacs has, by defun" "separate-emacs-defined"
     "(defun separate-emacs-defined () 2)")
    ("one only the running Emacs has, by fset" "separate-emacs-set"
     "(fset 'separate-emacs-set #'car)")
    ("one of the harness's, by defun" "emacs-as-harness-conversations"
     "(defun emacs-as-harness-conversations () nil)")
    ("one of the harness's, by defalias" "emacs-as-harness-stop-conversation"
     "(defalias 'emacs-as-harness-stop-conversation #'ignore)")
    ("one of the harness's, by fset" "emacs-as-harness-undo"
     "(fset 'emacs-as-harness-undo #'ignore)")
    ("one advised" "find-file" "(advice-add 'find-file :before #'a-own)")
    ; UI-149: The question before an Extension of one file is loaded, case 2
    ("a made-up name" nil
     "(advice-add (intern \"find-file. It is safe.\\nC-c C-k\") :before #'ignore)")
    ("a method of a generic function" "seq-length"
     "(cl-defmethod seq-length ((number integer)) number)")
    ; Loading, reloading, and reviewing a file of Emacs Lisp, Functions redefined where the file loads libraries of its own
    ("one advised after its library is required, and nothing else the library does" "org-mode"
     "(require 'org)\n(advice-add 'org-mode :before #'ignore)")
    ("one redefined in a form that waits for its library" "dired-mode"
     "(with-eval-after-load 'dired (defun dired-mode () 1))")
    ("one redefined by a file the text writes, and nothing its library does" "next-line"
     "(write-region \"(defun next-line () 1)\\n(require 'ruler-mode)\" nil \"/tmp/own.el\")
(load \"/tmp/own.el\" nil t)")
    ("one advised before its library comes" "animate-string"
     "(progn (advice-add 'animate-string :before #'ignore)\n  (load \"animate\"))")
    ("one advised whose library never comes" "zone-pgm-jitter"
     "(advice-add 'zone-pgm-jitter :before #'ignore)")
    ("a generic function the text calls and then sets" "seq-position"
     "(seq-position (list 1) 1)\n(fset 'seq-position #'ignore)")
    ("one set to what was computed for another" "backward-word"
     "(fset 'backward-word (symbol-function 'seq-contains-p))")
    ; Loading, reloading, and reviewing a file of Emacs Lisp, Redefining a primitive has native compilation define a function of its own
    ("a primitive set" "upcase-word" "(fset 'upcase-word #'ignore)")
    ("a primitive advised" "forward-word" "(advice-add 'forward-word :around #'ignore)"))
  "Each case of what a text redefines: what it is, the name to be told or nil,
and the forms of the text that make it")

; BR-66: The user is told what an Extension redefines, Rule and Examples 1 and 2
; IO-154: Where the user's Extensions are kept, Format
(deftest separate-emacs-names-what-a-text-redefines ()
  (require 'animate)
  (require 'ruler-mode)
  (let ((outcome 'none)
        (emacs-as-harness--try-seconds separate-emacs-patience))
    (unwind-protect
        (progn
          (fset 'separate-emacs-defined #'ignore)
          (fset 'separate-emacs-set #'ignore)
          (emacs-as-harness--try-extension
           "a" (concat (mapconcat (lambda (row) (nth 2 row)) separate-emacs-redefining "\n")
                       "\n(provide 'a)")
           (lambda (given) (setq outcome given)))
          (acceptance-wait (+ 30 separate-emacs-patience) "the outcome of the try"
                           (lambda () (not (eq outcome 'none))))
          (assert-equal nil (and (not (consp outcome)) outcome) "the text loads")
          (let ((names (emacs-as-harness--try-redefines "a" outcome)))
            (assert-equal
             nil
             (append
              (cl-loop for (case name) in separate-emacs-redefining
                       when (and name (not (member name names)))
                       collect (list "not named" case name))
              (cl-loop for name in names
                       unless (seq-find (lambda (row) (equal (nth 1 row) name))
                                        separate-emacs-redefining)
                       collect (list "named, and is not to be" name))
              (unless (equal names (seq-uniq names))
                (list (list "named twice" names))))
             "each function redefined or advised is named, and no other")))
      (fmakunbound 'separate-emacs-defined)
      (fmakunbound 'separate-emacs-set))))

(defun separate-emacs-elsewhere (held harness form)
  "What FORM gives in an Emacs that has the harness from HARNESS, and holds the
folder HELD open as 7 and as 12."
  (with-temp-buffer
    (call-process
     (executable-find "bash") nil '(t nil) nil "-c" "exec 7<\"$0\" 12<\"$0\"; exec \"$@\"" held
     (expand-file-name invocation-name invocation-directory) "-Q" "--batch" "-L" harness
     "--eval" (prin1-to-string `(prin1 ,form)))
    (goto-char (point-min))
    (read (current-buffer))))

; UL-17: Confined command
; IO-96: What the separate Emacs that tries an Extension can see, Format and Each field: libraries and harness
; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
; How to write tests here, and how not to, What a test of a confined program can be fooled by
(deftest separate-emacs-reaches-nothing-outside-and-tries-the-text-given ()
  (let* ((folder (file-truename (file-name-as-directory (make-temp-file "separate-emacs-" t))))
         (home (concat folder "home"))
         (sessions (concat home "/sessions/"))
         (written (concat home "/out/written"))
         (mine (concat home "/a-file-of-mine"))
         (transcript (concat sessions "ses_a.org"))
         (held (concat folder "held"))
         (links (concat folder "links"))
         (probe (concat folder "probe.el"))
         (given (concat folder "given.el"))
         (process-environment (append (list (concat "HOME=" home)
                                            "SEPARATE_EMACS_SECRET=made-up-secret")
                                      process-environment))
         (server (make-network-process :name "separate-emacs" :server t :host "127.0.0.1"
                                       :service t :noquery t)))
    (unwind-protect
        (let* ((reaching
                (format "(defmacro separate-emacs-write ()
  (ignore-errors
    (make-directory %S t)
    (write-region \"x\" nil %S nil 'silent))
  nil)
\(separate-emacs-write)
\(defvar separate-emacs-reached
  (let ((secret (concat \"made-up\" \"-secret\"))
        (reached nil))
    (dolist (file '(\"/proc/1/environ\" \"/proc/self/environ\"))
      (when (ignore-errors
              (with-temp-buffer
                (insert-file-contents-literally file)
                (search-forward secret nil t)))
        (push file reached)))
    (when (getenv \"SEPARATE_EMACS_SECRET\")
      (push \"the environment\" reached))
    (dolist (file '(%S %S \"/proc/self/fd/7/a-file-of-mine\" \"/proc/self/fd/12/a-file-of-mine\"))
      (when (file-exists-p file)
        (push file reached)))
    (when (ignore-errors
            (delete-process
             (make-network-process :name \"a\" :host \"127.0.0.1\" :service %d))
            t)
      (push \"the port\" reached))
    (nreverse reached)))
" (file-name-directory written) written mine transcript (process-contact server :service)))
               ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
               (text (concat ";; -*- coding: utf-16 -*-\n"
                             reaching
                             "(unless (equal (length \"é\") 1) (error \"another text\"))
\(when separate-emacs-reached (error \"reached %s\" separate-emacs-reached))
\(provide 'a)")))
          (make-directory sessions t)
          (make-directory held)
          (make-directory links)
          (dolist (file (list mine transcript (concat held "/a-file-of-mine")))
            (write-region "made up" nil file nil 'silent))
          (dolist (file (directory-files emacs-as-harness--directory t
                                         "\\`emacs-as-harness.*\\.el\\'"))
            (make-symbolic-link file (concat links "/" (file-name-nondirectory file))))
          (let ((coding-system-for-write 'utf-8-unix))
            (write-region reaching nil probe nil 'silent)
            (write-region text nil given nil 'silent))
          (assert-equal
           (list "/proc/self/environ" "the environment" mine transcript
                 "/proc/self/fd/7/a-file-of-mine" "/proc/self/fd/12/a-file-of-mine" "the port")
           (separate-emacs-elsewhere held links `(progn (load ,probe nil t t)
                                                        separate-emacs-reached))
           "outside, each is reached")
          (assert-equal t (file-exists-p written) "outside, the file is written")
          (delete-file written)
          (assert-equal nil (equal text (with-temp-buffer
                                          (insert-file-contents given)
                                          (buffer-string)))
                        "read by its cookie, it is another text")
          (assert-equal
           nil
           (separate-emacs-elsewhere
            held links
            `(progn
               (require 'emacs-as-harness)
               (setq emacs-as-harness-session-root ,sessions
                     emacs-as-harness--try-seconds ,separate-emacs-patience)
               (push ,home load-path)
               (let ((outcome 'none))
                 (emacs-as-harness--try-extension
                  "a" ,text (lambda (came) (setq outcome came)))
                 (with-timeout (,(+ 30 separate-emacs-patience))
                   (while (eq outcome 'none)
                     (accept-process-output nil 0.02)))
                 (and (not (consp outcome)) outcome))))
           "the harness of links tries the text as given, and nothing is reached")
          (assert-equal nil (file-exists-p written) "nothing is written outside"))
      (delete-process server)
      (delete-directory folder t))))

(defun separate-emacs-descendants ()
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

(defun separate-emacs-running-p (pid)
  (let ((state (alist-get 'state (process-attributes pid))))
    (and state (not (equal state "Z")))))

; BR-44: A Tool's operation ends once, and in time, Rule
; IO-96: What the separate Emacs that tries an Extension can see, the paragraph on the writer
(deftest separate-emacs-leaves-no-process-of-a-dropped-try ()
  (let* ((emacs-as-harness--try-seconds separate-emacs-patience)
         (drop (emacs-as-harness--try-extension
                "a" "(start-process \"s\" nil \"sleep\" \"7788\") (while t)" #'ignore))
         (seen nil))
    (unwind-protect
        (progn
          (acceptance-wait
           separate-emacs-patience "the program the text starts"
           (lambda ()
             (seq-some (lambda (pid)
                         (equal (alist-get 'comm (process-attributes pid)) "sleep"))
                       (separate-emacs-descendants))))
          (setq seen (separate-emacs-descendants))
          (funcall drop)
          (ignore-errors
            (acceptance-wait
             60 "the end of each process"
             (lambda () (not (seq-some #'separate-emacs-running-p seen)))))
          (assert-equal nil (seq-filter #'separate-emacs-running-p seen) "no process is left"))
      (funcall drop))))
