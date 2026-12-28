---
carried-out: 7cbb890, be8ebcf, 3d0d7c3, a238209, 0bbca70, de984cf, 5f73d7d
---

A command run in the view of a Conversation works in its Worktree, or else in its Project; one run in the list, in the Project point is on; an Extension's Tool, in the directory of the Conversation that asks for it.

It is the first task of epic-9.md, and comes before epic 8, story 2.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** `default-directory` is all that is needed: C-x C-f, M-x compile, `project.el`, and the harness's own commands go by it. Tried at 115f5ff on a copy, GNU Emacs 31.1 in batch, with two Projects, one whose directory is gone, one on another machine that does not exist, and a Worktree.

- Today a view opened from a third directory has that directory, and so does the list. A Conversation started from either was for that one.
- With the change, the view had the Worktree, or the root; a Conversation started in the view with a Worktree was for the Project the Worktree is of. The list had the root of the Project for its name and for each line under it.
- For the Project on another machine, opening its view and the list, moving through the list, and sending a message from the view asked Tramp only about the names of files. No process and no connection came of it.
- No event tells of a removed Worktree (**IO-116: The events an Extension can follow**, Each field: type). A view left in a directory that is gone fails at whatever starts a process there, so the command that removes it sets the view's directory.
- A `let` of `default-directory` around a Tool's function is seen by describe_symbol where it reads the Buffer that is current: it gave the Project's root as that Buffer's directory. `emacs-as-harness--outside-value`, which the harness has, gives the value outside every `let`, and gave the right one.
- The Tools that change Emacs are not called through that `let`: one that sets `default-directory` in the current Buffer would lose the value as it ends.

## Steps

### First commit: the citations whose words did not change

1. By a script, as the table in epic-9.md has it: comments in the `.el` files, and the `:RECORDS:` lines of QA.org. Nothing else changes in `git diff`; the ids left are those the table leaves. Run `elk test` once.

### Second commit: the work

2. The view. One small function gives the current Buffer the directory of its Conversation, from the `:worktree` and `:root` of `emacs-as-harness-conversation`, as they are, without following links or expanding "~". It is called as a view is opened, before it is shown, and as an event other than `writing` brings it up to date. (**UI-161: The view of one Conversation**, "The directory of that buffer"; **IO-117: What an Extension can do with a Conversation**, Each field: root and worktree; **BR-51: Nothing goes to another machine without the user's agreement**, Rule.)

3. The command that removes a Worktree calls it for the Conversation's view, where there is one, once the Worktree is gone. The other two places that take a Worktree away do so before there is a view. (**UI-161**, "while it has one"; **UI-19: The command that removes a Worktree**.)

4. The list. After each command in it, by a `post-command-hook` of its own, its directory is the root of the Conversation on whose line point is, or, on a Project's name, that of the newest Conversation under it. On neither it is the directory of the Buffer the command that shows the list was last run from, which that command keeps, unless it is run in the list itself. The command sets it too, since point may already be on a line. (**UI-162: The list of Conversations**, "The list's directory is the root of the Project".)

5. The Tool. `emacs-as-harness--carry-out` binds `default-directory` to the context's `:root` around the call of a Tool's function. It is bound there, and not in `emacs-as-harness--call-tool`, whose tests call it without a context. (**IO-129: The form that declares a Tool**, Each field: function.)
   - `emacs-as-harness--variable-content` takes the value it gives from `emacs-as-harness--outside-value`. (**BR-90: describe_symbol describes commands, functions and variables and refuses undeclared operations**, Rule.)

6. `extensions-guide.md` gets one line after that on loading: "A Tool's function is called with the Conversation's directory as default-directory. What it leaves to run later, as a timer or a process's sentinel, has to keep :root from the context itself." (**IO-129**, Each field: function.)

7. Write these tests, and no more, each seen failing first:
   - In `test/emacs-as-harness-views-test.el`: the directory of a view opened from elsewhere, without a Worktree and with one; and of one on another machine, where a handler made for the test counts what is asked, and nothing that looks at a file is.
   - In `test/emacs-as-harness-worktree-test.el`, in the test that removes one: the view's directory afterwards is the Project's root.
   - In `test/emacs-as-harness-list-test.el`: by keys, the directory on a Project's name, on a line under it, on another Project's line, and in an empty list; the last after the command was run from a second Buffer.
   - In `test/emacs-as-harness-test.el`: a declared Tool gives its `default-directory` while another Buffer is current; and describe_symbol of `default-directory`, in that Buffer, gives the Buffer's own.
   - On the copy ten tests failed since they stand in for a Conversation, or for a Tool's context, without a root: nine of the view, as a text grows, and `raw-api-request-drops-a-tools-operation-where-harness-is-unloaded`. They get a root; the code does not learn to do without one.

8. Cite the records over what reifies them, IO-129 for the lines left of IO-40 among them. Run `elk test` and `elk test-4x`.

9. Try it with keys, in a throwaway Emacs: a Conversation with a Worktree, C-x C-f and M-x compile in its view; the Worktree removed, and both again; then a Conversation started from the list on another Project's line.

## Known, and left

- M-x cd in a view holds until the next event. **UI-161** has the directory by the Conversation.
- Where the user removes a Worktree outside the harness, the view's directory is right again at the next event, and until then a command there says that the directory is missing.
- Where the Project's directory is gone, the view has it all the same, as the record says. M-x compile there fails, with Emacs's own words, and no Conversation is started from there, also where a repository stands around it.
- A buffer of a file that was never saved, in a folder that is not there, is taken for one not yet made: a Conversation started there is for the repository around it.
- In a folder that is not made yet, an indirect Buffer of a new file, a Buffer given its file by `set-visited-file-name`, and a Buffer without a file now get "Not in a Project".
- A Tool that changes Emacs runs in whatever directory is current as it is called, which from a view is now the Project's. Nothing bound it before either.
- A relative `emacs-as-harness-session-root` or `emacs-as-harness-worktree-root` is taken from the directory that is current. It was before, too.
- A Conversation whose root names a Tramp method that Emacs does not know cannot be read, and the list leaves it out. Only a made-up root has one.
