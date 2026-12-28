# User stories

This epic is TRF-101 (`docs/proposals/TRF-101.txt`), with UI-166 of TRF-104 and IO-139 of TRF-105: the user asks for a table or a chart, and has it before them, drawn by the harness. An outline: epic-10-story-1-task-1.md and epic-10-story-1-task-2.md are planned, the others get their plans once those are carried out. After each task the harness is whole, and what the Artifact's own line at the top names, works.

## User story 1: See a table or a chart at once

UL-19: Artifact; UC-104: Have a Conversation show a table or a chart, Main success scenario steps 1 to 3 and Extensions 2a, 3a, and 3b; BR-92: Nothing in an Artifact is run; ADR-28: Draw an Artifact from data, not from a model's code; IO-130: Arguments and result of show_artifact; UI-166: The Artifact of a table or a chart; UI-164: The view of one Conversation, case 15; SG-4: Colours of an Artifact; IO-132: What an Extension can do with a Conversation, Each field: tool-call-id.

1. The Tool, its line in the view, and the Artifact, which opens beside the view, with its title, text, and table, and bars and lines made of characters; RET goes to the Conversation, and q closes it. The user has all of a chart after this one. M, the largest of the epic. epic-10-story-1-task-1.md.
2. The chart as a picture in a graphical frame. S. epic-10-story-1-task-2.md.

## User story 2: Work on from an Artifact

UI-166: The Artifact of a table or a chart; IO-132: What an Extension can do with a Conversation, Format, open.

1. The commands that stop, fork, review, and remove the Worktree take an Artifact for its Conversation's view, with their keys; C-c C-k answers no question there; its directory follows the Conversation's; what an Extension's call to open one gives, and extensions-guide.md. S.

## User story 3: Keep an Artifact

UC-104: Have a Conversation show a table or a chart, Main success scenario step 4 and Extension 4a; IO-139: The file an Artifact is saved in; UI-166: The Artifact of a table or a chart, cases 1 to 3.

1. C-x C-s, and its words in the line at the top: an Org file, its text in an example block by the function that writes a message's, a zero width space before a cell that begins with "=" or ":="; or the chart as SVG, in the colours of a light background. S.

## User story 4: The words elsewhere

1. The README, and the site, which says today that the harness has no Tool that only draws; a picture of an Artifact there. S.

## Where each citation moves

| Record | Successor | In |
|---|---|---|
| UI-161 | UI-164 | all, 389 lines in `.el` files, and QA.org's 4: story 1, task 1, first commit. Four of them quote "Three kinds of line do not fold", which is "Four kinds of line do not fold" now; every other quoted phrase stands as it was |
| IO-117 | IO-132 | all, 203 lines in `.el` files: story 1, task 1, first commit; every quoted phrase stands as it was |
| UI-163 | UI-166 | none: no code cites it |
| IO-131 | IO-139 | none: no code cites it |

Plans that were carried out keep their citations.
