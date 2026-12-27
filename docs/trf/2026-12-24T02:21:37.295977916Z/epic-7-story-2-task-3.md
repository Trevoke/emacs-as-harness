---
carried-out: f9ed03b
---

A message of the model that was cut off is known to everything that reads messages. Nothing makes one before task 5, so the tests write it into a transcript. It comes after epic-7-story-2-task-2.md, and rests on `docs/knowledge-base/emacs-text-views.org`, heading "Folded lines in a view", and on `docs/knowledge-base/writing-tests.org`, headings "Seeing a test fail", "A table of faults" and "Fewer tests, by less code".

All of it was tried on a copy of e8e716c: some 20 lines in the core, one in the views, one in the fork. Only the provider's name, in step 2, was not tried. The tests of the view, of Conversations with a server, of requests, and of forks passed there unchanged; those of commands, of Worktrees other than forks, and of the list were not run.

## Every place that reads messages

In the Conversation's messages it is the model's message with a field `cut_off`, t, beside its content and thinking. It has no `tool_calls` and no `snapshot`.

| Place | What it does with a message that was cut off | Change |
|-------|----------------------------------------------|--------|
| `emacs-as-harness--sent-message`, and the request made of it | sends its text as any other's, without the field; leaves out one without text | yes |
| `emacs-as-harness--read-transcript` | reads the field; at fault where it is out of its form | yes |
| the same, on each Tool call having its answer | nothing: it has no calls | no |
| `emacs-as-harness--message-fields`, `--append-message`, `--write` | write the field, and leave the provider's name in the transcript as it is | yes |
| `emacs-as-harness--append-response`, which writes that name | is not used for it | no |
| `emacs-as-harness--answer-p` | says that it is no answer | yes |
| `emacs-as-harness--answered`, the number of a Snapshot | passes over it, by `--answer-p` | no |
| `emacs-as-harness-fork--answer-place` | with point on it, takes the last answer; none, where there is no other | no |
| `emacs-as-harness-fork--answers-to-point` | counts it where the view has a block for it, as `--answer-place` does | no |
| `emacs-as-harness-fork--write` | takes it over where it stands before the answer; `source_answer` passes over it | yes |
| `emacs-as-harness--resume`, the status | failed where it is the last: the user's message has no answer | yes |
| `emacs-as-harness--may-answer-p` | a message from a model, so another machine is asked about | no |
| `emacs-as-harness--interrupted` | nothing: it looks for the last message with calls, and their answers | no |
| `emacs-as-harness--text-shown-p` | no block for one without text | yes |
| `emacs-as-harness--shown-messages`, `emacs-as-harness-conversation` | `:cut-off` after its text, or after its thinking | yes |
| the view: what is inserted | "Cut off here." | yes |
| the view: looks, folds, hiding, question, TAB, search | as any item that is no message and does not fold | no |
| first line for a notice, the name of a view, the list, the message of a merge, `--opening`, `--send` | nothing: they look for the user's or the system's | no |
| `emacs-as-harness--holds-message-p`, which keeps a transcript and its Worktree | a message like any other | no |

## Steps

1. The reader takes `cut_off` after `snapshot`. It is at fault in that line where the value is not t, or the message is not the model's; and in the line of `tool_calls` or `snapshot`, where the message has one of these too. (**IO-115: Canonical transcript message encoding**, Format and Each field: cut_off; **UI-79: The reply where a transcript cannot be read**, case 1.) One with neither text nor thinking is in its form.

2. The writer puts `:cut_off: t` last, also where a message goes through `emacs-as-harness--write`, so that task 5 has only to add one. Let the functions take it as one more optional argument, after the thinking. (**IO-115**, Format.) `--write` sends it the way of a message that is no response, by `--append-message`: the name in the transcript is that of the provider that last gave an answer or a request for Tools, and this is neither. (**IO-102: Canonical Org transcript encoding**, Each section: PROVIDER.) `emacs-as-harness-fork--write` hands it on. (**UC-97: Fork a conversation with its files**, Main success scenario step 3.)

3. `emacs-as-harness--answer-p` says no for it. (**BR-87: A model's message counts only once it is whole**, Rule, "it is no answer"; **IO-115**, "is not counted among the answers".) The number of the next Snapshot, the place a fork begins at, and `source_answer` follow. (**IO-25: Where a Snapshot is kept**, Each field: number; **IO-27: Canonical transcript fork encoding**, Each field: source_answer.)

4. `emacs-as-harness--resume` asks `emacs-as-harness--answer-p` about the last message, in place of its own two conditions. (**UC-95: Resume a conversation**, Extension 2b; **DD-25: Conversation status**, failed.)

5. `emacs-as-harness--text-shown-p` says no for one that was cut off and has no text, or only spaces and line breaks. (**IO-117: What an Extension can do with a Conversation**, Each field: cut-off, "the message or the thinking before it".)

6. A request leaves out a message that was cut off and that step 5 does not show, and the field of any other. Leave it out where the request is made of the messages, not from the Conversation. (**IO-114: OpenAI-style raw API interaction messages**, "An assistant message that was cut off is sent with the text that came, as any other, and not at all where no text came"; **BR-87**, Examples 2 and 3.) Two messages of the user's then follow each other, as they do now after a stop.

7. `emacs-as-harness--shown-messages` gives `:cut-off` after what is shown of the message. `emacs-as-harness-conversation` hands on the symbol, which `copy-sequence` would signal an error for, and its docstring names it. (**IO-117**, Format and Each field: cut-off.) In the loop of the first, the lines of the Tool requests hang on the `when` before them: one put between makes them go, which the tests that are there show.

8. The view inserts "Cut off here." for it. (**UI-153: The view of one Conversation**, case 11.) It needs no more:
   - It is shadow, since only a message and a question have another look. (**SG-2: Colours of the view of a Conversation**, "the line that says a message was cut off".)
   - It does not fold, and stays in sight under a closed thinking.
   - The Tool lines before it do not fold, then or later: there is no answer to that message. (**UI-153**, "Once the answer to a message is there".) What tells the view so is `:cut-off` after the message, by the walk from the end that `emacs-as-harness-views--with-folds` makes. Say it in a comment there.

9. Write these tests, and no more, each seen failing first:
   - A message cut off, added by `emacs-as-harness--add` to a Conversation whose transcript names a provider, with another provider now: its drawer, and the name as it was. (**IO-115**; **IO-102**.)
   - A table of transcripts, each resumed and sent a further message: the text cut off, with thinking; thinking alone; neither; after a Tool's result; two cut off and an answer after them. For each: the status, what is shown, and the messages in the body of the request, which has no word of the thinking or of `cut_off`. (**BR-87**, Examples 2 and 3; **UC-95**, Extension 2b.)
   - Rows in the table of `raw-api-start-reads-no-transcript-out-of-its-form`: another value, no value, of a user, before the content, with `tool_calls`, with a Snapshot. (**IO-115**.)
   - In a Project with Git: an answer, a message cut off, an answer. The second Snapshot's number is 2; a fork with point on the message cut off is made at the last answer; the fork's transcript has the message, and `source_answer` 2. And where nothing but a message cut off came: 'Cannot fork here: there is no answer yet.' (**IO-25**; **IO-27**; **UI-103: The command that forks a Conversation**; **UI-143: The reply where a Conversation cannot be forked**.)
   - Rows in the table of `views-fold-the-lines-between-messages-once-the-answer-is-there`: two Tool lines and a text cut off; the same and a next turn with its answer; two Tool lines and thinking cut off. (**UI-153**, cases 8 and 11.)
   - The face of the line, in the table of `views-show-each-message-and-the-question-as-a-block`. (**SG-2**.)

10. Cite the records over what reifies them, and run `elk test` and `elk test-4x`.

## Known, and left

- A whole response with no text and no Tool call, its content null or empty, counts as an answer, as it does now. The records do not settle what it should be; a question to the user is out.
- A Conversation stopped in the middle of a message waits; resumed, it stands as failed, since its last message has no answer. A Conversation stopped before anything came does the same now.
- A harness from before this task does not read a transcript with such a message: it is at fault there.
