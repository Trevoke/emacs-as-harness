---
reviewed: false
---

# User stories

A record named with sections is reified by a user story in those sections only.

## User story 1: Start a Conversation and go on using Emacs while its model answers

The user runs one command in any buffer of the Project and gives the first message. Emacs does not wait for the model provider. The answer is appended to a canonical Org transcript that names the Project. Where no answer comes, no assistant message is appended. Where no model is set, the user is told so and no transcript is made. It changes the startup that user story 1 of the change before this one left, and brings up to date every place that cites a withdrawn record.

Records:
- UC-27: Inspect a project read-only, Main success scenario steps 1–3 but for the view, and Extension 1a
- UC-29: Get the model's answer in a Conversation, Main success scenario step 1 but for the Tools, step 4 but for the Snapshot and the view, Extension 1a but for what the view shows, and Variation var 1
- BR-17: User source state changes only by a change the user approved, Example 2
- UI-2: The command that starts a Conversation
- UI-3: The reply where no model is set
- IO-15: Conversation export and provider-session references
- IO-16: Canonical Org transcript encoding
- IO-22: OpenAI-style raw API interaction messages, but for tools, tool_calls, and key
- IO-24: The events an Extension can follow, types started, message, answered, and failed
- IO-26: Canonical transcript message encoding, Each field: role and content
- DD-16: Conversation status, waiting, running, and failed
- ADR-5: Send provider requests asynchronously
- ADR-8: Extend the harness with ordinary Emacs Lisp, for the events
- UL-11: User source state

## User story 2: Be asked before anything goes to another machine

Before a Conversation first sends a message to a model provider on another machine, the harness asks the user, and sends nothing where the user does not agree. It comes before the Tools, since they let a model read any Buffer.

Records:
- UC-29: Get the model's answer in a Conversation, Extension 1c
- BR-16: Nothing goes to another machine without the user's agreement
- UI-8: The question before a provider on another machine is used
- DD-13: Model provider, the one the endpoint and model defcustoms give
- DD-16: Conversation status, asking

## User story 3: Have the model inspect the Project's files

The model searches the Project's code and reads its files as often as it needs before it answers, and every request and result is in the canonical Org transcript. Both Tools are declared with the function an Extension uses. An undeclared operation is refused and the model goes on, an inspection that fails gives an error and the model goes on, and an operation that would change User source state is refused and ends the use case.

Records:
- UC-29: Get the model's answer in a Conversation, Main success scenario steps 1–3, the Tools, Extensions 2a, 2b, and 3a, and Variation var 2
- BR-12: read_file reads Project files and refuses undeclared operations
- BR-15: Only enabled Tools are offered to a model
- BR-17: User source state changes only by a change the user approved, Example 1
- IO-19: The form that declares a Tool
- IO-20: Tool interaction messages
- IO-21: Arguments and results of the inspection Tools, read_code and read_file
- IO-22: OpenAI-style raw API interaction messages, tools and tool_calls
- IO-23: Canonical transcript Tool call encoding
- IO-24: The events an Extension can follow, types tool-requested and tool-returned
- IO-26: Canonical transcript message encoding, Each field: tool_calls
- DD-11: Tool effect
- DD-12: Tool message
- ADR-4: Run the agent loop in the harness
- ADR-8: Extend the harness with ordinary Emacs Lisp, for the Tools
- ADR-9: Build the harness's own features as Extensions, for the Tools

BR-4: Undeclared operations are refused, and BR-6: read_code searches code and refuses undeclared operations, stood before the change and are reified here first.

## User story 4: Have the model inspect the running Emacs

The model lists and reads Buffers, and describes commands, functions, variables, and keys, without calling or setting anything.

Records:
- UC-29: Get the model's answer in a Conversation, Main success scenario step 2, the running Emacs
- BR-11: list_buffers names Emacs buffers and refuses undeclared operations
- BR-13: describe_symbol describes commands, functions and variables and refuses undeclared operations
- BR-14: describe_key describes key bindings and refuses undeclared operations
- IO-21: Arguments and results of the inspection Tools, list_buffers, read_buffer, describe_symbol, and describe_key

BR-7: read_buffer reads Emacs buffers and refuses undeclared operations, stood before the change and is reified here first.

## User story 5: Use a model provider from the list of providers

The user keeps several model providers, with a key for those that need one, and starts a Conversation with the one they choose.

Records:
- UC-29: Get the model's answer in a Conversation, Variation var 3
- DD-13: Model provider, the emacs-as-harness-providers defcustom and keyFunction
- IO-22: OpenAI-style raw API interaction messages, Each field: key, and the Authorization header
