---
reviewed: aa1babc
---

# User stories

This epic is TRF-100 (`docs/proposals/TRF-100.txt`): in which directory a view, the list, and an Extension's Tool are, and how the list looks. Two stories of one task each, both planned.

It is an epic of its own since it is another proposal, and rests on nothing in epic 8 but its first story. Both tasks are built before epic 8, story 2, the directories first: a Conversation started from a view can be for the wrong Project today. They touch other parts of the code than the transcript does.

## User story 1: Commands in a view and in the list work where the Conversation does

UI-161: The view of one Conversation; UI-162: The list of Conversations; IO-129: The form that declares a Tool.

1. The three directories, with a first commit that moves the citations whose words did not change. S. epic-9-story-1-task-1.md.

## User story 2: See in the list at a glance how each Conversation stands

UI-162: The list of Conversations; SG-3: Colours of the list of Conversations.

1. The bars, the colours, and the cut of long lines, which also makes its first opening faster. S. epic-9-story-2-task-1.md.

## Where each citation moves

| Record | Successor | In |
|---|---|---|
| UI-153 | UI-161 | all, in a first commit: every phrase and case that is cited stands in UI-161 as it was |
| UI-113 | UI-162 | those that cite a quoted phrase, or a case alone: the first commit. Those that cite its words, or an example: story 2, whose look they are |
| IO-40 | IO-129 | all but those on Each field: function: the first commit. Those: story 1, its second commit |

In the code and tests there are 383 lines with UI-153, 77 with UI-113, and 17 with IO-40. The seven `:RECORDS:` lines of QA.org that name one of the three move with the first commit. Plans that were carried out keep their citations.
