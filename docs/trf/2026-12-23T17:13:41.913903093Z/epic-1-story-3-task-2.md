---
carried-out: 9630a07adfa6963c6c7d11f4bf3ea888b50e9ffe
---

This task decides which files a model can read. No Tool is offered to a model before task 6, so nothing changes for the user yet.

The path is checked with every link followed, the file is read by that path, and the check is made again before the text is given. No handler for file names is at work meanwhile, so that Emacs runs no program, asks for no passphrase, and connects to no machine.

1. In emacs-as-harness.el and in every file of test/, bring the citations of two withdrawn records to the ones that stand in their place, 43 in all: UC-50 to `UC-52: Get the model's answer in a Conversation`, 26, and UI-44 to `UI-52: The reply where the model provider gives no answer`, 17. The names and the sections cited stay as they are. IO-46 and UI-7 are cited nowhere. Run every test: nothing changes.

2. Add these at the end of test/emacs-as-harness-test.el, and see the eight tests fail. (**BR-46: read_file reads Project files and refuses undeclared operations**, Examples 1 and 3; **IO-48: Arguments and results of the inspection Tools**, read_file; **DD-19: Enabled Tools defcustom**, EnabledTools doc comment; **BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule; **IO-44: Tool interaction messages**, Format.)

   ```emacs-lisp
   ; DD-19: Enabled Tools defcustom, EnabledTools doc comment
   ; BR-46: read_file reads Project files and refuses undeclared operations, Example 1
   (deftest emacs-as-harness-enables-its-own-tools-by-default ()
     (let ((default (lambda ()
                      (eval (car (get 'emacs-as-harness-enabled-tools 'standard-value)) t)))
           (emacs-as-harness--tools (copy-alist emacs-as-harness--tools)))
       (assert-equal (sort (mapcar #'car emacs-as-harness--tools) #'string<)
                     (sort (copy-sequence (funcall default)) #'string<))
       (assert-equal t (and (member "read_file" (funcall default)) t))
       (emacs-as-harness-define-tool "list_todos"
         :description "d" :effect 'reads :function #'ignore)
       (assert-equal nil (member "list_todos" (funcall default))
                     "an Extension's Tool is enabled by the user")))

   ; IO-48: Arguments and results of the inspection Tools, Format and Each field: description and parameter descriptions
   (deftest emacs-as-harness-read-file-is-declared ()
     (let ((tool (cdr (assoc "read_file" emacs-as-harness--tools))))
       (assert-equal '("Read a file of the Project, or some of its lines"
                       (("target" :type string
                         :description "Path of the file from the Project's root")
                        ("lines" :type string
                         :description "Lines to read, as in 10-20; all of them where left out"
                         :optional t))
                       reads)
                     (mapcar (lambda (key) (plist-get tool key))
                             '(:description :parameters :effect)))))

   (defun emacs-as-harness-test--call-with-project (function)
     "Call FUNCTION with a directory that holds a Project and a file outside it."
     (let ((directory (file-truename (file-name-as-directory (make-temp-file "project-" t)))))
       (unwind-protect
           (progn
             (make-directory (expand-file-name "project/d" directory) t)
             (write-region "secret\n" nil (expand-file-name "secret.txt" directory) nil 'silent)
             (funcall function directory))
         (delete-directory directory t))))

   (defun emacs-as-harness-test--write (path &rest strings)
     "Write STRINGS to PATH, a byte for each character."
     (let ((coding-system-for-write 'no-conversion)
           (file-name-handler-alist nil))
       (write-region (apply #'concat strings) nil path nil 'silent)))

   (defun emacs-as-harness-test--read-file (root target &optional lines)
     "The type and the text of what read_file gives."
     (let ((emacs-as-harness-enabled-tools '("read_file"))
           (given nil))
       (emacs-as-harness--carry-out
        (list :session-id "ses_123" :root root) "read_file"
        (json-serialize `((target . ,target) ,@(and lines `((lines . ,lines)))))
        (lambda (message) (setq given message)))
       (let ((deadline (+ (float-time) 30)))
         (while (and (null given) (< (float-time) deadline))
           (accept-process-output nil 0.01)))
       (list (cdr (nth 0 given)) (cdr (nth 2 given)))))

   ; BR-46: read_file reads Project files and refuses undeclared operations, Example 1
   ; IO-48: Arguments and results of the inspection Tools, Each field: lines and content, and the paragraph on the writer
   (deftest emacs-as-harness-read-file-gives-the-lines-asked-for ()
     (emacs-as-harness-test--call-with-project
      (lambda (directory)
        (let ((root (expand-file-name "project/" directory)))
          (emacs-as-harness-test--write (expand-file-name "d/a.txt" root) "one\ntwo\n\nfour")
          (emacs-as-harness-test--write (expand-file-name "empty" root) "")
          (dolist (case '(("d/a.txt" nil "result" "one\ntwo\n\nfour")
                          ("./d/../d/a.txt" "1-1" "result" "one\n")
                          ("d/a.txt" "2-3" "result" "two\n\n")
                          ("d/a.txt" "4-4" "result" "four")
                          ("d/a.txt" "2-99999999999999999999" "result" "two\n\nfour")
                          ("d/a.txt" "5-6" "error" "d/a.txt has 4 lines")
                          ("d/a.txt" "99999999999999999999-99999999999999999999" "error"
                           "d/a.txt has 4 lines")
                          ("empty" nil "result" "")
                          ("empty" "1-1" "error" "empty has 0 lines")))
            (assert-equal (nthcdr 2 case)
                          (emacs-as-harness-test--read-file root (car case) (cadr case))
                          (format "%S" case)))
          (dolist (lines '("" "2" "3-2" "0-2" "-2" "2-" "1-2\n" "1 - 2" "1-2,4-5"))
            (assert-equal (list "error" (concat "lines are written first-last, counted from 1, as in 10-20: "
                                                lines))
                          (emacs-as-harness-test--read-file root "d/a.txt" lines)))))))

   ; BR-46: read_file reads Project files and refuses undeclared operations, Example 3
   ; IO-48: Arguments and results of the inspection Tools, Each field: target, and the paragraph on files
   (deftest emacs-as-harness-read-file-stays-in-the-project ()
     (emacs-as-harness-test--call-with-project
      (lambda (directory)
        (let ((root (expand-file-name "project/" directory))
              (default-directory directory))
          (emacs-as-harness-test--write (expand-file-name "d/a.txt" root) "in\n")
          (make-symbolic-link "d" (expand-file-name "in" root))
          (make-symbolic-link "../secret.txt" (expand-file-name "out.txt" root))
          (make-symbolic-link "out.txt" (expand-file-name "again.txt" root))
          (make-symbolic-link ".." (expand-file-name "up" root))
          (make-directory (expand-file-name "project-2" directory))
          (emacs-as-harness-test--write (expand-file-name "project-2/a.txt" directory) "secret\n")
          (make-symbolic-link root (expand-file-name "link" directory))
          (dolist (target '("in/a.txt" "up/project/d/a.txt"))
            (assert-equal '("result" "in\n") (emacs-as-harness-test--read-file root target) target))
          (assert-equal '("result" "in\n")
                        (emacs-as-harness-test--read-file (expand-file-name "link/" directory) "d/a.txt")
                        "the Project's root is a link")
          (dolist (target (list "../secret.txt" "out.txt" "again.txt" "up/secret.txt" "d/../../secret.txt"
                                "../project-2/a.txt" "../none" "~/secret.txt" "/etc/passwd"
                                (expand-file-name "d/a.txt" root) "/ssh:nowhere.invalid:/etc/passwd"))
            (assert-equal (list "error" (format "%s is outside the Project" target))
                          (emacs-as-harness-test--read-file root target)))
          (assert-equal '("error" "../project-2/a.txt is outside the Project")
                        (emacs-as-harness-test--read-file (directory-file-name root)
                                                          "../project-2/a.txt"))))))

   ; BR-46: read_file reads Project files and refuses undeclared operations, Example 3
   (deftest emacs-as-harness-read-file-gives-nothing-of-a-link-changed-meanwhile ()
     (emacs-as-harness-test--call-with-project
      (lambda (directory)
        (let* ((root (expand-file-name "project/" directory))
               (inside (expand-file-name "d" root))
               (read (symbol-function 'insert-file-contents-literally)))
          (emacs-as-harness-test--write (expand-file-name "secret.txt" inside) "in\n")
          (cl-letf (((symbol-function 'insert-file-contents-literally)
                     (lambda (&rest arguments)
                       (unless (file-symlink-p inside)
                         (rename-file inside (expand-file-name "e" root))
                         (make-symbolic-link ".." inside))
                       (apply read arguments))))
            (assert-equal '("error" "d/secret.txt is outside the Project")
                          (emacs-as-harness-test--read-file root "d/secret.txt")))))))

   ; IO-48: Arguments and results of the inspection Tools, the paragraph on the writer
   ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
   (deftest emacs-as-harness-read-file-opens-files-alone ()
     (emacs-as-harness-test--call-with-project
      (lambda (directory)
        (let ((root (expand-file-name "project/" directory)))
          (call-process "mkfifo" nil nil nil (expand-file-name "fifo" root))
          (emacs-as-harness-test--write (expand-file-name "null" root) (make-string 1000000 ?a) "\n\0")
          (emacs-as-harness-test--write (expand-file-name "a.gz" root) "bytes\n")
          (emacs-as-harness-test--write (expand-file-name "a.gpg" root) "bytes\n")
          (emacs-as-harness-test--write (expand-file-name "a.el" root)
                                        "; -*- mode: emacs-lisp; eval: (error \"run\") -*-\n")
          (dolist (case '(("none" "error" "none does not exist")
                          ("d" "error" "d is not a file")
                          ("" "error" " is not a file")
                          ("fifo" "error" "fifo is not a file")
                          ("null" "error" "null is not text")
                          ("a.gz" "result" "bytes\n")
                          ("a.gpg" "result" "bytes\n")
                          ("a.el" "result" "; -*- mode: emacs-lisp; eval: (error \"run\") -*-\n")))
            (let ((buffers (buffer-list)))
              (assert-equal (cdr case) (emacs-as-harness-test--read-file root (car case)))
              (assert-equal buffers (buffer-list) "no file is visited")))))))

   ; IO-48: Arguments and results of the inspection Tools, Each field: content
   ; IO-44: Tool interaction messages, Format
   (deftest emacs-as-harness-read-file-reads-text-as-emacs-does ()
     (emacs-as-harness-test--call-with-project
      (lambda (directory)
        (let ((root (expand-file-name "project/" directory)))
          (dolist (case '(("\xc3\xa9\n\xe6\xbc\xa2\n" "é\n漢\n")
                          ("\xef\xbb\xbf\xc3\xa9\n" "é\n")
                          ("a\r\nb\r\n" "a\nb\n")
                          ("caf\xe9\n" "café\n")))
            (emacs-as-harness-test--write (expand-file-name "a.txt" root) (car case))
            (with-coding-priority '(iso-latin-1)
              (assert-equal (list "result" (cadr case))
                            (emacs-as-harness-test--read-file root "a.txt")
                            (format "%S" case))))))))

   ; IO-48: Arguments and results of the inspection Tools, Each field: length
   (deftest emacs-as-harness-read-file-bounds-what-it-gives ()
     (emacs-as-harness-test--call-with-project
      (lambda (directory)
        (let ((root (expand-file-name "project/" directory))
              (too-long (lambda (count lines)
                          (list "error" (format "a.txt is too long: the lines asked for hold %d characters, and it has %d lines; ask for fewer lines"
                                                count lines))))
              (line (concat (apply #'concat (make-list 24 "\xf0\x9f\x98\x80")) "\n")))
          (emacs-as-harness-test--write (expand-file-name "a.txt" root)
                                        (apply #'concat (make-list 4000 line)))
          (assert-equal (list "result" (apply #'concat (make-list 4000 (concat (make-string 24 ?😀) "\n"))))
                        (emacs-as-harness-test--read-file root "a.txt")
                        "100,000 characters are given")
          (emacs-as-harness-test--write (expand-file-name "a.txt" root)
                                        (apply #'concat (make-list 4000 line)) "a")
          (assert-equal (funcall too-long 100001 4001)
                        (emacs-as-harness-test--read-file root "a.txt"))
          (emacs-as-harness-test--write (expand-file-name "a.txt" root)
                                        (apply #'concat (make-list 40000 line)))
          (assert-equal (funcall too-long 1000000 40000)
                        (emacs-as-harness-test--read-file root "a.txt"))
          (assert-equal (list "result" (concat (make-string 24 ?😀) "\n" (make-string 24 ?😀) "\n"))
                        (emacs-as-harness-test--read-file root "a.txt" "20619-20620")
                        "a line across the pieces read is whole")))))
   ```

3. Make emacs-as-harness-tools.el, beside emacs-as-harness.el, with this. It does not require emacs-as-harness and provides nothing, so that the harness can be unloaded and loaded again as before. (**ADR-9: Build the harness's own features as Extensions**, Decision; **BR-46: read_file reads Project files and refuses undeclared operations**, Rule and Example 3; **IO-48: Arguments and results of the inspection Tools**, read_file; **BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule.)

   ```emacs-lisp
   ;;; -*- lexical-binding: t -*-
   (require 'cl-lib)
   ; ADR-9: Build the harness's own features as Extensions, Decision
   (declare-function emacs-as-harness-define-tool "emacs-as-harness")

   ; BR-46: read_file reads Project files and refuses undeclared operations, Rule and Example 3
   ; IO-48: Arguments and results of the inspection Tools, Each field: target, and the paragraph on files
   (defun emacs-as-harness--project-file (root target)
     "Path of TARGET in ROOT, every link followed"
     (let ((file (file-truename (expand-file-name target root))))
       (unless (and (not (file-name-absolute-p target))
                    (string-prefix-p (file-name-as-directory (file-truename root))
                                     (file-name-as-directory file)))
         (error "%s is outside the Project" target))
       file))

   ; IO-48: Arguments and results of the inspection Tools, Each field: lines
   (defun emacs-as-harness--line-range (lines)
     "First and last of LINES"
     (if (null lines)
         (list 0 most-positive-fixnum)
       (let ((range (and (string-match "\\`\\([0-9]+\\)-\\([0-9]+\\)\\'" lines)
                         (list (string-to-number (match-string 1 lines))
                               (string-to-number (match-string 2 lines))))))
         (unless (and range (<= 1 (car range) (cadr range)))
           (error "lines are written first-last, counted from 1, as in 10-20: %s" lines))
         range)))

   ; IO-48: Arguments and results of the inspection Tools, Each field: lines and length, and the paragraph on the writer
   (defun emacs-as-harness--file-lines (file target first last)
     "Text of the lines from FIRST to LAST of FILE, which the model calls TARGET"
     (let ((most 100000) (position 0) (line 1) (whole t) (bytes 0) (count 0) (kept nil))
       (with-temp-buffer
         (set-buffer-multibyte nil)
         (while (progn
                  (erase-buffer)
                  (< 0 (cadr (insert-file-contents-literally
                              file nil position (+ position 1000000)))))
           (when (search-forward "\0" nil t)
             (error "%s is not text" target))
           (cl-flet ((start (number)
                       (goto-char (point-min))
                       (when (< line number)
                         (forward-line (- number line)))
                       (point)))
             (let ((from (start first))
                   (to (start (1+ last))))
               (setq bytes (+ bytes (- to from))
                     count (+ count (- to from) (- (how-many "[\x80-\xbf]" from to))))
               (when (<= bytes (* 4 most))
                 (push (buffer-substring from to) kept))))
           (setq position (+ position (buffer-size))
                 line (+ line (1- (line-number-at-pos (point-max))))
                 whole (eq (char-before (point-max)) ?\n))))
       (let ((lines (if whole (1- line) line))
             (text (and (<= bytes (* 4 most))
                        (with-coding-priority '(utf-8-with-signature utf-8)
                          (decode-coding-string (apply #'concat (nreverse kept)) 'undecided)))))
         (when (< lines first)
           (error "%s has %d lines" target lines))
         (when (< most (if text (length text) count))
           (error "%s is too long: the lines asked for hold %d characters, and it has %d lines; ask for fewer lines"
                  target (if text (length text) count) lines))
         text)))

   ; BR-46: read_file reads Project files and refuses undeclared operations
   ; BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
   ; IO-48: Arguments and results of the inspection Tools, read_file
   (defun emacs-as-harness--read-file (context arguments give)
     "Give the text of a file of the Project"
     (let* ((file-name-handler-alist nil)
            (root (plist-get context :root))
            (target (plist-get arguments :target))
            (range (emacs-as-harness--line-range (plist-get arguments :lines)))
            (file (emacs-as-harness--project-file root target)))
       (cond ((not (file-exists-p file)) (error "%s does not exist" target))
             ((not (file-regular-p file)) (error "%s is not a file" target))
             ((not (file-readable-p file)) (error "%s cannot be read" target)))
       (let ((text (apply #'emacs-as-harness--file-lines file target range)))
         (unless (equal file (emacs-as-harness--project-file root target))
           (error "%s changed while it was read" target))
         (funcall give (list 'result text)))))

   (emacs-as-harness-define-tool "read_file"
     :description "Read a file of the Project, or some of its lines"
     :parameters '(("target" :type string :description "Path of the file from the Project's root")
                   ("lines" :type string
                    :description "Lines to read, as in 10-20; all of them where left out"
                    :optional t))
     :effect 'reads
     :function #'emacs-as-harness--read-file)
   ```

4. In emacs-as-harness.el, put this in the place of the defcustom `emacs-as-harness-enabled-tools` and its two citations, right after `emacs-as-harness-define-tool`. A Tool that a later task declares in emacs-as-harness-tools.el is then enabled by default without being named here. See the tests pass. (**DD-19: Enabled Tools defcustom**, EnabledTools doc comment; **ADR-9: Build the harness's own features as Extensions**, Decision.)

   ```emacs-lisp
   ; ADR-9: Build the harness's own features as Extensions, Decision
   (load "emacs-as-harness-tools" nil t)

   ; DD-19: Enabled Tools defcustom, EnabledTools doc comment
   (defvar emacs-as-harness--own-tools (reverse (mapcar #'car emacs-as-harness--tools))
     "Names of the Tools the harness itself declares")

   ; DD-19: Enabled Tools defcustom, EnabledTools doc comment
   ; BR-15: Only enabled Tools are offered to a model, Rule
   (defcustom emacs-as-harness-enabled-tools emacs-as-harness--own-tools
     "Names of the Tools a model is offered"
     :type '(repeat string)
     :group 'emacs-as-harness)
   ```

5. Run every test: 95 pass, and 97 with EMACS_AS_HARNESS_TEST_ENDPOINT set as the knowledge base's note says. Byte-compile emacs-as-harness.el, and now emacs-as-harness-tools.el too, with warnings as errors, writing the compiled files outside the repository: neither gives any output. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **Local Emacs test tool notes**, E-Unit, Elk, and A real server for the end-to-end tests.)
