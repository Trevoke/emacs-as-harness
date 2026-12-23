---
reviewed: false
---

# Tasks

What is built already: the agreement before another machine is used, kept by endpoint, with the words for the provider the defcustoms give; the reason where the user did not agree; the reply where no model is set; and a Conversation that keeps the endpoint and model it started with. Not yet: the list of providers and the check of its form, the choice, the name of a listed provider in the question and the reasons, and the key.

What Emacs has, as ADR-15 asks, was tried first: knowledge base, Emacs Lisp HTTP and JSON interfaces.

## Task 1: Keep a list of model providers, and name an entry out of its form

The user lists providers in a defcustom, which Customize shows field by field. Where an entry is out of its form, or two providers have one name, starting a Conversation names it, and creates no transcript. Emacs gives defcustom's types for the Customize Buffer; they do not say which field is wrong, so the harness checks the fields itself.

Records:
- DD-18: Model provider
- IO-43: The form of an entry in the list of providers
- UI-40: The reply where the list of providers has a bad entry
- UC-51: Inspect a project read-only, Extension 1d
- ADR-15: Use what Emacs and its packages have before writing our own

## Task 2: Name the provider in the question and the reasons

A request is made for a provider, listed or not, with its name, endpoint, and model. The question before another machine is used, and the reason where the user did not agree, name a listed provider by its name. Emacs's yes-or-no-p asks, as it does now.

Records:
- UI-47: The question before a provider on another machine is used
- UI-53: The reply where the model provider gives no answer, case 5
- DD-18: Model provider, name
- BR-51: Nothing goes to another machine without the user's agreement, Rule

## Task 3: Choose the provider as a Conversation starts

With a prefix argument, or where no model is set and a provider is listed, the harness asks which provider to use before it creates a transcript. The chosen one answers for as long as the Conversation is open, whatever becomes of the list. Emacs gives the prefix argument with interactive, and the choice with completing-read, its table kept in the order given as `emacs-as-harness--ask-which` does.

To look at in its plan: an end-to-end test with the real server listed as a provider.

Records:
- UC-51: Inspect a project read-only, Extensions 1a and 1b
- UC-54: Get the model's answer in a Conversation, Variation var 3
- BR-36: The default provider answers unless the user chooses another, Rule and Examples 1 to 3
- UI-31: The command that starts a Conversation
- UI-37: The reply where no model is set
- UI-39: The words that ask which model provider to use
- DD-18: Model provider

## Task 4: Send a listed provider its key

The harness calls the provider's key function for each request, once the user agreed to the provider, and sends the key in the Authorization header. Where the function asks for a passphrase, the Conversation is asking. Where it signals an error, is cancelled, or gives no string, nothing is sent, and the reason names the provider. The user's key function gets the key; Emacs gives them auth-source for it, which the harness itself does not call, since IO-43 has a function return the key.

To look at in its plan: the record keeper's answers to questions 1 and 2; `emacs-as-harness--noting-questions`, which Tools use for the same; a Conversation stopped while its key is asked for.

Records:
- IO-22: OpenAI-style raw API interaction messages, Format, Each field: key, and the paragraph on the Authorization header
- IO-43: The form of an entry in the list of providers, Each field: key-function
- DD-18: Model provider, keyFunction
- UI-53: The reply where the model provider gives no answer, case 6
- BR-48: Emacs asks the user nothing of its own accord while a model answers, Rule and Examples 4 and 6
- DD-20: Conversation status, asking

## Questions for the user story's batch

Tasks 1 to 3 do not wait for them, but for the case of question 3 in task 1. Task 4 waits for questions 1 and 2.

1. Where a key may show. UC-54, step 1, sends the messages; DD-18 has the key never in the defcustom, IO-36: Where agreements to providers are kept has it in no agreement, and IO-22 has the Authorization header sent only where the provider has a key. No record keeps it out of what the harness shows, or gives a model. Example: work answers HTTP 401 with the message "Incorrect API key: sk-made-up"; by UI-53, case 2, the notice shows it, `*Messages*` keeps it, and any model can read `*Messages*` with read_buffer. In the same way, while one Conversation's request is under way, another's model that asks describe_symbol for timer-list is given the text of the request, its key included, where the harness is not compiled. The decision left open: does a key go to its own provider and nowhere else, in everything the harness itself shows, writes, or gives? Recommendation: yes, as a business rule, with "[key]" in its place in a provider's message (UI-53, case 2), and the key held so that Emacs does not write it out with a timer. A variable or Buffer in which the user keeps a key stays as it is decided.
2. A key that no header can hold. UC-54, step 1, and Extension 1a: UI-53, case 6, gives 'no key for [provider name]' where the function signals an error or returns no string, and says nothing of a string with a line break, a space, or a letter such as é. Example: my-work-key reads the key from a file, and returns "sk-made-up" with a line break at its end; sent as it is, the line break ends the header early. The decision left open: does the harness take the key without what surrounds it, or treat it as no key? Recommendation: as no key, with the same reason and nothing sent, so that the harness never changes a key; it needs a change of UI-53, case 6.
3. A field the form does not have. UC-51, Extension 1d: IO-43, Format, has three fields after the name, and UI-40 has words for a field that is missing or of another type, none for one too many. Example: ("work" :endpoint "https://api.example.com/v1" :model "m" :key "sk-made-up"), or :key-funtion for :key-function; unnoticed, the request goes without a key, and in the first case the key stands in the defcustom, against DD-18. The decision left open: does the harness name such a field, or pass over it? Recommendation: name it, without its value: 'Fix work in emacs-as-harness-providers: it has a field :key, which is none of its form.' It needs a change of UI-40.

## Known gaps until later work

- Until task 3, a listed provider cannot be chosen, and with no model set the harness asks for one to be set.
- Until task 4, a provider that needs a key is sent none, and answers with an HTTP error.
- Until epic 2, the user reads which provider answers nowhere but in the question.

## Rare cases, for the user story's review or its questions

- auth-source keeps what it found, or that it found nothing, for two hours: a key changed in ~/.authinfo is used only after that, or once the user calls auth-source-forget-all-cached.
- A key function that keeps Emacs busy, or waits for a program outside Emacs such as pinentry, stops Emacs meanwhile, and the status stays running; C-g leaves the function, and there is no key.
- Where a passphrase is cancelled or wrong, Emacs shows a window of its own with what GnuPG said.
- Where the user is in a minibuffer of their own as the key function asks, Emacs refuses the question unless enable-recursive-minibuffers is set, and there is no key.
- A value of emacs-as-harness-providers that is no list gives Emacs's own error.
- A name that is empty or holds a line break can be listed, and is hard to choose.
- Where the endpoint defcustom holds no address, the provider the defcustoms give has no host name to choose it by.
