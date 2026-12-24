---
reviewed: 18ff10f
---

# Tasks

The user opens the list, sees every Conversation of the running Emacs under its Project with its status, kept up to date, and opens the view of any with RET. A view that was closed is opened again from here.

What was looked at first, as ADR-15 asks: ETAF, which ADR-20 names for the list, and Emacs's own tabulated-list, in the knowledge base, etaf.org, "A list with no scrolling Host keeps point on its line, but not where a group comes above", and emacs-lists.org.

## Task 1: Show the list of Conversations

A command shows the Conversations under their Projects, each with its status and first message, and the list follows each event. ETAF comes back for it, in a file of its own. RET does nothing yet. Its plan is epic-2-story-3-task-1.md.

Records:
- UC-61: Follow several Conversations at once, Main success scenario step 1
- UI-13: The list of Conversations, all but forks and RET
- DD-20: Conversation status
- ADR-20: Show the list of Conversations and other panels with ETAF, apart from the core
- IO-59: What an Extension can do with a Conversation, list and read
- IO-57: The events an Extension can follow
- ADR-16: Build the harness's own features as Extensions, Decision

## Task 2: Open a Conversation from its line

RET on a line opens the view of its Conversation, also one whose view was closed. The list gets Emacs's own keys, and point stays on its Conversation's line in every window, also where a whole Project comes above. Its plan is epic-2-story-3-task-2.md.

Records:
- UC-61: Follow several Conversations at once, Main success scenario steps 1 and 2
- UI-13: The list of Conversations, "each opened by RET"
- UI-72: The view of one Conversation
- IO-62: What an Extension can do with a Conversation, Each field: session-id
- ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, Decision
- ADR-20: Show the list of Conversations and other panels with ETAF, apart from the core, Decision
- ADR-15: Use what Emacs and its packages have before writing our own, Decision

No later task is foreseen.

## Known gaps until later work

- Until user story 4, the list has no key that stops a Conversation.
- Until epic 3, there are no forks to list under their source.

## Owed from its review

Built with what epic-2-story-4.md owes; this story is reviewed once it is in.

- A Project whose root directory is "/" is named "/" in the list, in place of a blank line, on which ETAF finds no place for point and the list's function fails. A test asserts the name, and an event with point on that line. (**UI-13: The list of Conversations**, its words.)
- No more than 500 characters of a first line are handed to ETAF. (**UC-61: Follow several Conversations at once**, interest i1.)
