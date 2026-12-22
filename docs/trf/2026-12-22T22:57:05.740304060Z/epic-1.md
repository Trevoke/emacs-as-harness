---
reviewed: false
---

# User stories

Tasks 1, 2 and 3 of user story 1 are carried out at revisions 8d55184b0b8946ec5c52073ee50213658c55ca8c, 99af095013a8ff565465e3b2fce217db64689350 and 3632cac67454619bcbc90a16b4350d06c6d1ce1e, and the findings of its reification review are fixed at 611a4f0 and f0cd021, but for those that wait on a decision no record holds; none is repeated.

## User story 1: Start a raw API Conversation on the first user message and encode its messages

The harness waits for the user's first message, includes root AGENTS.md as a system prompt when present, starts an unauthenticated raw API Conversation using the configured endpoint and model, generates its session_id, and records the interaction in the canonical Org transcript using role/content property drawers without changing User source state.

Records:
- UC-25: Inspect a project read-only, Main success scenario step 1 and Variations var 1 and var 3
- IO-13: OpenAI-style raw API interaction messages, Format, Each field, writer paragraph, and mapping paragraph
- IO-8: Canonical transcript filename, Format and Each field
- IO-9: Raw API session identifier generation, Format and Each field
- IO-11: Canonical transcript message encoding, Format and Each field
- IO-4: Canonical Org transcript encoding, Section messages
- UI-1: The words that ask the user for a Conversation's first message
- BR-5: User source state remains unchanged
- BR-9: Raw API endpoint is configurable through a defcustom
- BR-10: Raw API model is configurable through a defcustom
- DD-4: Session storage root defcustom
- DD-6: Raw API endpoint defcustom
- DD-7: Raw API model defcustom
- ADR-2: Keep canonical transcripts outside the Project
- ADR-3: Realize the harness in Emacs Lisp
- UL-1: Conversation
- UL-4: Project
- UL-6: User source state

## User story 2: Request and return read-only inspection results

The harness provides read_code and read_buffer with exactly their declared operations; the Conversation's model requests a read-only Tool through the raw API using the agreed tools and tool_calls mapping; the Tool returns inspection results, which the harness records in the canonical Org transcript and returns to the Conversation until the model answers without requesting a Tool.

Records:
- UC-25: Inspect a project read-only, Main success scenario steps 2–4 and Success guarantee
- BR-5: User source state remains unchanged
- BR-6: read_code searches code and refuses undeclared operations
- BR-7: read_buffer reads Emacs buffers and refuses undeclared operations
- IO-12: Tool interaction messages
- IO-4: Canonical Org transcript encoding, Section tool-calls
- IO-11: Canonical transcript message encoding
- IO-14: Canonical transcript Tool call encoding
- IO-13: OpenAI-style raw API interaction messages, Format, Each field, and mapping paragraph
- DD-8: Tool message
- UL-1: Conversation
- UL-2: Tool
- UL-4: Project
- UL-6: User source state
- UL-7: Buffer

## User story 3: Handle refusals and inspection errors

The Tool refuses undeclared operations, the harness refuses declared operations that would change User source state, and the Tool returns an error when inspection cannot be completed. The harness records each refusal or error in the canonical Org transcript without changing User source state. Exact refusal and error wording is deferred; checks assert only the required string fields.

Records:
- UC-25: Inspect a project read-only, Extensions 3a–3c
- BR-4: Undeclared operations are refused
- BR-5: User source state remains unchanged
- BR-6: read_code searches code and refuses undeclared operations
- BR-7: read_buffer reads Emacs buffers and refuses undeclared operations
- IO-12: Tool interaction messages, Sections reason and message
- IO-4: Canonical Org transcript encoding, Section tool-calls
- IO-14: Canonical transcript Tool call encoding
- IO-13: OpenAI-style raw API interaction messages, mapping paragraph
- UL-6: User source state
