---
reviewed: false
---

# User stories

Out of date since 2026-12-26: epic-5-story-7.md takes the place of the user stories, sizes, and questions here. Most of what they plan was built with epics 3 and 4 and with user story 4 of epic-5.md. This file is kept for its trials and inferences.

These are the user stories of UC-89: Have a model build an Extension, with what epics.md, "Order", brings forward of epics 3 and 4, and no more. epic-5.md has those of UC-64, which come before.

A record named with sections is reified by a user story in those sections only. ADR-15: Use what Emacs and its packages have before writing our own, ADR-16: Build the harness's own features as Extensions, and BR-17: User source state changes only by a change the user approved, hold for every user story here.

What was tried is in the knowledge base: emacs-loading-extensions.org, and the parts dated 2026-12-24 of git-snapshots.org and confined-commands.org.

There are 19 small tasks, and an Extension is loaded after 15 of them. "A thinner first user story", below, would have one loaded after 4, and takes a record change. It is question 1. The record keeper chose it, and TRF-58 records it: it is user story 4 of epic-5.md, and these come after it.

## User story 1: Have a model change files in a Worktree

It is now user story 1 of epic-3.md, and the review and merge of user stories 4 and 5 below are to be brought up to user story 2 there.

In any Project that is a Git repository, the user starts a Conversation that can edit and says what to change. The harness makes the Conversation's Worktree, with the Project's uncommitted changes in it. The model reads and edits files there, and the view has a line for each edit. The Project's own files stay as they are; the user looks at the result in the Worktree's directory.

Brought forward from epic 3. Size: 5 tasks (the Worktree; the command and its failures; the Tools and AGENTS.md on the Worktree's files; edit_file; write_file).

Records:
- UC-90: Change a project in a Worktree
- BR-67: A Conversation with a Worktree works on the Worktree's files
- BR-20: edit_file replaces text in a Worktree file
- BR-21: write_file writes a whole Worktree file
- BR-76: Files are edited only in the Conversation's own Worktree
- BR-83: The default provider answers unless the user chooses another, for a Conversation that can edit
- UI-32: The command that starts a Conversation that can edit
- UI-104: The reply where a Worktree cannot be made
- IO-93: Where a Worktree and its branch are
- IO-100: Arguments and results of the editing Tools
- DD-23: Worktree root defcustom
- DD-11: Tool effect, edits
- ADR-10: Let the harness, not a model's command, write to Git, for the Worktree and its branch
- ADR-18: Keep the harness's Tools out of password files and encrypted files, for edit_file and write_file
- UL-8: Worktree

## User story 2: Let the model run a command, confined

In such a Conversation the model runs a command, as the Project's tests, and works on with its output. The command can write to the Worktree alone and has no network. It ends at its time limit and when the user stops the Conversation, and nothing it started stays. A request to run unconfined is refused for now.

Brought forward from epic 4. Size: 3 tasks (running one confined; run_command with its limits and result; stopping, and the line in the view).

Records:
- UC-36: Let a model run a project's commands, all but Extension 1a
- BR-77: No command runs unconfined without the user's approval, Example 1
- BR-26: Commands run only in a Worktree
- BR-27: A stopped command leaves nothing running, Examples 1 and 2
- BR-44: A Tool's operation ends once, and in time, Rule, a command's own limit
- UI-141: The view of one Conversation, case 2
- IO-95: What a Confined command can see
- IO-104: Arguments and results of run_command, all but unconfined
- DD-24: Command settings
- DD-11: Tool effect, runs
- ADR-26: Confine commands with bubblewrap
- UL-17: Confined command

## User story 3: Ask for an Extension

The user asks for an Extension, from wherever they are. The harness makes the Project that holds their Extensions where there is none, with a guide for the model. The model writes the Extension in its Worktree and tries it in a separate Emacs until it loads and does what was asked. The user can then read the file, and load it by hand at their own risk.

Of epic 5. Size: 2 tasks (the Project, its guide, and the command; the harness and the packages in the separate Emacs). It waits for questions 2, 3, and 4.

Records:
- UC-89: Have a model build an Extension, Main success scenario steps 1 and 2
- BR-33: A form in an Extension's own language is read, not evaluated: what the guide tells the model
- IO-97: Where the user's Extensions are kept
- IO-40: The form that declares a Tool, and IO-65: The events an Extension can follow, and IO-68: What an Extension can do with a Conversation: what the guide describes
- ADR-8: Extend the harness with ordinary Emacs Lisp
- ADR-12: Evaluate a model's Emacs Lisp in a separate Emacs
- UL-10: Extension

## User story 4: Review an Extension, and load it

From the Conversation's view the user opens the review: the files as one diff, with the question over it and the functions redefined named. C-c C-k sends a comment, and the model works on. C-c C-c loads the Extension into the running Emacs, once those exact files have loaded in a separate Emacs. Where it does not load, the user is told why, and has the version before. From here on, a request ends in a loaded Extension; it is not loaded again when Emacs starts.

Of epic 5, with the review of epic 3. Size: 5 tasks (the diff of exactly what is there; the review and its comment; the try in a separate Emacs; the functions redefined; loading, and putting back).

Records:
- UC-89: Have a model build an Extension, Main success scenario steps 3 and 4, the loading, and Extensions 3a and 4a
- UC-93: Merge a Worktree's changes into the project, Main success scenario step 1, and Extensions 2a and 2b
- BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere
- BR-32: The user is told what an Extension redefines
- BR-29: The running Emacs is changed by one Conversation at a time
- UI-105: The command that reviews a Worktree's changes
- UI-142: The review of a Worktree's changes, the diff
- UI-135: The question before an Extension is loaded
- UI-27: The reply where an Extension does not load
- UL-13: Approval

## User story 5: Keep an Extension, and start without it

An Extension that was loaded is merged into the Project that holds the user's Extensions, and is loaded again when Emacs starts. Where one breaks Emacs, the user turns all of them off with a command and starts again; the harness and its Conversations are there.

Of epic 5, with the merge of epic 3. Size: 4 tasks (the commit and the merge; where it cannot be merged; the list and the start; turning Extensions off). It waits for questions 5 and 6.

Records:
- UC-89: Have a model build an Extension, Main success scenario step 4, the merge and the list, and Extension 4b
- UC-93: Merge a Worktree's changes into the project, Main success scenario steps 2 and 3, and Extensions 3a and 3b
- UI-120: The reply to a merge
- UI-28: The command that turns Extensions off
- ADR-10: Let the harness, not a model's command, write to Git, for the commit and the merge
- ADR-13: Recover from a broken Extension by starting without it

## Left out for later

- Snapshots, forking, and removing a Worktree (epic 3): no step of UC-89 needs them. Until then Worktrees stay under the directory DD-23 gives.
- The review and merge of an ordinary Project, UI-142's own words (epic 3): about 1 task more once user story 5 is there. It meets question 6 in every Project.
- IO-101: The ignored files a Worktree is given (epic 3): the Extensions' Project has none.
- UC-36, Extension 1a, and UI-122: The question before a command runs unconfined (epic 4): an Extension is tried without the network and without the user's files.
- A graphical trial of an Extension, with its fonts (IO-97, guide): Xvfb is not on the PATH here, and a batch Emacs shows whether a file loads and its functions work. An Extension that draws is first seen by the user, once loaded.
- byte-compile and checkdoc as a check of the harness's own: the guide tells the model to run them.
- Setting up epic 5's other Tools for Extensions, as undoing the load of one: ADR-13 has a restart do that.

## A thinner first user story

This is not what the records say now.

In any Conversation, one that only reads among them, the user asks for a small Extension. The model gives its name and its whole text in one request. The harness first loads that text in a separate, confined Emacs; where it fails, the model gets the error and tries again, and the user is asked nothing. Where it loads, the view shows the whole text, or the diff against the version before, with the functions it redefines, and asks. C-c C-c loads it and keeps the file where IO-97 has it; C-c C-k refuses.

Size: 4 tasks (the separate Emacs, confined, with the harness in it; the functions redefined; the Tool and its question; keeping the file, loading, and putting back). It rests on the question in the view that set_variable has already, and needs no Worktree, run_command, review, or merge. The separate Emacs, the names, and the loading are used again in user stories 3 and 4; the Tool and its question, about 1 task, are what the longer way replaces. The list and the start of user story 5, 2 tasks, can follow at once.

What it cannot do: an Extension of more than one file, a small edit without the whole text sent again, and tests or commands of the model's own.

The record change:
- UC-89: a successor, with a variation of steps 1 to 3: the model gives an Extension of one file whole, in any Conversation.
- IO-67: Arguments and results of the Tools that change Emacs: a successor with the Tool, or a record of its own: load_extension, with name and text, its errors, and its result.
- UI-82: The question before the running Emacs is changed, or UI-135: how the question shows a whole file in the view.
- UI-141, case 3: the line once the user has answered.
- UL-17: Confined command, and IO-95: a program run for a Conversation without a Worktree writes to temporary files alone.
- BR-31, BR-32, ADR-8, ADR-12, IO-97, and IO-61 stand as they are.

## Inferences

- Worktrees are made with git by way of `vc-git-command`, since vc's own command asks the user for a branch (ADR-15, Decision, "where a trial shows"). Git's hooks are off for `worktree add` too, which runs one (ADR-10, Decision).
- In a Project without a commit, `git worktree add` makes an empty Worktree on a branch without a commit; the files there are then all uncommitted, and are taken in as such (UC-90, step 1).
- The harness commits under the user's name in Git, and where none is set under the name emacs-as-harness, and never signs, since signing can ask for a passphrase (UC-93, step 2, together with BR-48: Emacs asks the user nothing of its own accord while a model answers). The message of the commit is the first line of the Conversation's first message.
- The transcript's PROJECT is the Project, not the Worktree; a resumed Conversation finds its Worktree by its session_id, and has none where the directory is gone (IO-102, PROJECT, together with IO-93).
- The AGENTS.md sent is the Worktree's (BR-67, Rule, together with UC-90, step 1).
- A request with unconfined is refused with "the user did not approve this change" until epic 4 (BR-77, Rule, together with IO-106, reason).
- The separate Emacs is the program the running Emacs is, and its PATH comes from the running Emacs's exec-path (IO-95, the paragraph on the writer).
- The review shows every file of the Worktree as text, those among them that Git ignores or that .gitattributes keeps out of a diff (BR-31, Rule, "those exact files"). A trial hid a file in each of these ways.
- "Reviewed" is told by Git's own id of the files shown: where it differs at C-c C-c, the harness shows them again (UC-93, Extension 2b).
- The harness loads the .el file itself, never an .elc beside it, which can hold something older (BR-31, Rule).
- A function counts as redefined where the file defines or advises it, the running Emacs has it, and it is not from the version of that Extension loaded before (BR-32, Rule). One defined only later, as inside with-eval-after-load, is not seen; ADR-8, Consequences, has it that nothing confines an Extension.
- Before a new version is loaded, the one before is unloaded with unload-feature. Loaded over it, a default the new version changes had no effect, and a function it dropped stayed on its hook (BR-31, Example 1, "it is in the running Emacs"). Advice and keys stay, as ADR-13, Consequences, allows.
- Where loading fails halfway, the harness puts back the functions it noted before, then loads the version before, where there is one (UC-89, Extension 4a).
- Whether the merge would conflict is asked of Git before anything is loaded, so that no Extension is loaded that cannot be kept (UC-89, step 4, together with UC-93, Extension 3a).
- Git refuses a merge that is no fast-forward where the user has staged any change, in another file too. The harness names those files as UI-120, case 2, does (UC-93, Extension 3b).
- Loading an Extension writes no entry in the transcript's Approvals section, whose form is for the answer to a Tool's request (IO-61, Format); the commit and the merge keep what was approved.
- The model is told nothing of the loading or its failure; the user can send it as a comment (UC-89, Extension 4a, "tells the user").

## Questions for the record keeper

In the order they are needed. Questions 1 to 6 are about what you see, or what touches your files or machine; 7 is wording and internals.

### 1. Do you want the thinner first user story, before the others?

Needed before anything is planned. UC-89 as it stands goes by a Worktree, a review, and a merge: an Extension is loaded after 15 tasks. For example, you ask in any Conversation for a command that inserts today's date. The model gives insert-date whole, the harness tries it apart, the view shows its 12 lines and asks, and C-c C-c loads it: 4 tasks. An Extension of three files, or one so long that sending it whole for each correction is slow, still needs the longer way.

Recommendation: yes, then the list and the start, then user stories 1 to 5. It costs about 1 task that is replaced later, and a change to the records named above.

### 2. Will you install bubblewrap, and what happens where it is missing?

Needed for the first Extension tried, on either way. On this machine `bwrap` is in neither your Guix home profile nor your user profile; I could not see the system profile. It works here when run from the store. The records settle a missing one in two ways: BR-77, Example 2, and UI-122 have the harness ask you to run the model's command unconfined, while ADR-12 has a model's Emacs Lisp run only as a Confined command. For example, without bwrap the harness would ask "This system cannot confine commands. Run it with everything you can reach? emacs --batch -l fork-button.el", at each of the model's ten tries.

Recommendation: add bubblewrap to your Guix home configuration; nobody but you should. Where it is missing, the harness tries no Extension and loads none, and says why. The question of UI-122 stays for other commands, in epic 4.

### 3. What may the separate Emacs read of yours?

Needed with question 2. IO-95 hides your home directory, and DD-24 lets nothing more be read by default. As written, a file that begins with (require 'emacs-as-harness) does not load there: "Cannot open load file: No such file or directory, emacs-as-harness". Nor does one that wraps a package, such as magit from your ~/.emacs.d/elpa, which has 107 directories; and by BR-31 it could then never be loaded.

Recommendation: where an Extension is built, the separate Emacs can read, and not write, the harness's own directory and every directory on the running Emacs's load-path, but never one that is or holds your home directory, or that holds the harness's transcripts. It gets none of your settings. The price: a model can read the code in those directories and so send it to its provider, your own Emacs Lisp among it where it is on the load-path.

### 4. With which command do you ask for an Extension?

Needed for user story 3; the thinner one needs none. UI-32: The command that starts a Conversation that can edit, is run from a buffer of the Project. The Extensions' Project (IO-97) is not there until the harness makes it, so the first time there is no such buffer, and later you would have to visit ~/.emacs.d/emacs-as-harness/extensions/ first.

Recommendation: a command of its own, `emacs-as-harness-build-extension`, run from anywhere. The first time, it makes the Project with its guide and a first commit; then it does what `emacs-as-harness-start-change` does there.

### 5. How does Emacs load your Extensions when it starts?

Needed for the start, in user story 5. UC-89, step 4, has the harness list the Extension, and no record says where, nor what reads the list. For example, fork-button is loaded today; tomorrow Emacs starts, and something in your init has to load it. The harness could write to your init file, load Extensions by itself whenever it is loaded, or give you one line to put there.

Recommendation: the harness keeps the list, and whether Extensions are off, in a file of its own, `~/.emacs.d/emacs-as-harness/loaded-extensions`. You put one line in your init, once, after the harness is loaded: `(emacs-as-harness-load-extensions)`. The harness never writes to your init, and tells you the line as long as it is missing. An Extension that signals an error at the start is named, and the others are loaded.

### 6. What becomes of a change you made yourself and did not commit?

Needed for user story 5, and in epic 3 for every Project. UC-90, step 1, puts your uncommitted changes in the Worktree. UC-93, Extension 3b, merges nothing where you have uncommitted changes to the same files. For example, you change a colour in fork-button.el by hand, then ask the model for a second button. The review shows your colour among the model's changes, and the merge says "Not merged; you have uncommitted changes in: fork-button/fork-button.el." Git refuses even where both texts are the same.

Recommendation: in the Extensions' Project, which the harness made, it commits your changes as they are when the Conversation starts, so that the review shows the model's alone and the merge goes through. In your other Projects it commits nothing of yours; how that is settled is for epic 3.

### 7. Wording and internals: may these be proposed as they stand?

- Once loaded: '[Extension] is loaded.' And while your init lacks the line of question 5: '[Extension] is loaded. To load it whenever Emacs starts, put (emacs-as-harness-load-extensions) in your init file.'
- UI-27, where no version was loaded before: '[Extension] did not load: [error].', without 'The version before stays.'
- Without bubblewrap: 'Cannot try an Extension: bubblewrap (bwrap) is not installed.'
- UI-28, which has no reply: 'Extensions are off from the next start of Emacs.' and 'Extensions are on from the next start of Emacs.'
- C-c C-k in a review asks in the minibuffer: 'Comment: '.
- IO-100, the error ADR-18 asks for: "[target] may hold passwords, and is not changed", as read_file says "and is not read".
- UC-90, a new extension where the transcript cannot be created: the harness removes the Worktree and its branch, and tells you as UI-56 has it. epics.md has had this open.

Recommendation: yes to all.
