---
reviewed: 186db65c8a683cd913e9fa62379581d6aa6e8df5
---

# Tasks

Task 1, keeping a list of model providers and naming an entry out of its form, is carried out at 5197737; its plan is in the folder 2026-12-23T22:27:47.156442068Z.

What Emacs has, as ADR-15 asks, was tried first: knowledge base, Emacs Lisp HTTP and JSON interfaces.

## Task 2: Name a field the form does not have

The places that cite UC-54, UI-53, UI-40, and IO-43, which no longer stand, are brought up to date. An entry with a field that is none of its form is named, with the field and without its value, and an entry without a name is shown without such values. A field whose value is nil is one the entry does not have.

Records:
- UI-55: The reply where the list of providers has a bad entry
- IO-53: The form of an entry in the list of providers
- BR-56: A provider's key goes to that provider alone, Rule, for what the reply shows
- UC-51: Inspect a project read-only, Extension 1d
- UC-55: Get the model's answer in a Conversation, and UI-54: The reply where the model provider gives no answer, for the citations

## Task 3: Name the provider in the question and the reasons

A request is made for a provider, listed or not, with its name, endpoint, and model. The question before another machine is used, and the reason where the user did not agree, name a listed provider by its name. Emacs's yes-or-no-p asks, as it does now.

Records:
- UI-47: The question before a provider on another machine is used
- UI-54: The reply where the model provider gives no answer, case 5
- DD-18: Model provider, name
- BR-51: Nothing goes to another machine without the user's agreement, Rule

## Task 4: Choose the provider as a Conversation starts

With a prefix argument, or where no model is set and a provider is listed, the harness asks which provider to use before it creates a transcript. The chosen one answers for as long as the Conversation is open, whatever becomes of the list. Emacs gives the prefix argument with interactive, and the choice with completing-read, its table kept in the order given as `emacs-as-harness--ask-which` does.

To look at in its plan: an end-to-end test with the real server listed as a provider.

Records:
- UC-51: Inspect a project read-only, Extensions 1a and 1b
- UC-55: Get the model's answer in a Conversation, Variation var 3
- BR-36: The default provider answers unless the user chooses another, Rule and Examples 1 to 3
- UI-31: The command that starts a Conversation
- UI-37: The reply where no model is set
- UI-39: The words that ask which model provider to use
- DD-18: Model provider

## Task 5: Ask a listed provider's function for its key

The harness calls the provider's key function for each request, once the user agreed to the provider. Where the function asks for a passphrase, the Conversation is asking. Whitespace around the key is dropped. Where the function signals an error, is cancelled, or gives no key, nothing is sent, and the reason names the provider. The key is held so that no printer of Emacs writes it out, with a timer or with any other variable; it is not sent yet. The user's function gets the key, from auth-source where the user keeps it there; the harness does not call auth-source, since IO-53 has a function return the key. string-trim drops the whitespace.

To look at in its plan: an uninterned symbol that has the key as its value, which neither cl-prin1 nor prin1 writes (knowledge base, Emacs Lisp HTTP and JSON interfaces, What Emacs writes of a key that is held); `emacs-as-harness--noting-questions`, which Tools use for their questions; a Conversation stopped while its key is asked for.

Records:
- IO-53: The form of an entry in the list of providers, Each field: key-function
- DD-18: Model provider, keyFunction
- UI-54: The reply where the model provider gives no answer, case 6
- BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule and Examples 4 and 6
- BR-56: A provider's key goes to that provider alone, Rule
- DD-20: Conversation status, asking

## Task 6: Leave the key out of the reasons

Where the provider's message, or an error of the harness itself, holds the key, the user reads "[key]" in its place, in the notice and in `*Messages*`. The key is replaced in the first line that is not blank, before that is cut to 200 characters. string-replace does it.

Records:
- UI-54: The reply where the model provider gives no answer, cases 2 and 10
- BR-56: A provider's key goes to that provider alone, Rule and Example 2
- UC-55: Get the model's answer in a Conversation, Extensions 1a and 3d

## Task 7: Send the key to its provider

The key goes with each request in the Authorization header, and only where the provider has one. The header is written as the request is sent, so that nothing that waits holds it.

To look at in its plan: `emacs-as-harness--http-post`, whose timers hold the text of the request; a test that describe_symbol gives timer-list without the key while a request is under way, and gives a variable of the user's that holds it; a local server that repeats the key in its error.

Records:
- IO-22: OpenAI-style raw API interaction messages, Format, Each field: key, and the paragraph on the Authorization header
- BR-56: A provider's key goes to that provider alone, Rule and Examples 1 to 4
- UC-55: Get the model's answer in a Conversation, Main success scenario step 1

## Questions for the user story's batch

None is open. The record keeper answered three:

- A key goes to its own provider alone, and "[key]" stands in its place in a provider's message (BR-56, and UI-54, cases 2 and 10).
- Whitespace around a key is no part of it; what then holds anything but visible ASCII characters is no key (IO-53, Each field: key-function, and UI-54, case 6).
- A field that is none of the form is named, without its value (UI-55, case 3).

## Known gaps until later work

- Until epic 2, the user reads which provider answers nowhere but in the question.

## Rare cases, for the user story's review or its questions

- A provider that repeats the key inside an ordinary answer has it in the transcript, and in what the user and the model read.
- auth-source keeps what it found, or that it found nothing, for two hours: a key changed in ~/.authinfo is used only after that, or once the user calls auth-source-forget-all-cached.
- A key function that keeps Emacs busy, or waits for a program outside Emacs such as pinentry, stops Emacs meanwhile, and the status stays running; C-g leaves the function, and there is no key.
- Where a passphrase is cancelled or wrong, Emacs shows a window of its own with what GnuPG said.
- Where the user is in a minibuffer of their own as the key function asks, Emacs refuses the question unless enable-recursive-minibuffers is set, and there is no key.
- A value of emacs-as-harness-providers that is no list gives Emacs's own error.
- An entry such as ("work" . "x"), a pair and no list, is said to have no name.
- A name that is empty or holds a line break can be listed, and is hard to choose.
- Where the endpoint defcustom holds no address, the provider the defcustoms give has no host name to choose it by.
- A lone string at the end of an entry with a name, such as ("work" :endpoint "e" :model "m" "sk-made-up"), is passed over: it is taken for a field without a value.
- Where a listed endpoint holds no address, the key function is called all the same; without a key the reason is "no key for work", and not that the endpoint cannot be reached. Nothing is sent either way.
- A key that holds a quotation mark or a backslash is written with a backslash before it where an error of the harness has it as data, and is not found there to be replaced.
- With debug-on-signal set, an error of the harness itself opens Emacs's debugger, whose *Backtrace* can hold the key.
- While a request is under way, describe_symbol gives the value of emacs-as-harness--requests cut short, and Emacs says in the echo area that cl-prin1 nests too deep: the functions in it lead to each other in a circle.

## Review

A fresh reviewer read the user story's work, 530cadd to d168130. The findings on an entry shown whole and on a repeated fixture were fixed by a fresh subagent, at b9c200b and 631dfcc. The record keeper's foreman, and no second reviewer, read those fixes, had an entry that is no list shown as '…' too, and ran every test, the real server's included. The finding that the code of task 7's step 2 stands in version control before its test was left: mending it would rewrite the history.

The reviewer's question, whether a model may read the minibuffer, was put to the record keeper, who answered no: TRF-42, BR-57, and IO-54. It is a task of user story 4's.
