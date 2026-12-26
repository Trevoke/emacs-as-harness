---
reviewed: fae1be8
---

# Tasks

A model asks to bind a key to a command, in global-map or in a keymap it names. The user sees what the key runs there now, approves or refuses, and can undo it. It comes after user story 2, whose undoing it takes over.

What was looked at first, as ADR-15 asks: key-valid-p, key-parse, key-description, lookup-key, define-key with its argument REMOVE, commandp, and keymapp, in the knowledge base, emacs-describing.org, "Binding a key in a keymap, and taking the binding away again". They do all of it but one thing: the empty prefixes that a longer key leaves are taken away by hand.

## Task 1: Check a key and its command, bind it, and undo that

Three functions beside those of set_variable check a request, give its arguments as they are shown, and bind the key; the last returns what undoes it. No model is offered them yet. Its plan is epic-5-story-3-task-1.md.

Records:
- IO-67: Arguments and results of the Tools that change Emacs, bind_key
- BR-63: A model changes neither the harness's own variables and keymaps nor the variables Emacs marks as risky or that protect the user, Rule and Examples 4, 5, and 7 to 10
- BR-49: A request to a Tool is checked whole before the user is asked, Example 3
- BR-30: Undoing a change keeps what was changed after it, for a key

## Task 2: Ask about a key

bind_key is offered to a model. The question, the line, the notice, and the replies to undoing name the key and its keymap where they now name a variable and every Buffer. Tried in a throwaway Emacs, also with a real model. Its plan is epic-5-story-3-task-2.md.

Records:
- UC-64: Let a model change the running Emacs, for a key
- IO-67: Arguments and results of the Tools that change Emacs, bind_key, and Each field: description
- UI-82: The question before the running Emacs is changed, its example for a key
- UI-141: The view of one Conversation, case 3 and its example of a refusal
- UI-76: The notice that a Conversation asks before it changes Emacs, for a key
- UI-84: The reply once a change is undone, or not, for a key
- IO-68: What an Extension can do with a Conversation, Each field: operation, arguments, and before
- BR-28: An Approval covers one exact change, Example 3, for a key

No later task is foreseen.

## Known gaps until later work

- A binding that a minor mode's or a major mode's keymap hides is made all the same, and nobody is told (epic-5.md, question 11).

## Found by the review of 8ddc5f1, fixed in b8aaec1

Trials: scratchpad rev-e5s3. 1 and 4 are settled by TRF-60: BR-64 (supersedes BR-63) and UI-90 (supersedes UI-82). What input-decode-map inherits from is a composed keymap that holds xterm-function-map, so a check has to look into it (emacs-describing.org).

1. A keyboard macro can answer a question unread: set_variable of last-kbd-macro, bind_key of a key to call-last-kbd-macro, then any third question. BR-64, Rule, and UI-90, case 2, close it.
2. Two bindings under one new prefix, undone the older first, leave an empty prefix that hides the user's own key. Against BR-30, Example 1, and IO-92, undone.
3. Undoing looks at the old keymap object, not at what the variable holds now: "Undone" is said where the keymap was replaced since, or copied with the binding in it. Against IO-92, undone and changed, BR-30, Example 2, and UI-84, case 1.
4. A keymap that one of the eight inherits from is open: xterm-function-map, under input-decode-map, and minibuffer-local-map, under y-or-n-p-map. BR-64, Rule, closes it.
5. The user is asked about `<keymap>`, which can never be bound. Against BR-49, Rule.
6. Tests to add: a plain character bound in a full keymap and undone; two changes in one keymap undone in either order; a keymap replaced since; the toplevel value under a `let`; a keymap or prefix that is an autoloaded symbol. The loop for composed keymaps in `--own-entry` is tested or goes.

Found as these were fixed, and settled by TRF-61: unread-input-method-events, unread-post-input-method-events, timer-list, and timer-idle-list are not marked as risky and not named by BR-64, and a value of theirs could answer a question or run code. A list of names has no end. Recommended: a model may set only user options, those declared with defcustom, that are not risky and not named.

## Found by the review of b8aaec1, fixed in 71c0e81

Trials: scratchpad rev-e5s3b. The findings on 8ddc5f1 are mended.

1. An entry of `emacs-as-harness--made-prefixes` outlives an undo that gave "changed", and a later undo then takes away a prefix the user has bound there since. The entry is to hold the keymap that was made, compared with `eq`; think of a copied keymap. Against BR-30, Rule.
2. Undoing asks `lookup-key`, which answers for the parent too, and so writes the old binding into a new keymap that never held the model's. The keymap's own entry is to be asked. Against BR-30, Example 2.
3. Tests that pass with the behaviour broken: one keymap named by two variables, for a prefix that was made; the entry deleted once used; the toplevel value of the closed keymaps under a `let`; the temporary Buffer around an undo's lookup. `(or … (make-sparse-keymap))` in the undo can go.

Settled by TRF-61 (BR-84 supersedes BR-64, UI-116 supersedes UI-90), to be built with these: a model sets only simple user options, and the question is drawn as its text is whatever the display settings. Which options those are, `other` and `function-item` among the parts, is in emacs-describing.org, "How many user options have a type of on or off, a number, or a fixed list alone". What it closes: user options alone still let code run and a question be misread. Some take a function without being marked as risky (make-cursor-line-fully-visible and eldoc-documentation-strategy run by themselves), some name a program, and whitespace-display-mappings can draw one digit as another in the view.

## Found by the review of 71c0e81, done in c505486: draw the question with less

Trials: scratchpad rev-e5opt. What a model may set held. The drawing of the question is to be made shorter, about 25 lines in place of 62:

1. "The user's display settings" of UI-116 are settings, as its examples are: display tables, whitespace-mode, glyphless characters, truncated lines, and font-lock's own `display`, `invisible`, and `composition`. What a package or an Extension lays over the text by other means (overlays, categories, prefixes, faces) is code the user already runs, and is a known gap; no list of it has an end. (inference)
2. The window's display table stays, its characters filled in only as the question's text changes. The table the window had before is kept in a weak hash by the harness's own table, not in a window parameter: a window configuration restored after the answer brings the harness's table back, and it then hides the user's own in every Buffer.
3. The settings put on and taken off as a question comes and goes are removed. The mode turns off truncated lines and automatic composition for the view's whole life, and font-lock in the view; the direction of paragraphs is left as the user has it. The user's overlays are not touched: today those over the question are deleted for good.
4. Tests: a restored window configuration; a second question in the same view with other characters.

Known: two keys under one new prefix, bound, their keymap copied, and undone the older first, leave an empty prefix in the copy.
