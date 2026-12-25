---
carried-out: 3b14f23
---

What the review of 1046ae3 found. It comes after task 3; step 1 waits for question 21 of epic-3-story-1.md. Trials: scratchpad rev-e3t2/lab. The tests follow `docs/knowledge-base/writing-tests.org`.

1. A write after which a folder below the Worktree's root would hold `HEAD`, `objects`, and `refs` is refused, and so is anything named `.hg` wherever `.git` is: either has a program of the model's run once the user visits a file there. (Question 21; **BR-76: Files are edited only in the Conversation's own Worktree**, Rule.)
2. Where the Project is itself a Worktree, its files of passwords are looked up through that one first. (**BR-67: A Conversation with a Worktree works on the Worktree's files**, Rule and Example 3.)
3. A cancel at the first message takes nothing away where the transcript holds a message by then, as from another Emacs. (**UC-79: Change a project in a Worktree**, Extension 2a, "which holds no message".)
4. The view's line is true: quitting is held off over the write and the revert together; a request that ran out of time keeps its line, as one without an answer does; a new file is told by its content's first words, not by its hunks. (**UI-110: The view of one Conversation**, case 4.)
5. The user's Buffer keeps its narrowing and stays read-only where the user made it so. (**BR-73: A Buffer that visits a file the model edits shows the new text**, Rule; inference.)
6. Take out the second asking of `emacs-as-harness--password-file-p` in `emacs-as-harness--edited-file` and `emacs-as-harness--read-file`, and `target` from what is looked at for `.git`; the true path is enough. (**ADR-15**.)
7. Rows in tests that are there, each of which fails with the behaviour broken: a password file by a link, both ways; the mode of a file with two names; a diff that cannot be made; ", not changed" for a refusal; AGENTS.md once where the first message is sent again; the modes kept by a revert. (**BR-67**, Example 3; **BR-20: edit_file replaces text in a Worktree file**, Example 1; **UI-110**, case 4; **UC-73: Resume a conversation**, 2c1; **BR-73**.)
8. Cite the records, and run `elk test` and `elk test-4x`. (**UC-79**.)

Steps 2 to 8 were carried out in d99b5c5; question 21 is settled in TRF-74, and step 1 is step 2 of epic-3-story-2-task-4.md. With step 1, a path or a link with .git in it is looked at again as it was given.
