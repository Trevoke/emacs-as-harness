;;; -*- lexical-binding: t -*-
; AGENTS.md, How we test, "There is one for each use case, or close to it"
; UC-112: Have a model write an Extension of one file, Main success scenario and Success guarantee
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'loaddefs-gen)
(require 'term)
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

(defconst acceptance-notes "Notes\n"
  "The text of notes.txt before insert-date")

(defun acceptance-screen (terminal)
  "What the terminal TERMINAL shows"
  (with-current-buffer terminal
    (save-excursion
      (goto-char term-home-marker)
      (buffer-substring-no-properties (point) (line-end-position term-height)))))

(defun acceptance-see (terminal regexp)
  "Wait until what REGEXP matches is on the screen of TERMINAL"
  (acceptance-wait 120 (format "%S on the screen" regexp)
                   (lambda () (string-match-p regexp (acceptance-screen terminal)))))

(defun acceptance-press (terminal &rest keys)
  "Press KEYS in TERMINAL"
  (process-send-string (get-buffer-process terminal) (apply #'concat keys)))

(defun acceptance-start-emacs (terminal home)
  "Start the user's Emacs in TERMINAL, in the Project of HOME, and wait for it"
  (let ((process-environment (list (concat "PATH=" (getenv "PATH"))
                                   (concat "HOME=" (directory-file-name home))
                                   (concat "TMPDIR=" home "tmp")
                                   "LANG=C.UTF-8")))
    ; Local Emacs test tool notes, A trial in a terminal can be driven by a batch Emacs with term
    (cl-letf (((symbol-function 'window-max-chars-per-line) (lambda (&rest _) 100))
              ((symbol-function 'window-text-height) (lambda (&rest _) 40))
              ((symbol-function 'window-screen-lines) (lambda () 40)))
      (with-current-buffer terminal
        (term-mode)
        (setq default-directory (concat home "project/"))
        (term-exec terminal "emacs" (expand-file-name invocation-name invocation-directory)
                   nil (list "-nw"))
        (term-char-mode)
        (setq-local locale-coding-system 'utf-8)))
    (set-process-query-on-exit-flag (get-buffer-process terminal) nil)
    (acceptance-see terminal "Welcome to GNU Emacs")))

(defun acceptance-use-insert-date (terminal home)
  "In notes.txt, which TERMINAL shows, run M-x insert-date and save"
  (acceptance-press terminal "\exinsert-date\r" "\C-x\C-s")
  ; UC-112: Have a model write an Extension of one file, Success guarantee
  (acceptance-wait
   120 "a date at the start of notes.txt on disk"
   (lambda ()
     (string-match-p (concat "\\`[0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}"
                             (regexp-quote acceptance-notes) "\\'")
                     (acceptance-bytes (concat home "project/notes.txt"))))))

(defun acceptance-end (process)
  "End PROCESS, which the test started, and wait until it is gone"
  (let ((pid (process-id process)))
    (delete-process process)
    (acceptance-wait 120 "the end of a program of the test"
                     (lambda ()
                       (member (alist-get 'state (process-attributes pid)) '(nil "Z"))))))

(defun acceptance-server (home responses)
  "Start a local server of a model that gives RESPONSES, one a request"
  (make-process
   :name "model" :noquery t
   :command (append
             (list "python3" "-I"
                   (expand-file-name "test/raw_api_server.py"
                                     (file-name-directory
                                      (locate-library "emacs-as-harness.el")))
                   (concat home "port") (concat home "request") "turns")
             (mapcar (lambda (message)
                       (json-serialize `((choices . [((message . ,message))]))))
                     responses))))

(defun acceptance-address (home)
  "Wait for the server of HOME, and give its address"
  (let ((port (concat home "port")))
    (acceptance-wait 120 "the model's server" (lambda () (file-exists-p port)))
    (format "http://127.0.0.1:%s/v1" (acceptance-bytes port))))

(defun acceptance-install (home endpoint)
  "Give HOME the harness as installed, an init file as the README gives it,
whose provider is at ENDPOINT, and a name for Git"
  (let* ((root (file-name-directory (locate-library "emacs-as-harness.el")))
         (autoloads (concat home ".emacs.d/autoloads.el"))
         (inhibit-message t))
    (make-directory (concat home ".emacs.d") t)
    (loaddefs-generate root autoloads)
    (acceptance-write
     home ".emacs.d/init.el"
     (concat ";; -*- lexical-binding: t -*-\n"
             (mapconcat (lambda (directory)
                          (format "(add-to-list 'load-path %S)\n" directory))
                        (cons root
                              (mapcar (lambda (library)
                                        (file-name-directory (locate-library library)))
                                      '("ecss" "ebox" "etaf")))
                        "")
             (format "(load %S nil t)\n" autoloads)
             "(require 'package)\n"
             "(add-to-list 'package-archives '(\"etaf\" . \"https://etaf.top/packages/\") t)\n"
             (format "(setq emacs-as-harness-provider-endpoint %S\n" endpoint)
             "      emacs-as-harness-model \"test-model\")\n"
             "(emacs-as-harness-load-extensions)\n"
             ; ADR-12: Evaluate a model's Emacs Lisp in a separate Emacs, Decision
             "(setq emacs-as-harness--try-seconds 120)\n"))
    (acceptance-write home ".gitconfig" "[user]\n\tname = t\n\temail = t@t.invalid\n")))

(deftest have-a-model-write-an-extension-of-one-file ()
  (let* ((home (file-name-as-directory (make-temp-file "acceptance-extension-" t)))
         (listed (concat home ".emacs.d/emacs-as-harness/loaded-extensions"))
         (server nil)
         (terminal nil)
         (acceptance-step 0))
    (unwind-protect
        (condition-case failure
            (progn
              (make-directory (concat home "tmp"))
              (acceptance-write home "project/notes.txt" acceptance-notes)
              (acceptance-git (concat home "project/") "init" "-q")
              (setq server
                    (acceptance-server
                     home
                     (list `((role . "assistant")
                             (content . :null)
                             (tool_calls
                              . [((id . "call-1")
                                  (type . "function")
                                  (function
                                   . ((name . "load_extension")
                                      (arguments
                                       . ,(json-serialize
                                           `((name . "insert-date")
                                             (text . ,acceptance-extension)))))))]))
                           '((role . "assistant")
                             (content . "Run it with M-x insert-date.")))))
              (acceptance-install home (acceptance-address home))

              ; UC-112: Have a model write an Extension of one file, Trigger and Main success scenario steps 1 to 3
              (setq acceptance-step 1
                    terminal (generate-new-buffer "terminal"))
              (acceptance-start-emacs terminal home)
              (acceptance-press terminal "\C-x\C-f" "notes.txt\r")
              (acceptance-see terminal "Notes")
              (acceptance-press terminal "\exemacs-as-harness-start-conversation\r")
              (acceptance-see terminal "User message")
              (acceptance-press terminal "Give me a command that inserts today's date.\r")
              (acceptance-see terminal "Load insert-date into this Emacs?")

              (setq acceptance-step 2)
              ; UI-149: The question before an Extension of one file is loaded, its words
              (let ((words (mapconcat
                            #'regexp-quote
                            (append '("Load insert-date into this Emacs?"
                                      "It can do anything Emacs can. It has 6 lines.")
                                    (split-string acceptance-extension "\n" t))
                            " *\n *")))
                (acceptance-see terminal words))
              ; BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Rule
              (when (file-exists-p listed)
                (error "%d: an Extension is listed before the user approved one"
                       acceptance-step))

              (setq acceptance-step 3)
              (acceptance-see terminal "C-c C-c go to the question")
              (acceptance-press terminal "\C-c\C-c")
              ; UI-152: The question before the running Emacs is changed, "it goes to the first line of the question"
              (acceptance-see terminal "asking +C-c C-c load")

              ; UC-112: Have a model write an Extension of one file, Main success scenario step 4
              (setq acceptance-step 4)
              ; UI-152: The question before the running Emacs is changed, "A key pressed before the last step was drawn is no further press"
              (let ((next 0))
                (acceptance-wait
                 120 "\"insert-date is loaded.\" on the screen"
                 (lambda ()
                   (let ((screen (acceptance-screen terminal)))
                     (when (and (< next (float-time))
                                (string-match-p "asking +C-c C-c load" screen))
                       (setq next (1+ (float-time)))
                       (acceptance-press terminal "\C-c\C-c"))
                     ; UI-134: The reply once an Extension is loaded, or not, its words
                     (string-match-p "^insert-date is loaded\\. *$" screen)))))
              (acceptance-see terminal "Run it with M-x insert-date\\.")
              (acceptance-wait
               120 "the second request to the model"
               (lambda () (file-exists-p (concat home "request.2"))))
              ; IO-108: Arguments and results of the Tools that change Emacs, Each field: content
              (unless (string-search "insert-date is loaded"
                                     (acceptance-bytes (concat home "request.2")))
                (error "%d: the model is not told that insert-date is loaded"
                       acceptance-step))

              (setq acceptance-step 5)
              (acceptance-press terminal "\C-xb" "notes.txt\r")
              (acceptance-use-insert-date terminal home)

              ; IO-98: Which Extensions are loaded when Emacs starts, Each field: line
              ; UC-112: Have a model write an Extension of one file, Main success scenario step 5
              (setq acceptance-step 6)
              (acceptance-press terminal "\C-x\C-c")
              (let ((process (get-buffer-process terminal)))
                (acceptance-wait 120 "the end of the first Emacs"
                                 (lambda () (not (process-live-p process)))))
              (kill-buffer terminal)
              (acceptance-write home "project/notes.txt" acceptance-notes)
              (setq terminal (generate-new-buffer "terminal"))
              (acceptance-start-emacs terminal home)
              (acceptance-press terminal "\C-x\C-f" "notes.txt\r")
              (acceptance-see terminal "Notes")
              (acceptance-use-insert-date terminal home))
          (error (error "%s\nThe screen:\n%s" (error-message-string failure)
                        (if terminal (acceptance-screen terminal) "no Emacs yet"))))
      (when terminal
        (when-let* ((process (get-buffer-process terminal)))
          (acceptance-end process))
        (kill-buffer terminal))
      (when server
        (acceptance-end server))
      (delete-directory home t))))
