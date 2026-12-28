---
carried-out: false
---

With each message of the user, the model is told the names of the Project's Buffers, in one line that is made as the message is sent, kept with it, and shown to nobody.

It comes after epic-8-story-2-task-2.md, whose drawer it puts the line in. It rests on nothing else.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** `buffer-list` gives the Buffers, those used last first. `project-buffers` of project.el goes by a Buffer's directory alone, as text: it knows neither links, nor Worktrees, nor files of passwords. The harness has the parts that do: `emacs-as-harness--project-root`, `emacs-as-harness--worktree`, `emacs-as-harness--password-buffer-p`. `json-serialize`, through `emacs-as-harness--json`, quotes a name.

A prototype on a copy of the tree with task 2 in it, GNU Emacs 31.1, `emacs -Q --batch`, was given Buffers made to slip through:

- Left out, as they should be: a file of another repository inside the Project's directory; a file outside it, opened by a link in the Project, to the file or to its folder; a file in the Worktree of another Conversation, with the Worktrees kept inside the Project; key.gpg in the Project and in the Worktree, a file `auth-sources` names, and an indirect Buffer of key.gpg; a Buffer whose directory is gone; a view.
- A mail being written, begun with point in a file of the Project, slipped through at first: its directory is the Project's, and its name is "*unsent mail to ann@example.com*". Emacs gives it a file to save itself in, in the user's home, as `buffer-file-name` with no `buffer-file-truename`. By the folder of that file it is left out. Where `message-auto-save-directory` is nil it has none, and is told. See the question.
- Where Buffers of one name are open, Emacs adds folders to tell them apart, and one of these can be above the Project's directory: "a.el<ann/foo>" for ann/foo/a.el, foo being the Project. It is told.
- A name with a line break, a quotation mark, "(unsaved)]", and a byte that is no character came out as one line with one quoted name, and was read back from the transcript the same.
- A Project on a machine that does not exist: nothing was connected to, and no process started.
- A check of each Buffer by itself took 3 s for 500 Buffers. With each directory looked at once it took 1 s, and 0.2 s for 80, not compiled; what is left is the check for passwords.
- The user's text, "Why?" and a line of their own that begins "[Told by Emacs.", was read back as they wrote it.

## Steps

1. Which Buffers. One function that says of a Buffer whether it is the Project's, the Worktree's, or neither. (**BR-91: The model is told the names of the Project's Buffers with each message**, Rule and Examples 1 to 4.)
   - Where it visits a file, the folder of its `buffer-file-truename` counts, or of its `buffer-file-name` where it has no truename; otherwise its `default-directory`; of an indirect Buffer, the file of its base. (**BR-91**, Example 2, "visits a file of another Project".)
   - The folder is the Worktree's where it is inside the Conversation's own Worktree. It is the Project's where `emacs-as-harness--project-root`, called there in that Buffer, gives the Conversation's Project, and it is in no Worktree. Paths are compared with their links followed. (**BR-91**, Rule; **UL-4: Project**; **BR-74: A file in a Worktree belongs to the Project the Worktree is of**, Rule.)
   - Where the Project or the folder is on another machine, the names alone are compared, and nothing is asked of that machine. (**BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule.)
   - Left out: a name that begins with a space; one for which `emacs-as-harness--password-buffer-p` is true; the views, the reviews, and the list, known by the variables they set in their Buffers, `emacs-as-harness-view-session-id`, `emacs-as-harness-review--session-id`, and `emacs-as-harness-session-id-at-point-function`. (**BR-91**, Rule; **ADR-18: Keep the harness's Tools out of password files and encrypted files**, Decision.)
   - A Buffer for which any of this signals an error is left out, and the message is sent. (**BR-91**, Rule: what cannot be told to be the Project's is not named.)
   - The cheap checks come first, each directory is looked at once for a message, and the check for passwords is last.

2. The line, as **IO-128: OpenAI-style raw API interaction messages**, Format and Each field: buffers, gives it. Those with unsaved changes come first, then the order of `buffer-list`; at most 50 of both kinds together; no line where there is none. (**BR-91**, Rule and Example 6.)
   - Unsaved is a Buffer that visits a file and is modified.
   - "and [number] more" stands after the names it belongs to. Where all 50 are of one kind, the others are counted there too, since the form has no place for a number without a name.
   - A name goes through `emacs-as-harness--unicode`, then `emacs-as-harness--json`.

3. The message of the user is made in one place, with its text and, where there is one, the line as a field `buffers` of its own; the first message and every further one, by the user or an Extension, come from there. The line is made as the user has sent the text, after a Worktree was made for it. (**UC-102: Get the model's answer in a Conversation**, Main success scenario step 1; **UC-90: Change a project in a Worktree**, Main success scenario step 1.)

4. What becomes of it.
   - `emacs-as-harness--sent-message` puts an empty line and the line after the text, and takes the field away, in this request and every later one. (**IO-128**, Each field: content and buffers; **BR-91**, Example 5.)
   - The writer gives the drawer `buffers` after `VISIBILITY`, and so does a fork's. The reader takes it there, as it stands, in a message of the user, and finds a fault at its line in any other. (**IO-127: Canonical transcript message encoding**, Format, Each field: buffers, and the paragraph on the writer; **UI-79: The reply where a transcript cannot be read**.)
   - Nothing changes in what is shown: the text is a field by itself, so a view, the list, a notice, the question that offers a Conversation, and `emacs-as-harness-conversation` have it without the line. (**IO-128**, Each field: buffers, "kept and shown without it".)

5. On the prototype these six tests failed, since they run in a Project of their own, where the line named "*scratch*": `emacs-as-harness-a-conversation-without-a-message-is-resumed`, `emacs-as-harness-a-fork-goes-on-from-an-answer-with-its-files`, `raw-api-start-finds-project-root-from-subdirectory`, `raw-api-start-sends-what-came-of-a-message-cut-off-with-the-next`, `raw-api-start-waits-where-a-message-cut-off-cannot-be-written`, and `raw-api-resume-and-send-after-a-message-cut-off`. The run was ended before the last of raw-api-start, so there can be more. They are about something else: they compare without the line. Write these tests, and no more, each seen failing first:
   - Which Buffers are named: one table, on real folders and links in a temporary directory, with a row for each Buffer under "Left out" above and one for each that is named: a file, one in a folder not made yet, a folder in Dired, *compilation*, an indirect Buffer, a file opened by a link to the Project. The mail is a row under "Left out". In `test/emacs-as-harness-worktree-test.el`, with `emacs-as-harness-worktree-root` bound and no Buffer left.
   - The line: the example of **IO-128** word for word, the name with the line break, and none where there is no Buffer.
   - **BR-91**, Example 6: 80 Buffers, two of them unsaved and used longest ago, and one more in the Worktree. Then with 51 unsaved in the Project.
   - One message through it all: sent, with the line in the request, and the drawer as in the first example of **IO-127**; its text alone in `:shown`; then another Buffer, a resume, and a second message: the first goes out as it was (**BR-91**, Example 5). Then a fork, which has both.
   - An Assistant's drawer with `buffers` is out of form at that line.
   - Add a row to a test that is there for a Buffer that signals an error: one whose directory is a link to itself. The message is sent.

6. Cite the records over what reifies them. What is left of UC-101 goes to UC-102, and of IO-124 to IO-128, in the code and the tests; then `grep` finds neither there. Run `elk test`, `elk test-4x`, and once `test/provider-end-to-end-test.el` with the real model.

7. Add to the knowledge base, with "Source: GNU Emacs 31.1, Org 9.8.7, local runs on 2026-12-28":
   - `docs/knowledge-base/emacs-describing.org`, under "Which file a Buffer visits": "A Buffer that visits no file has the `default-directory` of the Buffer it was made from: *Help*, *Occur*, *Calendar*, and *Async Shell Command* had that of the file point was in. So had a mail begun there with `message-mail`, named "*unsent mail to ann@example.com*"; it had a `buffer-file-name` as well, in the user's home, and no `buffer-file-truename`, unless `message-auto-save-directory` was nil."
   - The same file, a heading "What Emacs adds to the names of Buffers that are the same": "With t/p/a.el, t/p/lib/a.el, t/q/a.el, and t/p/w/ses_1/p/a.el open, the names were a.el<t/p>, a.el<lib>, a.el<q>, and a.el<ses_1/p>: as many folders as tell them apart, one above the Project t/p among them."
   - `docs/knowledge-base/emacs-org-element.org`, two headings, on what story 2, task 3 found; the text is in epic-8.md, under that task.

8. Try it with keys, in a throwaway Emacs with a Project of its own: a file changed and not saved, one not changed, one of another Project; ask "What am I working on?". Look at the view, at the transcript, and at what was sent. Then quit, resume with other Buffers open, send again, fork.

## Known, and left

- `list_buffers` still names every Buffer to a model that asks. **BR-11: list_buffers names Emacs buffers and refuses undeclared operations** has it so.
- An Emacs started in the Project has its *scratch* and *Messages* there, and both are named.
- A folder above the Project's can be told by a name such as "a.el<ann/foo>". The name has to be the one Emacs has, or read_buffer does not find it.
- In a Project on another machine, a Buffer of another repository inside it is named.
- Some 2 ms for each Buffer of the Project as the message is sent, not compiled.
- A harness from before this task cannot open a transcript with `buffers`: it says so at the line, and changes nothing. As with task 2, both copies are brought to it together.
- What a view's Buffer is known by is gone once the user gives it another major mode; it is then named like any other.

## Question, with a recommendation

1. A Buffer that visits no file counts by the directory Emacs gave it, which is that of the Buffer it was opened from. So a name with nothing of the Project in it can be told unasked: a mail in some settings, a chat opened from a file of the Project. **BR-91** has it so, "whether it visits a file or not", and with only files named the model would miss *compilation* and a shell. Recommended: leave it. The question before another machine is used says that it can be sent any Buffer, and no list of modes to leave out would be whole. The other way: name only Buffers that visit a file or a folder; that needs a change to BR-91 and to the example of IO-128. The steps stand either way, but for one row of the table.
