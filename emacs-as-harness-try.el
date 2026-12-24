;;; emacs-as-harness-try.el --- Try an Extension in a separate Emacs -*- lexical-binding: t -*-

;;; Code:

(declare-function emacs-as-harness--unicode "emacs-as-harness" (text))
(declare-function emacs-as-harness--json "emacs-as-harness" (value))

; BR-32: The user is told what an Extension redefines, Rule
; Loading, reloading, and reviewing a file of Emacs Lisp, Functions redefined where the file loads libraries of its own
(defvar emacs-as-harness-try--noted (make-hash-table :test 'eq)
  "Each symbol's function cell and waiting advice, as last noted")

(defvar emacs-as-harness-try--changed (make-hash-table :test 'eq))
(defvar emacs-as-harness-try--new (make-hash-table :test 'eq))
(defvar emacs-as-harness-try--requiring nil)

; BR-32: The user is told what an Extension redefines, Rule
(defun emacs-as-harness-try--note ()
  "Note the function cell and the waiting advice of every symbol"
  (mapatoms (lambda (symbol)
              (let ((cell (symbol-function symbol))
                    (pending (get symbol 'advice--pending))
                    (noted (gethash symbol emacs-as-harness-try--noted)))
                (unless (and (eq cell (car noted)) (eq pending (cdr noted)))
                  (puthash symbol (cons cell pending) emacs-as-harness-try--noted))))))

; BR-32: The user is told what an Extension redefines, Rule
; Loading, reloading, and reviewing a file of Emacs Lisp, Which functions a file redefines
(defun emacs-as-harness-try--collect ()
  "Keep which functions are changed or new since they were noted"
  (mapatoms (lambda (symbol)
              (let ((noted (gethash symbol emacs-as-harness-try--noted))
                    (cell (symbol-function symbol)))
                (when (and cell (not (car noted)))
                  (puthash symbol t emacs-as-harness-try--new))
                (when (or (and (car noted) (not (eq cell (car noted))))
                          (not (eq (get symbol 'advice--pending) (cdr noted))))
                  (puthash symbol t emacs-as-harness-try--changed))))))

; BR-32: The user is told what an Extension redefines, Rule
; Loading, reloading, and reviewing a file of Emacs Lisp, Functions redefined where the file loads libraries of its own
(defun emacs-as-harness-try--require (require &rest arguments)
  "Call REQUIRE with ARGUMENTS, what the library does being none of the text's"
  (if (or emacs-as-harness-try--requiring (featurep (car arguments)))
      (apply require arguments)
    (emacs-as-harness-try--collect)
    (let ((emacs-as-harness-try--requiring t))
      (unwind-protect
          (apply require arguments)
        (emacs-as-harness-try--note)))))

; BR-32: The user is told what an Extension redefines, Rule
; Loading, reloading, and reviewing a file of Emacs Lisp, Functions redefined where the file loads libraries of its own
(defun emacs-as-harness-try--autoloaded (file library)
  "Note anew what was empty or an autoload, once LIBRARY, not FILE, is loaded"
  (unless (equal library file)
    (dolist (entry (cdr (assoc library load-history)))
      (pcase entry
        (`(defun . ,symbol)
         (let ((noted (gethash symbol emacs-as-harness-try--noted)))
           (when (or (not (car noted)) (autoloadp (car noted)))
             (puthash symbol (cons (symbol-function symbol) (cdr noted))
                      emacs-as-harness-try--noted))))))))

; BR-32: The user is told what an Extension redefines, Rule
; Loading, reloading, and reviewing a file of Emacs Lisp, Which functions a file redefines
(defun emacs-as-harness-try--names (file)
  "The functions changed and those defined by loading FILE, by name"
  (emacs-as-harness-try--collect)
  (let ((defined (cl-loop for entry in (cdr (assoc file load-history))
                          for symbol = (pcase entry
                                         (`(defun . ,symbol) symbol)
                                         (`(cl-defmethod ,symbol . ,_) symbol))
                          when (and symbol (symbolp symbol))
                          collect symbol))
        (changed nil))
    (maphash (lambda (symbol _)
               (unless (and (memq symbol defined)
                            (gethash symbol emacs-as-harness-try--new))
                 (push symbol changed)))
             emacs-as-harness-try--changed)
    (cl-flet ((names (symbols)
                (vconcat (mapcar (lambda (symbol)
                                   (emacs-as-harness--unicode (symbol-name symbol)))
                                 symbols))))
      (list :changed (names changed) :defined (names defined)))))

; IO-76: What the separate Emacs that tries an Extension can see, Format, Each field: harness and file, and the paragraph on the writer
; IO-75: Arguments and results of the Tools that change Emacs, Each field: error
; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
; Confined commands and a separate Emacs, What a text can print that a try reads
; BR-32: The user is told what an Extension redefines, Rule
(defun emacs-as-harness-try ()
  "Load the file named after -l on the command line, say how it went, and end."
  (when (and noninteractive
             (equal (car command-line-args-left) "-l")
             (= (length command-line-args-left) 2))
    (let ((file (nth 1 command-line-args-left))
          (nonce (read-from-minibuffer ""))
          (failure nil)
          (names nil))
      (setq command-line-args-left nil)
      (require 'emacs-as-harness)
      (require 'emacs-as-harness-views)
      ; ADR-20: Show the list of Conversations and other panels with ETAF, apart from the core, Consequences
      (when (locate-library "etaf")
        (require 'emacs-as-harness-list))
      (advice-add 'require :around #'emacs-as-harness-try--require)
      (add-hook 'after-load-functions
                (apply-partially #'emacs-as-harness-try--autoloaded file))
      (emacs-as-harness-try--note)
      ; IO-75: Arguments and results of the Tools that change Emacs, Each field: error
      ; Confined commands and a separate Emacs, Where a batch Emacs says what failed
      (princ (concat "\n" nonce "loading\n") #'external-debugging-output)
      (condition-case signalled
          (let ((coding-system-for-read 'utf-8-unix))
            (load file nil t t))
        ((error quit)
         (setq failure (emacs-as-harness--unicode (error-message-string signalled)))))
      (setq names (emacs-as-harness-try--names file))
      ; Confined commands and a separate Emacs, What a file does that a separate Emacs loads, and how each ends
      (let ((standard-output t)
            (locale-coding-system 'utf-8-unix))
        (princ (concat "\n" nonce
                       (emacs-as-harness--json
                        (append
                         (list :error (or failure :null)
                               :provided (if (featurep (intern (file-name-base file))) t :false))
                         names))
                       "\n")))
      (setq kill-emacs-hook nil)
      (kill-emacs))))

(emacs-as-harness-try)

(provide 'emacs-as-harness-try)
;;; emacs-as-harness-try.el ends here
