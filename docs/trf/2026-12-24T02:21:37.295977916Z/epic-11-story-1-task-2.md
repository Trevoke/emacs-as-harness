---
carried-out: dd76a11 2b7b268
---

The user closes the Buffer a Conversation is about and opens it again, renames it, or saves it to a file, and the Conversation goes on about it. This task is built after task 3.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** Read in today's code, and run in GNU Emacs 31.1, `emacs -Q --batch`:

- A Buffer that is renamed or saved stays the same object, and today's code already gives its name and file as they are now. What is missing is the closed one, and the transcript.
- `get-file-buffer` gives the open Buffer that visits a file, by its path. With `file-name-handler-alist` nil it asked nothing of another machine, and found the Buffer of a remote file all the same.
- `find-buffer-visiting` follows links, on the disk and on another machine. After link.org was led from a.org to b.org, it gave the Buffer of b.org for link.org, though nobody had opened link.org since. It is not used.
- `emacs-as-harness--project-root` reads `default-directory`, and a Tool runs under a `let` of that, which binds the value of the current Buffer. A trial without regard to this gave the model the text of a Buffer in a Project, where that Buffer was the current one: it seemed to be in "/". `buffer-local-toplevel-value` gives the Buffer's own.
- `emacs-as-harness--project-root` took 1.2 ms.
- A file whose name has the raw byte 351 (octal) comes back from the transcript with U+FFFD in its place. Another file can have that very name, and `get-file-buffer` then gives that one.
- With a first form of steps 1 to 4 tried on an export, no test that is there failed for it.

## Steps

1. Which open Buffer it is. (**BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs**, Rule, its last three sentences, and Examples 7, 10 to 13, and 15; **BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule.)
   - While the Buffer the user started from is open, it is that one, whatever its name, file, and directory are by now. (**BR-95: A folder is taken for a Project where version control keeps it**, Example 5.)
   - Once it is not, and a file was kept: the Buffer `get-file-buffer` gives for that path, with `file-name-handler-alist` nil, in a Project or not. The name does not count.
   - Once it is not, and no file was kept: the Buffer of the name kept, where neither it nor its base Buffer visits a file, and it is in no Project.
   - That is asked of `emacs-as-harness--project-root`, in that Buffer, with `default-directory` bound to what `buffer-local-toplevel-value` gives. A Buffer whose directory is on another machine, or that has none, is not taken: whether it is in a Project cannot be told without asking that machine.
   - A name or a path read back from a transcript with U+FFFD in it is shown as it is, and no Buffer is looked for by it.
   - Otherwise it is not open, and the name and the file kept stand for it.

2. All go by that one answer, `emacs-as-harness--about-now`, each time anew: the line for the model, the reply that it is not open, the three Tools, `emacs-as-harness-conversation`, the name shown, and the directory of a view. (**BR-100**, Examples 7, 11, and 13, where the model reads with no message in between; **UI-167: The reply where the Buffer of a Conversation is not open**; **UI-173: The view of one Conversation**, "The directory of that buffer"; **IO-151: What an Extension can do with a Conversation**, Each field: buffer, file, buffer-shown, and directory.)
   - `emacs-as-harness-view-directory` is the one that reads what is kept without asking; it asks now.
   - `emacs-as-harness-conversation` asks three times for one reading; once is enough.
   - Nothing is drawn because a Buffer was opened or closed: the list follows with the next event, as it does today.

3. What is kept. (**BR-100**, Rule, "as it was when the user last sent a message while it was open, or, before any, when the Conversation was started", and Example 12.)
   - The name and the file are kept anew with a message the user sent, and only where the Buffer was open as it was sent. A message given back as `unwritten` is no part of the Conversation, and changes nothing that is kept.
   - The Buffer kept is the one the user started from, until the user has sent a message while one known again was open: that one is then kept in its place, and followed whatever its name and file become. Before such a message it is not: it is looked for again each time, by the Rule, also where the Buffer was closed while the question for the first message stood. (**BR-100**, Rule, its last sentence, and Example 15.)
   - A Conversation started from the view of another, or from its line in the list, is started from the Buffer that is known for that one now, where it is open. (**BR-95**, Rule.)

4. The transcript names the Buffer as it was with the last message. (**IO-147: Canonical Org transcript encoding**, the paragraph on the writer, and Each section: BUFFER and FILE; **BR-50: A Conversation goes on only once its transcript is whole**, Rule and Example 5.)
   - BUFFER and FILE are written again in the same write as the user's message, by `emacs-as-harness--change-transcript`, in place of those there. FILE comes or goes with the file. PROVIDER and all else stay.
   - They are the name and the file as the message was sent, also where a first message is written later. So the message takes them with it, as it takes its line for the model; like that line's field, they are left out where the messages are made ready for the provider, or the file's path goes to it.
   - Where the Buffer was not open, both lines are left as they are in the file.
   - The writing of a new transcript and this go by one function.

5. A resumed Conversation has no Buffer the user started from in this Emacs, and the name and the file its transcript has. Steps 1 to 4 then hold for it as they are, and the next message names the Buffer in the transcript as it is by then. (**UC-109: Resume a conversation**, Main success scenario step 2 and Extension 1g; **BR-100**, Rule.)

6. Tests, and no more, each row seen failing first; for a Buffer that must not be taken, by breaking the line that guards it. How to write them is in docs/knowledge-base/writing-tests.org. They use `doubles-with-provider`, and start no server, program, or Git: a folder .git that is empty makes a Project, as in the tests there are.
   - In `test/emacs-as-harness-test.el`, `emacs-as-harness-read-buffer-takes-no-other-buffer-for-a-closed-one` has **BR-100**, Examples 8 and 10. It becomes a table over what happens to the Buffer after the first message, with what read_buffer gives and the line for the model. Known again: closed and opened again; saved, sent about, closed, and the file opened, in no Project and in one; the same with the Buffer under another name. Not known: a Buffer of the name in a Project, also as the current Buffer while the Tool runs; one that visits a file; an indirect one whose base does; one on another machine, with a handler made for the test that counts what is asked; one of the name where a file was kept; and Example 12. No text of these is in any request.
   - There too, `emacs-as-harness-gives-an-extension-the-name-shown-and-the-directory-of-a-view` goes one step on: the Buffer is opened again in another folder, and its name and that folder are given.
   - There too, one new test of a resumed Conversation: its Buffer is known by name, and by file; with U+FFFD in the name or the path, a Buffer of just that name or file is not taken.
   - There too, one new test of what is kept: the Buffer is closed, opened again, sent about, and saved to a file, and its text is read (Example 15), and the same with it renamed; closed, opened again, and renamed with no message sent, it is not open then; a message that is `unwritten` after a renaming changes nothing that is kept; a Conversation started from the view has the Buffer that is known, and keeps it where that one is renamed.
   - In `test/raw-api-start-test.el`, `raw-api-start-gives-a-model-the-buffer-it-is-about-alone` renames the Buffer and sends again. It now looks at the transcript too, after that message, after one with the Buffer saved to a file, and after one with it closed: the lines BUFFER, FILE, and PROVIDER, each once. The file's path is in no request.
   - Each test that is there keeps what it expects.

7. QA.org, after the line on *scratch*: two lines are added. Kill the Buffer, send → "[Buffer] is not open; the model cannot read it."; open it again, send → the answer says what is there now. Rename it, send → the transcript names it so at its top. (**BR-100**, Examples 7 and 8; **IO-147**, the paragraph on the writer.)

8. Cite the records over what reifies them. Run `elk test` and `elk test-4x`.

9. Try it with keys, in one throwaway Emacs of its own, in tmux with a throwaway HOME, stopped by its id: ask about *scratch* in a folder without Git; kill it, make it again with other text, and ask again; save it to a file, kill it, open the file, and ask; do the same with a throwaway Git repository that has a Buffer of the same name, which must not be read; quit Emacs, resume in another, and ask.

## Known, and left

- Conversations about one Buffer can stand under two names in the list once it is closed, where it was renamed between their last messages. Each is under the name its transcript has, and by which alone its Buffer is known again. (**IO-151**, Each field: buffer; **BR-100**, Example 12; **UI-172: The list of Conversations**, its words.)
- In a resumed Conversation about *scratch*, the *scratch* of the new Emacs is known for it, whatever it holds, where it is in no Project. (**BR-100**, Rule.)
- A Buffer with a raw byte in its name can be asked about, but the model cannot name it to read_buffer, as in any Conversation: the line for it has U+FFFD there. (**IO-146: OpenAI-style raw API interaction messages**, Each field: buffers.)
- The question which Conversation to resume says nothing of the Buffer until story 2.
