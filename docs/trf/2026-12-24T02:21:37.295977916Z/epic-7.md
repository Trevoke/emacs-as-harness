---
reviewed: false
---

# User stories

This epic is TRF-95 (`docs/proposals/TRF-95.txt`). The small points come first: they are quick, and the citations are moved with them, so that streaming is written against the standing records.

ADR-5: Send provider requests asynchronously, ADR-14: Send provider requests with an HTTP client of the harness's own, ADR-15: Use what Emacs and its packages have before writing our own, and ADR-19: Show a Conversation as ordinary Emacs text, apart from the core, hold for all of it.

## User story 1: Read from a Tool's line what became of it

A lone line stays as it is instead of folding. The view says where there is no such Tool, where a file may have changed, and, after a resume and in a fork, what the user refused. The size of the context is asked for again where the provider first answered with an error.

Records:
- UI-153: The view of one Conversation, its words on folding, and cases 8 and 12 to 14
- IO-117: What an Extension can do with a Conversation, Each field: not-done
- IO-118: OpenAI-style raw API list of models, the paragraph on the writer
- BR-88: A provider's key goes to that provider alone, Example 5
- BR-89: read_buffer reads Emacs buffers and refuses undeclared operations
- BR-90: describe_symbol describes commands, functions and variables and refuses undeclared operations
- IO-119: Arguments and results of the inspection Tools, Each field: buffer and content

## User story 2: Read a model's message as it is written

The user sees the answer grow, can open the thinking, and goes on typing, reading, and answering elsewhere meanwhile. A message that is stopped or breaks off is kept and marked, and nothing in it is ever carried out.

Records:
- UC-101: Get the model's answer in a Conversation, Main success scenario step 1, and Extensions 1a, 1b, 1e, and 3d
- BR-87: A model's message counts only once it is whole
- BR-88: A provider's key goes to that provider alone
- UI-153: The view of one Conversation, "A message of the model is shown as it is written", and cases 8, 10, and 11
- UI-154: The reply where the model provider gives no answer, case 11
- SG-2: Colours of the view of a Conversation, the model's thinking
- IO-113: OpenAI-style raw API response in pieces
- IO-114: OpenAI-style raw API interaction messages, Each field: stream and reasoning_content
- IO-115: Canonical transcript message encoding, Each field: thinking and cut_off
- IO-116: The events an Extension can follow, writing
- IO-117: What an Extension can do with a Conversation, Each field: shown, thinking, and cut-off
- DD-26: Streaming defcustom
- DD-27: Provider time limit defcustom
