---
reviewed: false
---

# User stories

They are carried out in the order they have here. The prototype is user stories 1 to 3, about seven tasks: a model edits in a workspace of its own, its changes come back by a review, and a Conversation is forked with its files. User stories 4 and 5 come after it, once the user has tried the first three.

A record named with sections is reified by a user story in those sections only. ADR-15: Use what Emacs and its packages have before writing our own, ADR-16: Build the harness's own features as Extensions, and ADR-10: Let the harness, not a model's command, write to Git, hold for every user story here.

This takes the place of what epic-5-extensions.md, user story 1, says of the Worktree.

## Why forking does not come first

A fork is worth having once a Conversation has files of its own to go another way from, and a way for them to come back. Both rest on the same thing: a commit of the files as they are, uncommitted changes and all, and a Worktree made from it. User story 1 builds that, so user story 3 adds the fork in two or three tasks. If the record keeper would rather fork before merging, user stories 2 and 3 can change places; neither rests on the other. Until user story 2 is there, a model's changes come back only by hand.

## What is there already

- The start of a Conversation with its questions, failures, and first message; `emacs-as-harness--start-conversation` and `--in-project` serve for one that can edit.
- The Tools that read the Project take its root from their context, so they work on a Worktree once that names it. So does the reading of AGENTS.md.
- The refusal of a Tool that edits, "this Conversation has no Worktree".
- `emacs-as-harness--call-with-git`, over vc's `vc-git-command`; the refusal of a file of passwords, and of a path that leads out of the Project; the diff of two texts by Git.
- The transcript's `snapshot` field and Branches section are allowed for, and nothing is written to them.

## User story 1: A model edits in a Worktree of its own

The user runs `emacs-as-harness-start-change` in a Project and says what to change. The harness makes the Conversation's Worktree from the Project's files as they are, uncommitted changes included. The model reads and edits there, and the view has a line for each edit. The user goes on working in the Project, whose files stay as they are, and can have several such Conversations at once. After its task 2 this is the first thing worth trying.

Records:
- UC-68: Change a project in a Worktree
- BR-67: A Conversation with a Worktree works on the Worktree's files
- BR-20: edit_file replaces text in a Worktree file
- BR-21: write_file writes a whole Worktree file
- BR-22: Files are edited only in the Conversation's own Worktree
- BR-60: The default provider answers unless the user chooses another, for a Conversation that can edit
- UI-32: The command that starts a Conversation that can edit
- UI-104: The reply where a Worktree cannot be made
- UI-56: The reply where a transcript cannot be created, for a Conversation that can edit
- UI-62: The reply where the list of providers has a bad entry, for a Conversation that can edit
- IO-84: Where a Worktree and its branch are
- IO-85: Arguments and results of the editing Tools
- DD-23: Worktree root defcustom
- DD-11: Tool effect, edits
- ADR-18: Keep the harness's Tools out of password files and encrypted files, for edit_file and write_file
- UL-8: Worktree

Two tasks, in epic-3-story-1.md.

## User story 2: The user reviews the changes, and merges them

From the view the user opens the review: one diff of what the model changed. C-c C-c puts it on the branch checked out in the Project, as one commit; C-c C-k sends a comment instead, and the model works on. Where it cannot be merged, the Project is as it was and the user is told which files are in the way. After a merge the Conversation goes on in the same Worktree, and the next review shows only what is new.

Records, once questions 1 and 5 to 7 are settled:
- UC-67: Merge a Worktree's changes into the project
- BR-17: User source state changes only by a change the user approved, Example 3, for a merge
- UI-105: The command that reviews a Worktree's changes
- UI-106: The review of a Worktree's changes
- UI-107: The reply to a merge

Two tasks: the review with its comment; the merge with its refusals, and the Buffers that show the merged files.

## User story 3: The user forks a Conversation with its files

Every answer has a Snapshot of the files the Conversation works on. In the view the user forks at an answer, also of a Conversation that is running. The fork has the messages up to there and a Worktree with the files as they were then, uncommitted changes and all; it is under its source in the list, and waits for the user. The source goes on as if nothing had happened. A Conversation that only reads can be forked too, so this is also how one that began with a question comes to edit.

Records, once question 8 is settled:
- UC-66: Fork a conversation with its files
- UC-59: Get the model's answer in a Conversation, Main success scenario step 4, the Snapshot, and Extension 4a
- BR-18: Saving a Snapshot changes nothing the user has
- UI-103: The command that forks a Conversation
- UI-108: The reply where a Conversation cannot be forked
- UI-13: The list of Conversations, forks
- IO-25: Where a Snapshot is kept
- IO-27: Canonical transcript fork encoding
- IO-45: Canonical transcript message encoding, Each field: snapshot
- IO-65: The events an Extension can follow, Each field: type, forked
- ADR-7: Keep Snapshots as Git commits in the Project's repository
- UL-9: Snapshot

Three tasks: a Snapshot at each answer; the fork and its transcript; the fork in the list.

## User story 4: The user removes a Worktree

After the prototype. Until then Worktrees stay under the directory DD-23 gives; `git worktree remove` and `git branch -D` take one away by hand. What it loses the user is asked about, so it is better planned once the merge has been used.

Records:
- UC-35: Remove a Worktree
- BR-68: No Worktree with unmerged work is removed without the user's agreement
- BR-69: A Worktree's branch goes with it once merged
- UI-19: The command that removes a Worktree
- UI-109: The question before unmerged work is removed

Under question 1's answer a, the branch always has a commit no other branch has, the harness's own. BR-68 and BR-69 then need successors that count the user's own commits there and not the harness's.

## User story 5: A Worktree is given the ignored files the Project names

After the prototype: nothing the model edits or the user reviews needs them. A command may, as a build that wants `config/local.el`, so it is best done with epic 4. Until then such a file is not in the Worktree.

Records:
- UC-66: Fork a conversation with its files, Main success scenario step 2, the ignored files
- IO-29: The ignored files a Worktree is given

# Questions for the record keeper

All nine are settled as recommended, by TRF-71, with five more: BR-67 to BR-69, UI-107, case 3, UI-108, case 3, UC-66, 2b, and UC-68, 1a1. The identifiers were moved to the successors, in the questions too. Questions 1 to 3 are needed before the first task, question 4 before the second, 5 to 7 before user story 2, and 8 before user story 3; 9 can wait.

## 1. What becomes of your own uncommitted changes, which the Worktree has too? (before the first task)

Example: you have added a line to `a.el` and not committed it. You ask the model to change another line of `a.el`.

As the records stand, UI-106: The review of a Worktree's changes, shows your line and the model's alike, and the harness commits and merges both. Tried with Git: after you committed your line yourself, the merge conflicted where the model's line was next to it; and where you had thrown your line away meanwhile, the merge brought it back.

- a. The harness notes the files as they were when it made the Worktree, in a commit of its own that the Worktree's branch begins with. The review and the merge have only what changed since: the model's work, as one commit on your branch. Your uncommitted changes are never committed for you. In both cases above the merge then came out right.
- b. As the records stand.
- c. The Worktree gets only what is committed. That goes against "uncommitted changes and all".

Recommendation: a. The price: your uncommitted files, untracked ones among them, are in a commit on the branch `harness/[session_id]`, so do not push that branch. Snapshots do the same already (ADR-7: Keep Snapshots as Git commits in the Project's repository, Consequences).

Successors for a:
- IO-84: Where a Worktree and its branch are: the branch begins with one commit of the Project's files as they were, uncommitted changes included.
- UC-67: Merge a Worktree's changes into the project, step 3: the harness puts what changed since the Worktree was made, or last merged, as one commit on the branch checked out in the Project's directory.
- UI-106: the diff is against the files as they were when the Worktree was made, or last merged.

## 2. What happens where the transcript of a Conversation that can edit cannot be created? (before the first task)

UC-68: Change a project in a Worktree, has no extension for it.

Example: the disk with `~/.emacs.d/emacs-as-harness/sessions/` is full.

Recommendation: the harness creates the transcript first, so that there is no Worktree to take away. A successor of UC-68 with "1e. The transcript cannot be created: 1e1. The harness makes no Worktree, and tells the user; the use case fails", citing UI-56: The reply where a transcript cannot be created.

## 3. What where the Worktree would be inside the Project? (before the first task)

Example: `~/.emacs.d` is itself a Git repository, and you want the model to change your init file. By default Worktrees are in `~/.emacs.d/emacs-as-harness/worktrees/`. Git makes one there, and it is then an untracked folder of your Project, seen by `git status` and taken for a repository of its own by `git add`. IO-84 has such a path out of the form.

Recommendation: the harness makes none, and says how to go on. A successor of UI-104: The reply where a Worktree cannot be made, with the case: "Where its directory would be in the Project, say 'Cannot make a Worktree in the Project: set emacs-as-harness-worktree-root to a directory outside it.'"

## 4. What is the model told where it edits a file of passwords? (before the second task)

ADR-18: Keep the harness's Tools out of password files and encrypted files, asks for an error, and IO-85: Arguments and results of the editing Tools, has no words for it.

Example: `write_file` with the target `secrets.gpg`.

Recommendation: "[target] may hold passwords, and is not changed", as read_file has "and is not read", in a successor of IO-85.

## 5. You have changed a file yourself that the merge would change. What now? (before user story 2)

UC-67, Extension 3b, merges nothing and names the files. It says nothing of a Buffer you have not saved.

Example: `a.el` has your uncommitted line, and the model has changed another line of it. C-c C-c says "Not merged; you have uncommitted changes in: a.el." You commit `a.el`, press C-c C-c again, and it is merged.

- a. As it stands, and a Buffer with changes you have not saved counts as well.
- b. The harness sets your changes aside, merges, and puts them back (`git merge --autostash`). It works more often; where it does not, your file is left with conflict markers.

Recommendation: a, with a successor of UI-107: The reply to a merge, case 2: 'Not merged; you have uncommitted or unsaved changes in: [files].' Changes of yours in other files, staged or not, are never in the way.

## 6. Whose commit is a merge, and what does it say? (before user story 2)

Example: you asked "Make the lines of the list longer". `git log` then has one new commit.

Recommendation: your name, as Git has it, and as its message the first line of the Conversation's first message: "Make the lines of the list longer". You are not asked; `git commit --amend` changes it. Say it in the successor of UC-67, step 3.

## 7. How do you write the comment, in the review? (before user story 2)

UI-106 has C-c C-k send a comment and does not say where you write it.

Example: the diff shows a function you do not want.

- a. C-c C-k goes to the field of the Conversation's view, where you write as always and send with C-c C-c. The diff stays beside it.
- b. A question in the minibuffer, 'Comment: '.

Recommendation: a. It needs nothing new, and a comment often has more than one line. The successor of UI-106 says "with C-c C-k goes to the field of the Conversation's view, to comment instead".

## 8. What does a fork's review show? (before user story 3)

Example: the model of a Conversation changed `a.el`, and you did not merge it. You fork at that answer, and the fork's model changes `b.el`.

Recommendation: both `a.el` and `b.el`, since both are model's work you have not taken over: the fork begins from the same commit as its source did. Where the source has no Worktree, as one that only reads, its Snapshot holds nothing but your own files, and the review shows only what comes after the fork. A successor of UC-66: Fork a conversation with its files, step 2: "…with what its source had not merged uncommitted in it…", in the place of "with what was uncommitted then uncommitted in it".

## 9. Do you want keys for the review and the fork? (can wait)

UI-103 and UI-105 give two commands, run with M-x in the view, where undoing has C-c C-u.

Recommendation: C-c C-r for the review and C-c C-f for the fork, in successors of the two.
