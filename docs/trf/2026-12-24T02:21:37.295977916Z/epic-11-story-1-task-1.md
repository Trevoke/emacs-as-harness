---
carried-out: ac505b5 f453518 74664d0
---

The user starts a Conversation from a Buffer in no Project, asks, and gets an answer about that Buffer. The model is given nothing else that is open.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** Read in today's code, and run in GNU Emacs 31.1, `emacs -Q --batch`:

- Whether a Buffer is in a Project stays with `emacs-as-harness--project-root`, which asks `vc-responsible-backend`. It gives nil in the case this task is about, and needs no change.
- A Buffer object says by `buffer-live-p` whether it is open. A Buffer opened later under the same name is another object. So a closed Buffer counts as not open here, and no other is taken for it; knowing it again is task 2.
- `custom-variable-p` tells a user option: it holds for fill-column, and not for kill-ring. `local-variable-p` tells whether a variable has a value of its own in a Buffer.
- `abbreviate-file-name` with `file-name-handler-alist` nil gave ~/notes/todo.org for a local file, and left /ssh:nohost.invalid:/home/a/b.org as it is.
- `emacs-as-harness-escape-unseen` shows a line break as `\N{U+000A}`, and leaves a backslash alone.
- `json-parse-string` reads `src\u005f` as `src_`.
- `(expand-file-name "AGENTS.md" nil)` gives the file in whatever directory is current. A root that is nil has to be asked about before each use, and never passed on.

## Steps

1. The citations first, a commit of their own, by the table in epic-11.md, in every `.el` file and QA.org. Match whole identifiers: UI-31 is not UI-310. Nine lines quote words that changed; `grep` for the old ones finds none after it:
   - "grouped under the name of their [[UL-4][Project]]'s root directory", four times, has [[UL-22][Project]] now. The one that goes on with ", the newest first" quotes only up to there: the words between are new.
   - "it is that of the buffer the command was last run from" is "the list's directory is that of the buffer the command was last run from".
   - "one whose Project cannot be read is given among the others" is "one whose Project or Buffer cannot be read is given among the others".
   - "The harness shows an open [[UL-1][Conversation]] in a buffer of its own", three times, begins with "emacs-as-harness" now.

2. What a Conversation is about. (**UC-106: Ask about a Buffer**, Main success scenario step 1; **BR-96: A Conversation about a Buffer is given that Buffer and what describes Emacs**, Rule; **UL-21: Workspace**, definition.)
   - The Conversation keeps, where its root is nil, the Buffer itself, with the name and the file it had when a message was last sent while it was open, or as the Conversation was started. One of the two, root or this, is always there.
   - One function gives, for a session_id, what that Conversation is about, or nil where it is for a Project or not open in the running Emacs. The Tools, the message, and the view all go by it.
   - Another gives the name shown: "*notmuch*", the abbreviated file, or "Buffer mail", with a backslash doubled, and then `emacs-as-harness-escape-unseen`. It binds `file-name-handler-alist` to nil. (**UI-174: The name shown of a Buffer a Conversation is about**, its words and cases 1 and 2.)

3. The command that starts one. (**UI-168: The command that starts a Conversation**; **BR-95: A folder is taken for a Project where version control keeps it**, Rule and Examples 1 to 4; **UC-107: Inspect a project read-only**, Extension 1c; **UC-106**, Extensions 1a to 1e.)
   - Where the current Buffer shows a Conversation about a Buffer, as `emacs-as-harness--buffer-conversation` tells, or point is on such a Conversation's line, as `emacs-as-harness-session-id-at-point-function` tells, the new one is about the same Buffer, open or not. This is looked at before the directory.
   - Otherwise it is for the Project, where there is one, and else about the current Buffer.
   - The providers are asked for and faults are told as for a Project.
   - The command that starts one that can edit makes nothing without a Project. It says the words it has today, or, in the view of a Conversation about a Buffer or on its line, 'Not in a Project: this Conversation is about [Buffer].' Both come before the words on a model that is not set. (**UC-106**, Extension 1c; **UI-171: The reply where there is no Project**, its words and case 1.)

4. The transcript. (**IO-147: Canonical Org transcript encoding**, Format, Each section: BUFFER and FILE, and its refused examples; **IO-138: Canonical transcript message encoding**, for `src\u005f`.)
   - Written with BUFFER, and FILE where the Buffer visits one, in place of PROJECT.
   - Read back, by `emacs-as-harness--read-transcript`: BUFFER is a JSON string, FILE an absolute path in one; anything else is a fault at its line. Without this, a transcript whose first message was cancelled would be taken for one that holds a message, and be left.
   - `emacs-as-harness--put-provider` looks for the PROJECT line, and would write no PROVIDER. It goes by either.
   - Opened by the command that resumes, such a Conversation has the name and the file, and no open Buffer, until task 2. The question that offers it calls it unreadable until story 2.

5. The first message, and each after it. (**UC-106**, Main success scenario step 2 and Extensions 2a and 2b; **UC-108: Follow several Conversations at once**, Extension 3d; **IO-146: OpenAI-style raw API interaction messages**, Format and Each field: buffers.)
   - The question is 'User message about [Buffer]: '. (**UI-169: The words that ask the user for a Conversation's first message**, case 1.)
   - No AGENTS.md is looked for. (**UC-106**, Main success scenario step 2, which names the user's message alone.)
   - The line for the model names that Buffer alone, with " (unsaved)" as today, by the name it has now; where it is not open, by the name kept, and " It is not open." (**BR-96**, Examples 1 and 8.)
   - Where it is not open, the user is told so once the message is written and the request is under way, so that the question about another machine does not cover it. This holds for the first message, for one from the view, and for an Extension's. (**UI-167: The reply where the Buffer of a Conversation is not open**; **IO-148: What an Extension can do with a Conversation**, the paragraph after the fields.)

6. The Tools. (**BR-96**, Rule; **BR-15: Only enabled Tools are offered to a model**, Rule; **BR-4: Undeclared operations are refused**, Rule; **UC-110: Get the model's answer in a Conversation**, Extension 2a.)
   - One function gives the names enabled in a Conversation: those of `emacs-as-harness-enabled-tools`, and in one about a Buffer only the seven of **BR-96** among them. Both the offer to the model and `emacs-as-harness--carry-out` go by it, so that what is not offered is refused, "operation not declared".
   - A Tool gets nil for :root, and "/" as its directory. (**IO-150: The form that declares a Tool**, Each field: function.)
   - read_buffer, list_buffers, and describe_symbol take the session_id from their context, which they leave unused today, and give what **IO-145: Arguments and results of the inspection Tools**, Each field: outside, has. describe_key, apropos, read_library, and show_artifact stay as they are.
   - read_buffer: another open Buffer is outside. The name of the Buffer the Conversation is about, once that is closed, is "not open", also where another Buffer has that name now. A Buffer that may hold passwords is refused as in any Conversation. (**BR-96**, Examples 2, 8, and 10; **BR-89: read_buffer reads Emacs buffers and refuses undeclared operations**, Rule.)
   - list_buffers: the line of another Buffer is its name, without a tab. (**BR-96**, Example 3.)
   - describe_symbol: the value where the variable is a user option and no other Buffer is named, or where it has a value of its own in the Buffer the Conversation is about and that one is named. Else the words of **IO-145**. Whether it has a value in another Buffer is not said either. (**BR-96**, Examples 5 and 6.)

7. The answer has no Snapshot, and is added at once. `emacs-as-harness--save-snapshot` is not called. (**UC-110**, Extension 4a.)

8. What else reads the root:
   - `emacs-as-harness-conversation` gives :root nil, :buffer, :file, and :worktree nil; for a Project, :buffer and :file nil. (**IO-148**, Format and Each field: root, buffer, and file.)
   - The view's directory is the Buffer's while that is open, and else the user's home directory; an Artifact has the same. The view brings it up to date after each command in it, by a `post-command-hook` of its own, as the list does, since no event tells that a Buffer was killed. (**UI-173: The view of one Conversation**, "The directory of that buffer".)
   - The list puts such a Conversation under the name shown of its Buffer, in the looks of a Project's name, and its directory there is that of a view of one. Without this, the list fails at the first event. A new key for the group must not equal a directory. What is started from a Buffer's name, or with point on no line, comes with story 2. (**UI-172: The list of Conversations**, its words.)
   - `emacs-as-harness--project-here` goes through the roots of all open Conversations, and must pass over nil.

9. QA.org: the line on a folder without Git, which has "Not in a Project" for the command that starts one, says that instead for the command that starts one that can edit. A line is added: from *scratch* outside any Project, ask what is in it. (**UC-106**, Main success scenario; **UI-171**.)

10. Write these tests, and no more, each seen failing first. How to write them is in docs/knowledge-base/writing-tests.org. Each file loads test/test-home.el, and each test binds `emacs-as-harness-worktree-root` and `emacs-as-harness-session-root` to folders of its own.
    - In `test/raw-api-start-test.el`, against its server: from a Buffer in no Project, with init.el open beside it, the question asked, the request's messages and the names of its Tools, the transcript, and an answer without a Snapshot. The current directory holds an AGENTS.md, which is not sent.
    - There too: a Buffer killed while the question is open, and one killed before a further message; the line, the reply, and that the message is sent. A cancelled question leaves no transcript.
    - There too, a table of where a Conversation is started from: a file in a Project, a Buffer without a file in one, a Buffer in none, the view of a Conversation about a Buffer with the home directory a repository, the same with the Buffer closed, and the view of a Conversation for a Project.
    - In `test/emacs-as-harness-test.el`, a table over the Tools with **BR-96**, Examples 2 to 6 and 10; a value of its own in the Buffer; and the same requests in a Conversation for a Project, which give what they give today (Example 9).
    - There too: a transcript with BUFFER and FILE written and read back, with a name that holds a quotation mark, a line break, and src_; and the three faults: neither line, a BUFFER that is no JSON string, a FILE that is not absolute.
    - There too, the names shown: the three of **UI-174**, a line break against a backslash and an n, and a remote file, with a handler made for the test that counts what is asked.
    - In `test/emacs-as-harness-views-test.el`: the view's directory with the Buffer open, and after it was killed; and C-c C-f, which says that no files were saved.
    - In `test/emacs-as-harness-list-test.el`: a Project and two Conversations about one Buffer, by their lines and the directory at each.
    - Five tests expect "Not in a Project" of the command that starts a Conversation: `raw-api-start-tells-what-is-missing`, `raw-api-start-starts-nothing-from-a-directory-that-is-gone`,
      `emacs-as-harness-start-names-a-provider-out-of-its-form`, and `emacs-as-harness-start-replies-before-the-choice`; and so does `emacs-as-harness-a-file-in-a-worktree-belongs-to-its-project`, from a folder over a Worktree. Their records changed: they expect a Conversation about the Buffer now, or are made with the command that starts one that can edit.

11. Cite the records over what reifies them. Run `elk test` and `elk test-4x`.

12. Try it with keys, in one throwaway Emacs of its own, in tmux with a throwaway HOME, stopped by its id: from *scratch* in a folder without Git, ask what the Buffer says; ask for the text of another open Buffer, which the model cannot give; kill *scratch*, and send again; start another from the view; open the list.

## Known, and left

- A transcript names the Buffer as it was at the start, until task 2.
- An Extension that declares a Tool again under one of the seven names has it enabled too, as **BR-96** goes by the names.
- The question before another machine is used says that it is told the name of every Buffer. That is more than a Conversation about a Buffer sends, but the agreement is for the machine, and for every Conversation after it. (**UI-165: The question before a provider on another machine is used**.)
