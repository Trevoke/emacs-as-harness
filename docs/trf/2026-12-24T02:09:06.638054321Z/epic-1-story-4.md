---
reviewed: f4fcc4430651d1795bf21cd5899ea63ad71857f7
---

# Tasks

Tasks 1 to 5 are carried out and reviewed: the plans of the first two are in the folder 2026-12-23T20:56:31.471375944Z, those of tasks 3 and 4 in the folder 2026-12-23T22:27:47.156442068Z, with the user story's known gaps and rare cases, and that of task 5 in the folder 2026-12-24T01:06:59.533970532Z. The review owed is of task 6 alone.

## Task 6: Keep the inspection Tools out of minibuffers, password files, and encrypted files

describe_symbol and describe_key give an error for a Buffer that read_buffer is kept from; read_file gives one for a file auth-sources names or one named .gpg, and read_code passes over such a file. read_buffer has the check, which the others share. Every citation of BR-13, BR-46, and IO-54 in the code and the tests moves to its successor.

Records:
- ADR-17: Keep the harness's Tools out of minibuffers, Decision
- ADR-18: Keep the harness's Tools out of password files and encrypted files, Decision and Consequences
- BR-58: describe_symbol describes commands, functions and variables and refuses undeclared operations, Rule and Examples 3 and 4
- BR-59: read_file reads Project files and refuses undeclared operations, Rule and Example 4
- IO-55: Arguments and results of the inspection Tools, Each field: buffer and content, and the paragraph on the writer
- BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule
- UC-55: Get the model's answer in a Conversation, Main success scenario step 2
- ADR-15: Use what Emacs and its packages have before writing our own
