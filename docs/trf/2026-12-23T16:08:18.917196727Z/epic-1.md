---
reviewed: false
---

# User stories

A record named with sections is reified by a user story in those sections only.

## User story 1: Start a Conversation and go on using Emacs while its model answers

The user runs one command in any buffer of the Project and gives the first message. Emacs does not wait for the model provider. The answer is appended to a canonical Org transcript that names the Project. Where no answer comes, or none within the time limit, no assistant message is appended. Where no model is set, or the user is in no Project, the user is told so and no transcript is made. Where the user cancels or gives an empty message, the transcript is deleted. A Conversation keeps the Session storage root it was opened with, and its requests go straight to the endpoint, whatever proxy Emacs or its environment names. While it awaits an answer, Emacs asks the user nothing of its own: where it would ask about the provider's connection, or cannot finish checking it, nothing is sent and the reason says so; what the user has settled in Emacs holds. Where the transcript cannot be written, the harness keeps what it lacks, and sends nothing more in that Conversation. A notice in the echo area says that the answer has come, that none does and why, or that the transcript cannot be written; and a reply there names a function that follows events and failed. Its first task, naming the Project in the transcript, is carried out at ec059d676a62f375188fb921ae4f6b8caf429c6e.

Records:
- UC-42: Inspect a project read-only, Main success scenario steps 1–3 but for the view, and Extensions 1a, 1c, and 2a
- UC-49: Get the model's answer in a Conversation, Main success scenario step 1 but for the Tools, step 4 but for the Snapshot and the view, Extensions 1a and 4b but for what the view shows, and Variation var 1
- BR-17: User source state changes only by a change the user approved, Example 2
- BR-39: Nothing goes to another machine without the user's agreement, Example 6
- BR-38: Session storage root is configurable through a defcustom
- BR-42: What the user settled in Emacs about secure connections holds for the harness
- BR-48: Emacs asks the user nothing of its own accord while a model answers, all but Examples 4 to 7
- BR-50: A Conversation goes on only once its transcript is whole, all but Examples 2 to 4 and what the view shows
- UI-36: The words that ask the user for a Conversation's first message
- UI-44: The reply where the model provider gives no answer, the reasons of cases 1 to 4, 7, and 8
- UI-45: The notice that a Conversation has its answer, or gets none, all but the clause on the selected window
- UI-46: The reply where a function that follows events fails
- UI-31: The command that starts a Conversation, but for the prefix argument
- UI-37: The reply where no model is set
- UI-34: The reply where there is no Project
- IO-15: Conversation export and provider-session references
- IO-16: Canonical Org transcript encoding
- IO-22: OpenAI-style raw API interaction messages, but for tools, tool_calls, and key
- IO-47: The events an Extension can follow, types started, answered, failed, and unwritten
- IO-45: Canonical transcript message encoding, Each field: role and content
- DD-20: Conversation status, waiting, running, and failed
- DD-17: Provider time limit defcustom
- ADR-5: Send provider requests asynchronously
- ADR-8: Extend the harness with ordinary Emacs Lisp, for the events
- ADR-14: Send provider requests with an HTTP client of the harness's own
- UL-11: User source state

## User story 2: Be asked before anything goes to another machine

Before a Conversation first sends a message to a model provider on another machine, the harness asks the user, and sends nothing where the user does not agree. The agreement is kept, so that the user is not asked again after restarting Emacs, and holds for that endpoint until the user withdraws it. It comes before the Tools, since they let a model read any Buffer.

Records:
- UC-49: Get the model's answer in a Conversation, Extension 1c but for what the view shows
- BR-39: Nothing goes to another machine without the user's agreement, all but Example 6 and what a further message does in Example 5
- UI-44: The reply where the model provider gives no answer, the reason of case 5
- UI-35: The question before a provider on another machine is used, first case
- IO-36: Where agreements to providers are kept
- DD-20: Conversation status, asking
- DD-18: Model provider, the one the endpoint and model defcustoms give

Questions for its batch:

- An AGENTS.md that is a symbolic link out of the Project is followed and sent, while BR-46: read_file reads Project files and refuses undeclared operations, Example 3, refuses such a link. Recommended: keep following it, since the user put it at the root to be sent.
- Is the user told, where the endpoint is not encrypted, that others on the network can read what is sent? UI-35: The question before a provider on another machine is used, says only that it is another machine. Recommended: yes, in a case of its own in that question.
- What happens where the user agrees, and the file of agreements cannot be written? IO-36: Where agreements to providers are kept, does not say. Recommended: the message is sent, since the user agreed; the agreement holds while Emacs runs; and a reply says that it is not kept, for which a record must give the words.

## User story 3: Have the model inspect the Project's files

The model searches the Project's code and reads its files as often as it needs before it answers, and every request and result is in the canonical Org transcript. Both Tools are declared with the function an Extension uses. An undeclared operation, and one that would change User source state, is refused; an inspection that fails or gives nothing in time, or a request that leaves out an argument, gets an error, and an operation ends once. A request with several faults is told of the first. The model reads any file in the Project's directory, and none outside it. Where a request or its result cannot be written to the transcript, the model is sent nothing more. The other requests of the same response are carried out, the model is sent what each gave, and it goes on. Every request of the Conversation goes to the provider it started with.

Records:
- UC-49: Get the model's answer in a Conversation, Main success scenario steps 1–3, the Tools, Extensions 2a, 2b, 3a, and 3b but for what the view shows, and Variation var 2
- BR-46: read_file reads Project files and refuses undeclared operations
- BR-15: Only enabled Tools are offered to a model
- BR-17: User source state changes only by a change the user approved, Example 1
- BR-36: The default provider answers unless the user chooses another, Example 4
- BR-48: Emacs asks the user nothing of its own accord while a model answers, Examples 5 and 7
- BR-44: A Tool's operation ends once, and in time, all but Example 3 and commands
- BR-49: A request to a Tool is checked whole before the user is asked, all but Examples 2 and 3
- BR-50: A Conversation goes on only once its transcript is whole, Example 4, but for what the view shows
- IO-40: The form that declares a Tool
- IO-44: Tool interaction messages
- IO-46: Arguments and results of the inspection Tools, read_code and read_file
- IO-22: OpenAI-style raw API interaction messages, tools and tool_calls
- IO-23: Canonical transcript Tool call encoding
- IO-47: The events an Extension can follow, types tool-requested and tool-returned
- IO-45: Canonical transcript message encoding, Each field: tool_calls
- DD-11: Tool effect
- DD-12: Tool message
- DD-19: Enabled Tools defcustom
- ADR-4: Run the agent loop in the harness
- ADR-8: Extend the harness with ordinary Emacs Lisp, for the Tools
- ADR-9: Build the harness's own features as Extensions, for the Tools

BR-4: Undeclared operations are refused, and BR-6: read_code searches code and refuses undeclared operations, stood before the change and are reified here first.

## User story 4: Have the model inspect the running Emacs

The model lists and reads Buffers, and describes commands, functions, variables, and keys, without calling or setting anything.

Records:
- UC-49: Get the model's answer in a Conversation, Main success scenario step 2, the running Emacs
- BR-11: list_buffers names Emacs buffers and refuses undeclared operations
- BR-13: describe_symbol describes commands, functions and variables and refuses undeclared operations
- BR-14: describe_key describes key bindings and refuses undeclared operations
- IO-46: Arguments and results of the inspection Tools, list_buffers, read_buffer, describe_symbol, and describe_key

BR-7: read_buffer reads Emacs buffers and refuses undeclared operations, stood before the change and is reified here first.

## User story 5: Choose a model provider from the list of providers

The user keeps several model providers, with a key for those that need one, asked for at each request. The default provider answers unless the user asks to choose, by a prefix argument, or no model is set. Where an entry of the list is out of its form, or two providers have one name, the harness names it and creates no transcript. Where a provider's key cannot be had, there is no answer and the reason says so.

Records:
- UC-49: Get the model's answer in a Conversation, Variation var 3
- UC-42: Inspect a project read-only, Extensions 1b and 1d, and Extension 1a where a provider is listed
- BR-36: The default provider answers unless the user chooses another, all but Example 4
- BR-48: Emacs asks the user nothing of its own accord while a model answers, Examples 4 and 6
- UI-39: The words that ask which model provider to use
- UI-31: The command that starts a Conversation, the prefix argument
- UI-37: The reply where no model is set, where a provider is listed
- UI-35: The question before a provider on another machine is used, for a listed provider
- UI-44: The reply where the model provider gives no answer, the reason of case 6
- UI-40: The reply where the list of providers has a bad entry
- IO-22: OpenAI-style raw API interaction messages, Each field: key, and the Authorization header
- IO-43: The form of an entry in the list of providers
- DD-18: Model provider
