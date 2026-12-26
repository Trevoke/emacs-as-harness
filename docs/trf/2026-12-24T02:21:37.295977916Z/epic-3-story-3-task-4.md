---
carried-out: 896928e
---

The list shows a fork under its source, and an Extension can read a Conversation's source and Worktree. It is the last task of the user story. It comes after epic-4-story-1-task-1e.md, and needs nothing of epic-3-story-4-task-1.md, which reads what step 2 gives. It rests on nothing new of Emacs or ETAF: the list is drawn as it is now. The tests follow `docs/knowledge-base/writing-tests.org`. Steps 2 and 3 were tried on a copy of 078451f.

1. Move the citations of the records TRF-82 and TRF-83 superseded to their successors, in the comments of `*.el` and `test/*.el`: IO-72 to IO-92, IO-88 to IO-93, UC-79 to UC-90, BR-78 to BR-80, DD-15 to DD-24. Only the identifier changes: each title is the same, and the sections cited are still there. Five replacements of "ID: " by `sed` do it, some 260 places. Do it first, alone. (**IO-92: What an Extension can do with a Conversation**; **IO-93: Where a Worktree and its branch are**; **UC-90: Change a project in a Worktree**; **BR-80: A Project's Git filters run confined on a Worktree's files**; **DD-24: Command settings**.)

2. `emacs-as-harness-conversation` gives two fields more, after `:asks`. (**IO-92**, Format, and Each field: source and worktree.)
   - `:source`, a copy of the session_id in the struct's `fork` slot, nil where it is no fork. A fork resumed from its transcript has the slot too.
   - `:worktree`, what `emacs-as-harness--worktree` gives as an absolute path, nil where it has none. It looks at the disk at each read, so nothing has to be kept up to date once a Worktree is removed.

3. The list puts the rows of each Project in the order of the forks. (**UI-113: The list of Conversations**, "A fork is listed under its source, indented, where the source is listed too", and its first example.)
   - A row gets its source at its end, from `:source`. The fields before it keep their places: tests read them.
   - One small function that calls itself takes the rows of a Project, newest first as they are, and gives those whose source is not among them, each followed by its own forks, with how deep each is added at the end of the row.
   - The line gets two spaces more for each step of depth, before the status. Nothing else of the drawing changes: the row's key is still its session_id.

4. Write these tests, and no more.
   - In `test/emacs-as-harness-list-test.el`, one table of Conversations with their sources, newest first, and the lines shown: no fork; a fork newer than its source and a third Conversation newer than both; two forks of one source; a fork of a fork; a fork whose source is not open, alone and with a fork of its own. Set the `fork` slot by hand; no Git is needed. (**UI-113**.)
   - In the same file, one that point on the line of a fork of a fork gives its session_id, and stays on it when its source, resumed, is put above it. (**UI-113**.)
   - In `test/raw-api-start-test.el`, `raw-api-conversation-gives-what-a-view-needs` expects `:source nil :worktree nil` too. In `test/emacs-as-harness-worktree-test.el`, a table of a Conversation that only reads, one that edits, and a fork of it, with both fields of each. (**IO-92**, first example, and Each field: source and worktree.)

5. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UI-113**.)

Inferences:
- Two spaces more for each fork of a fork. The forks of one source stand newest first under it, and a source keeps its own place, however new its forks are. (**UI-113**, its words and first example.)
- A fork whose source is not open stands where any Conversation would, also where the source of its source is listed. Once the source is resumed, the fork moves under it. (**UI-113**, "where the source is listed too".)

Known, and left: the list does not say which Conversations have a Worktree; no record asks for it.
