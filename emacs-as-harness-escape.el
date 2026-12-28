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
;;; The characters that are not seen

; Showing a table or a chart in Emacs, What a large table costs to draw
(defconst emacs-as-harness-escape--common
  "\u00a1-\u00ac\u00ae-\u02ff\u0391-\u03a1\u03a3-\u03ce\u0400-\u04ff\u3041-\u3096\u30a1-\u30fa\u4e00-\u9fff\uac00-\ud7a3"
  "Ranges of common letters and signs, none of which is ever marked")

(defconst emacs-as-harness-escape--to-look-at
  (concat "\\\\?[\0-\37]\\|[^ -~" emacs-as-harness-escape--common "]")
  "What matches each character that may not be seen")

(defun emacs-as-harness-escape--unseen-p (char)
  "Whether CHAR is one that is not seen"
  (let ((category (get-char-code-property char 'general-category)))
    (or (memq category '(Cc Cf Cs Cn Zs Zl Zp))
        (memq char '(#x34f #x17b4 #x17b5))
        (and (/= char #xfe0f)
             (memq category '(Mn Lo So))
             (string-match-p "VARIATION SELECTOR\\|\\(?:FILLER\\|BLANK\\)\\'"
                             (or (get-char-code-property char 'name) ""))))))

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
   (let ((case-fold-search nil))
     (replace-regexp-in-string
      emacs-as-harness-escape--to-look-at
      (lambda (found)
        (let ((char (aref found (1- (length found)))))
          (cond ((and lines (memq char '(?\n ?\t))) found)
                ((emacs-as-harness-escape--unseen-p char)
                 (concat (and lines (substring found 0 -1)) (format "\\N{U+%04X}" char)))
                (t found))))
      text t t))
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
