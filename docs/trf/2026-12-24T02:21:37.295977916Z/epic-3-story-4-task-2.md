---
carried-out: false
---

Two cases of removing a Worktree, settled in TRF-85, and what the review of 87af263 and 36743da finds, added below.

1. Where the review cannot be made, as where a filter fails or a named pipe is in the way, ask 'It cannot be told what this loses. Remove it? (yes or no) ', without a review beside it, in place of 'Not removed: ...'. After a yes the Worktree is removed; the look once more after the answer does not refuse it for the same error. (**UI-130: The question before unmerged work is removed**, case 5; **BR-79: No Worktree with unmerged work is removed without the user's agreement**, Rule.)
2. Where point is on no Conversation, say 'There is no Conversation here.', in the list on a Project's line and in any other Buffer. (**UI-131: The reply once a Worktree is removed, or not**, case 4.)
3. Move the citations of UI-126 and UI-127, in comments alone, to UI-130 and UI-131. A row for 1 and for 2 in the tables of tests there are, seen to fail first; run both test commands.
