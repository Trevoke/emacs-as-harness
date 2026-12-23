---
reviewed: a3813cd7e8b6932d6c6f8289378fbda2f268b278
---

# Tasks

Tasks 1 to 13 are carried out, and are not repeated here. The plans of tasks 1 and 3 are in the folder 2026-12-23T16:25:17.118735585Z; those of 2 and 4 to 8 in the folder 2026-12-23T17:13:41.913903093Z; and those of 9 to 13, with the revision each was carried out at, in the folder 2026-12-23T19:02:21.393420566Z. The findings of the user story's review are carried out at 598fdeb to 4e82900, d92ba13, and d623bbd.

As built, a file of the Project is listed by the innermost Git repository around it, through vc-git-command, or, where there is none, by a walk of Emacs's own; project.el does not give the files, as task 9 planned.

## Task 14: End a Conversation where the harness itself fails

Whatever fails in the harness as a Conversation starts or goes on ends it once, as failed, and the user is told the error. The places that cite UC-52, UI-52, and IO-44, which no longer stand, are brought up to date, and a check that guards nothing any more goes.

Records:
- UC-54: Get the model's answer in a Conversation, Extension 3d
- UI-53: The reply where the model provider gives no answer, case 10
- UI-45: The notice that a Conversation has its answer, or gets none, case 1
- UI-46: The reply where a function that follows events fails
- DD-20: Conversation status, failed
- BR-44: A Tool's operation ends once, and in time, Rule
- IO-51: Tool interaction messages
- IO-50: Arguments and results of the inspection Tools, the paragraph on files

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
- Where Git warns while it lists, as of a folder it cannot read, its warning runs into the first path, and that one file is not listed or searched.
- Where Git fails, the error names the command and its status, not what Git says.
- Git before 2.31 does not know the variables that turn core.fsmonitor off, and runs the program it names; settings the user gives Git in the same variables do not hold for the listing.
- Emacs waits while the files are listed: about half a second for 33,600. C-g ends the Tool with an error.
- In a UTF-8 locale GNU grep passes over the lines of a file that are not UTF-8, as in one in Latin-1, and gives the others; in the locale C it gives them all.
- Where the program named grep is ugrep, it passes over a file that is not UTF-8 whole, and gives the files in another order.
- A file changed into a named pipe between the listing and the search holds grep up until the user stops the Conversation, or the time limit ends it.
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
- In a Project of another version control system, a directory whose .git Git does not take for a repository, as where its HEAD is missing or cannot be read, is none to the harness either: its files are listed, those its .gitignore names among them. A .git that is a file, and names no repository, makes the Tool fail.
- In a search, `^` does not match after the byte order mark a file begins with.
- Where a Git repository around a Project of another version control system ignores the whole of the Project, its Tools list and search nothing in it.
- Where telling the user of the harness's own error fails too, Emacs tells that error in its own way; the Conversation has ended all the same.
- An error of the harness's own in what opens a Tool's question, or while a connection is being opened, is told as the Tool's error, or as a provider that cannot be reached.
- The review of the last fixes, f80caf0 to a3813cd, was the foreman's own reading and a run of every test: the record keeper asked for no further search for ways round Git's ignore rules.
- An error of the harness whose message is blank is told of as "error in the harness: nil".
