# Questions for the record keeper, at the close of epics 3 and 4

Found while the checks of the two epics were written; none holds up a check. The others for this close are 32 to 34 and 41 (epic-3-story-2.md), 43, 45, 46, and 50 (epic-3-story-3.md), and the time limit on Git's listings (epic-4-story-1.md).

- 69. Merging what the Project already has says "Merged into master.", with no new commit. Recommendation: a case in UI-120, "Nothing to merge; [branch] has these changes already."
- 70. C-c C-c on a review that says "No changes." says nothing. Recommendation: say "No changes." in the echo area, in the same successor.
- 71. No record bounds how long a review may take; with a filter that slept 30 seconds it came after 25 to 30, with nothing said. Recommendation: a notice while it runs, C-g to give it up, and a limit, in a successor of UI-142.
- 72. Whether a Worktree whose filters gave other text confined is ever checked again. As built it is not: a new one is made. BR-80, Example 6, leaves it open. Recommendation: every review checks again, in a successor of BR-80.
- 73. A fork does not say which large files were left out: UC-97 does not cite UI-117. Recommendation: let it say so.
- 74. UC-97, 2b, says no Worktree is made where the fork's transcript cannot be created, but the main scenario makes the Worktree first; UI-143 has no words for it. Recommendation: put the order right, and a case in UI-143, "Cannot fork here: [transcript path] cannot be created."
- 75. What the model is told where bwrap is missing stands in no record. Recommendation: the words as built, "cannot run a command: bubblewrap (bwrap) is not installed", in a successor of IO-104.
- 76. IO-104 declares the argument `unconfined`, whose question is put off. Recommendation: do not offer it until the question is built.
- 77. C-c C-k while a Snapshot is saved says nothing, though UI-139 has "Stopped: [first message]". Recommendation: say so in a successor of UI-139.

## 83. An edit of the user's to an Extension's file that cannot be committed

Built so: nothing is written over it, and the reply is '[Extension] did not load: its file has changes that could not be committed.' **BR-17** settles that nothing is lost; the words are mine. Recommendation: keep them, and add them to the successors of UI-144 and IO-108.

## 84. Unsaved changes in the Extension's Buffer when the user runs emacs-as-harness-load-extension

Built so: the file on disk is shown and loaded, and nothing tells the user that their unsaved lines are not in it. Recommendation: offer to save first, as Emacs's own byte-compile-file does, by a case in a successor of UI-144.

## 85. A yes to that command with lines not yet in sight

A Conversation's question takes a yes only once the text's start and end were in sight (UI-116); the command takes it at once. Recommendation: leave it; the user ran the command for their own file.

## 86. Several Extensions not loaded at one start

**UI-134** gives one reply for each, and the echo area shows only the last; all are in *Messages*. Recommendation: one reply that names them all, by a case in its successor.

## 87. The user's own edit is committed when they load it

**UC-98**, 5b2, does not say so, and **UI-134**, case 17, takes it for granted. Recommendation: say it in the next successor of UC-98.

## 88. Emacs's own lock and auto-save files

A Buffer with unsaved text in a Worktree has .#a.el in the review, and a merge commits it to the Project's branch. Asked of the record keeper on 2026-12-26, before the close. Recommendation: lock files are left out of everything; auto-save files are taken as files Git ignores are; backup files stay ordinary files.

## 89. A question shown again because Emacs has changed

**BR-28**, Example 3, has the change shown again; nothing says why, so a user may think their key was not taken. Recommendation: 'Emacs has changed; read the question again.' in the echo area, by a case in a successor of UI-116.

## 90. A command that did not run, in the view

Where bubblewrap is missing, or a command was interrupted, the view shows 'run_command [command]' with no ending; only the model is told why (**UI-141**, 2, words only one that has ended). Recommendation: 'run_command [command]: [the error]', by a case in its successor.

## 91. A review that cannot be made because a filter is not to be seen confined

'Cannot review: fatal: cannot exec '…/strip.sh': No such file or directory.' is shown for a file that is there (**UI-142**, case 12, leaves [reason] open). Recommendation: say that the filter cannot be run confined, and name emacs-as-harness-command-readable.

## From the last run of the checks, 2026-12-26

92. A Worktree is removed while a Buffer of one of its files has unsaved text. The question does not name it; after a yes the Buffer stays with its text, and its file's folder is gone. Recommended: the question names files with unsaved changes in Emacs. (UI-133: The question before unmerged work is removed; BR-81: No Worktree with unmerged work is removed without the user's agreement.)
93. After a no to the question before another provider answers a resumed Conversation, nothing is said. Recommended: 'Not resumed.' (UI-138: The question before another provider answers a resumed Conversation.)
