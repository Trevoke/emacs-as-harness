;;; emacs-as-harness-review.el --- The review of a Worktree's changes -*- lexical-binding: t -*-

;;; Code:

; ADR-16: Build the harness's own features as Extensions, Decision
(require 'emacs-as-harness)
(require 'emacs-as-harness-escape)
(require 'emacs-as-harness-views)

(defvar-local emacs-as-harness-review--session-id nil
  "The session_id of the Conversation whose review the Buffer is.")

; UC-71: Merge a Worktree's changes into the project, Extension 2b
(defvar-local emacs-as-harness-review--tree nil
  "The tree of the files the review shows.")

; UC-71: Merge a Worktree's changes into the project, Stakeholders and interests, i1
(defvar-local emacs-as-harness-review--tick nil
  "The `buffer-chars-modified-tick' of the review as it was filled.")

; UC-71: Merge a Worktree's changes into the project, Main success scenario step 3
(defvar-local emacs-as-harness-review--branch nil
  "The branch the review names.")

; UI-114: The review of a Worktree's changes, "with C-c C-k goes to the field of the [[UL-1][Conversation]]'s view"
(defun emacs-as-harness-review-comment ()
  "Go to the field of the view of the Conversation whose changes are shown."
  (interactive nil emacs-as-harness-review-mode)
  (emacs-as-harness-views-open emacs-as-harness-review--session-id)
  (goto-char (point-max)))

; UI-114: The review of a Worktree's changes, "The user merges with C-c C-c"
(defun emacs-as-harness-review-merge ()
  "Say that merging is not built."
  (interactive nil emacs-as-harness-review-mode)
  (message "Merging is not built yet."))

; UI-114: The review of a Worktree's changes, its words
; Git snapshots of a working tree, Keys and commands in a review
(defvar-keymap emacs-as-harness-review-mode-map
  :doc "Keys of the review of a Worktree's changes."
  "C-c C-c" #'emacs-as-harness-review-merge
  "C-c C-k" #'emacs-as-harness-review-comment
  "C-c C-r" #'emacs-as-harness-review
  "g" #'emacs-as-harness-review
  "<remap> <diff-hunk-kill>" #'undefined
  "<remap> <diff-file-kill>" #'undefined)

(define-minor-mode emacs-as-harness-review-mode
  "Mode of the review of a Worktree's changes."
  :interactive nil)

; UI-114: The review of a Worktree's changes, its words and cases 1, 3, and 4
; UC-71: Merge a Worktree's changes into the project, Stakeholders and interests, i1
; Git snapshots of a working tree, What can keep a change out of a diff of two trees, or take lines from it
; Git snapshots of a working tree, A diff can leave out what a model wrote
(defun emacs-as-harness-review--text (worktree base tree branch)
  "What the review of WORKTREE says of TREE against BASE, for BRANCH."
  (cl-flet ((git (&rest arguments)
              (let ((coding-system-for-read 'utf-8-unix))
                (apply #'emacs-as-harness--git worktree '("GIT_DIFF_OPTS")
                       "-c" "core.quotePath=false" "-c" "diff.orderFile=/dev/null"
                       arguments))))
    (let* ((diff (lambda (&rest options)
                   (apply #'git "diff" "--no-renames" "--ignore-submodules=none"
                          (append options (list base tree)))))
           (files (length (split-string (funcall diff "--name-only" "-z") "\0" t)))
           (ignored (split-string (git "ls-files" "-o" "-i" "--exclude-standard" "-z") "\0" t)))
      (concat
       (if (= files 0)
           "No changes.\n"
         (format "%d %s changed for %s — C-c C-c merge, C-c C-k comment\n"
                 files (if (= files 1) "file" "files") branch))
       (when ignored
         (format "Left out, since Git ignores them: %s%s\n"
                 (mapconcat #'emacs-as-harness-escape-unseen (take 5 ignored) ", ")
                 (if (length> ignored 5) (format " and %d more" (- (length ignored) 5)) "")))
       (when (> files 0)
         (concat "\n"
                 (funcall diff "--text" "--no-ext-diff" "--no-textconv" "--no-color"
                          "--unified=3" "--submodule=short"
                          "--src-prefix=a/" "--dst-prefix=b/")))))))

; UI-114: The review of a Worktree's changes, "A character of the diff that cannot be seen, or that turns the direction of the text, is shown by its number"
; UI-100: The question before an Extension of one file is loaded, "line breaks, spaces, and tabs are shown as they are"
(defun emacs-as-harness-review--show-unseen ()
  "Draw each character of the Buffer that cannot be seen as its number.
The text of the Buffer stays as it is."
  (save-excursion
    (goto-char (point-min))
    (let ((known (make-hash-table :test #'equal)))
      (while (re-search-forward "[^\n\t -~]" nil t)
        (let* ((at (1- (point)))
               (char (char-after at))
               (context (if (= char #xfe0f)
                            (buffer-substring-no-properties
                             (max (point-min) (1- at)) (min (point-max) (+ at 2)))
                          (string char)))
               (number (format "\\N{U+%04X}" char)))
          (when (eq 'yes (with-memoization (gethash context known)
                          (if (string-search number
                                             (emacs-as-harness-escape-widthless
                                              (emacs-as-harness-escape-unseen context t)))
                              'yes 'no)))
            (overlay-put (make-overlay at (point)) 'display number)))))))

; UC-71: Merge a Worktree's changes into the project, Main success scenario step 1 and Minimal guarantee
; UI-105: The command that reviews a Worktree's changes
; UI-114: The review of a Worktree's changes, its words and cases 2 and 5
; IO-84: Where a Worktree and its branch are, Format
(defun emacs-as-harness-review ()
  "Show the changes of the Conversation's Worktree as one diff."
  (interactive nil emacs-as-harness-views-mode emacs-as-harness-review-mode)
  (let ((session-id (or emacs-as-harness-review--session-id emacs-as-harness-view-session-id)))
    (cl-check-type session-id string)
    (let* ((root (plist-get (emacs-as-harness-conversation session-id) :root))
           (worktree (emacs-as-harness--worktree session-id root)))
      (if (not worktree)
          (message "This Conversation has no Worktree.")
        (let* ((worktree (file-name-as-directory worktree))
               ; UI-114: The review of a Worktree's changes, "against the files as they were when the Worktree was made, or last merged"
               ; Git snapshots of a working tree, Finding what a Worktree was last merged at
               (found (emacs-as-harness--git
                       worktree nil "rev-list" "-1" "--first-parent"
                       "--committer=^emacs-as-harness <emacs-as-harness>" "HEAD"))
               (base (unless (string-blank-p found)
                       (emacs-as-harness--git-id found)))
               (tree (and base (emacs-as-harness--write-tree worktree)))
               ; UI-114: The review of a Worktree's changes, its words
               ; Git snapshots of a working tree, Keys and commands in a review
               (branch (and base
                            (string-trim-right
                             (or (ignore-errors
                                   (emacs-as-harness--git
                                    root nil "symbolic-ref" "-q" "--short" "HEAD"))
                                 (emacs-as-harness--git root nil "rev-parse" "--short" "HEAD")))))
               (text (if base
                         (emacs-as-harness-review--text worktree base tree branch)
                       ; UI-114: The review of a Worktree's changes, case 5
                       "No commit of the harness is left on this branch.\n"))
               (buffer (get-buffer-create (format "*review of %s*" session-id))))
          (with-current-buffer buffer
            (let ((inhibit-read-only t))
              ; UC-71: Merge a Worktree's changes into the project, Stakeholders and interests, i1
              (buffer-disable-undo)
              (delete-all-overlays)
              (erase-buffer)
              (insert text)
              (emacs-as-harness-review--show-unseen)
              (set-buffer-modified-p nil))
            (goto-char (point-min))
            ; Git snapshots of a working tree, Keys and commands in a review
            (setq buffer-read-only t)
            (diff-mode)
            ; Git snapshots of a working tree, diff-mode takes the user from a review to the file
            (setq default-directory worktree)
            (setq emacs-as-harness-review--session-id session-id
                  emacs-as-harness-review--tree tree
                  emacs-as-harness-review--branch branch)
            (emacs-as-harness-review-mode)
            (setq emacs-as-harness-review--tick (buffer-chars-modified-tick)))
          (unless (eq buffer (window-buffer))
            (pop-to-buffer buffer t)))))))

; UI-105: The command that reviews a Worktree's changes, "where C-c C-r runs it"
(keymap-set emacs-as-harness-views-mode-map "C-c C-r" #'emacs-as-harness-review)

(provide 'emacs-as-harness-review)
;;; emacs-as-harness-review.el ends here
