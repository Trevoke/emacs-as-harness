;;; emacs-as-harness-list.el --- The list of Conversations -*- lexical-binding: t -*-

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

; ADR-31: Show the list of Conversations and other panels with ETAF, apart from the core, Decision and Consequences
; ADR-16: Build the harness's own features as Extensions, Decision
(require 'emacs-as-harness)
(require 'emacs-as-harness-views)
(require 'etaf)
; UC-114: Install the harness, Success guarantee
; Emacs packages, package--compile binds load-path
(add-to-list 'load-path
             (expand-file-name "lisp" (file-name-directory (locate-library "etaf"))))
(require 'subr-x)

; UI-178: The list of Conversations, its words
(defvar emacs-as-harness-list--rows nil
  "What was read of each Conversation.
Its session_id, root, or nil where it is about a Buffer, status, first line,
what its group goes by, which is the directory its root is or names its Buffer,
and the session_id of its source, or nil.")

; UI-178: The list of Conversations, "or under the [[UL-7][Buffer]] they are about"
(defconst emacs-as-harness-list--about "buffer "
  "What begins the group of a Buffer, as no directory does.")

; UI-178: The list of Conversations, "grouped under the name of their [[UL-22][Project]]'s root directory"
; BR-51: Nothing goes to another machine without the user's agreement, Rule
(defun emacs-as-harness-list--directory (root)
  "The directory ROOT is: with its symbolic links followed, where it is local."
  (file-name-as-directory
   (or (and (not (file-remote-p root))
            (ignore-errors (file-truename root)))
       root)))

; UI-178: The list of Conversations, its words and first example
; IO-153: What an Extension can do with a Conversation, Each field: root, status, shown, buffer-shown, and source
; ETAF, a text application framework for Emacs, A Host of one line cuts a longer text
(defun emacs-as-harness-list--row (session-id)
  "Read the Conversation of SESSION-ID, or nil where its root cannot be read."
  ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
  (when-let* ((conversation
               (ignore-errors (emacs-as-harness-conversation session-id))))
    (list session-id
          (plist-get conversation :root)
          (plist-get conversation :status)
          ; UI-178: The list of Conversations, "one to a line"
          ; UC-108: Follow several Conversations at once, interest i1
          ; ETAF, a text application framework for Emacs, Text cut by pixels before ETAF has it
          (string-replace
           "\t" " "
           (seq-take
            (car (split-string
                  (string-trim-left
                   ; UI-178: The list of Conversations, case 2
                   (or (cdr (assoc "user" (plist-get conversation :shown)))
                       "no message yet"))
                  "\n"))
            500))
          ; UI-178: The list of Conversations, "or under the [[UL-7][Buffer]] they are about"
          (if-let* ((root (plist-get conversation :root)))
              (emacs-as-harness-list--directory root)
            (concat emacs-as-harness-list--about
                    (plist-get conversation :buffer-shown)))
          (plist-get conversation :source))))

; UI-178: The list of Conversations, "A fork is listed under its source, indented, where the source is listed too" and first example
(defun emacs-as-harness-list--forks (rows &optional source depth)
  "ROWS, newest first, with each fork after its source, and how deep it is.
The depth is added at the end of each row.  SOURCE and DEPTH are for the forks
of one of them."
  (mapcan (lambda (row)
            (when (if source
                      (equal (nth 5 row) source)
                    (not (assoc (nth 5 row) rows)))
              (cons (append row (list (or depth 0)))
                    (emacs-as-harness-list--forks
                     rows (car row) (1+ (or depth 0))))))
          rows))

; UI-178: The list of Conversations, its words
; IO-153: What an Extension can do with a Conversation, Format, list, and the paragraph after the fields
(defun emacs-as-harness-list--projects (&optional changed)
  "What the list says: for each Project its directory, its name, and its rows.
The name is that of the root its newest Conversation has.
A Conversation read before is read again only where its session_id is CHANGED,
or it is about a Buffer and the CHANGED one, about one too, is new or shows
another name than before."
  (setq emacs-as-harness-list--rows
        ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
        ; UI-178: The list of Conversations, "grouped under the name of their [[UL-22][Project]]'s root directory, or under the [[UL-7][Buffer]] they are about"
        (let* ((was (assoc changed emacs-as-harness-list--rows))
               (now (and changed (emacs-as-harness-list--row changed)))
               (renamed (and now
                             (not (nth 1 now))
                             (not (equal (nth 4 now) (nth 4 was))))))
          (seq-keep (lambda (session-id)
                      (let ((read (assoc session-id emacs-as-harness-list--rows)))
                        (cond
                         ((equal session-id changed) (or now read))
                         ((or (not read) (and renamed (not (nth 1 read))))
                          (or (emacs-as-harness-list--row session-id) read))
                         (t read))))
                    (emacs-as-harness-conversations))))
  (mapcar (lambda (directory)
            (let* ((rows (seq-filter (lambda (row) (equal (nth 4 row) directory))
                                     emacs-as-harness-list--rows))
                   (root (nth 1 (car rows))))
              ; UI-178: The list of Conversations, its words
              (cons directory
                    (cons (cond
                           ((not root)
                            (string-remove-prefix emacs-as-harness-list--about directory))
                           ((equal root "/") root)
                           (t (file-name-nondirectory (directory-file-name root))))
                          ; UI-178: The list of Conversations, "A fork is listed under its source, indented, where the source is listed too"
                          (emacs-as-harness-list--forks rows)))))
          (seq-uniq (mapcar (lambda (row) (nth 4 row))
                            emacs-as-harness-list--rows))))

; UI-178: The list of Conversations, its words and case 1
(defvar emacs-as-harness-list--items (etaf-ref nil)
  "What the list shows.")

;;; How a line looks

; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
(defvar emacs-as-harness-list--buffer nil
  "The Buffer of the list, whatever its name.")

; UI-178: The list of Conversations, "a line longer than the window is wide is cut at the window's width, also where that changes"
(defvar emacs-as-harness-list--width (etaf-ref nil)
  "The width in pixels of the narrowest window of the list, or nil.")

; UI-178: The list of Conversations, "also where that changes"
(defun emacs-as-harness-list--narrowest ()
  "The width in pixels of the narrowest window of the list, or nil."
  (when-let* (((buffer-live-p emacs-as-harness-list--buffer))
              (windows (get-buffer-window-list
                        emacs-as-harness-list--buffer nil t)))
    (apply #'min (mapcar (lambda (window) (window-body-width window t))
                         windows))))

; SG-3: Colours of the list of Conversations, its words
; SG-2: Colours of the view of a Conversation, Recommended: the status
(defun emacs-as-harness-list--face (status)
  "The face of STATUS."
  (pcase status
    ('running 'success)
    ('asking 'warning)
    ('failed 'error)
    (_ 'shadow)))

(defun emacs-as-harness-list--frame ()
  "The frame the list is shown in, or else the selected one."
  (let ((window (get-buffer-window emacs-as-harness-list--buffer t)))
    (if window (window-frame window) (selected-frame))))

; SG-3: Colours of the list of Conversations, its words and Recommended: the bar
; ETAF, a text application framework for Emacs, A face on the text of a text Host is kept, and a Host takes no named face of its own
(defun emacs-as-harness-list--bar (status)
  "The border that is the bar of a line of STATUS."
  (let* ((frame (emacs-as-harness-list--frame))
         (width (if (display-graphic-p frame) '(px 4) '(px 1)))
         (colour (face-foreground (emacs-as-harness-list--face status) frame t)))
    (if colour (list width 'solid colour) (list width 'solid))))

; SG-3: Colours of the list of Conversations, Recommended: the bar
(defun emacs-as-harness-list--padding ()
  "What is free between the bar and the text."
  (if (display-graphic-p (emacs-as-harness-list--frame)) '(px 6) '(ch 1)))

; SG-3: Colours of the list of Conversations, "give a background only to a line whose Conversation asks the user"
(defun emacs-as-harness-list--background (status)
  "The background of a line of STATUS, or nil."
  (and (eq status 'asking)
       (face-background 'emacs-as-harness-question
                        (emacs-as-harness-list--frame) t)))

; UI-178: The list of Conversations, "a line longer than the window is wide is cut at the window's width, also where that changes, and ends in '…'"
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; ETAF, a text application framework for Emacs, Text cut by pixels before ETAF has it
(defun emacs-as-harness-list--cut (string taken)
  "STRING cut to what the list's windows have beside TAKEN pixels."
  ; ETAF, a text application framework for Emacs, A view is drawn again to the width its window has
  (etaf-value emacs-as-harness-list--width)
  ; ETAF, a text application framework for Emacs, A view is drawn again to the width its window has
  (let ((width (or (emacs-as-harness-list--narrowest) (car (etaf-viewport))))
        (column (frame-char-width (emacs-as-harness-list--frame))))
    (emacs-as-harness-list--shortened
     string (max 0 (- width taken column)))))

; UI-178: The list of Conversations, "is cut at the window's width, also where that changes, and ends in '…'"
; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
; ETAF, a text application framework for Emacs, Text cut by pixels before ETAF has it
(defun emacs-as-harness-list--shortened (string most)
  "STRING, or as much of its start as fits in MOST pixels with '…' after it.
No window is touched, and the selected one does not limit what is measured."
  (cl-flet ((fits (text)
              (<= (string-pixel-width text emacs-as-harness-list--buffer)
                  most)))
    (if (fits string)
        string
      (let ((low 0)
            (high (length string)))
        (while (< low high)
          (let ((middle (/ (+ low high 1) 2)))
            (if (fits (concat (substring string 0 middle) "…"))
                (setq low middle)
              (setq high (1- middle)))))
        (concat (substring string 0 low) "…")))))

; UI-178: The list of Conversations, its words, "one to a line, each opened by RET" and first example
; SG-3: Colours of the list of Conversations, its words and Recommended: the first line and a fork
(defun emacs-as-harness-list--text (status line depth)
  "The text of the line of a Conversation beside its bar."
  (emacs-as-harness-list--cut
   (concat (make-string (* 2 depth) ?\s)
           (propertize (format "%-7s" status)
                       'face (emacs-as-harness-list--face status))
           "  "
           ; SG-3: Colours of the list of Conversations, Recommended: the first line, and the line that asks
           line)
   (if (display-graphic-p (emacs-as-harness-list--frame))
       (+ 4 6)
     2)))

; UI-178: The list of Conversations, "one to a line, each opened by RET" and first example
; SG-3: Colours of the list of Conversations, its words
; ETAF, a text application framework for Emacs, A Host of one line cuts a longer text
; ETAF, a text application framework for Emacs, A Host's :ref is a symbol, a function, or nil
(etaf-define-component emacs-as-harness-list-line (&key id status line depth)
  :view (box :ref (intern id) :width 'stretch :height '(lh 1) :overflow 'hidden
          :border-left (emacs-as-harness-list--bar status)
          :padding-left (emacs-as-harness-list--padding)
          :background-color (emacs-as-harness-list--background status)
          (text (expr (emacs-as-harness-list--text status line depth)))))

; SG-3: Colours of the list of Conversations, Recommended: the name of a Project
(etaf-define-component emacs-as-harness-list-name (&key ref name)
  :view (text :ref ref
          (expr (propertize (emacs-as-harness-list--cut name 0) 'face 'bold))))

; UI-178: The list of Conversations, "a line longer than the window is wide is cut at the window's width, also where that changes"
; ETAF, a text application framework for Emacs, A view is drawn again to the width its window has
(defun emacs-as-harness-list--view-width ()
  "The width of the view: that of the narrowest window it is shown in."
  (etaf-value emacs-as-harness-list--width)
  ; ETAF, a text application framework for Emacs, A view is drawn again to the width its window has
  (if-let* ((width (emacs-as-harness-list--narrowest)))
      (list 'px (max 0 (- width (frame-char-width
                                 (emacs-as-harness-list--frame)))))
    'stretch))

; UI-178: The list of Conversations, its words, case 1, and examples
; UI-178: The list of Conversations, "with an empty line before the next name"
; ETAF, a text application framework for Emacs, A list with no scrolling Host keeps point on its line, but not where a group comes above
; ETAF, a text application framework for Emacs, A text node keeps spaces, tabs, and an empty line
(etaf-define-component emacs-as-harness-list-view ()
  :view (column :width (emacs-as-harness-list--view-width)
          (expr
           (or (cl-loop for (root name . rows) in (etaf-value emacs-as-harness-list--items)
                        for gap = (concat "gap " root)
                        for first = t then nil
                        unless first
                        ; ETAF, a text application framework for Emacs, After a redraw, a text of no width is not found by its :ref
                        collect (etaf-node 'text (list :key gap :ref (intern gap))
                                           (list " "))
                        collect (etaf-node 'emacs-as-harness-list-name
                                           (list :key root :ref (intern root) :name name)
                                           nil)
                        append (cl-loop for (id _ status line _ _ depth) in rows
                                        collect (etaf-node 'emacs-as-harness-list-line
                                                           (list :key id :id id :status status
                                                                 :line line :depth depth)
                                                           nil)))
               (etaf-node 'text nil (list "No Conversations yet."))))))

; ETAF, a text application framework for Emacs, In a list, ETAF's keys leave point where it is, unless they are taken out
; ETAF, a text application framework for Emacs, A Host's :ref is a symbol, a function, or nil
(defun emacs-as-harness-list--ref ()
  "The ref of the line point is on: a Project's root or a session_id, or nil."
  (etaf-host-ref-at (etaf-runtime-for-buffer (current-buffer))
                    (line-beginning-position)))

; UI-178: The list of Conversations, its words and case 1
; IO-153: What an Extension can do with a Conversation, Each field: session-id
(defun emacs-as-harness-list-session-id-at-point ()
  "The session_id of the Conversation on whose line point is, or nil."
  (car (assoc (symbol-name (emacs-as-harness-list--ref))
              emacs-as-harness-list--rows)))

; UI-178: The list of Conversations, "the list's directory is that of the buffer the command was last run from"
(defvar emacs-as-harness-list--from nil
  "The Buffer the command that lists was last run from, and its directory then.")

; UI-178: The list of Conversations, "The list's directory is the root of the Project"
(defun emacs-as-harness-list--row-at-point ()
  "The row that goes with point, or nil.
On the line of a Conversation it is that one's, and on a name that of the
newest Conversation under it."
  (let ((name (symbol-name (emacs-as-harness-list--ref))))
    (or (assoc name emacs-as-harness-list--rows)
        (seq-find (lambda (row) (equal (nth 4 row) name))
                  emacs-as-harness-list--rows))))

; UI-178: The list of Conversations, "The list's directory is the root of the Project"
; BR-51: Nothing goes to another machine without the user's agreement, Rule
(defun emacs-as-harness-list--set-directory ()
  "Give the list, the current Buffer, the directory that goes with point."
  (let ((row (emacs-as-harness-list--row-at-point)))
    ; Emacs Lisp HTTP and JSON interfaces, A setq under a let of a Buffer's variable changes the bound value
    (set-buffer-local-toplevel-value
     'default-directory
     (cond
      ((nth 1 row) (file-name-as-directory (nth 1 row)))
      ; UI-178: The list of Conversations, "and the list's directory is that of a view of one"
      ((and row (emacs-as-harness-view-directory (car row))))
      ; UI-178: The list of Conversations, "the list's directory is that of the buffer the command was last run from"
      (t (pcase-let ((`(,buffer . ,directory) emacs-as-harness-list--from))
           (or (and (buffer-live-p buffer)
                    (buffer-local-toplevel-value 'default-directory buffer))
               directory
               (buffer-local-toplevel-value 'default-directory))))))))

; UI-178: The list of Conversations, "a Conversation started there is started as from that buffer"
; IO-153: What an Extension can do with a Conversation, Each field: from
(defun emacs-as-harness-list--start-from ()
  "What a Conversation started where point is, is started as from."
  (if-let* ((row (emacs-as-harness-list--row-at-point)))
      (car row)
    (car emacs-as-harness-list--from)))

; UI-178: The list of Conversations, "each opened by RET"
; UC-108: Follow several Conversations at once, Main success scenario step 2
(defun emacs-as-harness-list-open ()
  "Open the view of the Conversation on whose line point is."
  (interactive)
  (when-let* ((session-id (emacs-as-harness-list-session-id-at-point)))
    (emacs-as-harness-views-open session-id)))

; UI-185: The command that forks a Conversation, "or on its line in the list"
; UI-186: The command that reviews a Worktree's changes, "or on its line in the list"
(define-minor-mode emacs-as-harness-list-mode
  "Mode of the list of Conversations."
  :interactive nil)

; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; UI-178: The list of Conversations, "one to a line, each opened by RET"
; UI-177: The command that stops a Conversation, "C-c C-k runs it in the view and in the list"
(defvar-keymap emacs-as-harness-list-map
  :doc "Keys of the list of Conversations."
  :parent special-mode-map
  "RET" #'emacs-as-harness-list-open
  "C-c C-k" #'emacs-as-harness-stop-conversation)

; UI-178: The list of Conversations, "when the user runs the command emacs-as-harness-list-conversations"
; UC-108: Follow several Conversations at once, Main success scenario step 1
;;;###autoload
(defun emacs-as-harness-list-conversations ()
  "List the Conversations opened in the running Emacs."
  (interactive)
  (let ((buffer (if (buffer-live-p emacs-as-harness-list--buffer)
                    emacs-as-harness-list--buffer
                  (setq emacs-as-harness-list--buffer
                        (get-buffer-create "*Conversations*")))))
    ; UI-178: The list of Conversations, "that of the buffer the command was last run from"
    (unless (eq (current-buffer) buffer)
      (setq emacs-as-harness-list--from (cons (current-buffer) default-directory)))
    (pop-to-buffer buffer)
    (unless (etaf-runtime-for-buffer buffer)
      (setq emacs-as-harness-list--rows nil)
      (etaf-set-value emacs-as-harness-list--items (emacs-as-harness-list--projects))
      (etaf-mount buffer (etaf-view (emacs-as-harness-list-view)))
      ; ETAF, a text application framework for Emacs, In a list, ETAF's keys leave point where it is, unless they are taken out
      (setq-local emulation-mode-map-alists
                  (remq 'etaf--keys-alist emulation-mode-map-alists))
      (use-local-map emacs-as-harness-list-map)
      ; UI-185: The command that forks a Conversation, "or on its line in the list"
      (emacs-as-harness-list-mode)
      ; IO-153: What an Extension can do with a Conversation, Each field: at
      (setq-local emacs-as-harness-session-id-at-point-function
                  #'emacs-as-harness-list-session-id-at-point)
      ; IO-153: What an Extension can do with a Conversation, Each field: from
      (setq-local emacs-as-harness-start-from-function
                  #'emacs-as-harness-list--start-from)
      ; UI-178: The list of Conversations, "The list's directory is the root of the Project"
      (add-hook 'post-command-hook #'emacs-as-harness-list--set-directory nil t))
    (emacs-as-harness-list--set-directory)))

; UI-178: The list of Conversations, "each opened by RET"
; ETAF, a text application framework for Emacs, A list with no scrolling Host keeps point on its line, but not where a group comes above
(defun emacs-as-harness-list--place (position)
  "What finds the line POSITION is on again, with its column, or nil.
That is the session_id of a Conversation's line.  A name, and the empty line
above it, are told by a Conversation under them."
  (save-excursion
    (goto-char position)
    (when-let* ((ref (emacs-as-harness-list--ref)))
      (let* ((name (symbol-name ref))
             (group (string-remove-prefix "gap " name))
             (under (car (seq-find (lambda (row) (equal (nth 4 row) group))
                                   emacs-as-harness-list--rows))))
        (list (or under name)
              (and under (if (equal name group) "" "gap "))
              (current-column))))))

; ETAF, a text application framework for Emacs, In a list, ETAF's keys leave point where it is, unless they are taken out
; UI-178: The list of Conversations, "or under the [[UL-7][Buffer]] they are about" and "keeps the list up to date while it is shown"
(defun emacs-as-harness-list--position (place)
  "Where PLACE, as `emacs-as-harness-list--place' gives it, is now."
  (pcase-let* ((`(,id ,before ,column) place)
               ; UI-178: The list of Conversations, "or under the [[UL-7][Buffer]] they are about"
               (ref (if before
                        (concat before (nth 4 (assoc id emacs-as-harness-list--rows)))
                      id)))
    (save-excursion
      (when-let* ((found (etaf-host-ref-position
                          (etaf-runtime-for-buffer (current-buffer)) (intern ref))))
        (goto-char found))
      (move-to-column column)
      (point))))

; ETAF, a text application framework for Emacs, A list with no scrolling Host keeps point on its line, but not where a group comes above
(defun emacs-as-harness-list--keeping-places (change)
  "Call CHANGE, which changes the list, the current Buffer.
Point stays on its line, in the Buffer and in each window."
  (let ((place (emacs-as-harness-list--place (point)))
        (places (mapcar (lambda (window)
                          (cons window (emacs-as-harness-list--place
                                        (window-point window))))
                        (get-buffer-window-list nil nil t))))
    (funcall change)
    (when place
      (goto-char (emacs-as-harness-list--position place)))
    (pcase-dolist (`(,window . ,place) places)
      (when place
        (set-window-point window (emacs-as-harness-list--position place))))))

; UI-178: The list of Conversations, "keeps the list up to date while it is shown" and "each opened by RET"
; UC-108: Follow several Conversations at once, Main success scenario steps 1 and 2
; IO-133: The events an Extension can follow, Each field: session-id
; ETAF, a text application framework for Emacs, A view of messages follows its newest text, and stays where the user scrolled
; ETAF, a text application framework for Emacs, A list with no scrolling Host keeps point on its line, but not where a group comes above
(defun emacs-as-harness-list--follow (event)
  "Bring the list, where there is one, up to date with what EVENT tells of.
Point stays on its line, in the Buffer and in each window."
  ; UI-178: The list of Conversations
  (when-let* (((not (eq (plist-get event :type) 'writing)))
              (runtime (etaf-runtime-for-buffer
                        emacs-as-harness-list--buffer)))
    (with-current-buffer (etaf-runtime-buffer runtime)
      (emacs-as-harness-list--keeping-places
       (lambda ()
         (etaf-set-value emacs-as-harness-list--items
                         (emacs-as-harness-list--projects
                          (plist-get event :session-id)))))
      ; UI-178: The list of Conversations, "The list's directory is the root of the Project"
      (emacs-as-harness-list--set-directory))))

; UI-178: The list of Conversations, "also where that changes"
(defun emacs-as-harness-list--resize (&rest _)
  "Cut the lines of the list anew where its narrowest window is another."
  (when-let* ((width (emacs-as-harness-list--narrowest))
              ((not (equal width (etaf-untracked (etaf-value emacs-as-harness-list--width)))))
              (runtime (etaf-runtime-for-buffer
                        emacs-as-harness-list--buffer)))
    (with-current-buffer (etaf-runtime-buffer runtime)
      (emacs-as-harness-list--keeping-places
       (lambda ()
         (etaf-set-value emacs-as-harness-list--width width))))))

; UI-178: The list of Conversations, "also where that changes"
(add-hook 'window-size-change-functions #'emacs-as-harness-list--resize)
(add-hook 'window-buffer-change-functions #'emacs-as-harness-list--resize)
(add-hook 'after-delete-frame-functions #'emacs-as-harness-list--resize)

; IO-133: The events an Extension can follow
; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(add-hook 'emacs-as-harness-event-functions #'emacs-as-harness-list--follow)

; ADR-16: Build the harness's own features as Extensions, Decision
; IO-153: What an Extension can do with a Conversation, Each field: at
(defun emacs-as-harness-list-unload-function ()
  "Take the list off the hooks and kill its Buffer, and let the unloading go on."
  ; UI-178: The list of Conversations, "keeps the list up to date while it is shown"
  (when (buffer-live-p emacs-as-harness-list--buffer)
    (kill-buffer emacs-as-harness-list--buffer))
  (remove-hook 'window-size-change-functions #'emacs-as-harness-list--resize)
  (remove-hook 'window-buffer-change-functions #'emacs-as-harness-list--resize)
  (remove-hook 'after-delete-frame-functions #'emacs-as-harness-list--resize)
  (remove-hook 'emacs-as-harness-event-functions #'emacs-as-harness-list--follow)
  nil)

(provide 'emacs-as-harness-list)
;;; emacs-as-harness-list.el ends here
