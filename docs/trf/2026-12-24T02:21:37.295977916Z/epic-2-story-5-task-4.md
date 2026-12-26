---
carried-out: 473f542
---

The transcript names the model provider that last responded, and the user is asked before one on another machine, not the one named, answers a resumed Conversation (TRF-89, `docs/proposals/close-draft.org`).

It comes after epic-2-story-4-task-2.md, whose first step moves the citations. It rests on `docs/knowledge-base/emacs-org-element.org`, on which epic-2-story-5-task-1.md rests, and on `docs/knowledge-base/writing-tests.org`. Steps 1 to 4 were tried on a copy of 0a11f90.

What was looked at first (**ADR-15: Use what Emacs and its packages have before writing our own**, Decision): Org reads such a line with `org-collect-keywords`, in an Org Buffer; the harness reads its transcripts by lines, for the reasons in epic-2-story-5.md, so the line is read and written as `#+PROJECT:` is. The question is `yes-or-no-p`. Which machine an endpoint is on, `emacs-as-harness--this-machine-p` tells already.

## Steps

1. Write the name. (**IO-102: Canonical Org transcript encoding**, Format and Each section: PROVIDER; **DD-18: Model provider**, name.)
   - A small function gives a provider's name: the one it is listed by, or the host name in the endpoint for the one the defcustoms give. `emacs-as-harness--raw-api-request` works the same out for 'you did not agree to use …'; have it use the function.
   - Where `emacs-as-harness--write` appends an assistant message, an answer or a request for Tools, the line `#+PROVIDER: [name]` is put under `#+PROJECT:` in the same writing of the file, in place of the one there. So the name and the message are both there, or neither. No other message changes it.
   - Where the name is blank or has a line break, which a list entry allows, put no line there, and take away the one there.
   - The Conversation keeps the name once it is written, in a slot of its struct, for step 4.

2. Read it. `emacs-as-harness--read-transcript` takes the line where it is there, under PROJECT and nowhere else, and gives the name with the rest; without it, nil. A line with no name is at fault. `emacs-as-harness--resume` puts the name in the slot. (**IO-102**, Format and Each section: PROVIDER; **UC-95: Resume a conversation**, Main success scenario step 2.)

3. Ask. `emacs-as-harness-resume-conversation` tells `emacs-as-harness--resume` whether the user chose the provider: with C-u, or where no model is set and the harness asked. (**BR-83: The default provider answers unless the user chooses another**, Rule and Examples 5, 7, and 8; **UC-95**, Extension 2d; **UI-138: The question before another provider answers a resumed Conversation**.)
   - Once the transcript is read without a fault, and before anything is listed or told, ask where all of these hold: the user did not choose; a message is from a model, one that only requests Tools too; the endpoint's host is not this machine; and the name read is none, or not that of the provider that would answer.
   - After a no or C-g nothing is opened, told, or written. Bind `use-dialog-box` to nil, as the question about an agreement does. Let C-g through: what follows is under `inhibit-quit`.
   - Look again, after the answer, whether the Conversation was opened meanwhile.
   - The question about an agreement to the endpoint stays as it is, and comes with the next message where there is none.

4. A fork takes over the name. `emacs-as-harness-fork--write` puts the line there in its one writing, from the slot of its source, or none. Do not read the source's transcript again for it: a test takes the reading of a transcript for the sign that the fork is written. The fork is opened with its source's provider and asks nothing. (**IO-102**, Each section: PROVIDER; **BR-83**, Example 6; **UC-97: Fork a conversation with its files**, step 3.)

5. An export is not built (**UC-10: Export a conversation**), so nothing is to be left out of one yet. Put one line in the comment over the function of step 1 that an export leaves the name out. (**IO-103: Conversation export and provider-session references**, the paragraph on the writer.)

6. Write these tests, and no more.
   - One table of a resume: the endpoint's host, the name in the transcript, the messages, the prefix argument, the answer; and what is asked, and whether the Conversation is open. Rows: the same name; another, yes; another, no; another, C-g; none named; another, with a request for Tools only; none named, no message from a model; this machine; chosen with C-u; no model set, and chosen. In each the transcript has the same bytes afterwards. (**UI-138**, its words and case 1; **BR-83**, Examples 5, 7, and 8; **UC-95**, Extension 2d.)
   - One of a transcript after an answer by one provider, a message of the user's, and a request for Tools by another: the line has the second, once, under PROJECT, and it is read back. (**IO-102**, Each section: PROVIDER.)
   - Two rows in the table of transcripts at fault: the line without a name, and the line above PROJECT. (**IO-102**, Format.)
   - Change what exact transcripts the tests expect after an answer, in `test/raw-api-start-test.el` and in the fork test of `test/emacs-as-harness-worktree-test.el`, which then shows step 4 too. In `raw-api-resume-opens-the-conversation-as-it-was`, a provider on this machine answers and one on another machine resumes; have the same one do both, since that test is about nothing being asked.

7. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`.

## Inferences

- A no is told of by nothing: the user has just given it.
- Two providers are the same where their names are. The one the defcustoms give is named by its host, so another port or model of the same host asks nothing.
- The question is asked again at the next resume where the user agreed but no answer came: the transcript still names the one before.

- A carriage return counts as a line break in a provider's name.

## Known, and left

- A Conversation from before this step is asked about once, where its provider is on another machine; its next answer writes the name.
- An older harness reads a transcript with the new line as out of its form.
- The question shows the name the transcript has as it is; one who edits the transcript can put unseen characters in it. **UI-138** says nothing of this.
- A listed provider named exactly as the default's host is taken for the default: where the one runs on the user's own machine and the other does not, nothing is asked. **BR-83** goes by the name.
- Host names are compared with their case: another case of the same host is asked about.
- The transcript is read before the question; what another Emacs writes to it meanwhile is not seen.
