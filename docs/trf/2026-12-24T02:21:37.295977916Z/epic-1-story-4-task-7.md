---
carried-out: bf29205
---

A model can look for a command, function, macro, variable, or library of the running Emacs by a part of its name, with the read-only Tool apropos (TRF-90, `docs/proposals/apropos-draft.org`).

Tasks 1 to 6 of this user story are in older folders; see epic-1-story-4.md in the folder 2026-12-24T02:09:06.638054321Z. This plan rests on `docs/knowledge-base/emacs-describing.org`, heading "Finding names and libraries", and on `docs/knowledge-base/writing-tests.org`. Steps 2 to 5 were tried on a copy of f2b57a8, where they came to some 110 lines without comments.

What was looked at first (**ADR-15: Use what Emacs and its packages have before writing our own**, Decision):
- `apropos-parse-pattern` makes the regular expression, and `apropos-internal` finds the symbols. The command `apropos` itself writes a Buffer and shows it, has no kinds in one line, and names no libraries, so it is not called.
- `macrop`, `commandp`, and `documentation` tell the rest, and load nothing for an autoload.
- `locate-file-completion-table`, which completes the name in M-x find-library, lists README.md and .gitignore too, so the files are listed with `directory-files` and the suffixes of `get-load-suffixes`.
- `emacs-as-harness--cut-content` cuts the content.

## Steps

1. Move the citations to the successors TRF-90 gives, in the comments of `*.el` and `test/*.el`, alone, before anything else, with `sed -i -f /tmp/claude-1000/s/346669309136/scratchpad/moves90.sed`. The titles stay as they are. Look through the diff: only comments change. Run the tests.

2. Read the query as M-x apropos does: one without a character that is special in a regular expression is a list of words, split at blanks; any other is a regular expression. Give `apropos-parse-pattern` the one or the other. (**IO-109: Arguments and results of the inspection Tools**, Each field: query, and the paragraph on the writer.)
   - A query without a word gives the error 'No word list given', which are the words of M-x apropos. For one that is no regular expression, let Emacs's own error through; match it once against an empty text, so that it comes before anything else.
   - Bind the variables that `apropos-parse-pattern` sets, so that the user's own *Apropos* Buffer keeps its values. They need a `defvar` in our file, since apropos.el is loaded only by then.
   - Bind `case-fold-search` to t.

3. Find the names: symbols that are `fboundp` or `boundp`, and no keyword. Leave out those with "--", unless the query has it. Sort them by kind, then length, then name. (**BR-85: apropos finds names in Emacs and refuses undeclared operations**, Rule; **IO-109**, Each field: content.)

4. Write a line for each of the first 100: name, kind, ", variable" where it is a variable besides, and the first line of its documentation. Take the function's, else the variable's, as it is written, with no key put in. (**BR-85**, Examples 1 and 3; **IO-109**, Each field: content.)
   - `documentation` and `documentation-property` evaluate a documentation that is a form. So look first at what the property `function-documentation`, or `variable-documentation`, holds, for an alias of a variable at that of its variable too. It is a form unless it is nil, a text, a number, or a pair that begins with a text; it is then none, and neither function is called.
   - An error, or a blank first line, is none too.

5. List the libraries: in each directory of `load-path` that is an absolute name and can be opened, the files with a suffix Emacs loads, each name once, without its suffix. Leave out the names that end in -autoloads or -pkg, always, and those with "--" as in step 3. (**BR-85**, Example 4; **IO-109**, Each field: content.)
   - Do it with `file-name-handler-alist` nil, so that no remote directory is asked. The directories come from a small function of their own, which epic-1-story-4-task-8.md uses too.
   - A library is loaded where `load-history` has a file of its name. `featurep` does not know subr, startup, and some thirty others.
   - `emacs-as-harness--libraries` is there already, for something else; take another name.

6. Put the parts together, one to a line: the names, the line that says how many more match, the libraries; and 'Nothing matches [query]' where there is none of them. Declare the Tool beside describe_symbol, with the record's descriptions. The user's enabled Tools have it by default without more. (**IO-109**, Format, and Each field: description, parameter descriptions, content, and length; **UC-99: Get the model's answer in a Conversation**, Main success scenario step 2.)

7. Write these tests, and no more.
   - The declaration, as for read_buffer. (**IO-109**, Each field: description and parameter descriptions.)
   - One table of a query and its whole content, over names the test itself makes, all with one prefix, and a folder of its own in front of `load-path`. The names: a macro, a command that is a variable besides, two functions of one length, a variable with a value, a function and a variable whose documentation is a form that would set a flag, a keyword, one with "--". The files: a library as .el and .elc, one named in `load-history`, a -autoloads, a -pkg, one with "--", a .txt. The rows: the prefix; the prefix in capitals; the prefix with "--"; two words; a name none has; no word; "[". Afterwards the flag is not set, the value is in no content, and no library was loaded. (**BR-85**, Examples 1, 3, and 4; **IO-109**, Each field: query and content, and the paragraph on the writer.)
   - One of 101 names and 102 libraries: '(1 more match; give a longer name or more words)', and ', and 2 more' at the end. (**IO-109**, Each field: content.)

8. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`.

## Inferences

- The words of the errors for a query: the record gives none.
- A keyword such as :key is no variable, though Emacs has it bound.
- A blank first line counts as no documentation: an autoload without one has only its arguments there.
- The documentation is given as it is written, so a first line can have a mark such as \\[find-file] in it, as 29 of 12340 had. To put the keys in could load a keymap.
- A `load-path` entry that is nil or relative is passed over: it would mean whatever folder is current.

## Known, and left

- Emacs keeps the documentation of an advised function as a form, `(advice--make-docstring 'NAME)`. By the record it is "not documented" then, as is `pcase`; describe_symbol gives it.
- M-x apropos knows some words of like meaning: "find" alone finds open and edit too. Of three words, any two are enough.
- One query took 0.02 to 0.07 seconds, with 17825 names and 1470 libraries.
