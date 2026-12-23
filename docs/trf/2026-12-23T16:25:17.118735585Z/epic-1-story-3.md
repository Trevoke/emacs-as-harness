---
reviewed: false
---

# Tasks

After task 5 the user can ask about their Project and have the model read its files. Until then no Tool is offered to a model, and Conversations go on as before.

Task 1, declaring a Tool, is carried out at 5f6ac69 and is not repeated. Task 3 does not rest on task 2, which waits for question 1.

## Task 2: Read a file of the Project

read_file gives the text of a file in the Project's directory, or of the lines asked for, and an error for anything outside it, whatever link or path leads there. By default it is among the Tools a model is offered. It is declared in a file of its own, with what an Extension can use and nothing else, and that file is loaded with the harness.

To look at in its plan: the check is made on the path with every link followed, before the reading and again after it, before the text is given; `..`, `~`, an absolute path, and a TRAMP path; a FIFO, a device, or a directory, which is never opened; a compressed or encrypted file, for which Emacs would run a program or ask for a passphrase; the file is not visited, so that no mode, hook, or local variable of the Project's runs. Question 1 is to be answered first.

Records:
- BR-46: read_file reads Project files and refuses undeclared operations
- DD-19: Enabled Tools defcustom, its default
- IO-46: Arguments and results of the inspection Tools, read_file
- ADR-9: Build the harness's own features as Extensions, for the Tools
- BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule

## Task 3: Carry out one request to a Tool

The harness checks a request, tells the first fault, and otherwise calls the Tool's function and takes its first result or error. A Tool that signals an error, or is quit with C-g, has given an error.

Records:
- IO-44: Tool interaction messages
- DD-12: Tool message
- DD-19: Enabled Tools defcustom
- BR-4: Undeclared operations are refused
- BR-15: Only enabled Tools are offered to a model, Example 2
- BR-17: User source state changes only by a change the user approved, Example 1
- BR-49: A request to a Tool is checked whole before the user is asked, all but Examples 2 and 3
- BR-44: A Tool's operation ends once, and in time, Example 1
- BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
- IO-40: The form that declares a Tool, Each field: function, and the paragraph on a string argument
- UC-50: Get the model's answer in a Conversation, Extensions 2a, 2b, and 3a, what the model is told

## Task 4: Write a request and its result to the transcript

An assistant message is written with the Tool calls it holds, and each request, result, error, and refusal is an entry of the Tool calls section.

Records:
- IO-45: Canonical transcript message encoding, Each field: tool_calls
- IO-23: Canonical transcript Tool call encoding

## Task 5: Go on until the model answers

The enabled Tools are offered with each request. The requests of a response are carried out one after another, each once it is in the transcript, and what they gave is sent, until the model answers. The endpoint and the model stay those the Conversation started with. A response that asks for a Tool out of its form is an unreadable answer. An end-to-end test has the real server's model read a file. Question 2 is to be answered first.

Records:
- UC-50: Get the model's answer in a Conversation, Main success scenario steps 1–3, the Tools, Extensions 2a, 2b, 3a, and 3b but for what the view shows, and Variation var 2
- IO-22: OpenAI-style raw API interaction messages, tools and tool_calls
- IO-47: The events an Extension can follow, types tool-requested and tool-returned
- BR-15: Only enabled Tools are offered to a model, Example 1
- BR-36: The default provider answers unless the user chooses another, Example 4
- BR-50: A Conversation goes on only once its transcript is whole, Example 4, but for what the view shows
- ADR-4: Run the agent loop in the harness

## Task 6: End a Tool that gives nothing in time

A Tool that gives neither a result nor an error within the time limit has given an error, and the Conversation goes on. Unloading the harness ends the wait too, and what a Tool gave that is not yet passed on.

Records:
- BR-44: A Tool's operation ends once, and in time, Example 2

## Task 7: Search the Project's code

read_code searches the text files Git does not ignore, a little at a time, so that Emacs answers the user's keys in between.

To look at in its plan: a file name with a line break; a Project that Git does not keep; a program the Project's own Git configuration names, such as core.fsmonitor, which is not to run; a regular expression that is out of its form, or takes very long on one line; links, as in task 2.

Records:
- BR-6: read_code searches code and refuses undeclared operations
- IO-46: Arguments and results of the inspection Tools, read_code
- ADR-5: Send provider requests asynchronously, Consequences

## Task 8: Let a Tool ask the user

While the function of an Extension's Tool asks in the minibuffer, the Conversation is asking and the time does not count; where the user cancels, the model is given an error.

Records:
- BR-48: Emacs asks the user nothing of its own accord while a model answers, Examples 5 and 7
- BR-44: A Tool's operation ends once, and in time, Example 4
- DD-20: Conversation status, asking

## Questions for the user story's batch

1. How much may a Tool give at once? IO-46: Arguments and results of the inspection Tools, reads "the whole file" and one line for each match, without a limit. Asked which files a Project has, the real server's model searched for ".", which gives every line of every file: all of it would be sent, and kept in the transcript. Recommended: at most 100,000 characters; read_code gives the matches that fit and says in a last line that there are more; read_file gives an error that names the number of lines, so that the model asks for some of them. Before task 2.
2. When does a model that goes on asking for Tools stop? ADR-4: Run the agent loop in the harness, has the harness stop a loop the user no longer wants, but UI-7: The command that stops a Conversation, comes with the views of epic 2, and C-g stops nothing. A model that reads the same file for ever costs the user money until Emacs ends. Recommended: the command that stops the user's Conversations comes in this story, usable from any Buffer; and a defcustom, 50 by default, limits the requests for one message, after which there is no answer, with a reason of its own in UI-44: The reply where the model provider gives no answer. Before task 5.
3. Is there a Tool that lists the Project's files? No record gives one, and a model finds a file's name only by searching the text of all of them. Recommended: list_files, which gives the paths read_code would search, one to a line, under the same limit.
4. Is the user told what the provider says is wrong? UI-44, case 2, gives only "HTTP 400". A model that cannot use Tools is answered so by some servers, and then no Conversation gets an answer until the user sets emacs-as-harness-enabled-tools to nil. Recommended: the reason goes on with the first line of the provider's own error message, where it sends one, cut to 200 characters.

## Known gaps until later work

- Until epic 2, what the model requests and what it says beside a request are seen only in the transcript.

## Rare cases, for the user story's review or its questions

- A link changed between the check and the reading, and changed back before the second check, is followed. Nothing a model can do changes a link before epic 4, whose Confined commands can run at the same time.
- A hard link in the Project to a file outside it is a file of the Project.
- A regular expression that takes very long on one line, or an Extension's Tool that never returns, stops Emacs until C-g.
- The user withdraws an agreement while the model works: the question comes at the next request, wherever the user is; where they are in the minibuffer it cannot be asked, and there is no answer.
- A Project on another machine, by TRAMP: its Tools give an error, since reading there can stop Emacs or ask for a password.
