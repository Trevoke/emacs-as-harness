---
carried-out: false
---

C-x C-s in an Artifact saves it as an Org file, or its chart as an SVG file.

It comes after epic-10-story-2-task-1.md, by which the Artifact's directory is right after a Worktree is removed. Start it once question 1 is answered: until then a saved file can run a function as it is opened.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** Tried in Emacs 31.1 with Org 9.8.7:

- `write-region` with MUSTBENEW t asks "File [file] already exists; overwrite anyway?" by itself, and signals `file-already-exists` where the answer is no. It keeps the file's modes and follows a link. With VISIT `silent` it says nothing of its own.
- What it signals holds the reason before the file's name: "No such file or directory", "Read-only file system", "File is a directory", "File already exists".
- `org-table-align` works in a temporary Buffer without org-mode, so none of the user's hooks run; it draws the rule, and puts columns of numbers to the right, as in the example of **IO-139**. 500 rows of 20 columns with 200 characters a cell took 0.3 s, also in Japanese and Hebrew.
- `emacs-as-harness--insert-text` writes the text's block with its commas, and `emacs-as-harness--unicode` takes out what UTF-8 cannot have, for which Emacs would else ask for a coding system.
- C-x C-s as Emacs has it does nothing in a Buffer without a file and without changes.
- The function that gives the chart's SVG takes the size of its letters from the frame. In a terminal that is 0.75 of a pixel, so nothing could be read in a file saved there.

## Steps

1. One function gives the Org text of an Artifact: the title, the text by `emacs-as-harness--insert-text`, the table by `org-table-align`, a form feed. In the names and the cells, "|" is "\vert{}", and a cell that begins with "=" or ":=" has U+200B before it; the title, names, and cells go through `emacs-as-harness--unicode`. What question 1 adds goes into this same function. (**IO-139: The file an Artifact is saved in**, Format and Each section; **IO-138: Canonical transcript message encoding**, Each field: text; **UC-104: Have a Conversation show a table or a chart**, Minimal guarantee.)

2. The function that gives the chart's SVG takes the size of its letters as an argument; the picture in the window gives it the frame's, as now. For a file it gets a fixed size, a fixed width and height, and the colours of a light background: those the four faces have by default for one, black, and a grey, whatever theme is on. With question 2, a white ground and the names of the columns stand in the file as well. It refers to no file. (**IO-139**, "The SVG has the colours of a light background, and refers to no other file"; **SG-4: Colours of an Artifact**, Recommended.)

3. A command of the Artifact's mode, at C-x C-s, asks with `read-file-name` 'Save the Artifact in file: ', starting from the Artifact's directory. Where the name ends in ".svg", in small letters or capitals, it writes the SVG, or without a chart says 'This Artifact has no chart to save.' and writes nothing; else the Org text. It writes with `write-region`, MUSTBENEW t, VISIT `silent`, as `utf-8-unix`, and says 'Saved: [file]' with `abbreviate-file-name`. On an error it says 'Not saved: [reason]', the reason being what stands before the file's name in a `file-error`, else the error's message. The Artifact stays as it is, and visits no file. (**UI-166: The Artifact of a table or a chart**, "C-x C-s saves it" and cases 1 to 3; **UC-104**, Main success scenario step 4 and Extension 4a; **BR-92: Nothing in an Artifact is run**, Rule, "until the user saves it".)

4. The line at the top gets its whole words: 'Shown by the model   RET Conversation · C-x C-s save · q close   [first message]'. (**UI-166**, its words.)

5. Write these tests, and no more, each seen failing first:
   - The file of the example of **IO-139**, character for character; and that of an Artifact with a text of the lines "* a" and "#+TBLFM: b", a name with "|", a cell "=1", a cell ":=1", and a character that is no Unicode.
   - C-x C-s by its key: the directory it starts from is the Worktree; 'Saved: …'; with a file there and the answer no, the file is as it was and the reply is 'Not saved: File already exists'; in a folder there is not, 'Not saved: No such file or directory'.
   - "a.SVG" with a chart, with a dark theme on and no graphical frame: read by `libxml-parse-xml-region`, it has the light colours, letters of the fixed size, and no `href`; without a chart, the reply, and no file.
   - Once question 1 is answered: a title "-*- NAME -*-" and a cell "src_NAME{x}", NAME-mode being a function of the test's; the file is opened and fontified, and the function is not called.

6. QA.org, under "Ask for a picture or a panel": "- [ ] ★ In a chart, C-x C-s, and a name such as lines.org → "Saved: …"; open the file: is the table as you would want it?" and "- [ ] The same with lines.svg, and open it in a browser. Can you read it?" Add IO-139 to the RECORDS of that heading, and "| C-x C-s | Artifact | save it as Org, or its chart as .svg |" to the table of keys.

7. Knowledge base, docs/knowledge-base/emacs-org-element.org, after "The agenda evaluates what an example block holds":

   ```
   ** What of a title and a table's cell runs in a saved Org file
   Source: local run on 2026-12-28 of the program above, with the pieces of text in a file "#+TITLE: [title]", an empty line, and a table with the piece in a cell, "=" and ":=" after U+200B; GNU Emacs 31.1 with Org 9.8.7.

   - A title with "-*- NAME -*-" or "-*- mode: NAME -*-" is the file's first line: Emacs calls NAME-mode as the file is opened, in place of org-mode, and asks nothing. "eval:" there was not run in batch; Emacs asks the user first.
   - "src_NAME{x}" in a title or a cell, src in small letters or capitals, calls NAME-mode as Org colours the file, as in any text.
   - In a cell and in a title Org runs no src_ with a header, no call_, and no macro that makes up a src_: its grammar allows none of them there.
   - A link to a picture on another machine is asked for by the export to HTML, and in a cell by the preview of pictures too.
   - U+200B between "-*" and "-", and between "src" and "_", keeps both from being called.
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
- Not run: a file on another machine; a browser.

## Questions, with recommendations

1. **IO-139** keeps a formula from running, and two other things run as the user opens the saved file, with nothing asked. A title such as "Notes -*- doctor -*-" is the file's first line, by which Emacs calls the function doctor-mode instead of opening it as Org; "src_doctor{x}" in the title, a name, or a cell does the same as Org colours the file. Only functions whose name ends in -mode can be called so. **UC-104**, Minimal guarantee, has "nothing the model wrote is run". Recommended, as a change of the record: the zero width space also stands within "-*-" in the title, and between "src" and "_" where a name and "{" or "[" follow, in small letters or capitals, in the title, the names, and the cells. Tried: neither is called then. It cannot be seen; someone who copies such a cell gets it along.
2. What the SVG file has beside the bars or lines. **IO-139** says "an SVG file of its chart", in the colours of a light background. Recommended: a white ground, without which its black letters cannot be read on a dark page; and, with several columns of numbers, their names over the chart, each in its colour, without which nobody can tell the columns apart; no title, since the file's name and the page it goes on say that. Tried with three columns, and looked at.
