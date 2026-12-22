---
reviewed: false
---

# Tasks

## Task 1: Define configuration and the Session storage boundary

Define the three standard Emacs `defcustom` variables for Session storage root, raw API endpoint, and raw API model, with their recorded types and defaults, and keep the Session storage root outside the Project without changing User source state.

Records:
- ADR-3: Realize the harness in Emacs Lisp, Decision
- ADR-2: Keep canonical transcripts outside the Project, Decision and Consequences
- BR-5: User source state remains unchanged
- BR-8: Session storage root is configurable through a defcustom
- BR-9: Raw API endpoint is configurable through a defcustom
- BR-10: Raw API model is configurable through a defcustom
- DD-4: Session storage root defcustom
- DD-6: Raw API endpoint defcustom
- DD-7: Raw API model defcustom
- UL-6: User source state

## Task 2: Write the canonical Org transcript

Create the Conversation's canonical Org transcript under the configured Session storage root with the required title and four sections, preserving User source state.

Records:
- UC-18: Inspect a project read-only, Main success scenario step 1
- ADR-1: Use an Org-native canonical transcript, Decision
- ADR-2: Keep canonical transcripts outside the Project, Decision and Consequences
- IO-4: Canonical Org transcript encoding, Format and Each section
- BR-5: User source state remains unchanged
- DD-4: Session storage root defcustom
- UL-1: Conversation
- UL-4: Project
- UL-6: User source state

## Task 3: Start an unauthenticated raw API Conversation

Start a Conversation through the configured raw API endpoint and model, decode the response, generate the harness session_id, and record the model interaction in the canonical Org transcript without changing User source state.

Records:
- UC-18: Inspect a project read-only, Main success scenario step 1 and Variations var 1 and var 3
- IO-5: OpenAI-style raw API interaction messages, Format, Each field, and writer paragraph
- IO-4: Canonical Org transcript encoding, Section messages
- BR-5: User source state remains unchanged
- BR-9: Raw API endpoint is configurable through a defcustom
- BR-10: Raw API model is configurable through a defcustom
- DD-6: Raw API endpoint defcustom
- DD-7: Raw API model defcustom
- ADR-3: Realize the harness in Emacs Lisp, Decision
- UL-1: Conversation
- UL-6: User source state
