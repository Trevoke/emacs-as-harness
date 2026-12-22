# Epics

## Epic 1: Reify read-only project inspection

Reify UC-18: Inspect a project read-only and its directly cited records. Lifecycle use cases UC-9, UC-10, and UC-11 are deferred. The first slice uses unauthenticated raw API servers only.

Records:
- UC-18: Inspect a project read-only
- BR-4: Undeclared operations are refused
- BR-5: User source state remains unchanged
- BR-6: read_code searches code and refuses undeclared operations
- BR-7: read_buffer reads Emacs buffers and refuses undeclared operations
- BR-8: Session storage root is configurable through a defcustom
- BR-9: Raw API endpoint is configurable through a defcustom
- BR-10: Raw API model is configurable through a defcustom
- IO-3: Tool interaction messages
- IO-4: Canonical Org transcript encoding
- IO-5: OpenAI-style raw API interaction messages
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
