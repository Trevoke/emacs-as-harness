---
carried-out: 907d0e1
---

Four small changes the record keeper agreed to for the close (TRF-89, `docs/proposals/close-draft.org`): C-c C-k on a Project's name stops nothing, the view says why a command did not run, the review says that it is being prepared, and six more options are closed to a model. The first is of this user story; the others go with it, since they are a few lines each.

It comes after epic-3-story-3-task-5.md. It rests on `docs/knowledge-base/emacs-describing.org`, heading "How many user options have a type of on or off, a number, or a fixed list alone", and on `docs/knowledge-base/writing-tests.org`. Steps 2 to 5 were tried on a copy of 0a11f90.

What was looked at first (**ADR-15: Use what Emacs and its packages have before writing our own**, Decision): the list already says whose line point is on, by `emacs-as-harness-session-id-at-point-function`; the notice while ignored files are copied is a plain `message`, taken away with `(message nil)`; Emacs marks none of the six options as risky, so only their names shut them out. Emacs has progress reporters (`make-progress-reporter`), but nothing here has steps to count.

## Steps

1. Move the citations to the successors TRF-89 gives, in the comments of `*.el` and `test/*.el`, alone, before anything else, with `sed -i -f /tmp/claude-1000/s/346669309136/scratchpad/moves89.sed`. The script leaves the titles as they are. One changed: after "BR-84: ", put "A model sets only simple user options, and none that protects the user or is the harness's own" in place of the title of BR-65, in some 33 comments. The sections cited are still there. Look through the diff: only comments change.

2. `emacs-as-harness-stop-conversation`: where it is given no session_id, the Buffer is no view, and it has a function that says which Conversation point is on, and that gives nil, stop none, ask nothing, and say 'There is no Conversation here.', whatever runs. Decide it before the Conversations that run are looked at, so that the user is not asked which. A Buffer without that function goes on as now. (**UI-139: The reply once a Conversation is stopped**, case 3; **UI-140: The command that stops a Conversation**; **IO-92: What an Extension can do with a Conversation**, Each field: at.)

3. `emacs-as-harness--shown-messages`: after the line of a run_command request comes the first line of its result's `content`, or, where the answer has none, of its `message`. A refusal has neither, and its line stays as it is. (**UI-141: The view of one Conversation**, case 2 and its example; **IO-106: Tool interaction messages**, Format; **IO-104: Arguments and results of run_command**, Each field: error.)

4. `emacs-as-harness-review--fill`: where there is a Worktree with a commit of the harness, say 'Preparing the review; C-g gives up.' before the tree is written, and take it away with `(message nil)` once the tree is there, also after an error or a quit, as `emacs-as-harness--copy-ignored` does. The review, and the question of a removal, both go through it. (**UI-142: The review of a Worktree's changes**, case 20.)
   - `emacs-as-harness-review-merge` says 'Merged into [branch].' and then shows the review anew, which would now wipe that out. Say it after the review is shown, also where the showing fails or is quit. Keep the branch from before the review is filled anew. (**UI-120: The reply to a merge**.)

5. `emacs-as-harness--variable-change`: add the six names to the three it refuses: ange-ftp-disable-netrc-security-check, imap-store-password, mml-secure-openpgp-always-trust, enable-remote-dir-locals, org-babel-no-eval-on-ctrl-c-ctrl-c, tramp-debug-to-file. An alias is refused as its option is, by the code that is there. (**BR-84: A model sets only simple user options, and none that protects the user or is the harness's own**, Rule; **IO-108: Arguments and results of the Tools that change Emacs**, Each field: error.)

6. Write these tests, and no more.
   - `raw-api-start-stops-the-conversation-the-user-is-at`: its last case has the user asked which where the function gives nil. It now expects nothing stopped, nothing asked, and the reply, with two Conversations running and with none. (**UI-139**, case 3.)
   - In `test/emacs-as-harness-list-test.el`, C-c C-k with point on the name of a Project, one Conversation of another Project running: it goes on. (**UI-140**.)
   - A table over `emacs-as-harness--shown-messages` with a run_command request and its answer: the error of a missing bubblewrap, an error of two lines, an interrupted call, a refusal, no answer yet. (**UI-141**, case 2.)
   - In the review's tests, the helpers that gather what the user is told (`review-test--press-merge`, `review-test--remove`) leave the notice out, so that the tests of merges and removals stay as they are. The fork test that removes a Worktree and compares all that is said does the same. One new test reads all that is said: the notice as the tree is written, gone afterwards; and after a merge 'Merged into [branch].' last. (**UI-142**, case 20; **UI-120**.)
   - The test that closes three names whatever their type takes all nine; load the libraries of the six first. Give it a name without the number. (**BR-84**, Rule and Example 16.)

7. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`.

## Inferences

- In the list, the reply comes wherever point is on no Conversation's line, as in an empty list too, and so in any Buffer of an Extension that says whose line point is on. IO-92 takes such a Buffer for a list, and removing a Worktree answers the same there.
- The first line of an interrupted command's error is shown too: 'run_command make check: no result: the Tool call was interrupted, and may or may not have been carried out'. (UI-141, case 2, "an error in place of a result".)
- The notice is given for every review, also a quick one.

## Known, and left

- C-g ends the wait for Git's filters, which is what takes long. In a merge, a call of Git without filters is not ended by it.
- C-c C-c looks at the files once before it merges, and says nothing while it does. With slow filters that takes as long as a review. UI-142 speaks of the review alone.
