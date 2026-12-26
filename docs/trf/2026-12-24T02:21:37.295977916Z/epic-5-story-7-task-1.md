---
carried-out: 779d065
---

The directory of the user's Extensions becomes a Project: a Git repository with a guide for the model, in which each version the user approves is a commit. A Conversation that can edit can then be started there, and its merge goes through. It comes after epic-3-story-4-task-1.md, and needs nothing of it. It rests on `docs/knowledge-base/confined-commands.org`, "A separate Emacs sees neither the harness nor the user's packages, unless it is given them" and "A graphical Emacs view can be tried inside bubblewrap". What there is was looked at first: `emacs-as-harness--git` runs Git with the harness's own surroundings, and `git commit -- PATH` commits one path and leaves whatever else is staged. The tests follow `docs/knowledge-base/writing-tests.org`. Steps 3 and 4 were tried on a copy of 2e97365.

1. Move the citations of the records TRF-84 superseded to their successors, in the comments of `*.el` and `test/*.el`: UI-100 to UI-135, IO-83 to IO-108, IO-91 to IO-95, ADR-25 to ADR-26. Only the identifier changes: each title is the same, and the sections cited are still there. Four replacements of "ID: " by `sed` do it, some 200 places. Do it first, alone. No code cites UC-38 or UI-26. (**UI-135: The question before an Extension of one file is loaded**; **IO-108: Arguments and results of the Tools that change Emacs**; **IO-95: What a Confined command can see**; **ADR-26: Confine commands with bubblewrap**.)

2. Write the guide, a text file of the harness's own beside its code, `extensions-guide.md`, of no more than a page or two. It is sent with every request there, so each line has to earn its place. (**IO-97: Where the user's Extensions are kept**, Each field: guide; **ADR-8: Extend the harness with ordinary Emacs Lisp**.) It says:
   - Where an Extension is, [name]/[name].el, that it ends with `(provide '[name])`, and what a name may be. Its tests go beside it, in [name]-tests.el. More than one file to load is more than one Extension, one requiring the other.
   - That loading it is to do no more than define and register, so that it can be loaded again over itself.
   - How to try it: with run_command, `emacs -Q --batch -L [name] -l [name]-tests -f ert-run-tests-batch-and-exit`, the tests requiring the Extension; byte-compile and checkdoc likewise. An Extension that requires the harness does not load there yet; task 2 changes this line.
   - That load_extension, with the name and the whole text, tries it with the harness loaded, gives back the error, and asks the user only once it loads. Task 2 has the name alone here.
   - What there is to build on, by name, each to be read with describe_symbol: `emacs-as-harness-define-tool`, `emacs-as-harness-event-functions`, `emacs-as-harness-conversations`, `emacs-as-harness-conversation`, `emacs-as-harness-send-message`. (**IO-40: The form that declares a Tool**; **IO-65: The events an Extension can follow**; **IO-92: What an Extension can do with a Conversation**.)
   - To look for what Emacs and its packages have first. (**ADR-15: Use what Emacs and its packages have before writing our own**.)
   - That a Tool which takes a form in a language of the Extension's reads it, carries out only that language's words, and never evaluates it. (**BR-33: A form in an Extension's own language is read, not evaluated**, Rule and Example 2.)
   - That a graphical trial needs Xvfb, and FONTCONFIG_FILE naming a file that lists the font directories.

3. One function makes the Project where there is none, and returns its root. (**IO-97**, Format, and the paragraph on the writer.)
   - It makes the directory, and writes the guide's text to AGENTS.md where there is no such file. One the user changed stays.
   - Where the directory itself has no `.git`, or no commit yet, `git init --template=` there, then a commit of all that is in it. Look at the directory itself: ~/.emacs.d may be a repository of the user's.
   - One small function commits a path: `git add -- PATH`, then `git commit --no-gpg-sign -m MESSAGE -- PATH`, in the user's name as Git has it. The harness's Git runs no hook, as a trial with `core.hooksPath` set showed. (**ADR-10: Let the harness, not a model's command, write to Git**, Decision.)

4. In `emacs-as-harness--load-extension`, make the Project, and commit the Extension's one file twice, with its name as the message. (**IO-97**, "so every version of an Extension can be had again"; **UC-98: Have a model write an Extension of one file**, Main success scenario step 4; **UC-89**, step 4 and Extension 4a.)
   - Before the approved text is written over the kept file: where that file has changes not committed, as the user's own by hand, commit it as it is.
   - Once the approved text has loaded and is kept: commit it. Where it does not load, there is no second commit.
   - Where a commit fails, as where Git has no name for the user, or where nothing has changed, the Extension is loaded and listed all the same, and the reply is the same. The next one tries again. The user finds out at the merge, which already says 'Not merged; you have uncommitted or unsaved changes in: [name]/[name].el.', or, where Git has no name for them, at the start of a Conversation there. No words are added.

5. Write these tests, and no more, in `test/emacs-as-harness-try-test.el`, with the directory the harness keeps things in below the test's own.
   - One table of what is there before an Extension is loaded, and the commits and `git status` after: nothing; an Extension kept without a repository; a guide the user changed; the directory above being a repository; another file staged, which stays staged; the kept file changed by hand and not committed, where that version is a commit before the approved one; no name for the user in Git, where it is loaded and nothing is committed, and the next one is committed once there is a name. (**IO-97**.)
   - Two versions of one Extension: both can be had from Git. (**IO-97**, the paragraph on the writer.)
   - The longer way, with a stand-in for the model: a Conversation that can edit, started in the Project, has the guide; it writes [name].el and its tests; load_extension is approved; the merge goes through and brings the tests; `git status` is empty. (**UC-89: Have a model build an Extension**, Main success scenario steps 1 to 4.)

6. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UC-89**.)

Inferences:
- What was in the directory before it became a repository is committed as it is, whoever wrote it: the Project is of the harness's making. (**IO-97**.)
- The commits are in the user's name, since the user approved what is in them, as a merge's is. (**UC-93: Merge a Worktree's changes into the project**, Main success scenario step 3.)
- A failed commit is not told of when it happens: UI-134: The reply once an Extension is loaded, or not, has no words for it, and nothing the user approved is lost. (**UC-89**, Success guarantee.)

Known, and left:
- An AGENTS.md written once is not brought up to date with a later harness.
- Until task 2, there is no Project to start in before the first Extension of one file is loaded.
- An Extension built the short way whose commit fails stays uncommitted without a word, until one is built there in a Worktree.
