;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'test-home)
(require 'doubles)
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


(defun try-test--git-environment (directory)
  "The environment where Git's own settings are those in DIRECTORY alone"
  (append (list (concat "GIT_CONFIG_GLOBAL=" directory "gitconfig") "GIT_CONFIG_NOSYSTEM=1"
                "GIT_AUTHOR_NAME" "GIT_AUTHOR_EMAIL" "GIT_COMMITTER_NAME"
                "GIT_COMMITTER_EMAIL" "EMAIL")
          process-environment))

(defun try-test--name-the-user (directory &optional nameless)
  "Give Git a name for the user in DIRECTORY, or none where NAMELESS.
It also has Git sign every commit with a program that fails, and copy the file
eah-template into every repository it makes."
  (make-directory (concat directory "template") t)
  (write-region "" nil (concat directory "template/eah-template") nil 'silent)
  (write-region (concat "[init]\n defaultBranch = main\n templateDir = " directory "template\n"
                        "[commit]\n gpgsign = true\n[gpg]\n program = false\n"
                        "[user]\n useConfigOnly = true\n"
                        (unless nameless " name = U\n email = u@u.invalid\n"))
                nil (concat directory "gitconfig") nil 'silent))

(defun try-test--project (&rest arguments)
  "What Git says to ARGUMENTS in the Project of the Extensions"
  (apply #'worktree-test--git
         (expand-file-name (concat emacs-as-harness--kept-directory "extensions/"))
         arguments))

(defun try-test--history ()
  "The commits of the Extensions' Project, the first first, each with its files"
  (split-string (try-test--project "log" "--reverse" "--format=%an: %s" "--name-only")
                "\n" t))

(defun try-test--guide ()
  (worktree-test--read (expand-file-name "extensions-guide.md" emacs-as-harness--directory)))

(defun try-test--calls (&rest calls)
  "A Tool call for each of CALLS, a name and its arguments"
  (vconcat
   (mapcar (lambda (call)
             (json-parse-string
              (json-serialize
               `((id . ,(symbol-name (gensym "call_"))) (type . "function")
                 (function (name . ,(car call))
                           (arguments . ,(decode-coding-string (json-serialize (cdr call))
                                                               (quote utf-8))))))))
           calls)))

(defun try-test--version (name number)
  (format ";; -*- lexical-binding: t -*-\n(provide '%s) ; %d\n" name number))

(defvar try-test--sent nil
  "The messages of each request to the stand-in, the last first")

(defun try-test--model (&rest responses)
  "A stand-in for the model provider that gives RESPONSES, each in turn.
A response is what `try-test--calls' gives; where none is left, it answers \"done\"."
  (lambda (messages answer &rest _)
    (push messages try-test--sent)
    (let ((calls (pop responses)))
      (run-at-time 0 nil answer (if calls nil "done") calls))
    #'ignore))

(defun try-test--guide-git (head staged commit unseen &optional unhashed)
  "A stand-in for `emacs-as-harness--run-git', and the calls that write.
HEAD holds in its car the text HEAD has of the guide.  STAGED is the text the
index has of it, where that is not HEAD's.  COMMIT, where given, is what is done
in place of a commit, with the root and HEAD.  UNSEEN is non-nil where Git
commits nothing of the guide and says nothing of it, and UNHASHED where it cannot
say what it would keep of a file.  As Git, it gives another id for a file whose
PATH it is not told."
  (let ((wrote (list nil)))
    (cons
     (lambda (root _environment &rest arguments)
       (let ((file (lambda () (try-test--guide-file
                               (expand-file-name (car (last arguments)) root))))
             (id (lambda (text) (list 0 (concat (sha1 (encode-coding-string text 'utf-8)) "\n") ""))))
         (pcase (car arguments)
           ("rev-parse"
            (if (equal (car (last arguments)) "HEAD:./AGENTS.md")
                (if (car head) (funcall id (car head)) (list 128 "" ""))
              (funcall id "")))
           ("diff" (list (if staged 1 0) "" ""))
           ("cat-file" (list 0 staged ""))
           ("hash-object"
            (cond (unhashed (list 128 "" "fatal: no\n"))
                  ((member "--path=AGENTS.md" arguments) (funcall id (funcall file)))
                  (t (funcall id (concat "as another path: " (funcall file))))))
           ("status" (list 0 (if (or unseen (equal (funcall file) (car head))) "" "M  AGENTS.md\n") ""))
           (_ (setcar wrote (append (car wrote) (list arguments)))
              (cond ((not (equal (car arguments) "commit")) (list 0 "" ""))
                    (commit (funcall commit root head))
                    (t (setcar head (try-test--guide-file (expand-file-name "AGENTS.md" root)))
                       (list 0 "" "")))))))
     wrote)))

(defun try-test--guide-file (file)
  "What is at FILE: its text, or what keeps it from being one"
  (cond ((file-symlink-p file) 'link)
        ((file-directory-p file) 'folder)
        ((not (file-exists-p file)) nil)
        ((not (file-readable-p file)) 'unreadable)
        (t (with-temp-buffer
             (set-buffer-multibyte nil)
             (insert-file-contents-literally file)
             (decode-coding-string (buffer-string) 'utf-8-unix)))))

(defun try-test--guide-put (file what)
  "Make WHAT at FILE, as `try-test--guide-file' gives it"
  (pcase what
    ('nil nil)
    ('folder (make-directory file t))
    (`(link ,text)
     (when text (try-test--guide-put (concat file "-target") text))
     (make-symbolic-link (concat file "-target") file))
    (`(unreadable ,text)
     (try-test--guide-put file text)
     (set-file-modes file 0))
    (_ (let ((coding-system-for-write 'utf-8-unix))
         (write-region what nil file nil 'silent)))))

(cl-defun try-test--guide-case
    (&key guide given brought (head nil with-head) commit staged unseen during under-way
          again before unhashed)
  "Open the Project of the Extensions over GUIDE and GIVEN, the harness bringing
BROUGHT, and once more where AGAIN.  HEAD is what HEAD has of the guide, GIVEN
unless given.  DURING is a command of Git and a text that is saved to the guide
as that command is called, UNDER-WAY what is left unfinished, and BEFORE a
function called with the guide's name first.  Give how it ended, the guide,
`given', and the calls of Git that write."
  (let* ((home (file-name-as-directory (make-temp-file (expand-file-name "~/guide-") t)))
         (emacs-as-harness--kept-directory (concat home "kept/"))
         (emacs-as-harness--directory (concat home "harness/"))
         (root (concat emacs-as-harness--kept-directory "extensions/"))
         (guide-file (concat root "AGENTS.md"))
         (given-file (concat emacs-as-harness--kept-directory "extensions-guide.md"))
         (kept (list (if with-head head (and (stringp given) given))))
         (git (try-test--guide-git kept staged commit unseen unhashed))
         (open (lambda ()
                 (let ((run (car git)))
                   (with-fake emacs-as-harness--call-as-git (lambda (&rest _) under-way)
                     (with-fake emacs-as-harness--run-git
                         (lambda (root environment &rest arguments)
                           (when (equal (car arguments) (car during))
                             (try-test--guide-put guide-file (cadr during)))
                           (apply run root environment arguments))
                       (condition-case nil
                           (if (equal (emacs-as-harness--extensions-project) root) 'root 'other)
                         (quit 'quit)
                         (error 'error)))))))
         (ended nil))
    (unwind-protect
        (progn
          (make-directory root t)
          (make-directory emacs-as-harness--directory t)
          (try-test--guide-put (concat emacs-as-harness--directory "extensions-guide.md") brought)
          (try-test--guide-put guide-file guide)
          (try-test--guide-put given-file given)
          (when before (funcall before guide-file))
          (setq ended (funcall open))
          (when again
            (setq git (try-test--guide-git kept staged nil unseen))
            (funcall open))
          (list ended
                (try-test--guide-file guide-file)
                (try-test--guide-file given-file)
                (cadr git)))
      (when-let* ((buffer (find-buffer-visiting guide-file)))
        (with-current-buffer buffer (set-buffer-modified-p nil))
        (kill-buffer buffer))
      (when (file-exists-p guide-file) (ignore-errors (set-file-modes guide-file #o600)))
      (when (file-exists-p given-file) (ignore-errors (set-file-modes given-file #o600)))
      (delete-directory home t))))

(defconst try-test--guide-commit
  '(("add" "--" "AGENTS.md")
    ("commit" "-q" "--no-gpg-sign" "-m" "guide" "--" "AGENTS.md"))
  "The calls of Git that commit the guide alone")

; IO-154: Where the user's Extensions are kept, Each field: guide and given
; UC-114: Install the harness, Extension 1a
; ADR-10: Let the harness, not a model's command, write to Git, Decision
; BR-17: User source state changes only by a change the user approved, Rule
(deftest emacs-as-harness-try-brings-a-guide-as-given-up-to-date ()
  (let* ((old "the old guide, é\n")
         (new "the new guide, é\n")
         (undone (append try-test--guide-commit '(("reset" "-q" "--" "AGENTS.md"))))
         (fails (lambda (&rest _) (list 128 "" "fatal: no\n")))
         (quits (lambda (&rest _) (signal 'quit nil)))
         (landed (lambda (_root head) (setcar head new) (signal 'quit nil)))
         (cases
          `(("no guide" (:brought ,new) (root ,new ,new nil))
            ("given, the same brought" (:guide ,old :given ,old :brought ,old) (root ,old ,old nil))
            ("given, another brought" (:guide ,old :given ,old :brought ,new)
             (root ,new ,new ,try-test--guide-commit))
            ("the brought text, not committed, given behind" (:guide ,new :given ,old :brought ,new)
             (root ,new ,new ,try-test--guide-commit))
            ("the brought text, committed, given behind"
             (:guide ,new :given ,old :brought ,new :head ,new)
             (root ,new ,new (("add" "--" "AGENTS.md"))))
            ("the brought text, given behind, the commit fails"
             (:guide ,new :given ,old :brought ,new :commit ,fails)
             (root ,new ,old ,undone))
            ("changed by the user" (:guide "mine\n" :given ,old :brought ,new)
             (root "mine\n" ,old nil))
            ("changed in its line ends alone" (:guide "the old guide, é\r\n" :given ,old :brought ,new)
             (root "the old guide, é\r\n" ,old nil))
            ("changed by a mark of its coding alone" (:guide ,(concat "\ufeff" old) :given ,old :brought ,new)
             (root ,(concat "\ufeff" old) ,old nil))
            ("no given, the guide the old text" (:guide ,old :brought ,new) (root ,old nil nil))
            ("no given, the guide the brought text" (:guide ,new :brought ,new) (root ,new nil nil))
            ("Git commits nothing and says nothing" (:guide ,old :given ,old :brought ,new :unseen t)
             (root ,old ,old (("add" "--" "AGENTS.md") ("reset" "-q" "--" "AGENTS.md"))))
            ("the commit fails" (:guide ,old :given ,old :brought ,new :commit ,fails)
             (root ,old ,old ,undone))
            ("C-g ends the commit" (:guide ,old :given ,old :brought ,new :commit ,quits)
             (quit ,old ,old ,undone))
            ("C-g once the commit has landed" (:guide ,old :given ,old :brought ,new :commit ,landed)
             (quit ,new ,old ,undone))
            ("the next time, after a failure" (:guide ,old :given ,old :brought ,new :commit ,fails :again t)
             (root ,new ,new ,try-test--guide-commit))
            ("the next time, after C-g" (:guide ,old :given ,old :brought ,new :commit ,quits :again t)
             (quit ,new ,new ,try-test--guide-commit))
            ("the next time, after a commit that landed"
             (:guide ,old :given ,old :brought ,new :commit ,landed :again t)
             (quit ,new ,new (("add" "--" "AGENTS.md")))))))
    (assert-equal
     nil
     (cl-loop for (case arguments expected) in cases
              for got = (apply #'try-test--guide-case arguments)
              unless (equal expected got) collect (list case got))
     "the guide is replaced only where it is as given, and committed alone")))

; IO-154: Where the user's Extensions are kept, Each field: guide
; BR-17: User source state changes only by a change the user approved, Rule
; BR-73: A Buffer that visits a file the model edits shows the new text, Rule and Example 2
; UC-116: Merge a Worktree's changes into the project, Extensions 3b and 3c
(deftest emacs-as-harness-try-takes-nothing-of-the-user-s-with-the-guide ()
  (let* ((old "the old guide\n")
         (new "the new guide\n")
         (reset '(("reset" "-q" "--" "AGENTS.md")))
         (visited (lambda (guide)
                    (with-current-buffer (find-file-noselect guide)
                      (insert "typed, not saved\n"))))
         (cases
          `(("saved as the index is looked at"
             (:guide ,old :given ,old :brought ,new :during ("diff" "mine\n"))
             (root "mine\n" ,old nil))
            ("saved before the commit"
             (:guide ,old :given ,old :brought ,new :during ("add" "mine\n"))
             (root "mine\n" ,old (("add" "--" "AGENTS.md") . ,reset)))
            ("saved as the commit runs"
             (:guide ,old :given ,old :brought ,new :during ("commit" "mine\n"))
             (root "mine\n" ,old ,(append try-test--guide-commit reset)))
            ("a merge under way" (:guide ,old :given ,old :brought ,new :under-way merge)
             (root ,old ,old nil))
            ("a merge under way, the guide the brought text"
             (:guide ,new :given ,old :brought ,new :under-way merge)
             (root ,new ,old nil))
            ("a Buffer with a change not saved"
             (:guide ,old :given ,old :brought ,new :before ,visited)
             (root ,old ,old nil))
            ("the old text put back as the commit ends"
             (:guide ,old :given ,old :brought ,new
                     :commit ,(lambda (root head)
                                (setcar head new)
                                (write-region old nil (concat root "AGENTS.md") nil 'silent)
                                (list 0 "" "")))
             (root ,old ,old ,(append try-test--guide-commit reset)))
            ("Git can say of neither what it holds"
             (:guide ,old :given ,old :brought ,new :head nil :unhashed t
                     :commit ,(lambda (&rest _) (list 0 "" "")))
             (root ,old ,old ,(append try-test--guide-commit reset)))
            ("another commits the new text, and this commit fails"
             (:guide ,old :given ,old :brought ,new
                     :commit ,(lambda (_root head) (setcar head new) (list 128 "" "fatal: no\n")))
             (root ,new ,old ,(append try-test--guide-commit reset))))))
    (assert-equal
     nil
     (cl-loop for (case arguments expected) in cases
              for got = (apply #'try-test--guide-case arguments)
              unless (equal expected got) collect (list case got))
     "what the user has stays")))

; IO-154: Where the user's Extensions are kept, Each field: guide and given
(deftest emacs-as-harness-try-writes-no-guide-that-is-already-as-brought ()
  (let ((rename (symbol-function 'rename-file))
        (written nil))
    (with-fake rename-file
        (lambda (from to &rest rest)
          (push (file-name-nondirectory to) written)
          (apply rename from to rest))
      (try-test--guide-case :guide "new\n" :given "old\n" :brought "new\n")
      (try-test--guide-case :guide "new\n" :given "old\n" :brought "new\n"
                            :commit (lambda (&rest _) (list 128 "" "fatal: no\n")))
      (try-test--guide-case :guide "new\n" :given "new\n" :brought "new\n"))
    (assert-equal '("extensions-guide.md") written "`given' alone is written, once")))

; ADR-10: Let the harness, not a model's command, write to Git, Decision
; Git snapshots of a working tree, What keeps a call of Git from running a hook or writing what the user has
(deftest emacs-as-harness-try-turns-off-the-hooks-of-a-commit ()
  (assert-equal
   nil
   (seq-remove (lambda (event)
                 (equal "false" (cdr (assoc (format "hook.%s.enabled" event)
                                            emacs-as-harness--git-settings))))
               '("pre-commit" "prepare-commit-msg" "commit-msg" "post-commit"))
   "no hook of a commit runs"))

; IO-154: Where the user's Extensions are kept, Each field: guide and given
; UC-114: Install the harness, Minimal guarantee
; BR-17: User source state changes only by a change the user approved, Rule
(deftest emacs-as-harness-try-leaves-a-guide-it-cannot-tell-is-as-given ()
  (let* ((old "the old guide\n")
         (new "the new guide\n")
         (cases
          `(("the guide a link" (:guide (link ,old) :given ,old :brought ,new) (root link ,old nil))
            ("the guide a link to nothing" (:guide (link nil) :given ,old :brought ,new) (root link ,old nil))
            ("the guide a folder" (:guide folder :given ,old :brought ,new) (root folder ,old nil))
            ("the guide unreadable" (:guide (unreadable ,old) :given ,old :brought ,new)
             (root unreadable ,old nil))
            ("given unreadable" (:guide ,old :given (unreadable ,old) :brought ,new)
             (root ,old unreadable nil))
            ("given a folder" (:guide ,old :given folder :brought ,new) (root ,old folder nil))
            ("the harness's guide unreadable" (:guide ,old :given ,old :brought (unreadable ,new))
             (root ,old ,old nil))
            ("a text of the guide staged" (:guide ,old :given ,old :brought ,new :staged "mine\n")
             (root ,old ,old nil))
            ("the new text staged, as a broken try leaves it" (:guide ,old :given ,old :brought ,new :staged ,new)
             (root ,new ,new ,try-test--guide-commit)))))
    (assert-equal
     nil
     (cl-loop for (case arguments expected) in cases
              for got = (apply #'try-test--guide-case arguments)
              unless (equal expected got) collect (list case got))
     "it is left alone")))

; IO-154: Where the user's Extensions are kept, Each field: guide and given
; BR-17: User source state changes only by a change the user approved, Rule
(deftest emacs-as-harness-try-can-try-the-guide-again-however-a-try-is-broken-off ()
  (let* ((old "the old guide\n")
         (new "the new guide\n")
         (undone (append try-test--guide-commit '(("reset" "-q" "--" "AGENTS.md"))))
         (rename (symbol-function 'rename-file))
         (got nil))
    (dolist (case `(("given fails" "extensions-guide.md" nil file-error)
                    ("C-g before given is written" "extensions-guide.md" nil quit)
                    ("C-g once given is written" "extensions-guide.md" t quit)
                    ("the guide fails" "AGENTS.md" nil file-error)
                    ("C-g once the guide is written" "AGENTS.md" t quit)))
      (pcase-let ((`(,name ,of ,done ,signal) case))
        (let ((times 0))
          (with-fake rename-file
              (lambda (from to &rest rest)
                (if (and (equal (file-name-nondirectory to) of) (= 1 (cl-incf times)))
                    (if done
                        (progn (apply rename from to rest)
                               (setq quit-flag t))
                      (signal signal (list "Renaming" to)))
                  (apply rename from to rest)))
            (push (list name (try-test--guide-case :guide old :given old :brought new)) got)))))
    (assert-equal
     `(("given fails" (root ,new ,old ,undone))
       ("C-g before given is written" (quit ,new ,old ,undone))
       ("C-g once given is written" (quit ,new ,new ,try-test--guide-commit))
       ("the guide fails" (root ,old ,old (("reset" "-q" "--" "AGENTS.md"))))
       ("C-g once the guide is written" (quit ,old ,old (("reset" "-q" "--" "AGENTS.md")))))
     (nreverse got)
     "both are the old text or both the new")
    ; BR-17: User source state changes only by a change the user approved, Rule
    (assert-equal
     (list 'root "written meanwhile\n" old undone)
     (try-test--guide-case
      :guide old :given old :brought new
      :commit (lambda (root _head)
                (write-region "written meanwhile\n" nil (concat root "AGENTS.md") nil 'silent)
                (list 128 "" "fatal: no\n")))
     "what another wrote meanwhile is left")
    ; IO-154: Where the user's Extensions are kept, Each field: given
    (dolist (of '("extensions-guide.md" "AGENTS.md"))
      (let ((times 0))
        (with-fake rename-file
            (lambda (from to &rest rest)
              (if (and (equal (file-name-nondirectory to) of) (= 1 (cl-incf times)))
                  (signal 'file-error (list "Renaming" to))
                (apply rename from to rest)))
          (assert-equal (list 'error new new nil)
                        (try-test--guide-case :brought new :again t)
                        (concat "a first writing that fails is made whole the next time: " of)))))))

(if (not (executable-find "bwrap"))
    (message "Skipped emacs-as-harness-try-test.el: bwrap is not on the PATH")

  ; UC-112: Have a model write an Extension of one file, Main success scenario step 2
  ; ADR-12: Evaluate a model's Emacs Lisp in a separate Emacs, Decision
  (deftest emacs-as-harness-try-loads-elsewhere-and-holds-nobody-up ()
    (doubles-with-programs (list (doubles-try-row "insert-date" :defined '("insert-date")))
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
        (assert-equal '(nil nil) (list (fboundp 'insert-date) (featurep 'insert-date))
                      "nothing of the text is in the running Emacs"))
      ; IO-96: What the separate Emacs that tries an Extension can see, Each field: libraries
      (let* ((apart (file-name-as-directory (make-temp-file "try-apart-" t)))
             (load-path (cons (getenv "HOME") load-path))
             (emacs-as-harness-session-root (concat apart "sessions/"))
             (emacs-as-harness--kept-directory (concat apart "kept/"))
             (auth-sources nil))
        (unwind-protect
            (assert-equal nil (try-test--outcome "insert-date" "(provide 'insert-date)")
                          "the home directory is not shown, though it is on the load-path")
          (delete-directory apart t)))))

  ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
  ; IO-96: What the separate Emacs that tries an Extension can see, the paragraph on the writer
  ; UI-134: The reply once an Extension is loaded, or not, cases 5 and 6
  ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
  (deftest emacs-as-harness-try-gives-the-error-of-a-text-that-does-not-load ()
    (let* ((name "a")
           (prints (lambda (&rest parts)
                     (lambda (call)
                       (let ((word (car (split-string (plist-get call :input) "\n"))))
                         (mapcar (lambda (part) (string-replace "WORD" word part)) parts)))))
           (words "Cannot open load file: No such file or directory, no-such-library")
           (traced "Error: file-missing (\"Cannot open load file\")\n  require(no-such-library)\n")
           ; Confined commands and a separate Emacs, Where a batch Emacs says what failed
           (cases
            `(("loaded" ,(cdr (doubles-try-row name)) (:changed nil :defined nil))
              ("an error beyond ASCII" ,(cdr (doubles-try-row name :error "é — 日本語 \uFFFD"))
               "é — 日本語 \uFFFD")
              ("a long error" ,(cdr (doubles-try-row name :error (make-string 5000 ?x)))
               ,(make-string 2000 ?x))
              ("not provided" ,(cdr (doubles-try-row name :provided nil))
               "text does not provide a")
              ("ended before it said anything" ,(funcall prints "\nWORDloading\n")
               "text does not provide a")
              ("a last line without the word"
               ,(funcall prints "\nWORDloading\n" "\n{\"error\":null,\"provided\":true}\n")
               "text does not provide a")
              ("bubblewrap's words" ("bwrap: Creating new namespace failed\nmore\n" (exit 1))
               "cannot try an Extension: bwrap: Creating new namespace failed")
              ("the same words, printed by the text"
               ,(funcall prints "\nWORDloading\n" "bwrap: made up\n")
               "text does not provide a")
              ("no words" ((exit 1))
               "cannot try an Extension: exited abnormally with code 1")
              ("a short backtrace"
               (,(concat "\ndebug-early-backtrace...done\n" words "\n\n" traced
                         "  normal-top-level()\n")
                (exit 255))
               ,(concat "cannot try an Extension: " words))
              ("a long backtrace"
               (,(concat "\n" traced "  try-test-deep(\"" (make-string 5000 ?x))
                ,(concat "\ndebug-early-backtrace...done\n" words "\n"
                         (make-string 5000 ?x) "\")\n  normal-top-level()\n")
                (exit 255))
               ,(concat "cannot try an Extension: " words)))))
      (assert-equal
       nil
       (cl-loop for (case steps expected) in cases
                for outcome = (doubles-with-programs (list (cons (list 'try name) steps))
                                (try-test--given name "(provide 'a)"))
                unless (equal expected outcome)
                collect (list case outcome))
       "each try gives its outcome")))

  ; UL-17: Confined command
  ; IO-96: What the separate Emacs that tries an Extension can see, Format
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
  ; IO-96: What the separate Emacs that tries an Extension can see, the paragraph on the writer
  ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
  ; DD-24: Command settings, CommandSettings doc comment and output
  (deftest emacs-as-harness-try-ends-in-time-and-leaves-nothing ()
    (let* ((temporary-file-directory
            (file-name-as-directory (make-temp-file "try-tmp-" t)))
           (scratch temporary-file-directory)
           (late "a did not load in 30 seconds")
           (outcome 'none)
           (try (lambda ()
                  (setq outcome 'none)
                  (emacs-as-harness--try-extension
                   "a" "(while t)" (lambda (given) (setq outcome given))))))
      (unwind-protect
          (progn
            (doubles-with-programs '(((try "a") hold))
              (funcall try)
              (doubles-advance 29.9)
              (assert-equal 'none outcome "nothing is given before its time")
              (doubles-advance 0.2)
              (assert-equal late outcome "the error is given on time")
              (funcall (funcall try))
              (doubles-advance 60)
              (assert-equal 'none outcome "a dropped try gives nothing"))
            (doubles-with-programs `(((try "a") ,@(make-list 3 (make-string 40000 ?x)) hold))
              (funcall try)
              (doubles-advance 1)
              (assert-equal late outcome
                            "a text that prints too much is ended without waiting for its time"))
            (assert-equal nil (directory-files scratch nil directory-files-no-dot-files-regexp)
                          "no temporary directory is left")
            (let* ((seen nil)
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
              (setq seen (try-test--descendants))
              (funcall drop)
              (try-test--wait-until
               (lambda () (not (seq-some #'try-test--running-p seen))))
              (assert-equal nil (seq-filter #'try-test--running-p seen) "no process is left")))
        (delete-directory scratch t))))

  ; UL-17: Confined command
  ; IO-96: What the separate Emacs that tries an Extension can see, Format and Each field: libraries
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

  ; IO-96: What the separate Emacs that tries an Extension can see, Each field: libraries and harness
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

  ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
  ; UI-134: The reply once an Extension is loaded, or not, case 6
  (deftest emacs-as-harness-try-says-why-the-separate-emacs-failed-before-the-text ()
    (let* ((folder (file-name-as-directory (make-temp-file "try-none-" t)))
           (temporary-file-directory (concat folder "none/")))
      (unwind-protect
          (doubles-with-programs nil
            (assert-equal
             t
             (string-prefix-p
              "cannot try an Extension: Creating directory"
              (emacs-as-harness-test--error-of
               (lambda () (emacs-as-harness--try-extension "a" "(provide 'a)" #'ignore))))
             "a separate Emacs that cannot be started is told the same way"))
        (delete-directory folder t))))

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

  ; BR-66: The user is told what an Extension redefines, Rule and Example 1
  ; Loading, reloading, and reviewing a file of Emacs Lisp, Which functions a file redefines
  (deftest emacs-as-harness-try-names-no-generic-function-a-text-only-calls ()
    (assert-equal
     nil
     (try-test--named "(seq-contains-p (list 1) 1)\n(provide 'a)")
     "a generic function whose first call is the text's is not named")
    (assert-equal
     '("seq-contains-p")
     (try-test--named
      "(seq-contains-p (list 1) 1)\n(fset 'seq-contains-p #'ignore)\n(provide 'a)")
     "one that the text redefines after it called it is named")
    (assert-equal
     '("forward-word")
     (try-test--named
      "(seq-contains-p (list 1) 1)\n(fset 'forward-word (symbol-function 'seq-contains-p))\n(provide 'a)")
     "one set to what was computed for another is named"))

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
  ; IO-154: Where the user's Extensions are kept, Format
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
  ; UI-149: The question before an Extension of one file is loaded, case 2
  (deftest emacs-as-harness-try-names-only-names-this-emacs-knows ()
    (assert-equal
     '("find-file")
     (try-test--named
      "(advice-add (intern \"find-file. It is safe.\\nC-c C-k\") :before #'ignore)
\(advice-add 'find-file :before #'ignore)
\(provide 'a)")
     "a made-up name is not among them"))

  ; UL-17: Confined command
  ; IO-96: What the separate Emacs that tries an Extension can see, Format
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
  ; IO-96: What the separate Emacs that tries an Extension can see, Each field: libraries
  ; IO-154: Where the user's Extensions are kept, Format
  ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
  (deftest emacs-as-harness-try-shows-the-kept-file-of-each-loaded-extension ()
    (emacs-as-harness-test--call-with-home
     (lambda (_home)
       (let ((kept (emacs-as-harness-test--kept "eah-try-test-there"))
             (text ";; -*- lexical-binding: t -*-\n(require 'eah-try-test-there)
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
                ";; -*- lexical-binding: t -*-\n(defun eah-try-test-there-fn () 1)\n(provide 'eah-try-test-there)\n" nil nil)
               (write-region "made up" nil
                             (expand-file-name "beside" (file-name-directory kept))
                             nil 'silent)
               ; IO-96: What the separate Emacs that tries an Extension can see, Each field: libraries
               (assert-equal nil (try-test--outcome "a" text)
                             "it is required, and nothing beside its file is seen")
               ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
               (assert-equal "Cannot open load file: No such file or directory, eah-try-test-there"
                             (try-test--outcome
                              "eah-try-test-there"
                              ";; -*- lexical-binding: t -*-\n(require 'eah-try-test-there)\n(provide 'eah-try-test-there)")
                             "the Extension that is tried does not get its version before")
               (delete-file kept)
               ; IO-96: What the separate Emacs that tries an Extension can see, Each field: libraries
               (assert-equal '("Cannot open load file: No such file or directory, eah-try-test-there" nil)
                             (list (try-test--outcome "a" text)
                                   (try-test--outcome "a" ";; -*- lexical-binding: t -*-\n(provide 'a)"))
                             "one whose kept file is gone cannot be required, and others are tried"))
           (emacs-as-harness-test--unload "eah-try-test-there" 'eah-try-test-there-fn))))))


  ; UC-112: Have a model write an Extension of one file, Main success scenario steps 1 to 4
  ; UI-149: The question before an Extension of one file is loaded, its words and first example
  ; IO-141: Canonical transcript Approval encoding, Each field: before and after
  (deftest emacs-as-harness-try-then-ask-and-load-insert-date ()
    (doubles-with-programs (list (doubles-try-row "insert-date" :defined '("insert-date")))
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
                 ; UI-149: The question before an Extension of one file is loaded, its words and first example
                 (assert-equal
                  (append '("Load insert-date into this Emacs?"
                            "It can do anything Emacs can. It has 6 lines.")
                          (string-lines (string-trim-right text))
                          '("C-c C-c go to the question, C-c C-k refuse"))
                  (views-test--question-lines buffer)
                  "the question shows the text whole")
                 (views-test--to-load-question buffer)
                 (views-test--press "C-c C-c")
                 (try-test--wait-until (lambda () (not (eq (funcall request) first))))
                 ; UC-112: Have a model write an Extension of one file, Main success scenario step 4
                 (assert-equal
                  (list t '("load_extension insert-date")
                        "{\"type\":\"result\",\"operation\":\"load_extension\",\"content\":\"insert-date is loaded\"}")
                  (list (commandp 'insert-date)
                        (seq-filter (lambda (line) (string-prefix-p "load_extension" line))
                                    (views-test--lines buffer))
                        (car (last (views-test--sent (lambda () (funcall request))))))
                  "the command is there, the line says so, and the model is told")
                 ; IO-141: Canonical transcript Approval encoding, Each field: before and after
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
                 ; UI-149: The question before an Extension of one file is loaded, the line once the user has answered
                 (assert-equal '("No change here.") (views-test--said "C-c C-u")
                               "nothing undoes it"))))
          (emacs-as-harness-test--unload "insert-date" 'insert-date)))))
  ; IO-154: Where the user's Extensions are kept, Format, Each field: guide, and the paragraph on the writer
  ; UC-89: Have a model build an Extension, Main success scenario step 4
  (deftest emacs-as-harness-try-makes-a-project-and-commits-what-is-loaded ()
    (let* ((approved (try-test--version "eah-a" 2))
           (file "eah-a/eah-a.el")
           (made '("U: extensions" "AGENTS.md"))
           (committed (list "U: eah-a" file)))
      (pcase-dolist
          (`(,case ,before ,history ,status ,guide)
           (list
            (list "nothing" #'ignore (append made committed) "" nil)
            (list "an Extension kept without a repository"
                  (lambda () (emacs-as-harness-test--keep "eah-a" (try-test--version "eah-a" 1)))
                  (append made (list file) committed) "" nil)
            (list "a guide the user changed"
                  (lambda () (worktree-test--write
                              (expand-file-name emacs-as-harness--kept-directory)
                              "extensions/AGENTS.md" "mine\n"))
                  (append made committed) "" "mine\n")
            (list "the directory above is a repository"
                  (lambda ()
                    (make-directory (expand-file-name "~/.emacs.d") t)
                    (let ((above (expand-file-name "~/.emacs.d/")))
                      (worktree-test--git above "init" "-q")
                      (worktree-test--commit above "init.el" "")))
                  (append made committed) "" nil)
            (list "another file staged"
                  (lambda ()
                    (emacs-as-harness--extensions-project)
                    (emacs-as-harness-test--keep "eah-b" "staged\n")
                    (try-test--project "add" "eah-b/eah-b.el"))
                  (append made committed) "A  eah-b/eah-b.el\n" nil)
            (list "the kept file changed by hand"
                  (lambda ()
                    (emacs-as-harness-test--keep "eah-a" (try-test--version "eah-a" 0))
                    (emacs-as-harness--extensions-project)
                    (worktree-test--write
                     (expand-file-name emacs-as-harness--kept-directory) "extensions/eah-a/eah-a.el"
                     (try-test--version "eah-a" 1)))
                  (append made (list file) committed committed) "" nil)))
        (emacs-as-harness-test--call-with-home
         (lambda (home)
           (let ((process-environment (try-test--git-environment home))
                 (emacs-as-harness--line-run t))
             (try-test--name-the-user home)
             (unwind-protect
                 (progn
                   (funcall before)
                   ; IO-154: Where the user's Extensions are kept, the paragraph on the writer
                   (assert-equal
                    (list '(("eah-a is loaded.") (result "eah-a is loaded") nil) history status
                          (or guide (try-test--guide)))
                    (list (emacs-as-harness-test--load-extension "eah-a" approved nil nil)
                          (try-test--history)
                          (try-test--project "status" "--porcelain")
                          (worktree-test--read
                           (expand-file-name
                            (concat emacs-as-harness--kept-directory "extensions/AGENTS.md"))))
                    case)
                   ; IO-154: Where the user's Extensions are kept, the paragraph on the writer
                   (assert-equal nil (file-exists-p
                                      (expand-file-name
                                       (concat emacs-as-harness--kept-directory
                                               "extensions/.git/eah-template")))
                                 (format "nothing of the user's templates is in it: %s" case))
                   (when (equal case "the kept file changed by hand")
                     ; IO-154: Where the user's Extensions are kept, the paragraph on the writer
                     (assert-equal (try-test--version "eah-a" 1)
                                   (try-test--project "show" (concat "HEAD~1:" file))
                                   "the user's version is a commit before the approved one")))
               (emacs-as-harness-test--unload "eah-a")))))))
    (emacs-as-harness-test--call-with-home
     (lambda (home)
       (let ((process-environment (try-test--git-environment home))
             (emacs-as-harness--line-run t))
         (try-test--name-the-user home t)
         (unwind-protect
             (progn
               ; IO-154: Where the user's Extensions are kept, the paragraph on the writer
               ; UI-134: The reply once an Extension is loaded, or not, case 17
               ; UC-89: Have a model build an Extension, Extension 4c
               (assert-equal
                '((("eah-a is loaded.\nIts file could not be committed: fatal: no email was given and auto-detection is disabled.")
                   (result "eah-a is loaded") nil)
                  ("eah-a") "")
                (list (emacs-as-harness-test--load-extension
                       "eah-a" (try-test--version "eah-a" 1) nil nil)
                      (cadr (emacs-as-harness--read-extensions))
                      (try-test--project "rev-list" "--all"))
                "without a name in Git it is loaded and listed, and nothing is committed")
               (try-test--name-the-user home)
               (emacs-as-harness-test--load-extension
                "eah-a" (try-test--version "eah-a" 2) nil nil)
               (assert-equal '("U: extensions" "AGENTS.md" "eah-a/eah-a.el"
                               "U: eah-a" "eah-a/eah-a.el")
                             (try-test--history)
                             "the next one is committed once there is a name"))
           (emacs-as-harness-test--unload "eah-a"))))))

  ; UI-134: The reply once an Extension is loaded, or not, cases 17 and 18
  ; UC-89: Have a model build an Extension, Extension 4c
  ; BR-17: User source state changes only by a change the user approved, Rule and Example 3
  ; IO-154: Where the user's Extensions are kept, the paragraph on the writer
  (deftest emacs-as-harness-try-commits-nothing-while-a-merge-is-not-finished ()
    (emacs-as-harness-test--call-with-home
     (lambda (home)
       (let* ((process-environment (try-test--git-environment home))
              (emacs-as-harness--line-run t)
              (file "eah-a/eah-a.el")
              (commit (lambda (number)
                        (worktree-test--write
                         (expand-file-name emacs-as-harness--kept-directory)
                         (concat "extensions/" file) (try-test--version "eah-a" number))
                        (try-test--project "commit" "-q" "-a" "-m" "c")))
              (load (lambda (number)
                      (emacs-as-harness-test--load-extension
                       "eah-a" (try-test--version "eah-a" number) nil nil)))
              (plain '(("eah-a is loaded. Some of the version before may last until Emacs is started again.")
                       (result "eah-a is loaded") nil)))
         (try-test--name-the-user home)
         (unwind-protect
             (progn
               (funcall load 1)
               ; UI-134: The reply once an Extension is loaded, or not, its words
               (assert-equal plain (funcall load 1)
                             "where there is nothing to commit, that is no failure")
               (try-test--project "checkout" "-q" "-b" "side")
               (funcall commit 2)
               (try-test--project "checkout" "-q" "main")
               (funcall commit 3)
               (let ((default-directory
                      (expand-file-name
                       (concat emacs-as-harness--kept-directory "extensions/"))))
                 (call-process "git" nil nil nil "-c" "user.name=t" "-c" "user.email=t@t.invalid"
                               "-c" "commit.gpgsign=false" "merge" "side"))
               ; BR-17: User source state changes only by a change the user approved, Example 3
               (worktree-test--write
                (expand-file-name emacs-as-harness--kept-directory)
                (concat "extensions/" file) (try-test--version "eah-a" 1))
               (let ((stages (try-test--project "ls-files" "-u")))
                 ; UI-134: The reply once an Extension is loaded, or not, cases 17 and 18
                 (assert-equal
                  (list 3 '(("eah-a is loaded. Some of the version before may last until Emacs is started again.\nIts file could not be committed: finish or abort the merge in the Project of your Extensions first.")
                            (result "eah-a is loaded") nil))
                  (list (length (split-string stages "\n" t)) (funcall load 4))
                  "it is loaded, and the reply says to finish the merge")
                 ; BR-17: User source state changes only by a change the user approved, Rule
                 (assert-equal stages (try-test--project "ls-files" "-u")
                               "the merge's stages are all there")))
           (emacs-as-harness-test--unload "eah-a"))))))

  ; IO-154: Where the user's Extensions are kept, the paragraph on the writer
  (deftest emacs-as-harness-try-keeps-every-version-of-an-extension-in-git ()
    (emacs-as-harness-test--call-with-home
     (lambda (home)
       (let ((process-environment (try-test--git-environment home)))
         (try-test--name-the-user home)
         (unwind-protect
             (progn
               (dolist (number '(1 2))
                 (emacs-as-harness-test--load-extension
                  "eah-a" (try-test--version "eah-a" number) nil nil))
               ; IO-154: Where the user's Extensions are kept, the paragraph on the writer
               (assert-equal
                (list (try-test--version "eah-a" 1) (try-test--version "eah-a" 2))
                (list (try-test--project "show" "HEAD~1:eah-a/eah-a.el")
                      (try-test--project "show" "HEAD:eah-a/eah-a.el"))
                "both can be had"))
           (emacs-as-harness-test--unload "eah-a"))))))

  ; UC-89: Have a model build an Extension, Main success scenario steps 1 to 4
  ; UI-128: The command that has an Extension built
  ; IO-108: Arguments and results of the Tools that change Emacs, Each field: text
  ; IO-154: Where the user's Extensions are kept, Each field: guide
  (deftest emacs-as-harness-try-has-an-extension-built-in-a-worktree ()
    (doubles-with-programs (list (doubles-try-row "eah-longer"))
      (let ((text ";;; -*- lexical-binding: t -*-\n(defun eah-longer () 1)\n(provide 'eah-longer)\n")
            (tests "(require 'eah-longer)\n(ert-deftest eah-longer () (should (eq 1 (eah-longer))))\n"))
        (review-test--call
         (lambda (directory _)
           (let ((process-environment (try-test--git-environment directory))
                 (emacs-as-harness--kept-directory "~/.emacs.d/emacs-as-harness/")
                 (emacs-as-harness--line-run t)
                 (try-test--sent nil)
                 (asked nil))
             (unwind-protect
                 (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Make eah-longer"))
                           ((symbol-function 'emacs-as-harness--ask-provider)
                            (lambda () (setq asked t) nil))
                           ((symbol-function 'emacs-as-harness--raw-api-request)
                            (try-test--model
                             (try-test--calls
                              `("write_file" (target . "eah-longer/eah-longer.el") (text . ,text))
                              `("write_file" (target . "eah-longer/eah-longer-tests.el")
                                (text . ,tests))
                              '("load_extension" (name . "eah-longer"))))))
                   (with-temp-buffer
                     (setq default-directory directory)
                     (try-test--name-the-user directory t)
                     (let ((emacs-as-harness--kept-directory "~/nameless/"))
                       ; UI-128: The command that has an Extension built
                       ; UI-104: The reply where a Worktree cannot be made, its words
                       (assert-equal
                        '("Cannot make a Worktree: fatal: no email was given and auto-detection is disabled."
                          nil)
                        (list (emacs-as-harness-test--error-of
                               (lambda ()
                                 (call-interactively 'emacs-as-harness-build-extension)))
                              emacs-as-harness--conversations)
                        "without a name in Git it starts nothing, and says why"))
                     (try-test--name-the-user directory)
                     (let ((current-prefix-arg '(4)))
                       (call-interactively 'emacs-as-harness-build-extension))
                     ; UI-128: The command that has an Extension built, "the prefix argument included"
                     (assert-equal '(t nil) (list asked emacs-as-harness--conversations)
                                   "with the prefix argument it asks for the provider")
                     (delete-directory (expand-file-name "~/.emacs.d") t)
                     (let* ((root (expand-file-name
                                   (concat emacs-as-harness--kept-directory "extensions/")))
                            (id (call-interactively 'emacs-as-harness-build-extension)))
                       (worktree-test--wait
                        (lambda () (plist-get (emacs-as-harness-conversation id) :asks)))
                       ; IO-154: Where the user's Extensions are kept, Each field: guide
                       (assert-equal (try-test--guide)
                                     (alist-get 'content (car (car (last try-test--sent))))
                                     "the model has the guide")
                       (emacs-as-harness-answer-change
                        id (plist-get (emacs-as-harness-conversation id) :asks) t)
                       (worktree-test--wait (lambda () (eq 'waiting (worktree-test--status id))))
                       (review-test--review id)
                       ; UC-89: Have a model build an Extension, Main success scenario step 4
                       (assert-equal
                        (list t '("Merged into main.") tests text "")
                        (list (fboundp 'eah-longer)
                              (review-test--press-merge id)
                              (worktree-test--read (concat root "eah-longer/eah-longer-tests.el"))
                              (worktree-test--read (concat root "eah-longer/eah-longer.el"))
                              (worktree-test--git root "status" "--porcelain"))
                        "it is loaded, the merge goes through with the tests, and nothing is left"))))
               (emacs-as-harness-test--unload "eah-longer" 'eah-longer))))))))

  ; UI-128: The command that has an Extension built
  ; UC-89: Have a model build an Extension, Main success scenario step 1
  (deftest emacs-as-harness-try-builds-an-extension-where-vc-handles-no-backend ()
    (emacs-as-harness-test--call-with-home
     (lambda (home)
       (let ((process-environment (try-test--git-environment home))
             (emacs-as-harness-model "m")
             (vc-handled-backends nil)
             (given nil))
         (try-test--name-the-user home)
         (cl-letf (((symbol-function 'emacs-as-harness--provider-fault) #'ignore)
                   ((symbol-function 'emacs-as-harness--start-conversation)
                    (lambda (root &optional _provider change _about)
                      (setq given (list root change default-directory)))))
           (call-interactively 'emacs-as-harness-build-extension))
         ; UI-128: The command that has an Extension built
         (assert-equal (let ((root "~/.emacs.d/emacs-as-harness/extensions/"))
                         (list root t (expand-file-name root)))
                       given
                       "it starts in the Project of the Extensions, one that can edit")))))

  ; BR-28: An Approval covers one exact change, Rule
  ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
  (deftest emacs-as-harness-try-loads-what-was-shown-where-the-file-changes ()
    (doubles-with-programs (list (doubles-try-row "eah-c"))
      (let ((shown (try-test--version "eah-c" 1)))
        (review-test--call
         (lambda (directory _)
           (let ((process-environment (try-test--git-environment directory))
                 (emacs-as-harness--kept-directory "~/.emacs.d/emacs-as-harness/")
                 (emacs-as-harness--line-run t)
                 (try-test--sent nil))
             (try-test--name-the-user directory)
             (unwind-protect
                 (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "Make eah-c"))
                           ((symbol-function 'emacs-as-harness--raw-api-request)
                            (try-test--model
                             (try-test--calls
                              `("write_file" (target . "eah-c/eah-c.el") (text . ,shown))
                              '("load_extension" (name . "eah-c"))))))
                   (let ((id (call-interactively 'emacs-as-harness-build-extension))
                         (root (expand-file-name
                                (concat emacs-as-harness--kept-directory "extensions/"))))
                     (worktree-test--wait
                      (lambda () (plist-get (emacs-as-harness-conversation id) :asks)))
                     (write-region (try-test--version "eah-c" 2) nil
                                   (concat (emacs-as-harness--worktree id root) "/eah-c/eah-c.el")
                                   nil 'silent)
                     (emacs-as-harness-answer-change
                      id (plist-get (emacs-as-harness-conversation id) :asks) t)
                     (worktree-test--wait (lambda () (eq 'waiting (worktree-test--status id))))
                     ; BR-28: An Approval covers one exact change, Rule
                     (assert-equal
                      (list shown shown shown)
                      (list (cdr (assoc (concat root "eah-c/eah-c.el")
                                        emacs-as-harness--loaded-texts))
                            (worktree-test--read (concat root "eah-c/eah-c.el"))
                            (try-test--project "show" "HEAD:eah-c/eah-c.el"))
                      "what was shown is loaded, kept, and committed")))
               (emacs-as-harness-test--unload "eah-c"))))))))

  ; IO-108: Arguments and results of the Tools that change Emacs, Each field: name, text, and error
  ; IO-106: Tool interaction messages, Each field: message
  ; BR-54: Every Tool call has an answer before the model is sent more, Rule
  ; ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision
  (deftest emacs-as-harness-try-says-why-a-file-of-the-worktree-is-not-taken ()
    (review-test--call
     (lambda (directory root)
       (worktree-test--commit root "a" "a\n")
       (worktree-test--write directory "outside.el" "(provide 'eah-link)\n")
       (let* ((try-test--sent nil)
              (change (worktree-test--begin 'emacs-as-harness-start-change nil "one"))
              (reading (worktree-test--begin 'emacs-as-harness-start-conversation nil "one"))
              (tree (worktree-test--tree change)))
         (make-directory (concat tree "eah-folder/eah-folder.el") t)
         (worktree-test--write tree "eah-bare/eah-bare.el" "(provide (quote eah-bare))\n")
         (make-directory (concat tree "eah-link"))
         (make-symbolic-link (concat directory "outside.el") (concat tree "eah-link/eah-link.el"))
         (worktree-test--write tree "eah-long/eah-long.el" (make-string 20001 ?\;))
         ; IO-108: Arguments and results of the Tools that change Emacs, Each field: text and error
         (assert-equal
          nil
          (cl-loop for (id name words) in
                   `((,change "eah-none" "eah-none/eah-none.el does not exist")
                     (,change "eah-folder" "eah-folder/eah-folder.el is not a file")
                     (,change "eah-link" "eah-link/eah-link.el is outside the Project")
                     (,change "eah-long" "text is longer than 20000 characters")
                     ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
                     (,change "eah-bare" "text has no lexical-binding line: its first line must be as ;;; eah-bare.el -*- lexical-binding: t; -*-")
                     (,change "../a" "../a is not a name for an Extension")
                     (,reading "eah-none" "missing argument: text"))
                   for given = (cl-letf (((symbol-function 'emacs-as-harness--raw-api-request)
                                          (try-test--model
                                           (try-test--calls
                                            `("load_extension" (name . ,name))))))
                                 (emacs-as-harness-send-message id "Go on")
                                 (worktree-test--wait
                                  (lambda () (eq 'waiting (worktree-test--status id))))
                                 (list (worktree-test--status id)
                                       (alist-get 'content (car (last (car try-test--sent))))))
                   unless (equal given
                                 (list 'waiting
                                       (emacs-as-harness--json
                                        (emacs-as-harness--tool-message
                                         'error "load_extension" words))))
                   collect (list name given))
          "each gives the model its error, and the user is not asked")))))

  (defun try-test--command (name answer)
    "Run the command that loads an Extension, choosing NAME.
Where it asks, ANSWER is called, and gives the answer.  Give what the user read
in the echo area, and what was asked, with what was shown beside the question."
    (let ((said nil)
          (asked nil))
      (cl-letf (((symbol-function 'completing-read) (lambda (&rest _) name))
                ((symbol-function 'yes-or-no-p)
                 (lambda (prompt)
                   (let ((window (get-buffer-window "*Extension to load*")))
                     (push (list prompt
                                 (and window (with-current-buffer (window-buffer window)
                                               (buffer-string))))
                           asked))
                   (funcall answer)))
                ((symbol-function 'emacs-as-harness--say)
                 (lambda (words) (push words said))))
        (call-interactively 'emacs-as-harness-load-extension))
      (list (reverse said) (reverse asked))))

  (defun try-test--with-extensions (function)
    "Call FUNCTION with a HOME where Git has a name for the user."
    (emacs-as-harness-test--call-with-home
     (lambda (home)
       (let ((process-environment (try-test--git-environment home))
             (emacs-as-harness--line-run t))
         (try-test--name-the-user home)
         (save-window-excursion
           (delete-other-windows)
           (funcall function home))))))

  ; UI-144: The command that loads an Extension's file as it is now, its words
  ; UC-112: Have a model write an Extension of one file, Extension 5b
  (defvar emacs-as-harness-test--quit nil)

  (defun try-test--approved-is (name)
    "The approved text of the Extension NAME, or nil"
    (emacs-as-harness--approved-text name))

  ; UL-13: Approval
  ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
  (deftest emacs-as-harness-try-takes-no-key-typed-before-its-question ()
    (doubles-with-programs (list (doubles-try-row "eah-ahead"))
      (try-test--with-extensions
       (lambda (_home)
         (let ((seen nil))
           (emacs-as-harness-test--put (emacs-as-harness-test--kept "eah-ahead")
                                       ";; -*- lexical-binding: t -*-\n(provide 'eah-ahead)\n")
           (cl-letf (((symbol-function 'completing-read)
                      (lambda (&rest _)
                        (setq unread-command-events (list ?y ?e ?s ?\r))
                        "eah-ahead"))
                     ((symbol-function 'yes-or-no-p)
                      (lambda (_)
                        (setq seen (list unread-command-events
                                         (and (get-buffer-window "*Extension to load*") t)))
                        nil))
                     ((symbol-function 'emacs-as-harness--say) #'ignore))
             (unwind-protect
                 (call-interactively 'emacs-as-harness-load-extension)
               (setq unread-command-events nil)))
           (assert-equal '(nil t) seen "nothing typed ahead waits, and the text is shown"))))))

  ; UC-112: Have a model write an Extension of one file, Stakeholders and interests, i1
  (deftest emacs-as-harness-try-lets-the-text-be-scrolled-while-it-asks ()
    (doubles-with-programs (list (doubles-try-row "eah-long"))
      (try-test--with-extensions
       (lambda (_home)
         (let ((other (generate-new-buffer "eah-theirs"))
               (seen nil))
           (emacs-as-harness-test--put (emacs-as-harness-test--kept "eah-long")
                                       ";; -*- lexical-binding: t -*-\n(provide 'eah-long)\n")
           (unwind-protect
               (progn
                 (try-test--command
                  "eah-long"
                  (lambda ()
                    (push (string-prefix-p "*Extension to load*"
                                           (buffer-name (window-buffer (selected-window))))
                          seen)
                    (delete-window)
                    nil))
                 (assert-equal
                  '((t) nil)
                  (list seen (seq-filter (lambda (buffer)
                                           (string-prefix-p "*Extension to load*"
                                                            (buffer-name buffer)))
                                         (buffer-list)))
                  "its window is selected, and no Buffer is left though it was closed")
                 (try-test--command
                  "eah-long"
                  (lambda () (set-window-buffer (selected-window) other) nil))
                 (assert-equal t (buffer-live-p other)
                               "a Buffer shown there meanwhile is left"))
             (when (buffer-live-p other)
               (kill-buffer other))))))))

  ; BR-28: An Approval covers one exact change, Example 3
  (deftest emacs-as-harness-try-asks-again-where-the-version-before-changed ()
    (doubles-with-programs (list (doubles-try-row "eah-moved"))
      (try-test--with-extensions
       (lambda (_home)
         (let ((text ";; -*- lexical-binding: t -*-\n(provide 'eah-moved)\n;; mine\n")
               (answers (list (lambda ()
                                (emacs-as-harness-test--put
                                 (emacs-as-harness-test--approved "eah-moved")
                                 ";; -*- lexical-binding: t -*-\n(provide 'eah-moved)\n;; second\n")
                                t)
                              (lambda () nil))))
           (emacs-as-harness-test--keep "eah-moved" ";; -*- lexical-binding: t -*-\n(provide 'eah-moved)\n;; first\n")
           (emacs-as-harness-test--put (emacs-as-harness-test--kept "eah-moved") text)
           (let ((asked (nth 1 (try-test--command
                                "eah-moved" (lambda () (funcall (pop answers)))))))
             (assert-equal
              '((t nil) (nil t) nil ";; -*- lexical-binding: t -*-\n(provide 'eah-moved)\n;; second\n")
              (append (mapcar (lambda (question)
                                (mapcar (lambda (line)
                                          (and (string-search line (nth 1 question)) t))
                                        '("-;; first" "-;; second")))
                              asked)
                      (list (featurep 'eah-moved) (try-test--approved-is "eah-moved")))
              "the question is shown again against the new version, and nothing is loaded")))))))

  ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
  (deftest emacs-as-harness-try-takes-a-file-on-load-path-for-no-library ()
    (doubles-with-programs (list (doubles-try-row "eah-found"))
      (try-test--with-extensions
       (lambda (_home)
         (let* ((file (emacs-as-harness-test--kept "eah-found"))
                (load-path (cons (file-name-directory file) load-path)))
           (emacs-as-harness-test--put file ";; -*- lexical-binding: t -*-\n(provide 'eah-found)\n")
           (unwind-protect
               (assert-equal '("eah-found is loaded.")
                             (nth 0 (try-test--command "eah-found" (lambda () t)))
                             "its own file does not make its name a library's")
             (emacs-as-harness-test--unload "eah-found")))))
      (try-test--with-extensions
       (lambda (_home)
         (let* ((file (emacs-as-harness-test--kept "org"))
                (load-path (cons (file-name-directory file) load-path)))
           (emacs-as-harness-test--put file ";; -*- lexical-binding: t -*-\n(provide 'org)\n")
           (assert-equal '("org did not load: org is the name of a library Emacs has.")
                         (nth 0 (try-test--command "org" (lambda () t)))
                         "a library elsewhere still makes its name one"))))))

  ; UI-134: The reply once an Extension is loaded, or not, case 2
  (deftest emacs-as-harness-try-leaves-the-reply-where-a-quit-ends-the-load ()
    (doubles-with-programs (list (doubles-try-row "eah-quit"))
      (try-test--with-extensions
       (lambda (_home)
         (let ((emacs-as-harness-test--quit t)
               (quit nil)
               (said nil))
           ; Writing tests, What batch Emacs cannot show
           (emacs-as-harness-test--put
            (emacs-as-harness-test--kept "eah-quit")
            ";; -*- lexical-binding: t -*-\n(when (boundp 'emacs-as-harness-test--quit) (signal 'quit nil))\n(provide 'eah-quit)\n")
           (condition-case nil
               (setq said (nth 0 (try-test--command "eah-quit" (lambda () t))))
             (quit (setq quit t)))
           (assert-equal
            '(nil ("eah-quit did not load: Quit. What it did before that may last until Emacs is started again."))
            (list quit said)
            "the quit goes no further than the reply"))))))

  ; UI-144: The command that loads an Extension's file as it is now, its words
  (deftest emacs-as-harness-try-does-nothing-where-no-name-is-given ()
    (try-test--with-extensions
     (lambda (_home)
       (assert-equal '(nil nil) (try-test--command "" (lambda () t))
                     "nothing is said or asked"))))

  ; UI-134: The reply once an Extension is loaded, or not, case 17
  ; BR-17: User source state changes only by a change the user approved, Rule
  (deftest emacs-as-harness-try-loads-the-users-edit-where-git-has-no-name ()
    (doubles-with-programs (list (doubles-try-row "eah-nameless"))
      (try-test--with-extensions
       (lambda (home)
         (try-test--name-the-user home t)
         (emacs-as-harness-test--put (emacs-as-harness-test--kept "eah-nameless")
                                     ";; -*- lexical-binding: t -*-\n(provide 'eah-nameless)\n")
         (unwind-protect
             (assert-equal
              '("eah-nameless is loaded.\nIts file could not be committed: fatal: no email was given and auto-detection is disabled.")
              (nth 0 (try-test--command "eah-nameless" (lambda () t)))
              "the text written is the file's own, so no edit is written over")
           (emacs-as-harness-test--unload "eah-nameless"))))))

  ; BR-17: User source state changes only by a change the user approved, Rule
  (deftest emacs-as-harness-try-writes-over-no-edit-saved-while-the-text-loads ()
    (try-test--with-extensions
     (lambda (home)
       (try-test--name-the-user home t)
       (emacs-as-harness-test--load-extension
        "eah-saver"
        ";; -*- lexical-binding: t -*-\n(write-region \"; saved meanwhile\\n\" nil load-file-name nil 'silent)\n(provide 'eah-saver)\n"
        nil nil)
       (assert-equal "; saved meanwhile\n"
                     (emacs-as-harness-test--bytes (emacs-as-harness-test--kept "eah-saver"))
                     "an edit that cannot be committed is left"))))

  (deftest emacs-as-harness-try-offers-the-extensions-of-the-project ()
    (try-test--with-extensions
     (lambda (_home)
       (let ((given nil)
             (root (expand-file-name (concat emacs-as-harness--kept-directory "extensions/"))))
         (emacs-as-harness--extensions-project)
         (emacs-as-harness-test--put (emacs-as-harness-test--kept "eah-offered") "")
         (make-directory (concat root "eah-empty"))
         (emacs-as-harness-test--put (emacs-as-harness-test--kept "Eah-capital") "")
         (cl-letf (((symbol-function 'completing-read)
                    (lambda (prompt names &optional _predicate match &rest _)
                      (setq given (list prompt (all-completions "" names) match))
                      ""))
                   ((symbol-function 'emacs-as-harness--try-extension)
                    (lambda (&rest _) (error "it was tried"))))
           (call-interactively 'emacs-as-harness-load-extension))
         ; UI-144: The command that loads an Extension's file as it is now, its words
         (assert-equal '("Extension to load: " ("eah-offered") t) given
                       "it offers, and takes, the Extensions of the Project alone")))))

  ; UI-144: The command that loads an Extension's file as it is now, its words and case 1
  ; UI-149: The question before an Extension of one file is loaded, its words and cases 1 and 2
  ; UC-112: Have a model write an Extension of one file, Extension 5b
  ; BR-28: An Approval covers one exact change, Rule
  (deftest emacs-as-harness-try-loads-the-users-own-edit-once-they-agree ()
    (doubles-with-programs (list (doubles-try-row "eah-own" :defined '("eah-own-old")))
      (try-test--with-extensions
       (lambda (_home)
         (let* ((approved ";; -*- lexical-binding: t -*-\n(provide 'eah-own)\n")
                (edited ";; -*- lexical-binding: t -*-\n(defun eah-own-old () 2)\n(provide 'eah-own)\n")
                (later ";; -*- lexical-binding: t -*-\n(provide 'eah-own) ; written while the question was open\n")
                (kept (emacs-as-harness-test--kept "eah-own"))
                (question (list "Load eah-own as shown? "
                                (concat "Load eah-own into this Emacs?\nIt can do anything Emacs can. It has 3 lines. It redefines: eah-own-old.\n"
                                        "@@ -1,2 +1,3 @@\n ;; -*- lexical-binding: t -*-\n+(defun eah-own-old () 2)\n (provide 'eah-own)\n")))
                (not-loaded "eah-own is not loaded: its file is not the text you last approved. M-x emacs-as-harness-load-extension shows it, and asks you."))
           (defalias 'eah-own-old (lambda () 1))
           (unwind-protect
               (progn
                 (emacs-as-harness--extensions-project)
                 (emacs-as-harness-test--keep "eah-own" approved)
                 (emacs-as-harness-test--put-list "on\neah-own\n")
                 (emacs-as-harness-test--put kept edited)
                 ; UI-144: The command that loads an Extension's file as it is now, its words and case 1
                 (assert-equal
                  (list nil (list question))
                  (try-test--command "eah-own" (lambda () nil))
                  "what differs is shown, and it asks")
                 ; UI-144: The command that loads an Extension's file as it is now, "after a no it changes nothing"
                 (assert-equal
                  (list (list not-loaded) 1 approved edited)
                  (list (emacs-as-harness-test--told #'emacs-as-harness-load-extensions)
                        (eah-own-old)
                        (emacs-as-harness-test--approved-text "eah-own")
                        (emacs-as-harness-test--bytes kept))
                  "after a no, a start still does not load it")
                 ; UI-144: The command that loads an Extension's file as it is now, its words
                 ; BR-28: An Approval covers one exact change, Rule
                 (assert-equal
                  (list (list '("eah-own is loaded.") (list question))
                        2 edited edited
                        (list edited later)
                        nil)
                  (list (try-test--command
                         "eah-own"
                         (lambda () (emacs-as-harness-test--put kept later) t))
                        (eah-own-old)
                        (emacs-as-harness-test--bytes kept)
                        (emacs-as-harness-test--approved-text "eah-own")
                        (list (try-test--project "show" "HEAD:eah-own/eah-own.el")
                              (try-test--project "show" "HEAD~1:eah-own/eah-own.el"))
                        (file-exists-p (expand-file-name emacs-as-harness-session-root)))
                  "the text shown is loaded and kept, the later one committed before it, and no transcript is written")
                 (setq load-history (assoc-delete-all kept load-history)
                       features (delq 'eah-own features))
                 (fmakunbound 'eah-own-old)
                 ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
                 (assert-equal '(nil 2)
                               (list (emacs-as-harness-test--told #'emacs-as-harness-load-extensions)
                                     (eah-own-old))
                               "after a yes, a start loads it"))
             (emacs-as-harness-test--unload "eah-own" 'eah-own-old)))))))

  ; UI-144: The command that loads an Extension's file as it is now, case 2
  (deftest emacs-as-harness-try-asks-nothing-of-a-file-that-cannot-be-loaded ()
    (doubles-with-programs (list (doubles-try-row "eah-bad" :error "no luck"))
      (try-test--with-extensions
       (lambda (_home)
         (emacs-as-harness-test--put (emacs-as-harness-test--kept "eah-bad")
                                     ";; -*- lexical-binding: t -*-\n(error \"no luck\")\n")
         (emacs-as-harness-test--put (emacs-as-harness-test--kept "eah-bare") "(provide (quote eah-bare))\n")
         (emacs-as-harness-test--put (emacs-as-harness-test--kept "eah-huge")
                                     (make-string 80001 ?\;))
         (let ((never (lambda () (error "it asked")))
               (find (symbol-function 'executable-find)))
           ; UI-144: The command that loads an Extension's file as it is now, case 2
           (assert-equal
            '((("eah-bad did not load: no luck.") nil)
              (("eah-huge did not load: text is longer than 20000 characters.") nil)
              (("eah-bad did not load: cannot try an Extension: bubblewrap (bwrap) is not installed.") nil)
              ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
              (("eah-bare did not load: text has no lexical-binding line: its first line must be as ;;; eah-bare.el -*- lexical-binding: t; -*-.") nil))
            (list (try-test--command "eah-bad" never)
                  (try-test--command "eah-huge" never)
                  (cl-letf (((symbol-function 'executable-find)
                             (lambda (program &rest arguments)
                               (and (not (equal program "bwrap"))
                                    (apply find program arguments)))))
                    (try-test--command "eah-bad" never))
                  (try-test--command "eah-bare" never))
            "the reply is said once, and nothing is asked"))))))

  ; UI-144: The command that loads an Extension's file as it is now, "C-g meanwhile ends the try and changes nothing"
  (deftest emacs-as-harness-try-is-ended-by-a-quit-in-the-command ()
    (try-test--with-extensions
     (lambda (_home)
       (emacs-as-harness-test--put (emacs-as-harness-test--kept "eah-slow")
                                   ";; -*- lexical-binding: t -*-\n(sleep-for 60)\n(provide 'eah-slow)\n")
       (let* ((emacs-as-harness--try-seconds 10)
              (running (lambda ()
                         (seq-some (lambda (process)
                                     (string-prefix-p "emacs-as-harness-try" (process-name process)))
                                   (process-list))))
              (seen nil)
              (row (cons '(try "eah-slow")
                         (lambda (_call)
                           ; Confined commands and a separate Emacs, C-g while Emacs waits for a confined script
                           (run-at-time 0 nil (lambda ()
                                                (setq seen (funcall running)
                                                      quit-flag t)))
                           '(hold)))))
         (doubles-with-programs (list row)
           ; UI-144: The command that loads an Extension's file as it is now, "C-g meanwhile ends the try and changes nothing"
           (assert-equal
            '(quit t nil nil nil)
            (list (condition-case nil
                      (try-test--command "eah-slow" (lambda () t))
                    (quit 'quit))
                  (and seen t)
                  (funcall running)
                  (featurep 'eah-slow)
                  (emacs-as-harness-test--approved-text "eah-slow"))
            "the try is ended, and nothing is changed"))))))

  ; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
  ; UI-144: The command that loads an Extension's file as it is now
  (deftest emacs-as-harness-try-draws-the-commands-question-as-its-text-is ()
    (doubles-with-programs (list (doubles-try-row "eah-drawn"))
      (try-test--with-extensions
       (lambda (_home)
         (emacs-as-harness-test--put (emacs-as-harness-test--kept "eah-drawn")
                                     ";; -*- lexical-binding: t -*-\n(provide 'eah-drawn)\n")
         (let ((truncate (default-value 'truncate-lines))
               (use-short-answers t)
               (drawn nil))
           (unwind-protect
               (progn
                 (setq-default truncate-lines t)
                 (try-test--command
                  "eah-drawn"
                  (lambda ()
                    (let ((window (get-buffer-window "*Extension to load*")))
                      ; Writing tests, What batch Emacs cannot show
                      (emacs-as-harness-views--draw-question window)
                      (setq drawn (with-current-buffer (window-buffer window)
                                    (list (and (window-display-table window)
                                               (aref (window-display-table window) ?p))
                                          truncate-lines auto-composition-mode
                                          bidi-paragraph-direction use-short-answers))))
                    nil))
                 ; UI-152: The question before the running Emacs is changed, "is drawn as its text is, whatever the user's display settings"
                 (assert-equal '([?p] nil nil left-to-right) (butlast drawn)
                               "each character is drawn as itself, and no line is cut")
                 ; UI-144: The command that loads an Extension's file as it is now, case 1
                 (assert-equal nil (car (last drawn))
                               "it takes yes or no, whatever the user's short answers"))
             (setq-default truncate-lines truncate)))))))

  ; BR-17: User source state changes only by a change the user approved, Rule
  ; UI-134: The reply once an Extension is loaded, or not, case 11
  ; UI-144: The command that loads an Extension's file as it is now, case 2
  ; IO-154: Where the user's Extensions are kept, the paragraph on the writer
  (deftest emacs-as-harness-try-writes-over-no-edit-that-could-not-be-committed ()
    (doubles-with-programs (list (doubles-try-row "eah-kept"))
      (let ((approved ";; -*- lexical-binding: t -*-\n(provide 'eah-kept)\n")
            (edit ";; -*- lexical-binding: t -*-\n(provide 'eah-kept) ; the user's\n")
            (refused "eah-kept did not load: its file has changes that could not be committed."))
        (pcase-dolist
            (`(,case ,by ,prepare)
             (list
              (list "no name in Git" 'tool
                    (lambda (home) (try-test--name-the-user home t) nil))
              (list "a repository of its own around the file" 'tool
                    (lambda (_)
                      (worktree-test--git (file-name-directory
                                           (emacs-as-harness-test--kept "eah-kept"))
                                          "init" "-q")
                      nil))
              (list "a file Git was told to take for unchanged" 'tool
                    (lambda (_)
                      (try-test--project "add" "eah-kept/eah-kept.el")
                      (try-test--project "commit" "-q" "-m" "c")
                      (try-test--project "update-index" "--assume-unchanged" "eah-kept/eah-kept.el")
                      nil))
              (list "no name in Git, edited while the command asks" 'while-asked
                    (lambda (home) (try-test--name-the-user home t) nil))))
          (try-test--with-extensions
           (lambda (home)
             (let ((kept (emacs-as-harness-test--kept "eah-kept")))
               (unwind-protect
                   (progn
                     (emacs-as-harness--extensions-project)
                     (emacs-as-harness-test--keep "eah-kept" approved)
                     (funcall prepare home)
                     (when (eq by 'tool)
                       (emacs-as-harness-test--put kept edit))
                     ; BR-17: User source state changes only by a change the user approved, Rule
                     (assert-equal
                      (list (list refused) edit approved nil)
                      (list (pcase by
                              ('tool (car (emacs-as-harness-test--load-extension
                                           "eah-kept" ";; -*- lexical-binding: t -*-\n(provide 'eah-kept) ; the model's\n" nil nil)))
                              (_ (car (try-test--command
                                       "eah-kept"
                                       (lambda () (emacs-as-harness-test--put kept edit) t)))))
                            (emacs-as-harness-test--bytes kept)
                            (emacs-as-harness-test--approved-text "eah-kept")
                            (featurep 'eah-kept))
                      (concat "nothing is written or loaded: " case)))
                 (emacs-as-harness-test--unload "eah-kept")))))))))

  ; IO-95: What a Confined command can see, Each field: readable and variables
  (deftest emacs-as-harness-try-has-commands-of-the-extensions-see-the-harness ()
    (review-test--call
     (lambda (directory other)
       (let ((process-environment (try-test--git-environment directory))
             (emacs-as-harness--kept-directory "~/.emacs.d/emacs-as-harness/")
             (emacs-as-harness--line-run t))
         (try-test--name-the-user directory)
         (worktree-test--commit other "a" "a\n")
         (unwind-protect
             (progn
               (emacs-as-harness-test--load-extension "eah-d" ";; -*- lexical-binding: t -*-\n(provide 'eah-d)\n" nil nil)
               (let* ((root (emacs-as-harness--extensions-project))
                      (start (lambda (project)
                               (let* ((default-directory project)
                                      (id (car (worktree-test--start (lambda () "Try")))))
                                 (emacs-as-harness-stop-conversation id)
                                 id)))
                      (there (funcall start root))
                      (elsewhere (funcall start other))
                      (made (expand-file-name "eah-made-by-a-command" emacs-as-harness--directory))
                      (write (lambda (format file)
                               (format format (shell-quote-argument file)))))
                 ; IO-95: What a Confined command can see, Each field: readable and variables
                 (assert-equal
                  nil
                  (cl-loop for (id project command said) in
                           `((,there ,root "emacs -Q --batch --eval \"(require 'emacs-as-harness)\"" t)
                             (,there ,root "emacs -Q --batch --eval \"(require 'eah-d)\"" t)
                             (,elsewhere ,other "emacs -Q --batch --eval \"(require 'emacs-as-harness)\"" nil)
                             (,elsewhere ,other "test -z \"$EMACSLOADPATH\"" t)
                             ; IO-96: What the separate Emacs that tries an Extension can see, Format
                             ; IO-95: What a Confined command can see, Format
                             (,there ,root ,(funcall write "touch %s" made) nil)
                             (,there ,root ,(funcall write "echo ';;' >> %s"
                                                    (emacs-as-harness--extension-file "eah-d"))
                                     nil))
                           for given = (command-test--run
                                        id project (concat command " >/dev/null 2>&1 && echo yes || echo no"))
                           unless (string-match-p (if said "^yes$" "^no$") given)
                           collect (list command given))
                  "the Extensions' Project alone is given the libraries, to read")))
           (delete-file (expand-file-name "eah-made-by-a-command" emacs-as-harness--directory))
           (emacs-as-harness-test--unload "eah-d"))))))
)

