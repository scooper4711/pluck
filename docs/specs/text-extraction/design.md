# Text extraction: design

All in `PluckKit/Text`; the app adds a mode switch, a format picker and a
read-only text view.

## Pipeline, per page

1. **`PageFontReader`**, from tabletop-kit's `PageFonts`, walks the content
   stream tracking the graphics and text state. It does not decode text. It
   reports, in upright coordinates, each shown string's font and baseline extent
   (`FontSpan`, using the font's own glyph widths), filled or outlined shapes
   (`panels`), image placements, and thin horizontal `rules`.
   Upright means turned so that the text reads left to right: on a page with
   a `/Rotate` the reader chooses, and its `upright` says how. Everything of
   PDFKit's (character boxes, form fields, the crop box and so the page size)
   is turned with it; the page's own rotation is never used for text.
2. **`PageTextReader`** takes characters and their boxes from PDFKit, gives
   each the font of the span its box sits on, and groups them into
   `TextFragment`s: runs on one baseline with no wide gap. PDFKit alone is not
   enough: it substitutes fonts it does not have, losing bold and italic, and
   its `attributedString` hangs on some pages, so it is never asked for one.
   A space between two characters in the same font takes that font, whichever
   one the PDF set it in, so that a bold name of two words stays one run.
3. **`BoxFinder`** assigns fragments to boxes. Candidates are panels and
   images (sidebars) and the area between two matching rules (callouts). Text
   must lie wholly inside and fill the candidate, which separates a sidebar's
   background from an illustration that text merely wraps around. Rules that
   fence mixed text (list rows) are ignored. A lone rule closes or opens a
   callout that continues on the neighboring page.
4. **`ColumnAnalyzer`** orders the loose fragments and the boxes (as single
   items) by finding gutters: vertical strips separating items that stand
   side by side. Items crossing a gutter either have a band to themselves
   (read in place) or float beside the columns (read after them).
   A strip that at least half the items cross is a gutter only if three rows
   in succession stand side by side with no crossing item between them.
   Otherwise it comes from a row of traits or a heading with a label at the
   right edge, between the full lines of one column. So two columns of one or
   two rows below many full lines are read row by row.
   Each side of a gutter needs two items. One is enough if it stands beside at
   least half the page's items, such as the bar of tabs at the edge of a page.
5. **`ParagraphBuilder`** turns each column's lines into headings, list items
   and paragraphs. A new paragraph starts at a change of typeface or size, a
   vertical gap, an indent or short line after a finished sentence, or a bold
   lead-in. Indents and short lines beside an illustration are discounted.
   A paragraph left open at the foot of a column rejoins its continuation.

For a picture that the PDF tags as a figure, PDFKit puts U+FFFC in the page's
text. `PageTextReader` makes it a fragment of its own, which stays in through
the box and column analysis: a picture's place can be all that shows two columns
apart, and a background repeated on every page is dropped like a running header.
Stat blocks never see it, and `PageLayout` leaves it out of the lines.

## Stat blocks

`StatBlockFinder` runs before box and column analysis and claims each stat
block's fragments, so that the rules dividing a block's sections are not taken
for callouts. A block runs from its header down its column until a heading, a
return to the body typeface, or a blank line; lines in the block's typeface at
the top of the next column are moved back into it. `StatBlockParser` splits
the lines into entries: a bold label at the left edge opens one, as does a
bold label pushed aside by an illustration, unless it is a label that only
occurs inside entries (`Damage`, `Fort`, `Cantrips`, a spell level).
`StatBlockYAMLWriter` maps entries onto the Fantasy Statblocks fields.

Paizo's action glyphs arrive from PDFKit as `[one-action]` and similar: one
glyph reported as several characters that all share the glyph's box. The
fragment builder keeps characters with the same box together; without that,
the wide two-action glyph looks like the text jumping backwards and splits its
line into pieces. The tokens become `pf2:` codes in Markdown and symbols in
HTML and plain text.

An encounter roster ("DOCKHAND (2) … CREATURE 0", a page reference, an
initiative) has the same header as a stat block; a block of a known type must
contain one of Perception, AC, HP, Stealth, Disable or Chase Points to count.
A header of an unknown type must be underlined instead.

The rules inside a block divide its sections, so unlabeled text straight
after one starts a description entry rather than continuing the entry above.
When the document's body text shares the stat blocks' typeface, a block is
only continued into the next column if it was visibly cut off: it ended on a
rule or in mid-sentence. The continuation then runs to the first blank line.

### Copying stat blocks to other apps
`StatBlock`, its entries and `TextRun` are `Codable`. `StatBlockExport` writes
`{ "format": 1, "blocks": [StatBlock] }` as JSON under the exported type
`io.github.scooper4711.pluck.statblock` (declared in `Info.plist`, conforming
to `public.json`), alongside HTML and `StatBlockWriter`'s plain text. The same
three are offered by an `NSItemProvider` for drags. The HTML is
`StatBlockWriter.pastedHTML`, not the preview's `div.statblock`: rich-text apps
drop CSS classes, so it has a heading, the traits on one line and a paragraph
per entry with its label in bold. It starts with `<meta charset="utf-8">`,
since AppKit otherwise reads pasted HTML as Latin-1 and garbles the glyphs. Each run keeps its bold and italic
flags, and action glyphs stay as tokens such as `[two-actions]`, so the
receiving app can rebuild the rules text. `PluckModel.visibleStatBlocks`
collects the blocks of the shown pages, including those inside boxes, and
`StatBlockStrip` lists them above the text view, each as a button with a copy icon in the accent color. The `format` number is bumped
only for changes an older reader can't ignore.

## Overprinted text

Outlined and shadowed type is painted twice, and PDFKit reports both copies.
`OverprintedSpans` finds font spans that coincide, lets the first copy's
characters through, and drops what follows in the same place. Matching
characters by their boxes alone is not safe: a ligature's letters share one
box, so "ff" would lose an f.

The second copy starts where a character's right edge falls back behind the
previous one's. Left edges can't tell: on macOS 27 PDFKit gives the first
copy's last character a box stretching back over the line (and the second
copy's first few characters similar ones). That box is replaced with one just
after the character before it, as wide as that one, so the character keeps its
place in the line.

## HTML preview

The app shows HTML in a `WKWebView` (`HTMLPreviewView`) wrapped in a page that
supplies display-only styling. A `copy` handler in that page replaces the
pasteboard contents with the selection's own markup.

`DocumentProfile` samples pages once for what is true of the whole document:
the body font, text repeated in the same place (running headers and footers),
and hyphenated compounds seen unbroken, whose hyphens are therefore real.
Between pages of slightly different sizes, the same place may be up to two
points off: a cover can be a little narrower or taller than the other pages. On
pages of one size the grid alone decides, because the tolerance would drop
labels of form sheets there. `RowLabels` keeps the labels down the side of a
form that repeats, such as a combat sheet for each creature. A label has its
value beside it on nearly every page, on the same baseline and equally far
away; beside a book's side tab, text lines up only by chance.
In the top and bottom margins a number at either end of a line counts as one
digit, so that page 9 matches page 10; other numbers are content, such as the
points at the top of a game's ship cards.

A PDF of a page or two has nothing that repeats, so `FootLines` looks at the
foot of each page: a line there with a clear gap above it, which doesn't go on
with a sentence, stays out of the stat block or paragraph above. It becomes a
paragraph of its own and is never dropped, since it may be text after all. A
footer right below the text can't be told from its last line and joins it.
The gap of 1.5 line heights was chosen, not measured. It is well above the 0.6
that starts a paragraph, and a comparison of real PDFs before and after backs
it. Past such a line, only text that starts in lower case goes on with a
paragraph: with the one above the line, or, when that one is finished or in
another type, with the line itself if the type is the same, since a paragraph
can start at the foot of a column. A line is judged together with what stands
right beside it, such as a hanging bullet.
A sentence that goes on in the next column with a capital, such as a name, isn't
joined there: that is the price of the rule.

`TextFlow.join` rejoins paragraphs and callouts across consecutive pages.
`TextRenderer` writes `[TextBlock]` as plain text, Markdown or HTML.

## Known limits

- A stat block that carries on over a page break loses its tail to ordinary
  paragraphs, and some blocks that wrap tightly around art lose entries.
- Hazards use the creature layout's fields; the plugin has a separate hazard
  layout that is not targeted.
- The `source` field is only filled when the PDF declares a real title.
- Tables come out as lines or columns of text, not as tables.
- A callout is only found when rules fence it; a sidebar only when something
  is drawn behind or around it.
- Rotated text falls back to size-only styling.
- Heading levels come from type size relative to the body text, so they are
  consistent within a document but not a true outline.
