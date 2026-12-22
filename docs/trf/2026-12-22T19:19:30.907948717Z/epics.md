# Epics

## Epic 1: Reify read-only project inspection

Task 1 of user story 1 is carried out at revision 8d55184b0b8946ec5c52073ee50213658c55ca8c, and task 2 at revision 99af095013a8ff565465e3b2fce217db64689350; neither is repeated. Remaining work is task 3 of user story 1, followed by user stories 2 and 3. Lifecycle use cases UC-9, UC-10, and UC-11 remain deferred. The first slice uses unauthenticated raw API servers only. Exact refusal and error wording is deferred to user story 3; its checks assert only the required string fields.

Records:
- UC-23: Inspect a project read-only
- BR-4: Undeclared operations are refused
- BR-5: User source state remains unchanged
- BR-6: read_code searches code and refuses undeclared operations
- BR-7: read_buffer reads Emacs buffers and refuses undeclared operations
- BR-8: Session storage root is configurable through a defcustom
- BR-9: Raw API endpoint is configurable through a defcustom
- BR-10: Raw API model is configurable through a defcustom
- IO-3: Tool interaction messages
- IO-4: Canonical Org transcript encoding
- IO-7: OpenAI-style raw API interaction messages
- IO-8: Canonical transcript filename
- IO-9: Raw API session identifier generation
- IO-10: Canonical transcript message encoding
- DD-4: Session storage root defcustom
- DD-5: Tool message
- DD-6: Raw API endpoint defcustom
- DD-7: Raw API model defcustom
- ADR-1: Use an Org-native canonical transcript
- ADR-2: Keep canonical transcripts outside the Project
- ADR-3: Realize the harness in Emacs Lisp
- UL-1: Conversation
- UL-2: Tool
- UL-4: Project
- UL-6: User source state
- UL-7: Buffer
