;;; take.el --- Take one picture of an Artifact, for take.py -*- lexical-binding: t -*-
;; The looks are those of the page's other pictures of Emacs.
(setq inhibit-startup-screen t frame-title-format "Emacs" ring-bell-function #'ignore
      create-lockfiles nil auto-save-default nil make-backup-files nil)
(menu-bar-mode -1) (tool-bar-mode -1) (scroll-bar-mode -1) (blink-cursor-mode -1) (tooltip-mode -1)
(set-fringe-mode 6)
(setq-default fringe-indicator-alist nil cursor-in-non-selected-windows nil)
(let ((dark (equal (getenv "SCHEME") "dark")))
  (setq frame-background-mode (if dark 'dark 'light))
  (set-face-attribute 'default nil :family "DejaVu Sans Mono" :height 150
                      :background (if dark "#000000" "#ffffff") :foreground (if dark "#e8e8e8" "#1a1a1a"))
  (set-face-attribute 'mode-line nil :box nil
                      :background (if dark "#404040" "#d0d0d0") :foreground (if dark "#fff" "#000"))
  (set-face-attribute 'mode-line-inactive nil :box nil
                      :background (if dark "#2c2c2c" "#e6e6e6") :foreground (if dark "#b0b0b0" "#505050")))

(add-to-list 'load-path (getenv "HARNESS"))
(setq emacs-as-harness-model "stand-in"
      emacs-as-harness-provider-endpoint (getenv "ENDPOINT"))
(require 'emacs-as-harness)
(require 'emacs-as-harness-views)

(defun take-until (done)
  "Let Emacs go on until DONE, or give up after 40 seconds"
  (with-timeout (40 (error "Too late"))
    (while (not (funcall done)) (accept-process-output nil 0.1))))

(defun take-picture ()
  "Ask, write half a message while the model works, and take the picture once it has answered"
  (apply #'set-frame-size nil (mapcar #'string-to-number (split-string (getenv "COLUMNS_LINES"))))
  (sit-for 0.5)
  (find-file (expand-file-name "bills.txt" (getenv "PROJECT")))
  (cl-letf (((symbol-function 'read-string) (lambda (&rest _) (getenv "ASKED"))))
    (emacs-as-harness-start-conversation))
  (let* ((id (car (emacs-as-harness-conversations)))
         (view (seq-find (lambda (buffer) (string-search id (buffer-name buffer))) (buffer-list))))
    (switch-to-buffer view)
    (delete-other-windows)
    (goto-char (point-max))
    (execute-kbd-macro (getenv "TYPED"))
    (take-until (lambda () (eq 'waiting (plist-get (emacs-as-harness-conversation id) :status))))
    (sit-for 1)
    (unless (and (eq view (window-buffer)) (eobp) (looking-back (regexp-quote (getenv "TYPED")) nil)
                 (= 2 (length (window-list))))
      (error "The Artifact is not beside the Conversation, or the message has changed"))
    (message nil)
    (redisplay t)
    (let ((coding-system-for-write 'binary))
      (write-region (x-export-frames nil 'png) nil (getenv "PICTURE") nil 'silent))))

(run-at-time 1 nil (lambda ()
                     (condition-case fault (take-picture)
                       (error (princ (format "%S\n" fault) #'external-debugging-output)))
                     (setq kill-emacs-query-functions nil)
                     (kill-emacs)))
