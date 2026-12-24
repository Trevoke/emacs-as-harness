---
carried-out: false
---

It comes after task 1, and rests on `docs/knowledge-base/emacs-org-element.org`, "How long reading transcripts takes" and "How long the choice of a Conversation to resume takes to make"; the tests follow `docs/knowledge-base/writing-tests.org`. All of it is in the core.

1. Take out of the command that starts a Conversation what the two commands share: the Project's root, and the replies where there is none, where an entry of the list of providers is bad, and where no model is set and no provider listed. The last says "starting" or "resuming". The command that starts one does as before. (**UC-63: Resume a conversation**, Extensions 1a, 1b, and 1c; **UI-65: The reply where there is no Project**; **UI-61: The reply where no model is set**, case 1; **UI-62: The reply where the list of providers has a bad entry**.)

2. Find the Conversations to offer: the files in the Session storage root named as the harness names a transcript, but for those whose session_id is open in the running Emacs, the one changed last first. Read the Project of each from its start, and only those of this Project, and those whose Project cannot be read, whole, with task 1's function. Compare the Project with this one as text, both as absolute paths that end in a slash, so that a Project on another machine opens no connection. Keep of each its session_id, its time, and its first message, or that it is unreadable; not its messages. One that can be read and holds no message of the user is left out. (**UI-78: The words that ask which Conversation to resume**; **IO-8: Canonical transcript filename**, Format; **IO-9: Raw API session identifier generation**, prefix; **IO-16: Canonical Org transcript encoding**, Each section: PROJECT; **DD-4: Session storage root defcustom**.)

3. Write `emacs-as-harness-resume-conversation`, whose prefix argument asks for the provider as well. In this order: the replies of step 1; the reply where there is none to resume; the question, over a completion table that keeps its order, as the one that asks which to stop; the question for the provider, where the user asked for it or no model is set. The first message is cut as the notices cut it. Where the user leaves either question, nothing is resumed or said. (**UC-63: Resume a conversation**, Main success scenario step 1 and Extensions 1a to 1e; **UI-59: The command that resumes a Conversation**; **UI-78: The words that ask which Conversation to resume**, its words and case 1; **UI-60: The words that ask which model provider to use**; **BR-60: The default provider answers unless the user chooses another**, Example 5.)

4. Read the chosen transcript again, whole, since it may have changed while the question stood. Where it has a fault, say so with its line or without, and open nothing. The file is named without its directory. (**UC-63: Resume a conversation**, Extension 2a; **UI-79: The reply where a transcript cannot be read**, its words and case 1.)

5. Otherwise put the Conversation among those opened, as the one opened last, and then tell the event resumed, with quitting held back over the two. It has:
   - the transcript's own Project, messages, and count of requests that are in the transcript, which `emacs-as-harness--interrupted` goes by;
   - a copy of the provider, as one that is started has;
   - the status waiting where the last message is an assistant's without Tool calls, and otherwise failed;
   - no run, no change asked about, and no line of a change answered.

   Where a Conversation of that session_id was opened while a question stood, that one stays, and nothing is told: two under one session_id would both write the transcript. Nothing is written or sent, and the user is asked about no other machine until they send a message. (**UC-63: Resume a conversation**, Minimal guarantee, Main success scenario step 2, and Extension 2b; **DD-20: Conversation status**, waiting and failed; **IO-65: The events an Extension can follow**, Each field: type; **IO-64: What an Extension can do with a Conversation**, the paragraph after the fields; **BR-60: The default provider answers unless the user chooses another**, Rule; **BR-51: Nothing goes to another machine without the user's agreement**, Rule.)

6. Have `emacs-as-harness--shown` give the reply of a failed Conversation only where there is a reason. Today it would show "The model provider did not answer: nil." (**UI-64: The reply where the model provider gives no answer**, "The view of a Conversation resumed as failed shows none until a further message gets no answer".)

7. Write these tests, and no more.
   - The choice: of two transcripts of this Project, one of another Project, one open now, one with no message, and one without a Project, the question offers three, the one changed last first, in the words of UI-78, and the last as unreadable. (**UI-78: The words that ask which Conversation to resume**.)
   - Resumed: root, status waiting, and what is shown are as before Emacs ended; it is first among those opened; resumed is the one event; the transcript has the same bytes, and nothing was asked or sent, with a provider on another machine that the user has not agreed to. (**UC-63: Resume a conversation**, Main success scenario step 2 and Minimal guarantee; **BR-51: Nothing goes to another machine without the user's agreement**, Rule.)
   - Failed: a transcript that ends in the user's message, and one that ends in a request for a change without its answer: status failed, no reply shown, nothing asked about. (**UC-63: Resume a conversation**, Extension 2b; **UI-64: The reply where the model provider gives no answer**.)
   - The provider: the default one, without a question; with a prefix argument, the one chosen. (**BR-60: The default provider answers unless the user chooses another**, Example 5; **UC-63: Resume a conversation**, Extension 1e.)
   - The replies, as one table: no Project, no model, a bad entry, none to resume, a fault with a line, and one without; nothing is opened. (**UC-63: Resume a conversation**, Extensions 1a to 1d and 2a.)

8. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UC-63: Resume a conversation**.)
