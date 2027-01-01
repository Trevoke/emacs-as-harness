;;; -*- lexical-binding: t -*-
; AGENTS.md, How we test, "A few acceptance tests prove that the whole works on real systems."
; AGENTS.md, How we test, "A new one needs the record keeper's agreement."
(require 'cl-lib)
(require 'e-unit)
(e-unit-initialize)
(require 'test-home)
(require 'doubles)
(require 'emacs-as-harness)
