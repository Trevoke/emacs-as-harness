---
reviewed: false
---

# Tasks

Task 1, declaring a Tool, is carried out at 5f6ac69, and task 3, carrying out one request to a Tool, at c917fb7; their plans are in the folder 2026-12-23T16:25:17.118735585Z. The plans of these are in the folder 2026-12-23T17:13:41.913903093Z: task 2, reading a file, carried out at 9630a07; task 4, writing a request and its result, at 0fabe24; task 5, stopping a Conversation, at d53ff07; task 6, going on until the model answers, at efe8d4a; task 7, the request limit, at 59a5f9e; and task 8, searching the Project's code, at 076054b. None is repeated here. Of the tasks below, task 9 is carried out at 468785d, task 10 at 3ebbb0c, task 11 at 30db196, and task 12 at 5851579.

## Task 9: List the Project's files

list_files gives the paths of the files Git does not ignore, of the whole Project or of one folder. read_code gets its files the same way, from project.el, which comes with Emacs. The places that cite ADR-9 and IO-48, which no longer stand, are brought up to date, but for five on read_code's query, which task 10 replaces.

Records:
- BR-52: list_files names the Project's files and refuses undeclared operations
- IO-50: Arguments and results of the inspection Tools, list_files, and the paragraph on files
- DD-19: Enabled Tools defcustom, its default
- ADR-15: Use what Emacs and its packages have before writing our own, for the listing
- ADR-16: Build the harness's own features as Extensions, for the Tools

## Task 10: Search the Project's code with grep

read_code searches the same files with grep, which runs beside Emacs, in the whole Project or in one folder. Its query is an extended regular expression.

Records:
- BR-6: read_code searches code and refuses undeclared operations
- IO-50: Arguments and results of the inspection Tools, read_code
- BR-44: A Tool's operation ends once, and in time, Rule
- ADR-5: Send provider requests asynchronously, Consequences
- ADR-15: Use what Emacs and its packages have before writing our own, for the search

## Task 11: Tell the user what the provider says is wrong

Where an HTTP error response says in its form what is wrong, the reason goes on with the first line of it that is not blank, cut to 200 characters.

To look at in its plan: a body that is not JSON or out of the form, and one that is not UTF-8, for which the reason is the status code alone; control characters in the line shown.

Records:
- UI-52: The reply where the model provider gives no answer, case 2
- IO-49: OpenAI-style raw API error response
- UC-52: Get the model's answer in a Conversation, Extension 1a, the HTTP error

## Task 12: End a Tool that gives nothing in time

A Tool that gives neither a result nor an error within the time limit has given an error, and the Conversation goes on. Unloading the harness ends the wait too, and what a Tool gave that is not yet passed on.

Records:
- BR-44: A Tool's operation ends once, and in time, Rule and Example 2
- IO-44: Tool interaction messages, Each field: message
- DD-17: Provider time limit defcustom
- UC-52: Get the model's answer in a Conversation, Extensions 1b and 3a, for the time limit
- ADR-15: Use what Emacs and its packages have before writing our own

## Task 13: Let a Tool ask the user

While the function of an Extension's Tool asks in the minibuffer, the Conversation is asking and the time does not count; where the user cancels, the model is given an error.

To look at in its plan: with-timeout-suspend, which stops the clock of with-timeout, and the timer of task 12, which it does not stop; until then the time limit ends a question a Tool asks.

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
- An Extension's Tool that keeps Emacs busy without waiting, as in a loop or in call-process, stops Emacs until C-g, also after the time limit.
- Where a Tool waits before it returns, and a second Conversation's Tool is called inside that wait, the end of the first one's time ends the second's function too, which then gave no result.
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
- The files of a repository inside the Project that is no submodule of it are not listed or searched, since Git gives only its directory; read_file reads them.
- Where Git warns while it lists, as of a folder it cannot read, its warning runs into the first path, and that one file is not listed or searched.
- Where Git fails, the error names the command and its status, not what Git says.
- A .gitmodules that names the Project's own directory makes the listing fail after many runs of Git.
- Git before 2.31 does not know the variables that turn core.fsmonitor off, and runs the program it names; settings the user gives Git in the same variables do not hold for the listing.
- Emacs waits while the files are listed: about half a second for 33,600. C-g ends the Tool with an error.
- A file whose first null character comes late is searched up to it, since grep takes it for text until then.
- In a UTF-8 locale GNU grep passes over the lines of a file that are not UTF-8, as in one in Latin-1, and gives the others; in the locale C it gives them all.
- Where the program named grep is ugrep, it passes over a file that is not UTF-8 whole, and gives the files in another order.
- A file changed into a named pipe between the listing and the search holds grep up until the user stops the Conversation, or the time limit of task 12 ends it.
- A grep that fails halfway, as for want of memory, is not told from one that found nothing more.
- A path with a line break takes two lines in what read_code and list_files give.
- Emacs started with GIT_INDEX_FILE or the like in its environment has Git list by another repository's rules.
- In a Project under another version control system than Git, that system's own folder, such as .hg, is listed and searched too, and a folder that cannot be read makes the Tool fail.
- A provider that sends an error status and then neither ends the body nor closes the connection keeps the Conversation running until the time limit; the user is then told the status.
- Control characters in a provider's message are shown as Emacs shows them in the echo area, such as ^[.
- Unloading the harness while read_code searches leaves its grep running until it ends by itself; what it finds is given to no one.
- Where the user is in a minibuffer of their own as a Tool asks, Emacs refuses the question unless enable-recursive-minibuffers is set, and the Tool has failed.
- A question a Tool asks once its function has returned, as from a timer, counts toward the time limit and leaves the status running.
- A question another package's timer or process asks while a Tool's function waits counts as that Tool's.
- A Tool that reads a key without the minibuffer, as with read-char, is not seen to ask, and its time counts.
- In a Project of another version control system, a directory whose .git holds no HEAD is no repository to Git, nor to the harness: its files are listed, those its .gitignore names among them.
- In a search, `^` does not match after the byte order mark a file begins with.
- Where a Git repository around a Project of another version control system ignores the whole of the Project, its Tools list and search nothing in it.
