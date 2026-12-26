---
carried-out: 1a11b68
---

What the second review, of f08b812, found: in putting back what Git gives up, in the review, and in the Snapshots. Trials: scratchpad rev-merge2/lab. The tests follow `docs/knowledge-base/writing-tests.org`. Question 42 of epic-3-story-3.md is settled in TRF-78; step 6 is step 6 of epic-3-story-3-task-2a.md.

1. A line of Git's that begins with a tab is a file of the user's only where it follows Git's own words that files would be overwritten or lost. Otherwise what Git wrote is put back and its words are given. Test: a required filter that fails with a tabbed line. (**UC-82: Merge a Worktree's changes into the project**, Minimal guarantee; **UI-120: The reply to a merge**, cases 2 and 3.)

2. Which files are put back is decided for all of them first, while the merge's own files are still there; then the files named .gitattributes are put back before the others. Test: a merge given up that brings a .gitattributes with an `eol`, and one that changes it. (**UC-82**, Minimal guarantee.)

3. The review asks Git once for each filter's name, not for each file. (**ADR-15**; **UI-132: The review of a Worktree's changes**, case 6.)

4. On a branch without a commit the review says 'No commit of the harness is left on this branch.' (**UI-132**, case 5.)

5. Tests for what nothing holds: the answer is added once where the Snapshot is done before the ten seconds and they then pass; a file named `a[1].txt` is put back, and only it. (**UC-81: Get the model's answer in a Conversation**, step 4; **UC-82**, Minimal guarantee.)

6. (Question 42.) The harness's own folders, where they lie in the Project, are in no Snapshot and no Worktree. (**UL-16: Snapshot**.)

7. Run `elk test` and `elk test-4x`.
