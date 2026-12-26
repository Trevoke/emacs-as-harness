---
carried-out: 37bbb1a, 372987f
---

Two cases of removing a Worktree, settled in TRF-85, and the mends the review of 87af263 and 36743da asks for. The first part is steps 1 to 3, 5, 6, 9, 10, and 12 to 16, with the rows of step 11. The second part is what TRF-86 settled: steps 4, 7, and 8, their tests, and the move of citations. It comes after the first.

Before it: nothing. It rests on `docs/knowledge-base/git-snapshots.org`, "What can keep a change out of a diff of two trees, or take lines from it", "Finding what a Worktree was last merged at", and "A folder without write permission keeps a Worktree from being removed"; and on `docs/knowledge-base/writing-tests.org`.

Looked at first (**ADR-15: Use what Emacs and its packages have before writing our own**, Decision): Git's reflogs, `git update-index --really-refresh`, `GIT_ATTR_SOURCE`, and Emacs's jit-lock do most of it; `emacs-as-harness-review--entries`, `--changed`, and `--stamp` do the rest.

## Settled in TRF-85

1. Where the review cannot be made, as where a filter fails or a named pipe is in the way, ask 'It cannot be told what this loses. Remove it? (yes or no) ', without a review beside it, in place of 'Not removed: ...'. After a yes the Worktree is removed; the look once more after the answer does not refuse it for the same error. The same holds where the looks of steps 6 to 8 fail; it does not hold for step 9, which refuses. (**UI-130: The question before unmerged work is removed**, case 5; **BR-79: No Worktree with unmerged work is removed without the user's agreement**, Rule.)
2. Where point is on no Conversation, say 'There is no Conversation here.', in the list on a Project's line and in any other Buffer. (**UI-131: The reply once a Worktree is removed, or not**, case 4.)
3. Move the citations of UI-126 and UI-127, in comments alone, to UI-130 and UI-131.

## The review

5. Draw the numbers of unseen characters only where the text is displayed. `emacs-as-harness-review--show-unseen` takes a start and an end, removes its own overlays between them, and draws them anew; `--fill` registers it with `jit-lock-register` after `diff-mode` is on, and no longer calls it over the whole Buffer. Step 4 does away with this for binary files, but not for a large text file. (UI-125, "A character of the diff that cannot be seen, or that turns the direction of the text, is shown by its number".)
6. See files marked assume-unchanged or skip-worktree. In `emacs-as-harness--prepare-tree`, once the index is copied: where `ls-files -v -z` has an entry whose letter is lower-case or S, run `update-index -q --really-refresh` on the copy, with `-c core.sparseCheckout=true`, and pass over its status, which is 1 where a file changed. That clears both marks on files that are there, and leaves the files a sparse checkout does not have. The user's own index is not touched. Snapshots gain by it too. (**UL-16: Snapshot**, definition; **BR-18: Saving a Snapshot changes nothing the user has**, Rule; UI-125.)

## What a removal loses

9. Where something is mounted below the Worktree, refuse with 'Not removed: something is mounted in it.', before `--open-folders`, which would otherwise change modes in there. Look for the Worktree's true name and a "/" in the fifth field of `/proc/self/mountinfo`, where a space, tab, line break, and backslash are written as `\040` and so on; where that file is missing, go on. `find -xdev` or a device number does not do: a folder of the same disk can be mounted too. (UC-84, Extension 2a and Minimal guarantee; UI-131, case 3.)
10. Compare all that would be lost after the answer. `emacs-as-harness-review--text` returns, in place of t, every file left out with its `emacs-as-harness-review--stamp`; `--lost` compares the question, the tree, that list, and the commits, in place of the text of the review, which names five files at most. (UC-84, Minimal guarantee; BR-79, Rule.)

## Tests

Write these, and no more; each seen to fail first. Then run both test commands.

11. Rows in `emacs-as-harness-remove-asks-before-work-is-lost`:

    | Row | Question |
    |---|---|
    | A filter that fails | It cannot be told, without a review |
    | Marked assume-unchanged, then edited | 1 file |
    | Marked skip-worktree, then edited | 1 file |
    | Only a file over the limit (bind `emacs-as-harness--large-file`) | the files left out |
    | Only a repository made there | the files left out |

    (UI-130, cases 1, 3, and 5; UC-84, Extension 1a.)
12. Rows in `emacs-as-harness-remove-keeps-the-worktree`: a Project's line of the list (UI-131, case 4); a mounted folder, with a stand-in for what is read of `/proc/self/mountinfo`, the path holding a space (case 3).
13. Make `emacs-as-harness-remove-asks-again-where-a-file-changed` a table of what changes while the question is open: a new file, as now; the text of a file already counted, the number staying the same; the sixth ignored file; a commit made and dropped. Each is asked again. (UC-84, Minimal guarantee.)
14. That a quit does not stop a removal halfway: in one existing removal, note `inhibit-quit` as `emacs-as-harness--remove-worktree` is called. (UC-84, Success guarantee.)
15. A row for the fork's `--not HEAD`, in `emacs-as-harness-a-fork-begins-with-what-its-source-had-not-merged`: the user commits in a Worktree on a branch of their own, and takes that branch into the Project with Git; a Conversation that only reads is then started and forked. The fork has no changes; without the guard it shows the user's commit as one. (**IO-93: Where a Worktree and its branch are**, the paragraph on the writer.)
16. In the review's tests: a binary file is named and its bytes are not there; with `*.txt -diff` in a new `.gitattributes`, the changed line of a text file is there still. In `emacs-as-harness-review-shows-by-its-number-what-cannot-be-seen`, call `jit-lock-fontify-now` in place of `font-lock-ensure`. (TRF-86; UI-125.)

## Second part

What TRF-86 settled, tried on a copy. What the steps above say of a commit, a staged file, or a binary file, in steps 10, 13, and 16, is done here where it was not before.

4. Name a binary file as Git does, and do not show its contents: leave `--text` out of the diff of the review's text. Alone, that lets a `.gitattributes` the model writes (`*.txt -diff`) hide a change in a text file. So give that one call `GIT_ATTR_SOURCE`, naming the empty tree, in its environment: Git then reads no `.gitattributes`, and goes by the contents alone. Get the empty tree's id from `git hash-object -t tree /dev/null`, as `emacs-as-harness--check-out-snapshot` does, since a SHA-256 repository has another. Do not give it to the other calls: `check-attr`, which finds the filtered files, needs the attributes. (**UI-132: The review of a Worktree's changes**, case 13; **UC-82: Merge a Worktree's changes into the project**, Stakeholders and interests, i1.)
7. Find the user's commits that go with the Worktree. (**BR-81: No Worktree with unmerged work is removed without the user's agreement**, Rule and Examples 5 and 6; **UC-87: Remove a Worktree**, Extension 1a and Minimal guarantee; **UI-132**, cases 14 and 15; **UI-133: The question before unmerged work is removed**, cases 6, 8, and 9; **BR-69: A Worktree's branch goes with it once merged**, Rule.)
   - A commit counts where all of this holds:
     - it can be reached from the Worktree's HEAD, its own branch, or an entry of the reflog of either (`git log -g --format=%H`, asked for each, a failure being none);
     - nothing else holds it: `--not BASE --exclude=refs/heads/harness/SESSION-ID --glob=refs/`, and each entry of the reflog of `refs/stash`, since `refs/stash` itself names the newest stash alone. BASE is the commit the review is against; what was on the branch at the last merge can be reached from it;
     - it is not the harness's (`--invert-grep --grep='^The files as they were$'`, as `--check-out-snapshot` has it);
     - it adds or changes a file whose version there is neither in the present files nor in the base. A deletion alone loses nothing. Read its files with `--entries` and `diff-tree --no-commit-id --root --diff-merges=first-parent`, and compare with `--changed`.
   - Its files do not count in [number]. Where neither a changed file nor staged work would be lost, ask 'This loses commits on no other branch. Remove it? ', or 'This loses commits on no other branch, and the files left out. Remove it? '.
   - Put 'Also lost: commits on no other branch: [subjects]' under the first line of the review shown beside the question, through `emacs-as-harness-review--left`, and in no other review. Set `emacs-as-harness-review--tick` after it and after the line of step 8, so that a merge from that review still works.
   - This takes the place of the look at the own branch: `own`, `elsewhere`, and `--branch-there-p` go. Split a line at its first space, not at 40 characters: a SHA-256 id is longer.
8. Count a staged version that is neither in the base nor in the present files: the files that `diff-index --cached` names both against the base and against the tree of the present files, deletions left out. They count in [number], each file once, and 'Also lost: staged files: [files]' stands after the line on commits. What the harness stages itself, at a merge or a fork, is in one of the two. After the answer, `--lost` compares them too, with what step 10 names. (**BR-81**, Rule and Examples 7 and 8; **UI-132**, cases 16 and 17; **UI-133**, case 7.)
17. Move the citations, in comments alone: UC-84 to UC-87, BR-79 to BR-81, UI-125 to UI-132, and UI-130, as UI-126 where it is still there, to UI-133.
18. Write these tests, and no more, each seen to fail first; then run both test commands. More rows in `emacs-as-harness-remove-asks-before-work-is-lost`:

    | Row | Question | Lines 'Also lost' |
    |---|---|---|
    | Committed on a detached HEAD, then back | commits | the subject |
    | Committed, then `reset --hard HEAD~1` | commits | the subject |
    | The same, with an ignored file | commits, and the files left out | the subject |
    | The same, with a changed file | 1 file | the subject |
    | The same, on a tag | none | none |
    | The same, held by a stash that is not the newest | none | none |
    | Committed, then removed by a second commit | commits | the first subject alone |
    | Two commits of one file, then merged | none | none |
    | Staged, then put back | 1 file | staged files |
    | Staged as a new file, then deleted | 1 file | staged files |

    The row there is, "a commit on its own branch, another checked out", now asks about 1 file, and names the commit. In one row answer no, and merge from that review. (BR-81, Examples 5 to 8; UI-132, cases 14 and 16; UI-133, cases 6 to 9.)

Of the eight guards the reviewer broke unnoticed, three go with the code of step 7 (own branch without a commit of the harness, its files not compared, `--branch-there-p`); steps 11 to 15 hold the other five.

## Inferences

- A commit whose files are all in the present files, or in the base, is not lost, though its message is: BR-81 speaks of changes.
- A commit amended with other text, or rebased, counts as dropped, also after a merge: the commit before the change was not on the branch as it was merged. (BR-81, Rule.)
- Where the own branch has no commit of the harness left, but the branch checked out has, the harness can tell what is lost, and says it. (UI-133, case 4, is for the branch checked out.)
- A file both staged and then changed further counts once, and is named in the line on staged files too.

## Known, and left

- What the user committed, took out again, and then merged is not asked about, as BR-81 has it.
- Commits are found by the reflog; where the user has turned it off, a dropped commit is not seen. One still on the own branch is.
- What a clean filter drops from a file is not seen: the review says 'No changes.'
- A change inside a repository of its own, while the question is open, is not seen.
- A Buffer with unsaved text of a file of the Worktree is not named.
- A copied ignored file whose original is gone, or changed since, does not count.

## Found while building the first part, to be built with the second

- Refuse also where something is mounted at the Worktree's own directory, with the same words: Git empties it before it fails. (**UC-87: Remove a Worktree**, Minimal guarantee.) A row in the table of tests.
- See the deletion of a file marked assume-unchanged: clear that mark in the copied index for each file that has it. (**UL-16: Snapshot**.) A row in the table of tests.

## Known since the second part

- To be mended with what the review finds: give the review's diff `GIT_ATTR_NOSYSTEM=1` and `core.bigFileThreshold=512m`, and rows for the clauses no test guards (a commit's version that the base or the present files hold, a deletion alone, a staged version equal to the present file, the own branch's reflog).
- Left: `info/attributes` in the user's own repository can have a text file named as binary. A user's commit with the message "The files as they were" is taken for the harness's. Versions only in the stages of a conflict are not counted. Hundreds of lost commits make the removal slow.
