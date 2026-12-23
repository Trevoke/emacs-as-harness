---
reviewed: 3c6e347ac495e4e3d6c27ca4e3a0498eff9db0a7
---

# Tasks

What Emacs has for each Tool, as ADR-15 asks, was tried first: knowledge base, Describing the running Emacs from Emacs Lisp.

Tasks 1, list_buffers, and 2, describe_key, are carried out, at 20c2e20 and d349c65; their plans are in the folder 2026-12-23T20:56:31.471375944Z.

## Task 3: Describe a command, function, macro, or variable with describe_symbol

The model gets the documentation of what a symbol names, the file it is defined in, and a variable's value, in a Buffer or by default. Emacs gives them with task 2's use of describe-function-1, with documentation-property, find-lisp-object-file-name, default-value, buffer-local-value, and cl-prin1; describe-symbol and describe-variable show a window and change the user's help history.

To look at in its plan: print-circle, and print-length at the length of a content, since cl-print-to-string-with-limit shortens every list of more than 50 elements; a name looked up without making a symbol of it.

Records:
- BR-13: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule and Examples 1 and 2
- IO-52: Arguments and results of the inspection Tools, Format, Each field: description, parameter descriptions, target, buffer, content, and length, and the paragraph on the writer
- BR-48: Emacs asks the user nothing of its own accord while a model answers
- ADR-15: Use what Emacs and its packages have before writing our own

## Task 4: Read a Buffer with read_buffer

The model gets the text of a Buffer, or of some of its lines, what narrowing hides included, and the user's point and narrowing stay. Emacs gives it with save-restriction, widen, and buffer-substring-no-properties.

To look at in its plan: the error for a Buffer that visits a file auth-sources names, or one named .gpg, before any of its text is read, and how a file is found from an entry of auth-sources (knowledge base, Describing the running Emacs from Emacs Lisp, What auth-sources names); the errors and the reading of lines read_file has, shared where they are the same; the length known before the text is copied.

Records:
- BR-55: read_buffer reads Emacs buffers and refuses undeclared operations, Rule and Examples 1 to 4
- IO-52: Arguments and results of the inspection Tools, Format, Each field: description, parameter descriptions, target, lines, content, and length, and the paragraph on the writer
- UC-54: Get the model's answer in a Conversation, Main success scenario step 2
- ADR-15: Use what Emacs and its packages have before writing our own

## Questions for the user story's batch

Answered: the record keeper was asked what the Tools do with a Buffer or a variable that holds a password, and answered: begin by refusing password files and gpg files. BR-55: read_buffer reads Emacs buffers and refuses undeclared operations, and IO-52: Arguments and results of the inspection Tools, hold the answer, so task 4 waits for nothing.

Open, and no task waits for it:

There is none: the record keeper left read_file and read_code as they are when agreeing to TRF-40.

## Known gaps until later work

- Until epic 2, what the model requests is seen only in the transcript.
- By the record keeper's choice, describe_symbol gives the value of every variable, one that holds a key or a password among them.
- By the record keeper's choice, read_file and read_code give a file of passwords that is in the Project, as in a Project of dotfiles with authinfo in it (**BR-46: read_file reads Project files and refuses undeclared operations**).

## Rare cases, for the user story's review or its questions

- A Buffer whose name holds a tab or a line break gives a line of list_buffers that cannot be told apart.
- A variable whose value alone is over 100,000 characters, printed on one line, is left out by the cut after the last whole line; its documentation is given.
- A value with very much in it that is not one long list can keep Emacs busy while it is printed; C-g ends the Tool with an error.
- What a hash table holds is not given: Emacs's own describe-variable does not show it either.
- A Buffer narrowed with a label, as Emacs does while it shows very long lines, stays narrowed for read_buffer.
- A menu item's :filter is called when its key is looked up, as when the key is typed.
- A key translated in the middle of a sequence, such as `C-c <tab>`, is found only where it is bound as written.
- A library whose compiled file changed since it was loaded can be loaded again when a function's documentation is read from it.
- describe_key looks only in the global map where no Buffer is named, so it does not tell of keys bound in a major or minor mode.
- A Buffer another package makes in the moment a function is described, as by advice on Emacs's own help functions, is killed with the one Emacs opened.
- describe_symbol says that nil names nothing: the name is not told from one Emacs does not know.
- A variable the harness binds while a Tool runs, such as enable-local-variables, is given with that value.
- A variable that has a value only in some Buffer, and no documentation, is found only where that Buffer is named.
- A password in a Buffer that visits no such file, as where the user copied it there, is given by read_buffer.
- A file of auth-sources on another machine, by TRAMP, is not recognised; one named .gpg there is.
- A file that became a link to a file of passwords after its Buffer was opened is not recognised.
- A key whose prefix is an autoloaded keymap, such as `C-x C-k C-s`, has its library loaded as it is looked up, as when the key is typed.
- The review of the fixes, 79e9c0d to the last commit of this user story, was the foreman's own reading and a run of every test.

The record keeper's foreman, and no second reviewer, read the last fixes and ran every test, the real server's included.
