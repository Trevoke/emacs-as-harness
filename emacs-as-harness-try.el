;;; emacs-as-harness-try.el --- Try an Extension in a separate Emacs -*- lexical-binding: t -*-

;; Copyright (C) 2026 Aldric Giacomoni

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Code:

(require 'cl-lib)
(require 'subr-x)

(declare-function emacs-as-harness--unicode "emacs-as-harness" (text))
(declare-function emacs-as-harness--json "emacs-as-harness" (value))

; BR-66: The user is told what an Extension redefines, Rule
; Loading, reloading, and reviewing a file of Emacs Lisp, Functions redefined where the file loads libraries of its own
(defvar emacs-as-harness-try--noted (make-hash-table :test 'eq)
  "Each symbol's function cell and waiting advice, as last noted")

(defvar emacs-as-harness-try--changed (make-hash-table :test 'eq))
(defvar emacs-as-harness-try--new (make-hash-table :test 'eq))
; BR-66: The user is told what an Extension redefines, Rule and Example 1
; Loading, reloading, and reviewing a file of Emacs Lisp, The first call of a generic function changes its cell
(defvar emacs-as-harness-try--computed (make-hash-table :test 'eq)
  "By function, the name of the generic function Emacs computed it for")

(defvar emacs-as-harness-try--file nil)
(defvar emacs-as-harness-try--loading nil)

; BR-66: The user is told what an Extension redefines, Rule
(defun emacs-as-harness-try--note ()
  "Note the function cell and the waiting advice of every symbol"
  (mapatoms (lambda (symbol)
              (let ((cell (symbol-function symbol))
                    (pending (get symbol 'advice--pending))
                    (noted (gethash symbol emacs-as-harness-try--noted)))
                (unless (and (eq cell (car noted)) (eq pending (cdr noted)))
                  (puthash symbol (cons cell pending) emacs-as-harness-try--noted))))))

; BR-66: The user is told what an Extension redefines, Rule and Example 1
; Loading, reloading, and reviewing a file of Emacs Lisp, The first call of a generic function changes its cell
(defun emacs-as-harness-try--computing (compute generic &rest arguments)
  "Call COMPUTE with GENERIC and ARGUMENTS, and keep what it computes"
  (let ((computed (apply compute generic arguments)))
    (when (fboundp 'cl--generic-name)
      (puthash computed (cl--generic-name generic) emacs-as-harness-try--computed))
    computed))

; BR-66: The user is told what an Extension redefines, Rule
; Loading, reloading, and reviewing a file of Emacs Lisp, Which functions a file redefines
(defun emacs-as-harness-try--collect ()
  "Keep which functions are changed or new since they were noted"
  (mapatoms (lambda (symbol)
              (let ((noted (gethash symbol emacs-as-harness-try--noted))
                    (cell (symbol-function symbol)))
                (when (and cell (not (car noted)))
                  (puthash symbol t emacs-as-harness-try--new))
                (when (or (and (car noted) (not (eq cell (car noted)))
                               (not (eq symbol (gethash cell emacs-as-harness-try--computed))))
                          (not (eq (get symbol 'advice--pending) (cdr noted))))
                  (puthash symbol t emacs-as-harness-try--changed))))))

; BR-66: The user is told what an Extension redefines, Rule
; Loading, reloading, and reviewing a file of Emacs Lisp, Functions redefined where the file loads libraries of its own
(defun emacs-as-harness-try--own-p (file)
  "Whether FILE is the text's, or one it can have written, and no library"
  (and file (or (equal file emacs-as-harness-try--file) (file-writable-p file))))

; BR-66: The user is told what an Extension redefines, Rule
; Loading, reloading, and reviewing a file of Emacs Lisp, A handler for load sees each file Emacs loads
(defun emacs-as-harness-try--load (operation file &rest arguments)
  "Apply OPERATION, load, to FILE and ARGUMENTS, a library's doing kept apart"
  (let ((kept-apart
         (not (or emacs-as-harness-try--loading
                  (emacs-as-harness-try--own-p
                   (locate-file file load-path (cons "" (get-load-suffixes)))))))
        (inhibit-file-name-handlers
         (cons #'emacs-as-harness-try--load
               (and (eq inhibit-file-name-operation operation) inhibit-file-name-handlers)))
        (inhibit-file-name-operation operation))
    (if (not kept-apart)
        (apply operation file arguments)
      (emacs-as-harness-try--collect)
      (let ((emacs-as-harness-try--loading t))
        (unwind-protect
            (apply operation file arguments)
          (emacs-as-harness-try--note))))))
(put 'emacs-as-harness-try--load 'operations '(load))

; BR-66: The user is told what an Extension redefines, Rule
; Loading, reloading, and reviewing a file of Emacs Lisp, Functions redefined where the file loads libraries of its own
(defun emacs-as-harness-try--after-load (function feature form)
  "Call FUNCTION with FEATURE and FORM, the library loaded first for the text's"
  (when (emacs-as-harness-try--own-p load-file-name)
    (ignore-errors (require (if (stringp feature) (intern feature) feature))))
  (funcall function feature form))

; BR-66: The user is told what an Extension redefines, Rule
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
    (setq defined (append (hash-table-keys emacs-as-harness-try--new) defined))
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

; IO-96: What the separate Emacs that tries an Extension can see, Format, Each field: harness and file, and the paragraph on the writer
; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
; Confined commands and a separate Emacs, What a text can print that a try reads
; BR-66: The user is told what an Extension redefines, Rule
; Loading, reloading, and reviewing a file of Emacs Lisp, load decodes a file by format-alist too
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
      ; ADR-27: Show the list of Conversations and other panels with ETAF, apart from the core, Consequences
      (when (locate-library "etaf")
        (require 'emacs-as-harness-list))
      ; BR-66: The user is told what an Extension redefines, Rule
      ; Loading, reloading, and reviewing a file of Emacs Lisp, Redefining a primitive has native compilation define a function of its own
      (setq native-comp-enable-subr-trampolines nil)
      (advice-add 'eval-after-load :around #'emacs-as-harness-try--after-load)
      (advice-add 'cl--generic-make-next-function :around #'emacs-as-harness-try--computing)
      (setq emacs-as-harness-try--file file)
      (emacs-as-harness-try--note)
      (push (cons "" #'emacs-as-harness-try--load) file-name-handler-alist)
      ; IO-108: Arguments and results of the Tools that change Emacs, Each field: error
      ; Confined commands and a separate Emacs, Where a batch Emacs says what failed
      (princ (concat "\n" nonce "loading\n") #'external-debugging-output)
      (condition-case signalled
          (let ((coding-system-for-read 'utf-8-unix)
                (format-alist nil))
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
