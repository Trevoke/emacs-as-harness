;;; emacs-as-harness-try.el --- Try an Extension in a separate Emacs -*- lexical-binding: t -*-

;;; Code:

(declare-function emacs-as-harness--unicode "emacs-as-harness" (text))
(declare-function emacs-as-harness--json "emacs-as-harness" (value))

; IO-74: What the separate Emacs that tries an Extension can see, Format, Each field: harness and file, and the paragraph on the writer
; IO-73: Arguments and results of the Tools that change Emacs, Each field: error
; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
; Confined commands and a separate Emacs, What a text can print that a try reads
(defun emacs-as-harness-try ()
  "Load the file named after -l on the command line, say how it went, and end."
  (when (and noninteractive
             (equal (car command-line-args-left) "-l")
             (= (length command-line-args-left) 2))
    (external-debugging-output ?\n)
    (let ((file (nth 1 command-line-args-left))
          (nonce (read-from-minibuffer ""))
          (failure nil))
      (setq command-line-args-left nil)
      (require 'emacs-as-harness)
      (require 'emacs-as-harness-views)
      ; ADR-20: Show the list of Conversations and other panels with ETAF, apart from the core, Consequences
      (when (locate-library "etaf")
        (require 'emacs-as-harness-list))
      (condition-case signalled
          (let ((coding-system-for-read 'utf-8-unix))
            (load file nil t t))
        ((error quit)
         (setq failure (emacs-as-harness--unicode (error-message-string signalled)))))
      ; Confined commands and a separate Emacs, What a file does that a separate Emacs loads, and how each ends
      (let ((standard-output t)
            (locale-coding-system 'utf-8-unix))
        (princ (concat "\n" nonce
                       (emacs-as-harness--json
                        (list :error (or failure :null)
                              :provided (if (featurep (intern (file-name-base file))) t :false)))
                       "\n")))
      (setq kill-emacs-hook nil)
      (kill-emacs))))

(emacs-as-harness-try)

(provide 'emacs-as-harness-try)
;;; emacs-as-harness-try.el ends here
