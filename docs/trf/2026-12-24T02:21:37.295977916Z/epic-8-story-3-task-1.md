---
carried-out: ba4dddc, 2cbbb5a, b81170b, 179905d
---

With each message of the user, the model is told the names of the open Buffers and where each belongs, in one line made as the message is sent, kept with it, and shown to nobody. `list_buffers` goes by the same Buffers, and the question before another machine is used says so.

It comes after epic-8-story-2-task-2.md, whose drawer it puts the line in.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** `list-buffers` chooses in `list-buffers--refresh`: a Buffer is listed unless its name begins with a space and it visits no file. That is written there within the loop that draws the table, and cannot be called by itself; `list-buffers-noselect` would make or draw anew the user's own *Buffer List*. So the harness has the same condition as a function of one line, and a test holds it to Emacs's list. `buffer-list` gives the order, those used last first.

A prototype on a copy with task 2 in it, GNU Emacs 31.1, `emacs -Q --batch`:

- With some 30 Buffers, hidden ones and " a.el" among them, that condition and `list-buffers-noselect` chose the same.
- A Buffer with no directory, and one whose directory is a link to itself, came out as elsewhere. A Project on a machine that does not exist: nothing connected to, no process started.
- A name with a line break, a quotation mark, "(unsaved)]", and a byte that is no character came out as one line with one quoted name, and was read back from the transcript the same. So was a text of the user's own that holds "[Told by Emacs.".
- 0.2 s for some 90 Buffers, 0.7 s for 510, not compiled, with the links of the Project and the Worktree followed anew for each. Once for a message is enough.

## Steps

1. Which Buffers: the one condition, for the line and for `list_buffers`. What `list_buffers` gives of each stays as it is. (**BR-93: The model is told the names of the open Buffers with each message**, Rule and Example 8; **BR-94: list_buffers names Emacs buffers and refuses undeclared operations**, Rule and Example 3.)

2. Where a Buffer belongs, the first that holds (**IO-136: OpenAI-style raw API interaction messages**, Each field: buffers; **BR-93**, Rule and Examples 2, 3, and 7):
   - It shows the Conversation. One function of the core says which Conversation a Buffer shows, or none: by `emacs-as-harness-view-session-id`, or by a variable of the core, local to each Buffer, that takes the place of `emacs-as-harness-review--session-id`. The review sets it now, and an Artifact will; an Artifact cannot set the view's, by which notices are held back (**IO-132: What an Extension can do with a Conversation**, Each field: view). The list shows no one Conversation.
   - Its `default-directory` is in the Conversation's Worktree, or in the Project, with links followed. Where it is on another machine, the names alone are compared, and that machine is asked nothing. (**BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule.)
   - Elsewhere; so is one whose directory cannot be looked at. The message is sent in any case.

3. The line, by **IO-136**, Format and Each field: buffers. Sorted by elsewhere or not, then unsaved or not, the order of `buffer-list` kept within; the first 50; then by place. (**BR-93**, Rule and Example 6.)
   - Unsaved is a modified Buffer that visits a file, or whose base Buffer does.
   - A name over 200 characters is cut first, then goes through `emacs-as-harness--unicode` and `emacs-as-harness--json`.
   - No line where there is no Buffer.

4. The message of the user is made in one place, with its text and the line as a field `buffers` of its own; the first message and every further one, by the user or an Extension, come from there. It is made once the user has sent the text and a Worktree is there. (**UC-105: Get the model's answer in a Conversation**, Main success scenario step 1.)
   - `emacs-as-harness--sent-message` puts an empty line and the line after the text, and takes the field away, in this request and every later one. (**IO-136**, Each field: content and buffers; **BR-93**, Example 5.)
   - The writer gives the drawer `buffers` after `VISIBILITY`, and so does a fork's. The reader takes it there, as it stands, in a message of the user, and finds a fault at its line in any other. (**IO-137: Canonical transcript message encoding**, Format, Each field: buffers, and the paragraph on the writer; **UI-79: The reply where a transcript cannot be read**.)
   - What is shown needs no change: it takes the text alone. (**IO-136**, Each field: buffers, "kept and shown without it".)

5. The question: "It is told the name of every Buffer, and can be sent any Buffer, variable, library, or Project file." (**UI-165: The question before a provider on another machine is used**, its words and cases 1 and 2.) The four strings in `test/raw-api-request-test.el` change with it.

6. Every test that sends a message gets a line now, since some Buffer is always open. On the prototype more than 20 failed before the run was cut off; not each was looked at. Those that are about something else have the function that makes the line give none, in the shared functions they start and send through, not in each test by hand. Write these tests, and no more, each seen failing first:
   - The condition: with a hidden Buffer, " a.el" that visits a file, a file named .gpg, a view, and an indirect Buffer of a file under a name with a space first, it chooses what `list-buffers-noselect` lists. The test of `list_buffers` that is there gets a row for " a.el".
   - Where each belongs: one table on real folders in a temporary directory, with `emacs-as-harness-worktree-root` bound and no Buffer left: a file and a Buffer without one in the Project, one opened by a link to the Project, one in the Worktree, one of another Project, the own view and review, those of another Conversation, one whose directory is a link to itself, one on another machine that is asked nothing.
   - The line, by a list of names given to it: the two examples of **IO-136** word for word; a name with a line break and a quotation mark; one of 201 characters; **BR-93**, Example 6; 51 unsaved in the Project with two elsewhere, which gives "2, not named"; and none at all.
   - One message through it all: sent, with the line in the request, the drawer as in the first example of **IO-137**, its text alone in `:shown`; then another Buffer, a resume, and a second message: the first goes out as it was (**BR-93**, Example 5). Then a fork, which has both.
   - An Assistant's drawer with `buffers` is out of form at that line.

7. Cite the records over what reifies them, by the table in epic-8.md; the many whose words did not change go in a first commit. Run `elk test`, `elk test-4x`, and once `test/provider-end-to-end-test.el` with the real model.

8. QA.org, "Start and ask":
   - `:RECORDS:`: UC-105 for UC-101, UI-165 for UI-146, and BR-93 joins.
   - The quoted question gets its new words.
   - Under "I had to specifically ask about the buffer": "State: built, for you to try: the model is told the names of your open Buffers with each message."
   - A new item: "- [ ] ★ Change a line of a file and do not save it, open a file of another Project, and ask "What am I working on?", naming no file → the answer names the changed file. Your message stands in the view as you wrote it. In the transcript, TAB on the drawer under "You" shows the line it was told: this Project's Buffers, "(unsaved)" after the changed one, and those open elsewhere."
   - The counts in the headings follow.

9. Add to `docs/knowledge-base/emacs-describing.org`, under "Listing Buffers", with "Source: GNU Emacs 31.1, local run on 2026-12-28": "`list-buffers` lists a Buffer unless its name begins with a space and it visits no file (`list-buffers--refresh`); an indirect Buffer visits none. `(mapcar #'car tabulated-list-entries)` in what `list-buffers-noselect` returns gives them; it makes or draws anew *Buffer List*." And: "A Buffer that visits no file has the `default-directory` of the Buffer it was made from: *Help*, *Occur*, and *Async Shell Command* had that of the file point was in."

10. Try the new item of QA.org with keys, in a throwaway Emacs, with a review open too. Then quit, resume with other Buffers open, send again, fork, and look at what was sent.

## Known, and left

- A provider the user agreed to before is not asked about again: it is told the names with the next message, under an agreement given to the older words. **BR-51: Nothing goes to another machine without the user's agreement**, Rule, has an agreement hold until it is withdrawn.
- A harness from before this task cannot open a transcript with `buffers`: it says so at the line, and changes nothing. Both copies are brought to it together, as with task 2.
- The line is in every earlier message as well, so a long Conversation with many Buffers open takes up more of the model's context: 50 names of 20 characters are some 1,200 characters a message.
