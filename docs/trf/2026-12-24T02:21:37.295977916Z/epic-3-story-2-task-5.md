---
carried-out: false
---

What the review of 5da5955 found. It comes before the merge goes to the user's try-out. Trials: scratchpad rev-merge/lab, run with `bash run.sh a.el`. The tests follow `docs/knowledge-base/writing-tests.org`. Steps 6 to 9 wait for questions 37 to 40 of epic-3-story-2.md.

1. The Worktree's index is set after a merge with `read-tree --reset`, so that the marks of a sparse checkout stay: without them the next review has every file outside the sparse folders deleted, and a merge deletes them from the user's branch. Test: a sparse Project merged twice, with nothing of the files outside in the second review or the second commit. (**UC-71: Merge a Worktree's changes into the project**, Minimal guarantee; **UI-114: The review of a Worktree's changes**, "or last merged".)

2. Where Git gives up a merge part way, by an error of its own, what it wrote of the reviewed files is put back as the branch has them, and the new ones it made are taken away. Only a file whose content is the merged one, or that the merge took away, is touched: anything else has been written by another since. What cannot be put back stays, and is named by the next merge as now. Buffers of those files show what is there. Test: a folder that cannot be written. (**UC-71**, Minimal guarantee; **UI-115: The reply to a merge**, case 3.)

3. `merge-tree` runs with `merge.renames=false`: what is merged goes into the files the review named, and where the user has renamed one it is a conflict. Test: a file the user took away, and another of theirs like it. (**BR-17: User source state changes only by a change the user approved**, Rule; **UC-71**, interest i1.)

4. The merge commit's message goes to `commit-tree` by a file or its standard input, so that a long first line is no error. (**UC-71**, step 3.)

5. Tests for what nothing holds now: the second look for the user's changes, over the files a merge would write, unless step 3 makes it needless, and then the look goes; quitting held off; what the review is against changed since; `submodule.recurse`, in a repository with a submodule. Take step 7's `read-tree` out once and see step 1's test fail. (**UC-71**, Extensions 2b and 3b, Minimal guarantee.)

6. (Question 37.) A write after which a folder below the Worktree's root would hold `HEAD` and `commondir` is refused as one that would hold HEAD, objects, and refs is. (**BR-72: Files are edited only in the Conversation's own Worktree**, Rule.)

7. (Question 38.) The review names the changed files that a filter of Git's rewrites. (**UI-114**.)

8. (Question 39.) Nothing is merged, or shown to be merged, where the Worktree is on another branch than its own. (**UC-71**, step 3; **UI-115**.)

9. (Question 40.) The review names the new files over 50 MB that it leaves out. (**UI-114**.)

10. Run `elk test` and `elk test-4x`.
