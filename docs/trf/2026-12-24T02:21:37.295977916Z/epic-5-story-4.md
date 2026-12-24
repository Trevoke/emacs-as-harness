---
reviewed: false
---

# Tasks

The user asks, in any Conversation, for something small, and the model gives an Extension of one file whole. The harness tries it in a separate Emacs, confined, and shows the user its text with the functions it redefines. C-c C-c loads it, and it is loaded again whenever Emacs starts. It comes after user story 3, and takes over from set_variable and bind_key how a change is asked about, answered, and kept in the transcript.

An Extension is first loaded with task 4, which is when the user can try it.

What was looked at first, as ADR-15 asks. It is in the knowledge base, confined-commands.org and emacs-loading-extensions.org.
- make-process with a sentinel, and a timer, run the separate Emacs. with-timeout does not end a busy loop, and package-isolate confines nothing; bubblewrap does, as ADR-11 decides.
- load-history, symbol-function, and symbol-file say which functions a file defines and redefines. loadhist's own functions read load-history alone, which knows of neither fset nor advice.
- For later tasks: unload-feature, and diff with vc-git.

## Task 1: Try a text in a separate Emacs

A function takes an Extension's name and text, and gives later that it loaded, or the error. It holds nobody up, and leaves no process behind. No model is offered it yet. Its plan is epic-5-story-4-task-1.md.

Records:
- UC-65: Have a model write an Extension of one file, Main success scenario step 2, and Extensions 2a and 2b, but for what the user is told
- IO-74: What the separate Emacs that tries an Extension can see
- IO-31: What a Confined command can see, Each field: system, and the paragraph on the writer
- IO-73: Arguments and results of the Tools that change Emacs, Each field: name, text, and error, for load_extension
- BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Example 2, the separate Emacs
- ADR-11: Confine commands with bubblewrap
- ADR-12: Evaluate a model's Emacs Lisp in a separate Emacs
- UL-12: Confined command

## Task 2: Name the functions it redefines

The same function gives the names of the functions the text redefines or advises and did not define. Its plan is epic-5-story-4-task-2.md.

Records:
- BR-32: The user is told what an Extension redefines
- UI-86: The question before an Extension of one file is loaded, case 2, which functions
- IO-72: What an Extension can do with a Conversation, Each field: redefines, which names

## Later tasks

- Task 3: Ask about an Extension. load_extension is declared; it is tried, and the view shows its whole text with the functions it redefines; refusing, the line, the notice, and the reply where bubblewrap is missing. (UC-65, step 3, and Extensions 2a, 2b, and 4a; UI-86; UI-89, case 4; IO-73; IO-72, redefines; IO-61; UI-76.)
- Task 4: Load it, and keep its file in the user's Extensions, with a commit; where it signals an error, put the functions back and say so. The first Extension is loaded. (UC-65, step 4 but for the list, and Extension 4b; BR-31; BR-29; UI-89, its words and case 2; IO-34; ADR-10; IO-72, no-change.)
- Task 5: Load it whenever Emacs starts: the list, the line for the init file, and the reply that names the line. (UC-65, steps 4 and 5, and Extension 5a; IO-71; UI-89, cases 1 and 2.)
- Task 6: Give a new version: the diff, the version before unloaded first, and loaded again where the new one fails. (UC-65, step 3 and Extension 4b; UI-86, case 1; UI-89, case 3; IO-73, version.)
- Task 7: Turn Extensions off, and on again. (UC-65, Extension 4c; UI-88; IO-71, switch; ADR-13.)

What tasks 3 to 6 have to mind:
- Until the user has approved it, the text is data to the running Emacs. It is not read as Lisp, byte-compiled, indented, or shown in a Buffer in a major mode of Lisp, since a macro in it could run. It is shown as plain text.
- What is loaded is the string that was tried and shown. It is written to its file from there, and loaded as task 1 loads it, coding system included; an .elc beside it is never loaded.
- The check of set_variable and bind_key gives its answer at once, and is made again as the question is read and answered. Trying takes a third of a second or more: it is done once, before the question, and what is compared later is the version kept.
- Stopping the Conversation while its text is tried ends the try. The provider time limit does not count for it, since it has a limit of its own (BR-44, Rule).

## Known gaps until later work

- bubblewrap bounds neither memory nor processor time (ADR-11, Consequences): a text can take all it gets for 30 seconds.
- Until task 6, a new version is shown whole and not as a diff, and is loaded over the one before without unloading it: a function it dropped stays on its hook, and a changed default has no effect until Emacs starts again. The versions before are in the transcript alone; the record keeper agreed on 2026-12-24 that Git waits for the longer way, so no task here commits to Git.

## Questions for the record keeper

The plans follow the recommended answers. Neither holds up tasks 1 and 2; both are wanted before task 3, which offers the Tool to a model.

1. **What is said where bubblewrap is there, but cannot confine?** UI-89: The reply once an Extension is loaded, or not, case 4, and IO-73: Arguments and results of the Tools that change Emacs, have words only for one that is missing. Example: some systems let no ordinary user make the kind of confinement bubblewrap needs, and it ends with a line of its own, such as "bwrap: setting up uid map: Permission denied". On your machine it works. Recommended: 'Cannot try an Extension: [the line bubblewrap gives]', to the user and to the model, and nothing is loaded, as UC-65, Extension 2a, has it. Needs a case in UI-89 and an error in IO-73.
2. **May the separate Emacs read a directory of your load-path that holds a password file?** IO-74: What the separate Emacs that tries an Extension can see, leaves out your home directory and what holds the transcripts, and ADR-18: Keep the harness's Tools out of password files and encrypted files, does not look into what a command reads. Example: auth-sources names ~/lisp/authinfo, and ~/lisp is on your load-path. A model's text could read the file there and signal an error that holds a password; the error goes to the model's provider, before you are asked anything. Recommended: no. A directory that holds a file auth-sources names is left out, too, and an Extension that needs a library from it cannot be tried. Needs a sentence in IO-74, Each field: libraries.

Both questions for the record keeper are settled by TRF-59, as recommended: UI-89, case 5, and IO-73, error, for a bubblewrap that cannot confine; IO-74, libraries, for a directory that holds a password file auth-sources names, at any depth (encrypted files are not meant). bwrap also ends with 1 and a line that begins with "bwrap: " where it can confine and does not find its program (confined-commands.org).
