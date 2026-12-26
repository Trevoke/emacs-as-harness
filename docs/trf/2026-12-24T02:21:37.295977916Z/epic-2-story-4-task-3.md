---
carried-out: 9a5c078
---

After a merge the user reads 'Merged into [branch].' also where the review shown anew fails or is ended with C-g. It mends finding 1 of the review of 907d0e1. It rests on `docs/knowledge-base/writing-tests.org`.

## Steps

1. In `emacs-as-harness-review-merge`, an error or a quit of the review shown anew ends there, and 'Merged into [branch].' is said last. Today it goes on to Emacs's command loop, which writes over the reply. (**UI-120: The reply to a merge**; **UC-93: Merge a Worktree's changes into the project**, step 3.)
   - Test, seen failing first: change the test of the reply so that the merge command signals nothing where the second preparing of the review fails, and where it is quit; the last thing said is 'Merged into main.', and the Project has the commit.
2. In `test/raw-api-start-test.el`, take out the comment over the resume table that is no citation.
3. Run `elk test-4x`.

## Inferences

- The reason the review shown anew failed is not told: the next C-c C-r tells it. The reply to a merge has one line.

## Known, and left

- A C-g pressed while the merge itself holds quits off takes effect after the reply, and Emacs may then write "Quit" over it. *Messages* has the reply.
