;;; test-home.el --- Give the tests a home folder of their own -*- lexical-binding: t -*-

;;; Code:

; A test that reaches the user's Emacs folder
(when noninteractive
  (let ((home (file-name-as-directory (make-temp-file "emacs-as-harness-test-" t))))
    ; A process started under another HOME
    (dolist (buffer (buffer-list))
      (with-current-buffer buffer
        (setq default-directory (expand-file-name default-directory))))
    (setenv "HOME" (directory-file-name home))
    (setq abbreviated-home-dir nil)
    (add-hook 'kill-emacs-hook (lambda () (ignore-errors (delete-directory home t))))))

(provide 'test-home)
;;; test-home.el ends here
