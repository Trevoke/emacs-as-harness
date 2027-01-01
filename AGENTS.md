# How to work with this project

This project keeps records as the source of truth for its realization, and uses strict taxonomy and terminology. Speak using this language, refer to these concepts. Where a concept or a word is missing, first attempt to combine existing concepts, or build on top of it.

The records are the source of truth for the realization. The people working on the project, and their context, are the source of truth for the records; a record goes out of date when they move on and it does not, and bringing it back is theirs to direct. Make no record change on your own; make one only at the record keeper's direction.

## The record kinds

The records are kept in the records store, behind the records service at `http://127.0.0.1:4793`, and read with `recs-db`. A kind's standing (accepted) records are what `recs-db projection KIND` lists; `--proposed` lists the proposals instead. The kinds are UC, BR, DD, IO, UI, PERF, SG, UL, ADR, and BC.

- **Vision** — `docs/vision.org`, a single file: no projection, no identifiers.
- **Use case (UC)** — behaviour, workflow steps, triggers, extensions, and variations.
- **Business rule (BR)** — a general constraint and examples on either side of it.
- **Data description (DD)** — fields, types, lengths, and valid ranges.
- **I/O record (IO)** — encodings, syntaxes, and protocols crossing a boundary.
- **UI record (UI)** — what a person sees or operates, including wording shown to them.
- **Performance record (PERF)** — a time, rate, or volume bound on one use case.
- **Style guide record (SG)** — presentation rules.
- **Ubiquitous language (UL)** — what a term means, grouped under a bounded context.
- **Architectural decision (ADR)** — an internal design choice and why it was made.
- **Bounded context (BC)** — Session, Capability, and Workspace.

Where a category borrows its form, the knowledge base records the source:

- Ubiquitous language — `docs/knowledge-base/evans-ubiquitous-language.org`.
- Architectural decisions — `docs/knowledge-base/nygard-architecture-decision-records.org`.
- Use cases and triage — `docs/knowledge-base/cockburn-use-cases.org` and `docs/knowledge-base/cockburn-triage.md`.

With this AGENTS.md, copy those sources into `docs/knowledge-base/`.

## The realization modality

The harness is realized in Emacs Lisp. OpenCode skill text is added only if a need emerges.

## The records store (`recs-db`)

Set `RECS_SERVICE=http://127.0.0.1:4793` for every `recs-db` command. The client is `recs_db/recs-db`; on this machine, run it through a Guix container with both `elixir` and `erlang` so `escript` is available.

Its read commands are:

- `show ID`: a record, its text and its status.
- `search WORDS`: the records whose text holds the words.
- `uses ID`, `cites ID`, `cited-by ID`: the edges of a record.
- `lineage ID`: the records a record supersedes, and its successors.
- `context USE-CASE`: the neighbourhood of a use case.
- `projection KIND`: the standing records of a kind; `--proposed` lists its proposals.
- `proposals`, `proposal TRF-N`: the open proposals and a proposal.
- `check form FILE`, `check citations`: a proposal file as a dry run, and standing records that cite one no longer standing.

Proposal files live in `docs/proposals/`. Use `recs-db check form FILE` as a dry run, then `recs-db propose`, `recs-db revise`, or `recs-db accept` as appropriate. Nothing stands before the record keeper agrees.

Worktree tests use the worktree's own harness code and may share the records service on port 4793.

## How we test

There are three kinds of tests. Each has its own place.

- **Everyday tests**, in `test/`. They use no real outside system: no Git, no started program, no network, no real model. They use the shared doubles in `test/doubles.el`. Most tests are of this kind, and they run in an instant.
- **Acceptance tests**, in `test/use-cases/`. There is one for each use case, or close to it, and its file is named after the use case. It does what the user does, from the trigger to the success guarantee, and everything in it is real.
- **Integration tests**, in `test/integrations/`. There is one set for each outside system we work with, such as Git. They show that the real system does what our code counts on, and that its double answers as it does.

To place a test, take the first yes:

1. Does it follow a user through a whole use case? It is an acceptance test. Where that use case has one already, add to it only what belongs to the same story.
2. Can only the real outside system show what it claims? It is an integration test, in the set of that system.
3. Otherwise it is an everyday test. So are the extensions of a use case, unless 2 holds.

A second acceptance test for the same use case needs the record keeper's agreement.

Tests written before this rule are being moved to it. The knowledge base says how to write them: `writing-tests.org` and `test-doubles.org`.

## Choosing a record kind

Use `docs/knowledge-base/cockburn-triage.md`. Split mixed sentences first, then take the first yes:

1. Internal design or why, not observable by an outside actor: **ADR**.
2. What a person sees or operates, including shown wording: **UI**.
3. Encoding of data crossing a boundary or file: **IO**.
4. A number with a unit of time, rate, or volume bounding the system: **PERF**.
5. Fields, type, length, or valid range on its own: **DD**.
6. What a word means, with no value, actor, or occasion: **UL**, with a `BELONGS_TO` edge to its BC.
7. A general constraint with no actor and no occasion: **BR**.
8. What starts the use case: **UC trigger**.
9. A detectable condition and its handling: **UC extension**.
10. The same step done in different ways: **UC variation**.
11. An actor achieving a goal that moves the process forward: **UC step**.
12. None of these: leave a signal or open question; do not force a record.

The current service does not support Feature, User Workflow, or Message Catalog records. Do not create F, UW, or MSG records. Exact refusal wording belongs in UI, or in IO when a program reads it.

## Relationships between records

A use case may cite business rules, ubiquitous language, architectural decisions, and other use cases. An architectural decision may cite ubiquitous language and other architectural decisions. A ubiquitous language record belongs to one bounded context and may use other ubiquitous language records. A bounded context cites no record and names no other bounded context. Open each record with `recs-db show ID` before citing it.

## How to talk to the record keeper

Cite a record by its name and the sections that carry the claim. The first reference in a reply gives the full citation; later references may use its title. Frame questions with the relevant vision, use-case step, other records, business rule, a concrete example, and the one decision left open.

## Provenance

The repository analysis ran against commit `ee7f6114c1aaec7a0f7bd35e138632b6f3c8e190`, whose tree was empty. The first standing records were established through TRF-1 and TRF-2 on 2026-12-20.
