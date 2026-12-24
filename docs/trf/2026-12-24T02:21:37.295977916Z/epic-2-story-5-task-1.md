---
carried-out: 38441c5
---

It rests on `docs/knowledge-base/emacs-org-element.org`, all of it; the tests follow `docs/knowledge-base/writing-tests.org`.

1. Read a transcript, given its file, into the root of its Project, the messages of its section Messages, and the entries of its section Tool calls. Org's parser gives the keyword PROJECT, the sections, and their drawers; the harness reads the lines of a drawer, since Org reads only the first drawer's and takes spaces off a value. The Buffer is a temporary one, read as UTF-8, that runs no hook of the user's; the file is not changed and not visited. Content comes back unescaped, tool_calls as the harness gets them from a provider, and a message without a content field has null content. (**IO-16: Canonical Org transcript encoding**, Format and Each section: PROJECT, messages, and tool-calls; **IO-45: Canonical transcript message encoding**, Format and Each field; **IO-23: Canonical transcript Tool call encoding**, Format and Each field; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision.)

2. Put what each Tool gave after the assistant message that requested it, as the messages the harness sends. The entries stand in interaction order, so they are taken from the first on: for each call in turn its request, then its result, refusal, or error. A provider may use an id again in a later response, so an id alone finds none. Where the entries end before the calls of the last assistant message that requested Tools do, those calls are left without an answer, and it is kept which of them have their request in the transcript, as the Conversation keeps it while it runs. (**IO-23: Canonical transcript Tool call encoding**, Each field: tool_call_id, and the paragraph on the writer; **IO-22: OpenAI-style raw API interaction messages**, Each field: tool_calls and tool_call_id; **UC-63: Resume a conversation**, Main success scenario step 2.)

3. Where the file cannot be read, or is out of its form, give the fault in place of the messages, with the first line at fault where there is one. At fault are:
   - a field out of its form, or missing, and a role that is none;
   - text in one of the two sections that is in no whole drawer;
   - an entry that belongs to no call at its place, and a call without its entry where a later message follows.

   A file that cannot be read, or that lacks PROJECT or one of the two sections, has a fault and no line. The sections Approvals and Branches are passed over. (**UC-63: Resume a conversation**, Extension 2a; **UI-79: The reply where a transcript cannot be read**, its words and case 1; **IO-16: Canonical Org transcript encoding**, Example, refused.)

4. Three tests.
   - There and back: a Conversation with AGENTS.md, two responses that request Tools under the same id, one of them refused, an answer, and texts with spaces around them, line breaks, `:END:`, and `* Messages` on lines of their own, is written by the harness and read back; root and messages are equal to the Conversation's own.
   - Ended by Emacs: the same where Emacs ended once the first of two requests was written, and before any was; the messages, and which requests the transcript holds.
   - Out of its form: one transcript for each kind of fault of step 3, with its line or none, a file of no text and one without read permission among them.

   (**UC-63: Resume a conversation**, Main success scenario step 2 and Extension 2a; **IO-23: Canonical transcript Tool call encoding**; **IO-45: Canonical transcript message encoding**.)

5. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. Write each fact learnt about Org that the knowledge base does not hold yet into it. (**UC-63: Resume a conversation**, Main success scenario step 2.)
