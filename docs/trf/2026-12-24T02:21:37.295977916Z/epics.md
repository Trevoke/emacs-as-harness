# Epics

The reification is brought up to version 2026-12-24T02:21:37.295977916Z, from 2026-12-22T22:57:05.740304060Z. This is the plan for the change.

Epic 1 is carried out, checked, and reviewed, and nothing is owed for it: epic-1.md in this folder names the folders of its user stories and tells how it was closed. Epic 2 is the next, and its user stories are in epic-2.md.

Each epic's reification checks are written once, when that epic is ready to be checked; those in the earlier folders are out of date. A reification review is made once for each user story, and for a task only where it could lose the user's work, change their files, or send data out.

A record named with sections is reified by an epic in those sections only; its other sections are named in another epic.

## Order

On 2026-12-25 the record keeper put commands off until a Conversation can have a Worktree: after the short way of epic 5 (points 1 to 3 below) comes epic 3, then epic 4, whose commands run in the Worktree, then the longer way of epic 5 (point 4), which rests on both. Points 4 to 6 below are of the order before.

The record keeper set the order on 2026-12-24: epic 2, then 5, then 4, then 3. The epics keep their numbers. Where an epic below says what it rests on, this order goes before it.

1. Epic 2, but for its story 5, resuming.
2. Epic 5, UC-64: Let a model change the running Emacs, until the user can set a variable by Approval (epic-5.md, story 1). It cites nothing of epics 3 and 4.
   Then epic 2, story 5, and the close of epic 2; then undoing a change, and binding a key (epic-5.md, stories 2 and 3).
3. Epic 5, UC-98: Have a model write an Extension of one file, the thinnest way to a loaded Extension (epic-5.md, story 4). Of epic 4 it brings forward only the separate Emacs, confined (IO-96, ADR-26, and ADR-12).
   Then the last two stories of UC-64: a variable in one Buffer, and approving while another change is made (epic-5.md, stories 5 and 6).
4. Epic 5, UC-89: Have a model build an Extension, the longer way (epic-5-extensions.md) (since 2026-12-26 epic-5-story-7.md, two tasks, the rest being there), with what it cites of the other two epics brought forward, and no more than it needs:
   - of epic 4: running a Confined command, for the separate Emacs (ADR-12, ADR-26, and UC-36);
   - of epic 3: a Conversation that can edit, its Worktree, edit_file and write_file (UC-90), and the merge (UC-93).
5. Epic 4, what is left.
6. Epic 3, what is left: Snapshots, forking, and removing a Worktree among it.
7. Epic 6, since 2026-12-27: the view of a Conversation after the user's first QA. It rests on epics 2 and 5 as they are carried out.

What epic 3 says is to be proposed or tried before its tasks are planned comes due with the part brought forward.

## Epic 1: The agent loop and the inspection Tools

Carried out, checked, and reviewed.

The user starts a Conversation with a command and goes on using Emacs while its model works. The model inspects the Project and the running Emacs with seven Tools, each declared as an Extension would declare it. The answer is in the canonical Org transcript. Nothing goes to another machine without the user's agreement. The user chooses among several model providers. A provider that gives no answer in time does not keep the Conversation running, nor does a model that goes on requesting Tools, and the user can stop a Conversation from any Buffer. Every place in emacs-as-harness.el and test/ that cites a withdrawn record is brought up to date.

Records:
- UC-74: Inspect a project read-only, all but the view step 2 opens
- UC-55: Get the model's answer in a Conversation, Main success scenario steps 1–3 and step 4 but for the Snapshot and the view, Extensions 1a, 1c, 3b, 3c, 3d and 4b but for what the view shows, 1b but for its view and its line in the list, 2a, 2b and 3a, and Variations var 1 to var 3
- BR-57: read_buffer reads Emacs buffers and refuses undeclared operations
- BR-11: list_buffers names Emacs buffers and refuses undeclared operations
- BR-59: read_file reads Project files and refuses undeclared operations
- BR-52: list_files names the Project's files and refuses undeclared operations
- BR-58: describe_symbol describes commands, functions and variables and refuses undeclared operations
- BR-14: describe_key describes key bindings and refuses undeclared operations
- BR-15: Only enabled Tools are offered to a model
- BR-17: User source state changes only by a change the user approved, Examples 1 and 2
- BR-36: The default provider answers unless the user chooses another
- BR-51: Nothing goes to another machine without the user's agreement, all but what a further message does in Example 5
- BR-56: A provider's key goes to that provider alone
- BR-44: A Tool's operation ends once, and in time, all but Example 3 and commands
- BR-42: What the user settled in Emacs about secure connections holds for the harness
- BR-48: Emacs asks the user nothing of its own accord while a model answers
- BR-49: A request to a Tool is checked whole before the user is asked, all but Examples 2 and 3
- BR-50: A Conversation goes on only once its transcript is whole, all but Examples 2 and 3 and what the view shows
- BR-53: A model that keeps requesting Tools is stopped, all but Example 3
- BR-38: Session storage root is configurable through a defcustom
- UI-36: The words that ask the user for a Conversation's first message
- UI-39: The words that ask which model provider to use
- UI-55: The reply where the list of providers has a bad entry
- UI-31: The command that starts a Conversation
- UI-37: The reply where no model is set
- UI-34: The reply where there is no Project
- UI-56: The reply where a transcript cannot be created
- UI-146: The question before a provider on another machine is used
- UI-48: The reply where an agreement to a provider cannot be kept
- UI-54: The reply where the model provider gives no answer, its reasons
- UI-49: The command that stops a Conversation, but for its view and its line in the list
- UI-50: The words that ask which Conversation to stop
- UI-51: The reply once a Conversation is stopped
- UI-45: The notice that a Conversation has its answer, or gets none, all but the clause on the selected window
- UI-46: The reply where a function that follows events fails
- IO-103: Conversation export and provider-session references
- IO-102: Canonical Org transcript encoding
- IO-40: The form that declares a Tool
- IO-106: Tool interaction messages, all but the words for an interrupted Tool call
- IO-109: Arguments and results of the inspection Tools
- IO-22: OpenAI-style raw API interaction messages
- IO-49: OpenAI-style raw API error response
- IO-23: Canonical transcript Tool call encoding
- IO-47: The events an Extension can follow, every type but message and forked
- IO-45: Canonical transcript message encoding, every field but snapshot
- IO-53: The form of an entry in the list of providers
- IO-81: Where agreements to providers are kept
- DD-11: Tool effect
- DD-12: Tool message
- DD-25: Conversation status
- DD-21: Request limit defcustom
- DD-17: Provider time limit defcustom
- DD-18: Model provider
- DD-19: Enabled Tools defcustom
- ADR-4: Run the agent loop in the harness
- ADR-5: Send provider requests asynchronously
- ADR-8: Extend the harness with ordinary Emacs Lisp
- ADR-15: Use what Emacs and its packages have before writing our own, for what is still to be built
- ADR-16: Build the harness's own features as Extensions, for the Tools
- ADR-14: Send provider requests with an HTTP client of the harness's own
- ADR-17: Keep the harness's Tools out of minibuffers, for the inspection Tools
- ADR-18: Keep the harness's Tools out of password files and encrypted files, for the inspection Tools
- UL-11: User source state

## Epic 2: The list and the view of Conversations

The user sees every Conversation of the running Emacs in one list, opens any of them in a view, sends it further messages, stops it, and resumes one of an earlier Emacs. It rests on the statuses, events and transcripts of epic 1.

The command that stops a Conversation is there since epic 1; here it is run from a view and on a line of the list.

Records:
- UC-74: Inspect a project read-only, Main success scenario step 2, the view
- UC-55: Get the model's answer in a Conversation, Main success scenario step 4, the view, and Extensions 1a, 1c, 3b, 3c, 3d and 4b, what the view shows, 1b from the view and the list, and 1d
- UC-30: Resume a conversation
- UC-32: Follow several Conversations at once
- BR-51: Nothing goes to another machine without the user's agreement, Example 5, a further message
- BR-50: A Conversation goes on only once its transcript is whole, Examples 2 and 3 and what the view shows
- BR-53: A model that keeps requesting Tools is stopped, Example 3, a further message
- BR-54: Every Tool call has an answer before the model is sent more
- IO-106: Tool interaction messages, Each field: message, the words for an interrupted Tool call
- UI-54: The reply where the model provider gives no answer, all but its reasons
- UI-45: The notice that a Conversation has its answer, or gets none, the clause on the selected window: until there is a view, the notice is always given
- UI-43: The reply where a transcript cannot be written
- UI-49: The command that stops a Conversation, its view and its line in the list
- UI-9: The command that resumes a Conversation
- UI-12: The reply where a transcript cannot be read
- UI-113: The list of Conversations, all but forks
- UI-22: The view of one Conversation, all but its second case
- IO-47: The events an Extension can follow, type message
- ADR-6: Show Conversations with ETAF, apart from the core
- ADR-15: Use what Emacs and its packages have before writing our own, for the views
- ADR-16: Build the harness's own features as Extensions, for the views

The user story that sends a further message is the one that gives each interrupted Tool call its error first: BR-54, and UC-55, Extension 1d.

Tried before its user stories were planned, with what came of it in the knowledge base: ETAF for the list and the view, in etaf.org; tabulated-list beside it, in emacs-lists.org; org-element for reading a transcript back, in emacs-org-element.org. ETAF does what the records ask of the view and the list, so ADR-6 stands as it is.

## Epic 3: Worktrees

The harness saves a Snapshot at each answer. The user forks a Conversation with its files, has a model edit files in a Worktree, reviews and merges the changes, and removes the Worktree. It rests on the views of epic 2, from which its commands are run.

Its user stories, and the questions for the record keeper, are in epic-3.md.

Records:
- UC-55: Get the model's answer in a Conversation, Main success scenario step 4, the Snapshot, and Extension 4a
- UC-97: Fork a conversation with its files
- UC-90: Change a project in a Worktree
- UC-93: Merge a Worktree's changes into the project
- UC-94: Remove a Worktree
- BR-18: Saving a Snapshot changes nothing the user has
- BR-67: A Conversation with a Worktree works on the Worktree's files
- BR-20: edit_file replaces text in a Worktree file
- BR-21: write_file writes a whole Worktree file
- BR-76: Files are edited only in the Conversation's own Worktree
- BR-81: No Worktree with unmerged work is removed without the user's agreement
- BR-69: A Worktree's branch goes with it once merged
- BR-17: User source state changes only by a change the user approved, Example 3, for a merge
- BR-36: The default provider answers unless the user chooses another, for a Conversation that can edit
- UI-103: The command that forks a Conversation
- UI-143: The reply where a Conversation cannot be forked
- UI-113: The list of Conversations, forks
- UI-32: The command that starts a Conversation that can edit
- UI-55: The reply where the list of providers has a bad entry, for a Conversation that can edit
- UI-104: The reply where a Worktree cannot be made
- UI-105: The command that reviews a Worktree's changes
- UI-142: The review of a Worktree's changes
- UI-120: The reply to a merge
- UI-19: The command that removes a Worktree
- UI-133: The question before unmerged work is removed
- IO-47: The events an Extension can follow, type forked
- IO-25: Where a Snapshot is kept
- IO-45: Canonical transcript message encoding, Each field: snapshot
- IO-27: Canonical transcript fork encoding
- IO-93: Where a Worktree and its branch are
- IO-101: The ignored files a Worktree is given
- IO-100: Arguments and results of the editing Tools
- DD-23: Worktree root defcustom
- ADR-24: Keep Snapshots as Git commits in the Project's repository
- ADR-15: Use what Emacs and its packages have before writing our own, for forking, the review, and the editing Tools
- ADR-16: Build the harness's own features as Extensions, for forking and the editing Tools
- ADR-10: Let the harness, not a model's command, write to Git
- ADR-18: Keep the harness's Tools out of password files and encrypted files, for edit_file and write_file
- UL-8: Worktree
- UL-18: Snapshot

edit_file and write_file are given a file: each returns an error for one that auth-sources names or one named .gpg, and leaves it as it is, a new file that write_file would make under such a name among them (ADR-18, BR-20, and BR-21). IO-100 gives no words for that error yet; epic-3.md, question 4, has them. read_file, read_code, and list_files keep to ADR-18 on a Worktree's files too (BR-67).

What was tried is in epic-3-story-1.md and in the knowledge base, git-snapshots.org.

## Epic 4: Confined commands

Its user stories, and the questions for the record keeper, are in epic-4.md.

The model runs the Project's commands, confined by bubblewrap, and the user is asked before any runs unconfined. It rests on stopping, in epic 2, and on what epic 5 built. It comes before epic 3, so its first two user stories do without a Worktree; the third, a command in the Worktree, comes with epic 3.

Records:
- UC-36: Let a model run a project's commands
- BR-77: No command runs unconfined without the user's approval
- BR-26: Commands run only in a Worktree
- BR-27: A stopped command leaves nothing running
- BR-44: A Tool's operation ends once, and in time, Example 3 and commands
- UI-122: The question before a command runs unconfined
- UI-141: The view of one Conversation, case 2
- IO-95: What a Confined command can see
- IO-104: Arguments and results of run_command
- DD-24: Command settings
- ADR-26: Confine commands with bubblewrap
- ADR-15: Use what Emacs and its packages have before writing our own
- UL-17: Confined command

What a command reads is not looked into, so ADR-18: Keep the harness's Tools out of password files and encrypted files, Consequences, asks nothing of run_command.

What was tried is in epic-4-story-1.md. Nothing in Emacs confines a command, so bubblewrap stays, as ADR-26 decides.

## Epic 5: Changes to the running Emacs, and Extensions

The model changes a variable or a key of the running Emacs by the user's Approval, and the user can undo it. The model builds an Extension, tries it in a separate Emacs, and the user reviews and loads it. It rests on the Confined commands of epic 4 and on the review and merge of epic 3.

Records:
- UC-37: Let a model change the running Emacs
- UC-89: Have a model build an Extension
- UC-98: Have a model write an Extension of one file, with the records epic-5.md, user story 4, names
- BR-17: User source state changes only by a change the user approved, Example 3, for a change to the running Emacs
- BR-28: An Approval covers one exact change
- BR-49: A request to a Tool is checked whole before the user is asked, Examples 2 and 3
- BR-29: The running Emacs is changed by one Conversation at a time
- BR-30: Undoing a change keeps what was changed after it
- BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere
- BR-66: The user is told what an Extension redefines
- BR-33: A form in an Extension's own language is read, not evaluated
- UI-23: The question before the running Emacs is changed
- UI-24: The command that undoes a change to Emacs
- UI-25: The reply where a change is not undone
- UI-135: The question before an Extension is loaded
- UI-27: The reply where an Extension does not load
- UI-28: The command that turns Extensions off
- IO-33: Arguments and results of the Tools that change Emacs
- IO-97: Where the user's Extensions are kept
- ADR-12: Evaluate a model's Emacs Lisp in a separate Emacs
- ADR-13: Recover from a broken Extension by starting without it
- ADR-17: Keep the harness's Tools out of minibuffers, for set_variable
- ADR-18: Keep the harness's Tools out of password files and encrypted files, for set_variable
- ADR-15: Use what Emacs and its packages have before writing our own
- UL-10: Extension
- UL-13: Approval

set_variable can be given a Buffer (IO-33): it returns an error for a minibuffer, and for a Buffer that visits a file auth-sources names or one named .gpg. IO-33 gives no words for that error yet.

To try before its tasks are planned: package-isolate, or a batch Emacs, for the separate Emacs; byte-compile and checkdoc for the check; loadhist and unload-feature for what an Extension defines and redefines; cus-edit and keymap-set for a change and its undoing; diff-mode for what the user reviews.

## Epic 6: The view after the user's first QA

The user sees who speaks, how a Conversation stands and how much context it takes up, and what C-c C-c does next where it asks; the lines of Tool requests fold. It is TRF-92 and TRF-93, accepted on 2026-12-27, and rests on the view of epic 2 and the questions of epic 5. UI-150, for a command that is not confined, waits for that feature.

Records:
- UC-100: Get the model's answer in a Conversation, Main success scenario step 1
- UI-147: The view of one Conversation
- UI-152: The question before the running Emacs is changed
- UI-149: The question before an Extension of one file is loaded
- SG-1: Colours of the view of a Conversation
- IO-110: OpenAI-style raw API list of models
- IO-111: OpenAI-style raw API interaction messages, Each field: total_tokens
- IO-112: What an Extension can do with a Conversation, Each field: context-used, context-total, and not-done

## Epic 7: A model's message as it is written

The user reads a model's message while it is written, and its thinking where they open it; what came of one that was cut off is kept. Before that, five small points the first QA left. It is TRF-95, accepted on 2026-12-27, and rests on epics 2 and 6. Its records take the place of UC-100, BR-56 to BR-58, UI-145, UI-147, SG-1, IO-45, IO-65, IO-109 to IO-112, and DD-17.

Records:
- UC-101: Get the model's answer in a Conversation
- BR-87: A model's message counts only once it is whole
- BR-88: A provider's key goes to that provider alone
- BR-89: read_buffer reads Emacs buffers and refuses undeclared operations
- BR-90: describe_symbol describes commands, functions and variables and refuses undeclared operations
- UI-153: The view of one Conversation
- UI-154: The reply where the model provider gives no answer
- SG-2: Colours of the view of a Conversation
- IO-113: OpenAI-style raw API response in pieces
- IO-114: OpenAI-style raw API interaction messages
- IO-115: Canonical transcript message encoding
- IO-116: The events an Extension can follow
- IO-117: What an Extension can do with a Conversation
- IO-118: OpenAI-style raw API list of models
- IO-119: Arguments and results of the inspection Tools
- DD-26: Streaming defcustom
- DD-27: Provider time limit defcustom

## Epic 8: Conversations and context

The user goes on with any Conversation from anywhere, reads a transcript as an ordinary Org file, and need not tell the model which Buffers are open. It is TRF-99, accepted on 2026-12-27, with what TRF-103, TRF-104, TRF-105, and TRF-107, accepted on 2026-12-28, changed of it, and rests on epics 2, 3, and 7. Its records take the place of UC-95, UC-101, UI-59, UI-65, UI-111, UI-146, IO-23, IO-61, IO-102, IO-121, IO-124, and BR-11.

Records:
- UC-105: Get the model's answer in a Conversation
- UC-103: Resume a conversation
- BR-93: The model is told the names of the open Buffers with each message
- BR-94: list_buffers names Emacs buffers and refuses undeclared operations
- UI-158: The command that resumes a Conversation
- UI-159: The words that ask which Conversation to resume
- UI-160: The reply where there is no Project
- UI-165: The question before a provider on another machine is used
- IO-143: Canonical Org transcript encoding
- IO-138: Canonical transcript message encoding
- IO-140: Canonical transcript Tool call encoding
- IO-141: Canonical transcript Approval encoding
- IO-136: OpenAI-style raw API interaction messages

## Epic 9: Where a view and the list are, and how the list looks

A command run in a Conversation's view, in the list, or by an Extension's Tool works in that Conversation's directory, and the list shows at a glance how each Conversation stands. It is TRF-100, accepted on 2026-12-27, rests on epics 2, 5, and 6, and is built after story 1 of epic 8. Its records take the place of UI-153, UI-113, and IO-40.

Records:
- UI-161: The view of one Conversation
- UI-162: The list of Conversations
- SG-3: Colours of the list of Conversations
- IO-129: The form that declares a Tool

## Epic 10: Artifacts

The user asks for a table or a chart, and has it before them at once, drawn by the harness. It is TRF-101, accepted on 2026-12-27, with UI-166 of TRF-104, IO-142 of TRF-106, and IO-144 of TRF-108, and rests on epics 2, 7, and 8. Its records take the place of UI-161 and IO-117.

Its stories and tasks are in epic-10.md: see one at once, work on from it, keep it, and the words elsewhere.

Records:
- UL-19: Artifact
- UC-104: Have a Conversation show a table or a chart
- BR-92: Nothing in an Artifact is run
- UI-166: The Artifact of a table or a chart
- UI-164: The view of one Conversation
- SG-4: Colours of an Artifact
- IO-142: Arguments and result of show_artifact
- IO-144: The file an Artifact is saved in
- IO-132: What an Extension can do with a Conversation
- ADR-28: Draw an Artifact from data, not from a model's code

## Epic 11: A Conversation about a Buffer

The user starts a Conversation from a Buffer that is in no Project, and its model is given that Buffer and what describes Emacs, and nothing else. It is TRF-109, accepted on 2026-12-30, and rests on epics 2, 7, 8, 9, and 10. Its records take the place of UL-4, UC-74, UC-61, UC-103, UC-105, UI-31, UI-36, UI-159, UI-160, UI-162, UI-164, UI-61, UI-139, UI-140, IO-119, IO-136, IO-143, IO-132, IO-103, IO-129, and ADR-2; epic-11.md says where each is cited.

Its stories and tasks are in epic-11.md: ask about a Buffer, find the Conversation again, and the words elsewhere.

Records:
- UL-20: Harness
- UL-21: Workspace
- UL-22: Project
- UC-106: Ask about a Buffer
- UC-107: Inspect a project read-only
- UC-108: Follow several Conversations at once
- UC-109: Resume a conversation
- UC-110: Get the model's answer in a Conversation
- BR-95: A folder is taken for a Project where version control keeps it
- BR-96: A Conversation about a Buffer is given that Buffer and what describes Emacs
- UI-167: The reply where the Buffer of a Conversation is not open
- UI-168: The command that starts a Conversation
- UI-169: The words that ask the user for a Conversation's first message
- UI-170: The words that ask which Conversation to resume
- UI-171: The reply where there is no Project
- UI-172: The list of Conversations
- UI-173: The view of one Conversation
- UI-174: The name shown of a Buffer a Conversation is about
- UI-175: The reply where no model is set
- UI-176: The reply once a Conversation is stopped
- UI-177: The command that stops a Conversation
- IO-145: Arguments and results of the inspection Tools
- IO-146: OpenAI-style raw API interaction messages
- IO-147: Canonical Org transcript encoding
- IO-148: What an Extension can do with a Conversation
- IO-149: Conversation export and provider-session references
- IO-150: The form that declares a Tool
- ADR-29: Keep canonical transcripts outside the Project

## Epic 12: Tests that use nothing outside

The record keeper runs every test in under a minute: the tests stop using real external systems and use doubles, and four acceptance tests, written for it, show over the real systems that the harness works. The record keeper asked for it on 2026-12-31. It is of no TRF, reifies no record anew, and changes nothing the user sees but the time a message takes to write. Epic 11 goes on once story 1, task 2 is carried out.

Its stories and tasks are in epic-12.md.

Records: none of its own. Each test keeps the records it cites.

## Epic 13: The harness as an Emacs package

From TRF-116, accepted on 2027-01-01, and TRF-118: the user installs the harness as an Emacs package, from its own repository. Its stories and tasks are in epic-13.md.

## Epic 14: The review names a repository made in a folder of the Project

From TRF-117, accepted on 2027-01-01. Its one task is in epic-14.md.

## Set aside on 2027-01-01: what a model wrote and the user's own programs run

When the user commits by hand in a Worktree, or runs `M-x recompile` there, Git's hooks and Emacs's local variables may be ones that the model changed, and nothing asks. The record keeper decided that this is a question of sandboxing, which is outside the scope of this project for now, and not one to mend case by case in Emacs Lisp. The drafts docs/proposals/changed-hooks-draft.org and docs/proposals/changed-variables-draft.org stay as notes, with what was tried in Git and Emacs; neither was proposed or agreed to.
