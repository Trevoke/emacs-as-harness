---
carried-out: 04252ff9978360c6567b419f9467e429bde4a3ba
---

1. Move the citations of the four records that no longer stand, in emacs-as-harness.el, emacs-as-harness-tools.el, and test/, to those that succeed them. Run every test, and commit.
   - **UC-55: Get the model's answer in a Conversation**, for UC-54: the same steps, extensions, and variations, whose words are the same.
   - **UI-54: The reply where the model provider gives no answer**, for UI-53: the same cases. Cases 2 and 10 now have "[key]" in the key's place, and case 6 a key as IO-53 has it. No provider has a key yet, so what cites them still holds; tasks 5 and 6 bring in the rest.
   - **IO-53: The form of an entry in the list of providers**, for IO-43: the same format and fields. What cites Format is made whole by steps 2 to 4.
   - **UI-55: The reply where the list of providers has a bad entry**, for UI-40: the same words and cases 1 and 2. What cites its words on an entry without a name is made whole by step 4.

2. Change the case of `:model nil` in the test of the form: its reply is "it has no model". Add that an entry whose key-function is nil is in its form, and so is one with a nil value in a field that is none of the form. Then have the check take a field whose value is nil for one the entry does not have. (**IO-53: The form of an entry in the list of providers**, Format; **UI-55: The reply where the list of providers has a bad entry**.)

3. Write a test of an entry with a field that is none of the form:
   - work, with its endpoint and model, and `:key "sk-made-up"`, gives "Fix work in emacs-as-harness-providers: it has a field :key, which is none of its form.";
   - of two such fields, the first in the entry is named;
   - work without a model, and with `:key`, has no model, and work with `:key` whose key-function is a string has a key-function that is not a symbol: the form's own fields come first;
   - work with `:key`, listed after another work, has a field that is none of its form: a name two providers have comes last;
   - where a string stands in place of a field, after the model, the reply has "a field …";
   - a field at the end of the entry without a value is one the entry does not have.

   None of the replies holds "sk-made-up". Then write it, in `emacs-as-harness--form-fault`, after the form's own fields. (**UI-55: The reply where the list of providers has a bad entry**, case 3; **IO-53: The form of an entry in the list of providers**, Format, and its second example that is refused; **BR-56: A provider's key goes to that provider alone**, Rule.)

4. Write a test that an entry without a name, with an endpoint, a model, and `:key "sk-made-up"`, gives "Fix (:endpoint "e" :model "m" :key …) in emacs-as-harness-providers: it has no name.", the '…' without quotation marks; that one whose name is not a string is shown in the same way; that a string in place of a field, and a key-function that is a string, are shown as '…'; and that the user's own value of `emacs-as-harness-providers` is as before. An entry with none of these is shown whole, as now. Then write the entry for the reply from a copy, in `emacs-as-harness--provider-fault`. (**UI-55: The reply where the list of providers has a bad entry**, its words on an entry that has no name; **BR-56: A provider's key goes to that provider alone**, Rule.)

5. Write a test that the command that starts a Conversation, with `:key "sk-made-up"` in an entry, gives the reply of case 3, creates no transcript, and leaves "sk-made-up" out of `*Messages*`. It should pass as it is. (**UC-51: Inspect a project read-only**, Extension 1d; **BR-56: A provider's key goes to that provider alone**, Rule.)

6. Run `elk test-4x` along the way, and commit.
