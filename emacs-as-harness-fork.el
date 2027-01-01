;;; emacs-as-harness-fork.el --- Fork a Conversation with its files -*- lexical-binding: t -*-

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

; ADR-16: Build the harness's own features as Extensions, Decision
(require 'emacs-as-harness)
(require 'emacs-as-harness-views)

; UI-185: The command that forks a Conversation, "at the answer at point, or at the last answer where point is on none"
(defun emacs-as-harness-fork--answer-place (messages count)
  "Where in MESSAGES the answer to fork at is, or nil where there is none.
COUNT is how many shown messages of the model there are up to the one point is
on, or nil where point is on none."
  (let ((at (and count
                 (nth (1- count)
                      (seq-filter (lambda (message)
                                    (and (equal (cdr (assq 'role message)) "assistant")
                                         (emacs-as-harness--text-shown-p message)))
                                  messages)))))
    (if (and at (emacs-as-harness--answer-p at))
        (cl-position at messages :test #'eq)
      (cl-position-if #'emacs-as-harness--answer-p messages :from-end t))))

; UC-97: Fork a conversation with its files, Main success scenario step 2 and Extension 1a
; IO-25: Where a Snapshot is kept, Format
; IO-93: Where a Worktree and its branch are, the paragraph on the writer
; UI-143: The reply where a Conversation cannot be forked, case 2
(defun emacs-as-harness-fork--commits (root ref)
  "What a fork at the answer with the Snapshot REF, in ROOT, is made of.
Return (BEGIN . SNAPSHOT), the commit its branch begins with and that of its
files, or nil where there is no Snapshot."
  (when (and ref (string-match "\\`refs/emacs-as-harness/\\([^/]+\\)/" ref))
    (let ((source (match-string 1 ref)))
      (condition-case failure
          (pcase-let ((`(,status ,output ,errors)
                       (emacs-as-harness--run-git root nil "rev-parse" "-q" "--verify"
                                                  "--end-of-options" (concat ref "^{commit}"))))
            (unless (eql status 1)
              (unless (eql status 0)
                (error "%s" (emacs-as-harness--git-words output errors)))
              (let ((snapshot (emacs-as-harness--git-id output)))
                (cons (or (apply #'emacs-as-harness--last-own-commit root snapshot "--skip=1"
                                 ; IO-93: Where a Worktree and its branch are, the paragraph on the writer
                                 (and (not (emacs-as-harness--worktree source root))
                                      (emacs-as-harness--head root)
                                      '("--not" "HEAD" "--not")))
                          snapshot)
                      snapshot))))
        (error (error "Cannot fork here: %s."
                      (string-remove-suffix "." (error-message-string failure))))))))

; IO-147: Canonical Org transcript encoding, Format and Each section
; IO-138: Canonical transcript message encoding, Format and Each field
; IO-140: Canonical transcript Tool call encoding, Format and the paragraph on the writer
; IO-27: Canonical transcript fork encoding, Format and Each field
; UC-97: Fork a conversation with its files, Main success scenario step 3
(defun emacs-as-harness-fork--write (transcript messages source provider)
  "Give the empty TRANSCRIPT the MESSAGES of a fork of SOURCE, in one write.
PROVIDER is the name SOURCE's transcript has for its last provider, or nil."
  (let ((coding-system-for-read 'utf-8)
        (coding-system-for-write 'utf-8-unix)
        (calls nil))
    (with-temp-buffer
      (insert-file-contents transcript)
      ; IO-147: Canonical Org transcript encoding, Each section: PROVIDER
      (emacs-as-harness--put-provider provider)
      (emacs-as-harness--goto-section-end "Tool calls")
      (dolist (message messages)
        (let-alist message
          (unless (equal .role "tool")
            ; IO-138: Canonical transcript message encoding, "a fork's transcript has them all in the new form, and takes the thinking over with the messages"
            (emacs-as-harness--insert-message-here .role .content .tool_calls .snapshot
                                                   .thinking .cut_off .buffers))))
      (emacs-as-harness--goto-section-end "Approvals")
      (dolist (message messages)
        (let-alist message
          (if (equal .role "tool")
              (let* ((call (pop calls))
                     (id (gethash "id" call))
                     (function (gethash "function" call))
                     (request (emacs-as-harness--tool-request
                               id (gethash "name" function) (gethash "arguments" function))))
                (dolist (text (list (cdr (assq 'content request)) .content))
                  (apply #'emacs-as-harness--insert-entry-here
                         (emacs-as-harness--tool-fields id text))))
            (setq calls (append .tool_calls nil)))))
      (emacs-as-harness--insert-drawer
       nil "source_session_id" source
       "source_answer" (number-to-string (seq-count #'emacs-as-harness--answer-p messages)))
      (emacs-as-harness--replace-file transcript))))

; UC-97: Fork a conversation with its files, Main success scenario steps 2 to 4, and Extensions 2a and 2b
; IO-9: Raw API session identifier generation, Format
; IO-133: The events an Extension can follow, Each field: type
; BR-83: The default provider answers unless the user chooses another, Rule and Example 6
; UI-124: The reply where an ignored file is not copied
(defun emacs-as-harness-fork--make (source messages commits)
  "Make the fork of SOURCE with MESSAGES and the files of COMMITS, and open it.
Signal an error that says what the user is told where it cannot be made."
  (let* ((session-id (emacs-as-harness--new-session-id))
         (root (emacs-as-harness--conversation-root source))
         (path (emacs-as-harness--transcript-path session-id))
         (cannot (format "Cannot fork here: %s cannot be created."
                         (abbreviate-file-name path)))
         (worktree nil)
         (not-copied nil)
         (written nil)
         (inhibit-quit inhibit-quit))
    ; UC-97: Fork a conversation with its files, Extension 2b
    (condition-case nil
        (emacs-as-harness--write-canonical-transcript session-id root)
      (error (error "%s" cannot)))
    ; UC-97: Fork a conversation with its files, Extension 2a
    (unwind-protect
        (progn
          (setq worktree (emacs-as-harness--make-worktree
                          session-id root nil commits
                          (lambda (files) (setq not-copied files))))
          (condition-case nil
              (emacs-as-harness-fork--write
               path messages (emacs-as-harness--conversation-session-id source)
               (emacs-as-harness--conversation-last-provider source))
            (error (error "%s" cannot)))
          ; UC-97: Fork a conversation with its files, Main success scenario step 4
          (setq inhibit-quit t
                written t))
      (unless written
        (let ((inhibit-quit t))
          (when worktree
            (emacs-as-harness--remove-worktree session-id root))
          (delete-file path))))
    (emacs-as-harness--resume path (emacs-as-harness--conversation-provider source) 'forked)
    ; UI-124: The reply where an ignored file is not copied
    (when not-copied
      (message "%s" (emacs-as-harness--not-copied-words not-copied)))))

; UC-97: Fork a conversation with its files, Main success scenario steps 1 and 2, and Extension 1a
; UI-143: The reply where a Conversation cannot be forked, its words and cases 1 and 4
; ADR-16: Build the harness's own features as Extensions, Decision
(defun emacs-as-harness-fork--at (session-id count)
  "Fork the open Conversation of SESSION-ID at an answer.
COUNT is as for `emacs-as-harness-fork--answer-place'."
  (let* ((source (cdr (assoc session-id emacs-as-harness--conversations)))
         (messages (emacs-as-harness--conversation-messages source))
         (at (emacs-as-harness-fork--answer-place messages count)))
    (if (not at)
        (message "Cannot fork here: there is no answer yet.")
      (condition-case failure
          (if-let* ((commits (emacs-as-harness-fork--commits
                              (emacs-as-harness--conversation-root source)
                              (cdr (assq 'snapshot (nth at messages))))))
              (emacs-as-harness-fork--make source (seq-take messages (1+ at)) commits)
            (message "Cannot fork here: no files were saved at this answer."))
        (error (message "%s" (error-message-string failure)))))))

; UI-185: The command that forks a Conversation, "at the answer at point, or at the last answer where point is on none"
(defun emacs-as-harness-fork--answers-to-point ()
  "How many messages of the model are shown up to the one point is on.
Nil where point is on none."
  (when-let* ((items emacs-as-harness-views--items)
              (at (cl-position-if (lambda (entry) (<= (pos-bol) (cdr entry))) items))
              ((equal (car-safe (car (nth at items))) "assistant")))
    (cl-count "assistant" (seq-take items (1+ at))
              :key (lambda (entry) (car-safe (car entry)))
              :test #'equal)))

; UI-185: The command that forks a Conversation, its words and example
; UC-97: Fork a conversation with its files, Main success scenario step 1
; ADR-16: Build the harness's own features as Extensions, Decision
; UI-166: The Artifact of a table or a chart, "with point on no answer"
(defun emacs-as-harness-fork-conversation ()
  "Fork the Conversation shown here or on this line, at point's answer or the last."
  (interactive nil emacs-as-harness-views-mode emacs-as-harness-artifacts-mode
               emacs-as-harness-list-mode)
  (if-let* ((session-id (emacs-as-harness--conversation-here)))
      (emacs-as-harness-fork--at session-id (emacs-as-harness-fork--answers-to-point))
    ; UI-131: The reply once a Worktree is removed, or not, case 4
    (message "There is no Conversation here.")))

; UI-185: The command that forks a Conversation, "where C-c C-f runs it"
(keymap-set emacs-as-harness-views-mode-map "C-c C-f" #'emacs-as-harness-fork-conversation)

(provide 'emacs-as-harness-fork)
;;; emacs-as-harness-fork.el ends here
