---
reviewed: false
---

# Tasks

Task 1, Define configuration and the Session storage boundary, is carried out at revision 1de486d2f9e43f39c38402773a23d36848924976 and is not repeated.

## Task 2: Write the canonical Org transcript

Write one canonical Org transcript named `<session_id>.org` under the configured Session storage root, with the required title and four sections in order, without changing User source state.

Records:
- UC-21: Inspect a project read-only, Main success scenario step 1
- ADR-1: Use an Org-native canonical transcript, Decision
- ADR-2: Keep canonical transcripts outside the Project, Decision and Consequences
- IO-4: Canonical Org transcript encoding, Format and Each section
- IO-8: Canonical transcript filename, Format and Each field
- IO-9: Raw API session identifier generation, Format and Each field
- BR-5: User source state remains unchanged
- DD-4: Session storage root defcustom
- UL-1: Conversation
- UL-4: Project
- UL-6: User source state

## Task 3: Start an unauthenticated raw API Conversation

Start a Conversation through the configured raw API endpoint and model, generate its session_id with the recorded algorithm, decode the response, and record the model interaction in the canonical Org transcript without changing User source state.

Records:
- UC-21: Inspect a project read-only, Main success scenario step 1 and Variations var 1 and var 3
- IO-7: OpenAI-style raw API interaction messages, Format, Each field, writer paragraph, and mapping paragraph
- IO-8: Canonical transcript filename, Format and Each field
- IO-9: Raw API session identifier generation, Format and Each field
- IO-4: Canonical Org transcript encoding, Section messages
- BR-5: User source state remains unchanged
- BR-9: Raw API endpoint is configurable through a defcustom
- BR-10: Raw API model is configurable through a defcustom
- DD-6: Raw API endpoint defcustom
- DD-7: Raw API model defcustom
- ADR-3: Realize the harness in Emacs Lisp, Decision
- UL-1: Conversation
- UL-6: User source state
