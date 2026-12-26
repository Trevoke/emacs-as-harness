---
carried-out: 1046ae3
---

Questions 11 to 15 and 18 of epic-3.md are settled as recommended, and their records stand (TRF-72): 11 is BR-73 and IO-100, 12 is UI-141, case 4, 13 is UI-111 and UC-95, 2c, 14 is IO-100, 15 and 18 are BR-76. After it the user tries a Conversation that can edit with a real model. It rests on `docs/knowledge-base/git-snapshots.org`, "Writing a changed file back as it was encoded" and "A repository a model writes runs its commands", and on `docs/knowledge-base/emacs-windows-and-messages.org`, "Reverting a Buffer whose file was changed". The tests follow `docs/knowledge-base/writing-tests.org`.

1. Have a file in a Worktree count as a file of passwords where the Project's own at the same place does, for every Tool: read_file, read_code, the Tools given a Buffer, and the two new ones. (**BR-67: A Conversation with a Worktree works on the Worktree's files**, Rule and Example 3; **ADR-18: Keep the harness's Tools out of password files and encrypted files**, Decision.)
   - All of them ask `emacs-as-harness--password-file-p` with what `emacs-as-harness--password-files` gives. Give that function the path in question. Where it is in a Worktree, add to the list, for each file of passwords in that Worktree's Project, the same place in the Worktree. Compare true names on both sides.
   - A path below `emacs-as-harness-worktree-root` begins with the session_id. The Project is the root of that Conversation, or, where it is not open, the PROJECT its transcript names. A Buffer can show the Worktree of a Conversation that is not open.

2. Give the two Tools one way to their file: `emacs-as-harness--project-file`, then an error for one of these, before anything is read. (**BR-76: Files are edited only in the Conversation's own Worktree**, Rule and Example 2; **UC-90: Change a project in a Worktree**, Extension 3a; **IO-100: Arguments and results of the editing Tools**, Each field: target and error.)
   - Outside the Worktree, by `..` or by a link: as read_file has it, "[target] is outside the Project". A link that stays inside is followed.
   - `.git`, in any case, anywhere in the path or in the true path: "[target] is Git's own, and is not changed". Not the Worktree's `.git` file alone: a model that writes a repository of its own into a folder has its commands run as soon as Git looks at the Worktree.
   - A file of passwords or an encrypted one, as step 1 has it: "[target] may hold passwords, and is not changed".
   - A folder, or anything else that is no regular file: "[target] is not a file". For edit_file, none there: "[target] does not exist".

3. Read and write a file so that nothing but the change changes. Read its bytes; decode them as read_file does, with `emacs-as-harness--decode`, so that a passage read_file gave is found; keep the coding system it took. (**BR-20: edit_file replaces text in a Worktree file**, Example 1, "nothing else in it changes"; **BR-21: write_file writes a whole Worktree file**, Rule.)
   - It holds a null character: "[target] is not text". The text encoded again is not the bytes that were read: "[target] cannot be written back as it was".
   - Where the coding system is `undecided`, of whatever line ends, the file is ASCII: take UTF-8 with those line ends.
   - The new text has a character the file's coding system has not: "[target] is in [coding system], which has no [character]". Ask `unencodable-char-position`; Emacs writes a space in its place without a word.
   - Line ends are the file's own, in write_file too. A new file is UTF-8 with plain line ends, and the folders above it are made.
   - Write with `write-region`, which keeps the file's modes, and with `create-lockfiles` nil and a LOCKNAME no Buffer visits, so that nothing is asked.

4. edit_file, with letter case kept. (**BR-20**, Rule and Example 2; **IO-106: Tool interaction messages**, Each field: message, "otherwise what the Tool says".)
   - Not there: "old is not in [target]; read the file again, and give the passage as it is there".
   - More than once, places that overlap counted too: "old is in [target] [number] times; give more of the text around it".
   - `old` empty: "old is empty". `new` the same: "new is the same as old".

5. write_file. Text that is what the file holds already: "[target] holds this text already". (**BR-21**, Rule and Examples 1 and 2.)

6. The content is the change as a diff. Move `emacs-as-harness-views--diff` to `emacs-as-harness-tools.el`, where both can use it. For a new file it is what question 14 settles; until then the diff against nothing. (**IO-100**, Each field: content.)

7. A Buffer that visits the file, found with `find-buffer-visiting`, by the true path. (Question 11; **BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule.)
   - It has changes the user has not saved: the Tool changes nothing, and gives "[target] has changes the user has not saved in Emacs".
   - Otherwise, once the file is written, it is reverted with `revert-buffer`, nothing asked and its modes kept, so that it shows the new text with point in its place. Where that signals an error, as a hook of the user's may, the edit stands and its result is given.

8. Declare both in `emacs-as-harness-tools.el`, effect `edits`, with IO-100's descriptions; each parameter's description is that of its field, in a few words. (**IO-100**, Format and Each field: description; **IO-40: The form that declares a Tool**; **DD-11: Tool effect**.)

9. The line in the view, in `emacs-as-harness--shown-messages`, from the request and its answer, so that it is the same once the Conversation is resumed: `edit_file a.el: +2 -1` with the lines added and taken away, counted from the diff, and `edit_file a.el, not changed` for an error or a refusal. Without an answer it is the request's line, as now. (Question 12; **UC-90**, Main success scenario step 3.)

10. A Conversation that was left at its first message. Now it is offered nowhere, so its Worktree is lost to the user. This step can be committed apart. (Question 13; **UC-95: Resume a conversation**, Main success scenario.)
    - `emacs-as-harness--offer` offers a transcript without a message where its Worktree is there, under question 13's words. One without a Worktree holds nothing, and is not offered.
    - Resumed, it is waiting, not failed. Its first message goes with the Worktree's AGENTS.md, as that of a new Conversation, and the event is `started`.
    - The list says "no message yet" for it, where it now signals an error (**UI-113: The list of Conversations**, case 2); look at the view's name and the notices too.

11. Write these tests, and no more, in `test/emacs-as-harness-worktree-test.el` unless named:
    - Example 3 of BR-67 as a table over read_file, read_code, read_buffer, edit_file, and write_file, with the Project reached by a link, and with the Conversation open and not. A file of the same name elsewhere in the Worktree is read. (**BR-67**, Example 3.)
    - One table of targets that are refused, each with its words and with the files inside and outside as before: `../x`, a link out to a file and one to a folder, `.git`, `d/.git/config`, a link to `.git`, `x.gpg`, a folder; and one link inside that is followed. (**BR-76**, Rule and Example 2; **BR-21**, Example 2.)
    - One table of bytes before and after an edit: CRLF, both line ends, a byte order mark, Latin-1 with a character it has, ASCII given "é", a last line without its end. One of files left byte for byte with an error: Latin-1 given "→", a null character. (**BR-20**, Example 1.)
    - One table of edit_file's own errors: not there, there in another letter case, there twice, "aa" in "aaa", empty, the same. (**BR-20**, Example 2.)
    - write_file makes a file in a new folder; over an executable file it keeps the mode. (**BR-21**, Rule and Example 1.)
    - A Buffer that visits the file: without changes it shows the new text, point on the same words, not modified; with unsaved changes the error, and file and Buffer as they were; with a hook that signals an error, the result. No question is asked. (Question 11.)
    - Through the view with a mock provider: a Conversation started with the command, whose model edits, fails to edit, and writes a new file. The three lines, the diff that the provider is sent, the Project's own files as before, and the same lines once it is resumed. (**UC-90**, Main success scenario step 3 and Minimal guarantee; question 12.)
    - Emacs ended at "User message: ", by `kill-emacs` in an Emacs of its own: in another, the Conversation is offered, opened as waiting, in the list, and its first message is answered from the Worktree, with AGENTS.md. A transcript without a message or a Worktree is not offered. (Question 13.)

12. Try it in a terminal Emacs with a HOME of its own, in a throwaway repository, once with the mock provider and once with the real server that `docs/knowledge-base/emacs-test-tools.org` names: ask for a change of one function, with one of its files in a window. Note what the model does with an edit that fails. (**UC-90**, Main success scenario.)

13. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UC-90: Change a project in a Worktree**.)
