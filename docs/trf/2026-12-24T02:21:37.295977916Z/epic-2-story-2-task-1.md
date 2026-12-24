---
carried-out: 304376cf3510eee4c861a0d46ea3ebee8981c8b6
---

1. Add the documented function `emacs-as-harness-send-message` to the core. It signals an error where the text is not a string, and otherwise returns the first that holds of `not-open`, `empty`, and `running`, the last also where the Conversation is asking. For these it writes, sends, tells, and says nothing. The tests assert each, the order where two hold, and that the transcript, the messages, the status, and the events are as before and no request is made. (**IO-58: What an Extension can do with a Conversation**, Format and Each field; **UC-57: Follow several Conversations at once**, Extensions 3a and 3b.)

2. Before the message, write what the transcript still lacks, in order, and tell of it as now. The Conversation is not yet running then. Where a function that follows events sends a message of its own at one of these events, or at one of step 3, that one goes, and the outer call returns `running`. Where something stays unwritten, return `unwritten`: the user is told again, the event unwritten is told, and nothing is sent. (**BR-50: A Conversation goes on only once its transcript is whole**, Examples 2 and 3; **IO-57: The events an Extension can follow**, the paragraph on the writer.)

3. Then give each interrupted Tool call its error, in the order of the calls, with the words of IO-51 and without carrying out its operation. Interrupted is a call of the last assistant message that requested Tools, with no result, refusal, or error after that message; earlier ones have theirs, and a provider may use an id again. A request the transcript does not hold yet is written before its error, and one it holds is not written twice, so the Conversation keeps which it holds. The events are tool-requested, only for a request written now, and tool-returned. (**UC-59: Get the model's answer in a Conversation**, Extension 1d; **BR-54: Every Tool call has an answer before the model is sent more**, Rule; **IO-51: Tool interaction messages**, Each field: message; **IO-23: Canonical transcript Tool call encoding**, the paragraph on the writer.)

   The tests assert the transcript's entries and the messages sent, with one request and one error for each call: stopped while the first of two Tools works; stopped as tool-requested, and as tool-returned, is told of the first, whose own result then stays; the assistant message itself written only now; every call answered, where nothing is added; and an id used in an earlier response as well. What the stopped Tool gives later is dropped.

4. Then write the message itself. Only once the transcript holds it is it part of the Conversation, which then runs, and the event message is told. Where it cannot be written, it is kept nowhere, the Conversation waits, the user is told as in step 2, and `unwritten` is returned. What is read of the Conversation then ends with the reply of UI-43, also where the transcript lacks nothing else, until something is written to it again. The tests make the transcript read-only before the message, and assert that the message is neither in what is read nor sent, that sending again tells again, and that once the transcript can be written the text sent then is there once and goes, after an answer that was missing. (**IO-58: What an Extension can do with a Conversation**, the paragraph after the fields; **BR-50: A Conversation goes on only once its transcript is whole**, Examples 2 and 3; **UI-43: The reply where a transcript cannot be written**.)

5. Send the messages as a Conversation's start does, sharing that code: a new run whose requests count from the start, guarded where the harness fails, and not ended by a quit halfway. Return `written` without waiting for the answer, also where the run has ended by then. The tests assert:
   - the provider gets all messages before it and then this one, once, and the transcript holds the same;
   - with a request limit of 2 that was reached, the next message may take 2 again (**BR-53: A model that keeps requesting Tools is stopped**, Example 3);
   - a provider on another machine that the user did not agree to: at the next message the user is asked again; on no, `written`, and nothing leaves; on yes, one request leaves with both messages (**BR-51: Nothing goes to another machine without the user's agreement**, Example 5);
   - one that failed before: it runs, and the reply that there was no answer goes from what is read;
   - one stopped before: what arrives for the earlier request is not used.

   (**UC-57: Follow several Conversations at once**, Main success scenario steps 3 and 4.)

6. Cite the records over the functions and tests that reify them, and run `elk test`. Write each fact learnt about Emacs that the knowledge base does not hold yet into it.
