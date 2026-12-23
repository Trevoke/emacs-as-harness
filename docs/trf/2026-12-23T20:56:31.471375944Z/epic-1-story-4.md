---
reviewed: false
---

# Tasks

What Emacs has for each Tool, as ADR-15 asks, was tried first: knowledge base, Describing the running Emacs from Emacs Lisp.

## Task 1: List the Buffers with list_buffers

The model gets the name, major mode, and file of each Buffer. Emacs gives them with buffer-list; list-buffers-noselect makes a Buffer of its own, and a table for people.

Records:
- BR-11: list_buffers names Emacs buffers and refuses undeclared operations, Rule and Examples 1 and 2
- IO-50: Arguments and results of the inspection Tools, Format, and Each field: description, content, and length
- UC-54: Get the model's answer in a Conversation, Main success scenario step 2
- ADR-15: Use what Emacs and its packages have before writing our own

## Task 2: Describe a key with describe_key

The model gets the name of the command a key sequence runs, in a Buffer or globally, and its documentation. Emacs gives the command with kbd, key-binding, lookup-key, and command-remapping, and its documentation with describe-function-1, which task 3 uses too; describe-key shows a window and changes the user's help history.

To look at in its plan: describe-function-1 writing to a temporary Buffer, with nothing autoloaded and none of its hook's functions called; the loaddefs.el it may visit, left neither as a Buffer nor in the user's recent files; `<tab>`, `<return>`, and `<backspace>`, which run what TAB, RET, and DEL run where they have no binding of their own.

Records:
- BR-14: describe_key describes key bindings and refuses undeclared operations, Rule and Examples 1 and 2
- IO-50: Arguments and results of the inspection Tools, Format, Each field: description, parameter descriptions, target, buffer, content, and length, and the paragraph on the writer
- BR-48: Emacs asks the user nothing of its own accord while a model answers
- ADR-15: Use what Emacs and its packages have before writing our own

## Task 3: Describe a command, function, macro, or variable with describe_symbol

The model gets the documentation of what a symbol names, the file it is defined in, and a variable's value, in a Buffer or by default. Emacs gives them with task 2's use of describe-function-1, with documentation-property, find-lisp-object-file-name, default-value, buffer-local-value, and cl-prin1; describe-symbol and describe-variable show a window and change the user's help history.

To look at in its plan: the record keeper's answer to the question below; print-circle, and print-length at the length of a content, since cl-print-to-string-with-limit shortens every list of more than 50 elements; a name looked up without making a symbol of it.

Records:
- BR-13: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule and Examples 1 and 2
- IO-50: Arguments and results of the inspection Tools, Format, Each field: description, parameter descriptions, target, buffer, content, and length, and the paragraph on the writer
- BR-48: Emacs asks the user nothing of its own accord while a model answers
- ADR-15: Use what Emacs and its packages have before writing our own

## Task 4: Read a Buffer with read_buffer

The model gets the text of a Buffer, or of some of its lines, what narrowing hides included, and the user's point and narrowing stay. Emacs gives it with save-restriction, widen, and buffer-substring-no-properties.

To look at in its plan: the record keeper's answer to the question below; the errors and the reading of lines read_file has, shared where they are the same; the length known before the text is copied.

Records:
- BR-7: read_buffer reads Emacs buffers and refuses undeclared operations, Rule and Examples 1 and 2
- IO-50: Arguments and results of the inspection Tools, Format, Each field: description, parameter descriptions, target, lines, content, and length, and the paragraph on the writer
- UC-54: Get the model's answer in a Conversation, Main success scenario step 2
- ADR-15: Use what Emacs and its packages have before writing our own

## Questions for the user story's batch

1. A Buffer or a variable that holds a password. UI-47: The question before a provider on another machine is used tells the user that a provider can be sent any Buffer or variable, and BR-51: Nothing goes to another machine without the user's agreement lets it be sent once they agree. BR-7 and BR-13 make no exception, no record speaks of passwords, and what a Tool gives is kept in the transcript too. Example: the user has ~/.authinfo open, where Emacs shows dots for the password. The model lists the Buffers and reads that one; the password goes to the provider, and into the transcript, in plain text. In the same way describe_symbol gives the value of a variable my-api-key the user set in their init file. The decision left open: do read_buffer and describe_symbol hold back what plainly holds a secret, or does the agreement to "any Buffer, variable" cover it? Recommendation: hold it back, simply. read_buffer gives an error for a Buffer that visits a file auth-sources names, or an encrypted one (.gpg); describe_symbol gives the documentation, and in place of the value that it is not shown, where the variable's name holds password, passwd, secret, or api-key. It catches the ordinary cases, not all. It needs a change of records: BR-7, BR-13, and the words of both in IO-50.

Tasks 1 and 2 do not wait for the answer; tasks 3 and 4 do.

## Known gaps until later work

- Until epic 2, what the model requests is seen only in the transcript.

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
