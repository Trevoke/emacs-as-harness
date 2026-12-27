---
carried-out: 27037da, a683aac, 32eea00
---

M-x emacs-as-harness-resume-conversation works from any Buffer, and offers the Conversations of every Project, those of the user's own first.

It is the first task of epic-8.md. It begins once task 8 of epic 7, story 2, is mended and committed, since its first commit moves citations in the view and its tests; the work itself does not touch `emacs-as-harness-views.el`.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** Tried at b56e5e1 in throwaway Emacsen, GNU Emacs 31.1, with keys, a made-up provider, and a change of the harness made for the trial (`plan-9/proto.el` in the scratchpad, to look at, not to take over).

- `completing-read` with a table that keeps its order, which `emacs-as-harness--in-order` is already. With the default completion, fido-vertical-mode, and icomplete-mode, the user's own Project stands first as the question comes.
- Typing a Project's name finds nothing with the default completion and with icomplete-mode, "[No match]", since the name stands in the middle. Emacs has the same with the names of Buffers, and answers it in `completion-category-defaults`, where the category `buffer` has the styles basic and substring. With a category of our own there, "e-unit" and TAB left the three that hold it, in both. Fido finds it either way.
- `project.el`: `project-name` gives the name of the root directory, but wants a project object, for which it looks into the directory; one that is gone or on another machine has none. **UI-159: The words that ask which Conversation to resume** asks for that same name, and the path gives it. `project-known-project-roots` knows the Projects the user visited, not those with transcripts.
- Annotations and groups: the record has the Project in the words of the choice, and there it can be typed. Neither is needed.
- What reading costs, in milliseconds, for the whole of each file and a search in it:

| Transcripts | All | The first 64 KB of each |
|---|---|---|
| 200 of 17 KB | 18 to 23 | 13 |
| 200 of 180 KB | 44 | 22 |
| 20 of 1.7 MB | 33 | 2 |

  To sort 200 by time took some 20. So each is read whole, once, and nothing is kept: the first message stands after the text of AGENTS.md, whose length nobody knows. The slow list of the user's first round was not this question.
- One transcript of a Project on another machine made the first question of an Emacs take some 0.1 s longer, as `file-remote-p` loads Tramp; the next took 5 ms. No connection and no process came of it, neither at the question nor as that Conversation was opened.
- A Conversation whose Project is gone opens, and goes on, with the code as it is. list_files and read_code gave "Opening directory: No such file or directory, …", read_file "a.el does not exist"; Tools that need no directory worked. One with a Worktree opened too; run_command gave "fatal: not a git repository: (null)". So **UC-103: Resume a conversation**, Extension 1f, needs only its words.

## Steps

### First commit: the citations whose words did not change

1. By a script over the `.el` files, as the table "Where each citation moves" in epic-8.md has it for "story 1, first commit": some 290 lines of comments, and nothing else. A line is moved only where its record's id and title stand before the section, and only by the sections it names. Then look: `git diff` has comments alone; the ids left are those the table leaves; `elk test` once.

### Second commit: the work

2. What is offered. `emacs-as-harness--offer` and `emacs-as-harness--offered` no longer leave out the transcripts of other Projects. Each transcript is read once, and gives its first message, its root, and whether that root is the user's Project; those of the Project come first, then the others, the one changed last first in each. In no Project all are others. (**UC-103**, Main success scenario step 1 and Extension 1a; **UI-159**, "Those of the Project the user is in come first" and "the one whose canonical Org transcript changed last comes first".)
   - `emacs-as-harness--names-project-p` still says whose it is: symbolic links followed for local paths, each once, and a path on another machine compared as text. (**BR-51: Nothing goes to another machine without the user's agreement**, Rule; **BR-74: A file in a Worktree belongs to the Project the Worktree is of**.)
   - One whose Project cannot be read is among the others, as "unreadable", without a Project; one whose first message alone cannot be read has its place by its Project, with "unreadable". One with a Worktree and no message is "no message yet"; one with neither is not offered. This is as now, but for every Project. (**UI-159**, the same words.)

3. How each is given. `emacs-as-harness--ask-resume` puts the name of the root directory before the time for one of another Project, and ", no longer there" after the name where the root is on this machine and no directory. Only a root for which `file-remote-p` is nil is looked for on the disk, and each root once. (**UI-159**, its words and case 2; **UC-103**, Extension 1f; **BR-51**, Rule.)
   - The table gets a category of the harness's own, and `completion-category-defaults` the styles basic and substring for it, as Emacs has for Buffers. A user who set their own in `completion-category-overrides` keeps them. The question on the provider stays as it is. (**UI-159**, "It completes over those that are not open in the running Emacs".)

4. The command. It no longer needs a Project: the checks on the model and the list of providers come first, as now, then the question, then with C-u the one on the provider. With nothing to offer it says "No Conversation to resume." `emacs-as-harness--in-project` keeps the reply that there is no Project for starting alone, and what both need of it is shared, not written twice. The command's documentation says that it offers those of every Project. (**UI-158: The command that resumes a Conversation**; **UC-103**, Extensions 1a to 1e; **UI-159**, case 1; **UI-160: The reply where there is no Project**; **BR-83: The default provider answers unless the user chooses another**, Example 5.)

5. Write these tests, and no more, each seen failing first but for the last, in `test/raw-api-start-test.el`, beside those on resuming, which are changed where their words did:
   - From a Project, with three transcripts of it and of two others at times that interleave: the names are this Project's, then the others with their Project, in the order of step 2, and the examples of **UI-159** word for word. From a directory in no Project all have their Project. It takes the place of `raw-api-resume-offers-the-conversations-of-the-project`.
   - "no longer there" for a root that is gone; none for one that is there, nor for one on another machine. For the last, a handler for its file names, made for the test, is asked for nothing that looks at a file. The part of `raw-api-resume-offers-a-project-reached-by-a-symbolic-link` on a remote path moves here.
   - Unreadable ones: without a Project line, last and without a Project; with one, by its Project.
   - What completing "e-unit" with the default styles leaves, by `completion-all-completions` with the table's metadata: those whose words hold it.
   - `raw-api-resume-tells-why-it-resumes-nothing`: "No Conversation to resume.", from a Project and from none; the reply on a missing Project is gone from it. The two of resuming in `test/emacs-as-harness-worktree-test.el` are looked at, and changed only where they fail.
   - A Conversation whose Project is gone is opened as waiting, takes a message, and list_files gives the model an error. This holds already.

6. Cite the records over what reifies them: UC-103 for the seven places left of UC-95, UI-158, UI-159, and UI-160 for the two on resuming. Run `elk test` and `elk test-4x`.

7. Add to the knowledge base: to `emacs-org-element.org`, "How long the choice of a Conversation to resume takes to make", the figures above; to `emacs-lisp-http-json.org`, "What completing-read gives for a choice with a first name", the category with the style substring, and that with the default completion the first TAB after "e-unit" put "e-unit)" there, since every choice ends so, and the second showed the choices.

8. Try it with keys, in a throwaway Emacs with transcripts of its own: C-u from *scratch*, a Project's name and TAB, and the same with fido-vertical-mode.

## Known, and left

- Once the user types, fido puts the best match first, so that another Project's can come before this one's: "e-unit" gave "Inspect the parser (e-unit, …)" before this Project's "Why does it fail in e-unit?". That is the style the user chose, and among equals the order holds.
- Two Projects of one name differ by the time and the session_id alone. **UI-159** has the name of the root directory, and no path.
- Where a Project with a Worktree is gone, the review says "No commit of the harness is left on this branch.", which is not the reason. It is so today.
- From a Buffer on another machine, whether the user is in a Project is asked of that machine, as it is today. No transcript has a part in it.
- A storage root that is there but cannot be read gives Emacs's own error, "Opening directory: Permission denied, …", as before.
- With default completion, TAB after a typed name puts the ")" that all the choices share, so that RET then finds nothing; more typing and TAB does.
- QA.org's item on resuming, and the user's note under it, wait for epic-8.md, story 3, task 2.
