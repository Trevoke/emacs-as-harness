---
reviewed: false
---

# User stories

## User story 1: Start an unauthenticated raw API Conversation and canonical transcript

The user starts a Conversation with an unauthenticated OpenAI-style raw API provider for a Project, using the configured model and endpoint, and the harness creates its canonical Org transcript in the configured Session storage root without changing User source state.

Records:
- UC-18: Inspect a project read-only, Main success scenario step 1 and Variations var 1 and var 3
- ADR-1: Use an Org-native canonical transcript, Decision
- IO-4: Canonical Org transcript encoding, Format and Each section
- IO-5: OpenAI-style raw API interaction messages, Format, Each field, and writer paragraph
- BR-5: User source state remains unchanged
- BR-8: Session storage root is configurable through a defcustom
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

The harness provides read_code and read_buffer with exactly their declared operations; the Conversation's model requests a read-only Tool through the harness; the Tool returns inspection results, which the harness records in the canonical Org transcript and returns to the Conversation.

Records:
- UC-18: Inspect a project read-only, Main success scenario steps 2–4
- BR-5: User source state remains unchanged
- BR-6: read_code searches code and refuses undeclared operations
- BR-7: read_buffer reads Emacs buffers and refuses undeclared operations
- IO-3: Tool interaction messages
- IO-4: Canonical Org transcript encoding, Section tool-calls
- DD-5: Tool message
- UL-1: Conversation
- UL-2: Tool
- UL-4: Project
- UL-6: User source state
- UL-7: Buffer

## User story 3: Handle refusals and inspection errors

The Tool refuses undeclared operations, the harness refuses declared operations that would change User source state, and the Tool returns an error when inspection cannot be completed. The harness records each refusal or error in the canonical Org transcript without changing User source state.

Records:
- UC-18: Inspect a project read-only, Extensions 3a–3c
- BR-4: Undeclared operations are refused
- BR-5: User source state remains unchanged
- BR-6: read_code searches code and refuses undeclared operations
- BR-7: read_buffer reads Emacs buffers and refuses undeclared operations
- IO-3: Tool interaction messages
- IO-4: Canonical Org transcript encoding, Section tool-calls
- UL-6: User source state
