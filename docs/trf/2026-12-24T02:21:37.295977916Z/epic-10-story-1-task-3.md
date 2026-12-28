---
carried-out: 1a6f27d
---

The model is told which limit its table passes, and where.

**Start it only once the record stands** that `docs/proposals/table-limits-draft.org` proposes to supersede **IO-130: Arguments and result of show_artifact**. "The successor" below is that record: read it as it was accepted (`recs-db show`), since its words may differ from the draft's, and cite it by its identifier. It depends on no other task.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own**, and `emacs-as-harness--artifact-of` with its five helpers in emacs-as-harness-tools.el, as it stands. One function, `emacs-as-harness--artifact-limit`, has the words for all limits; the order in which faults are looked for is the order of the code. Nothing of Emacs's fits better.

## Steps

1. First commit, citations alone: IO-130 becomes the successor in emacs-as-harness-tools.el, test/emacs-as-harness-test.el, test/provider-end-to-end-test.el, and QA.org. One citation, over `emacs-as-harness--artifact-limit`, quotes words that the draft has no more: "[argument] is too long: [count], and at most [limit]"; it follows in step 2. Check each quoted phrase against the record.

2. The words and the order of the faults. (The successor, the paragraph on the writer; **UC-104: Have a Conversation show a table or a chart**, Extension 2a, "what is wrong and in which row".)
   - `emacs-as-harness--artifact-limit` says "[what] has [count] characters, and at most [limit]" for the title, the text, "the name of column [number]", and "row [number] of [name]"; rows and columns have words of their own.
   - After the title, the text, the kind of chart, and "table has no row" come the count of the columns, the length of the names, and the count of the rows, at most 500. Then the rows from the top, each looked at for the count of its cells and then for their lengths, so that the first row with a fault is told, whichever fault it is.
   - Last comes the chart: a table of one column, no column of numbers, more than 50 rows for bars.

3. What is no row, and what is a number. (The successor, Each field: row and cell.)
   - A line of "```" alone, or with a word after it, is left out before the names are read.
   - "−", U+2212, is a sign as "-" is. The number must be read as one below 0: `string-to-number` gives 0 for it as it is written.

4. Write these tests, and no more, each seen failing first: in the test of the faults, the new words, one line for each fault the successor names; a table with a cell too long in row 1 and a cell too many in row 2, and the other way round; 501 rows with bars, which tells of the 500. In the test of rows and cells, a table within "```" and "```text", and "−4" drawn below 0.

5. Run `elk test`, `elk test-4x`, and test/provider-end-to-end-test.el with the real model. Ask the real model once for bars of 80 rows, and once for a table with a cell of 300 characters, and see whether its next request is within the limits.

## Known, and left

- An Artifact of an earlier transcript is read by the new rules when it is opened again: a column with "−" in it that was text is a column of numbers then, and can be in the chart.
- Not run: any of this, before the record stands.
