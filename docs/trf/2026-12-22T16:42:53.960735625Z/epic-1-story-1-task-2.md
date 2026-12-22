---
carried-out: 99af095013a8ff565465e3b2fce217db64689350
---

1. Define a canonical transcript writer that accepts a harness-generated session_id and writes `<session_id>.org` beneath `emacs-as-harness--session-root`. (**IO-8: Canonical transcript filename**, Format and Each field; **IO-9: Raw API session identifier generation**, Format and Each field; **DD-4: Session storage root defcustom**, SessionStorageRoot doc comment.)
2. Write one Org file with `#+TITLE: Conversation` followed by `* Messages`, `* Tool calls`, `* Approvals`, and `* Branches` in that order, with no section default. (**IO-4: Canonical Org transcript encoding**, Format and Each section; **ADR-1: Use an Org-native canonical transcript**, Decision.)
3. Add e-unit tests using mock-fs for file access to verify the filename, section order, and unchanged User source state. (**IO-8: Canonical transcript filename**, Example; **IO-4: Canonical Org transcript encoding**, Each section; **BR-5: User source state remains unchanged**, Rule and Example 2; **UL-6: User source state**, definition.)
4. Run the e-unit tests through elk and verify the transcript writer without changing User source state. (**ADR-3: Realize the harness in Emacs Lisp**, Decision; **BR-5: User source state remains unchanged**, Rule and Example 2; **ADR-2: Keep canonical transcripts outside the Project**, Consequences.)
