---
reviewed: false
---

# Tasks

After task 6 the user can ask about their Project and have the model read its files. Until then no Tool is offered to a model, and Conversations go on as before.

Task 1, declaring a Tool, is carried out at 5f6ac69, and task 3, carrying out one request to a Tool, at c917fb7; their plans are in the folder 2026-12-23T16:25:17.118735585Z, and they are not repeated. Task 2 is carried out at 9630a07, task 4 at 0fabe24, task 5 at d92992c, task 6 at efe8d4a, task 7 at 59a5f9e, and task 8 at 3a8496a.

## Task 2: Read a file of the Project

read_file gives the text of a file in the Project's directory, or of the lines asked for, and an error for anything outside it, whatever link or path leads there. Where the text is longer than the record allows, the model is told how many lines there are. It is declared in a file of its own, loaded with the harness, with what an Extension can use and nothing else. Every Tool declared there is enabled by default, this one and those of later tasks.

Records:
- BR-46: read_file reads Project files and refuses undeclared operations
- DD-19: Enabled Tools defcustom, its default
- IO-48: Arguments and results of the inspection Tools, read_file
- ADR-9: Build the harness's own features as Extensions, for the Tools
- BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule

## Task 4: Write a request and its result to the transcript

An assistant message is written with the Tool calls it holds, and each request, result, error, and refusal is an entry of the Tool calls section. Each is told of once it is written; where one cannot be, it is kept, and the caller is told not to go on. The messages a later request repeats can be rebuilt from the file.

Records:
- IO-45: Canonical transcript message encoding, Each field: tool_calls
- IO-23: Canonical transcript Tool call encoding
- IO-44: Tool interaction messages, the paragraph on the writer
- IO-47: The events an Extension can follow, Each field: operation
- BR-50: A Conversation goes on only once its transcript is whole, Rule, for a request and what ended it

## Task 5: Stop a Conversation

A command, run from any Buffer, stops the running Conversation, and asks which where several run. What arrives for it later is not used, and the Conversation waits for the user. It comes before the Tools are offered, so that no loop runs that the user cannot stop.

To look at in its plan: a Conversation stopped while the harness asks about its provider, or before its connection is open; one that is answered while the user chooses; two whose first messages are the same.

Records:
- UC-52: Get the model's answer in a Conversation, Extension 1b but for its view and its line in the list
- UI-49: The command that stops a Conversation, but for its view and its line in the list
- UI-50: The words that ask which Conversation to stop
- UI-51: The reply once a Conversation is stopped
- DD-20: Conversation status, waiting
- IO-47: The events an Extension can follow, type stopped

## Task 6: Go on until the model answers

The enabled Tools are offered with each request. The requests of a response are carried out one after another, each once it is in the transcript, and what they gave is sent, until the model answers. The endpoint and the model stay those the Conversation started with. A response that asks for a Tool out of its form is an unreadable answer. Until task 7 only the user stops a model that goes on requesting Tools. An end-to-end test has the real server's model read a file.

To look at in its plan: a Conversation the user stops while a Tool works, whose result is then not used and whose model is sent nothing more, for which epic-1-story-3-task-5.md says what to call; the body of a request, which is to be made with json-serialize, since json-encode writes null, false, and an empty object of a Tool call as other values, and took 0.4 seconds and more for 5 MB; a null content is then :null; the objects of a response read as hash tables, so that a Tool call goes back as it came.

Records:
- UC-52: Get the model's answer in a Conversation, Main success scenario steps 1–3, the Tools, Extensions 2a, 2b, and 3a, and 3b but for what the view shows, and Variation var 2
- IO-22: OpenAI-style raw API interaction messages, tools and tool_calls
- IO-47: The events an Extension can follow, types tool-requested and tool-returned
- BR-15: Only enabled Tools are offered to a model, Example 1
- BR-36: The default provider answers unless the user chooses another, Example 4
- BR-50: A Conversation goes on only once its transcript is whole, Example 4, but for what the view shows
- ADR-4: Run the agent loop in the harness

## Task 7: Stop a model at the request limit

Where the last request the limit allows still brings requests to Tools, those are carried out and written, nothing more is sent, and there is no answer.

Records:
- BR-53: A model that keeps requesting Tools is stopped, all but Example 3, which needs a further message
- DD-21: Request limit defcustom
- UC-52: Get the model's answer in a Conversation, Extension 3c but for what the view shows
- UI-52: The reply where the model provider gives no answer, case 9
- UI-45: The notice that a Conversation has its answer, or gets none, case 1

## Task 8: Search the Project's code

read_code searches the text files Git does not ignore, a little at a time, so that Emacs answers the user's keys in between.

To look at in its plan: a file name with a line break; a Project that Git does not keep; a program the Project's own Git configuration names, such as core.fsmonitor, which is not to run; a regular expression that is out of its form, or takes very long on one line; links, as in task 2; what is cut at the length the record gives, at which the search ends.

Records:
- BR-6: read_code searches code and refuses undeclared operations
- IO-48: Arguments and results of the inspection Tools, read_code
- DD-19: Enabled Tools defcustom, its default
- ADR-5: Send provider requests asynchronously, Consequences

## Task 9: List the Project's files

list_files gives the paths of the files read_code can search, and of those that are not text too, of the whole Project or of one folder.

To look at in its plan: a folder outside the Project, or behind a link, as in task 2; a file name with a line break; what is cut at the length the record gives.

Records:
- BR-52: list_files names the Project's files and refuses undeclared operations
- IO-48: Arguments and results of the inspection Tools, list_files
- DD-19: Enabled Tools defcustom, its default

## Task 10: Tell the user what the provider says is wrong

Where an HTTP error response says in its form what is wrong, the reason goes on with the first line of it that is not blank, cut to 200 characters.

To look at in its plan: a body that is not JSON or out of the form, and one that is not UTF-8, for which the reason is the status code alone; control characters in the line shown.

Records:
- UI-52: The reply where the model provider gives no answer, case 2
- IO-49: OpenAI-style raw API error response
- UC-52: Get the model's answer in a Conversation, Extension 1a, the HTTP error

## Task 11: End a Tool that gives nothing in time

A Tool that gives neither a result nor an error within the time limit has given an error, and the Conversation goes on. Unloading the harness ends the wait too, and what a Tool gave that is not yet passed on.

Records:
- BR-44: A Tool's operation ends once, and in time, Example 2

## Task 12: Let a Tool ask the user

While the function of an Extension's Tool asks in the minibuffer, the Conversation is asking and the time does not count; where the user cancels, the model is given an error.

Records:
- BR-48: Emacs asks the user nothing of its own accord while a model answers, Examples 5 and 7
- BR-44: A Tool's operation ends once, and in time, Example 4
- DD-20: Conversation status, asking

## Questions for the user story's batch

1. What is a model told of a Tool call that has no result? A Conversation can be stopped while a Tool works, Emacs can end, or a request may not have been written. The transcript shows which calls those are, but IO-22: OpenAI-style raw API interaction messages, Request mapping, wants a role:tool message for each call before the user's next message, and no record gives its words. Servers may refuse the request without it, and the Conversation could then not go on. Recommended: before the next message is written, each such call gets an error, "no result: the Conversation was interrupted", in the transcript as any other, and IO-44: Tool interaction messages, Each field: message, gives those words. No operation is carried out late. Before epic 2, where a further message can be sent.

## Known gaps until later work

- Until epic 2, what the model requests and what it says beside a request are seen only in the transcript.

## Rare cases, for the user story's review or its questions

- A link changed between the check and the reading, and changed back before the second check, is followed. Nothing a model can do changes a link before epic 4, whose Confined commands can run at the same time.
- A hard link in the Project to a file outside it is a file of the Project.
- An Extension's Tool that never returns stops Emacs until C-g.
- The user withdraws an agreement while the model works: the question comes at the next request, wherever the user is; where they are in the minibuffer it cannot be asked, and there is no answer.
- A Project on another machine, by TRAMP: its Tools give an error, since reading there can stop Emacs or ask for a password.
- A file of hundreds of megabytes keeps Emacs busy while read_file counts its lines: some 3 seconds for 256 MB of plain text, more where most of it is not ASCII. C-g ends the Tool with an error.
- A line of more than 100,000 characters cannot be read with read_file.
- The harness loaded by its file name, from a directory that is not in load-path, gives an error, since it does not find emacs-as-harness-tools.el.
- The whole transcript is written each time, so a Conversation that has read very much holds Emacs up for a moment at each write: with 50 results of 100,000 characters, 0.2 seconds for a Tool call's three writes together, and 0.75 where the text is Chinese.
- A Conversation stopped while the harness asks about its provider leaves the question open. Nothing is sent, whatever the user answers; a yes is still kept as an agreement.
- Stopping closes the connection. Whether the provider then stops working, and charging, is the provider's affair.
- A completion package that chooses the first name at RET, such as fido-mode, may stop the newest Conversation where the user typed nothing.
- A server that leaves out the content of a response with Tool calls, where IO-22 has null, gives an unreadable answer.
- A request dropped while its connection is still opening leaves that connection to delete itself once it opens or fails, since deleting it then can hang Emacs (HTTP clients for Emacs, Deleting a connection that is still opening can hang Emacs). An encrypted one whose handshake fails stays in the list of processes as failed, and one whose server stays silent stays there as connecting; neither carries anything. Where the harness is unloaded meanwhile, Emacs may ask the user about such a connection's certificate.
- The files of a submodule, or of another repository inside the Project, are not listed or searched, since Git gives only their directory; read_file reads them.
- A path with a line break takes two lines in what read_code and list_files give.
- Emacs started with GIT_DIR or the like in its environment has Git list by another repository's rules.
- One line that a regular expression takes very long on stops Emacs until C-g, which ends the search with an error.
- In a Project under another version control system than Git, that system's own folder, such as .hg, is listed and searched too; the listing is not done in parts, so Emacs waits for it; and a folder that cannot be read makes the Tool fail.
