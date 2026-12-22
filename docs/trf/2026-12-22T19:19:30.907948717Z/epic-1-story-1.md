---
reviewed: false
---

# Tasks

Task 1 of user story 1 is carried out at revision 8d55184b0b8946ec5c52073ee50213658c55ca8c, and task 2 at revision 99af095013a8ff565465e3b2fce217db64689350; neither is repeated.

## Task 3: Start an unauthenticated raw API Conversation on the first user message

Wait for the user's first message, include root AGENTS.md as a system prompt when present, start an unauthenticated raw API Conversation using the configured endpoint and model, generate its session_id, and record the interaction in the canonical Org transcript using role/content property drawers without changing User source state.

Records:
- UC-23: Inspect a project read-only, Main success scenario step 1 and Variations var 1 and var 3
- IO-7: OpenAI-style raw API interaction messages, Format, Each field, writer paragraph, and mapping paragraph
- IO-8: Canonical transcript filename, Format and Each field
- IO-9: Raw API session identifier generation, Format and Each field
- IO-10: Canonical transcript message encoding, Format and Each field
- IO-4: Canonical Org transcript encoding, Section messages
- BR-5: User source state remains unchanged
- BR-9: Raw API endpoint is configurable through a defcustom
- BR-10: Raw API model is configurable through a defcustom
- DD-4: Session storage root defcustom
- DD-6: Raw API endpoint defcustom
- DD-7: Raw API model defcustom
- ADR-2: Keep canonical transcripts outside the Project
- ADR-3: Realize the harness in Emacs Lisp, Decision
- UL-1: Conversation
- UL-4: Project
- UL-6: User source state
