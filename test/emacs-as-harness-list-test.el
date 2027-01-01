;;; -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'e-unit)
(require 'test-home)
(require 'doubles)
(require 'emacs-as-harness)

; ADR-31: Show the list of Conversations and other panels with ETAF, apart from the core, Consequences
(if (not (locate-library "etaf"))
    (message "Skipped emacs-as-harness-list-test.el: ETAF is not on the load path")

  (require 'emacs-as-harness-list)
  (require 'emacs-as-harness-fork)
  (require 'emacs-as-harness-review)

  ; ADR-31: Show the list of Conversations and other panels with ETAF, apart from the core, Consequences
  (remove-hook 'emacs-as-harness-event-functions #'emacs-as-harness-list--follow)
  ; ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Consequences
  (remove-hook 'emacs-as-harness-event-functions #'emacs-as-harness-views--follow)

  ; UC-114: Install the harness, Success guarantee
  ; Emacs packages, package--compile binds load-path
  (deftest list-loads-where-etaf-s-own-folder-left-the-load-path ()
    (let* ((own (expand-file-name "lisp" (file-name-directory (locate-library "etaf"))))
           (load-path (seq-remove (lambda (folder) (equal folder own)) load-path))
           (emacs-as-harness-event-functions emacs-as-harness-event-functions))
      (load "emacs-as-harness-list" nil t)
      ; UC-114: Install the harness, Success guarantee
      (assert-equal t (and (member own load-path) t)
                    "loading the list puts ETAF's own folder on the load path")))

  (defun list-test--call (function)
    "Call FUNCTION with what starts a Conversation, the list alone following.
What starts one takes a Project's directory, below a directory of the test's own,
and a first message.  It returns the arguments of the request, which is kept and
not sent."
    (let* ((top (file-name-as-directory (make-temp-file "list-" t)))
           (emacs-as-harness-session-root (file-name-as-directory
                                           (expand-file-name "sessions" top)))
           (emacs-as-harness-model "test-model")
           (emacs-as-harness--conversations nil)
           (emacs-as-harness--requests nil)
           (emacs-as-harness--context-lengths nil)
           (emacs-as-harness-list--rows nil)
           (emacs-as-harness-views--views nil)
           (emacs-as-harness-event-functions (list #'emacs-as-harness-list--follow))
           (request nil)
           (root nil)
           (message nil)
           (buffers (buffer-list)))
      (unwind-protect
          (save-window-excursion
            (delete-other-windows)
            (cl-letf (((symbol-function 'emacs-as-harness--project-root)
                       (lambda () root))
                      ((symbol-function 'emacs-as-harness--raw-api-request)
                       (lambda (&rest arguments) (setq request arguments) #'ignore))
                      ((symbol-function 'read-string)
                       (lambda (&rest _) message))
                      ((symbol-function 'emacs-as-harness--say) #'ignore))
              (funcall function
                       (lambda (project first)
                         (setq root (file-name-as-directory
                                     (expand-file-name project top))
                               message first)
                         (make-directory root t)
                         (call-interactively 'emacs-as-harness-start-conversation)
                         request))))
        ; UC-110: Get the model's answer in a Conversation, Extension 1b
        (let ((emacs-as-harness-event-functions nil))
          (dolist (entry emacs-as-harness--conversations)
            (emacs-as-harness--stop (cdr entry))))
        (dolist (buffer (seq-difference (buffer-list) buffers))
          (when (buffer-live-p buffer)
            ; UI-73: The question before a message not sent is lost
            (with-current-buffer buffer
              (setq kill-buffer-query-functions nil))
            (kill-buffer buffer)))
        (delete-directory top t))))

  (defun list-test--says ()
    "What the list says: each Project's name, with its status and message lines."
    (mapcar (lambda (project)
              (cons (nth 1 project)
                    (mapcar (lambda (row) (list (nth 0 row) (nth 2 row) (nth 3 row)))
                            (nthcdr 2 project))))
            (emacs-as-harness-list--projects)))

  ; UI-178: The list of Conversations, its words
  (deftest list-says-two-projects-of-one-name-apart ()
    (list-test--call
     (lambda (start)
       (funcall start "a/project" "First")
       (funcall start "b/project" "Second")
       (pcase-let ((`(,second ,first) (emacs-as-harness-conversations)))
         ; UI-178: The list of Conversations, its words
         (assert-equal `(("project" (,second running "Second"))
                         ("project" (,first running "First")))
                       (list-test--says)
                       "two Projects whose directories have one name stay two")))))

  (defun list-test--lines ()
    "The lines of the list, without the blanks at their ends."
    (let ((buffer (seq-find #'etaf-runtime-for-buffer (buffer-list))))
      (and buffer
           (with-current-buffer buffer
             (mapcar #'string-trim-right
                     (split-string (string-trim-right
                                    (buffer-substring-no-properties
                                     (point-min) (point-max)))
                                   "\n"))))))

  ; UI-178: The list of Conversations, case 1 and its second example
  (deftest list-shows-that-there-are-none ()
    (list-test--call
     (lambda (_)
       (call-interactively 'emacs-as-harness-list-conversations)
       ; UI-178: The list of Conversations, case 1 and its second example
       (assert-equal '("No Conversations yet.") (list-test--lines)
                     "no Conversation was opened"))))

  ; UI-178: The list of Conversations, its words and first example
  ; SG-3: Colours of the list of Conversations, Recommended: a fork and the bar in a terminal
  ; UC-108: Follow several Conversations at once, Main success scenario step 1
  (deftest list-shows-each-conversation-under-its-project ()
    (list-test--call
     (lambda (start)
       (funcall (nth 2 (funcall start "e-unit.el" "\nInspect this project\nand say why"))
                "no model")
       (funcall (nth 1 (funcall start "emacs-as-harness" "Where is the session root set?"))
                "Done" nil)
       (funcall start "emacs-as-harness" "Why does C-c c differ in this buffer?")
       (let ((source (car (emacs-as-harness-conversations))))
         (funcall (nth 1 (funcall start "emacs-as-harness"
                                  "Why does C-c c differ in this buffer?"))
                  "Done" nil)
         ; IO-27: Canonical transcript fork encoding, the paragraph on the writer
         (setf (emacs-as-harness--conversation-fork
                (cdar emacs-as-harness--conversations))
               (cons source 1)))
       (call-interactively 'emacs-as-harness-list-conversations)
       ; UI-178: The list of Conversations, its words and first example
       (assert-equal '("emacs-as-harness"
                       "│ running  Why does C-c c differ in this buffer?"
                       "│   waiting  Why does C-c c differ in this buffer?"
                       "│ waiting  Where is the session root set?"
                       ""
                       "e-unit.el"
                       "│ failed   Inspect this project")
                     (list-test--lines)
                     "the record's first example"))))

  (defun list-test--faces (position)
    "The faces and face attributes at POSITION."
    (flatten-tree (get-text-property position 'face)))

  ; SG-3: Colours of the list of Conversations, its words
  ; SG-2: Colours of the view of a Conversation, Recommended: the status
  (deftest list-gives-each-status-its-colours ()
    (list-test--call
     (lambda (start)
       (dolist (status '(waiting failed asking running))
         (funcall start "project" (symbol-name status))
         (setf (emacs-as-harness--conversation-status
                (cdar emacs-as-harness--conversations))
               status))
       (let ((foreground (symbol-function 'face-foreground))
             (background (symbol-function 'face-background))
             (rows nil))
         (cl-letf (((symbol-function 'face-foreground)
                    (lambda (face &rest more)
                      (or (cdr (assq face '((success . "#00aa01") (warning . "#aa8802")
                                            (error . "#cc0003") (shadow . "#777704"))))
                          (apply foreground face more))))
                   ((symbol-function 'face-background)
                    (lambda (face &rest more)
                      (if (eq face 'emacs-as-harness-question)
                          "#332205"
                        (apply background face more)))))
           (call-interactively 'emacs-as-harness-list-conversations))
         (goto-char (point-min))
         (while (= 0 (forward-line 1))
           (unless (eobp)
             (let ((bar (list-test--faces (point)))
                   (all nil))
               (cl-loop for position from (point) below (line-end-position)
                        do (setq all (append (list-test--faces position) all)))
               (re-search-forward "\\(running\\|asking\\|failed\\|waiting\\)"
                                  (line-end-position))
               (push (list (match-string-no-properties 0)
                           (seq-find (lambda (face) (memq face '(success warning error shadow)))
                                     (list-test--faces (match-beginning 0)))
                           (cadr (memq :foreground bar))
                           (cl-loop for position from (1+ (point))
                                    below (line-end-position)
                                    for faces = (list-test--faces position)
                                    count (and (member "#332205" faces) (not (memq (quote default) faces))) into over
                                    count t into all-of-them
                                    finally return (cond ((= over 0) nil)
                                                         ((= over all-of-them) t)
                                                         (t (- all-of-them over)))))
                     rows)
               (beginning-of-line))))
         (assert-equal '(("running" success "#00aa01" nil)
                         ("asking" warning "#aa8802" t)
                         ("failed" error "#cc0003" nil)
                         ("waiting" shadow "#777704" nil))
                       (nreverse rows))))))

  (defun list-test--open (start conversations)
    "Open CONVERSATIONS with START, each (MESSAGE SOURCE), the newest first.
SOURCE is the message of the one it is forked from, another string for one that
is not open, or nil.  Return each message with its session_id."
    (let ((ids (mapcar (pcase-lambda (`(,message ,_))
                         (funcall start "project" message)
                         (cons message (car (emacs-as-harness-conversations))))
                       (reverse conversations))))
      (pcase-dolist (`(,message ,source) conversations)
        (when source
          ; IO-27: Canonical transcript fork encoding, the paragraph on the writer
          (setf (emacs-as-harness--conversation-fork
                 (cdr (assoc (cdr (assoc message ids))
                             emacs-as-harness--conversations)))
                (cons (or (cdr (assoc source ids)) source) 1))))
      ids))

  ; UI-178: The list of Conversations, "A fork is listed under its source, indented, where the source is listed too"
  (deftest list-puts-each-fork-under-its-source ()
    (pcase-dolist
        (`(,name ,conversations ,lines)
         '(("no fork"
            (("B" nil) ("A" nil))
            ("│ running  B" "│ running  A"))
           ("a fork, and one newer than both"
            (("C" nil) ("F" "A") ("A" nil))
            ("│ running  C" "│ running  A" "│   running  F"))
           ("two forks of one source"
            (("F2" "A") ("B" nil) ("F1" "A") ("A" nil))
            ("│ running  B" "│ running  A" "│   running  F2" "│   running  F1"))
           ("a fork of a fork"
            (("G" "F") ("F" "A") ("A" nil))
            ("│ running  A" "│   running  F" "│     running  G"))
           ("a fork whose source is not open"
            (("B" nil) ("F" "gone") ("A" nil))
            ("│ running  B" "│ running  F" "│ running  A"))
           ("and one with a fork of its own"
            (("B" nil) ("G" "F") ("C" nil) ("F" "gone"))
            ("│ running  B" "│ running  C" "│ running  F" "│   running  G"))))
      (list-test--call
       (lambda (start)
         (list-test--open start conversations)
         (call-interactively 'emacs-as-harness-list-conversations)
         ; UI-178: The list of Conversations, its words and first example
         (assert-equal (cons "project" lines) (list-test--lines) name)))))

  ; UI-178: The list of Conversations, "A fork is listed under its source, indented, where the source is listed too" and "each opened by RET"
  (deftest list-keeps-point-on-a-fork-as-its-source-comes-above-it ()
    (list-test--call
     (lambda (start)
       (let* ((ids (list-test--open start '(("G" "F") ("A" nil) ("F" "A"))))
              (fork (cdr (assoc "G" ids)))
              (source (assoc (cdr (assoc "F" ids))
                             emacs-as-harness--conversations)))
         (setq emacs-as-harness--conversations
               (delq source emacs-as-harness--conversations))
         (call-interactively 'emacs-as-harness-list-conversations)
         (goto-char (point-min))
         (search-forward "G")
         ; UI-178: The list of Conversations, its words
         (assert-equal (list '("project" "│ running  G" "│ running  A") fork)
                       (list (list-test--lines)
                             (emacs-as-harness-list-session-id-at-point))
                       "where its source is not open")
         ; IO-153: What an Extension can do with a Conversation, the paragraph after the fields
         (push source emacs-as-harness--conversations)
         (emacs-as-harness-list--follow
          (list :type 'resumed :session-id (car source)))
         ; UI-178: The list of Conversations, "A fork is listed under its source, indented, where the source is listed too"
         (assert-equal (list '("project" "│ running  A" "│   running  F"
                               "│     running  G")
                             fork)
                       (list (list-test--lines)
                             (emacs-as-harness-list-session-id-at-point))
                       "once its source is resumed")))))


  ; UI-178: The list of Conversations, "grouped under the name of their [[UL-22][Project]]'s root directory"
  (deftest list-groups-a-project-reached-by-a-symbolic-link-as-one ()
    (list-test--call
     (lambda (start)
       (funcall start "real" "First")
       (make-symbolic-link "real" (expand-file-name
                                   "../link"
                                   (plist-get (emacs-as-harness-conversation
                                               (car (emacs-as-harness-conversations)))
                                              :root)))
       (funcall start "link" "Second")
       (call-interactively 'emacs-as-harness-list-conversations)
       ; UI-178: The list of Conversations, "grouped under the name of their [[UL-22][Project]]'s root directory"
       (assert-equal '("link" "│ running  Second" "│ running  First")
                     (list-test--lines)
                     "one Project, under the name its newest Conversation reached it by"))))

  ; BR-51: Nothing goes to another machine without the user's agreement, Rule
  (deftest list-follows-no-link-of-a-remote-root ()
    (list-test--call
     (lambda (start)
       (funcall start "project" "First")
       (setf (emacs-as-harness--conversation-root
              (cdar emacs-as-harness--conversations))
             "/ssh:nowhere.invalid:/project/")
       (let ((followed nil)
             (truename (symbol-function 'file-truename)))
         (cl-letf (((symbol-function 'file-truename)
                    (lambda (file &rest more)
                      (push file followed)
                      (apply truename file more))))
           (emacs-as-harness-list--projects))
         ; BR-51: Nothing goes to another machine without the user's agreement, Rule
         (assert-equal nil (seq-filter #'file-remote-p followed)
                       "no remote directory is looked up")))))

  ; UI-173: The view of one Conversation, "opening the view asks another machine for nothing"
  ; IO-153: What an Extension can do with a Conversation, Each field: root
  (deftest list-asks-another-machine-nothing ()
    (require 'tramp-sh)
    (let ((tramp-methods
           (cons '("madeup" (tramp-login-program "made-up-login")
                   (tramp-login-args (("%h"))) (tramp-remote-shell "/bin/sh"))
                 tramp-methods))
          (root "/madeup:elsewhere.invalid:~/away/")
          (asked 0))
      (with-fake tramp-maybe-open-connection
          (lambda (&rest _)
            (setq asked (1+ asked))
            (signal 'file-error '("No connection is made in a test")))
        (list-test--call
         (lambda (start)
           (funcall start "project" "First")
           (let ((conversation (cdar emacs-as-harness--conversations)))
             (setf (emacs-as-harness--conversation-root conversation) root)
             (call-interactively 'emacs-as-harness-list-conversations)
             (emacs-as-harness--tell conversation 'message)
             (assert-equal '("away" "│ running  First") (list-test--lines))
             (goto-char (point-min))
             (search-forward "First")
             (run-hooks 'post-command-hook)
             (assert-equal root default-directory "the list")
             (call-interactively 'emacs-as-harness-list-open)
             (assert-equal root default-directory "the view")
             (assert-equal 0 asked "no connection is asked for"))
           (with-temp-buffer
             (funcall start "second" "Second"))
           (with-current-buffer (generate-new-buffer "away-file")
             (setq buffer-file-name (concat root "a.el")
                   default-directory root)
             (call-interactively 'emacs-as-harness-list-conversations))
           (set-buffer emacs-as-harness-list--buffer)
           (goto-char (point-min))
           (search-forward "away")
           (forward-line -1)
           (emacs-as-harness--tell (cdr (cadr emacs-as-harness--conversations)) 'message)
           (run-hooks 'post-command-hook)
           ; UI-178: The list of Conversations, "asks another machine for nothing"
           (assert-equal (list "" root 0)
                         (list (list-test--line) default-directory asked)
                         "on no line, the directory of the Buffer the list was opened from")
           (with-current-buffer "away-file"
             (setq buffer-file-name nil)))))))

  ; UI-178: The list of Conversations, "grouped under the name of their [[UL-22][Project]]'s root directory"
  ; UI-173: The view of one Conversation, "opening the view asks another machine for nothing"
  ; IO-147: Canonical Org transcript encoding, Each section: PROJECT
  (deftest list-says-a-remote-project-once ()
    (list-test--call
     (lambda (_)
       (let* ((expanded 0)
              (file-name-handler-alist file-name-handler-alist))
         ; Test doubles in Emacs Lisp, The doubles, tried on the suite
         (push (cons "\\`/eahfar:"
               (lambda (operation &rest arguments)
                 (let ((file-name-handler-alist nil))
                   (pcase operation
                     ('file-remote-p "/eahfar:h:")
                     ('expand-file-name
                      (let ((name (apply operation arguments)))
                        (if (not (string-search ":~" name))
                            name
                          (setq expanded (1+ expanded))
                          (string-replace ":~" ":/home/u" name))))
                     (_ (apply operation arguments))))))
               file-name-handler-alist)
         (cl-letf (((symbol-function 'emacs-as-harness--project-root)
                    (lambda () "/eahfar:h:~/p/"))
                   ((symbol-function 'read-string) (lambda (&rest _) "First")))
           (call-interactively 'emacs-as-harness-start-conversation)
           (let ((id (car (emacs-as-harness-conversations))))
             (emacs-as-harness--stop (cdr (assoc id emacs-as-harness--conversations)))
             (setq emacs-as-harness--conversations nil)
             (emacs-as-harness--resume (emacs-as-harness--transcript-path id)
                                       (emacs-as-harness--default-provider)))
           (call-interactively 'emacs-as-harness-start-conversation))
         (setq expanded 0)
         (call-interactively 'emacs-as-harness-list-conversations)
         (assert-equal '("/eahfar:h:/home/u/p/" "/eahfar:h:/home/u/p/")
                       (mapcar (lambda (id)
                                 (plist-get (emacs-as-harness-conversation id) :root))
                               (emacs-as-harness-conversations))
                       "started or resumed, the root its transcript has")
         (assert-equal 1 (seq-count (lambda (line) (equal line "p")) (list-test--lines))
                       "one Project, once")
         (assert-equal 0 expanded "the machine is not asked where its home is")))))

  ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
  (deftest list-is-kept-up-to-date-under-another-name ()
    (list-test--call
     (lambda (start)
       (call-interactively 'emacs-as-harness-list-conversations)
       (let ((list (current-buffer)))
         (rename-buffer "renamed" t)
         (funcall start "project" "First")
         ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
         (assert-equal '("project" "│ running  First") (list-test--lines)
                       "a Conversation started since it was renamed")
         (call-interactively 'emacs-as-harness-list-conversations)
         ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
         (assert-equal (list list nil)
                       (list (current-buffer) (get-buffer "*Conversations*"))
                       "the command shows it, and makes no second list")))))

  ; UI-178: The list of Conversations, "a line longer than the window is wide is cut at the window's width, also where that changes, and ends in '…'"
  (deftest list-cuts-a-long-line-at-the-width-of-its-narrowest-window ()
    (list-test--call
     (lambda (start)
       (funcall start "project" (apply #'concat (make-list 100 "日本語")))
       (funcall start "project" (make-string 300 ?x))
       (call-interactively 'emacs-as-harness-list-conversations)
       (let ((list (current-buffer))
             (first (selected-window)))
         (cl-flet ((cut (width)
                     (ebox--window-size-change-sync-frame (selected-frame))
                     (run-hook-with-args 'window-buffer-change-functions
                                         (selected-frame))
                     (mapcar (lambda (line)
                               (list (string-suffix-p "…" line)
                                     (< (- width 8) (string-width line) width)))
                             (cdr (list-test--lines)))))
           (goto-char (point-min))
           (forward-line 2)
           (assert-equal '((t t) (t t)) (cut (window-body-width))
                         "one line each, up to the window's edge")
           (let ((second (split-window first 50 t)))
             (set-window-buffer second (get-buffer-create "*beside*"))
             (assert-equal '((t t) (t t)) (cut (window-body-width first))
                           "the window made narrower")
             (set-window-buffer second list)
             (assert-equal '((t t) (t t)) (cut (window-body-width second))
                           "in two windows, at the narrower one's width")
             (assert-equal nil (seq-filter
                                (lambda (line)
                                  (>= (string-pixel-width line)
                                      (window-body-width second t)))
                                (split-string (buffer-string) "\n"))
                           "no row, blanks and all, reaches the narrower one's edge")
             (assert-equal 3 (line-number-at-pos)
                           "point stays on its line"))
           (kill-buffer "*beside*"))))))

  ; UI-178: The list of Conversations, "is cut at the window's width, also where that changes, and ends in '…'"
  ; ETAF, a text application framework for Emacs, Text cut by pixels before ETAF has it
  (deftest list-cuts-a-long-line-while-the-user-is-in-a-narrower-window ()
    (list-test--call
     (lambda (start)
       (let ((request (funcall start "project" (make-string 300 ?x))))
         (call-interactively 'emacs-as-harness-list-conversations)
         (let ((other (split-window (selected-window) 60 t)))
           (select-window other)
           (switch-to-buffer (get-buffer-create "*beside*"))
           ; The narrowest window of the list is the wider of the two
           (funcall (nth 1 request) "Done" nil)
           (let ((line (cadr (list-test--lines))))
             (assert-equal '(t t)
                           (list (string-suffix-p "…" line)
                                 (> (string-width line) 50))
                           line)))
         (kill-buffer "*beside*")))))

  ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
  ; ETAF, a text application framework for Emacs, Text cut by pixels before ETAF has it
  (deftest list-leaves-the-user-s-window-scrolled-sideways ()
    (list-test--call
     (lambda (start)
       (let ((request (funcall start "project" (make-string 300 ?x))))
         (call-interactively 'emacs-as-harness-list-conversations)
         (switch-to-buffer (get-buffer-create "*beside*"))
         (setq truncate-lines t)
         (insert (make-string 300 ?y))
         (backward-char 100)
         (set-window-hscroll (selected-window) 40)
         (funcall (nth 1 request) "Done" nil)
         (assert-equal 40 (window-hscroll))
         (kill-buffer "*beside*")))))

  ; UI-178: The list of Conversations, "a line longer than the window is wide is cut at the window's width, also where that changes, and ends in '…'"
  (deftest list-cuts-a-line-with-tabs-as-any-other ()
    (list-test--call
     (lambda (start)
       (funcall start "project" (concat "a" (make-string 40 ?\t) "b"))
       (call-interactively 'emacs-as-harness-list-conversations)
       (let ((line (cadr (list-test--lines))))
         (assert-equal '(nil nil) (list (string-search "\t" line)
                                        (string-suffix-p "…" line))
                       "a space for each tab, and no more is cut")
         (assert-equal "b" (substring line -1) line))
       (funcall start "project" (concat (make-string 1 ?a)
                                        (apply #'concat (make-list 100 "\tb"))))
       (let ((line (cadr (list-test--lines))))
         (assert-equal '(nil t) (list (string-search "\t" line)
                                      (string-suffix-p "…" line))
                       line)))))

  ; UI-178: The list of Conversations, "also where that changes"
  ; ETAF, a text application framework for Emacs, A view is drawn again to the width its window has
  (deftest list-cuts-each-line-once-for-a-new-width ()
    (list-test--call
     (lambda (start)
       (funcall start "project" "Inspect this project")
       (funcall start "project" "Inspect the parser")
       (call-interactively 'emacs-as-harness-list-conversations)
       (let ((cuts 0))
         (cl-letf* ((shortened (symbol-function 'emacs-as-harness-list--shortened))
                    ((symbol-function 'emacs-as-harness-list--shortened)
                     (lambda (&rest arguments)
                       (setq cuts (1+ cuts))
                       (apply shortened arguments))))
           (split-window (selected-window) 40 t)
           (ebox--window-size-change-sync-frame (selected-frame))
           (run-hook-with-args 'window-buffer-change-functions (selected-frame)))
         (assert-equal 3 cuts "the Project's name and two lines")))))

  ; UI-178: The list of Conversations, "also where that changes"
  (deftest list-is-cut-anew-once-a-frame-is-deleted ()
    (list-test--call
     (lambda (start)
       (funcall start "project" (make-string 300 ?x))
       (call-interactively 'emacs-as-harness-list-conversations)
       (let ((width (lambda () (string-width (cadr (list-test--lines)))))
             (before nil))
         (setq before (funcall width))
         ; The narrower window of a split stands for that of another frame,
         ; which a test in batch cannot make
         (let ((narrow (split-window (selected-window) 30 t)))
           (run-hook-with-args 'window-buffer-change-functions (selected-frame))
           (assert-equal t (< (funcall width) 30))
           (delete-window narrow))
         (run-hook-with-args 'after-delete-frame-functions (selected-frame))
         (assert-equal before (funcall width))))))

  ; SG-3: Colours of the list of Conversations, Recommended: the name of a Project
  (deftest list-shows-a-project-s-name-in-bold ()
    (list-test--call
     (lambda (start)
       (funcall start "project" "Inspect")
       (call-interactively 'emacs-as-harness-list-conversations)
       (goto-char (point-min))
       (assert-equal (make-list (length "project") t)
                     (cl-loop for position from (point) repeat (length "project")
                              collect (and (memq 'bold (list-test--faces position)) t))))))

  ; SG-3: Colours of the list of Conversations, Recommended: the bar
  (deftest list-leaves-room-beside-the-bar ()
    (list-test--call
     (lambda (start)
       (funcall start "project" "Inspect")
       (call-interactively 'emacs-as-harness-list-conversations)
       (assert-equal "│ running  Inspect" (cadr (list-test--lines))
                     "a terminal: one column, with one free")
       (cl-letf (((symbol-function 'display-graphic-p) (lambda (&rest _) t)))
         (assert-equal '((px 4) (px 6))
                       (list (car (emacs-as-harness-list--bar 'waiting))
                             (emacs-as-harness-list--padding))
                       "a graphical frame: 4 pixels, with 6 free")))))

  ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
  ; UC-108: Follow several Conversations at once, Main success scenario step 1
  (deftest list-is-one-however-often-it-is-asked-for ()
    (list-test--call
     (lambda (start)
       (let ((request (funcall start "project" "Inspect this project")))
         (call-interactively 'emacs-as-harness-list-conversations)
         (let ((list (current-buffer))
               (buffers (length (buffer-list)))
               (runtime (etaf-runtime-for-buffer (current-buffer))))
           (delete-other-windows)
           (switch-to-buffer (get-buffer-create " *list-other*"))
           (call-interactively 'emacs-as-harness-list-conversations)
           ; UI-178: The list of Conversations, "when the user runs the command emacs-as-harness-list-conversations"
           (assert-equal (list t t (1+ buffers))
                         (list (eq list (current-buffer))
                               (eq runtime (etaf-runtime-for-buffer list))
                               (length (buffer-list)))
                         "the list there is is shown, and no other is made")
           (kill-buffer list)
           (let ((emacs-as-harness-event-functions nil))
             (funcall (nth 1 request) "Done" nil))
           (call-interactively 'emacs-as-harness-list-conversations)
           ; UI-178: The list of Conversations, its words
           (assert-equal '("project" "│ waiting  Inspect this project")
                         (list-test--lines)
                         "a list made anew shows how each Conversation stands now"))))))

  ; UC-108: Follow several Conversations at once, Main success scenario step 1
  ; IO-133: The events an Extension can follow, Each field: type and session-id
  (deftest list-takes-up-a-conversation-that-starts ()
    (list-test--call
     (lambda (start)
       (call-interactively 'emacs-as-harness-list-conversations)
       (funcall start "e-unit.el" "Inspect this project")
       ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
       (assert-equal '("e-unit.el" "│ running  Inspect this project")
                     (list-test--lines)
                     "the first, in a list that was empty")
       (funcall start "emacs-as-harness" "Where is the session root set?")
       ; UI-178: The list of Conversations, "the newest first"
       (assert-equal '("emacs-as-harness"
                       "│ running  Where is the session root set?"
                       ""
                       "e-unit.el"
                       "│ running  Inspect this project")
                     (list-test--lines)
                     "one of another Project, the newest, above"))))

  ; UC-108: Follow several Conversations at once, Main success scenario step 1
  ; DD-25: Conversation status
  (deftest list-follows-each-status ()
    (list-test--call
     (lambda (start)
       (call-interactively 'emacs-as-harness-list-conversations)
       (let ((first (funcall start "project" "First"))
             (second (funcall start "project" "Second")))
         (funcall (nth 3 first) 'asking)
         ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
         (assert-equal '("project" "│ running  Second" "│ asking   First")
                       (list-test--lines)
                       "asking")
         (funcall (nth 3 first) 'running)
         (funcall (nth 1 first) "Done" nil)
         ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
         (assert-equal '("project" "│ running  Second" "│ waiting  First")
                       (list-test--lines)
                       "waiting")
         (funcall (nth 2 second) "no model")
         ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
         (assert-equal '("project" "│ failed   Second" "│ waiting  First")
                       (list-test--lines)
                       "failed")))))

  ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
  ; ETAF, a text application framework for Emacs, A view of messages follows its newest text, and stays where the user scrolled
  (deftest list-is-up-to-date-once-shown-again ()
    (list-test--call
     (lambda (start)
       (let ((request (funcall start "project" "Inspect this project")))
         (call-interactively 'emacs-as-harness-list-conversations)
         (let ((list (current-buffer)))
           (delete-other-windows)
           (switch-to-buffer (get-buffer-create " *list-other*"))
           (funcall (nth 1 request) "Done" nil)
           (switch-to-buffer list)
           ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
           (assert-equal '("project" "│ waiting  Inspect this project")
                         (list-test--lines)
                         "what came while no window showed it"))))))

  (defun list-test--type (keys)
    "Type KEYS; a command that signals an error moves nothing."
    ; A text that grows, in an ordinary Emacs Buffer, A keyboard macro after one that ended in an error of undo takes up that undo
    (let ((this-command nil))
      (ignore-errors (execute-kbd-macro (kbd keys)))))

  (defun list-test--line ()
    "The line point is on, without the blanks at its ends."
    (string-trim (buffer-substring-no-properties
                  (line-beginning-position) (line-end-position))))

  ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
  ; UI-178: The list of Conversations, "one to a line, each opened by RET"
  (deftest list-is-moved-in-by-emacs-keys ()
    (list-test--call
     (lambda (start)
       (funcall start "one" "First")
       (call-interactively 'emacs-as-harness-list-conversations)
       (let ((lines nil))
         (cl-flet ((at (keys)
                     (list-test--type keys)
                     (push (list-test--line) lines)))
           (at "M->")
           (at "M-<")
           (at "C-n")
           (funcall start "two" "Second")
           (at "M-<")
           (at "C-n")
           (at "C-n C-n C-n")
           (at "M->"))
         ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
         (assert-equal '("│ running  First" "one" "│ running  First"
                         "two" "│ running  Second" "│ running  First"
                         "│ running  First")
                       (nreverse lines)
                       "C-n, M-<, and M-> move point, also once the list has changed")))))

  ; UI-178: The list of Conversations, its words and case 1
  ; IO-153: What an Extension can do with a Conversation, Each field: session-id
  (deftest list-tells-whose-line-point-is-on ()
    (list-test--call
     (lambda (start)
       (call-interactively 'emacs-as-harness-list-conversations)
       ; UI-178: The list of Conversations, case 1
       (assert-equal nil (emacs-as-harness-list-session-id-at-point)
                     "none in an empty list")
       (funcall start "project" "First")
       (funcall start "project" "Second")
       (pcase-let ((`(,second ,first) (emacs-as-harness-conversations)))
         (cl-flet ((on (line place)
                     (goto-char (point-min))
                     (forward-line line)
                     (funcall place)
                     (emacs-as-harness-list-session-id-at-point)))
           ; IO-153: What an Extension can do with a Conversation, Each field: session-id
           (assert-equal (list nil second second second first)
                         (list (on 0 #'ignore)
                               (on 1 #'ignore)
                               (on 1 (lambda () (search-forward "Second")))
                               (on 1 #'end-of-line)
                               (on 2 #'end-of-line))
                         "each Conversation's on its line, none on a Project's"))))))

  ; UI-178: The list of Conversations, "The list's directory is the root of the Project"
  (deftest list-is-in-the-directory-of-the-project-at-point ()
    (list-test--call
     (lambda (start)
       (let ((one (generate-new-buffer "from-one"))
             (two (generate-new-buffer "from-two"))
             (seen nil))
         (with-current-buffer one (setq default-directory "/made-up/one/"))
         (with-current-buffer two (setq default-directory "/made-up/two/"))
         (cl-labels ((at-list ()
                     (buffer-local-value 'default-directory
                                         emacs-as-harness-list--buffer))
                   (run (buffer)
                     (with-current-buffer buffer
                       (call-interactively 'emacs-as-harness-list-conversations)))
                   (at (keys)
                     (list-test--type keys)
                     (push (at-list) seen)))
           (run one)
           (push (at-list) seen)
           (run two)
           (push (at-list) seen)
           (run emacs-as-harness-list--buffer)
           (push (at-list) seen)
           (assert-equal '("/made-up/one/" "/made-up/two/" "/made-up/two/")
                         (nreverse seen)
                         "with none, that of the Buffer the command was last run from")
           (with-current-buffer two (setq default-directory "/made-up/moved/"))
           (run emacs-as-harness-list--buffer)
           ; UI-178: The list of Conversations, "the list's directory is that of the buffer the command was last run from"
           (assert-equal "/made-up/moved/" (at-list)
                         "the directory that Buffer has now")
           (setq seen nil)
           (funcall start "first" "First")
           (funcall start "second" "Second")
           (funcall start "second" "Third")
           (run one)
           (at "M-<")
           (at "C-n")
           (at "C-n")
           (at "C-n")
           (at "C-n")
           (at "C-n")
           (let ((roots (mapcar (lambda (session-id)
                                  (file-name-as-directory
                                   (plist-get (emacs-as-harness-conversation session-id)
                                              :root)))
                                (emacs-as-harness-conversations))))
             (assert-equal (list (nth 0 roots) (nth 1 roots) (nth 0 roots)
                                 "/made-up/one/" (nth 2 roots) (nth 2 roots))
                           (nreverse seen)
                           "on a name, two lines, the empty line, and another Project's")))))))

  ; UI-178: The list of Conversations, "The list's directory is the root of the Project"
  (deftest list-takes-the-directory-of-what-an-update-brings-under-point ()
    (list-test--call
     (lambda (start)
       (let ((default-directory "/made-up/one/"))
         (call-interactively 'emacs-as-harness-list-conversations))
       (let ((list (current-buffer)))
         (funcall start "project" "First")
         (with-current-buffer list
           (assert-equal (file-name-as-directory
                          (plist-get (emacs-as-harness-conversation
                                      (car (emacs-as-harness-conversations)))
                                     :root))
                         default-directory
                         "a Project's name has come under point"))))))

  ; UI-178: The list of Conversations, "with an empty line before the next name"
  (deftest list-keeps-point-on-an-empty-line-which-is-no-conversations ()
    (list-test--call
     (lambda (start)
       (funcall start "one" "First")
       (funcall start "two" "Second")
       (let ((from (generate-new-buffer "from"))
             (said nil))
         (with-current-buffer from
           (setq default-directory "/made-up/from/"))
         (set-buffer from)
         (call-interactively 'emacs-as-harness-list-conversations)
         (let ((list (current-buffer))
               (buffers (buffer-list)))
           (cl-flet ((here ()
                       (list (list-test--line)
                             (save-excursion (forward-line 1) (list-test--line)))))
             (list-test--type "M-< C-n C-n")
             (assert-equal '("" "one") (here))
             (funcall start "three" "Third")
             (assert-equal '("" "one") (here) "as a Conversation starts")
             (assert-equal "/made-up/from/" default-directory "point is on neither")
             (cl-letf (((symbol-function 'emacs-as-harness--say)
                        (lambda (text) (push text said))))
               (list-test--type "C-c C-k RET"))
             (assert-equal '("There is no Conversation here.") said)
             (assert-equal (list list nil)
                           (list (window-buffer)
                                 (seq-difference (buffer-list) buffers))
                           "RET opens nothing")))))))

  ; UI-178: The list of Conversations, "The list's directory is the root of the Project"
  ; UI-179: The reply where the Buffer the list was opened from is no longer open
  ; UI-180: The reply where there is no Project, its words
  ; UC-111: Ask about a Buffer, Extensions 1f and 1g
  ; IO-153: What an Extension can do with a Conversation, Each field: from
  (deftest list-starts-a-conversation-as-from-where-point-is ()
    (let* ((folder (file-name-as-directory (file-truename (make-temp-file "from-" t))))
           (project (concat folder "project/"))
           (other (concat folder "other/"))
           (plain (concat folder "plain/"))
           (emacs-as-harness-session-root (concat folder "sessions/"))
           (emacs-as-harness-worktree-root (concat folder "worktrees/"))
           (emacs-as-harness-list--rows nil)
           (emacs-as-harness-views--views nil)
           (emacs-as-harness-event-functions (list #'emacs-as-harness-list--follow))
           (buffers (buffer-list))
           (got nil)
           (left nil))
      (unwind-protect
          (save-window-excursion
            (delete-other-windows)
            (make-directory (concat project ".git") t)
            (make-directory (concat other ".git") t)
            (make-directory plain t)
            (doubles-with-provider '((hold))
              (cl-labels
                  ((buffer (name directory)
                     (with-current-buffer (get-buffer-create name)
                       (setq default-directory directory)
                       (current-buffer)))
                   (transcripts ()
                     (and (file-directory-p emacs-as-harness-session-root)
                          (directory-files emacs-as-harness-session-root t "\\.org\\'")))
                   (open-list (from)
                     (set-buffer from)
                     (call-interactively 'emacs-as-harness-list-conversations))
                   (point-to (where)
                     (set-buffer emacs-as-harness-list--buffer)
                     (goto-char (point-min))
                     (pcase where
                       (`(name ,name) (search-forward name))
                       (`(line ,name) (search-forward name) (forward-line 1))
                       (`(above ,name) (search-forward name) (forward-line -1)))
                     (run-hooks 'post-command-hook))
                   (says (command &optional answer)
                     (let ((before (transcripts))
                           (said nil))
                       (with-fake message (lambda (format &rest arguments)
                                            (when format
                                              (setq said (apply #'format-message format arguments))))
                         (with-fake read-string
                             (lambda (prompt &rest _)
                               (setq said
                                     (list prompt
                                           (with-temp-buffer
                                             (insert-file-contents
                                              (car (seq-difference (transcripts) before)))
                                             (re-search-forward "^#\\+\\(PROJECT\\|BUFFER\\): .*$")
                                             (match-string 0))))
                               (or answer ""))
                           (call-interactively command)))
                       (unless answer
                         (setq left (append left (seq-difference (transcripts) before))))
                       said))
                   (row (what &optional edit)
                     (push (cons what
                                 (cons (says 'emacs-as-harness-start-conversation)
                                       (and edit (list (says 'emacs-as-harness-start-change)))))
                           got)))
                (let ((notes (buffer "*eah-notes*" plain))
                      (mail (buffer "*eah-mail*" plain))
                      (code (buffer "*eah-code*" other))
                      (view (buffer "*eah-view*" other)))
                  (open-list notes)
                  (point-to nil)
                  (row "an empty list, opened from a Buffer in no Project")
                  (doubles-start-conversation project "Of the Project")
                  (with-current-buffer mail
                    (with-fake read-string (lambda (&rest _) "About the mail")
                      (call-interactively 'emacs-as-harness-start-conversation)))
                  (with-current-buffer view
                    (setq-local emacs-as-harness-view-session-id
                                (car (emacs-as-harness-conversations))))
                  (open-list notes)
                  (point-to '(name "*eah-mail*"))
                  (row "a Buffer's name, the list opened from another Buffer")
                  (point-to '(name "project"))
                  (row "a Project's name, the list opened from a Buffer in no Project")
                  (point-to '(above "project"))
                  (row "the empty line, from a Buffer in no Project")
                  (open-list (current-buffer))
                  (point-to '(above "project"))
                  (row "the empty line, the command run once more in the list")
                  (open-list code)
                  (point-to '(above "project"))
                  (row "the empty line, from a Buffer in a Project")
                  (open-list view)
                  (point-to '(above "project"))
                  (row "the empty line, from the view of a Conversation about a Buffer")
                  (kill-buffer mail)
                  (open-list notes)
                  (point-to '(name "*eah-mail*"))
                  (row "a Buffer's name, that Buffer closed")
                  (let ((closed (buffer "*eah-closed*" plain))
                        (closed-code (buffer "*eah-closed-code*" other)))
                    (open-list closed)
                    (kill-buffer closed)
                    (point-to '(above "project"))
                    (row "the empty line, the Buffer opened from closed, in no Project" t)
                    (let ((emacs-as-harness-model nil))
                      (row "the same, no model set" t))
                    (open-list closed-code)
                    (kill-buffer closed-code)
                    (point-to '(above "project"))
                    (row "the empty line, the Buffer opened from closed, in a Project"))
                  (open-list notes)
                  (dolist (gone '(".git" ""))
                    (delete-directory (concat project gone) t)
                    (dolist (where '((name "project") (line "project")))
                      (point-to where)
                      (row (format "the Project's %s, %s gone" (car where)
                                   (if (equal gone "") "its directory" "its .git"))
                           t)
                      (let ((emacs-as-harness-model nil))
                        (row (format "the Project's %s, %s gone, no model set" (car where)
                                     (if (equal gone "") "its directory" "its .git"))
                             t))))
                  (let* ((mail-of "#+BUFFER: \"*eah-mail*\"")
                         (about-mail (list "User message about *eah-mail*: " mail-of))
                         (about-notes (list "User message about *eah-notes*: "
                                            "#+BUFFER: \"*eah-notes*\""))
                         (in-other (list "User message: " (concat "#+PROJECT: " other)))
                         (closed "The Buffer the list was opened from is no longer open.")
                         (no-list (format "Not in a Project: %s is not under version control."
                                          plain))
                         (no-project (format "Not in a Project: %s is not under version control."
                                             project)))
                    ; UI-178: The list of Conversations, "The list's directory is the root of the Project"
                    ; UI-179: The reply where the Buffer the list was opened from is no longer open
                    ; UI-180: The reply where there is no Project, its words
                    (assert-equal
                     (append
                      `(("an empty list, opened from a Buffer in no Project" ,about-notes)
                        ("a Buffer's name, the list opened from another Buffer" ,about-mail)
                        ("a Project's name, the list opened from a Buffer in no Project"
                         ("User message: " ,(concat "#+PROJECT: " project)))
                        ("the empty line, from a Buffer in no Project" ,about-notes)
                        ("the empty line, the command run once more in the list" ,about-notes)
                        ("the empty line, from a Buffer in a Project" ,in-other)
                        ("the empty line, from the view of a Conversation about a Buffer" ,about-mail)
                        ("a Buffer's name, that Buffer closed" ,about-mail)
                        ("the empty line, the Buffer opened from closed, in no Project" ,closed ,no-list)
                        ("the same, no model set" ,closed ,no-list)
                        ("the empty line, the Buffer opened from closed, in a Project" ,in-other))
                      (cl-loop for gone in '("its .git" "its directory")
                               append (cl-loop for where in '("name" "line")
                                               for what = (format "the Project's %s, %s gone" where gone)
                                               collect (list what no-project no-project)
                                               collect (list (concat what ", no model set")
                                                             no-project no-project))))
                     (nreverse got)
                     "what is asked about, or replied, from each place"))
                  ; UC-111: Ask about a Buffer, Extensions 1f and 1g
                  (assert-equal nil left "where nothing is started, no transcript is left")
                  (open-list notes)
                  (point-to '(name "*eah-mail*"))
                  (says 'emacs-as-harness-start-conversation "More about it")
                  ; UI-178: The list of Conversations, "where point is on the name of a Buffer"
                  (assert-equal '("*eah-mail*" "│ running  More about it" "│ running  About the mail"
                                  "" "project" "│ running  Of the Project")
                                (list-test--lines)
                                "one is started, under the Buffer's name")
                  (open-list notes)
                  (point-to '(name "*eah-mail*"))
                  (let ((said nil))
                    (with-fake emacs-as-harness--say (lambda (text) (push text said))
                      (list-test--type "C-c C-k"))
                    ; UI-176: The reply once a Conversation is stopped, case 3
                    ; UI-177: The command that stops a Conversation
                    (assert-equal '(("There is no Conversation here.") (running running running))
                                  (list said
                                        (mapcar (lambda (id)
                                                  (plist-get (emacs-as-harness-conversation id)
                                                             :status))
                                                (emacs-as-harness-conversations)))
                                  "on a Buffer's name none is stopped")
                  ; UI-131: The reply once a Worktree is removed, or not, case 4
                  (assert-equal '(("There is no Conversation here.")
                                  ("There is no Conversation here."))
                                (list (list-test--run 'emacs-as-harness-fork-conversation)
                                      (list-test--run 'emacs-as-harness-review))
                                "nor forked or reviewed")))
                (let ((emacs-as-harness-event-functions nil))
                  (dolist (entry emacs-as-harness--conversations)
                    (emacs-as-harness--stop (cdr entry)))))))
        (dolist (buffer (seq-difference (buffer-list) buffers))
          (when (buffer-live-p buffer)
            (with-current-buffer buffer
              (setq kill-buffer-query-functions nil)
              (set-buffer-modified-p nil))
            (kill-buffer buffer)))
        (delete-directory folder t))))


  ; UI-178: The list of Conversations, "each opened by RET"
  ; UC-108: Follow several Conversations at once, Main success scenario step 2
  (deftest list-opens-the-view-of-the-conversation-at-point ()
    (list-test--call
     (lambda (start)
       (funcall start "project" "First")
       (funcall start "project" "Second")
       (call-interactively 'emacs-as-harness-list-conversations)
       (let ((list (current-buffer))
             (buffers (buffer-list)))
         (list-test--type "RET")
         ; UI-178: The list of Conversations, "one to a line, each opened by RET"
         (assert-equal (list list nil)
                       (list (window-buffer) (seq-difference (buffer-list) buffers))
                       "RET on a Project's line does nothing"))
       (list-test--type "C-s First RET RET")
       ; UC-108: Follow several Conversations at once, Main success scenario step 2
       (assert-equal (cadr (emacs-as-harness-conversations))
                     (buffer-local-value 'emacs-as-harness-view-session-id
                                         (window-buffer))
                     "the view of the Conversation searched for is selected"))))

  ; UI-177: The command that stops a Conversation, "C-c C-k runs it in the view and in the list"
  ; IO-153: What an Extension can do with a Conversation, Each field: at
  (deftest list-stops-the-conversation-on-whose-line-point-is-with-c-c-c-k ()
    (list-test--call
     (lambda (start)
       (funcall start "project" "First")
       (funcall start "project" "Second")
       (call-interactively 'emacs-as-harness-list-conversations)
       (cl-letf (((symbol-function 'completing-read) (lambda (&rest _) "")))
         (list-test--type "C-n C-n C-c C-k"))
       ; UI-177: The command that stops a Conversation, "C-c C-k runs it in the view and in the list"
       (assert-equal '("project" "│ running  Second" "│ waiting  First")
                     (list-test--lines)
                     "the second line's Conversation is stopped, and the first goes on"))))

  ; UI-177: The command that stops a Conversation
  ; IO-153: What an Extension can do with a Conversation, Each field: at
  (deftest list-stops-the-conversation-on-whose-line-the-command-is-run ()
    (list-test--call
     (lambda (start)
       (funcall start "project" "First")
       (funcall start "project" "Second")
       (call-interactively 'emacs-as-harness-list-conversations)
       (goto-char (point-min))
       (search-forward "Second")
       (cl-letf (((symbol-function 'completing-read) (lambda (&rest _) "")))
         (call-interactively 'emacs-as-harness-stop-conversation))
       ; UI-177: The command that stops a Conversation
       (assert-equal '("project" "│ waiting  Second" "│ running  First")
                     (list-test--lines)
                     "the line's Conversation is stopped, and nothing is asked"))))

  ; UI-177: The command that stops a Conversation
  ; UI-176: The reply once a Conversation is stopped, case 3
  (deftest list-stops-none-on-a-projects-name ()
    (list-test--call
     (lambda (start)
       (funcall (nth 1 (funcall start "one" "First")) "Done" nil)
       (funcall start "two" "Second")
       (call-interactively 'emacs-as-harness-list-conversations)
       (goto-char (point-min))
       (search-forward "one")
       (list-test--type "C-c C-k")
       ; UI-177: The command that stops a Conversation
       (assert-equal '("two" "│ running  Second" "" "one" "│ waiting  First")
                     (list-test--lines)
                     "the running Conversation of the other Project goes on"))))

  ; UI-19: The command that removes a Worktree, "or on its line in the list"
  ; UI-131: The reply once a Worktree is removed, or not, case 2
  (deftest list-removes-the-worktree-of-the-conversation-on-whose-line ()
    (list-test--call
     (lambda (start)
       (funcall start "project" "First")
       (funcall start "project" "Second")
       (call-interactively 'emacs-as-harness-list-conversations)
       (goto-char (point-min))
       (search-forward "Second")
       (let ((buffers (buffer-list))
             (told nil))
         (cl-letf (((symbol-function 'message)
                    (lambda (format &rest arguments)
                      (when format (push (apply #'format-message format arguments) told))
                      nil)))
           (call-interactively 'emacs-as-harness-remove-worktree))
         ; UI-131: The reply once a Worktree is removed, or not, case 2
         (assert-equal '(("This Conversation has no Worktree.") nil)
                       (list told (seq-difference (buffer-list) buffers))
                       "the line's Conversation has none, and no Buffer is opened")))))

  ; UI-19: The command that removes a Worktree, "or on its line in the list"
  ; UI-131: The reply once a Worktree is removed, or not, case 4
  (deftest list-says-there-is-no-conversation-on-a-projects-line ()
    (list-test--call
     (lambda (start)
       (funcall start "project" "First")
       (call-interactively 'emacs-as-harness-list-conversations)
       (goto-char (point-min))
       (search-forward "project")
       (let ((told nil))
         (cl-letf (((symbol-function 'message)
                    (lambda (format &rest arguments)
                      (when format (push (apply #'format-message format arguments) told))
                      nil)))
           (call-interactively 'emacs-as-harness-remove-worktree))
         ; UI-131: The reply once a Worktree is removed, or not, case 4
         (assert-equal '("There is no Conversation here.") told
                       "on a Project's line, that is said")))))

  (defun list-test--run (command)
    "Run COMMAND, and return what it says."
    (let ((told nil))
      (cl-letf (((symbol-function 'message)
                 (lambda (format &rest arguments)
                   (when format
                     (push (apply #'format-message format arguments) told))
                   nil)))
        (call-interactively command))
      (nreverse told)))

  ; UI-185: The command that forks a Conversation, "or on its line in the list" and "at the last answer where point is on none"
  (deftest list-forks-the-conversation-on-whose-line-at-its-last-answer ()
    (list-test--call
     (lambda (start)
       (funcall start "project" "First")
       (funcall start "project" "Second")
       (call-interactively 'emacs-as-harness-list-conversations)
       (goto-char (point-min))
       (search-forward "First")
       (let ((forked nil))
         (with-fake emacs-as-harness-fork--at
             (lambda (session-id count) (push (list session-id count) forked))
           (list-test--run 'emacs-as-harness-fork-conversation))
         ; UI-185: The command that forks a Conversation, "or on its line in the list"
         (assert-equal (list (list (cadr (emacs-as-harness-conversations)) nil))
                       forked
                       "the line's Conversation, and no answer of it is chosen")))))

  ; UI-185: The command that forks a Conversation, "or on its line in the list"
  ; UI-186: The command that reviews a Worktree's changes, "or on its line in the list"
  ; UI-143: The reply where a Conversation cannot be forked, case 4
  ; UI-131: The reply once a Worktree is removed, or not, case 4
  (deftest list-forks-and-reviews-with-the-words-of-the-view ()
    (list-test--call
     (lambda (start)
       (funcall start "project" "First")
       (call-interactively 'emacs-as-harness-list-conversations)
       (cl-flet ((says (on)
                   (goto-char (point-min))
                   (search-forward on)
                   (list (list-test--run 'emacs-as-harness-fork-conversation)
                         (list-test--run 'emacs-as-harness-review))))
         ; UI-143: The reply where a Conversation cannot be forked, case 4
         (assert-equal '(("Cannot fork here: there is no answer yet.")
                         ("This Conversation has no Worktree."))
                       (says "First")
                       "on the line of a running one with no answer")
         ; UI-131: The reply once a Worktree is removed, or not, case 4
         (assert-equal '(("There is no Conversation here.")
                         ("There is no Conversation here."))
                       (says "project")
                       "on a Project's name")))))

  ; UI-186: The command that reviews a Worktree's changes, "or on its line in the list"
  (deftest list-reviews-the-changes-of-the-conversation-on-whose-line ()
    (doubles-call-with-worktree
     (cons (doubles-git-names-row '("base" "present") "a.txt") doubles-git-changed)
     (lambda (session-id _project _tree)
       (let ((emacs-as-harness-list--rows nil)
             (emacs-as-harness-views--views nil)
             (buffers (buffer-list)))
         (unwind-protect
             (save-window-excursion
               (delete-other-windows)
               (call-interactively 'emacs-as-harness-list-conversations)
               (goto-char (point-min))
               (search-forward "Change it")
               (let ((list (selected-window)))
                 (list-test--run 'emacs-as-harness-review)
                 ; UI-186: The command that reviews a Worktree's changes, "or on its line in the list"
                 (assert-equal (list (format "*review of %s*" session-id)
                                     "*Conversations*" 2)
                               (list (buffer-name (window-buffer))
                                     (buffer-name (window-buffer list))
                                     (length (window-list)))
                               "the review is selected, beside the list")))
           (dolist (buffer (seq-difference (buffer-list) buffers))
             (when (buffer-live-p buffer)
               (with-current-buffer buffer
                 (set-buffer-modified-p nil))
               (kill-buffer buffer))))))))

  ; UI-185: The command that forks a Conversation, "or on its line in the list"
  ; UI-186: The command that reviews a Worktree's changes, "or on its line in the list"
  (deftest list-offers-fork-and-review-to-m-x ()
    (list-test--call
     (lambda (start)
       (funcall start "project" "First")
       (call-interactively 'emacs-as-harness-list-conversations)
       (dolist (command '(emacs-as-harness-fork-conversation
                          emacs-as-harness-review))
         ; UI-185: The command that forks a Conversation, "Say 'emacs-as-harness-fork-conversation'"
         (assert-equal '(t t)
                       (list (and (command-completion-default-include-p
                                   command (current-buffer))
                                  t)
                             (and (command-completion-using-modes-p
                                   command (current-buffer))
                                  t))
                       (symbol-name command))))))

  ; UI-178: The list of Conversations, "keeps the list up to date while it is shown" and "each opened by RET"
  ; UC-108: Follow several Conversations at once, Main success scenario steps 1 and 2
  (deftest list-keeps-point-on-its-conversation-as-it-changes ()
    (list-test--call
     (lambda (start)
       (funcall start "one" "First")
       (funcall start "one" "Second")
       (call-interactively 'emacs-as-harness-list-conversations)
       (let* ((list (current-buffer))
              (upper (selected-window))
              (lower (split-window))
              (places '(("│ running  Second" . 17) ("│ running  First" . 16))))
         (set-window-buffer lower list)
         (cl-flet ((put (window message)
                     (with-selected-window window
                       (goto-char (point-min))
                       (search-forward message)))
                   (at ()
                     (mapcar (lambda (window)
                               (with-selected-window window
                                 (cons (list-test--line) (current-column))))
                             (list upper lower))))
           (put upper "Second")
           (put lower "First")
           (funcall start "two" "Third")
           ; UI-178: The list of Conversations, "one to a line, each opened by RET"
           (assert-equal places (at)
                         "in each window, where a new Project comes above")
           (funcall start "one" "Fourth")
           ; UI-178: The list of Conversations, "one to a line, each opened by RET"
           (assert-equal places (at)
                         "in each window, where point's Project comes to be first"))
         (delete-other-windows)
         (switch-to-buffer (get-buffer-create " *list-other*"))
         (with-current-buffer list
           (goto-char (point-min))
           (search-forward "Second"))
         (funcall start "two" "Fifth")
         ; UI-178: The list of Conversations, "one to a line, each opened by RET"
         (assert-equal (car places)
                       (with-current-buffer list
                         (cons (list-test--line) (current-column)))
                       "in a list that no window shows")))))

  (defun list-test--here ()
    "The line point is on, the line below it, and the column."
    (list (list-test--line)
          (save-excursion (forward-line 1) (list-test--line))
          (current-column)))

  ; UI-178: The list of Conversations, its words and "keeps the list up to date while it is shown"
  ; UC-108: Follow several Conversations at once, Main success scenario step 1
  (deftest list-keeps-point-on-its-projects-line-as-it-changes ()
    (list-test--call
     (lambda (start)
       (funcall start "a/project" "First")
       (funcall start "b/project" "Second")
       (call-interactively 'emacs-as-harness-list-conversations)
       (let* ((list (current-buffer))
              (upper (selected-window))
              (lower (split-window)))
         (set-window-buffer lower list)
         (dolist (window (list upper lower))
           (with-selected-window window
             (goto-char (point-min))
             (forward-line 3)
             (forward-char 3)))
         (cl-flet ((at ()
                     (mapcar (lambda (window)
                               (with-selected-window window (list-test--here)))
                             (list upper lower))))
           (funcall start "new" "Third")
           ; UI-178: The list of Conversations, "grouped under the name of their [[UL-22][Project]]'s root directory"
           (assert-equal (make-list 2 '("project" "│ running  First" 3)) (at)
                         "in each window, where a new Project comes above")
           (funcall start "a/project" "Fourth")
           ; UI-178: The list of Conversations, "the newest first"
           (assert-equal (make-list 2 '("project" "│ running  Fourth" 3)) (at)
                         "in each window, where point's Project comes to be first")
           (let ((buffers (buffer-list)))
             (list-test--type "RET")
             ; UI-178: The list of Conversations, "one to a line, each opened by RET"
             (assert-equal (list list nil)
                           (list (window-buffer) (seq-difference (buffer-list) buffers))
                           "RET there opens nothing")))))))

  ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
  (deftest list-keeps-point-in-a-window-of-another-frame ()
    (list-test--call
     (lambda (start)
       (funcall start "one" "First")
       (call-interactively 'emacs-as-harness-list-conversations)
       (let ((list (current-buffer))
             (other (split-window))
             (windows (symbol-function 'get-buffer-window-list)))
         (set-window-buffer other list)
         (with-selected-window other
           (goto-char (point-min))
           (search-forward "First"))
         ; How to write tests here, and how not to, What batch Emacs cannot show
         (cl-letf (((symbol-function 'get-buffer-window-list)
                    (lambda (&optional buffer minibuf all-frames)
                      (let ((found (funcall windows buffer minibuf all-frames)))
                        (if (eq all-frames t) found (remq other found))))))
           (funcall start "two" "Second"))
         ; UI-178: The list of Conversations, "one to a line, each opened by RET"
         (assert-equal "│ running  First"
                       (with-selected-window other (list-test--line))
                       "point is on its line there too")))))

  ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
  (deftest list-is-left-with-q ()
    (list-test--call
     (lambda (start)
       (funcall start "project" "First")
       (switch-to-buffer (get-buffer-create " *list-other*"))
       (call-interactively 'emacs-as-harness-list-conversations)
       (let ((list (current-buffer)))
         (list-test--type "q")
         ; ADR-15: Use what Emacs and its packages have before writing our own, Decision
         (assert-equal nil (get-buffer-window list)
                       "no window shows the list")))))

  ; UI-178: The list of Conversations, "one to a line"
  (deftest list-hands-etaf-a-bounded-part-of-a-long-message ()
    (list-test--call
     (lambda (start)
       (funcall start "project" (make-string 100000 ?x))
       (let ((line (nth 3 (nth 2 (car (emacs-as-harness-list--projects))))))
         ; UI-178: The list of Conversations, "one to a line"
         (assert-equal '(t t)
                       (list (< (frame-width) (length line))
                             (<= (length line) 500))
                       "more than a window shows, and no more than 500 characters")))))

  ; UI-178: The list of Conversations, "one to a line"
  (deftest list-reads-a-long-run-of-blanks-at-once ()
    (list-test--call
     (lambda (start)
       (funcall start "project" (concat " \n a" (make-string 20000 ?\s) "b"))
       (let ((began (float-time)))
         ; UI-178: The list of Conversations, "one to a line"
         (assert-equal (concat "a" (make-string 499 ?\s))
                       (nth 3 (nth 2 (car (emacs-as-harness-list--projects))))
                       "the first line that is not blank")
         (assert-equal t (< (- (float-time) began) 0.5) "at once")))))

  ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
  (deftest list-goes-on-where-a-root-names-a-method-emacs-does-not-know ()
    ; Describing the running Emacs from Emacs Lisp, What keeps Emacs from refusing an unknown method
           (let ((file-name-handler-alist
                  (cons (cons "\\`/nomethod:"
                              (lambda (&rest _) (error "Method `nomethod' is not known")))
                        file-name-handler-alist)))
             (list-test--call
              (lambda (start)
                (funcall start "project" "First")
                (setf (emacs-as-harness--conversation-root
                       (cdar emacs-as-harness--conversations))
                      "/nomethod:host:/srv/away/")
                (funcall start "project" "Second")
                (call-interactively 'emacs-as-harness-list-conversations)
                (assert-equal '("project" "│ running  Second") (list-test--lines)
                              "the list is made, without the one that cannot be read")
                (funcall start "project" "Third")
                (assert-equal '("project" "│ running  Third" "│ running  Second")
                              (list-test--lines)
                              "and is kept up to date")
                                        ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
                (let ((third (cdar emacs-as-harness--conversations)))
                  (setf (emacs-as-harness--conversation-root third)
                        "/nomethod:host:/srv/away/")
                  (emacs-as-harness--tell third 'message))
                (assert-equal '("project" "│ running  Third" "│ running  Second")
                              (list-test--lines)
                              "one that was read stays, with what is known of it")
                (cl-letf (((symbol-function 'emacs-as-harness-list--directory)
                           (lambda (_) (error "A fault of the list's own"))))
                  (assert-equal "A fault of the list's own"
                                (condition-case failure
                                    (progn
                                      (setq emacs-as-harness-list--rows nil)
                                      (emacs-as-harness-list--projects)
                                      "nothing is told")
                                  (error (error-message-string failure)))
                                "another error is not hidden"))))))

  ; IO-150: The form that declares a Tool, Each field: function
  (deftest list-leaves-a-tool-its-directory-where-it-asks ()
    (list-test--call
     (lambda (start)
       (funcall start "project" "First")
       (call-interactively 'emacs-as-harness-list-conversations)
       (goto-char (point-min))
       (forward-line 1)
       (let ((conversation (cdar emacs-as-harness--conversations))
             (emacs-as-harness--tools nil)
             (emacs-as-harness-enabled-tools '("look"))
             (seen nil))
         (emacs-as-harness-define-tool "look"
           :description "d" :effect 'reads :parameters nil
           :function (lambda (_ _ give)
                       (emacs-as-harness--tell conversation 'asking)
                       (setq seen (list (buffer-name) default-directory))
                       (funcall give '(result "seen"))))
         (emacs-as-harness--carry-out
          '(:session-id "ses_other" :root "/made-up/other") "look" "{}" #'ignore)
         (assert-equal '("*Conversations*" "/made-up/other/") seen
                       "the Buffer that is current, in the Tool's directory")))))

  ; IO-133: The events an Extension can follow, the paragraph on the writer
  ; UI-178: The list of Conversations, "the list's directory is that of the buffer the command was last run from"
  (deftest list-does-not-take-the-directory-an-event-is-followed-in ()
    (list-test--call
     (lambda (_)
       (call-interactively 'emacs-as-harness-list-conversations)
       (setq emacs-as-harness-list--from nil
             default-directory "/made-up/before/")
       (emacs-as-harness--tell (make-emacs-as-harness--conversation
                                :session-id "ses_x" :root "/made-up/before/"
                                :status 'waiting :transcript "/made-up/t.org")
                               'status)
       (assert-equal "/made-up/before/" default-directory))))

  ; UI-178: The list of Conversations, its words and "The list's directory is the root of the Project"
  (deftest list-puts-conversations-about-a-buffer-under-its-name ()
    (let* ((folder (file-name-as-directory (file-truename (make-temp-file "about-" t))))
           (project (concat folder "project/"))
           (plain (concat folder "plain/"))
           (emacs-as-harness-session-root (concat folder "sessions/"))
           (emacs-as-harness-worktree-root (concat folder "worktrees/"))
           (emacs-as-harness-list--rows nil)
           (emacs-as-harness-event-functions (list #'emacs-as-harness-list--follow))
           (buffers (buffer-list)))
      (unwind-protect
          (save-window-excursion
            (delete-other-windows)
            (make-directory project t)
            (make-directory plain t)
            (doubles-with-provider '((hold))
              (let ((mail (get-buffer-create "*eah-mail*")))
                (with-current-buffer mail
                  (setq default-directory plain))
                (doubles-start-conversation project "Of the Project")
                (dolist (message '("First about it" "Second about it"))
                  (with-current-buffer mail
                    (with-fake read-string (lambda (&rest _) message)
                      (call-interactively 'emacs-as-harness-start-conversation))))
                (call-interactively 'emacs-as-harness-list-conversations)
                (cl-flet ((directories ()
                            (cl-loop for line from 1 to (count-lines (point-min) (point-max))
                                     do (goto-char (point-min))
                                     (forward-line (1- line))
                                     (run-hooks 'post-command-hook)
                                     unless (looking-at-p " *$")
                                     collect (cons (string-trim-right
                                                    (buffer-substring-no-properties
                                                     (point) (pos-eol)))
                                                   default-directory))))
                  ; UI-178: The list of Conversations, its words
                  (assert-equal `(("*eah-mail*" . ,plain)
                                  ("│ running  Second about it" . ,plain)
                                  ("│ running  First about it" . ,plain)
                                  ("project" . ,project)
                                  ("│ running  Of the Project" . ,project))
                                (directories)
                                "a Buffer's name over its Conversations, with the directory of their views")
                  ; UI-178: The list of Conversations, "grouped under the name of their [[UL-22][Project]]'s root directory, or under the [[UL-7][Buffer]] they are about" and "keeps the list up to date"
                  (goto-char (point-min))
                  (set-window-point (selected-window) (point))
                  (with-current-buffer mail
                    (rename-buffer "*eah-post*"))
                  (emacs-as-harness-list--follow
                   (list :type 'message :session-id (car (emacs-as-harness-conversations))))
                  (emacs-as-harness-stop-conversation (car (emacs-as-harness-conversations)))
                  ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
                  (assert-equal (list "*eah-post*" "*eah-post*")
                                (mapcar (lambda (position)
                                          (save-excursion
                                            (goto-char position)
                                            (string-trim-right
                                             (buffer-substring-no-properties
                                              (line-beginning-position) (line-end-position)))))
                                        (list (point) (window-point)))
                                "point stays on the line of the name that changed")
                  (assert-equal '("*eah-post*" "│ waiting  Second about it" "│ running  First about it"
                                  "project" "│ running  Of the Project")
                                (mapcar #'car (directories))
                                "the Conversations about one Buffer stay under one name")
                  ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
                  (let ((read nil)
                        (conversation (symbol-function 'emacs-as-harness-conversation))
                        (id (car (emacs-as-harness-conversations))))
                    (with-fake emacs-as-harness-conversation
                        (lambda (session-id)
                          (push session-id read)
                          (funcall conversation session-id))
                      (emacs-as-harness-send-message id "Again"))
                    (assert-equal (list id) (delete-dups read)
                                  "where no name changes, the one that did alone is read"))))))
        (dolist (buffer (seq-difference (buffer-list) buffers))
          (when (buffer-live-p buffer)
            (with-current-buffer buffer
              (setq kill-buffer-query-functions nil)
              (set-buffer-modified-p nil))
            (kill-buffer buffer)))
        (delete-directory folder t))))

  ; UI-178: The list of Conversations, "keeps the list up to date while it is shown" and "The list's directory is the root of the Project"
  (deftest list-keeps-point-on-a-name-that-changes-as-another-comes-above-it ()
    (let* ((folder (file-name-as-directory (file-truename (make-temp-file "about-" t))))
           (emacs-as-harness-session-root (concat folder "sessions/"))
           (emacs-as-harness-worktree-root (concat folder "worktrees/"))
           (emacs-as-harness-list--rows nil)
           (emacs-as-harness-event-functions (list #'emacs-as-harness-list--follow))
           (buffers (buffer-list)))
      (unwind-protect
          (save-window-excursion
            (delete-other-windows)
            (doubles-with-provider '((hold))
              (cl-flet ((start (name)
                          (let ((buffer (get-buffer-create name))
                                (directory (concat folder (substring name 1 -1) "/")))
                            (make-directory directory t)
                            (with-current-buffer buffer
                              (setq default-directory directory)
                              (with-fake read-string (lambda (&rest _) (concat "About " name))
                                (call-interactively 'emacs-as-harness-start-conversation)))
                            buffer))
                        (around ()
                          (list (string-trim-right (buffer-substring-no-properties (pos-bol) (pos-eol)))
                                (save-excursion
                                  (forward-line 1)
                                  (string-trim-right (buffer-substring-no-properties (pos-bol) (pos-eol)))))))
                (let ((bb (start "*eah-bb*"))
                      (aa (start "*eah-aa*")))
                  (call-interactively 'emacs-as-harness-list-conversations)
                  ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
                  (goto-char (point-min))
                  (set-window-point (selected-window) (point))
                  (with-current-buffer aa
                    (rename-buffer "*eah-a2*"))
                  (let ((list-buffer (current-buffer)))
                    (start "*eah-cc*")
                    (set-buffer list-buffer))
                  (assert-equal "*eah-cc*" (car (save-excursion (goto-char (point-min)) (around)))
                                "a name came in above")
                  (assert-equal "*eah-a2*" (car (around)))
                  (assert-equal (concat folder "eah-aa/") default-directory)
                  ; UI-178: The list of Conversations, "with an empty line before the next name"
                  (goto-char (point-min))
                  (search-forward "*eah-bb*")
                  (forward-line -1)
                  (set-window-point (selected-window) (point))
                  (with-current-buffer bb
                    (rename-buffer "*eah-b2*"))
                  (emacs-as-harness-list--follow
                   (list :type 'message :session-id (car (last (emacs-as-harness-conversations)))))
                  (assert-equal '("" "*eah-b2*") (around)
                                "point stays on the empty line above the name")))))
        (dolist (buffer (seq-difference (buffer-list) buffers))
          (when (buffer-live-p buffer)
            (with-current-buffer buffer
              (setq kill-buffer-query-functions nil)
              (set-buffer-modified-p nil))
            (kill-buffer buffer)))
        (delete-directory folder t))))

  ; UI-181: The words that ask which Conversation to resume, "Those of the"
  ; UC-109: Resume a conversation, Main success scenario step 1 and Extension 1a
  ; UI-178: The list of Conversations, "The list's directory is the root of the Project" and "that of the buffer the command was last run from"
  ; IO-153: What an Extension can do with a Conversation, Each field: at and from
  (deftest list-resume-offers-first-those-of-what-point-is-on ()
    (let* ((folder (file-name-as-directory (file-truename (make-temp-file "about-" t))))
           (project (concat folder "project/"))
           (plain (concat folder "plain/"))
           (emacs-as-harness-session-root (concat folder "sessions/"))
           (emacs-as-harness-worktree-root (concat folder "worktrees/"))
           (emacs-as-harness-list--rows nil)
           (emacs-as-harness-event-functions (list #'emacs-as-harness-list--follow))
           (buffers (buffer-list)))
      (unwind-protect
          (save-window-excursion
            (delete-other-windows)
            (make-directory (concat project ".git") t)
            (make-directory plain t)
            (doubles-with-provider '((hold))
              (let ((mail (get-buffer-create "*eah-mail*"))
                    (here (get-buffer-create "*eah-here*")))
                (with-current-buffer mail
                  (setq default-directory plain))
                (with-current-buffer here
                  (setq default-directory plain))
                (doubles-start-conversation project "Open, of the Project")
                (with-current-buffer mail
                  (with-fake read-string (lambda (&rest _) "Open, about mail")
                    (call-interactively 'emacs-as-harness-start-conversation)))
                (pcase-dolist (`(,id ,root ,about ,text)
                               `(("ses_1" ,project nil "Of the Project")
                                 ("ses_2" nil "*eah-mail*" "About mail")
                                 ("ses_3" nil "*eah-here*" "About here")))
                  (emacs-as-harness--append-message
                   (emacs-as-harness--write-canonical-transcript
                    id root (and about (list nil about nil)))
                   "user" text))
                (switch-to-buffer here)
                (call-interactively 'emacs-as-harness-list-conversations)
                (delete-directory project t)
                (cl-flet ((first-on (line)
                            (goto-char (point-min))
                            (if line
                                (search-forward line)
                              ; UI-178: The list of Conversations, "with an empty line before the next name"
                              (re-search-forward "^ *$"))
                            (forward-line 0)
                            (run-hooks 'post-command-hook)
                            (let ((first nil))
                              (with-fake completing-read
                                  (lambda (_ table &rest _)
                                    (setq first (car (all-completions "" table)))
                                    "")
                                (call-interactively 'emacs-as-harness-resume-conversation))
                              ; UI-181: The words that ask which Conversation to resume, its words
                              (and (string-match "\\`\\(.*\\) (2[^,]*, ses_[0-9])\\'" first)
                                   (match-string 1 first)))))
                  (assert-equal "About mail" (first-on "*eah-mail*")
                                "on a Buffer's name, those about it")
                  (assert-equal "Of the Project" (first-on "project")
                                "on the name of a Project that is gone, that Project's")
                  (assert-equal "About here" (first-on nil)
                                "on no line, those of the Buffer the list was opened from")
                  (kill-buffer here)
                  (assert-equal nil (first-on nil)
                                "once that Buffer is closed, none is the one the user is in")))))
        (dolist (buffer (seq-difference (buffer-list) buffers))
          (when (buffer-live-p buffer)
            (with-current-buffer buffer
              (setq kill-buffer-query-functions nil)
              (set-buffer-modified-p nil))
            (kill-buffer buffer)))
        (delete-directory folder t))))

  ; UI-178: The list of Conversations, its words
  (deftest list-names-a-project-at-the-filesystems-root ()
    (list-test--call
     (lambda (start)
       (let ((request (funcall start "/" "Inspect this project")))
         (call-interactively 'emacs-as-harness-list-conversations)
         (goto-char (point-min))
         (funcall (nth 1 request) "Done" nil)
         ; UI-178: The list of Conversations, its words
         (assert-equal '(("/" "│ waiting  Inspect this project") "/")
                       (list (list-test--lines) (list-test--line))
                       "the name is / and an event leaves point on that line"))))))
