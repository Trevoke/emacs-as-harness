;;; trial.el --- Take the harness through every way the lesson can go -*- lexical-binding: t -*-

;; run.sh runs this in batch Emacsen of their own, each way in an empty user-emacs-directory.
;; It prints one line of JSON: what the harness said and asked, and what the commands did.
;; Only the user is acted out: which text the model gives, and the answer.

(require 'json)
(require 'emacs-as-harness)
(require 'emacs-as-harness-views)
(load (expand-file-name "texts.el" (file-name-directory load-file-name)) nil t)

(defvar trial-said nil "What the harness said in the echo area, newest first")
(defvar trial-questions nil "The questions the harness asked, newest first")
(defvar trial-tries 0 "How often a text was loaded in the separate Emacs")
(defvar trial-errors nil "The errors the model got, newest first")

(advice-add 'emacs-as-harness--say :before (lambda (words) (push words trial-said)))
(advice-add 'emacs-as-harness--try-extension :before (lambda (&rest _) (cl-incf trial-tries)))

(defun trial-give (text answer)
  "Have the model give TEXT, and answer the question with ANSWER, where one is asked."
  (let* ((arguments (list :name "insert-date" :text text))
         (before (emacs-as-harness--check-load arguments))
         (tried (emacs-as-harness--await
                 (lambda (give) (emacs-as-harness--try-extension "insert-date" text give)))))
    (if (stringp tried)
        (push tried trial-errors)
      (push (emacs-as-harness-views--question
             (list :operation "load_extension" :arguments arguments :before before
                   :redefines (emacs-as-harness--shown-redefines arguments tried)))
            trial-questions)
      (when answer
        (emacs-as-harness--load-extension (list :tried tried) arguments #'ignore)))))

(defun trial-again ()
  "Run the command that loads the file as it is now, and say yes."
  (cl-letf (((symbol-function 'completing-read) (lambda (&rest _) "insert-date"))
            ((symbol-function 'emacs-as-harness--ask-to-load)
             (lambda (change)
               (push (string-remove-suffix "C-c C-c load, C-c C-k refuse"
                                           (emacs-as-harness-views--question change))
                     trial-questions)
               t)))
    (emacs-as-harness-load-extension)))

(defun trial-command ()
  "What M-x insert-date does in this Emacs."
  (if (not (commandp 'insert-date)) "no match"
    (condition-case failure
        (let ((made (with-temp-buffer (call-interactively 'insert-date) (buffer-string))))
          (or (car (rassoc made (mapcar (lambda (form) (cons form (format-time-string form)))
                                        '("%Y-%m-%d" "%d.%m.%Y" "%-d %B %Y"))))
              made))
      (error (error-message-string failure)))))

(defun trial-save ()
  "Save a new file that holds hello, and give what is in the file then."
  (let ((file (make-temp-name (expand-file-name "saved" "~"))))
    (condition-case nil
        (with-current-buffer (find-file-noselect file)
          (insert "hello ")
          (call-interactively 'save-buffer))
      (error nil))
    (if (file-exists-p file)
        (with-temp-buffer (insert-file-contents file) (buffer-string))
      "nothing")))

(defun trial-report ()
  "Print how it stands in this Emacs."
  (princ (json-encode
          `((said . ,(or (car trial-said) "")) (questions . ,(vconcat (reverse trial-questions)))
            (tries . ,trial-tries) (errors . ,(vconcat (reverse trial-errors)))
            (command . ,(trial-command))
            (save . ,(if (string-suffix-p "insert-date.el" (or (symbol-file 'save-buffer 'defun) ""))
                         "the Extension's" "Emacs's"))
            (saved . ,(trial-save))
            (file . ,(let ((file (emacs-as-harness--extension-file "insert-date")))
                       (if (file-exists-p file)
                           (with-temp-buffer (insert-file-contents file) (buffer-string)) "")))
            (list . ,(let ((file (expand-file-name "emacs-as-harness/loaded-extensions" user-emacs-directory)))
                       (if (file-exists-p file)
                           (with-temp-buffer (insert-file-contents file) (buffer-string)) ""))))))
  (princ "\n"))

(defun trial-user (edited off)
  "Edit the kept file where EDITED, and turn Extensions off where OFF."
  (when edited
    (let ((file (emacs-as-harness--extension-file "insert-date")))
      (with-temp-file file
        (insert (texts-edited (with-temp-buffer (insert-file-contents file) (buffer-string)))))))
  (when off
    (emacs-as-harness-toggle-extensions)))

;; The way comes from the environment: WAY="first|next code also before answer edited off restart again"
(pcase-let ((`(,part . ,numbers) (split-string (getenv "WAY"))))
  (pcase-let ((`(,code ,also ,before ,answer ,edited ,off ,restart ,again)
               (mapcar #'string-to-number numbers)))
    (setq also (= also 1) before (= before 1))
    ;; The line in the init file. It is run at each start, so at the first too.
    (emacs-as-harness-load-extensions)
    (when (equal part "first")
      (when before
        (trial-give texts-old t)
        (setq trial-tries 0 trial-questions nil trial-said nil))
      (trial-give (texts-new code also before) (= answer 1))
      (when (= code 1)
        (trial-give (texts-new 0 also before) (= answer 1)))
      (trial-user (= edited 1) (= off 1)))
    (when (and (= again 1) (equal part (if (= restart 1) "next" "first")))
      (trial-again))
    (trial-report)))
