;;; -*- lexical-binding: t -*-
; ADR-3: Realize the harness in Emacs Lisp, Decision
(defgroup emacs-as-harness nil
  "Emacs harness"
  :group 'emacs)

; BR-8: Session storage root is configurable through a defcustom, Rule
; DD-4: Session storage root defcustom, SessionStorageRoot doc comment
(defcustom emacs-as-harness-session-root "~/.emacs.d/emacs-as-harness/sessions/"
  "Session storage root"
  :type 'directory
  :group 'emacs-as-harness)

; BR-9: Raw API endpoint is configurable through a defcustom, Rule
; DD-6: Raw API endpoint defcustom, ProviderEndpoint doc comment
(defcustom emacs-as-harness-provider-endpoint "http://127.0.0.1:8080/v1"
  "Raw API endpoint"
  :type 'string
  :group 'emacs-as-harness)

; BR-10: Raw API model is configurable through a defcustom, Rule
; DD-7: Raw API model defcustom, ProviderModel doc comment
(defcustom emacs-as-harness-model nil
  "Raw API model"
  :type 'string
  :group 'emacs-as-harness)

; DD-4: Session storage root defcustom, SessionStorageRoot doc comment
; ADR-2: Keep canonical transcripts outside the Project, Decision
(defun emacs-as-harness--session-root ()
  "Session storage root"
  (expand-file-name emacs-as-harness-session-root))

(provide 'emacs-as-harness)
