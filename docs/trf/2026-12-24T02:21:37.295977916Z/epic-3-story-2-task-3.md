---
carried-out: 9b3b048
---

What the review of 6d8d302 found. It comes before task 2, the merge. Trials: scratchpad rev-e3r1/lab. The tests follow `docs/knowledge-base/writing-tests.org`.

1. edit_file and write_file refuse a target below an entry of the Worktree's index that is a commit of another repository (mode 160000), a submodule or a repository inside the Project: its folder is empty in the Worktree, and what is written there is in no review and no merge. The model is told "[target] is in another repository, and is not changed". (**UC-93: Merge a Worktree's changes into the project**, Success guarantee; **IO-106: Tool interaction messages**, Each field: message.)
2. `core.ignoreStat=false` among the settings of `emacs-as-harness--call-with-git`, so that no file is marked as unchanged when the Worktree is made; `diff.orderFile=/dev/null` for the diff. (**UC-93**, interest i1; **UI-142: The review of a Worktree's changes**.)
3. The review keeps no undo, and beside its tree it keeps `buffer-chars-modified-tick`, taken once it is filled. The merge, in task 2, shows the review again where the tick is another: undo, C-c C-w, R, C-c C-d, and C-c RET n all change the text though the Buffer is read-only. (**UC-93**, interest i1, "take the work they have read, and nothing else".)
4. `--first-parent` in the search for the harness's last commit. Where there is none, as after `git commit --amend` over it, the review says so in place of an error without words: 'No commit of the harness is left on this branch.' (**UI-142**, "against the files as they were when the Worktree was made".)
5. Git's warnings stay out of its answers: `emacs-as-harness--git` keeps standard error apart, and gives it where Git fails. See to it that task 2 can send output to a file by the same way. (**UI-142**, its words.)
6. Rows in tests that are there, each of which fails with the behaviour broken: a `.gitmodules` with `ignore = all`; a line break in an ignored file's name; the short id where no branch is checked out; a carriage return; C-c C-k with point away from the field; a transcript that cannot be read where the user cancels. (**UI-142**, cases 3 and its words; **UC-93**, Extension 2a; **UC-90: Change a project in a Worktree**, Extension 2a.)
7. Cite the records, and run `elk test` and `elk test-4x`. (**UC-93**.)
