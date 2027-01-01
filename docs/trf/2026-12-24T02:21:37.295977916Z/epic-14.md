---
reviewed: af12aeb
carried-out: d1635f8 6d0bc3e af12aeb
---

# User stories

This epic is TRF-117, accepted on 2027-01-01: UI-182: The review of a Worktree's changes, in place of UI-142. It has one user story with one task, whose steps are in this file. It stays in this folder, as epics 6 to 13 did.

## User story 1: See in the review that a command made a repository among the Project's files

UI-182: The review of a Worktree's changes, cases 21 and 22; UL-18: Snapshot; UI-133: The question before unmerged work is removed; BR-81: No Worktree with unmerged work is removed without the user's agreement.

### Task 1: The line, and no repository in the merge. S.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** Run on 2027-01-01 in GNU Emacs 31.1, with git 2.55.0, on a clone of 1d9ba07, a throwaway HOME, and throwaway repositories:

- The repositories of case 10 are found by `emacs-as-harness--repositories-made`, from two lists of Git's: the new files (`ls-files -o`), and what the index has (`ls-files -s`). A folder in which the index has files is passed over on purpose. So a repository made in `docs`, where the Project has files, is named nowhere.
- Git itself does not name it. To the Worktree, `docs` with a `.git` in it is an ordinary folder.
- The index names each folder that holds files of the Project. Looking in each for `.git` and `HEAD`, two calls of `file-attributes`, finds all three kinds: a `.git` folder, a `.git` file, and a bare repository. It starts no program, reads nothing of theirs, and walks nowhere.
- In a repository of 8,000 files in 1,640 folders, `emacs-as-harness--repositories-made` took 0.07 seconds before and 0.14 after, and the whole tree 0.36 and 0.39 to 0.44, all from source, not compiled.
- **A bare repository there is merged into the Project today.** Its `HEAD`, `objects`, and `refs` are new files like any other to Git. A command made one in `src`, with a program named in `src/config`. After the merge, `git status` in the Project's own `src` ran that program. The user had been shown the files in the diff, and nothing that said what they make together.
- With the first form of the steps below, the same merge brought `src/config` alone, and nothing ran. Each kind was named, in a folder, in a folder below it, and where the command had deleted the Project's files there. The 62 tests of the Worktree and the 48 of the review passed.

## Steps

Two commits: step 1; steps 2 to 9.

1. Move the citations from UI-142 to UI-182. The record's name, and its cases 1 to 20, are as they were, so the number alone changes. Find them with `git grep -l -w UI-142 -- '*.el' QA.org Elkfile README.md docs/knowledge-base`; on 1d9ba07 they were in seven `.el` files and QA.org. site/extend, site-src/extend, docs/proposals, and plans carried out keep theirs. Run `elk test-4x`, and commit this alone.

2. `emacs-as-harness--repositories-made` finds the repositories in folders of the Project. (**UI-182: The review of a Worktree's changes**, case 21.)
   - While it goes through what the index has, it keeps each folder above a path in a hash table, the Worktree's own top left out. The search of the whole list for a path that begins with a folder gives way to that table.
   - A folder of the table counts where it holds `.git`, whatever that is, as for case 10 today.
   - It counts too where it holds `HEAD` and `emacs-as-harness--repository-marks-p` is true of its names, and not already of the names the index has there. So a bare repository that the Project itself keeps, as for its tests, is not said to be made by a command.
   - A folder reached by a link does not count: its `file-truename` is compared, for those found alone.
   - It returns their names as a third list, sorted.

3. Of a bare repository there, the new files that make it one are left out of the tree: those at or below `HEAD`, `objects`, `refs`, and `commondir` in that folder, whatever their case. They join the first list the function returns. (**UI-182**, case 21, "not merged"; **UL-18: Snapshot**, "without Git repositories a command made"; **BR-76: Files are edited only in the Conversation's own Worktree**, Rule, for what makes a folder a repository.) Every other new file there, such as `config`, is shown and merged as others are.

4. The third list goes the way the second goes: `emacs-as-harness--prepare-tree`, `emacs-as-harness--write-tree` and its LEFT-OUT, `emacs-as-harness-review--fill`, and `emacs-as-harness-review--text`. Two other places take these values apart and need the change too: `emacs-as-harness--save-snapshot`, and the function given to `emacs-as-harness--make-worktree` as a Conversation starts. With the second missed, no Worktree was made.

5. `emacs-as-harness-review--text` says "Git repositories made in folders of the Project, not merged: " and the folders, by `emacs-as-harness-review--left`, right after the line of cases 10 and 11. So they are named from the Worktree's top without a last slash, five at most and "and [number] more", and odd characters are shown by number. (**UI-182**, cases 21 and 22.)

6. The line stands beside the question before a Worktree is removed as well, since that shows the same review, and cases 21 and 22 have no "only there" as 14 and 16 have. (**UI-133: The question before unmerged work is removed**, "with the review shown beside the question".) The folders count as left out, so the question is asked where nothing else would be lost: "This loses the files left out. Remove it? (yes or no)". (**BR-81: No Worktree with unmerged work is removed without the user's agreement**, Rule.) See "For the record keeper", 2.

7. Tests, each row seen failing first; where today's code passes a row, by breaking the line that guards it. How to write them is in docs/knowledge-base/writing-tests.org.
   - In test/emacs-as-harness-worktree-test.el, one table for `emacs-as-harness--repositories-made`, with `with-fake` for `emacs-as-harness--git`, which gives the index as text, and small files in the test's home folder. No Git is started, and the one call asked for is `ls-files -s -z`. Each row compares all three lists: a `.git` folder; a `.git` file, one folder down; a bare one; `HEAD` with `commondir`; `HEAD` alone, which is none; a bare one that the index holds whole, which is none; a bare one in a new folder, which stays with case 10; a link to a repository, which is named once; and none. In the trial it took 0.02 seconds.
   - The way from there to the line: where `doubles-with-git` of epic-12-story-3-task-10.md is there, one test of the review on it. Otherwise two rows in the table that is there, `emacs-as-harness-snapshot-and-review-leave-out-repositories-made-in-a-worktree`, a `.git` folder and a bare one; its Project gets a folder with a file. No new test with a real Git.
   - Six folders give "and 1 more". The question is asked with such a repository alone in the Worktree, beside the tests of `emacs-as-harness-review--lost`.

8. docs/knowledge-base/git-snapshots.org gets a heading "A repository made in a folder Git has files of", with what Git lists there for each of the three kinds, that a merge of a bare one puts a repository into the Project, and that `git status` there then runs its program, each with the code and its output. QA.org, "Review, comment, and merge", gets one box, and its count goes up by one:

   > - [ ] Ask the model to run git init in a folder of the clone that holds files → the review says "Git repositories made in folders of the Project, not merged: [folder]". Merge → your clone has no .git there.

9. Cite the records over what reifies them. Run `elk test` and `elk test-4x`. Try it with a real Git: a review, a merge, and a removal for each of the three kinds.

## For the record keeper

1. **What of a bare repository is left out.** UI-182, case 21 says "not merged" of the repository and "shown and merged as others are" of the files. For a bare one the two meet in the same folder. Recommended, and planned in step 3: leave out only what makes it a repository. What else `git init --bare` writes, 17 files such as `config` and samples of hooks, is then in the diff, and the user sees it. The other way is to leave out all the names Git uses; a file of the model's own named `config` or `info` would then be missing from the merge, and no line would name it.
2. **Whether such a repository counts as left out when a Worktree is removed.** BR-81 speaks of "files the review names as left out", and this line says "not merged". Recommended, and planned in step 6: yes, since commits made in it go with the Worktree.

## Known, and left

- A `.git` that is empty or junk is named as a repository too, as for case 10.
- A bare repository at the Worktree's own top is not named, and its files are merged. Git looks at the `.git` beside it first, there and in the Project.
- A file over 50 MB in `objects` of such a repository is named on the line of case 8 as well.
