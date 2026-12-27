---
reviewed: c0ecc8e
---

# User stories

This epic is TRF-92 (`docs/proposals/TRF-92.txt`), accepted on 2026-12-27 after the user's first QA of the view, and TRF-93 (`docs/proposals/TRF-93.txt`), accepted the same day, which drops the wait before an approval. It is one user story: every task changes the same view, and each can be tried as soon as it is done.

UI-150, the question before a command that is not confined, is not planned: UC-36's way to it is not built.

ADR-15: Use what Emacs and its packages have before writing our own, and ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, hold for all of it.

## User story 1: See who speaks, how a Conversation stands, and what comes next

In the view of a Conversation the user tells their own messages from the model's at a glance, sees that it works and for how long, how much context it takes up, and, where it asks, what C-c C-c does next. C-c C-c alone leads to the question, through it, and to the approval. The lines of Tool requests fold away once the answer is there.

Records:
- UC-100: Get the model's answer in a Conversation, Main success scenario step 1
- UI-147: The view of one Conversation
- UI-152: The question before the running Emacs is changed
- UI-149: The question before an Extension of one file is loaded
- SG-1: Colours of the view of a Conversation
- IO-110: OpenAI-style raw API list of models
- IO-111: OpenAI-style raw API interaction messages, Each field: total_tokens
- IO-112: What an Extension can do with a Conversation, Each field: context-used, context-total, and not-done
- ADR-15: Use what Emacs and its packages have before writing our own
- ADR-19: Show a Conversation as ordinary Emacs text, apart from the core
