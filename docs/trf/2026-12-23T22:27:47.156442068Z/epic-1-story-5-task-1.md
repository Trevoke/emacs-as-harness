---
carried-out: 5197737176b8715b03359f9d2e47ef5e50189f09
---

1. Write a test that `emacs-as-harness-providers` is a defcustom that lists nothing by default, and that its type takes an entry as the record's example has it, one without a key function, one whose fields are in another order, and one whose key function is not defined yet. Then declare it beside the model defcustom in emacs-as-harness.el, as a list of entries, each a name with a plist of the three fields, `symbol` the type of the key function. (**DD-18: Model provider**; **IO-43: The form of an entry in the list of providers**, Format and Each field; knowledge base, Emacs Lisp HTTP and JSON interfaces, What the types of defcustom tell of a wrong value.)

2. Write a test that in a Project, with an entry named work that has no model, `emacs-as-harness-start-conversation` says "Fix work in emacs-as-harness-providers: it has no model.", asks for no message, and creates no transcript; and that it does so whether a model is set or not. In no Project, the reply is that there is none. With every entry in its form and a model set, the Conversation starts as before, with the provider the defcustoms give. Then have the command check the list after it has found the Project, and before it looks at the model. (**UI-40: The reply where the list of providers has a bad entry**; **UC-51: Inspect a project read-only**, Extensions 1c and 1d; **BR-36: The default provider answers unless the user chooses another**, Example 1; **UI-34: The reply where there is no Project**.)

   The check is a function of its own, `emacs-as-harness--provider-fault`, which returns the text of the reply, or nil where there is no fault: the command that starts a Conversation that can edit will call it too. (**UI-40: The reply where the list of providers has a bad entry**.)

3. Write a test of the function with one entry for each fault, in the order name, endpoint, model, key-function:
   - an entry without an endpoint, and one without a model, have none, by that field's name;
   - an endpoint or a model that is not a string, and a key-function that is not a symbol, are "not a string" and "not a symbol";
   - an entry without a name, one whose name is not a string, and one that is no list at all are named by the entry whole, as Emacs Lisp writes it;
   - of an entry with two faults, the first in that order is told, and of two entries with a fault, the first one's.

   Then write what is missing. (**UI-40: The reply where the list of providers has a bad entry**, its words and case 1; **IO-43: The form of an entry in the list of providers**, Format, and its example that is refused.)

4. Write a test that two entries named work give "Fix work in emacs-as-harness-providers: it names two providers.", and that an entry with the host name of the endpoint defcustom does where a model is set, and does not where none is. Then compare each name with those before it, the one the defcustoms give first, its name read with `emacs-as-harness--endpoint-address`. (**UI-40: The reply where the list of providers has a bad entry**, case 2; **IO-43: The form of an entry in the list of providers**, Each field: name; **DD-18: Model provider**, name.)

5. Leave an entry with a field the form does not have as it is, without a test: whether it is told of is with the record keeper (epic-1-story-5.md, question 3).

6. Run `elk test-4x` along the way, and commit.
