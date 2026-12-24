---
reviewed: f4fcc4430651d1795bf21cd5899ea63ad71857f7
---

# Tasks

Tasks 1 to 11 are carried out and reviewed; epic-1-story-1.md in the folder 2026-12-23T16:08:18.917196727Z names the folder of each, with the user story's known gaps and rare cases. The review owed is of task 12 alone.

## Task 12: Tell the user where a transcript cannot be created

Where the Session storage root cannot be made or written to, or the disk is full, the user reads which transcript could not be created, in place of Emacs's own error, and nothing is started. Every citation of UC-51 in the code and the tests moves to UC-56.

Records:
- UC-56: Inspect a project read-only, Main success scenario step 1 and Extension 1e
- UI-56: The reply where a transcript cannot be created
- IO-8: Canonical transcript filename, Format
- ADR-15: Use what Emacs and its packages have before writing our own
