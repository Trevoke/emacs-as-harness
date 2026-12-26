---
reviewed: false
---

# User stories

These are the user stories of UC-36: Let a model run a project's commands. A command runs in the Conversation's Worktree, which epic 3 built. On 2026-12-25 the record keeper decided: "let's limit commands to operations inside the workspace for now". So user story 1 is this epic for now, and user story 2, a command that runs unconfined, is put off.

A record named with sections is reified by a user story in those sections only. ADR-15: Use what Emacs and its packages have before writing our own, holds for every user story here.

## What a command can do, and where that is settled

- It can write to its Worktree, and what it writes stays there. The Project's directory, other Worktrees, and the user's home directory are not there for it. (UL-17: Confined command; IO-95: What a Confined command can see; UC-36, Minimal guarantee.)
- Of what lies outside the Worktree it can read the system's programs and libraries, the directories the user names, by default none, and the Project's Git directory, which it cannot write. (IO-95, Each field: system, readable, and repository; DD-24: Command settings.) Question 48 is whether that is too much.
- It has no network, and no way to the running Emacs, D-Bus, a display, or the Guix daemon. (UL-17; IO-95, the paragraph on the writer.)
- Its temporary files are its own, in memory, and gone when it ends. (IO-95, Format: private /tmp, /run and home.)
- It ends after 600 seconds, and all it started ends with it. (DD-24; BR-27: A stopped command leaves nothing running.)
- Without a Worktree it is refused. (BR-26: Commands run only in a Worktree, Example 2.)
- Memory, processor time, and disk are not bounded. (ADR-26: Confine commands with bubblewrap, Consequences, but for the disk, which no record names.)
- What it prints goes to the model's provider. What it reads is not looked into. (ADR-18: Keep the harness's Tools out of password files and encrypted files, Consequences.)

One way out is open, and is closed before the first command runs: a command can make a Git repository in the Worktree whose settings name a program, and the harness's own `git add`, at the next Snapshot or review, then runs that program unconfined. Question 47.

## What is there already

- bubblewrap started from Emacs with no descriptor and no environment passed on, a time limit, and the ending of all it started: `emacs-as-harness--try-extension`, `--try-shell`, and `--try-arguments`, of epic 5, user story 4.
- A Tool whose work goes on while Emacs does, and ends as its Conversation is stopped: read_code, with `emacs-as-harness--follow`.
- The Worktree, the review, the merge, and Snapshots, of epic 3. A merge writes the tree anew and compares it with the one reviewed, so what a command changes after the review is shown again first (UC-93: Merge a Worktree's changes into the project, Extension 2b).
- Without a Worktree a Tool of the effect `runs` is refused already. With one it is refused too, "the user did not approve this change".

## User story 1: The model runs `make check` in its Worktree, confined

The model has edited a file and runs `make check` in the Worktree while the user goes on working. The view shows `run_command make check: exit 0`, and the model says what came out. The user can stop it. Nothing outside the Worktree is changed. The user can try it after task 1.

Records, IO-95, UL-18, and UI-142 by their successors once questions 2 and 47 are settled:
- UC-36: Let a model run a project's commands, all but Extension 1a
- BR-77: No command runs unconfined without the user's approval, Rule and Example 1
- BR-26: Commands run only in a Worktree
- BR-27: A stopped command leaves nothing running, Examples 1 and 2
- BR-44: A Tool's operation ends once, and in time, a command's own limit
- UI-141: The view of one Conversation, case 2
- IO-95: What a Confined command can see
- IO-104: Arguments and results of run_command, all but unconfined
- DD-11: Tool effect, runs
- DD-24: Command settings
- ADR-26: Confine commands with bubblewrap
- UL-17: Confined command
- UL-18: Snapshot, and UI-142: The review of a Worktree's changes, the repositories left out

Two tasks, in epic-4-story-1.md.

## User story 2: The user lets one command run unconfined

Put off by the record keeper on 2026-12-25. The model says why a command needs the network, the user's home directory, or the Guix daemon; the user sees the whole command and the reason in the view, and runs or refuses it. Where bubblewrap does not work, every command is asked about.

Records, once questions 3 and 4 are settled:
- UC-36: Let a model run a project's commands, Extension 1a
- BR-77: No command runs unconfined without the user's approval, Examples 2 and 3
- BR-27: A stopped command leaves nothing running, Example 3
- BR-44: A Tool's operation ends once, and in time, Example 3
- UI-122: The question before a command runs unconfined
- UI-76: The notice that a Conversation asks before it changes Emacs
- UI-141: The view of one Conversation, case 2
- IO-104: Arguments and results of run_command, Each field: unconfined
- IO-61: Canonical transcript Approval encoding
- IO-92: What an Extension can do with a Conversation, Each field: asks and before
- DD-25: Conversation status, asking

Left to do: the question's words; an approved command that goes on after the answer, where an approved change is made at once; the entry without before and after; telling that bubblewrap does not work from a command that failed.

None of these has to change now: they stand unbuilt, and nothing else built rests on them. Until then nothing runs unconfined, and that is the safe side. Where bwrap is missing the model gets an error. Where a command failed for being confined, the model is told so (user story 1, task 2) and can give the user the line to run. Tools of a Guix manifest are there where Emacs was started inside `guix shell`, since a command gets Emacs's PATH.

# Questions for the record keeper

Questions 2 and 47 are needed before user story 1, task 1. Where 48 and 49 have no answer yet, the task does as it says there. Questions 3 and 4 belong to user story 2 and wait with it.

Fallen away: question 1, where a command runs without a Worktree, since Worktrees are built and BR-26 stands; question 5, where an approved command runs, since BR-26, Rule, has it in the Worktree.

## 2. May a command have an empty home directory of its own, and know the name localhost?

The decision of 2026-12-25 does not answer this: neither lets a command change anything outside the Worktree, and without them tests fail. IO-95 gives a private, empty home, but does not tell the command where it is, and shows no `/etc/hosts`.

Example: with IO-95 as it is, 14 of this Project's 576 tests failed. With `HOME` naming an empty private directory, 8 failed. With the machine's `/etc/hosts` as well, none: they reach a server of their own at `localhost`.

Recommendation: yes to both, in a successor of IO-95, and narrower than was put before: not the machine's `/etc/hosts`, which may name your other machines, but a file of the harness's own with `localhost` alone. In a trial Emacs reached a server at `localhost` inside with that file, and did not without it; the whole of the tests was not run with it.

## 47. What becomes of a Git repository a command makes in the Worktree?

Example: the model runs `git clone` of a folder, or `git init d`. Tried on the code as it is:
- Where d has no commit yet, `git add -A` gives up, so there is no Snapshot and no review.
- Where d has a commit, its files are not in the review, only the number of the commit. Once that is in the Worktree's index, and its settings name a program as a filter, the harness's next Snapshot ran that program, unconfined, with all you can do.

BR-76: Files are edited only in the Conversation's own Worktree, keeps the editing Tools from making one. A command cannot be kept from it.

Recommendation: the folder stays in the Worktree, and is left out of Snapshots, of the review, and of the merge; so is a folder that holds HEAD, objects, and refs, as BR-76 has it. The review says under its first line 'Left out, being Git repositories of their own: [folders]', with 'and [number] more' as case 9 has it. In successors of UL-18 and UI-142. In a trial nothing ran then. Deleting the folder instead would lose what a test may need.

What stays open: if you open a file in such a folder in Emacs, or run Git there, the program runs too, as was tried. ADR-26, Consequences, accepts that of what you run yourself, but does not name opening a file; its successor would say it.

## 48. May a command read the Project's Git settings?

IO-95 lets it read the whole Git directory, so that git status, diff, and log work. That has every commit, the Snapshots of other Conversations, and the file `config`.

Example: the remote is `https://me:TOKEN@example.com/x.git`. A command that runs `git config -l` prints the token, and it goes to the model's provider.

Recommendation: hide `config` alone, and give in its place one with only what Git needs to read the repository, in the same successor of IO-95. In a trial git status, diff, and log worked so. Commits and Snapshots can still be read. Hiding the whole Git directory would be narrower, but a build that runs `git describe` or `git ls-files` then fails.

Without an answer the task follows IO-95 as it stands.

## 49. What happens where bubblewrap does not work?

BR-77, Example 2, has the harness ask you, and then run the command unconfined. That goes against the decision of 2026-12-25.

Example: bwrap is not installed, and the model runs `make check`.

Recommendation: nothing is run, and the model is given the error "cannot run a command: bubblewrap (bwrap) is not installed". The record stays as it is, for user story 2, since the decision is "for now". The task does this without an answer too.

## 3. What is the least change to UI-122: The question before a command runs unconfined?

Example: a command whose text holds a character that cannot be seen, asked about while a small window hides the first line of the question.

UI-116: The question before the running Emacs is changed, has the rules for both, and for a keyboard macro, but speaks of changes to the running Emacs only.

Recommendation: one successor of UI-122 with one sentence more, and one case more; UI-116 stays:
- "It comes into sight, is drawn, is scrolled to before it can be answered, and leaves point, as UI-116: The question before the running Emacs is changed gives for its question; a keyboard macro neither runs nor refuses."
- case 3: "Where a keyboard macro would run or refuse, say 'A keyboard macro cannot answer this question.'"
- It cites UI-116.

Writing the four rules out again would make two records to change each time.

## 4. What is kept and told of a command the user was asked about?

Example: you refuse `guix shell -m manifest.scm -- make check`, and look at the view, the echo area, and the transcript.

Recommendation, with a successor of each:
- UI-141, case 2: the line is `run_command [command], refused` where the user refused, and `run_command [command], not run` where the harness could not run it.
- UI-76: the notice has the command's first line in the place of the variable: `Asks: Do the tests pass? (guix shell -m manifest.scm -- make check)`.
- IO-61: an entry for a command too, with no `before` and `after`, since a command has none.
- IO-92: `asks` gives a command too, with `before` nil.


Settled: questions 2 and 47 to 49, in TRF-79. All files of settings in the Project's Git directory are hidden from a command, those of submodules and further worktrees too; where Git needs some of them, a small file of the harness's own gives it those. Where bubblewrap does not work, nothing runs and the model is given an error.
