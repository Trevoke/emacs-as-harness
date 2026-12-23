---
reviewed: false
---

# User stories

A record named with sections is reified by a user story in those sections only.

User story 1, starting a Conversation and going on using Emacs while its model answers, is carried out and reviewed: folder 2026-12-23T16:08:18.917196727Z.

User story 2, being asked before anything goes to another machine, is carried out and reviewed: folder 2026-12-23T16:25:17.118735585Z.

User story 3, having the model inspect the Project's files, is carried out and reviewed: folder 2026-12-23T20:56:31.471375944Z.

User story 4, having the model inspect the running Emacs, is carried out and reviewed: folder 2026-12-23T22:27:47.156442068Z.

## User story 3: Have the model inspect the Project's files

The model lists the Project's files, reads them, and searches its code as often as it needs before it answers, and every request and result is in the canonical Org transcript. The three Tools are declared with the function an Extension uses, and are enabled unless the user chooses others. An undeclared operation, and one that would change User source state, is refused; an inspection that fails or gives nothing in time, or a request that leaves out an argument, gets an error, and an operation ends once. A request with several faults is told of the first. The model reads any file in the Project's directory, and none outside it. Where a request or its result cannot be written to the transcript, the model is sent nothing more. The other requests of the same response are carried out, the model is sent what each gave, and it goes on. Every request of the Conversation goes to the provider it started with. A model that still requests Tools at the request limit is sent nothing more, and the user can stop a Conversation at any time, from any Buffer. Where the provider refuses a request, the user reads its own words for why. Where the harness itself fails, the Conversation ends, and the user is told the error.

Records:
- UC-55: Get the model's answer in a Conversation, Main success scenario steps 1–3, the Tools, Extensions 1a, the HTTP error, 1b but for its view and its line in the list, 2a, 2b, and 3a, and 3b, 3c and 3d but for what the view shows, and Variation var 2
- BR-46: read_file reads Project files and refuses undeclared operations
- BR-52: list_files names the Project's files and refuses undeclared operations
- BR-53: A model that keeps requesting Tools is stopped, all but Example 3
- BR-15: Only enabled Tools are offered to a model
- BR-17: User source state changes only by a change the user approved, Example 1
- BR-36: The default provider answers unless the user chooses another, Example 4
- BR-48: Emacs asks the user nothing of its own accord while a model answers, Examples 5 and 7
- BR-44: A Tool's operation ends once, and in time, all but Example 3 and commands
- BR-49: A request to a Tool is checked whole before the user is asked, all but Examples 2 and 3
- BR-50: A Conversation goes on only once its transcript is whole, Example 4, but for what the view shows
- UI-49: The command that stops a Conversation, but for its view and its line in the list
- UI-50: The words that ask which Conversation to stop
- UI-51: The reply once a Conversation is stopped
- UI-54: The reply where the model provider gives no answer, cases 2, 9 and 10
- UI-45: The notice that a Conversation has its answer, or gets none, case 1, at the request limit
- IO-40: The form that declares a Tool
- IO-51: Tool interaction messages, all but the words for an interrupted Tool call
- IO-52: Arguments and results of the inspection Tools, read_file, read_code, and list_files
- IO-22: OpenAI-style raw API interaction messages, tools and tool_calls
- IO-49: OpenAI-style raw API error response
- IO-23: Canonical transcript Tool call encoding
- IO-47: The events an Extension can follow, types tool-requested, tool-returned, and stopped
- IO-45: Canonical transcript message encoding, Each field: tool_calls
- DD-11: Tool effect
- DD-12: Tool message
- DD-19: Enabled Tools defcustom
- DD-20: Conversation status, once the user stopped it and at the request limit
- DD-21: Request limit defcustom
- ADR-4: Run the agent loop in the harness
- ADR-8: Extend the harness with ordinary Emacs Lisp, for the Tools
- ADR-15: Use what Emacs and its packages have before writing our own, for the Tools
- ADR-16: Build the harness's own features as Extensions, for the Tools

BR-4: Undeclared operations are refused, and BR-6: read_code searches code and refuses undeclared operations, stood before the change and are reified here first.

## User story 4: Have the model inspect the running Emacs

The model lists and reads Buffers, and describes commands, functions, variables, and keys, without calling or setting anything.

Records:
- UC-55: Get the model's answer in a Conversation, Main success scenario step 2, the running Emacs
- BR-55: read_buffer reads Emacs buffers and refuses undeclared operations
- BR-11: list_buffers names Emacs buffers and refuses undeclared operations
- BR-13: describe_symbol describes commands, functions and variables and refuses undeclared operations
- BR-14: describe_key describes key bindings and refuses undeclared operations
- IO-52: Arguments and results of the inspection Tools, list_buffers, read_buffer, describe_symbol, and describe_key
- ADR-15: Use what Emacs and its packages have before writing our own, for the Tools

To try before its tasks are planned: help-fns and help for describe_symbol and describe_key (describe-symbol, describe-function-1, describe-key, documentation, find-lisp-object-file-name), and whether they ask, show a window, or load a file; cl-print for a value that is long or circular; buffer-list for list_buffers.

## User story 5: Choose a model provider from the list of providers

The user keeps several model providers, with a key for those that need one, asked for at each request. The default provider answers unless the user asks to choose, by a prefix argument, or no model is set. Where an entry of the list is out of its form, or two providers have one name, the harness names it and creates no transcript. Where a provider's key cannot be had, there is no answer and the reason says so. The key goes to its provider, and nowhere else.

Records:
- UC-55: Get the model's answer in a Conversation, Variation var 3
- UC-51: Inspect a project read-only, Extensions 1b and 1d, and Extension 1a where a provider is listed
- BR-36: The default provider answers unless the user chooses another, all but Example 4
- BR-48: Emacs asks the user nothing of its own accord while a model answers, Examples 4 and 6
- BR-56: A provider's key goes to that provider alone
- UI-39: The words that ask which model provider to use
- UI-31: The command that starts a Conversation, the prefix argument
- UI-37: The reply where no model is set, where a provider is listed
- UI-47: The question before a provider on another machine is used, for a listed provider
- UI-54: The reply where the model provider gives no answer, the reason of case 6, and the key left out in cases 2 and 10
- UI-55: The reply where the list of providers has a bad entry
- IO-22: OpenAI-style raw API interaction messages, Each field: key, and the Authorization header
- IO-53: The form of an entry in the list of providers
- DD-18: Model provider
- ADR-15: Use what Emacs and its packages have before writing our own, for the list and the key

To try before its tasks are planned: auth-source for the key; the widget types of defcustom, and widget-apply with :match, for the form of the list; completing-read for the choice.
