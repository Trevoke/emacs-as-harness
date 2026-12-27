---
carried-out: 0e07a6b, 2e5ad3b, c954feb
---

The view shows the model's text and thinking as they are written. It comes after epic-7-story-2-task-7.md, and rests on `docs/knowledge-base/emacs-text-views.org`, headings "A field below the messages is text after a marker, and undo in it needs care", "Replacing only what differs leaves places with their text", "Comparing texts that differ much takes time that grows with the square of their size", "Folded lines in a view", and "Redisplay keeps point in its window, so text put in above point may move the window".

It is one task, for one sitting: some 60 lines, all in `emacs-as-harness-views.el`. It was tried on a copy of e7d80d8, task 7 as committed, in Emacs 31.1 in a terminal, with keys pressed while text came every 0.05 s from a provider made up for it. The tests of the view, 182, passed on that copy. The graphical frame, without keys, showed only the look and the times, on a copy with a trial of task 7.

What was seen where the view does no more than update itself at `writing`, as at any other event, and what the steps below make of it:

| While text comes | Without the steps | With them |
|---|---|---|
| text, undo, a half key sequence, C-u 3, completion, M-/, query-replace, all in the field | undisturbed | the same |
| C-r from the field, and C-g after a second | point is 185 characters above the field | point is where it was |
| "e" and, a second later, "'" with the input method french-postfix, then C-_ | point goes up among the messages, the draft is not undone | the draft is undone |
| a search that ends in the closed thinking, and the text begins meanwhile | the thinking stays closed over what was found | it opens there |
| 100,000 characters, each step | 185 ms, 581 at most | 1 to 3 ms, 29 at most |

And what held with the steps:

- Reading further up, by M-v or in a second window: the lines on the screen stay the same. A window with point in the field follows, beside it too, with a draft, and with the minibuffer open.
- Text selected in the field, among the messages, and from the field to the start: the same text stays selected, and M-w takes it.
- Point at the end of the text that grows stays there; the new text comes after it.
- A view in no window has everything as it is shown again.
- Thinking opened by TAB stays open as it grows, as the text comes after it, and once the answer is there; TAB closes it again.
- As the message is whole, the lines on the screen are the same as just before. Cut off or stopped, "Cut off here." and the reply come under it, and nothing stands twice. A question that comes next stands under its request, point stays in the field, and two C-c C-c approve it.
- Text that reads "C-c C-c approve" and "▾ Thinking": C-c C-c and TAB there do nothing but what they do on any text.

Not tried: a selection made with the mouse, keys in a graphical frame, Evil.

## What was looked at first

(**ADR-15: Use what Emacs and its packages have before writing our own**, Decision.)

- `insert` before a marker, with the overlays that are there. An overlay that ends one line break after the text takes in what is put in before that line break: the look of the message, and what hides closed thinking. Nothing is laid anew.
- `replace-region-contents`, as `emacs-as-harness-views--put` uses it now. It keeps places, but reads, copies, and dresses the whole text each time; past its time limit it takes the text out and puts it in again, and point goes with it. It stays for everything but text that only grew.
- `comint` and `erc`: they too insert at a marker, and move the undo list. Neither looks at an undo list that an input method holds away.
- `buffer-local-toplevel-value`, in Emacs from 31 on, gives the undo list behind a `let`. The view needs Emacs 31 already, for `replace-region-contents` with a string.
- `track-changes` tells of changes others make; here the view makes them itself.
- Holding the text back while the user searches was not taken: the user would not see what comes, and it would still have to be put in by the event that ends the message.

## Where it rests on task 7

- `:shown` has at its end what grows, `(:thinking TEXT)`, `("assistant" . TEXT)`, or both in that order, while the status is `running`. It is read by `emacs-as-harness-conversation` alone; the view needs nothing new of the core. (**ADR-16: Build the harness's own features as Extensions**, Decision.)
- `writing` never comes after the event that ends the message, and every other change of what is shown has an event of its own. So at `writing` nothing but the last two items can differ.
- `emacs-as-harness-views--with-folds` folds no Tool line under a message that is still written. That is the rule of **UI-153: The view of one Conversation**, "Once the answer to a message is there", and this task leaves it as it is.
- A whole answer without text may show "(The model wrote no text.)" before its end. It then follows the thinking as any text does.

## Steps

1. In `emacs-as-harness-views--put`, where an item differs from the one the view has in its place, look whether it is the same but longer: thinking and thinking, or the model's text and the model's text, and the old one is how the new one begins. Then insert the rest at the end of that item, before its line break, protect it as the text before it, move the mark of its end, put the new item in the place of the old, and go on with the next. (**UI-153**, "A message of the model is shown as it is written, and so is its thinking"; **ADR-19: Show a Conversation as ordinary Emacs text, apart from the core**, Consequences, "puts in what is new".)
   - By `emacs-as-harness-views--above-field`, so that the undo list does not grow, the Buffer counts as no more modified than before, and the windows follow or stay as for any new text. (**UI-153**, "The view follows the newest text while point is at its end, which is anywhere in the field, and otherwise stays still".)
   - No look is laid, and nothing is hidden anew: the overlays that are there grow. (**SG-2: Colours of the view of a Conversation**.)
   - It belongs into `--put`, and not beside it: the last of the text can come with the event that ends the message, and the last of the thinking with the first of the text.

2. At `writing`, `emacs-as-harness-views--follow` reads the Conversation, and looks at the last two items alone. Where each is the same as the view's last two, or only longer, hand `--put` the items the view has with these two in their places, as `emacs-as-harness-views--turn-fold` hands it items. Otherwise, as where the text begins, call `emacs-as-harness-views--update`. (**UI-153**, the same words; **IO-116: The events an Extension can follow**, "It tells of writing at most ten times a second".)
   - Folds, the question, and the status line are not gone through then: nothing of them can have changed, and with 400 messages that alone took 8 ms.
   - It opens no view: one the user killed stays killed. (**UC-61: Follow several Conversations at once**, Extension 3c.)
   - It leaves alone when the message was sent, and whether an Extension is tried. (**UI-153**, case 5.)
   - A view in no window is brought up to date as any: 1 ms each with 50 messages, 12 at once. Nothing has to be made up for as it is shown.

3. `emacs-as-harness-views--move-undo` moves the undo list that stands behind any `let`, by `buffer-local-toplevel-value`. An input method that waits for the next key binds `buffer-undo-list` to t meanwhile, and the list behind it would keep its old places. (**UI-153**, "What comes moves neither point, nor selected text, nor the text in the field".)

4. In the same place, where a search is going on in the view and began in the field, move `isearch-opoint` along. C-g goes back there, and RET puts the mark there. It is a number, not a marker. (**UI-153**, the same words.)

5. `emacs-as-harness-views--hide` keeps an overlay of the same kind that begins at the same place: it moves its end and gives it the `line-prefix` of the line that now follows, in place of deleting it and making another. A search holds on to the overlay it has opened for a while, and forgets nothing of it so. (**UI-153**, "a search finds what is folded, and opens it where the search ends there".)
   - The `line-prefix` does have to be given anew: the line after closed thinking is first the word over the field, then the name of the message, and each has its own bar. (**SG-2**.)

6. Write these tests, and no more, each seen failing first, with `docs/knowledge-base/writing-tests.org`, headings "What batch Emacs cannot show", "Pressing a key as the user does", "Text as the user would copy it", "Seeing a test fail", and "A variable of a test can change the harness". Each binds `emacs-as-harness-worktree-root`, and has a throwaway HOME. `views-test--hold` gives `waiting` where the last item is a message; a test of this task gives `running` itself.
   - One table of what comes, piece by piece: thinking, more of it, the text, more of it, more thinking after the text, then the end, as each of whole, cut off, failed, and a Tool request with its question. After each step what the view holds, with its looks, is what a view opened just then holds.
   - Only the new text is put in: with `after-change-functions` of the test's own, a step of thinking and one of text each change nothing but what is at the end of their item. The text has a line break at its end, and one step begins as the text ends, as "aa" after "a".
   - Places: point, the mark, and another window's point at the end of the text that grows, within it, on its name, and in the field; what is selected stays the same text. The undo list is no longer than before, and the Buffer as modified as before.
   - A draft of two words, a step with `buffer-undo-list` bound to t around it, then undo by its key: the draft goes, and what is above the field stays.
   - C-r from the field, by `execute-kbd-macro`, with a step from `isearch-update-post-hook`: after C-g point is where it was in the field; after RET the mark is.
   - A search for a word in closed thinking, with a step of thinking and the first of the text meanwhile: RET leaves it open, C-g closed.
   - Thinking opened by TAB, then more of it, the text, and the end: open. Closed again between two steps: closed.
   - Text that looks like the question, with point on it: C-c C-c, by `views-test--press`, changes nothing and answers nothing. (**BR-87: A model's message counts only once it is whole**, Example 4.)
   - `writing` for a view that was killed opens none; for one opened while text comes, the text goes on in it. The words that say that an Extension is tried stay after `writing`.
   - One Conversation with the server that holds the connection, from the first thinking to the answer, with the view on the hook: the view at each stage. The others need no server.
   - `raw-api-start-has-the-list-and-the-view-read-nothing-at-writing` has no view open, so it does not fail by itself. Take the view out of it and out of its name; the list stays.
   - No test for how long anything takes.

7. Then once by hand, in a terminal with keys: C-r and C-g from the field, C-_ after an input method, a window that reads further up, and TAB on the thinking, each while text comes. Batch Emacs shows neither the scrolling nor the bar beside a line after hidden text.

8. Knowledge base: put in the text under "For the knowledge base" below, each at its heading.

9. Cite the records over what reifies them, and run `elk test` and `elk test-4x`, and once with the real model.

## What differs for the user

- The text and the thinking of the model stand in the view as they come, up to ten times a second.
- A search from the field, or an input method, is no longer put out of place by what comes, nor by a whole message.

## For the knowledge base

`emacs-text-views.org`, a new heading "A text that grows ten times a second, while the user types":

> Source: GNU Emacs 31.1, local runs on 2026-12-27, `emacs -Q -nw` in a terminal of tmux 3.8, 80 by 24, the harness's view, not compiled, a made-up model provider on the same machine; one run each.
>
> - A timer runs while an input method waits for the next key. `quail-input-method` wraps that in `with-silent-modifications`, which binds `buffer-undo-list` to t. A program that puts text in above the field then, and moves the places of the undo list, finds t and moves nothing; the next undo changed the wrong place. `(buffer-local-toplevel-value 'buffer-undo-list)`, new in Emacs 31, gives the list behind the binding, and its conses can be changed in place.
> - `isearch-opoint` is a number. Text put in above it during a search leaves it behind: C-g went 185 characters above where the search began. `isearch-mode` is local to the Buffer, so it says whether a search goes on there.
> - Not disturbed, without anything done for them: a half key sequence, a numeric argument, `completion-in-region`, `dabbrev-expand` twice with text between, and `query-replace` while it waits for an answer.
> - Text inserted at the end of what an overlay covers, before the line break it covers too, is covered by it, whatever its insertion types.
>
> | 100,000 characters in 100 pieces of 0.03 s | the program, median and most | drawing, median and most |
> |---|---|---|
> | the whole text given to `replace-region-contents` each time | 185 and 581 ms | 1 and 2 ms |
> | only what is new inserted | 1 to 3 and 29 ms | 1 to 2 and 3 ms |
> | the same, 400 messages before it | 22 and 45 ms | 1 and 3 ms |
> | the same, all in one line | 7 to 19 and 76 ms | 5 to 9 and 74 ms |
> | the same, 1,000,000 characters | 45 and 93 ms | 2 and 7 ms |
> | in lines, a graphical frame of 90 by 35 on Xvfb | 8 and 47 ms | 10 and 15 ms |
> | in one line, the same frame | 15 and 57 ms | 30 and 70 ms |
>
> With 400 messages, 17 of the 22 ms go to `emacs-as-harness-conversation`, which hands out a copy of all that is shown.

The same file, "Folded lines in a view":

> - A search keeps the overlay it opened for a while, and closes or opens that one as it ends. Move an overlay with `move-overlay` where what it hides grows; one deleted and made anew during the search hides what was found.
> - A search backward that ends at the first character of the hidden text does not open it: `isearch-open-necessary-overlays` takes point at the start of an overlay for outside.

## Known, and left

- A search backward for the first word of folded text finds it, and leaves it folded, as the second fact above says. It is so today, with Tool lines as with thinking, against **UI-153**, "opens it where the search ends there". It has nothing to do with text that comes, and is mended in a commit of its own, before this task's.
- Point on the line "Message" keeps its number, as it does today with a whole message, so it is on the model's text once some has come. The window stays still, as **UI-153** has it, "otherwise stays still until point is there again".
- With point in the field, a window scrolled by C-l, or by less than the field is high, is back at the newest text within 0.1 s. **UI-153**, "follows the newest text while point is at its end, which is anywhere in the field".
- With 400 messages a step takes some 20 ms, most of it the copy that `emacs-as-harness-conversation` makes. That is a fifth of the time while one such Conversation writes, in Emacs Lisp that is not compiled.
