---
carried-out: false
---

The core tells of what comes, and gives it among what is shown. It comes after epic-7-story-2-task-6.md, whose place for what has come it reads, and rests on `docs/knowledge-base/emacs-http-clients.org`, headings "Where a key shows that a response repeats" and "What a chain of timers leaves the user".

It was tried on the copy of task 6: some 50 lines more. Not tried: telling once of a function that fails (step 5), and the folds (step 7). What was measured there, not compiled:

| What was done | It took |
|---|---|
| joining what came: 1000, 100,000, and 1,000,000 characters, ten new pieces each time | 0.3, 0.4, and 2 to 3 ms |
| reading a Conversation of 400 messages, as it is now | 30 to 34 ms, whatever the length of the new text |
| the same, with step 4 | 4 to 5 ms |
| 100 pieces in one second, told of | 10 times, never less than 0.1 s apart |
| 12 Conversations writing at once, each event with 15 ms of work | each told of 11 times in 3 s; Emacs was free between the rounds, and waited 0.2 s at most |

## What was looked at first

(**ADR-15: Use what Emacs and its packages have before writing our own**, Decision.)

- `run-at-time` with one timer for all Conversations. One timer for each was not taken: with many at once, one is due again before the last has run, and nothing leaves Emacs a pause.
- `run-with-idle-timer` waits while the user types, and the text would stand still then.
- `track-changes` and markers are for the view, and task 8.

## Where it rests on tasks 5 and 6

- On the place task 6 gives the Conversation, and on what stands there while a Snapshot is made.
- On the reader of pieces being the only place that keeps what comes.

## Steps

1. The reader of pieces can be given a function, which it calls each time text or thinking has been added. Not for a role, an empty string, a part of a Tool request, a comment, or the usage: no more of the message can be shown then. (**IO-116: The events an Extension can follow**, Each field: type, "more has come of the message its model writes, or of its thinking".) `emacs-as-harness--raw-api-request` hands it on; the Conversation's is kept to its run, by `emacs-as-harness--while-running`.

2. That function notes the Conversation in one list, once, and sets one timer of 0.1 s for all, where none is set. Nothing is told from the filter itself. (**IO-116**, "at most ten times a second for each Conversation, of all that came since the last time at once".)
   - The timer takes the list, empties it, and tells of each Conversation `writing`, in the order they came. Only once all are told is the timer set again, for another 0.1 s, where something came meanwhile. So however long the functions take, Emacs has 0.1 s between two rounds, and no round begins within another.
   - Before each is told, look whether its message is still under way: a function told before may have stopped it. (**IO-116**, "never after it told what became of the message".) While its Snapshot is made it still is; the last of the text may be told of then.
   - The timer's function is a named one, and holds nothing of a message. (**BR-88: A provider's key goes to that provider alone**, Rule and Example 3.)
   - Where nothing comes any more, no timer is left. An error past what `emacs-as-harness--tell` catches must not leave it as if it were set. `emacs-as-harness-unload-function` cancels it.

3. `emacs-as-harness--shown` puts what has come after the messages, before any reply: the thinking, then the text, in the form of any message's. (**IO-117: What an Extension can do with a Conversation**, Each field: shown, "While the model writes a message, what has come of it stands there as a message does".)
   - Make it by `emacs-as-harness--shown-messages`, of the message task 6 gives, without its `:cut-off`: more of it can still come. (**IO-117**, Each field: cut-off.)
   - Text of only spaces and line breaks is not shown yet, as it is not beside a Tool request.
   - It is only shown: not among the Conversation's messages, so no answer, no Snapshot's number, no fork, no next request has it. (**BR-87: A model's message counts only once it is whole**, Rule.)
   - It stays there while the Snapshot is made, and goes in the same step that adds the message, so that it is at no time there twice, or gone.

4. What it costs.
   - Asked for the message, the reader keeps the joined text in place of its parts. Each step then costs a copy of the text, and no join of all pieces.
   - What is shown of the messages that are there is kept with the Conversation, and made anew only where the messages, the changes with their lines, what was approved, or whether it runs is another than when it was made. The list of messages is a new one with each message, so `eq` tells; the line of a change is set in place, so what is compared has to be a copy. `emacs-as-harness-conversation` hands out copies, as now. (**IO-117**, "changing what it returned changes no Conversation".)

5. A function that signals an error is told of once for each message of the model, not with each `writing`: ten lines a second would leave the user no other. Of every other event it is told as now. (**UI-46: The reply where a function that follows events fails**.) The record does not say so; see the question below. The next functions on the hook run all the same. (**IO-116**, "goes on to the next where one signals an error".)

6. What the harness's own functions on the hook do with it.
   - `emacs-as-harness--notice` gives none, and so nothing looks at what is in sight. (**UI-70: The notice that a Conversation has its answer, or gets none**.)
   - The list of Conversations returns at once: it shows nothing of a message. (**UI-113: The list of Conversations**.)
   - The view returns at once, before anything else, until task 8. So the words that say that an Extension is tried stay, no question is looked for, and none counts as seen. (**UI-152: The question before the running Emacs is changed**.) The status line moves by its own timer.
   - The function that ends a search in files looks for four types, and passes over this one.

7. The view may still read what has come, with another event or as it is opened, and shows it then. One thing must be right from now on: the lines of the Tool requests do not fold before the answer is there. A message of the model that stands last while the Conversation is running is none yet; let `emacs-as-harness-views--with-folds` know that, as it knows `:cut-off`. On the copy they folded too early. (**UI-153: The view of one Conversation**, "Once the answer to a message is there".)

8. The docstrings of `emacs-as-harness-event-functions` and `emacs-as-harness-conversation` say what an Extension needs: that `writing` comes up to ten times a second, and is to be quick; and that the last message can still grow while the status is running. `extensions-guide.md` sends its reader there, and stays. (**ADR-8: Extend the harness with ordinary Emacs Lisp**, Decision.)

9. Write these tests, and no more, each seen failing first. Every Emacs has a throwaway HOME, and each test binds `emacs-as-harness-worktree-root`.
   - The reader calls its function for text, thinking, and refusal, and not for the other pieces of step 1; asked in between, it gives the same in the end as one not asked.
   - The rule of time, without a server: the function of step 2 called many times for two Conversations, with the timer's function called by hand. One timer; each told of once; the timer set again only after all are told; a Conversation stopped by the first event is not told of; none is left at the end.
   - One Conversation with thinking, text, two Tool requests, and an answer, whose server holds the connection at each stage: what is shown at each `writing`, the order of the events, and none after `answered`, `failed`, or `stopped`. What is shown while the Snapshot is made, and that the text is there once after it.
   - While text comes: the messages of the Conversation, the count of answers, a fork, and the transcript have nothing of it.
   - What is shown is made anew after each: a message, a change answered, one undone, a stop. And changing what was read changes nothing.
   - A function that signals an error with each event, while text comes: one line in *Messages* for that message, one for `answered`, and the next function is called with each.
   - The list and the view, with their functions on the hook: at `writing` neither reads the Conversation. The view opened while text comes, with two Tool lines before it: they stand unfolded, and fold with the answer.
   - The key, by `start-test--timers-writing`: a text with it, while the timer of step 2 is set.
   - No test for how long anything takes.

10. Knowledge base, `emacs-http-clients.org`, "What a chain of timers leaves the user": the last row of the table above. `emacs-text-views.org`: what reading a Conversation costs, with and without step 4.

11. Cite the records over what reifies them, and run `elk test` and `elk test-4x`.

## What task 8 can rest on

- The text and the thinking of the message that is written only ever grow at their end. So the view keeps how many characters of each it has put in, and puts in what comes after that; it compares neither the text nor what stands before it.
- What grows is what stands last in `:shown` while the status is running: `(:thinking TEXT)`, `("assistant" . TEXT)`, or both in that order. While a Tool runs, its line stands last, and nothing grows.
- The message that is there in the end has the same thinking and the same text. Only an answer without text gets words that were not there before, and one that was cut off gets `:cut-off` after it.
- Several `writing` can be of one item, and one of both. The first can come after the thinking is over.
- Point can stand on a message that is written. A fork there is made at the last answer, as **UI-103: The command that forks a Conversation** has it where point is on none.

## A question for the record keeper

**UI-46: The reply where a function that follows events fails** gives a line each time a function on the hook signals an error. With `writing` that is up to ten a second, for as long as the model writes: on the copy, 'my-notify failed: …' ten times in one second, over everything else in the echo area. Recommended: with `writing`, say it once for each message of the model. Step 5 is written for that; without it, the step goes out.

## Known, and left

- With a provider that sends its response whole, `writing` does not come.
- Where several Conversations write and their functions take long, each is told of less than ten times a second.
