---
carried-out: 3b14f23
---

What TRF-74 settled, but for the merge itself, which comes next (epic-3-story-2-task-2.md). The tests follow `docs/knowledge-base/writing-tests.org`. Each step: look first at what the code and Emacs do already (ADR-15).

1. Move the citations of `*.el` and `test/*.el` to the successors: UC-67 to UC-71, UC-70 to UC-72, UC-69 to UC-73, UC-56 to UC-74, BR-71 to BR-72, BR-70 to BR-73, UI-112 to UI-114, UI-107 to UI-115, UI-102 to UI-116.

2. A write after which a folder below the Worktree's root would hold `HEAD`, `objects`, and `refs` is refused, and so is anything named `.hg` wherever `.git` is, with the error `.git` gives now. A path or a link with `.git` or `.hg` in it is looked at as it was given, and as its true path. Whatever case a file system without case takes for the same name is refused as `.git` is today. (**BR-72: Files are edited only in the Conversation's own Worktree**, Rule, Examples 4, 6, and 7.)

3. In the review, a character of the diff that cannot be seen, or that turns the direction of the text, is shown by its number, by the function that shows an Extension's text. The text sent with a comment, the count of files, and what the merge will compare stay those of the diff itself; diff-mode still finds its hunks and goes to the file. (**UI-114: The review of a Worktree's changes**.)

4. 'No commit of the harness is left on this branch.' stands in the review by those words, and cites case 5. It is there now without a record; where it already does so, only the citation and a test's row are new. (**UI-114**, case 5.)

5. Any key the user has bound to the command that sends a message approves as C-c C-c does; M-x does not, and a keyboard macro does not. The one second, and both ends in sight, hold for each such key. The question before an Extension is loaded follows. (**UI-116: The question before the running Emacs is changed**.)

6. A file in a Worktree belongs to the Project the Worktree is of, in each command of the harness that finds the Project from where the user is: starting, resuming, starting one that edits, and any other found. One function gives the Project; the commands ask it. (**BR-74: A file in a Worktree belongs to the Project the Worktree is of**, Rule, Examples 1 and 2.)

7. Write a failing test for each of steps 2 to 6 before its code; a row in a test that is there where one fits. Run `elk test` and `elk test-4x`.

TRF-75 was accepted while this was built: the citations of UC-59, UC-72, UL-9, IO-84, and ADR-7 move to UC-75, UC-76, UL-14, IO-87, and ADR-21 with the next task.
