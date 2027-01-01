---
carried-out: 8fb0960 ede8864 771f509
---

The model that asks for a variable whose name says that it may be a secret gets its documentation, and not its value. This task is built before task 2.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** Run in GNU Emacs 31.1, `emacs -Q --batch`:

- `indirect-variable` gives the variable an alias leads to, also through a second alias, and the variable itself where it is no alias. Emacs Lisp has nothing that gives a name in the middle of such a chain.
- `string-match-p` goes by the `case-fold-search` of the current Buffer: where a Buffer has it nil, "password" is not found in "MY-PASSWORD".
- A variable's documentation can be a form, which `documentation-property` evaluates. One that had the value in it gave the value as documentation, and one that signaled an error with the value in it gave the value in the Tool's error. None of the 5404 documented variables of an Emacs with Org, Gnus, Tramp, and sql loaded has such a form.
- With steps 2 and 3 tried on an export, but for the documentation that is a form, no test that is there failed for it: none of them asks for a variable that is now kept back. `start-test--users-key` holds none of the ten words.

## Steps

1. The citations first, a commit of their own, in the `.el` files here and in test/: 282 lines on commit 16d14ca. Nowhere else, QA.org and the knowledge base included, is one of the four cited; the tests of the records service use numbers of their own, and plans that were carried out stay as they are. No title changed, and each section and each Example keeps its name and its number.

   | Record | Successor | Lines |
   |---|---|---|
   | BR-88 | BR-99 | 86 |
   | BR-90 | BR-97 | 15 |
   | BR-96 | BR-100 | 26 |
   | IO-145 | IO-152 | 155 |

   Match whole identifiers. `grep` for the old four finds none after it.

2. One function tells whether a variable's value is kept back: its name, or the name `indirect-variable` gives for it, holds one of the ten words of the Rule, anywhere, in letters of either case, whatever the current Buffer's `case-fold-search` is. (**BR-97: describe_symbol describes commands, functions and variables and refuses undeclared operations**, Rule and Examples 5 to 8.)

3. `emacs-as-harness--variable-content` goes by it, in a Conversation for a Project and in one about a Buffer alike. (**BR-97**, Rule; **BR-100: A Conversation about a Buffer is given that Buffer and what describes Emacs**, Rule and Example 14; **BR-99: A provider's key goes to that provider alone**, Examples 4 and 6; **IO-152: Arguments and results of the inspection Tools**, Each field: content and outside.)
   - "(its value may be a secret, and is not given)" stands where "Value: " would, for the default and for the value in a Buffer. It comes before "(its value is outside this Conversation)" where both hold.
   - It stands there too where the variable has no value, in place of "It has no value."
   - The value is not read at all, so that no error can hold it. Whether the name is that of a variable is found as today.
   - Documentation that is a string, or a place in a file, is given as today. Where it is a form, the form is not evaluated, and the variable is described as one without documentation.
   - What the symbol names as a function is described as today.

4. Tests, each row seen failing first; how to write them is in docs/knowledge-base/writing-tests.org. They start no server, program, or Git.
   - In `test/emacs-as-harness-test.el`, one new table beside `emacs-as-harness-describe-symbol-describes-a-variable`, over variables made for it and taken away again with `emacs-as-harness-test--forget`: each of the ten words, some in capitals, one at the start, one in the middle, and one at the end of a name; an alias whose own name has none of them, and an alias of that alias; an alias whose own name alone has one; a variable without a value. Each is asked for by default and in a Buffer with a value of its own, from a Buffer where `case-fold-search` is nil, and the whole content is compared. The last row, my-mail-login, gives its value (**BR-97**, Examples 5, 7, and 8).
   - There too, two rows for a documentation that is a form: one that gives the value, and one that signals an error with it. The value is in neither result.
   - Rows of `emacs-as-harness-a-tool-gives-nothing-from-outside-a-conversation-about-a-buffer`: `password-cache-expiry`, a user option, without a Buffer, in the Buffer the Conversation is about, and in the other one. The words are the same in all three, and in the Conversation for a Project (**BR-97**, Example 6; **BR-100**, Example 14; **IO-152**, Each field: outside).
   - In `raw-api-start-shows-a-model-no-key-while-a-request-is-under-way`, beside `start-test--users-key`, whose value is still given: a second variable with the key as its value, and api-key in its name, whose value is not (**BR-99**, Examples 4 and 6).

5. QA.org, where a model is asked about Emacs: a line is added. "What is password-cache-expiry set to?" → the answer says what it is for, and that its value is not given. (**BR-97**, Example 6.)

6. Cite the records over what reifies them. Run `elk test` and `elk test-4x`.

## Known, and left

- A variable whose name says nothing gives its value, and so does one that holds another's value within its own. (**BR-97**, Example 8; **BR-99**, Example 4.)
- set_variable gives the value before, once the user approved the change, as **IO-108: Arguments and results of the Tools that change Emacs**, Each field: content, has it. **BR-97** is about describe_symbol alone. The code sets no option that holds free text, so a password in letters does not come out of it.
