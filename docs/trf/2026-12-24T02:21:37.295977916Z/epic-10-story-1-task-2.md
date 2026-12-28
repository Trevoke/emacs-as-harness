---
carried-out: 9cb784a, 347e5d9, a439847
---

In a graphical frame, the chart of an Artifact is a picture.

It comes right after epic-10-story-1-task-1.md, on which it rests.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** Tried on the copy of task 1, with some 45 lines more:

- `svg.el` makes the axes, bars, lines, and names; it writes "<", "&", and quotes in a name so that they are shown. `image-type-available-p` says whether Emacs shows SVG.
- The picture is put over the chart of characters as its `display` property. A terminal takes no notice of it and shows the characters, also where the same Emacs has frames of both kinds, and a copy of the Artifact's text has the chart in it. So the chart of characters is written always, and there is no second way to write an Artifact.
- 50 rows of 4 columns as bars took 0.04 s to draw and 0.05 s to show; 500 rows of 4 columns as lines 0.23 s and 0.08 s.
- After `load-theme` from light to dark, the picture kept the colours it was drawn with, and the text around it took the new ones.
- One number, a 0 alone, a number of 20 digits, and 0.0001 were drawn without an error.

## Steps

1. One function gives the SVG of the rows, the columns drawn, the kind, a width, a height, and the colours of its text, its lines, and its columns. Story 3 calls it again with the colours of a light background. (**UI-166: The Artifact of a table or a chart**, "In a graphical frame the chart is a picture"; **SG-4: Colours of an Artifact**, Recommended; **ADR-28: Draw an Artifact from data, not from a model's code**, Decision.)
   - The scale goes by steps of 1, 2, or 5 times a power of ten, five or so of them, from 0 or below it up to the highest number or above it, each with a thin line and its number in shadow.
   - Bars stand upright, those of a row side by side, those below 0 under its line. An empty cell has none, and breaks a line; a number alone between two breaks is a dot.
   - Names under it, at most 12 letters of each, and only every second, third, or so where they would run into each other. The table has them whole.
   - Names go through what the table's cells go through, since a character that no XML may have leaves the whole picture out. (**BR-92: Nothing in an Artifact is run**, Rule.) It refers to no file and no address.

2. Where a window that shows the Artifact is on a graphical frame, and Emacs shows SVG, the picture is put over the characters. It is as wide as the narrowest window, less a column, `:scale` 1, a third as high as wide, at most half the window's height, and at least 8 lines. (**UI-166**, "is as wide as the window, also where that changes".)

3. It is drawn anew where the width changes, as the characters are, and by `enable-theme-functions` and `disable-theme-functions` where the colours do. The file's unload function takes these off. (**SG-4**, "with colours for a light and for a dark background".)

4. Write these tests, and no more, each seen failing first:
   - The SVG of a table with bars, one of them below 0, one with lines and an empty cell, and a name with "<b>&" and U+0001: read back by `libxml-parse-xml-region` where Emacs has it, with as many bars and lines as there are, in the colours given, no `href` and no `image`, and the name as its characters.
   - With `display-graphic-p` and `image-type-available-p` answered yes: the `display` property stands over the chart alone, and the text of the Buffer is the same as without; answered no, there is none.
   - Another width, and another theme, give another picture.

5. QA.org: "- [ ] ★ In a graphical frame, the chart is a picture; change to a dark theme → its colours change with it. In a terminal (emacs -nw) the same chart is made of characters."

6. Run `elk test`, `elk test-4x`. Save pictures of a frame from within Emacs (knowledge base, "A frame can be saved as a picture from within Emacs"), light and dark, with bars, lines, four columns, and 50 rows, and look at them.

## Known, and left

- The picture is one line to Emacs: C-n goes past it in one step, and a window lower than the picture shows a part of it.
- A user who makes the text larger with C-x C-+ gets a picture with letters of the size before.
- A face the user changes by itself shows at the next width, or when the Artifact is opened again.
- The other letters of a script are drawn by the picture's library, which may choose another font than Emacs.
- Not run: a high-resolution screen, where `:scale` 1 may give a small picture.
- Over the picture of a line chart with several columns, the names keep the marks of the chart of characters, which the picture does not have.
- A graphical frame of an Emacs without SVG shows the characters, and under a proportional font the longest bars run past the window's edge.
- Under a proportional font the names of the table's columns and its numbers do not end at the same pixel.
- The picture, and the characters, stay narrow where the narrowest window was in another frame that is deleted or shows another Buffer, until a window in the frame that stays changes.
