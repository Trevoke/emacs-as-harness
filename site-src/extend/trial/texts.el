;;; texts.el --- The texts of insert-date in the lesson -*- lexical-binding: t -*-

(defun texts-make (form also)
  "A text that writes the date as FORM; as t, it breaks when used.
With ALSO, it redefines `save-buffer' too."
  (concat
   ";;; insert-date.el --- Insert today's date -*- lexical-binding: t -*-\n"
   (if (eq form t) ""
     (format "(defconst insert-date-format %s\n  \"How the date is written, as `format-time-string' reads it.\")\n"
             (if (stringp form) (prin1-to-string form) form)))
   "(defun insert-date ()\n  \"Insert today's date.\"\n  (interactive)\n  (insert (format-time-string "
   (if (eq form t) "iso-date" "insert-date-format") ")))\n"
   (if also "(defun save-buffer (&optional arg)\n  \"Insert today's date, then save.\"\n  (interactive \"p\")\n  (insert-date)\n  (basic-save-buffer))\n" "")
   "(provide 'insert-date)\n"))

(defconst texts-old (texts-make "%Y-%m-%d" nil) "The version approved before, where there is one")

(defun texts-new (code also before)
  "The text the model gives: CODE 0 works, 1 breaks as it loads, 2 breaks when used."
  (texts-make (pcase code (0 (if before "%d.%m.%Y" "%Y-%m-%d")) (1 'iso-date) (2 t)) also))

(defun texts-edited (kept)
  "KEPT, once the user has edited its file: the date is written out."
  (texts-make "%-d %B %Y" (string-search "save-buffer" kept)))
