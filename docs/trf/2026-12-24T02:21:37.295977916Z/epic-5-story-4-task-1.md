---
carried-out: 1ae71fb
---

It comes after user story 3. It rests on `docs/knowledge-base/confined-commands.org`, "An Extension can be tried without a Worktree", "bubblewrap keeps the environment it was started with, where a program inside can read it", "What a file does that a separate Emacs loads, and how each ends", and "Which directories of load-path are safe to show", and on `docs/knowledge-base/emacs-loading-extensions.org`, "load decodes a file as the file itself says". The tests follow `docs/knowledge-base/writing-tests.org`. No Tool is declared, so no model is offered anything new.

1. Write a function that checks a name and a text, and signals an error with IO-105's words for the first fault. It looks at the text only for its length: nothing in the running Emacs reads it as Lisp, here or in any later step. (**IO-105: Arguments and results of the Tools that change Emacs**, Each field: name, text, and error; **ADR-12: Evaluate a model's Emacs Lisp in a separate Emacs**, Decision.)
   - "[name] is not a name for an Extension": it is not lower-case letters, digits, and hyphens from a letter on, to its very end. `case-fold-search` is nil for this, or "Insert" passes. The name becomes part of a path, so this comes first.
   - "[name] is the name of a library Emacs has": `locate-library` finds one, or `featurep` says yes, as for emacs, which is in no file of that name. It is none where the user has an Extension of it, whose file is where IO-97 has it.
   - "text is longer than 20000 characters".

2. Write the function that gives the directories the separate Emacs may read as libraries: the harness's own, then those of `load-path` in their order, each by its true name, once. The knowledge base has one that was tried. Left out is a directory (**IO-96: What the separate Emacs that tries an Extension can see**, Each field: libraries.)
   - that is or holds the home directory or the Session storage root, or is inside the latter. The true names are compared, so a symbolic link to either is left out as well.
   - that is or holds /tmp, /run, /home, /proc, or /dev, which are the separate Emacs's own.
   - that holds a file `auth-sources` names, as `emacs-as-harness--password-files` gives them. (question 2 of epic-5-story-4.md)
   - that is remote, relative, or not there, or has a colon in its name.

3. Write a file of its own, `emacs-as-harness-try.el`, that only the separate Emacs loads: it is what IO-96 calls the harness on the command line. It loads the harness with its views, and the list where ETAF is there. Then it takes the file named after it on the command line and loads that itself, and prints one last line of JSON: the error in Emacs's own words, or none, and whether the feature of the file's name is provided. Then it ends Emacs, without running `kill-emacs-hook`. (**IO-96: What the separate Emacs that tries an Extension can see**, Format, Each field: harness and file, and the paragraph on the writer; **IO-105: Arguments and results of the Tools that change Emacs**, Each field: error.)
   - It loads the file with `load`, its whole name given, with `coding-system-for-read` as utf-8-unix. Otherwise a cookie in the text has it load as another text than the one the user is shown. (**BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere**, Rule.)
   - An error and a quit are both caught. The line is written as UTF-8, with what is no Unicode character as `emacs-as-harness--unicode` has it.
   - It does nothing unless Emacs is a batch one with exactly `-l` and a file left on its command line, so that loading it by mistake ends nobody's Emacs.

4. Write the function that tries a text. It takes a name, a text, and a function to give the outcome to; it makes the check of step 1, starts bwrap, and returns at once what drops the try. (**UC-98: Have a model write an Extension of one file**, Main success scenario step 2 and Extension 2b; **ADR-26: Confine commands with bubblewrap**, Decision.)
   - The program is what `executable-find` gives for bwrap; where it gives nothing, the error is "cannot try an Extension: bubblewrap (bwrap) is not installed", and nothing is started. There is no way round it. (**UC-98: Have a model write an Extension of one file**, Extension 2a.)
   - The text is written as UTF-8 to a file of its name in a new temporary directory, which only the user can read, without visiting it. The directory is deleted when the try ends in any way, also where bwrap cannot be started.
   - The arguments are those of IO-96, in its order: the private directories come before the libraries, so that a library under /home or /tmp is there, and the file comes last. The system's directories are those of /gnu/store, /nix/store, /usr, /bin, /sbin, /lib, and /lib64 that are there. PATH is that of the running Emacs, with each directory by its true name. Emacs is the program that runs now, by its whole path. EMACSLOADPATH ends in an empty part, for Emacs's own libraries. (**IO-96: What the separate Emacs that tries an Extension can see**, Format and Each field; **IO-95: What a Confined command can see**, Each field: system, and the paragraph on the writer.)
   - bwrap is started with `process-environment` as nil. `--clearenv` does not hide from the text what bwrap itself was started with, a provider's key among it. (**UL-17: Confined command**, definition; **BR-56: A provider's key goes to that provider alone**, Rule.)
   - It is a `make-process` with pipes, without a question when the user quits Emacs, from a local directory, and with its input closed at once, so that a text that asks something gets an error.
   - Of the output 100000 bytes are taken, then no more is read, which holds the separate Emacs up until its limit. (**DD-24: Command settings**, output.)

5. Give the outcome once, from the sentinel, through `emacs-as-harness--guarded` as other sentinels do: loaded, or the first of these errors. (**IO-105: Arguments and results of the Tools that change Emacs**, Each field: error; **BR-44: A Tool's operation ends once, and in time**, Rule.)
   - "[name] did not load in 30 seconds", where a timer of 30 seconds ended it with `delete-process`. The 30 is a constant that tests can bind to less.
   - The error the last line gives.
   - "text does not provide [name]", where the line says so, or where there is no such line, as where the text ends Emacs itself: status 0 alone does not say that it loaded.
   - bwrap's own line, where there is no line of JSON and the output begins with "bwrap: ". (question 1 of epic-5-story-4.md)

   A try that was dropped gives nothing, and its processes are ended.

6. Write these tests, and no more. They go into a test file of their own, which says with `message` that it is skipped where `executable-find` gives no bwrap, and defines no test then, as provider-end-to-end-test.el does; `emacs-as-harness-elk--test-names` in the Elkfile leaves it out likewise. The checks of steps 1 and 2 and the missing bwrap are tested where they need no bwrap, in emacs-as-harness-test.el.
   - A table of names and texts with their errors: "Insert", "../x", "a\n", "org", "emacs", and 20001 characters. (**IO-105: Arguments and results of the Tools that change Emacs**, Each field: name, text, and error.)
   - A table of directories, with a home and a Session storage root of the test's own: the home directory, links to it and to what holds the transcripts, a directory that holds an auth-sources file, and an ordinary one, which alone is left. (**IO-96: What the separate Emacs that tries an Extension can see**, Each field: libraries.)
   - Without bwrap on the PATH: the error, and no process. (**UC-98: Have a model write an Extension of one file**, Extension 2a.)
   - insert-date of UI-135 loads, and so does a text that requires emacs-as-harness; neither insert-date nor its feature is in the running Emacs afterwards. The call returns before the outcome is there. (**UC-98: Have a model write an Extension of one file**, Main success scenario step 2; **ADR-12: Evaluate a model's Emacs Lisp in a separate Emacs**, Decision.)
   - One table of texts with the error of each: a void variable, a parenthesis missing, no provide, `(kill-emacs 0)`, and a question. (**IO-105: Arguments and results of the Tools that change Emacs**, Each field: error.)
   - A macro that writes a file as it is expanded writes none outside. A text that looks for a variable of the running Emacs's environment in /proc/1/environ and in its own, for a file in the test's home, and for a transcript, finds none. (**UL-17: Confined command**, definition; **IO-96: What the separate Emacs that tries an Extension can see**, Format.)
   - A text with the cookie coding: utf-16 loads as the text it shows. (**BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere**, Rule.)
   - With a limit of 1 second, a text that loops, and one that prints without end, give the error on time; one that loops and has started a program is dropped. After each, no process of it and no temporary directory is left. (**BR-44: A Tool's operation ends once, and in time**, Rule; **IO-96: What the separate Emacs that tries an Extension can see**, the paragraph on the writer.)

7. On this machine bwrap is not on the PATH until the user installs it. Until then run the tests with a copy that is in the store, by putting its directory on the PATH of that one command; the code knows of no such path: (**ADR-26: Confine commands with bubblewrap**, Consequences.)

       PATH="$(dirname "$(ls /gnu/store/*-bubblewrap-0.13.0/bin/bwrap | head -1)"):$PATH" ../e-unit.el/elk/elk test-4x

   Run them once without it, too, and see the file skipped. Put both into `docs/knowledge-base/emacs-test-tools.org`. Say in the report which of the two each run was.

8. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**IO-96: What the separate Emacs that tries an Extension can see**; **UC-98: Have a model write an Extension of one file**.)
