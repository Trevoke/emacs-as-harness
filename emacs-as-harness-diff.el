;;; emacs-as-harness-diff.el --- The diff of two texts -*- lexical-binding: t -*-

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

(require 'vc-git)

; ADR-16: Build the harness's own features as Extensions, Decision
; UI-149: The question before an Extension of one file is loaded, case 1 and its example
; IO-100: Arguments and results of the editing Tools, Each field: content
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Loading, reloading, and reviewing a file of Emacs Lisp, A diff of two texts where there is no diff program
; Loading, reloading, and reviewing a file of Emacs Lisp, A user's Git attributes change a diff of two files
(defun emacs-as-harness-diff (before after)
  "The lines in which AFTER differs from BEFORE, or nil where Git gives none"
  (condition-case nil
      (let ((directory (make-temp-file "emacs-as-harness-diff-" t)))
        (unwind-protect
            (with-temp-buffer
              (let ((default-directory (file-name-as-directory directory))
                    (process-environment
                     (append '("GIT_CONFIG_GLOBAL=/dev/null" "GIT_CONFIG_NOSYSTEM=1"
                               "GIT_ATTR_NOSYSTEM=1")
                             (seq-remove (lambda (entry) (string-prefix-p "GIT_" entry))
                                         process-environment)))
                    (coding-system-for-write 'utf-8-unix)
                    (coding-system-for-read 'utf-8-unix))
                (write-region before nil "a" nil 'silent)
                (write-region after nil "b" nil 'silent)
                (when (and (eql 1 (call-process
                                   vc-git-program nil '(t nil) nil
                                   "-c" "core.attributesFile=/dev/null" "diff" "--no-index"
                                   "--no-ext-diff" "--no-textconv" "--no-color" "--text" "-U3"
                                   "a" "b"))
                           (progn (goto-char (point-min))
                                  (re-search-forward "^@@" nil t)))
                  (replace-regexp-in-string
                   "^\\(@@[^@\n]*@@\\).*" "\\1"
                   (buffer-substring (line-beginning-position) (point-max))))))
          (delete-directory directory t)))
    (file-error nil)))

(provide 'emacs-as-harness-diff)
;;; emacs-as-harness-diff.el ends here
