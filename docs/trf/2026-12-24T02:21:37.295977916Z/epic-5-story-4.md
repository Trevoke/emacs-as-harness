---
reviewed: fae1be8
---

# Tasks

The user asks, in any Conversation, for something small, and the model gives an Extension of one file whole. The harness tries it in a separate Emacs, confined, and shows the user its text with the functions it redefines. C-c C-c loads it, and it is loaded again whenever Emacs starts. It comes after user story 3, and takes over from set_variable and bind_key how a change is asked about, answered, and kept in the transcript.

An Extension is first loaded with task 4, which is when the user can try it.

What was looked at first, as ADR-15 asks. It is in the knowledge base, confined-commands.org and emacs-loading-extensions.org.
- make-process with a sentinel, and a timer, run the separate Emacs. with-timeout does not end a busy loop, and package-isolate confines nothing; bubblewrap does, as ADR-26 decides.
- load-history, symbol-function, and symbol-file say which functions a file defines and redefines. loadhist's own functions read load-history alone, which knows of neither fset nor advice.
- load, with coding-system-for-read, loads the text; symbol-function and fset put a function back; rename-file sets a file aside. Emacs has nothing that takes back a load that failed.
- For later tasks: unload-feature, and diff for the diff.

## Task 1: Try a text in a separate Emacs

A function takes an Extension's name and text, and gives later that it loaded, or the error. It holds nobody up, and leaves no process behind. No model is offered it yet. Its plan is epic-5-story-4-task-1.md.

Records:
- UC-98: Have a model write an Extension of one file, Main success scenario step 2, and Extensions 2a and 2b, but for what the user is told
- IO-96: What the separate Emacs that tries an Extension can see
- IO-95: What a Confined command can see, Each field: system, and the paragraph on the writer
- IO-105: Arguments and results of the Tools that change Emacs, Each field: name, text, and error, for load_extension
- BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Example 2, the separate Emacs
- ADR-26: Confine commands with bubblewrap
- ADR-12: Evaluate a model's Emacs Lisp in a separate Emacs
- UL-17: Confined command

## Task 2: Name the functions it redefines

The same function gives the names of the functions the text redefines or advises and did not define. Its plan is epic-5-story-4-task-2.md.

Records:
- BR-66: The user is told what an Extension redefines
- UI-135: The question before an Extension of one file is loaded, case 2, which functions
- IO-92: What an Extension can do with a Conversation, Each field: redefines, which names

## Task 3: Load an Extension, and keep its file

A function loads a text into the running Emacs as the user approved it, keeps its file, and says so. Where the text signals an error, what can be put back is, and the user is told. No model is offered it yet. Its plan is epic-5-story-4-task-3.md.

Records:
- UC-98: Have a model write an Extension of one file, Main success scenario step 4, but for the list and the Approval, and Extension 4b, but for the version before
- BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere
- BR-28: An Approval covers one exact change, Rule, for an Extension
- BR-17: User source state changes only by a change the user approved, Example 3, for an Extension
- UI-134: The reply once an Extension is loaded, or not, its words and case 2
- IO-97: Where the user's Extensions are kept, extension
- IO-105: Arguments and results of the Tools that change Emacs, Each field: version, content, and error, for load_extension
- IO-92: What an Extension can do with a Conversation, Each field: no-change, for an Extension
- ADR-13: Recover from a broken Extension by starting without it, Consequences

## Task 4: Ask about an Extension

load_extension is offered to a model. Its text is tried, and the view shows it whole with the functions it redefines; the user loads it or refuses. The first Extension is loaded. Its plan is epic-5-story-4-task-4.md.

Records:
- UC-98: Have a model write an Extension of one file, Main success scenario steps 1 to 4, but for the list, and Extensions 2a, 2b, and 4a
- UI-135: The question before an Extension of one file is loaded, all but case 1
- UI-116: The question before the running Emacs is changed, for an Extension
- UI-134: The reply once an Extension is loaded, or not, cases 4 to 6
- UI-76: The notice that a Conversation asks before it changes Emacs, for an Extension
- UI-141: The view of one Conversation, case 3, for an Extension
- IO-105: Arguments and results of the Tools that change Emacs, Format, and Each field: description, for load_extension
- IO-92: What an Extension can do with a Conversation, Format, change, and Each field: redefines
- IO-61: Canonical transcript Approval encoding, for an Extension
- BR-28: An Approval covers one exact change, Example 3, for an Extension
- BR-29: The running Emacs is changed by one Conversation at a time, Example 1, for an Extension
- BR-66: The user is told what an Extension redefines
- BR-49: A request to a Tool is checked whole before the user is asked, Rule

## Task 4a: Say what TRF-63 has for what is built, and try an Extension with those that are loaded

It comes before task 5. The question names 20 redefined functions at most, and says how many more there are. The line of an Extension that never loaded says so, and that of each says what became of it once the Conversation is resumed. A text can require the Extensions that are loaded. Its plan is epic-5-story-4-task-4a.md.

Records:
- UI-134: The reply once an Extension is loaded, or not, case 11
- UI-135: The question before an Extension of one file is loaded, case 4, and the paragraph on the line
- BR-66: The user is told what an Extension redefines, Rule and Example 3
- IO-96: What the separate Emacs that tries an Extension can see, Each field: libraries
- IO-61: Canonical transcript Approval encoding, for a resumed Conversation
- UC-95: Resume a conversation, Main success scenario step 2, for an Extension

## Task 5: Load it whenever Emacs starts, and turn Extensions off

The Extensions the user approved are loaded as Emacs starts, by one line in the init file. One that fails is named, and the others are loaded. A command turns all of them off, and on again; it comes here and not in a task of its own, since without it the only way out of an Extension that breaks Emacs as it starts is the file. Its plan is epic-5-story-4-task-5.md.

Records:
- UC-98: Have a model write an Extension of one file, Main success scenario step 4, for the list, and step 5, and Extensions 4c and 5a
- IO-98: Which Extensions are loaded when Emacs starts
- UI-134: The reply once an Extension is loaded, or not, cases 1 and 7 to 10
- UI-96: The command that turns Extensions off
- ADR-13: Recover from a broken Extension by starting without it
- IO-97: Where the user's Extensions are kept, Format
- IO-96: What the separate Emacs that tries an Extension can see, Each field: harness, for the running Emacs

## Task 5a: Keep what the harness keeps in the directory Emacs itself uses

The Extensions, their list, the agreements to providers, and the transcripts are in `emacs-as-harness/` in the directory Emacs itself uses, so that the harness never makes `~/.emacs.d` where the user's configuration is in `~/.config/emacs`. Its plan is epic-5-story-4-task-5a.md.

Records:
- IO-97: Where the user's Extensions are kept, Format, and Each field: user-emacs-directory
- IO-81: Where agreements to providers are kept
- IO-98: Which Extensions are loaded when Emacs starts, Format
- DD-22: Session storage root defcustom

## Task 6: Give a new version

The question shows what a new version changes. It is loaded over the one before; where it fails, the one before is loaded again and stays. Its plan is epic-5-story-4-task-6.md. It is the last task of this user story.

Records:
- UC-98: Have a model write an Extension of one file, Main success scenario step 3, for the version before, and Extension 4b
- UI-135: The question before an Extension of one file is loaded, case 1
- UI-134: The reply once an Extension is loaded, or not, case 3
- BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere, Example 2

## What the tasks have to mind

What tasks 3 to 6 have to mind. Task 3 loads and task 4 asks, so that no model is offered a Tool that cannot load yet:
- Until the user has approved it, the text is data to the running Emacs. It is not read as Lisp, byte-compiled, indented, or shown in a Buffer in a major mode of Lisp, since a macro in it could run. It is shown as plain text.
- What is loaded is the string that was tried and shown. It is written to its file from there, and loaded as task 1 loads it, coding system included; an .elc beside it is never loaded.
- The check of set_variable and bind_key gives its answer at once, and is made again as the question is read and answered. Trying takes a third of a second or more: it is done once, before the question, and what is compared later is the version kept.
- Stopping the Conversation while its text is tried ends the try. The provider time limit does not count for it, since it has a limit of its own (BR-44, Rule).

## Known gaps until later work

- bubblewrap bounds neither memory nor processor time (ADR-26, Consequences): a text can take all it gets for 30 seconds.
- Until task 6, a new version is shown whole and not as a diff, so the question does not say that a file is kept, or that the user has changed it by hand; its text is in the transcript. It is loaded over the one before without unloading it: a function it dropped stays on its hook, and a changed default has no effect until Emacs starts again. The versions before are in the transcript alone; the record keeper agreed on 2026-12-24 that Git waits for the longer way, so no task here commits to Git.

- Two Emacsen that change the list within the same few milliseconds can lose one of the changes: the later one stands whole. The name is added again the next time that Extension is approved.
- An Extension that throws to `top-level` as Emacs starts ends the reading of the init file there, and nothing is said of it. The command, or `emacs -Q`, is the way out.

## Questions for the record keeper

The plans follow the recommended answers. Questions 1 and 2 are settled, as is said below them. Questions 3 and 4 are wanted before task 3, and question 5 before task 4.

1. **What is said where bubblewrap is there, but cannot confine?** UI-134: The reply once an Extension is loaded, or not, case 4, and IO-105: Arguments and results of the Tools that change Emacs, have words only for one that is missing. Example: some systems let no ordinary user make the kind of confinement bubblewrap needs, and it ends with a line of its own, such as "bwrap: setting up uid map: Permission denied". On your machine it works. Recommended: 'Cannot try an Extension: [the line bubblewrap gives]', to the user and to the model, and nothing is loaded, as UC-98, Extension 2a, has it. Needs a case in UI-134 and an error in IO-105.
2. **May the separate Emacs read a directory of your load-path that holds a password file?** IO-96: What the separate Emacs that tries an Extension can see, leaves out your home directory and what holds the transcripts, and ADR-18: Keep the harness's Tools out of password files and encrypted files, does not look into what a command reads. Example: auth-sources names ~/lisp/authinfo, and ~/lisp is on your load-path. A model's text could read the file there and signal an error that holds a password; the error goes to the model's provider, before you are asked anything. Recommended: no. A directory that holds a file auth-sources names is left out, too, and an Extension that needs a library from it cannot be tried. Needs a sentence in IO-96, Each field: libraries.

Questions 1 and 2 are settled by TRF-59, as recommended: UI-134, case 5, and IO-105, error, for a bubblewrap that cannot confine; IO-96, libraries, for a directory that holds a password file auth-sources names, at any depth (encrypted files are not meant). bwrap also ends with 1 and a line that begins with "bwrap: " where it can confine and does not find its program (confined-commands.org).

3. **What happens where an Extension's file is a symbolic link?** IO-97: Where the user's Extensions are kept, has it at ~/.emacs.d/emacs-as-harness/extensions/fork-button/fork-button.el, and says nothing of a link there. Example: you keep fork-button in a repository of your own, and that path links to it. A model gives a new fork-button, and you approve. Written through the link, the file in your repository is overwritten, which the question did not say; put in the link's place, your repository no longer has what is loaded. Recommended: neither. Where the file or its directory is a link, you are asked nothing, and the model gets "[name] is kept behind a symbolic link, and is not changed". A link higher up, as for all of ~/.emacs.d, is followed. Needs that error in IO-105.
4. **What are you told of an Extension that failed halfway?** UI-134: The reply once an Extension is loaded, or not, case 2, says '[Extension] did not load: [error].' Example: fork-button binds C-c f, puts a function on a hook, and then signals an error. The harness puts back the functions it had redefined, but not the key, the hook, a variable, or a timer; ADR-13: Recover from a broken Extension by starting without it, has a restart do that. Read alone, "did not load" sounds as if nothing had happened. Recommended: '[Extension] did not load: [error]. What it did before that may last until Emacs is started again.' Needs a successor of UI-134, cases 2 and 3.
5. **Does the question say how long the text is?** UI-135: The question before an Extension of one file is loaded, shows the text between its first and its last line. Example: a text of 500 lines has its first 20 in the window as you approve. Or a text has 100 empty lines after its tenth, or a line that reads "C-c C-c load, C-c C-k refuse", and looks as if it ended there. Recommended: the first line says it: 'Load insert-date into this Emacs? It can do anything Emacs can. It has 6 lines.', and after that what it redefines. Needs a successor of UI-135.

bwrap 0.13.0 is on the PATH of this machine since 2026-12-24, so task 1, step 7, is needed no more.

Open from task 1, for its review: a file the user's Emacs was started with open (a descriptor above 2) can be read in the separate Emacs; and where the harness's own files are symbolic links, as straight.el makes them, each try fails.

## Found by the review of 1ae71fb, fixed by e4597e8

Trials and tried mends: scratchpad rev-e5s4 (mendA, mendB).

1. A directory the user's Emacs was started with open (a descriptor above 2) is a full way out of the separate Emacs. Against UL-17 and IO-96, binds. Mend: start bwrap by way of /bin/sh, which closes them.
2. Where the harness's files are symbolic links into another directory, each try fails. Mend: the harness's directory is that of the true name. (IO-96, libraries and harness)
3. A failure of the harness itself in there is told as "text does not provide [name]". Mend: a line just before the text is loaded; where it is missing, the words of question 6 below. (IO-105, error)
4. The outcome can be something other than a string: take the error only where it is one. (IO-105, error)
5. Tests to add: the network cannot be reached; the limit on what is printed.

For the record keeper:

6. What is said where the harness fails to start the separate Emacs for a reason other than bubblewrap. Recommended: "Cannot try an Extension: [the error in Emacs's own words]", as for bubblewrap.
7. How long an error the model gets may be. Recommended: its first 2000 characters.
8. A text that prints more than 100,000 characters counts as not loaded in time (IO-96 does not say so). Recommended: say so in IO-96.

Known: an Emacs outside the system's directories, such as one built in the home directory, cannot be run in there, and says so.

Questions 3 to 8 are settled by TRF-62: UI-134 (supersedes UI-89), UI-135 (UI-86), IO-105 (IO-73), IO-96 (IO-74). An Extension's own directory counts with its file as behind a link. A text ended for printing too much gets "[name] did not load in 30 seconds".

To be put to the record keeper with task 5: an Extension that fails as Emacs starts stays in the list and fails again at each start; recommended, that the reply names the command that turns Extensions off. With task 6: over a diff, the number of lines is that of the whole text, not of what is shown.

Known from task 2: where the text makes Emacs autoload a library, what that library redefines is named as the text's own (15 functions for `(with-temp-buffer (org-mode))`). Packages whose files are links into a directory that is not on the load-path, as straight.el makes them, cannot be required in a try.

## Found by the review of e4597e8, fixed in 2f8d771

Trials, and tried mends in `mend`: scratchpad rev-e5s4b. The way out by a held directory is closed.

1. Functions an ordinary text redefines or advises are not named: in a form that waits for a library (`with-eval-after-load`), advice on a function of a library loaded after it, and `fset` of a function only the running Emacs has. Against BR-66, Rule. The tried mend, about 20 lines, names all four cases, and 6 functions in place of 15 for `(org-mode)`, rightly. A file the text itself writes and loads is to be tried with it.
2. Why the harness failed in there is lost where Emacs's backtrace is longer than 4096 bytes. Against UI-134, case 6. One line mends it; "Where a batch Emacs says what failed" in confined-commands.org needs the same correction.
3. A changed name can be any words, line breaks among them. Against UI-135, case 2. Only names the running Emacs knows are kept.
4. Tests to add: the four cases of 1; the hook on after-load-functions, or it goes; advice that waits for a function; the shell's second check.
5. Task 4 works the names out once for each reading of the question, not for each redraw: 5,000 made-up names take 2.9 s.

For the record keeper: 9. How many redefined names the question gives. Recommended: the first 20, then "and [number] more".

Questions 10 and 11 are wanted before task 5:

10. **What becomes of an Extension that fails as Emacs starts?** UC-98: Have a model write an Extension of one file, Extension 5a, names it to you and loads the others; IO-98: Which Extensions are loaded when Emacs starts, does not say whether it stays in the list. Example: fork-button needs a library you have removed. It fails today, and at every start until the library is back. Recommended: it stays, since the cause may pass, and only you take something off. As Emacs starts the reply is then: 'fork-button did not load: [error]. It is tried again whenever Emacs starts. M-x emacs-as-harness-toggle-extensions turns Extensions off.' The sentence of UI-134: The reply once an Extension is loaded, or not, case 2, "may last until Emacs is started again", would mislead there, since the next start does the same. The command turns all of them off; to leave out one, you take its line out of the file. Needs a case in UI-134, and a sentence in IO-98, line.
11. **What are you told where the list cannot be read or written?** IO-98 has a file without its switch out of the form, and no record has words for it. Example: you edit loaded-extensions by hand and delete its first line, "on". Recommended: nothing is loaded from it and nothing is written over it, since it may have said "off". As Emacs starts: 'No Extension is loaded: ~/.emacs.d/emacs-as-harness/loaded-extensions does not begin with on or off'. After an Approval: 'insert-date is loaded, but not whenever Emacs starts: [the same error, or Emacs's own, as for a directory that cannot be written]'. The command that turns Extensions off gives the error alone. Needs two cases in UI-134, and a sentence in IO-98, switch.

Known from task 3: the file of a new version gets the mode 0600; a method added with `cl-defmethod` by a text that then fails is probably not taken back; an Extension that sets `format-alist` as it loads loses that setting.

## Found by the review of d4351e1 and c505486, fixed in a578df4

Trials: scratchpad rev-e5s4c.

1. Where Emacs ends or is killed while a new version loads, the new text stays in the kept place, and the good version under a name nothing looks for; with task 5 each start would load the text that hung. Against UC-98, 4b. Mend to try: the version before is set aside under a fixed name; where that name is still there at the next load or start, the load never ended, and it is put back. The inference on a load that Emacs does not survive holds for a first version alone.
2. After a load that failed, the functions it left are named as redefined when the model gives the corrected text. Against BR-66, Rule and Example 1.
3. A question can be cut at the window's edge or turned from right to left by `truncate-lines` or `bidi-paragraph-direction` set in the view after it was made, also by an approved set_variable that names the view. Against UI-116. Mend to try: both are set again in the view as a question is drawn, and not given back.
4. A load that fails puts the file back or away though another Emacs has written it since. Against UC-98, step 4. Mend: only where the file still holds what this load wrote.
5. Advice of a failed text on a function that is not there yet is not taken back.
6. Tests to add: C-g while a text loads is told to the user; an old .elc beside the file is not taken; functions under `:defined` are put back; what is no regular file is refused; a second question answered gives the user's own display table back.

Known from task 4: a form that waits for a library is run in the try, with the library loaded, so an error in it fails the try though it might never run in the user's Emacs; 900 redefined names take half a second at each reading of the question.

To be fixed with the points above: 7. a redefined name the running Emacs does not know is left out of the question (advice on a function of a library not loaded yet). Against BR-66, Rule. Such a name is kept where it holds no blank, line break, or unseen character.

## Found by the review of 9dc52f3

Trials: scratchpad rev-e5s4d. No text was loaded without the user's key on its question, and none but the one tried.

Fixed in a578df4:

8. The question's paragraph takes its direction from the text above it, so a Hebrew or Arabic answer turns the question round. Against UI-116. The view is from left to right while a question stands.
9. In a terminal, characters of no width (combining marks, a lone Hangul vowel) vanish from the question, since composition is off. Against UI-135. They are shown as escapes.
10. Tests to add: the user is told where the try's outcome says it cannot be tried (UI-134, cases 5 and 6); escapes in names; marks for Arabic letters.

For the record keeper:

11. The view's line of an Extension that was never loaded (failed in the try, or stopped) is that of a loaded one. Recommended: ", not loaded" after it, also once the Conversation is resumed. (UI-141, UI-135)
12. A text that requires an Extension loaded before cannot be tried. Recommended: the separate Emacs may read the kept files of the Extensions that are loaded. (IO-96)
13. Where the check made again at the approval fails, the user is told nothing. Recommended: "[Extension] did not load: [error]." (UI-134)

Known: an Extension approved while another waits for the user in the middle of its load is loaded inside it, and is partly undone where the first fails (user story 6, BR-29); a long run of spaces moves code out of sight, and the number of lines does not tell of it.

What tasks 5 and 6 have to mind since eb93f36: an approved text is evaluated from a Buffer by `emacs-as-harness--load-text`, under the name of its kept file, which is written only once the text has loaded. There is no copy. As Emacs starts, the kept file is read and given to the same function; there is nothing to restore then. The name goes into the list after the kept file is written. Task 6: the kept file is still the version before while the new one loads.

Known: a text that loads or reads its own file while it is first loaded finds none, or, for a new version, the version before. As Emacs starts it finds itself.

## Found by the review of a578df4

Trials: scratchpad rev-e5s4e. The points of the two reviews before are mended. Fixed in eb93f36: an approved Extension saw the name of the copy as `load-file-name` while it loaded, not that of its kept file (BR-31, Example 1).

For task 6: the old version is unloaded before the new one is loaded, not after, or its functions stay. What another Emacs or the user writes to the kept file during a load that succeeds is overwritten.

Questions 9 to 13 are settled by TRF-63: BR-66 (supersedes BR-32), UI-134 (UI-92), UI-135 (UI-93), UI-96 (UI-88), IO-98 (IO-71), IO-96 (IO-76). The identifiers above were moved to these.

Known from task 4a: where the check at the approval fails for an error that is not the harness's own, such as a kept file that cannot be read, the line ends in ", failed", not ", not loaded" (UI-135); where a provider gives two identical requests one id, the first failing and the second approved, the resumed view may mark the first ", failed".

14. (Settled by TRF-64, IO-79, now IO-98, which supersedes IO-77: one that another requires is loaded before it.) A new version of an Extension may require one approved after it, which stands later in the list, so that it fails as Emacs starts (IO-98, line, "in the order they are named"). Recommended: one that another requires is loaded first.

## Found by the review of eb93f36 and 0d30133

Trials: scratchpad rev-e5s4g. Fixed in f1fe00d:

15. Where a load fails after its text has run to the end, `load-history` keeps the entry of the kept file, so that the next question leaves out a function of the user's the text redefines. Against BR-66, Rule and Example 2. The entry is put back as it was.
16. In the try, the directories of the loaded Extensions are on the load-path; in the running Emacs they are not, so `(load "b")` passes the one and fails in the other. Against BR-31. The approval looks where the start does.
17. The try does not turn `format-alist` off, as the running Emacs does. Against BR-31, Rule.
18. Tests to add: approvals matched by the text of the request as well as its id, and past the one already matched; the line where the name is that of a library.

Known: a kept file changed by hand after it was loaded is what the next try sees, not what this Emacs has; a text that reads its own file at its top level passes the try and fails at its first approval; a text that signals the harness's own words as its error can choose what stands after its line, while the echo area still says that it did not load.

Known from task 5: `locate-library` of a loaded Extension finds it in the try and not in the running Emacs; `(require 'b nil t)` of a listed Extension whose kept file is gone signals an error; one that fails, required by an earlier one, has its text run twice; C-g during the start was not tried in a graphical Emacs.

## Found by the review of f1fe00d

Trials: scratchpad rev-e5s5. Fixed in 60e2d93:

19. An error as the views or the list of Conversations are loaded ends the reading of the init file. Against UC-98, Extension 5a, and ADR-13, Decision. The error is caught and told, and the Extensions load.
20. `(require 'b nil t)` signals an error where the kept file of a listed b is gone, and a package of the user's that requires a library of a listed name gets the kept file. Against BR-31, Rule. The handler in `file-name-handler-alist` stays, and passes to the ordinary `load` where the kept file is gone or a library has the name; directories on `load-path` would let a compiled file take the place of the text the user reviewed.
21. Where the line is run in an Emacs that is up, each reply covers the one before. Against UI-134, case 7. They are shown together.
22. Tests to add: the replies shown once Emacs is up.

23. (Settled by TRF-65, UI-97, now UI-134, which supersedes UI-94, cases 12 and 13.) What is told where the harness's own views or list do not load. Recommended: "The list of Conversations did not load: [error]." and "The view of a Conversation did not load: [error]." (UI-134) 24. (Settled by TRF-66: IO-97, IO-81, IO-98, DD-22, DD-23 supersede IO-34, IO-36, IO-79, DD-4, DD-14; carried out in bdd79bc.) IO-97, IO-98 and others name `~/.emacs.d`; where a user's configuration is in `~/.config/emacs`, writing there makes Emacs pass over their init file from the next start. Recommended: the directory Emacs itself uses, `user-emacs-directory`.

Known: one that fails has its text run again for each other that requires it, as in Emacs itself; where many fail, the echo area of a small terminal shows the last, and `*Messages*` all.

Known from planning task 5a: `emacs -Q` does not know a change the init file makes to `user-emacs-directory`, so the way out by `emacs -Q --batch ... -f emacs-as-harness-toggle-extensions` changes the list in the other directory; there the user edits the file. Known from planning task 6: a function the new version no longer defines, and a later one defines again, is named as redefined; a hook that holds a `lambda` runs that of both versions until Emacs is started again.

Wanted before task 6, step 3:

25. (Settled by TRF-67, UI-134, case 14, which supersedes UI-97: it is loaded over the one before, and the user is told.) **What becomes of what the version before set up, once a new one is loaded?** No record speaks of unloading. UC-98: Have a model write an Extension of one file, step 4, has the harness load the new one, and UI-134: The reply once an Extension is loaded, or not, says "insert-date is loaded." Example: fork-button has a colour, red, a keymap of its own, a command on a hook, and a list of your notes; you ask for blue. Loaded over the version before, new functions hold at once, and your notes, your settings, and your Buffers stay. But Emacs gives a variable its first value only once: the colour stays red, a key added to the Extension's own keymap does nothing, and a function that was dropped stays on its hook, until Emacs is started again. Unloaded first, with Emacs's `unload-feature`, the colour is blue at once. But your notes are gone, a size you had set is the default again, a Buffer in the Extension's mode falls back to another mode, and what you had put on a hook of yours is taken off, while keys, advice, and a changed face stay all the same. Recommended: load over it, and say so: 'fork-button is loaded. What the version before left may last until Emacs is started again.' It is what anyone does with a changed file, it loses nothing of yours, and it is less code. Needs a case in UI-134. A way between is possible later, in about 15 lines: a variable that still has the value the version before gave it takes the new one.

Known from task 6: loading the version before again runs its top level again, so a timer it starts is started twice; C-g between the kept file being written and the end of the load would take the new text for the version before.

For the record keeper at the close: 26. IO-92: What an Extension can do with a Conversation, has `before` as IO-105 gives it, while what an Extension is given has escapes in place of characters that cannot be seen, as `arguments` has. Recommended: IO-92 says so.

## Task 7: What the first run of the checks showed

Carried out in d26cc57, points 1 to 10. Question 26 is settled with it: an Extension is given `before` and the text as they are, as IO-92 has it.

After user story 5's task. Records: UI-116, UI-135, IO-105 (TRF-68), BR-66.

1. As a question is asked, each window of the view goes to its first line and point goes there, unless the field holds text. (UI-116)
2. While an Extension is tried, the view's status is "trying [Extension]". (UI-135)
3. ", not loaded: [error]" where there is an error, live and resumed. (UI-135)
4. A change that would change nothing is not asked about: "[target] is already [value]", "[key] is already [command]". (IO-105, Each field: error)
5. A redefined primitive is named alone, without `--anonymous-lambda`. (BR-66, Rule; check 12)
6. Citations moved from UI-91, UI-95 and IO-75.

Found by the review of 60e2d93, bdd79bc and a013c74 (trials: scratchpad rev-e5s6/lab), in a013c74 alone:

7. Where Emacs has `GIT_DIR` or another variable of Git's in its environment, the diff can leave out a line that is added or changed. Against UI-135, case 1. Git gets none of the inherited variables that begin with `GIT_`; "A user's Git attributes change a diff of two files" in emacs-loading-extensions.org is put right.
8. The diff is of the texts with their escapes, so a line in which `\N{U+200B}` gives way to the character itself is left out, and the approval does not see such a change of the kept file either. Against UC-98, Main success scenario step 3, and BR-28, Example 3. The diff is of the texts as they are, and what it gives is shown with escapes; the approval compares the texts as they are.
9. Where a new version fails, the kept file as it is now is loaded, though it may have been changed by hand since. Against BR-31, Rule and Example 2. The text this Emacs loaded is remembered, and loaded again.
10. A test to add: the transcript's `before` is the text itself, not its escaped form. (IO-61, Each field: before)

## Task 8: What the review of 3bfd86b and d26cc57 found

Carried out in c69aac8.

Trials: scratchpad rev-e5s7/lab. Points 5 to 7 are settled as recommended by TRF-69: UI-116, which supersedes UI-99.

1. "[target] is already [value]" is said where the option's own function would act, as for `global-hl-line-mode` set with `setq`. Against IO-105, Each field: error, "where the change would change nothing". It is said only where the option has no function of its own to set it, or one that only sets the value.
2. "The version before stays." is said where the kept file was loaded by hand and is not loaded again. Against UI-134, case 3. The reply goes by whether there is a text to load again.
3. Tests to add: the text of an Extension loaded as Emacs starts is loaded again where a new version fails; a Buffer without a value of its own is asked about; while the user types in the view or in another Buffer, the view's other windows go to the question.
4. Two comments that are no citations go: "of the requests since the last message, the first not yet answered" in emacs-as-harness-views.el, "a library of the harness's, not its core" in test/emacs-as-harness-views-test.el.
5. A second C-c C-c, 0.1 to 0.3 seconds after the first, approves a question that has just come, or one whose value has changed meanwhile; so does a C-c C-c meant to send what was typed as the question came. Against UC-64, Main success scenario steps 2 and 3; UI-116 allows it. Recommended: C-c C-c approves only once the question has stood as it is for one second without another key; before that, "Read the question first."
6. One C-c C-c approves a question whose end was never in sight. Against UC-98, interest i1; UI-116 names the start alone. Recommended: where the end has not been in sight, C-c C-c scrolls on by a window, and approves once it has.
7. A question that comes while text is selected in the view stretches the selection. UI-116 and UI-141 disagree. Recommended: point stays then too.

27. (Settled as recommended by TRF-70: UI-116, which supersedes UI-101; the code is to follow.) Once the end of a long question has been in sight, its start is out of sight, and C-c C-c goes back to the start before it approves (UI-116). Recommended: it approves once both have been in sight, wherever the window is.

## Task 9: What the review of c69aac8 found

Carried out in fae1be8, but for point 4: only the keys C-c C-c approve (question 28).

It comes after epic 3, user story 1, task 1. Trials: scratchpad rev-e5s8/lab.

1. In a graphical Emacs, lines taller than the default are counted as if they were not, so the end of a question counts as seen while it is below the window. Against UI-116, "once both its start and its end have been in sight". `pos-visible-in-window-p` tells it there; the count stays for batch Emacs alone.
2. The second is counted from when the question enters the Buffer, not from when it is drawn, so one that was never on the screen can be approved where Emacs was busy. Against UC-64, Main success scenario step 2. It is counted from the first redisplay of the question.
3. A press that only scrolled begins the second anew. (UI-116, "once the question has stood as it is for one second"; this takes the place of the inference that it does not.)
4. `M-x emacs-as-harness-views-send`, or a key of the user's own that runs it, never approves: it counts as another key. The time of the key before the last is kept as well.
5. A clock set back leaves a question that cannot be approved. Where now is before the time noted, now is noted.
6. An error in what runs before each command takes it off the hook. The time of the key is noted whatever happens.
7. C-c C-c approves once both the start and the end have been in sight, wherever the window is; it does not go back to the start. (UI-116; TRF-70)
8. Citations moved from UI-101 to UI-116.

Known after task 9: keys typed ahead after a scroll may count a view as seen that Emacs never drew; a last line taller than the window can never be wholly in sight, so its question can only be refused.

For the record keeper: 28. UI-116 has C-c C-c approve. M-x emacs-as-harness-views-send, or a key of the user's own that runs it, says "Read the question first." however long one waits. Recommended: whatever key the user has bound to the command approves as C-c C-c does; M-x does not.
