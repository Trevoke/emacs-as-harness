---
carried-out: 95b7b77
---

One command, run from anywhere, starts a Conversation that builds an Extension; the model has it loaded by its name alone, from the Worktree; and its commands there see the harness. It comes after epic-5-story-7-task-1.md, and closes the user story. It rests on `docs/knowledge-base/confined-commands.org`, "A separate Emacs sees neither the harness nor the user's packages, unless it is given them", and on what is there: the try, its libraries, the question, the loading, and `emacs-as-harness-start-change`. The tests follow `docs/knowledge-base/writing-tests.org`. Steps 1 to 4 were tried on a copy of c8bca47.

1. The command `emacs-as-harness-build-extension`, with the prefix argument of `emacs-as-harness-start-change`: it makes the Project with the function of task 1, and calls `emacs-as-harness-start-change` with `default-directory` bound to its root. Where the Project cannot be made or has no commit, as where Git has no name for the user, it starts nothing and says 'Cannot make a Worktree: [what Git says].' (**UI-128: The command that has an Extension built**; **UC-89: Have a model build an Extension**, Main success scenario step 1; **UI-104: The reply where a Worktree cannot be made**.)

2. load_extension without a text. (**IO-108: Arguments and results of the Tools that change Emacs**, Format, and Each field: description and text; **UC-89**, step 3.)
   - The Tool's description is the record's, and `text` is optional.
   - In `emacs-as-harness--carry-out`, where the arguments become a plist for a Tool that asks, a request to load_extension without a text gets that of [name]/[name].el in the Worktree. From there on nothing changes: the check, the try, the question, the Approval, and the loading have the text as it was read then, so what a command writes to the file while the user reads is not loaded. (**BR-28: An Approval covers one exact change**, Rule; **BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere**, Rule.)
   - Read it inside the `condition-case` that gives the check's errors to the model. Read outside, an error ended in a timer, and the model never got an answer. (**BR-54: Every Tool call has an answer before the model is sent more**, Rule.)
   - The file is found and refused as read_file does it: take its checks out into a function both call. So no link leads out of the Worktree, and no password file is read. (**ADR-18: Keep the harness's Tools out of password files and encrypted files**, Decision.)

3. What commands in the Extensions' Project see. (**IO-95: What a Confined command can see**, Each field: readable and variables.)
   - Take what `emacs-as-harness--try-arguments` works out into a function of its own: the libraries, the kept file of each loaded Extension, and EMACSLOADPATH for them. Both use it.
   - In `emacs-as-harness--command-arguments`, where the Worktree's repository is that of the Extensions' Project, by true names, bind them read-only beside the readable directories, before the Worktree and before what hides the repository's settings, and set EMACSLOADPATH. In every other Project nothing changes.

4. In the guide, two lines are now others. (**IO-97: Where the user's Extensions are kept**, Each field: guide.)
   - The harness, the user's packages, and each loaded Extension can be required in a command.
   - load_extension is called with the name alone, once the tests pass.

5. Write these tests, and no more, in `test/emacs-as-harness-try-test.el`.
   - The test of the longer way from task 1 starts with `emacs-as-harness-build-extension`, from a Buffer in no Project, where there is no Extensions' Project yet; and load_extension is given the name alone. (**UC-89**, Main success scenario; **UI-128**.)
   - One table of load_extension without a text, and the error the model gets, the user not being asked: no such file; a folder of that name; a link that leads out; more than 20000 characters; a Conversation without a Worktree. After each, the Conversation has its answer. (**IO-108**, Each field: text and error; **IO-106: Tool interaction messages**, Each field: message.)
   - The file changed while the question is open: what is loaded, kept, and committed is what was shown. (**BR-28**, Rule.)
   - One table of commands and what they say: in the Extensions' Project, `(require 'emacs-as-harness)`, and one that requires a loaded Extension, both load; in another Project the first does not, and EMACSLOADPATH is empty. (**IO-95**.)

6. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UC-89**.)

7. One run with a real model, by hand and not kept as a test: the server `docs/knowledge-base/emacs-test-tools.org` names, a batch Emacs with a throwaway HOME, and `emacs-as-harness--kept-directory` below it. Ask with `emacs-as-harness-build-extension` for a command that says how many words of the region occur only once, with a test. (Emacs has count-sentences already.) Read the text of the question before approving: it is loaded into that Emacs unconfined. Then the command works, the Extension is listed and committed, and the merge brings the test. Mend the guide where the model goes wrong by it. (**UC-89**, Success guarantee.)

Inferences:
- The errors where the text is left out: "[name]/[name].el does not exist", "is not a file", "is outside the Project", "cannot be read", and "may hold passwords, and is not read", as read_file says them; and "missing argument: text" in a Conversation without a Worktree, where it is not optional. (**IO-108**, Each field: text; **IO-106**, Each field: message.)
- A name alone is taken in any Conversation with a Worktree, whatever its Project. (**IO-108**, Each field: text.)
- 2a and 2b of **UC-98: Have a model write an Extension of one file** hold for both ways: it is the same Tool.

Known, and left: what a Confined command can read in the user's load-path, it can print to the model's provider, as **ADR-26: Confine commands with bubblewrap**, Consequences, has it.
