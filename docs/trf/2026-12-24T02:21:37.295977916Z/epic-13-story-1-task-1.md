---
carried-out: 7de19bd 40f83c1
reviewed: f9427ab
---

After the install, each command of the harness is there without a `require`, and Emacs knows what the package needs.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** Run in GNU Emacs 31.1 on commit 3ca501c, in a clone, with a throwaway HOME; installed with quelpa 20261125.1141 from that clone, with ETAF 0.3.33 from its archive:

- package.el and quelpa do all that **UC-113: Install the harness** has of an install. They read what is needed from the header of `emacs-as-harness.el`, make the autoloads from the `;;;###autoload` lines, compile, and load again, over an Emacs in use, the files that it had loaded. The harness gets no code for any of it.
- The words in Extensions 2a and 2b are Emacs's own: "Package `etaf' (version 0.3.27) is unavailable", and "This package requires Emacs version 32.1" where the header asked for 32.1. quelpa installed nothing in either case.
- With the lines of steps 1 to 4, each of the twelve commands and `emacs-as-harness-load-extensions` loaded what it needs in a fresh Emacs, in 0.08 to 0.11 seconds. ETAF was loaded by the command that lists alone. In a terminal, after a restart, a Conversation opened in its view and got its answer, and the list showed it.
- An autoload of the core's file alone is not enough: `(emacs-as-harness-load-extensions)` in an init file loads the views only where an Extension is listed. The core would then be loaded, its commands defined, and a Conversation started without a view.
- A plain `;;;###autoload` above a command of the core would name the core's file. The form can be written out in another file instead, and then has no docstring; C-h f loads the file and shows the real one.
- `views-use-of-the-core-what-an-extension-can` asserts that the core's file does not hold "etaf". Package-Requires has to stand there, since package.el reads it from the file with the package's name. No other test failed for the changes. Run by hand under a UTF-8 locale a few fail by the quotation marks in Emacs's messages; with LANG=C they pass.
- package-vc compiles each `.el` file below the repository, tests included. It passes over what a file `.elpaignore` names; with two lines there it compiled the harness's ten files and no test. quelpa takes the files its recipe names and needs no such file.
- An upgrade from 3ca501c to these lines, with a Conversation whose model was answering: the answer came, the next message was sent and answered, and the list showed it. The old version's folder was gone, and the harness went by the new one.
- With `provide` in the Tools' file, `unload-feature` for each file left no more than 4 of 675 functions, and the command that starts a Conversation was an autoload again. Nothing unloads them in an upgrade.

## Steps

1. `emacs-as-harness.el` gets the head and foot of a package. (**ADR-30: Ship the harness as one Emacs package, from its own repository**, Decision; **ADR-31: Show the list of Conversations and other panels with ETAF, apart from the core**, Consequences, "states the version of ETAF it needs at least".)
   - First line: `;;; emacs-as-harness.el --- Conversations with a language model in Emacs -*- lexical-binding: t -*-`
   - After the copyright line and an empty line:

     ```
     ;; Author: Aldric Giacomoni
     ;; Version: 0.1.0
     ;; Package-Requires: ((emacs "31.1") (etaf "0.3.27"))
     ;; Keywords: tools, convenience
     ;; URL: https://github.com/Trevoke/emacs-as-harness
     ```

   - After the licence:

     ```
     ;;; Commentary:

     ;; A language model works inside the Emacs you have open: it reads your
     ;; Buffers and files, edits in a Git worktree of its own, and can extend
     ;; Emacs itself once you have read the code and approved it.
     ;;
     ;; Start with M-x emacs-as-harness-start-conversation.  How to set your
     ;; server, and what the model can see, is at the URL above.

     ;;; Code:
     ```

   - Last line: `;;; emacs-as-harness.el ends here`

   The version is the Elkfile's. quelpa gives its packages the date of the commit in its place, so no step of the work has to raise it.

2. `emacs-as-harness-tools.el` gets a first line with a summary, "The Tools of the harness", `;;; Code:`, `(provide 'emacs-as-harness-tools)`, and its last line. The core goes on loading it with `load`. (**ADR-16: Build the harness's own features as Extensions**, Decision.)

3. In `emacs-as-harness-views.el`, above its first `require`, one line for each command that the views, or what they load, define, in this form (**UC-113**, Success guarantee; **ADR-19: Show a Conversation as ordinary Emacs text, apart from the core**, Decision):

   ```
   ;;;###autoload (autoload 'emacs-as-harness-start-conversation "emacs-as-harness-views" nil t)
   ```

   They are:

   | Command | Record |
   |---|---|
   | emacs-as-harness-start-conversation | UI-168: The command that starts a Conversation |
   | emacs-as-harness-start-change | UI-32: The command that starts a Conversation that can edit |
   | emacs-as-harness-resume-conversation | UI-158: The command that resumes a Conversation |
   | emacs-as-harness-stop-conversation | UI-177: The command that stops a Conversation |
   | emacs-as-harness-fork-conversation | UI-103: The command that forks a Conversation |
   | emacs-as-harness-review | UI-105: The command that reviews a Worktree's changes |
   | emacs-as-harness-remove-worktree | UI-19: The command that removes a Worktree |
   | emacs-as-harness-undo-change | UI-85: The command that undoes a change to Emacs |
   | emacs-as-harness-build-extension | UI-128: The command that has an Extension built |
   | emacs-as-harness-load-extension | UI-144: The command that loads an Extension's file as it is now |
   | emacs-as-harness-toggle-extensions | UI-96: The command that turns Extensions off |

   And one for `emacs-as-harness-load-extensions`, without the last `nil t`, as it is no command. (**IO-98: Which Extensions are loaded when Emacs starts**, Each field: line.) Its docstring loses ", after the harness is loaded".

4. In `emacs-as-harness-list.el`, a plain `;;;###autoload` above `emacs-as-harness-list-conversations`. The line "Versions tried" goes: the header states the version now. (**UI-178: The list of Conversations**; **ADR-31**, Consequences.)

5. A file `.elpaignore` at the root, with the two lines `site-src` and `test`. (**ADR-30**, Consequences, "no records, documents, site, or tests".)

6. Tests, in a new file `test/emacs-as-harness-package-test.el`, each seen failing first. How to write them is in docs/knowledge-base/writing-tests.org. They read files, and start no server, program, or Git.
   - The autoloads: `loaddefs-generate` writes those of the harness's folder to a file in a temporary folder, and the `autoload` forms in it are compared, whole and sorted, with a table of the twelve commands and the one function: its name, the file it loads, and whether it is a command. Each row of the table cites its record. It gives the list's file with a path, since the file it writes is elsewhere: compare the name alone. (**UC-113**, Success guarantee.)
   - The needs: `package-buffer-info` on `emacs-as-harness.el` gives the two needs of step 1. Every feature that a form `(require '…)` at the top of one of the harness's files names is the harness's own, lies below `lisp-directory`, or is a package the header names; and ETAF is the only such package. It holds also where ETAF is not on the load path. (**ADR-30**, Decision; **ADR-31**, Consequences.)
   - Each of the harness's files has a summary by `lm-summary`, and a `provide` of its own name.
   - In `test/emacs-as-harness-views-test.el`, `views-use-of-the-core-what-an-extension-can` looks at the core's file from `;;; Code:` on, for "the core names neither the views, the list, nor ETAF". What it asserts of the code stays. (**ADR-19**, Decision; **ADR-31**, Decision.)

7. docs/knowledge-base/ gets a file `emacs-packages.org`, with the facts above that a later task can need, each with the code that shows it and its output: which file an autoload has to name, what `.elpaignore` does for package-vc, what an upgrade loads again, that quelpa waits for ever without `tar`, and that it says nothing where it cannot fetch MELPA's recipes.

8. Cite the records over what reifies them. Run `elk test` and `elk test-4x`.

9. Try it: install the commit with quelpa from a clone, in a throwaway HOME, and run `emacs-as-harness-start-conversation`, `emacs-as-harness-list-conversations`, and `emacs-as-harness-toggle-extensions` with M-x, each in an Emacs started anew. The whole trial is story 4's.

## Known, and left

- The compiler warns three times: of a variable not used, a docstring wider than 80 characters, and `cl-member-if`, which is obsolete as of Emacs 31.1. The user sees that in *Compile-Log*, and nothing fails.
- package-vc, where ETAF cannot be had, fetches the harness all the same, does not activate it, and says so. quelpa installs nothing, as **UC-113**, Extension 2a has it.
