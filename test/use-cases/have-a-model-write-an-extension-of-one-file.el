;;; -*- lexical-binding: t -*-
; AGENTS.md, How we test, "There is one for each use case, or close to it"
; UC-112: Have a model write an Extension of one file, Main success scenario and Success guarantee
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'real-systems)

(defconst acceptance-extension "\
;;; insert-date.el --- Insert today's date -*- lexical-binding: t -*-
(defun insert-date ()
  \"Insert today's date.\"
  (interactive)
  (insert (format-time-string \"%Y-%m-%d\")))
(provide 'insert-date)
"
  "The Extension the model writes")

(defun acceptance-use-insert-date (home)
  "In notes.txt, which the user's Emacs shows, run M-x insert-date and save"
  (acceptance-press "\exinsert-date\r" "\C-x\C-s")
  ; UC-112: Have a model write an Extension of one file, Success guarantee
  (acceptance-wait
   120 "a date at the start of notes.txt on disk"
   (lambda ()
     (string-match-p "\\`[0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}Notes\n\\'"
                     (acceptance-bytes (concat home "project/notes.txt"))))))

(deftest have-a-model-write-an-extension-of-one-file ()
  (acceptance-with-user-emacs
   '("notes.txt" "Notes\n")
   (list (acceptance-model-calls "load_extension"
                                 `((name . "insert-date") (text . ,acceptance-extension)))
         (acceptance-model-says "Run it with M-x insert-date."))
   (lambda (home)
     (let ((listed (concat home ".emacs.d/emacs-as-harness/loaded-extensions"))
           (asking "asking +C-c C-c load"))
       ; UC-112: Have a model write an Extension of one file, Trigger and Main success scenario steps 1 to 3
       (acceptance-start-emacs home)
       (acceptance-press "\C-x\C-f" "notes.txt\r")
       (acceptance-see "^Notes")
       (acceptance-press "\exemacs-as-harness-start-conversation\r")
       (acceptance-see "User message")
       (acceptance-press "Give me a command that inserts today's date.\r")
       (acceptance-see "Load insert-date into this Emacs\\?")
       ; UI-149: The question before an Extension of one file is loaded, its words
       (acceptance-see (mapconcat
                        #'regexp-quote
                        (append '("Load insert-date into this Emacs?"
                                  "It can do anything Emacs can. It has 6 lines.")
                                (split-string acceptance-extension "\n" t))
                        " *\n *"))
       ; UC-112: Have a model write an Extension of one file, Trigger
       (unless (string-search "Give me a command that inserts today's date."
                              (acceptance-bytes (concat home "request.1")))
         (error "The model is not sent what the user typed"))
       ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
       (when (file-exists-p listed)
         (error "An Extension is listed before the user approved one"))
       (acceptance-see "C-c C-c go to the question")
       (acceptance-press "\C-c\C-c")
       ; UI-152: The question before the running Emacs is changed, "it goes to the first line of the question"
       (acceptance-see asking)

       ; UC-112: Have a model write an Extension of one file, Main success scenario step 4
       (acceptance-press "\C-c\C-c")
       ; UI-152: The question before the running Emacs is changed, "A key pressed before the last step was drawn is no further press"
       (let ((again (+ (float-time) 30)))
         (acceptance-wait
          120 "\"insert-date is loaded.\" on the screen"
          (lambda ()
            (let ((screen (acceptance-screen)))
              (when (and (< again (float-time)) (string-match-p asking screen))
                (setq again (+ (float-time) 30))
                (acceptance-press "\C-c\C-c"))
              ; UI-134: The reply once an Extension is loaded, or not, its words
              (string-match-p "^insert-date is loaded\\. *$" screen)))))
       (acceptance-see "Run it with M-x insert-date\\.")
       ; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
       (unless (string-search "insert-date is loaded"
                              (acceptance-bytes (concat home "request.2")))
         (error "The model is not told that insert-date is loaded"))
       ; IO-141: Canonical transcript Approval encoding, Format
       (unless (string-match-p
                "^\\*\\* Approved\n:PROPERTIES:$"
                (acceptance-bytes
                 (car (directory-files-recursively
                       (concat home ".emacs.d/emacs-as-harness/sessions/") "\\.org\\'"))))
         (error "The transcript does not keep the Approval"))

       (acceptance-press "\C-xb" "notes.txt\r")
       (acceptance-use-insert-date home)

       ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
       ; UC-112: Have a model write an Extension of one file, Main success scenario step 5
       (acceptance-write (concat home "project/") "notes.txt" "Notes\n")
       (acceptance-restart-emacs home)
       (acceptance-press "\C-x\C-f" "notes.txt\r")
       (acceptance-see "^Notes")
       (acceptance-use-insert-date home)))))
