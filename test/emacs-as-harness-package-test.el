;;; -*- lexical-binding: t -*-
(require 'e-unit)
(e-unit-initialize)
(require 'test-home)
(require 'cl-lib)
(require 'lisp-mnt)
(require 'loaddefs-gen)
(require 'package)

(defvar package-test--folder
  (file-name-directory (locate-library "emacs-as-harness.el")))

(defun package-test--files ()
  (directory-files package-test--folder t "\\`emacs-as-harness.*\\.el\\'"))

(defun package-test--forms (file)
  (with-temp-buffer
    (insert-file-contents file)
    (let ((forms nil))
      (condition-case nil
          (while t (push (read (current-buffer)) forms))
        (end-of-file (nreverse forms))))))

(defun package-test--quoted (head forms)
  (cl-loop for form in forms
           when (eq (car-safe form) head)
           collect (cadr (cadr form))))

(defun package-test--autoloads ()
  "Each autoload Emacs writes for the harness: name, file, and whether a command"
  (let ((folder (make-temp-file "package-test-" t)))
    (unwind-protect
        (let ((output (expand-file-name "autoloads.el" folder))
              (inhibit-message t))
          (loaddefs-generate package-test--folder output)
          (sort (cl-loop for form in (package-test--forms output)
                         when (eq (car-safe form) 'autoload)
                         collect (list (cadr (nth 1 form))
                                       (file-name-nondirectory (nth 2 form))
                                       (and (nth 4 form) t)))
                (lambda (a b) (string< (car a) (car b)))))
      (delete-directory folder t))))

(deftest package-each-command-is-there-without-a-require ()
  (assert-equal
   ; UC-114: Install the harness, Success guarantee
   (sort (list
          ; UI-168: The command that starts a Conversation
          '(emacs-as-harness-start-conversation "emacs-as-harness-views" t)
          ; UI-32: The command that starts a Conversation that can edit
          '(emacs-as-harness-start-change "emacs-as-harness-views" t)
          ; UI-158: The command that resumes a Conversation
          '(emacs-as-harness-resume-conversation "emacs-as-harness-views" t)
          ; UI-177: The command that stops a Conversation
          '(emacs-as-harness-stop-conversation "emacs-as-harness-views" t)
          ; UI-185: The command that forks a Conversation
          '(emacs-as-harness-fork-conversation "emacs-as-harness-views" t)
          ; UI-186: The command that reviews a Worktree's changes
          '(emacs-as-harness-review "emacs-as-harness-views" t)
          ; UI-19: The command that removes a Worktree
          '(emacs-as-harness-remove-worktree "emacs-as-harness-views" t)
          ; UI-85: The command that undoes a change to Emacs
          '(emacs-as-harness-undo-change "emacs-as-harness-views" t)
          ; UI-128: The command that has an Extension built
          '(emacs-as-harness-build-extension "emacs-as-harness-views" t)
          ; UI-144: The command that loads an Extension's file as it is now
          '(emacs-as-harness-load-extension "emacs-as-harness-views" t)
          ; UI-96: The command that turns Extensions off
          '(emacs-as-harness-toggle-extensions "emacs-as-harness-views" t)
          ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
          '(emacs-as-harness-load-extensions "emacs-as-harness-views" nil)
          ; UI-178: The list of Conversations
          '(emacs-as-harness-list-conversations "emacs-as-harness-list" t))
         (lambda (a b) (string< (car a) (car b))))
   (package-test--autoloads)
   "Emacs autoloads each command and the function of the init file, and nothing else"))

(deftest package-names-what-it-needs ()
  ; ADR-33: Ship the harness as one Emacs package, from its own repository, Decision
  ; ADR-31: Show the list of Conversations and other panels with ETAF, apart from the core, Consequences
  (assert-equal
   '((emacs (31 1)) (etaf (0 3 27)))
   (with-temp-buffer
     (insert-file-contents (expand-file-name "emacs-as-harness.el" package-test--folder))
     (condition-case failure
         (package-desc-reqs (package-buffer-info))
       (error (error-message-string failure))))
   "the header names the Emacs and the ETAF the package needs"))

(deftest package-requires-nothing-else-of-another-package ()
  (let* ((own (mapcar #'file-name-base (package-test--files)))
         (emacs (file-truename (file-name-as-directory lisp-directory)))
         (others nil))
    (dolist (file (package-test--files))
      (dolist (feature (package-test--quoted 'require (package-test--forms file)))
        (let ((library (locate-library (symbol-name feature))))
          (unless (or (member (symbol-name feature) own)
                      (and library (string-prefix-p emacs (file-truename library))))
            (cl-pushnew feature others)))))
    ; ADR-31: Show the list of Conversations and other panels with ETAF, apart from the core, Consequences
    (assert-equal '(etaf) others
                  "ETAF alone is required that neither Emacs nor the harness has")))

(deftest package-each-file-has-a-summary-and-provides-itself ()
  ; ADR-33: Ship the harness as one Emacs package, from its own repository, Decision
  (assert-equal
   nil
   (cl-loop for file in (package-test--files)
            for name = (file-name-base file)
            for summary = (lm-summary file)
            for provided = (memq (intern name)
                                 (package-test--quoted 'provide (package-test--forms file)))
            unless (and summary provided)
            collect (list name (and summary t) (and provided t)))
   "each file has a summary and provides its own name"))
