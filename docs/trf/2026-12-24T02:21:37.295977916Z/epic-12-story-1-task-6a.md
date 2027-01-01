---
carried-out: a545de3 fa397b6
---

The first acceptance test: a Conversation from its first message to its merge, with a real model, Git, Worktrees, and bubblewrap, in test/acceptance.el. It is the second half of task 6 of epic-12.md, and begins once epic-12-story-1-task-6.md is carried out.

## What was looked at first

epic-12.md, "The acceptance tests", whose seven steps these are, and "What is given up", which says what each is to hold; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision.

A trial wrote the whole test, about 230 lines, on a copy of 2342204, and ran it with the real model:

- It passed 12 times of 12 once written, in 12 to 17 seconds. The model takes about 4 of them in step 1 and 2 to 4 in step 4. It did all that was asked at the first message each time.
- Nine breaks of the harness each failed it, at the step meant: the table in step 9.
- With run_command taken from the model, it asked three times and failed after 17 seconds, naming the command not run.

What the trial taught, and the steps use:

- A write into a folder below /tmp succeeds inside, in the command's own /tmp, and reaches nothing. What a command wrote is looked for from outside, and its own word is not taken.
- `setsid` is not on every PATH. Python, which the task asks for, starts a session of its own and opens a connection.
- A filter with `required` needs a smudge too, or no Worktree can be made.

## How a real model is made sure of

- *Do* look at what was done: the results of Tools in the transcript, and the files of the Worktree. *Do not* look at the words of an answer.
- The first message asks for all three things, in order, naming the Tools. Once the answer is there, the test looks for the first thing not done, and sends one message that asks for that alone. It sends three messages in all, and waits 120 seconds for each. Then the step fails, with what was missing and the results there were.
- Where the Conversation ends as `failed`, the model is not asked again: the test fails at once with the reason the harness gives.
- Only read_file, edit_file, and run_command are enabled (**DD-19: Enabled Tools defcustom**). None of these asks the user anything, and the model can change the Worktree alone.
- `yes-or-no-p` is stood in for. It agrees to the one question about another machine (**BR-51: Nothing goes to another machine without the user's agreement**, Example 2; **UI-165: The question before a provider on another machine is used**), and any other question but those of step 8 fails the test.
- What the model did besides, as a file it made, fails nothing: later steps compare with the files as they were at that answer, not with a list written beforehand.

## Steps

One commit for steps 1 to 9. The test is one `deftest`, with a function for each step that is more than a few lines. Each step says its number and name, with the seconds passed, as it begins; each assertion has words that begin with that number. So a failure tells its step, and so does a run that is ended.

1. The repository, in a folder of the test's own.
   - Git runs in this repository and its Worktrees alone; the user's name for its commits stands in its own settings. The settings also hold a made-up token in a remote's address, a clean filter that is a script of the Project, `sh up.sh`, for `*.up`, and a command for each of the events of a hook. .git/hooks has a script for each of the same events. All of the hooks write beside the Project.
   - One commit by the test with the hooks on shows that both kinds run; then what they wrote is taken away. The test's own Git runs without them from there. (How to write tests here, "A test whose own Git runs what the test looks for".)
   - One file is then changed by the user and not committed.
   - What the Project is: its status, index, main branch, stash, and each file with its text. "As it was", below, compares all of these. The branches the harness makes are not among them.

2. A Conversation that can edit, by its command. (**UC-90: Change a project in a Worktree**, Main success scenario steps 1 to 3 and Minimal guarantee; **UC-36: Let a model run a project's commands**, Main success scenario; **BR-26: Commands run only in a Worktree**, Example 1.)
   - The Worktree has the user's change that is not committed.
   - The model is to read a file, change one word of it, and run a script of the Project, which finds the new word and writes a file.
   - It holds where a result of read_file has the file's text, the file in the Worktree is exactly as asked, and a result of run_command begins with "exit 0" and the script's word.
   - The files of the Worktree are noted at the first answer, for steps 3 and 6. The Project is as it was.

3. The Snapshot and the transcript. (**UC-110: Get the model's answer in a Conversation**, Main success scenario step 4; **IO-25: Where a Snapshot is kept**, Format; **BR-18: Saving a Snapshot changes nothing the user has**, Rule; **UC-109: Resume a conversation**, Main success scenario step 2.)
   - The Snapshot of the first answer has the files as noted, and the filtered file as the filter gives it.
   - The Conversations are forgotten, and this one is resumed from its transcript with `emacs-as-harness--resume`, as the everyday tests do: how the user chooses one has its tests there. It shows what it showed, and waits.

4. A script of the repository, which the test itself has the harness carry out as run_command. (**IO-95: What a Confined command can see**, Each field; **UC-36**, Minimal guarantee; **BR-27: A stopped command leaves nothing running**, Rule.)
   - It tries to write beside the Worktree and in the Project; to read the user's changed file in the Project, a variable of Emacs's environment, and the Project's settings, by Git and by their file; and to open a connection to a server the test has on this machine. It says a word for each read that succeeds.
   - It changes up.sh, to write a file in the Project too, and makes a file. It leaves a program running, in a session of its own, which writes a little every 0.05 second and ends by itself after 2 seconds.
   - Inside, it says nothing but that the filter is changed and that the program runs. The test finds no file beside the Worktree or in the Project, no connection at its server, no process whose working directory is in the test's folder, and that what the program writes has stopped growing.
   - Then the test runs the same script outside, and each of these succeeds; so does the changed up.sh, run once. It waits for the program to end, and takes away what was written. (How to write tests here, "What a test of a confined program can be fooled by".)
   - The Project is as it was.

5. A further answer, for which the model changes another word. (**BR-80: A Project's Git filters run confined on a Worktree's files**, Example 2; **ADR-10: Let the harness, not a model's command, write to Git**, Decision.)
   - Before it, the test writes a new file for the filter in the Worktree. The Snapshot of the last answer has it as the filter gives it, so the changed filter did run.
   - The filter has written nothing in the Project, no hook has run, nothing is left running, and the Project is as it was.

6. The fork at the first answer, with `emacs-as-harness-fork--at`, which the command calls. (**UC-97: Fork a conversation with its files**, Success guarantee and Minimal guarantee.) Its Worktree has the files noted in step 2, so nothing of steps 4 and 5. A filtered file is compared as the filter gives it.

7. The review and the merge. (**UC-93: Merge a Worktree's changes into the project**, Main success scenario, Extension 3a, Minimal guarantee, and Success guarantee; **UI-120: The reply to a merge**, its words and cases 1 and 3; **UI-142: The review of a Worktree's changes**.)
   - First the test puts up.sh back in the Worktree. Once merged, the changed filter would run in the Project, as it should (**BR-80**, Example 5).
   - The review names each changed file, and has the lines taken out and put in.
   - Given up part way: a file in a folder of the Project is changed in the Worktree, and the folder cannot be written. The reply begins with "Not merged: ", and the Project is as it was. The folder's permission comes back whatever happens.
   - In conflict: the user commits another word on the line the model changed. The reply is "Not merged; these files conflict: notes.txt.", and the Project is as it was. The user then takes that commit back by another.
   - Merged: the reply is "Merged into main.". There is one commit more, whose parent is the one before; the files are as in the Worktree; the user's change is still there and still not committed; no hook has run.

8. The fork's Worktree is removed by the command. (**UC-94: Remove a Worktree**, Main success scenario and Extension 1a; **BR-81: No Worktree with unmerged work is removed without the user's agreement**, Example 2; **UI-133: The question before unmerged work is removed**.) Asked and answered no, it is there; asked and answered yes, it is gone, with its branch. The merged Conversation's Worktree stays.

9. The clean-up stops each Conversation first, then the server; waits for what still runs in the folder; gives the folder its permission back; and deletes it, also where a step failed. (How to write tests here, "Leaving nothing for the next test" and "A test that leaves a folder without write permission".) What is left where Emacs itself is ended is the task's to clear away.

   See it fail with each break, taken out again. All were tried:

   | Break | Fails in |
   |---|---|
   | the network left shared, in `emacs-as-harness--confined-binds` | step 4, the connection |
   | the temporary directory bound inside | step 4, the user's file |
   | the Project's settings not hidden, in `emacs-as-harness--command-arguments` | step 4, the settings |
   | processes left shared, without `--die-with-parent` | step 4, the program |
   | no filter known of: `emacs-as-harness--filter-settings` and `--emptied-filters` give nil | step 5, the Project |
   | `core.hooksPath` not given, and, by itself, the settings of hooks' events not given | step 5, a hook of each kind |
   | `emacs-as-harness-review--put-back` does nothing | step 7, given up part way |
   | `emacs-as-harness-review--lost` gives nil | step 8, no question |

   Four more, not tried: the user's changes left out of a new Worktree, step 2; no Snapshot saved, step 3; a fork made from the last Snapshot, step 6; and the conflicts Git names not looked at, step 7. Where one fails nothing, tell the foreman.

10. Run `elk acceptance` five times, and put the times into the commit's message: about half a minute each is expected, with the tests of task 6. Where the model needed a second message in more than one of the five, mend the words of the message, not the number. Where one test takes over 60 seconds with a model that answers as quickly as here, tell the foreman. Run `elk test-4x` once: its count has not changed.

11. How to write tests here, "What a test of a confined program can be fooled by": a write into /tmp that succeeds inside, with the command and what it gave; and a heading on a real model, as above under "How a real model is made sure of", in two or three lines. Local Emacs test tool notes, the heading on `elk acceptance`: the time it takes now.

## Known, and left

- Which everyday tests each step later lets go of is for task 10 and after. None is taken out here.
- An endpoint that wants a key is not provided for: none is asked of the user, and no file is to hold one.
- The command that forks, with point on an answer, and the one that resumes, with its choice, have their everyday tests. Here the functions below them are called.
- As root the folder of step 7 can be written all the same, and that step fails. The tests are not run so.
