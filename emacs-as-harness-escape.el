;;; emacs-as-harness-escape.el --- Escapes for what cannot be seen -*- lexical-binding: t -*-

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

; ADR-15: Use what Emacs and its packages have before writing our own, Consequences
; ADR-16: Build the harness's own features as Extensions, Decision
; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
; UL-13: Approval, definition
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; Describing the running Emacs from Emacs Lisp, What prin1 leaves that can disguise a value
; Describing the running Emacs from Emacs Lisp, Characters prin1 writes that are not seen, or are not UTF-8
; UC-64: Let a model change the running Emacs, Main success scenario step 2
; BR-28: An Approval covers one exact change, Rule
; UI-149: The question before an Extension of one file is loaded, "line breaks, spaces, and tabs are shown as they are"
(defun emacs-as-harness-escape-unseen (text &optional lines)
  "TEXT with an escape in place of each character in it that is not seen.
With LINES, line breaks and tabs stay, and a backslash before an escape."
  (replace-regexp-in-string
   "\\(.\\)?\uFE0F\\(\u20E3\\)?"
   (lambda (found)
     (let ((before (match-string 1 found)))
       (if (or (match-beginning 2)
               (and before
                    (< 127 (aref before 0))
                    (memq (get-char-code-property (aref before 0) 'general-category)
                          '(So Sm Po Pd))))
           found
         (concat before "\\N{U+FE0F}"))))
   (replace-regexp-in-string
    "\\\\?[\0-\37]\\|[^ -~]"
    (lambda (found)
      (let* ((char (aref found (1- (length found))))
             (category (get-char-code-property char 'general-category)))
        (cond ((and lines (memq char '(?\n ?\t))) found)
              ((or (memq category '(Cc Cf Cs Cn Zs Zl Zp))
                   (memq char '(#x34f #x17b4 #x17b5))
                   (and (/= char #xfe0f)
                        (memq category '(Mn Lo So))
                        (string-match-p "VARIATION SELECTOR\\|\\(?:FILLER\\|BLANK\\)\\'"
                                        (or (get-char-code-property char 'name) ""))))
               (concat (and lines (substring found 0 -1)) (format "\\N{U+%04X}" char)))
              (t found))))
    text t t)
   t t))

; UI-149: The question before an Extension of one file is loaded, "A character of the text that cannot be seen, or that turns the direction of the text, is shown as an escape"
; A text that grows, in an ordinary Emacs Buffer, A terminal draws nothing for a character of no width where composition is off
(defun emacs-as-harness-escape-widthless (text)
  "TEXT, escaped already, with an escape for each character of no width.
An emoji's variation selector, and the keycap after one, stay."
  (replace-regexp-in-string
   "\uFE0F\u20E3?\\|[^\n\t -~]"
   (lambda (found)
     (let ((char (aref found 0)))
       (if (or (= char #xfe0f) (/= (char-width char) 0))
           found
         (format "\\N{U+%04X}" char))))
   text t t))

(provide 'emacs-as-harness-escape)
;;; emacs-as-harness-escape.el ends here
