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
- UC-90: Change a project in a Worktree
- BR-67: A Conversation with a Worktree works on the Worktree's files
- BR-20: edit_file replaces text in a Worktree file
- BR-21: write_file writes a whole Worktree file
- BR-76: Files are edited only in the Conversation's own Worktree
- BR-83: The default provider answers unless the user chooses another, for a Conversation that can edit
- UI-32: The command that starts a Conversation that can edit
- UI-104: The reply where a Worktree cannot be made
- UI-56: The reply where a transcript cannot be created, for a Conversation that can edit
- UI-62: The reply where the list of providers has a bad entry, for a Conversation that can edit
- IO-93: Where a Worktree and its branch are
- IO-100: Arguments and results of the editing Tools
- DD-23: Worktree root defcustom
- DD-11: Tool effect, edits
- ADR-18: Keep the harness's Tools out of password files and encrypted files, for edit_file and write_file
- UL-8: Worktree

Two tasks, in epic-3-story-1.md.

## User story 2: The user reviews the changes, and merges them

From the view the user opens the review: one diff of what the model changed. C-c C-c puts it on the branch checked out in the Project, as one commit; C-c C-k sends a comment instead, and the model works on. Where it cannot be merged, the Project is as it was and the user is told which files are in the way. After a merge the Conversation goes on in the same Worktree, and the next review shows only what is new.

Records, once questions 1 and 5 to 7 are settled:
- UC-93: Merge a Worktree's changes into the project
- BR-17: User source state changes only by a change the user approved, Example 3, for a merge
- UI-105: The command that reviews a Worktree's changes
- UI-142: The review of a Worktree's changes
- UI-120: The reply to a merge

Two tasks, in epic-3-story-2.md: the review with its comment; the merge with its refusals, and the Buffers that show the merged files.

## User story 3: The user forks a Conversation with its files

Every answer has a Snapshot of the files the Conversation works on. In the view the user forks at an answer, also of a Conversation that is running. The fork has the messages up to there and a Worktree with the files as they were then, uncommitted changes and all; it is under its source in the list, and waits for the user. The source goes on as if nothing had happened. A Conversation that only reads can be forked too, so this is also how one that began with a question comes to edit.

Records, once question 8 is settled:
- UC-97: Fork a conversation with its files
- UC-99: Get the model's answer in a Conversation, Main success scenario step 4, the Snapshot, and Extension 4a
- BR-18: Saving a Snapshot changes nothing the user has
- UI-103: The command that forks a Conversation
- UI-143: The reply where a Conversation cannot be forked
- UI-113: The list of Conversations, forks
- IO-25: Where a Snapshot is kept
- IO-27: Canonical transcript fork encoding
- IO-45: Canonical transcript message encoding, Each field: snapshot
- IO-65: The events an Extension can follow, Each field: type, forked
- ADR-24: Keep Snapshots as Git commits in the Project's repository
- UL-18: Snapshot

Four tasks, in epic-3-story-3.md: a Snapshot at each answer; the fork and its transcript; the ignored files a Worktree is given; the fork in the list.

## User story 4: The user removes a Worktree

After the prototype. Until then Worktrees stay under the directory DD-23 gives; `git worktree remove` and `git branch -D` take one away by hand. What it loses the user is asked about, so it is better planned once the merge has been used.

Records:
- UC-94: Remove a Worktree
- BR-81: No Worktree with unmerged work is removed without the user's agreement
- BR-69: A Worktree's branch goes with it once merged
- UI-19: The command that removes a Worktree
- UI-133: The question before unmerged work is removed

Under question 1's answer a, the branch always has a commit no other branch has, the harness's own. BR-81 and BR-69 then need successors that count the user's own commits there and not the harness's.

## User story 5: A Worktree is given the ignored files the Project names

Task 3 of user story 3 covers all of it, for a fork and for a Conversation that edits alike: epic-3-story-3-task-3.md. It comes right after the first task of epic 4, since a command may need such a file, as a build that wants `config/local.el`. Nothing is left to plan here.

Records:
- UC-90: Change a project in a Worktree, Main success scenario step 1, the ignored files
- UC-97: Fork a conversation with its files, Main success scenario step 2, the ignored files
- IO-101: The ignored files a Worktree is given
- UI-123: The notice while the ignored files are copied
- UI-124: The reply where an ignored file is not copied

# Questions for the record keeper

All nine are settled as recommended, by TRF-71, with five more: BR-67 to BR-69, UI-120, case 3, UI-143, case 3, UC-97, 2b, and UC-90, 1a1. The identifiers were moved to the successors, in the questions too. Questions 1 to 3 are needed before the first task, question 4 before the second, 5 to 7 before user story 2, and 8 before user story 3; 9 can wait.

## 1. What becomes of your own uncommitted changes, which the Worktree has too? (before the first task)

Example: you have added a line to `a.el` and not committed it. You ask the model to change another line of `a.el`.

As the records stand, UI-142: The review of a Worktree's changes, shows your line and the model's alike, and the harness commits and merges both. Tried with Git: after you committed your line yourself, the merge conflicted where the model's line was next to it; and where you had thrown your line away meanwhile, the merge brought it back.

- a. The harness notes the files as they were when it made the Worktree, in a commit of its own that the Worktree's branch begins with. The review and the merge have only what changed since: the model's work, as one commit on your branch. Your uncommitted changes are never committed for you. In both cases above the merge then came out right.
- b. As the records stand.
- c. The Worktree gets only what is committed. That goes against "uncommitted changes and all".

Recommendation: a. The price: your uncommitted files, untracked ones among them, are in a commit on the branch `harness/[session_id]`, so do not push that branch. Snapshots do the same already (ADR-24: Keep Snapshots as Git commits in the Project's repository, Consequences).

Successors for a:
- IO-93: Where a Worktree and its branch are: the branch begins with one commit of the Project's files as they were, uncommitted changes included.
- UC-93: Merge a Worktree's changes into the project, step 3: the harness puts what changed since the Worktree was made, or last merged, as one commit on the branch checked out in the Project's directory.
- UI-142: the diff is against the files as they were when the Worktree was made, or last merged.

## 2. What happens where the transcript of a Conversation that can edit cannot be created? (before the first task)

UC-90: Change a project in a Worktree, has no extension for it.

Example: the disk with `~/.emacs.d/emacs-as-harness/sessions/` is full.

Recommendation: the harness creates the transcript first, so that there is no Worktree to take away. A successor of UC-90 with "1e. The transcript cannot be created: 1e1. The harness makes no Worktree, and tells the user; the use case fails", citing UI-56: The reply where a transcript cannot be created.

## 3. What where the Worktree would be inside the Project? (before the first task)

Example: `~/.emacs.d` is itself a Git repository, and you want the model to change your init file. By default Worktrees are in `~/.emacs.d/emacs-as-harness/worktrees/`. Git makes one there, and it is then an untracked folder of your Project, seen by `git status` and taken for a repository of its own by `git add`. IO-93 has such a path out of the form.

Recommendation: the harness makes none, and says how to go on. A successor of UI-104: The reply where a Worktree cannot be made, with the case: "Where its directory would be in the Project, say 'Cannot make a Worktree in the Project: set emacs-as-harness-worktree-root to a directory outside it.'"

## 4. What is the model told where it edits a file of passwords? (before the second task)

ADR-18: Keep the harness's Tools out of password files and encrypted files, asks for an error, and IO-100: Arguments and results of the editing Tools, has no words for it.

Example: `write_file` with the target `secrets.gpg`.

Recommendation: "[target] may hold passwords, and is not changed", as read_file has "and is not read", in a successor of IO-100.

## 5. You have changed a file yourself that the merge would change. What now? (before user story 2)

UC-93, Extension 3b, merges nothing and names the files. It says nothing of a Buffer you have not saved.

Example: `a.el` has your uncommitted line, and the model has changed another line of it. C-c C-c says "Not merged; you have uncommitted changes in: a.el." You commit `a.el`, press C-c C-c again, and it is merged.

- a. As it stands, and a Buffer with changes you have not saved counts as well.
- b. The harness sets your changes aside, merges, and puts them back (`git merge --autostash`). It works more often; where it does not, your file is left with conflict markers.

Recommendation: a, with a successor of UI-120: The reply to a merge, case 2: 'Not merged; you have uncommitted or unsaved changes in: [files].' Changes of yours in other files, staged or not, are never in the way.

## 6. Whose commit is a merge, and what does it say? (before user story 2)

Example: you asked "Make the lines of the list longer". `git log` then has one new commit.

Recommendation: your name, as Git has it, and as its message the first line of the Conversation's first message: "Make the lines of the list longer". You are not asked; `git commit --amend` changes it. Say it in the successor of UC-93, step 3.

## 7. How do you write the comment, in the review? (before user story 2)

UI-142 has C-c C-k send a comment and does not say where you write it.

Example: the diff shows a function you do not want.

- a. C-c C-k goes to the field of the Conversation's view, where you write as always and send with C-c C-c. The diff stays beside it.
- b. A question in the minibuffer, 'Comment: '.

Recommendation: a. It needs nothing new, and a comment often has more than one line. The successor of UI-142 says "with C-c C-k goes to the field of the Conversation's view, to comment instead".

## 8. What does a fork's review show? (before user story 3)

Example: the model of a Conversation changed `a.el`, and you did not merge it. You fork at that answer, and the fork's model changes `b.el`.

Recommendation: both `a.el` and `b.el`, since both are model's work you have not taken over: the fork begins from the same commit as its source did. Where the source has no Worktree, as one that only reads, its Snapshot holds nothing but your own files, and the review shows only what comes after the fork. A successor of UC-97: Fork a conversation with its files, step 2: "…with what its source had not merged uncommitted in it…", in the place of "with what was uncommitted then uncommitted in it".

## 9. Do you want keys for the review and the fork? (can wait)

UI-103 and UI-105 give two commands, run with M-x in the view, where undoing has C-c C-u.

Recommendation: C-c C-r for the review and C-c C-f for the fork, in successors of the two.

# Questions for the record keeper, second batch

The number 10 is settled, and is in epic-3-story-1.md. The record keeper agreed to 11 to 18 as recommended on 2026-12-25, with "1 file changed" for one file in the review; TRF-72 records them, with 10. The identifiers were moved to the successors, in the questions too. What a quit leaves while Git makes the Worktree (transcript, branch, empty directory) is left until after the prototype.

## 11. What happens to a file of the Worktree that you have open in a Buffer? (before task 2)

Example: you look at `a.el` in the Worktree while the model works, and it changes a line there. Or you have typed into that Buffer and not saved it.

Recommendation: a Buffer without unsaved changes shows the new text at once, with point in its place. Where you have unsaved changes, the model may not change the file: it is told "[target] has changes the user has not saved in Emacs", and can say so to you. Otherwise the file and your Buffer hold two versions, and saving yours would undo the model's. A business rule of its own, and the error in a successor of IO-100: Arguments and results of the editing Tools.

## 12. How do you see an edit in the view? (before task 2)

UC-90: Change a project in a Worktree, step 3, has each edit shown. By UI-141: The view of one Conversation, its line is `edit_file a.el`, and it is the same where the edit failed.

Example: the model gives a passage that is not in the file, and then the right one: two lines alike, and one change.

Recommendation: a successor of UI-141 with one case more: "Where a file was edited, say '[operation] [file]: +[lines added] -[lines taken away]', and where it was not, '[operation] [file], not changed'". So `edit_file a.el, not changed`, then `edit_file a.el: +2 -1`. The text itself is for the review.

## 13. How do you find a Conversation again that you left at its first message? (before task 2)

You settled that its state is kept. Now `emacs-as-harness-resume-conversation` does not offer it, since it goes by the first message.

Example: you ran `emacs-as-harness-start-change`, were asked for the message, and quit Emacs. The Worktree is there.

Recommendation: a successor of UI-111: The words that ask which Conversation to resume: one with a Worktree and no message is given as 'no message yet ([time], [session_id])'. A successor of UC-95: Resume a conversation, says that it is opened as waiting, and that its first message is sent as in a new one. One without a Worktree holds nothing, and is not offered.

## 14. What does the model get back for a new file? (can wait)

IO-100, content, has it get the change as a diff.

Example: it writes a file of 300 lines; the result is the same 300 lines again, each with a "+". They stay in all it is sent from then on.

Recommendation: for a new file "[target] is new, with [number] lines" in the place of the diff, in the same successor of IO-100. If not settled now, the diff is built.

## 15. What holds an Extension's own Tool to the Worktree? (can wait)

BR-76: Files are edited only in the Conversation's own Worktree, speaks of every Tool whose effect is edits. The harness can hold its own two to it. An Extension's Tool is Emacs Lisp in your Emacs, and ADR-8: Extend the harness with ordinary Emacs Lisp, has it that nothing confines it. What holds now: it is refused where the Conversation has no Worktree, and otherwise is given the Worktree as its root.

Example: an Extension declares `rename_file` with the effect edits, and its function takes `/home/me/notes.org` as the model gives it.

- a. It runs, and answers for itself. You approved the Extension's text.
- b. It is refused, as an Extension's Tool that runs a program is.

Recommendation: a, said in a successor of BR-76: "The harness holds its own Tools to this; a Tool of an Extension is given the Worktree, and keeps to it by itself." With b no Extension could add an editing Tool.

## 16. What does the review say where the Conversation has no Worktree? (before user story 2)

Example: C-c C-r in the view of a Conversation that only reads.

Recommendation: 'This Conversation has no Worktree.' in the echo area, as a case in a successor of UI-142: The review of a Worktree's changes. The same successor can say '1 file changed' where it is one; now it is '1 files changed'.

## 17. What of a file the model wrote that Git ignores? (before user story 2)

Example: `.gitignore` names `*.local.el`, and the model writes `paths.local.el`. Git leaves it out of the review, and out of the merge, without a word.

- a. The review names such files under its first line: 'Left out, since Git ignores them: paths.local.el'. With more than five, the first five 'and [number] more'.
- b. They are shown and merged like any other. A build's files would come along once commands can run.

Recommendation: a, in the same successor of UI-142.

## 18. May the model write anything named `.git`? (before task 2)

BR-76 keeps it from the Worktree's own `.git` file alone. A `.git` folder that it writes deeper down has commands run as soon as Git looks there (git-snapshots.org).

Recommendation: no, at any depth, in the same successor of BR-76 as question 15.

# Questions for the record keeper, third batch

19 to 21 are in epic-3-story-1.md. 22 to 26 are needed before task 2 of user story 2, the merge; none is needed before its task 1. If agreed, they are one successor of UC-93: Merge a Worktree's changes into the project, one of UI-120: The reply to a merge, and one of BR-73: A Buffer that visits a file the model edits shows the new text.

## 22. What if the Project is not ready for a commit?

UC-93, step 3, puts the changes "on the branch checked out in the Project's directory". There may be none, or you may be in the middle of something of your own.

Example: you began `git revert`, and it waits for you to go on. Git would let the harness put its commit in between.

Recommendation: nothing is merged. An extension of UC-93, and three cases of UI-120:
- 'Not merged; no branch is checked out in the Project.'
- 'Not merged; finish or abort the [merge, rebase, cherry-pick, revert, am, or bisect] in the Project first.'
- 'Not merged; the Project has no commit yet.'

## 23. What if the Project's branch is another by the time you merge?

Example: the review says "2 files changed for main". You switch to `release`, come back to the review, and press C-c C-c.

Recommendation: the review is shown again, now "for release", and nothing is merged until you press C-c C-c there; Extension 2b of UC-93 with "or another branch was checked out". Where `main` has only got commits of yours since, the merge goes on: the changes are the ones you read, and where they no longer fit, it is a conflict.

## 24. Is the merge's commit signed, where you sign yours?

Example: `commit.gpgsign` is set. To sign, Git asks for the passphrase, which in a terminal can take the screen from Emacs while Emacs waits for Git.

- a. It is not signed. `git commit --amend -S` signs the last one.
- b. It is signed where your configuration says so, and a merge whose signing fails is refused.

Recommendation: a for the prototype, said in UC-93, step 3. Your commit hooks do not run either, as ADR-10: Let the harness, not a model's command, write to Git, has it.

## 25. When does the Worktree's branch get its commit?

UC-93 has it in step 2, before the merge can fail. The review is against what was last merged, and that is read from the harness's last commit on that branch.

Example: a merge is refused for a conflict. With the commit made already, the next review would say 'No changes.', though nothing was merged.

Recommendation: the harness commits to the Worktree's branch once the changes are in the Project. Until then they stay uncommitted there, and every review shows all that is not merged.

## 26. What do your open Buffers show after a merge?

BR-73 speaks of files a Tool edits in the Worktree, not of your own in the Project.

Example: `a.el` is open, with nothing unsaved, and the merge changes it. Emacs would show the old text, and ask you about it once you type.

Recommendation: such a Buffer shows the merged text at once, with point in its place. One with unsaved changes is never met, since the merge is refused for it. A Buffer whose file the merge deleted stays as it is. BR-73's successor says both.

## 27. Are characters that cannot be seen shown in the review? (before task 2)

The question before an Extension shows characters that are invisible or turn the direction of text by their numbers. The review shows them as Emacs does, so that a line can read otherwise than it runs.

Example: the model writes a string that holds a right-to-left override; the line in the review reads as harmless, and is merged.

Recommendation: they are shown in the review as in that question, in a successor of UI-142.

# Questions for the record keeper, fourth batch

28 and 29 are at the end of epic-3-story-2.md. 30 and 31 are needed before task 1 of user story 3, the Snapshot at each answer.

## 30. Does a Snapshot hold very large files that Git does not know?

This is question 19 again. A file you have neither committed nor ignored is copied into the Project's `.git` for a Snapshot, and stays there as long as the Snapshot does.

Example: a video of 600 MB lies in the Project. The Snapshot at the first answer takes 23 seconds and 600 MB in `.git`; each later answer takes 23 seconds again.

- a. New files of more than 50 MB are left out, of Snapshots and of a new Worktree. A fork or a Worktree is then without that file. Files Git already knows are always in.
- b. Everything is in, and where it takes too long, the answer has no Snapshot (question 31). With such a file no answer would ever have one.

Recommendation: a, in a successor of UL-18: Snapshot, and one of IO-93: Where a Worktree and its branch are. Where one is left out as a Worktree is made, the echo area says 'Left out of the Worktree, being over 50 MB: [files].', in a UI record of its own. At answers nothing is said.

## 31. What if saving a Snapshot takes long?

UC-99: Get the model's answer in a Conversation, step 4, saves the Snapshot first, then shows the answer. Emacs is not held meanwhile. It takes about 0.05 seconds with 3,000 files and 0.3 with 100,000.

Example: the answer is there, but a filter of your Git configuration waits for a network that is down.

Recommendation: after ten seconds the answer is shown without a Snapshot, and cannot be forked at. C-c C-k in that time does the same at once: it gives up the Snapshot, not the answer. Both in a successor of UC-99, in Extension 4a.

# Questions for the record keeper, fifth batch

32 to 34 are at the end of epic-3-story-2.md. 35 and 36 are needed before task 2 of user story 3, forking at an answer.

## 35. Which model provider answers in a fork?

UC-97: Fork a conversation with its files does not say. BR-83: The default provider answers unless the user chooses another speaks of starting and resuming alone; read by its Rule, a fork, where you chose nothing, would get the default provider.

Example: the default provider is on another machine, and you started the Conversation with `home`, a provider on your own. You fork it at an answer and send a message. With the default provider, all of the messages up to there would go to the other machine, without a question where you agreed to that machine before.

Recommendation: the source's provider answers in the fork, for as long as it is open. A successor of BR-83 with a fork in its Rule and an example.

## 36. What is said where a Conversation has no answer yet?

UI-143: The reply where a Conversation cannot be forked has words for an answer without a Snapshot, not for no answer at all.

Example: you press C-c C-f while the first answer is still on its way.

Recommendation: 'Cannot fork here: there is no answer yet.', as a case in a successor of UI-143.

Settled: questions 35 and 36 as recommended, in TRF-76.
