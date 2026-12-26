---
carried-out: false
---

The directory of the user's Extensions becomes a Project: a Git repository with a guide for the model, in which each version the user approves is a commit. A Conversation that can edit can then be started there, and its merge goes through. It comes after epic-4-story-1-task-1e.md; it needs nothing of epic-3-story-3-task-4.md and epic-3-story-4-task-1.md. It rests on `docs/knowledge-base/confined-commands.org`, "A separate Emacs sees neither the harness nor the user's packages, unless it is given them" and "A graphical Emacs view can be tried inside bubblewrap". What there is was looked at first: `emacs-as-harness--git` runs Git with the harness's own surroundings, and `git commit -- PATH` commits one path and leaves whatever else is staged. The tests follow `docs/knowledge-base/writing-tests.org`. Steps 2 and 3 were tried on a copy of 2e97365.

1. Write the guide, a text file of the harness's own beside its code, `extensions-guide.md`, of no more than a page or two. It is sent with every request there, so each line has to earn its place. (**IO-80: Where the user's Extensions are kept**, Each field: guide; **ADR-8: Extend the harness with ordinary Emacs Lisp**.) It says:
   - Where an Extension is, [name]/[name].el, that it ends with `(provide '[name])`, and what a name may be. Its tests go beside it, in [name]-tests.el. More than one file to load is more than one Extension, one requiring the other.
   - That loading it is to do no more than define and register, so that it can be loaded again over itself.
   - How to try it: `emacs -Q --batch -L [name] -l [name] -l [name]-tests` with run_command; byte-compile and checkdoc likewise. An Extension that requires the harness does not load there, unless the user has made the harness's directory readable.
   - That load_extension, with the name and the whole text, tries it with the harness loaded, gives back the error, and asks the user only once it loads.
   - What there is to build on, by name, each to be read with describe_symbol: `emacs-as-harness-define-tool`, `emacs-as-harness-event-functions`, `emacs-as-harness-conversations`, `emacs-as-harness-conversation`, `emacs-as-harness-send-message`. (**IO-40: The form that declares a Tool**; **IO-65: The events an Extension can follow**; **IO-92: What an Extension can do with a Conversation**.)
   - To look for what Emacs and its packages have first. (**ADR-15: Use what Emacs and its packages have before writing our own**.)
   - That a Tool which takes a form in a language of the Extension's reads it, carries out only that language's words, and never evaluates it. (**BR-33: A form in an Extension's own language is read, not evaluated**, Rule and Example 2.)
   - That a graphical trial needs Xvfb, and FONTCONFIG_FILE naming a file that lists the font directories.

2. One function makes the Project where there is none, and returns its root. (**IO-80**, Format, and the paragraph on the writer.)
   - It makes the directory, and writes the guide's text to AGENTS.md where there is no such file. One the user changed stays.
   - Where the directory itself has no `.git`, or no commit yet, `git init --template=` there, then a commit of all that is in it. Look at the directory itself: ~/.emacs.d may be a repository of the user's.
   - One small function commits a path: `git add -- PATH`, then `git commit --no-gpg-sign -m MESSAGE -- PATH`, in the user's name as Git has it. The harness's Git runs no hook, as a trial with `core.hooksPath` set showed. (**ADR-10: Let the harness, not a model's command, write to Git**, Decision.)

3. In `emacs-as-harness--load-extension`, once the text has loaded and its file is kept, make the Project and commit that one file, with the Extension's name as the message. Where any of it fails, as where Git has no name for the user, or where the text is the one committed already, the Extension is loaded and listed all the same, and nothing is said. The next one tries again. (**IO-80**, "so every version of an Extension can be had again"; **UC-65: Have a model write an Extension of one file**, Main success scenario step 4.)

4. Write these tests, and no more, in `test/emacs-as-harness-try-test.el`, with the directory the harness keeps things in below the test's own.
   - One table of what is there before an Extension is loaded, and the commits and `git status` after: nothing; an Extension kept without a repository; a guide the user changed; the directory above being a repository; another file staged, which stays staged; no name for the user in Git, where it is loaded and nothing is committed, and the next one is committed once there is a name. (**IO-80**.)
   - Two versions of one Extension: both can be had from Git. (**IO-80**, the paragraph on the writer.)
   - The longer way, with a stand-in for the model: a Conversation that can edit, started in the Project, has the guide; it writes [name].el and its tests; load_extension is approved; the merge goes through and brings the tests; `git status` is empty. (**UC-38: Have a model build an Extension**, Main success scenario steps 1 to 4.)

5. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UC-38**.)

Inferences:
- What was in the directory before it became a repository is committed as it is, whoever wrote it: the Project is of the harness's making. (**IO-80**.)
- The commits are in the user's name, since the user approved what is in them, as a merge's is. (**UC-82: Merge a Worktree's changes into the project**, Main success scenario step 3.)
- A file the user changed by hand and did not commit is shown as the version before in the question, and is overwritten once approved, as today; the user's version is then not in Git. (**UC-65**, step 3.)

Known, and left:
- An AGENTS.md written once is not brought up to date with a later harness.
- Until the first Extension of one file is loaded, there is no Project to start in. Question 67 in epic-5-story-7.md is about that.

Also: where the kept file of an Extension has changes not committed, as the user's own by hand, commit it as it is before the approved version is written over it, so that both are in Git. A row in the table of kept versions.
