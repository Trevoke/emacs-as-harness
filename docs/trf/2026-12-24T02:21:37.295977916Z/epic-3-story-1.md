---
reviewed: 9a5c078
---

# Tasks

The user has a model change a Project, and goes on working in it: the model's edits are in a Worktree of the Conversation's own.

What was looked at first, as ADR-15 asks. The facts are in git-snapshots.org.
- vc's own commands on working trees save no code: `vc-git-add-working-tree` asks for a branch in the minibuffer, and makes no Worktree with uncommitted changes in it. `vc-git-command` runs what is needed, and is in use here already.
- project.el takes a Worktree for a project like any other, so the user can visit its files with what Emacs has.
- For edit_file, `insert-file-contents`, a search, and `write-region` do; `replace-region-contents` saves work where a text is given whole and point and marks matter, and here is neither. No Buffer is visited, so nothing asks the user.
- For the diff the Tools return, `emacs-as-harness-views--diff` has Git compare two texts. It moves where both can use it.
- smerge-mode and ediff show a conflict that is in a file. The harness never puts one there (UC-93, Extension 3a), so neither is needed.

## Task 1: Start a Conversation in a Worktree of its own

The command, the Worktree and its branch, the replies where there is none, and the reading Tools and AGENTS.md on the Worktree's files. Its plan is epic-3-story-1-task-1.md.

Records:
- UC-90: Change a project in a Worktree, Main success scenario steps 1 and 2, and Extensions 1a to 1d, 2a, and the one question 2 of epic-3.md brings
- BR-67: A Conversation with a Worktree works on the Worktree's files
- BR-83: The default provider answers unless the user chooses another, for a Conversation that can edit
- UI-32: The command that starts a Conversation that can edit
- UI-104: The reply where a Worktree cannot be made
- UI-56: The reply where a transcript cannot be created
- UI-62: The reply where the list of providers has a bad entry
- IO-93: Where a Worktree and its branch are
- DD-23: Worktree root defcustom
- ADR-10: Let the harness, not a model's command, write to Git
- UL-8: Worktree

## Task 2: Let the model edit and write files there

edit_file and write_file, their errors, and the line of each in the view; files of passwords in a Worktree, for every Tool; and a Conversation left at its first message, found again. After this the user can try it. Its plan is epic-3-story-1-task-2.md.

Records:
- UC-90: Change a project in a Worktree, Main success scenario step 3 and Extension 3a
- BR-67: A Conversation with a Worktree works on the Worktree's files, Rule, a file of passwords, and Example 3
- UC-95: Resume a conversation, for one without a message
- UI-141: The view of one Conversation, the line of an edit
- UI-111: The words that ask which Conversation to resume, for one without a message
- BR-20: edit_file replaces text in a Worktree file
- BR-21: write_file writes a whole Worktree file
- BR-76: Files are edited only in the Conversation's own Worktree
- BR-49: A request to a Tool is checked whole before the user is asked, Rule, the Worktree a Conversation lacks
- IO-100: Arguments and results of the editing Tools
- DD-11: Tool effect, edits
- ADR-18: Keep the harness's Tools out of password files and encrypted files

Known for it, from git-snapshots.org, "Writing a changed file back as it was encoded": a file is written back in the encoding it was read in, and one that would not come out the same, or cannot hold the new text, gives an error.

No later task is foreseen.

Known from task 1: quitting Emacs while it asks for the first message leaves the Worktree, its branch, and the transcript.

10. (Settled by the record keeper on 2026-12-25; UC-90, 2b, by TRF-72.) Quitting Emacs while it asks for the first message is not cancelling: what there is of the Conversation and its Worktree is kept as it is and Emacs quits; where there is neither yet, nothing is made.

What such a Conversation is like now: opened by hand, it has its Worktree, but is failed, its first message goes without AGENTS.md, and the list signals an error for it; and nothing offers it. Step 10 of task 2 mends that. Where Emacs is ended while Git makes the Worktree, a transcript, the branch, and an empty directory named for the session_id are left, and no Worktree; it is not offered, and nothing takes them away.

Task 3 mends what the review of task 1 found: epic-3-story-1-task-3.md.

Known from the review, and left: files marked skip-worktree or assume-unchanged come out as committed; with core.autocrlf=input a CRLF file comes out LF; a repository inside the Project that is no submodule comes out as an empty folder; filters the user configured run, as for their own `git add`; a Project that holds `user-emacs-directory` is refused until emacs-as-harness-worktree-root is set elsewhere (UI-104, case 1).

For the record keeper: 19. A large file that Git does not ignore holds Emacs while it is copied into the Project's .git (600 MB: 23 s), and its bytes stay there until Git's own gc. Recommended: leave it for the prototype, and settle it with Snapshots, which are taken at each answer. It is question 30 of epic-3.md now.

Known from task 2: a link another process puts in between the last check and the write cannot be kept out with write-region; a write that fails part way, as on a full disk, leaves the file cut short.

For the record keeper: 20. A command run from a Buffer that shows a Worktree's file takes the Worktree for the Project, so that resuming says "No Conversation to resume". Recommended: a file of a Worktree belongs to the Project the Worktree is of, for every command of the harness.

Task 4 mends what the review of task 2 found: epic-3-story-1-task-4.md. Known from it, and left: a file of ASCII alone that names another coding system in a cookie gets UTF-8.

For the record keeper: 21. Without writing anything named .git, a model can make a folder that Git takes for a repository (HEAD, objects, refs, config), and Git runs a command its config names once the user visits a file there. A folder .hg does the same with Mercurial. Recommended: the harness's Tools write neither, in a successor of BR-76.

Known from task 3, and left: in a sparse checkout the Worktree is sparse as the Project is, so that a file outside its folders is on the branch but not in the Worktree's folder; keys that arrive after post-command-hook but before Emacs draws still count a view as seen.

Known from task 4, and left: C-g cannot stop a looping after-revert-hook of the user's during an edit; where another Emacs resumed a Conversation that waits for its first message here, a message typed here is added to the same transcript (from reading the code, not tried).
