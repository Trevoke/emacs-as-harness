;;; emacs-as-harness-artifacts.el --- Show an Artifact beside its Conversation -*- lexical-binding: t -*-

;; Copyright (C) 2026 Aldric Giacomoni

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Code:

; ADR-16: Build the harness's own features as Extensions, Decision
(require 'cl-lib)
(require 'color)
(require 'org-table)
(require 'svg)
(require 'subr-x)
(require 'emacs-as-harness)
(require 'emacs-as-harness-escape)
(require 'emacs-as-harness-views)

; SG-4: Colours of an Artifact, "a face the user can customize" and Recommended
(defface emacs-as-harness-series-1
  '((((background light)) :foreground "#2f6fd0") (t :foreground "#7aa8f0"))
  "The first column of numbers in the chart of an Artifact."
  :group 'emacs-as-harness)

(defface emacs-as-harness-series-2
  '((((background light)) :foreground "#b35900") (t :foreground "#ffb066"))
  "The second column of numbers in the chart of an Artifact."
  :group 'emacs-as-harness)

(defface emacs-as-harness-series-3
  '((((background light)) :foreground "#7a4fb5") (t :foreground "#b99aea"))
  "The third column of numbers in the chart of an Artifact."
  :group 'emacs-as-harness)

(defface emacs-as-harness-series-4
  '((((background light)) :foreground "#2e7d32") (t :foreground "#81c784"))
  "The fourth column of numbers in the chart of an Artifact."
  :group 'emacs-as-harness)

; SG-4: Colours of an Artifact, "the columns, in turn"
(defconst emacs-as-harness-artifacts--faces
  '(emacs-as-harness-series-1 emacs-as-harness-series-2
                              emacs-as-harness-series-3 emacs-as-harness-series-4))

(defvar-local emacs-as-harness-artifacts--drawn nil
  "The Artifact the Buffer shows, and the width it was drawn at, as a cons")

(defvar-local emacs-as-harness-artifacts--pictured nil
  "The size of the picture that stands in the Buffer, as a cons, or nil")

; UI-166: The Artifact of a table or a chart, "RET in it goes to the field" and "q closes it"
; UI-166: The Artifact of a table or a chart, "C-c C-k, C-c C-f, and C-c C-r run them there as in the view, but C-c C-k answers no question"
; UI-166: The Artifact of a table or a chart, "C-x C-s saves it"
(defvar-keymap emacs-as-harness-artifacts-mode-map
  :doc "Keys of an Artifact."
  "C-c C-k" #'emacs-as-harness-stop-conversation
  "C-c C-f" #'emacs-as-harness-fork-conversation
  "C-c C-r" #'emacs-as-harness-review
  "C-x C-s" #'emacs-as-harness-artifacts-save
  "RET" #'emacs-as-harness-artifacts-conversation
  "q" #'emacs-as-harness-artifacts-close)

; IO-151: What an Extension can do with a Conversation, Each field: at
(defun emacs-as-harness-artifacts--session-id ()
  "The session_id of the Conversation of the Artifact in the current Buffer"
  emacs-as-harness--shows-session-id)

; UI-166: The Artifact of a table or a chart, "in a read-only buffer of its own"
; BR-92: Nothing in an Artifact is run, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
(define-derived-mode emacs-as-harness-artifacts-mode special-mode "Artifact"
  "Mode of a Buffer that shows an Artifact of a Conversation."
  :interactive nil
  (setq-local truncate-lines t
              buffer-undo-list t
              bidi-paragraph-direction 'left-to-right
              font-lock-function #'ignore
              ; UI-176: The reply once a Conversation is stopped, case 2
              emacs-as-harness-session-id-at-point-function
              #'emacs-as-harness-artifacts--session-id)
  (add-hook 'window-size-change-functions #'emacs-as-harness-artifacts--resize nil t)
  ; UI-166: The Artifact of a table or a chart, "is as wide as the window": also once the narrowest one is gone
  (add-hook 'window-configuration-change-hook #'emacs-as-harness-artifacts--resize nil t)
  ; UI-173: The view of one Conversation, "which is also the directory given first where an Artifact of such a Conversation is saved"
  (add-hook 'post-command-hook #'emacs-as-harness-views--keep-directory nil t))

; UI-166: The Artifact of a table or a chart, "q closes it"
(defun emacs-as-harness-artifacts-close ()
  "Close the Artifact."
  (interactive nil emacs-as-harness-artifacts-mode)
  (quit-window t))

; UI-166: The Artifact of a table or a chart, "RET in it goes to the field of the Conversation's view, which it opens where it was closed"
(defun emacs-as-harness-artifacts-conversation ()
  "Go to the field of the view of the Artifact's Conversation."
  (interactive nil emacs-as-harness-artifacts-mode)
  (emacs-as-harness-views-open emacs-as-harness--shows-session-id)
  (goto-char (point-max)))

;;; Drawing

; BR-92: Nothing in an Artifact is run, "shown as the characters they are"
; A text that grows, in an ordinary Emacs Buffer, A right-to-left value is drawn in its place with a mark after it
; Showing a table or a chart in Emacs, What a large table costs to draw
(defun emacs-as-harness-artifacts--characters (text)
  "TEXT, one line, as the characters it holds"
  (if (string-match-p "[^ -~]" text)
      (bidi-string-mark-left-to-right (emacs-as-harness-escape-unseen text))
    text))

(defun emacs-as-harness-artifacts--gap (column)
  "Insert blanks up to COLUMN, wherever Emacs has come to"
  (insert (propertize "  " 'display `(space :align-to ,column))))

; UI-166: The Artifact of a table or a chart, "the table, its names over a line, with columns of numbers to the right"
; SG-4: Colours of an Artifact, Recommended
; Showing a table or a chart in Emacs, What a large table costs to draw
(defun emacs-as-harness-artifacts--insert-table (names rows)
  "Insert the table of ROWS under NAMES"
  (let* ((lines (mapcar (lambda (row)
                          (mapcar (lambda (cell)
                                    (let ((shown (emacs-as-harness-artifacts--characters cell)))
                                      (cons shown (string-width shown))))
                                  row))
                        (cons names rows)))
         (right (cl-loop for column below (length names)
                         collect (emacs-as-harness--artifact-numbers-p rows column)))
         (widths (cl-loop for column below (length names)
                          collect (cl-loop for line in lines
                                           maximize (max 1 (cdr (nth column line)))))))
    (cl-loop
     for line in lines
     for first = t then nil
     do (let ((at 0)
              (end 0))
          (cl-loop for (cell . width) in line
                   for wide in widths
                   for to-the-right in right
                   for start = (if to-the-right (- (+ at wide) width) at)
                   do (when (and (< 0 width) (< end start))
                        (insert (propertize (make-string (- start end) ?\s)
                                            'display `(space :align-to ,start)))
                        (setq end start))
                   (insert (if first (propertize cell 'face 'bold) cell))
                   (setq end (+ end width)
                         at (+ at wide 3))))
     (insert "\n")
     (when first
       (insert (propertize (mapconcat (lambda (wide)
                                        (make-string wide (if (char-displayable-p ?─) ?─ ?-)))
                                      widths "   ")
                           'face 'shadow)
               "\n")))))

; SG-4: Colours of an Artifact, "a colour of its own", also where no colour is seen
(defun emacs-as-harness-artifacts--marks ()
  "The marks of the lines of a chart, one for each column, in turn"
  (if (char-displayable-p ?•) '("•" "+" "×" "○") '("*" "+" "x" "o")))

; UI-166: The Artifact of a table or a chart, "their names stand over the chart, each in its colour"
(defun emacs-as-harness-artifacts--insert-legend (names series marks)
  "Insert the names of the columns of SERIES, where there are several.
MARKS, where not nil, stand before the names, one each."
  (when (cdr series)
    (insert (mapconcat
             (pcase-lambda (`(,column ,face ,mark))
               (propertize (concat (and mark (concat mark " "))
                                   (emacs-as-harness-artifacts--characters (nth column names)))
                           'face face))
             (cl-loop for column in series
                      for face in emacs-as-harness-artifacts--faces
                      for index from 0
                      collect (list column face (nth index marks)))
             "   ")
            "\n\n")))

(defun emacs-as-harness-artifacts--bounds (rows series)
  "The lowest and the highest number of the columns SERIES of ROWS, 0 among them"
  (let ((numbers (cl-loop for row in rows
                          append (delq nil (mapcar (lambda (column)
                                                     (emacs-as-harness--artifact-number
                                                      (nth column row)))
                                                   series)))))
    (cons (float (apply #'min 0 numbers)) (float (apply #'max 0 numbers)))))

; UI-166: The Artifact of a table or a chart, "made of characters"
(defun emacs-as-harness-artifacts--bar (eighths face)
  "A bar of EIGHTHS eighths of a column, in FACE"
  (let ((whole (/ eighths 8))
        (rest (% eighths 8))
        (blocks (char-displayable-p ?█)))
    (propertize (concat (make-string whole (if blocks ?█ ?#))
                        (cond ((= rest 0) "")
                              (blocks (string (aref " ▏▎▍▌▋▊▉" rest)))
                              ((< 3 rest) "#")
                              (t "")))
                'face face)))

; UI-166: The Artifact of a table or a chart, Example, in a terminal
; SG-4: Colours of an Artifact, Recommended
(defun emacs-as-harness-artifacts--insert-bars (rows series width)
  "Insert bars of the columns SERIES of ROWS, in WIDTH columns"
  (pcase-let* ((`(,low . ,top) (emacs-as-harness-artifacts--bounds rows series))
               (span (if (= top low) 1.0 (- top low)))
               (labels (mapcar (lambda (row) (emacs-as-harness-artifacts--characters (car row)))
                               rows))
               (label (min 30 (/ width 3) (apply #'max (mapcar #'string-width labels))))
               (number (cl-loop for row in rows
                                maximize (cl-loop for column in series
                                                  maximize (string-width (nth column row)))))
               (room (max 10 (- width label number 4)))
               ; UI-166: The Artifact of a table or a chart, "made of characters": one scale above 0 and below
               (scale (/ room span))
               (below (round (* scale (- low)))))
    (cl-loop
     for row in rows
     for name in labels
     do (cl-loop
         for column in series
         for face in emacs-as-harness-artifacts--faces
         for first = t then nil
         for value = (emacs-as-harness--artifact-number (nth column row))
         do (insert (truncate-string-to-width (if first name "") label nil ?\s "…"))
         (emacs-as-harness-artifacts--gap (+ 2 label))
         (cond
          ((not value))
          ((< value 0)
           (let ((whole (round (* scale (- value)))))
             (insert (make-string (- below whole) ?\s)
                     (emacs-as-harness-artifacts--bar (* 8 whole) face))))
          (t (insert (make-string below ?\s)
                     (emacs-as-harness-artifacts--bar (round (* 8 scale value)) face))))
         (when value
           (insert (if (= value 0) (make-string below ?\s) " ")
                   (propertize (nth column row) 'face 'shadow)))
         (insert "\n"))
     (when (cdr series)
       (insert "\n")))))

(defun emacs-as-harness-artifacts--say (number)
  "NUMBER as it stands beside a chart"
  (if (and (< (abs number) 1e12) (= number (truncate number)))
      (format "%d" number)
    (format "%g" number)))

; UI-166: The Artifact of a table or a chart, "made of characters"
; SG-4: Colours of an Artifact, Recommended
(defun emacs-as-harness-artifacts--insert-line (rows series width)
  "Insert a line for each of the columns SERIES of ROWS, in WIDTH columns"
  (pcase-let* ((`(,low . ,top) (emacs-as-harness-artifacts--bounds rows series))
               (span (if (= top low) 1.0 (- top low)))
               (high 12)
               (count (length rows))
               (edge (max (length (emacs-as-harness-artifacts--say top))
                          (length (emacs-as-harness-artifacts--say low))))
               (room (max 10 (- width edge 4)))
               (grid (cl-loop repeat high collect (make-vector room nil)))
               (bar (if (char-displayable-p ?│) "│" "|")))
    (cl-flet ((across (row)
                (if (= count 1) 0 (round (* row (1- room)) (1- count))))
              (put (x value dot)
                (aset (nth (round (* (1- high) (/ (- top value) span))) grid) x dot)))
      (cl-loop
       for column in series
       for face in emacs-as-harness-artifacts--faces
       for mark in (emacs-as-harness-artifacts--marks)
       for dot = (propertize mark 'face face)
       do (cl-loop
           for (row next) on rows
           for index from 0
           for value = (emacs-as-harness--artifact-number (nth column row))
           for after = (and next (emacs-as-harness--artifact-number (nth column next)))
           when value
           do (let ((from (across index)))
                (put from value dot)
                (when after
                  (let ((to (across (1+ index))))
                    (cl-loop for x from (1+ from) below to
                             do (put x (+ value (* (- after value) (/ (- x from) (float (- to from)))))
                                     dot))))))))
    (cl-loop
     for marks in grid
     for y from 0
     do (let ((words (cond ((= y 0) (emacs-as-harness-artifacts--say top))
                           ((= y (1- high)) (emacs-as-harness-artifacts--say low))
                           (t ""))))
          (insert (propertize (concat (string-pad words edge nil t) " " bar " ") 'face 'shadow)))
     (cl-loop for dot across marks
              do (insert (or dot " ")))
     (delete-horizontal-space t)
     (insert "\n"))
    (let ((first (truncate-string-to-width
                  (emacs-as-harness-artifacts--characters (car (car rows)))
                  (/ room 2) nil nil "…"))
          (last (truncate-string-to-width
                 (emacs-as-harness-artifacts--characters (car (car (last rows))))
                 (1- (/ room 2)) nil nil "…")))
      (insert (make-string (+ edge 3) ?\s) first)
      (when (cdr rows)
        (insert (make-string (max 1 (- room (string-width first) (string-width last))) ?\s)
                last))
      (insert "\n"))))

;;; The chart as a picture

; UI-166: The Artifact of a table or a chart, "In a graphical frame the chart is a picture"
(defun emacs-as-harness-artifacts--letters (name)
  "How many times the size of a letter NAME is taken to be wide"
  (cl-loop for letter across name
           sum (* (char-width letter)
                  (cond ((memq letter '(?M ?W ?m)) 1.0)
                        ((eq (get-char-code-property letter 'general-category) 'Lu) 0.8)
                        (t 0.62)))))

; BR-92: Nothing in an Artifact is run, Rule
; UI-166: The Artifact of a table or a chart, "In a graphical frame the chart is a picture"
; SG-4: Colours of an Artifact, Recommended
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; ADR-28: Draw an Artifact from data, not from a model's code, Decision
; A picture over a chart of characters
(defun emacs-as-harness-artifacts--picture (rows series kind width height size colours)
  "The SVG of the chart of KIND of the columns SERIES of ROWS, WIDTH by HEIGHT.
SIZE is that of its letters.
COLOURS gives, as a property list, :text for the names, :lines for the lines
behind the chart and their numbers, and :columns, one for each column in turn."
  (pcase-let*
      ((`(,low . ,top) (emacs-as-harness-artifacts--bounds rows series))
       (span (if (= top low) 1.0 (- top low)))
       (power (expt 10.0 (floor (log span 10))))
       (step (seq-find (lambda (step) (<= (/ span step) 5))
                       (mapcar (lambda (times) (* times power)) '(0.2 0.5 1 2 5))
                       (* 10 power)))
       (low (* step (floor (/ low step))))
       (top (if (= top low) (+ low step) (* step (ceiling (/ top step)))))
       (numbers (cl-loop for n from (round (/ low step)) to (round (/ top step))
                         collect (cons (* n step)
                                       (emacs-as-harness-artifacts--say (* n step)))))
       (left (+ 10 (* 0.62 size (cl-loop for (_ . words) in numbers
                                         maximize (length words)))))
       (across (max 1.0 (- width left size)))
       (down (max 1.0 (- height (* 2.7 size))))
       (count (length rows))
       (bars (equal kind "bars"))
       (slot (/ across (float count)))
       (apart (if bars slot (/ across (float (max 1 (1- count))))))
       (names (mapcar (lambda (row)
                        (substring-no-properties
                         (truncate-string-to-width
                          (emacs-as-harness-artifacts--characters (car row)) 12 nil nil "…")))
                      rows))
       (every (max 1 (ceiling (/ (* size
                                    (+ 0.62 (* (if bars 1 1.5)
                                               (apply #'max (mapcar #'emacs-as-harness-artifacts--letters
                                                                    names)))))
                                 apart))))
       (svg (svg-create width height))
       (text-colour (plist-get colours :text))
       (line-colour (plist-get colours :lines)))
    (cl-flet ((y (value) (+ size (* down (/ (- top value) (- top low)))))
              (x (index) (cond (bars (+ left (* slot (+ index 0.5))))
                               ((= count 1) (+ left (/ across 2)))
                               (t (+ left (* apart index))))))
      (pcase-dolist (`(,value . ,words) numbers)
        (svg-line svg left (y value) (+ left across) (y value)
                  :stroke line-colour :stroke-width 0.5)
        (svg-text svg words :x (- left 6) :y (+ (y value) (* 0.35 size))
                  :font-size size :font-family "sans-serif"
                  :fill line-colour :text-anchor "end"))
      (cl-loop for name in names
               for index from 0
               when (= 0 (% index every))
               do (svg-text svg name
                            :x (x index) :y (- height (* 0.4 size))
                            :font-size size :font-family "sans-serif" :fill text-colour
                            :text-anchor (cond (bars "middle")
                                               ((= index 0) "start")
                                               ((= index (1- count)) "end")
                                               (t "middle"))))
      (cl-loop
       for column in series
       for colour in (plist-get colours :columns)
       for nth from 0
       for values = (mapcar (lambda (row)
                              (emacs-as-harness--artifact-number (nth column row)))
                            rows)
       do (if bars
              (let ((wide (/ (* 0.7 slot) (length series))))
                (cl-loop for value in values
                         for index from 0
                         when value
                         do (svg-rectangle svg
                                           (+ left (* slot (+ index 0.15)) (* nth wide))
                                           (y (max value 0))
                                           wide (abs (- (y value) (y 0)))
                                           :fill colour)))
            (let ((run nil))
              (cl-loop for (value . more) on values
                       for index from 0
                       do (when value
                            (push (cons (x index) (y value)) run))
                       (when (and run (not (and value more)))
                         (if (cdr run)
                             (svg-polyline svg (nreverse run)
                                           :stroke colour :stroke-width 2 :fill "none")
                           (svg-circle svg (car (car run)) (cdr (car run)) 3 :fill colour))
                         (setq run nil)))))))
    svg))

(defun emacs-as-harness-artifacts--colour (face frame)
  "The colour of the text of FACE in FRAME, as SVG takes it"
  (let ((colour (face-foreground face frame 'default)))
    (if (and colour (string-match-p "\\`#[0-9a-fA-F]+\\'" colour))
        colour
      (apply #'color-rgb-to-hex
             (append (or (and colour (not (string-prefix-p "unspecified" colour))
                             (color-name-to-rgb colour frame))
                        '(0 0 0))
                    '(2))))))

; UI-166: The Artifact of a table or a chart, "in a terminal, or where Emacs shows no SVG, it is made of characters"
(defun emacs-as-harness-artifacts--graphical ()
  "The windows that show the current Buffer and can show a picture"
  (and (image-type-available-p 'svg)
       (seq-filter (lambda (window) (display-graphic-p (window-frame window)))
                   (get-buffer-window-list nil nil t))))

; UI-166: The Artifact of a table or a chart, "is as wide as the window"
(defun emacs-as-harness-artifacts--picture-size (width)
  "The width and height of the picture in a window of WIDTH columns, or nil"
  (when-let* ((windows (emacs-as-harness-artifacts--graphical))
              (frame (window-frame (car windows))))
    (let ((wide (* (1- width) (frame-char-width frame))))
      (cons wide
            (max (* 8 (frame-char-height frame))
                 (min (/ wide 3)
                      (/ (apply #'min (mapcar (lambda (window) (window-body-height window t))
                                              windows))
                         2)))))))

; SG-4: Colours of an Artifact, "a face the user can customize, with colours for a light and for a dark background"
(defun emacs-as-harness-artifacts--image (artifact size)
  "The picture of the chart of ARTIFACT, of SIZE, in the colours of its frame"
  (let ((frame (window-frame (car (emacs-as-harness-artifacts--graphical)))))
    (with-selected-frame frame
      (svg-image
       (emacs-as-harness-artifacts--picture
        (plist-get artifact :rows) (plist-get artifact :series) (plist-get artifact :chart)
        (car size) (cdr size) (* 0.75 (frame-char-height))
        (list :text (emacs-as-harness-artifacts--colour 'default frame)
              :lines (emacs-as-harness-artifacts--colour 'shadow frame)
              :columns (mapcar (lambda (face)
                                 (emacs-as-harness-artifacts--colour face frame))
                               emacs-as-harness-artifacts--faces)))
       :scale 1))))

; UI-166: The Artifact of a table or a chart, "the text where there is one"
(defun emacs-as-harness-artifacts--fill (text width)
  "TEXT, its line breaks kept, and its long lines filled to WIDTH"
  (with-temp-buffer
    (insert text)
    (goto-char (point-min))
    (let ((fill-column width)
          (indent-tabs-mode nil))
      (while (not (eobp))
        (let ((end (copy-marker (pos-eol))))
          (when (< width (string-width (buffer-substring (point) end)))
            (fill-region-as-paragraph (point) end nil t))
          (goto-char end)
          (forward-line))))
    (buffer-string)))

; UI-166: The Artifact of a table or a chart, "the title, the text where there is one, the chart where one was asked for, and the table"
(defun emacs-as-harness-artifacts--insert-above (artifact width picture)
  "Insert what stands above the table of ARTIFACT, in WIDTH columns.
PICTURE, where not nil, is the size of the picture to put over the chart."
  (pcase-let (((map :title :text :names :rows :chart :series) artifact))
    (insert (propertize (emacs-as-harness-artifacts--fill
                         (emacs-as-harness-artifacts--characters title) width)
                        'face 'bold)
            "\n\n")
    (when text
      (insert (emacs-as-harness-artifacts--fill
               (emacs-as-harness-escape-unseen text t) width)
              "\n\n"))
    (when chart
      (emacs-as-harness-artifacts--insert-legend
       names series (and (equal chart "line") (emacs-as-harness-artifacts--marks)))
      (let ((start (point)))
        (if (equal chart "bars")
            (emacs-as-harness-artifacts--insert-bars rows series width)
          (emacs-as-harness-artifacts--insert-line rows series width))
        ; A picture over a chart of characters
        (when picture
          (put-text-property start (save-excursion (skip-chars-backward "\n") (point))
                             'display (emacs-as-harness-artifacts--image artifact picture))))
      (unless (and (cdr series) (equal chart "bars"))
        (insert "\n")))))

; UI-166: The Artifact of a table or a chart, "is as wide as the window, also where that changes"
; Showing a table or a chart in Emacs, What a large table costs to draw
(defun emacs-as-harness-artifacts--draw (artifact width)
  "Draw ARTIFACT in the current Buffer for a window of WIDTH columns.
Where the width it was drawn at before is not 0, its table stands, only what is
above it is drawn anew, and point in each window stays in its row of the table,
or in its line above."
  (let* ((inhibit-read-only t)
         (anew (= 0 (cdr emacs-as-harness-artifacts--drawn)))
         (picture (and (plist-get artifact :chart)
                       (emacs-as-harness-artifacts--picture-size width))))
    (when anew
      (erase-buffer))
    (let* ((table (copy-marker (or (text-property-any (point-min) (point-max)
                                                      'emacs-as-harness-artifacts--table t)
                                   (point-min))
                               t))
           (places (mapcar (lambda (window)
                             (let ((point (window-point window)))
                               (cons window (if (< point table)
                                                (cons 'line (line-number-at-pos point))
                                              (- point table)))))
                           (get-buffer-window-list nil nil t))))
      (delete-region (point-min) table)
      (goto-char (point-min))
      (emacs-as-harness-artifacts--insert-above artifact (1- width) picture)
      (when anew
        (let ((start (point)))
          (emacs-as-harness-artifacts--insert-table (plist-get artifact :names)
                                                    (plist-get artifact :rows))
          (put-text-property start (1+ start) 'emacs-as-harness-artifacts--table t)
          (set-marker table start)))
      (pcase-dolist (`(,window . ,place) places)
        (set-window-point
         window
         (cond (anew (point-min))
               ((consp place) (save-excursion
                                (goto-char (point-min))
                                (forward-line (1- (cdr place)))
                                (min (point) table)))
               (t (+ table place)))))
      (when anew
        (goto-char (point-min)))
      (set-marker table nil))
    (setq emacs-as-harness-artifacts--pictured picture))
  (setcdr emacs-as-harness-artifacts--drawn width)
  (set-buffer-modified-p nil))

; UI-166: The Artifact of a table or a chart, "is as wide as the window"
(defun emacs-as-harness-artifacts--width ()
  "The width of the narrowest window that shows the current Buffer, or 80"
  (if-let* ((windows (get-buffer-window-list nil nil t)))
      (apply #'min (mapcar #'window-body-width windows))
    80))

; UI-166: The Artifact of a table or a chart, "also where that changes"
(defun emacs-as-harness-artifacts--resize (&rest _)
  "Draw the Artifact of the current Buffer anew where its width changed.
So also where a picture is now to stand in it, or no more, or in another size."
  (when emacs-as-harness-artifacts--drawn
    (let ((width (emacs-as-harness-artifacts--width)))
      (unless (and (= width (cdr emacs-as-harness-artifacts--drawn))
                   (equal emacs-as-harness-artifacts--pictured
                          (and (plist-get (car emacs-as-harness-artifacts--drawn) :chart)
                               (emacs-as-harness-artifacts--picture-size width))))
        (emacs-as-harness-artifacts--draw (car emacs-as-harness-artifacts--drawn) width)))))

; SG-4: Colours of an Artifact, "with colours for a light and for a dark background"
(defun emacs-as-harness-artifacts--recolour (&rest _)
  "Draw each Artifact with a picture anew, in the colours there are now"
  (dolist (buffer (buffer-list))
    (with-current-buffer buffer
      (when emacs-as-harness-artifacts--pictured
        (emacs-as-harness-artifacts--draw (car emacs-as-harness-artifacts--drawn)
                                          (cdr emacs-as-harness-artifacts--drawn))))))

(add-hook 'enable-theme-functions #'emacs-as-harness-artifacts--recolour)
(add-hook 'disable-theme-functions #'emacs-as-harness-artifacts--recolour)

;;; Saving

; IO-144: The file an Artifact is saved in, Each section: title and table
; What of a title and a table's cell runs in an Org file
(defun emacs-as-harness-artifacts--in-org (text)
  "TEXT, one line, such that Org calls nothing for it"
  (emacs-as-harness--map-src-commas (emacs-as-harness--unicode text)
                                    (lambda (_) (insert "\u200b"))))

; IO-144: The file an Artifact is saved in, Each section: table
(defun emacs-as-harness-artifacts--in-table (cell)
  "CELL, or a column's name, as it stands in an Org table"
  (let ((cell (emacs-as-harness-artifacts--in-org
               (string-replace "|" "\\vert{}" cell))))
    (if (string-match-p "\\`:?=" cell)
        (concat "\u200b" cell)
      cell)))

; IO-144: The file an Artifact is saved in, Format and Each section
; BR-92: Nothing in an Artifact is run, Rule
; ADR-15: Use what Emacs and its packages have before writing our own, Decision
; What of a title and a table's cell runs in an Org file
(defun emacs-as-harness-artifacts--org (artifact)
  "The Org text of the file ARTIFACT is saved in"
  (pcase-let (((map :title :text :names :rows) artifact))
    (with-temp-buffer
      (insert emacs-as-harness--coding-line "\n"
              "#+TITLE: " (emacs-as-harness-artifacts--in-org title) "\n\n")
      (when text
        (emacs-as-harness--insert-text text)
        (insert "\n"))
      (let ((start (point)))
        (cl-loop for row in (cons names rows)
                 for first = t then nil
                 do (insert "| " (mapconcat #'emacs-as-harness-artifacts--in-table row " | ")
                            " |\n")
                 (when first
                   (insert "|-\n")))
        (goto-char start)
        (org-table-align))
      (goto-char (point-max))
      (insert "\f\n")
      (buffer-substring-no-properties (point-min) (point-max)))))

; SG-4: Colours of an Artifact, Recommended
(defun emacs-as-harness-artifacts--on-light (face)
  "The colour FACE has by default on a light background"
  (plist-get (cdr (car (face-default-spec face))) :foreground))

; IO-144: The file an Artifact is saved in, the paragraph on the writer, "their names stand above the chart in it"
(defun emacs-as-harness-artifacts--shortened (name size width)
  "NAME, or its beginning, as fits WIDTH in letters of SIZE"
  (let ((name (substring-no-properties (emacs-as-harness-artifacts--characters name))))
    (cl-loop for columns downfrom (string-width name)
             for shown = (truncate-string-to-width name columns nil nil "…")
             until (or (<= columns 1)
                       (<= (* size (emacs-as-harness-artifacts--letters shown)) width))
             finally return shown)))

; IO-144: The file an Artifact is saved in, the paragraph on the writer
; SG-4: Colours of an Artifact, Recommended
; BR-92: Nothing in an Artifact is run, Rule
(defun emacs-as-harness-artifacts--file-svg (artifact)
  "The text of the SVG file of the chart of ARTIFACT"
  (pcase-let* (((map :names :rows :chart :series) artifact)
               (width 800)
               (height 400)
               (size 14)
               (above (if (cdr series) (* 2 size) 0))
               (share (/ width (length series)))
               (columns (mapcar #'emacs-as-harness-artifacts--on-light
                                emacs-as-harness-artifacts--faces))
               (svg (svg-create width (+ above height))))
    (svg-rectangle svg 0 0 width (+ above height) :fill "white")
    (when (cdr series)
      (cl-loop for column in series
               for colour in columns
               for index from 0
               do (svg-text svg (emacs-as-harness-artifacts--shortened
                                 (nth column names) size (- share size))
                            :x (* share (+ index 0.5)) :y (* 1.4 size)
                            :font-size size :font-family "sans-serif" :fill colour
                            :text-anchor "middle")))
    (dom-append-child
     svg (apply #'dom-node 'g `((transform . ,(format "translate(0,%d)" above)))
                (dom-children (emacs-as-harness-artifacts--picture
                               rows series chart width height size
                               (list :text "#000000" :lines "#767676" :columns columns)))))
    (with-temp-buffer
      (svg-print svg)
      (emacs-as-harness--unicode (buffer-string)))))

; UI-166: The Artifact of a table or a chart, "C-x C-s saves it" and cases 1 to 3
; UC-104: Have a Conversation show a table or a chart, Main success scenario step 4 and Extension 4a
; BR-92: Nothing in an Artifact is run, Rule, "until the user saves it"
(defun emacs-as-harness-artifacts-save ()
  "Save the Artifact as an Org file, or its chart where the file is named .svg."
  (interactive nil emacs-as-harness-artifacts-mode)
  (let* ((artifact (car emacs-as-harness-artifacts--drawn))
         (file (expand-file-name (read-file-name "Save the Artifact in file: ")))
         (svg (let ((case-fold-search t))
                (string-match-p "\\.svg\\'" file))))
    (if (and svg (not (plist-get artifact :chart)))
        (message "This Artifact has no chart to save.")
      (condition-case failure
          (let ((coding-system-for-write 'utf-8-unix))
            (write-region (if svg
                              (emacs-as-harness-artifacts--file-svg artifact)
                            (emacs-as-harness-artifacts--org artifact))
                          nil file nil 'silent nil t)
            (message "Saved: %s" (abbreviate-file-name file)))
        (error
         (message "Not saved: %s"
                  (if (and (memq 'file-error (get (car failure) 'error-conditions))
                           (cddr failure))
                      (car (last failure 2))
                    (error-message-string failure))))))))

;;; Opening

(defun emacs-as-harness-artifacts--of-p (buffer session-id)
  "Whether BUFFER shows an Artifact of the Conversation of SESSION-ID"
  (and (eq (buffer-local-value 'major-mode buffer) 'emacs-as-harness-artifacts-mode)
       (equal (buffer-local-value 'emacs-as-harness--shows-session-id buffer) session-id)))

; BR-92: Nothing in an Artifact is run, Example 5
(defun emacs-as-harness-artifacts--buffer (session-id title)
  "The Buffer of the Artifact of SESSION-ID with TITLE, or nil"
  (seq-find (lambda (buffer)
              (and (emacs-as-harness-artifacts--of-p buffer session-id)
                   (equal title (plist-get (car (buffer-local-value
                                                 'emacs-as-harness-artifacts--drawn buffer))
                                           :title))))
            (buffer-list)))

; UI-166: The Artifact of a table or a chart, "in that of an earlier Artifact of the Conversation where there is one"
; Showing a table or a chart in Emacs, A window that takes another Buffer forgets that it was made for the first
(defun emacs-as-harness-artifacts--in-earlier (session-id)
  "An action of `display-buffer' for the window of an Artifact of SESSION-ID"
  (lambda (buffer _)
    (when-let* ((window (seq-find (lambda (window)
                                    (emacs-as-harness-artifacts--of-p (window-buffer window)
                                                                      session-id))
                                  (window-list nil 'no-minibuffer))))
      (let ((quits (copy-sequence (window-parameter window 'quit-restore)))
            (old (window-buffer window)))
        (set-window-buffer window buffer)
        (when quits
          (setf (nth 3 quits) buffer)
          (set-window-parameter window 'quit-restore quits))
        (unless (get-buffer-window old t)
          (kill-buffer old))
        window))))

; UI-166: The Artifact of a table or a chart, its name, "Its directory is that of the Conversation's view", and the line at its top, with its words
; UI-70: The notice that a Conversation has its answer, or gets none, its words
; BR-93: The model is told the names of the open Buffers with each message, Rule and Example 7
; SG-4: Colours of an Artifact, Recommended
(defun emacs-as-harness-artifacts--put (session-id id show)
  "Draw the Artifact ID of SESSION-ID in its Buffer, which SHOW is called with.
SHOW may kill the Buffer, and nothing is drawn then.
Return t, or nil where there is no such Artifact."
  (when-let* ((artifact (emacs-as-harness--artifact session-id id)))
    (let* ((title (plist-get artifact :title))
           (conversation (emacs-as-harness-conversation session-id))
           (buffer (or (emacs-as-harness-artifacts--buffer session-id title)
                       (generate-new-buffer
                        (format "Artifact: %s (%s)"
                                (emacs-as-harness-escape-unseen title) session-id)))))
      (with-current-buffer buffer
        (unless (derived-mode-p 'emacs-as-harness-artifacts-mode)
          (emacs-as-harness-artifacts-mode)
          (setq emacs-as-harness--shows-session-id session-id
                ; UI-166: The Artifact of a table or a chart, "Its directory is that of the Conversation's view"
                emacs-as-harness-views--beside session-id))
        ; UI-166: The Artifact of a table or a chart, "Its directory is that of the Conversation's view"
        (setq default-directory (emacs-as-harness-view-directory session-id)
              ; Showing a table or a chart in Emacs, A percent sign in a header line
              header-line-format
              (string-replace
               "%" "%%"
               (propertize
                (concat "Shown by the model   RET Conversation · C-x C-s save · q close   "
                        (emacs-as-harness--first-message
                         (cdr (assoc session-id emacs-as-harness--conversations))))
                'face 'shadow)))
        (setq emacs-as-harness-artifacts--drawn (cons artifact 0)))
      (funcall show buffer)
      (when (buffer-live-p buffer)
        (with-current-buffer buffer
          (emacs-as-harness-artifacts--draw artifact (emacs-as-harness-artifacts--width))))
      t)))

; IO-151: What an Extension can do with a Conversation, Format, open
; UI-166: The Artifact of a table or a chart, "RET on its line in the view opens it, and goes to it"
(defun emacs-as-harness-open-artifact (session-id tool-call-id)
  "Open the Artifact of TOOL-CALL-ID in the Conversation of SESSION-ID.
Return t, or nil where there is no such Artifact."
  (emacs-as-harness-artifacts--put
   session-id tool-call-id
   (lambda (buffer)
     (pop-to-buffer buffer
                    `((display-buffer-reuse-window
                       ,(emacs-as-harness-artifacts--in-earlier session-id)
                       display-buffer-pop-up-window
                       display-buffer-use-some-window
                       display-buffer-same-window))))))

(defvar emacs-as-harness-artifacts--before nil
  "The id of the last Artifact there was as show_artifact was requested")

; UI-166: The Artifact of a table or a chart, "As it is drawn, the harness opens it in another window where the Conversation's view is in the selected one"
; UC-104: Have a Conversation show a table or a chart, Main success scenario step 3 and Extensions 3a and 3b
; Showing a table or a chart in Emacs, display-buffer makes a frame where no window will do
(defun emacs-as-harness-artifacts--show-drawn (session-id id)
  "Open the Artifact ID of SESSION-ID, just drawn, where the user can see it"
  (let ((beside (equal (buffer-local-value 'emacs-as-harness-view-session-id (window-buffer))
                       session-id)))
    (when (or beside
              (emacs-as-harness-artifacts--buffer
               session-id (plist-get (emacs-as-harness--artifact session-id id) :title)))
      (emacs-as-harness-artifacts--put
       session-id id
       (lambda (buffer)
         ; UC-104: Have a Conversation show a table or a chart, Success guarantee
         ; BR-93: The model is told the names of the open Buffers with each message, Rule
         (unless (or (not beside)
                     (display-buffer buffer
                                     `((display-buffer-reuse-window
                                        ,(emacs-as-harness-artifacts--in-earlier session-id)
                                        display-buffer-pop-up-window
                                        display-buffer-use-some-window
                                        display-buffer-no-window)
                                       (inhibit-same-window . t)
                                       (allow-no-window . t)))
                     (get-buffer-window buffer t))
           (kill-buffer buffer)))))))

; IO-133: The events an Extension can follow, Each field: type, session-id, and operation
; UC-104: Have a Conversation show a table or a chart, Extension 3b
(defun emacs-as-harness-artifacts--follow (event)
  "Open the Artifact where EVENT tells that one was drawn"
  (when (equal (plist-get event :operation) "show_artifact")
    (let* ((session-id (plist-get event :session-id))
           (conversation (cdr (assoc session-id emacs-as-harness--conversations)))
           (last (car (car (last (emacs-as-harness--artifacts
                                  (emacs-as-harness--conversation-messages conversation)))))))
      (pcase (plist-get event :type)
        ('tool-requested (setq emacs-as-harness-artifacts--before last))
        ('tool-returned
         (unless (equal last emacs-as-harness-artifacts--before)
           (emacs-as-harness-artifacts--show-drawn session-id last)))))))

; ADR-8: Extend the harness with ordinary Emacs Lisp, Decision
(add-hook 'emacs-as-harness-event-functions #'emacs-as-harness-artifacts--follow 90)

; ADR-16: Build the harness's own features as Extensions, Decision
(defun emacs-as-harness-artifacts-unload-function ()
  "Take the Artifacts off the hook, and let the unloading go on."
  (remove-hook 'emacs-as-harness-event-functions #'emacs-as-harness-artifacts--follow)
  (remove-hook 'enable-theme-functions #'emacs-as-harness-artifacts--recolour)
  (remove-hook 'disable-theme-functions #'emacs-as-harness-artifacts--recolour)
  nil)

(provide 'emacs-as-harness-artifacts)
;;; emacs-as-harness-artifacts.el ends here
