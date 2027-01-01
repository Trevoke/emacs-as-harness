---
reviewed: eefbbe5
---

# User stories

This epic is TRF-109, accepted on 2026-12-30: the user starts a Conversation from a Buffer in no Project, and its model is given that Buffer and what describes Emacs. Story 1, task 1 is planned; each later task gets its plan once the one before is carried out. It stays in this folder, as epics 6 to 10 did.

Sizes: S changes words or one place, M a few functions and their tests, L would be split.

## User story 1: Ask about a Buffer that is in no Project

UC-106: Ask about a Buffer; UC-110: Get the model's answer in a Conversation, Main success scenario steps 1 and 2 and Extensions 2a and 4a; UC-108: Follow several Conversations at once, Extension 3d; BR-95: A folder is taken for a Project where version control keeps it; BR-96: A Conversation about a Buffer is given that Buffer and what describes Emacs; UI-167, UI-168, UI-169, UI-171, UI-173, and UI-174; IO-145: Arguments and results of the inspection Tools; IO-146: OpenAI-style raw API interaction messages, Each field: buffers; IO-147: Canonical Org transcript encoding, Each section: BUFFER and FILE; IO-148: What an Extension can do with a Conversation, Each field: root, buffer, and file; IO-150: The form that declares a Tool, Each field: function.

1. Start from a Buffer in no Project or from the view of a Conversation about one, send, and get an answer about that Buffer alone. A Buffer that was closed counts as not open, also where it is opened again. M, the largest of the epic, with a first commit that moves the citations. epic-11-story-1-task-1.md.
2. The Buffer closed and opened again, renamed, or saved to a file: it is known again, and the transcript names it as it was with the last message. BR-96, Rule, its last two sentences, and Examples 7 and 10 to 13; BR-95, Example 5; IO-147, the paragraph on the writer. S.
3. Carried out before task 2: no value of a variable whose name says that it may be a secret. TRF-111, accepted on 2027-01-01: BR-97, BR-98, Example 14, BR-99, and IO-152, which stand in place of BR-90, BR-96, BR-88, and IO-145. BR-98 was replaced the same day by BR-100 (TRF-112), which task 2 is planned from.

## User story 2: Find a Conversation about a Buffer again

UC-108, Main success scenario step 1; UC-109: Resume a conversation, Main success scenario step 1 and Extensions 1a, 1d, and 1g; UI-170: The words that ask which Conversation to resume; UI-172: The list of Conversations; UI-176: The reply once a Conversation is stopped, case 3; UI-177: The command that stops a Conversation.

1. The list: a Conversation started with point on a Buffer's name is about that Buffer, and one started with point on no line is started as from the Buffer that the command was last run from. The Buffer's name over its Conversations comes with story 1, task 1. S.
2. The question which Conversation to resume names the Buffer, says where it is not open, and offers those about the Buffer the user is in first. S.

## User story 3: The words elsewhere

UL-20: Harness; UL-21: Workspace; UL-22: Project; UC-106; IO-148; IO-150.

1. The README, the site, and extensions-guide.md: a Conversation can do without a Project, and a Tool's function can get nil for :root. S.

## Where each citation moves

Counted in the `.el` files here and in test/, and in QA.org, on commit 1dc6453. All move in the first commit of story 1, task 1. No title changed.

| Record | Successor | Lines |
|---|---|---|
| UL-4 | UL-22 | 11 |
| UC-74 | UC-107 | 55 |
| UC-61 | UC-108 | 47 |
| UC-103 | UC-109 | 50 |
| UC-105 | UC-110 | 206 |
| UI-31 | UI-168 | 7 |
| UI-36 | UI-169 | 4 |
| UI-159 | UI-170 | 25 |
| UI-160 | UI-171 | 9 |
| UI-162 | UI-172 | 109 |
| UI-164 | UI-173 | 396 |
| UI-61 | UI-175 | 8 |
| UI-139 | UI-176 | 19 |
| UI-140 | UI-177 | 21 |
| IO-119 | IO-145 | 148 |
| IO-136 | IO-146 | 103 |
| IO-143 | IO-147 | 52 |
| IO-132 | IO-148 | 214 |
| IO-103 | IO-149 | 1 |
| IO-129 | IO-150 | 22 |
| ADR-2 | ADR-29 | 2 |

Plans that were carried out keep their citations.
