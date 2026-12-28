---
carried-out: cb290c2
---

C-x C-s in an Artifact saves it as an Org file, or its chart as an SVG file.

It comes after epic-10-story-2-task-1.md, by which the Artifact's directory is right after a Worktree is removed, and after epic-8-story-2-task-4.md, whose first line it writes too.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** Tried in Emacs 31.1 with Org 9.8.7:

- `write-region` with MUSTBENEW t asks "File [file] already exists; overwrite anyway?" by itself, and signals `file-already-exists` where the answer is no. It keeps the file's modes and follows a link. With VISIT `silent` it says nothing of its own.
- What it signals holds the reason before the file's name: "No such file or directory", "Read-only file system", "File is a directory", "File already exists".
- `org-table-align` works in a temporary Buffer without org-mode, so none of the user's hooks run; it draws the rule, and puts columns of numbers to the right, as in the example of **IO-144**. 500 rows of 20 columns with 200 characters a cell took 0.3 s, also in Japanese and Hebrew.
- `emacs-as-harness--insert-text` writes the text's block with its commas, and `emacs-as-harness--unicode` takes out what UTF-8 cannot have, for which Emacs would else ask for a coding system.
- `emacs-as-harness--map-src-commas` finds each place where a transcript's text gets a comma; given a function that inserts U+200B, it does what a title, a name, and a cell need.
- Files written by the steps below were opened with a title, a name, and a cell such as "-*- NAME -*-", "src_NAME{x}", "SRC,,_NAME[x]{y}", "src_NAME|{x}", and "src", ESC ( B, "_NAME{x}", and with a list of file-local variables in the text, with LC_ALL=C and C.UTF-8. NAME-mode was never called, and each was read in org-mode, as UTF-8, whole. The first example of **IO-144** came out character for character.
- C-x C-s as Emacs has it does nothing in a Buffer without a file and without changes.
- The function that gives the chart's SVG takes the size of its letters from the frame. In a terminal that is 0.75 of a pixel, so nothing could be read in a file saved there.

## Steps

1. One function gives the Org text of an Artifact: the first line, which is the constant a transcript has; the title; the text by `emacs-as-harness--insert-text`; the table by `org-table-align`; a form feed. (**IO-144: The file an Artifact is saved in**, Format and Each section; **IO-138: Canonical transcript message encoding**, Each field: text; **UC-104: Have a Conversation show a table or a chart**, Minimal guarantee, "nothing the model wrote is run".)
   - The title, the names, and the cells go through `emacs-as-harness--unicode`, and then get U+200B at each place of `emacs-as-harness--map-src-commas`. "-*-" in a title stays as it is: the first line is taken.
   - In the names and the cells "|" becomes "\vert{}" before that, since its "{" can end a "src_NAME" too; U+200B before "=" and ":=" comes last.

2. The function that gives the chart's SVG takes the size of its letters as an argument; the picture in the window gives it the frame's, as now. For a file, one function more puts its chart on a white ground, at a fixed size, with the names of the columns above it where there are several, each in its colour and shortened to its share of the width. The colours are those the four faces have by default on a light background, black, and a grey, whatever theme is on. The title is not in it, and it refers to no file. (**IO-144**, "The SVG has the chart on a white ground, in the colours of a light background", "their names stand above the chart in it, each in its colour", and "The title is not in it"; **SG-4: Colours of an Artifact**, Recommended.) The names go through what the names under the chart go through, since a character that no XML may have leaves the whole picture out.

3. A command of the Artifact's mode, at C-x C-s, asks with `read-file-name` 'Save the Artifact in file: ', starting from the Artifact's directory. Where the name ends in ".svg", in small letters or capitals, it writes the SVG, or without a chart says 'This Artifact has no chart to save.' and writes nothing; else the Org text. It writes with `write-region`, MUSTBENEW t, VISIT `silent`, as `utf-8-unix`, and says 'Saved: [file]' with `abbreviate-file-name`. On an error it says 'Not saved: [reason]', the reason being what stands before the file's name in a `file-error`, else the error's message. The Artifact stays as it is, and visits no file. (**UI-166: The Artifact of a table or a chart**, "C-x C-s saves it" and cases 1 to 3; **UC-104**, Main success scenario step 4 and Extension 4a; **BR-92: Nothing in an Artifact is run**, Rule, "until the user saves it".)

4. The line at the top gets its whole words: 'Shown by the model   RET Conversation · C-x C-s save · q close   [first message]'. (**UI-166**, its words.)

5. Write these tests, and no more, each seen failing first:
   - The file of the first example of **IO-144**, character for character; and that of an Artifact with a text of the lines "* a" and "#+TBLFM: b", a name with "|", a cell "=1", a cell ":=1", "src_x{y}" in the title, a name, and a cell, and a character that is no Unicode.
   - C-x C-s by its key: the directory it starts from is the Worktree; 'Saved: …'; with a file there and the answer no, the file is as it was and the reply is 'Not saved: File already exists'; in a folder there is not, 'Not saved: No such file or directory'.
   - "a.SVG" with a chart of two columns, with a dark theme on and no graphical frame: read by `libxml-parse-xml-region`, it has a white ground, the light colours, letters of the fixed size, both names and not the title, and no `href`; with a chart of one column, no name above it; without a chart, the reply, and no file.
   - A file with the title "-*- NAME -*-" and a cell "src_NAME{x}", NAME-mode being the test's own, opened in an Emacs of its own as epic-8-story-2-task-4.md opens a transcript, in the same test's way: it is in org-mode, and NAME-mode was not called.

6. QA.org, under "Ask for a picture or a panel": "- [ ] ★ In a chart, C-x C-s, and a name such as lines.org → "Saved: …"; open the file: is the table as you would want it?" and "- [ ] The same with lines.svg, and open it in a browser. Can you read it?" Add IO-144 to the RECORDS of that heading, and "| C-x C-s | Artifact | save it as Org, or its chart as .svg |" to the table of keys.

7. Knowledge base, docs/knowledge-base/emacs-org-element.org, after "The agenda evaluates what an example block holds":

   ```
   ** What of a title and a table's cell runs in an Org file
   Source: local runs on 2026-12-28, the pieces of text of the program above put in "#+TITLE: [title]" and in a cell of a table; GNU Emacs 31.1 with Org 9.8.7.

   - "-*- NAME -*-" or "-*- mode: NAME -*-" in a title that is the file's first line has Emacs call NAME-mode as the file is opened, in place of org-mode, and nothing is asked. Under another first line it is text.
   - "src_NAME{x}" in a title or a cell, src in small letters or capitals, calls NAME-mode as Org colours the file, as in any text. U+200B between "src" and "_" keeps it from that.
   - In a title and in a cell Org runs no src_ with a header, no call_, and no macro that makes up a src_: its grammar allows none of them there. A cell's formula runs, but for U+200B before its "=" or ":=".
   - A link to a picture on another machine is asked for by the export to HTML, and in a cell by the preview of pictures too.
   ```

   And in docs/knowledge-base/showing-data.org: "`write-region` with MUSTBENEW t asks before it replaces a file, and signals file-already-exists where the user says no; the reason of a file-error is the last of its strings before the file's name. Seen 2026-12-28 in Emacs 31.1."

8. Run `elk test`, `elk test-4x`. Open a saved SVG in a browser, or in Emacs with a dark theme, and look at it: bars, lines, four columns.

## Known, and left

- A file that is replaced is written over in place, with no copy of the old one ("lines.org~"); where the disk is full halfway, what was there is gone. The user agreed to replace it.
- A character that cannot be seen is written as it is, where the Artifact shows its number.
- A cell with the minus sign U+2212 does not count as a number for Org, which can put such a column to the left.
- A user's own colours for the four faces are not in the SVG: they may be made for a dark background.
- A file saved in the Worktree is one more change in the review, and is merged with the others.
- C-x C-w is Emacs's own: it makes the Artifact's Buffer one of a file, with the characters of the chart.
- Diary lines in a saved file, "<%%(…)>", run in the agenda where the user adds the file to it, as in a transcript.
- A link to a picture on another machine, in a title or a cell, is asked for where the user exports the file to HTML, or has Org show its pictures.
- U+200B goes along where someone copies such a cell.
- Not run: a file on another machine; a browser; the test suite.
