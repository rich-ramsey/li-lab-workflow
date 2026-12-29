// Chapter-based numbering for books with appendix support
#let equation-numbering = it => {
  let pattern = if state("appendix-state", none).get() != none { "(A.1)" } else { "(1.1)" }
  numbering(pattern, counter(heading).get().first(), it)
}
#let callout-numbering = it => {
  let pattern = if state("appendix-state", none).get() != none { "A.1" } else { "1.1" }
  numbering(pattern, counter(heading).get().first(), it)
}
#let subfloat-numbering(n-super, subfloat-idx) = {
  let chapter = counter(heading).get().first()
  let pattern = if state("appendix-state", none).get() != none { "A.1a" } else { "1.1a" }
  numbering(pattern, chapter, n-super, subfloat-idx)
}
// Theorem configuration for theorion
// Chapter-based numbering (H1 = chapters)
#let theorem-inherited-levels = 1

// Appendix-aware theorem numbering
#let theorem-numbering(loc) = {
  if state("appendix-state", none).at(loc) != none { "A.1" } else { "1.1" }
}

// Theorem render function
// Note: brand-color is not available at this point in template processing
#let theorem-render(prefix: none, title: "", full-title: auto, body) = {
  block(
    width: 100%,
    inset: (left: 1em),
    stroke: (left: 2pt + black),
  )[
    #if full-title != "" and full-title != auto and full-title != none {
      strong[#full-title]
      linebreak()
    }
    #body
  ]
}
// Some definitions presupposed by pandoc's typst output.
#let content-to-string(content) = {
  if content.has("text") {
    content.text
  } else if content.has("children") {
    content.children.map(content-to-string).join("")
  } else if content.has("body") {
    content-to-string(content.body)
  } else if content == [ ] {
    " "
  }
}

#let horizontalrule = line(start: (25%,0%), end: (75%,0%))

#let endnote(num, contents) = [
  #stack(dir: ltr, spacing: 3pt, super[#num], contents)
]

#show terms.item: it => block(breakable: false)[
  #text(weight: "bold")[#it.term]
  #block(inset: (left: 1.5em, top: -0.4em))[#it.description]
]

// Some quarto-specific definitions.

#show raw.where(block: true): set block(
    fill: luma(230),
    width: 100%,
    inset: 8pt,
    radius: 2pt
  )

#let block_with_new_content(old_block, new_content) = {
  let fields = old_block.fields()
  let _ = fields.remove("body")
  if fields.at("below", default: none) != none {
    // TODO: this is a hack because below is a "synthesized element"
    // according to the experts in the typst discord...
    fields.below = fields.below.abs
  }
  block.with(..fields)(new_content)
}

#let empty(v) = {
  if type(v) == str {
    // two dollar signs here because we're technically inside
    // a Pandoc template :grimace:
    v.matches(regex("^\\s*$")).at(0, default: none) != none
  } else if type(v) == content {
    if v.at("text", default: none) != none {
      return empty(v.text)
    }
    for child in v.at("children", default: ()) {
      if not empty(child) {
        return false
      }
    }
    return true
  }

}

// Subfloats
// This is a technique that we adapted from https://github.com/tingerrr/subpar/
#let quartosubfloatcounter = counter("quartosubfloatcounter")

#let quarto_super(
  kind: str,
  caption: none,
  label: none,
  supplement: str,
  position: none,
  subcapnumbering: "(a)",
  body,
) = {
  context {
    let figcounter = counter(figure.where(kind: kind))
    let n-super = figcounter.get().first() + 1
    set figure.caption(position: position)
    [#figure(
      kind: kind,
      supplement: supplement,
      caption: caption,
      {
        show figure.where(kind: kind): set figure(numbering: _ => {
          let subfloat-idx = quartosubfloatcounter.get().first() + 1
          subfloat-numbering(n-super, subfloat-idx)
        })
        show figure.where(kind: kind): set figure.caption(position: position)
        show figure.where(kind: kind): set figure(outlined: false)

        show figure: it => {
          let num = numbering(subcapnumbering, n-super, quartosubfloatcounter.get().first() + 1)
          show figure.caption: it => block({
            num.slice(2) // I don't understand why the numbering contains output that it really shouldn't, but this fixes it shrug?
            [ ]
            it.body
          })

          quartosubfloatcounter.step()
          it
          counter(figure.where(kind: it.kind)).update(n => n - 1)
        }

        quartosubfloatcounter.update(0)
        body
      }
    )#label]
  }
}

// callout rendering
// this is a figure show rule because callouts are crossreferenceable
#show figure: it => {
  if type(it.kind) != str {
    return it
  }
  let kind_match = it.kind.matches(regex("^quarto-callout-(.*)")).at(0, default: none)
  if kind_match == none {
    return it
  }
  let kind = kind_match.captures.at(0, default: "other")
  kind = upper(kind.first()) + kind.slice(1)
  // now we pull apart the callout and reassemble it with the crossref name and counter

  // when we cleanup pandoc's emitted code to avoid spaces this will have to change
  let old_callout = it.body.children.at(1).body.children.at(1)
  let old_title_block = old_callout.body.children.at(0)
  let children = old_title_block.body.body.children
  let old_title = if children.len() == 1 {
    children.at(0)  // no icon: title at index 0
  } else {
    children.at(1)  // with icon: title at index 1
  }

  // TODO use custom separator if available
  // Use the figure's counter display which handles chapter-based numbering
  // (when numbering is a function that includes the heading counter)
  let callout_num = it.counter.display(it.numbering)
  let new_title = if empty(old_title) {
    [#kind #callout_num]
  } else {
    [#kind #callout_num: #old_title]
  }

  let new_title_block = block_with_new_content(
    old_title_block,
    block_with_new_content(
      old_title_block.body,
      if children.len() == 1 {
        new_title  // no icon: just the title
      } else {
        children.at(0) + new_title  // with icon: preserve icon block + new title
      }))

  align(left, block_with_new_content(old_callout,
    block(below: 0pt, new_title_block) +
    old_callout.body.children.at(1)))
}

// 2023-10-09: #fa-icon("fa-info") is not working, so we'll eval "#fa-info()" instead
#let callout(body: [], title: "Callout", background_color: rgb("#dddddd"), icon: none, icon_color: black, body_background_color: white) = {
  block(
    breakable: false, 
    fill: background_color, 
    stroke: (paint: icon_color, thickness: 0.5pt, cap: "round"), 
    width: 100%, 
    radius: 2pt,
    block(
      inset: 1pt,
      width: 100%, 
      below: 0pt, 
      block(
        fill: background_color,
        width: 100%,
        inset: 8pt)[#if icon != none [#text(icon_color, weight: 900)[#icon] ]#title]) +
      if(body != []){
        block(
          inset: 1pt, 
          width: 100%, 
          block(fill: body_background_color, width: 100%, inset: 8pt, body))
      }
    )
}


// syntax highlighting functions from skylighting:
/* Function definitions for syntax highlighting generated by skylighting: */
#let EndLine() = raw("\n")
#let Skylighting(fill: none, number: false, start: 1, sourcelines) = {
   let blocks = []
   let lnum = start - 1
   let bgcolor = rgb("#f1f3f5")
   for ln in sourcelines {
     if number {
       lnum = lnum + 1
       blocks = blocks + box(width: if start + sourcelines.len() > 999 { 30pt } else { 24pt }, text(fill: rgb("#aaaaaa"), [ #lnum ]))
     }
     blocks = blocks + ln + EndLine()
   }
   block(fill: bgcolor, width: 100%, inset: 8pt, radius: 2pt, blocks)
}
#let AlertTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let AnnotationTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let AttributeTok(s) = text(fill: rgb("#657422"),raw(s))
#let BaseNTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let BuiltInTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let CharTok(s) = text(fill: rgb("#20794d"),raw(s))
#let CommentTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let CommentVarTok(s) = text(style: "italic",fill: rgb("#5e5e5e"),raw(s))
#let ConstantTok(s) = text(fill: rgb("#8f5902"),raw(s))
#let ControlFlowTok(s) = text(weight: "bold",fill: rgb("#003b4f"),raw(s))
#let DataTypeTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let DecValTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let DocumentationTok(s) = text(style: "italic",fill: rgb("#5e5e5e"),raw(s))
#let ErrorTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let ExtensionTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let FloatTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let FunctionTok(s) = text(fill: rgb("#4758ab"),raw(s))
#let ImportTok(s) = text(fill: rgb("#00769e"),raw(s))
#let InformationTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let KeywordTok(s) = text(weight: "bold",fill: rgb("#003b4f"),raw(s))
#let NormalTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let OperatorTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let OtherTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let PreprocessorTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let RegionMarkerTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let SpecialCharTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let SpecialStringTok(s) = text(fill: rgb("#20794d"),raw(s))
#let StringTok(s) = text(fill: rgb("#20794d"),raw(s))
#let VariableTok(s) = text(fill: rgb("#111111"),raw(s))
#let VerbatimStringTok(s) = text(fill: rgb("#20794d"),raw(s))
#let WarningTok(s) = text(style: "italic",fill: rgb("#5e5e5e"),raw(s))



#let article(
  title: none,
  subtitle: none,
  authors: none,
  keywords: (),
  date: none,
  abstract-title: none,
  abstract: none,
  thanks: none,
  cols: 1,
  lang: "en",
  region: "US",
  font: none,
  fontsize: 11pt,
  title-size: 1.5em,
  subtitle-size: 1.25em,
  heading-family: none,
  heading-weight: "bold",
  heading-style: "normal",
  heading-color: black,
  heading-line-height: 0.65em,
  mathfont: none,
  codefont: none,
  linestretch: 1,
  sectionnumbering: none,
  linkcolor: none,
  citecolor: none,
  filecolor: none,
  toc: false,
  toc_title: none,
  toc_depth: none,
  toc_indent: 1.5em,
  lof: false,
  lof-title: none,
  lot: false,
  lot-title: none,
  doc,
) = {
  // Set document metadata for PDF accessibility
  set document(title: title, keywords: keywords)
  set document(
    author: authors.map(author => content-to-string(author.name)).join(", ", last: " & "),
  ) if authors != none and authors != ()
  set par(
    justify: true,
    leading: linestretch * 0.65em
  )
  set text(lang: lang,
           region: region,
           size: fontsize)
  set text(font: font) if font != none
  show math.equation: set text(font: mathfont) if mathfont != none
  show raw: set text(font: codefont) if codefont != none

  set heading(numbering: sectionnumbering)

  show link: set text(fill: rgb(content-to-string(linkcolor))) if linkcolor != none
  show ref: set text(fill: rgb(content-to-string(citecolor))) if citecolor != none
  show link: this => {
    if filecolor != none and type(this.dest) == label {
      text(this, fill: rgb(content-to-string(filecolor)))
    } else {
      text(this)
    }
   }

  let has-title-block = title != none or (authors != none and authors != ()) or date != none or abstract != none
  if has-title-block {
    place(
      top,
      float: true,
      scope: "parent",
      clearance: 4mm,
      block(below: 1em, width: 100%)[

        #if title != none {
          align(center, block(inset: 2em)[
            #set par(leading: heading-line-height) if heading-line-height != none
            #set text(font: heading-family) if heading-family != none
            #set text(weight: heading-weight)
            #set text(style: heading-style) if heading-style != "normal"
            #set text(fill: heading-color) if heading-color != black

            #text(size: title-size)[#title #if thanks != none {
              footnote(thanks, numbering: "*")
              counter(footnote).update(n => n - 1)
            }]
            #(if subtitle != none {
              parbreak()
              text(size: subtitle-size)[#subtitle]
            })
          ])
        }

        #if authors != none and authors != () {
          let count = authors.len()
          let ncols = calc.min(count, 3)
          grid(
            columns: (1fr,) * ncols,
            row-gutter: 1.5em,
            ..authors.map(author =>
                align(center)[
                  #author.name \
                  #author.affiliation \
                  #author.email
                ]
            )
          )
        }

        #if date != none {
          align(center)[#block(inset: 1em)[
            #date
          ]]
        }

        #if abstract != none {
          block(inset: 2em)[
          #text(weight: "semibold")[#abstract-title] #h(1em) #abstract
          ]
        }
      ]
    )
  }

  if toc {
    let title = if toc_title == none {
      auto
    } else {
      toc_title
    }
    block(above: 0em, below: 2em)[
    #outline(
      title: title,
      depth: toc_depth,
      indent: toc_indent
    );
    ]
  }

  if lof {
    block(above: 0em, below: 2em)[
    #outline(title: lof-title, target: figure.where(kind: "quarto-float-fig"));
    ]
  }

  if lot {
    block(above: 0em, below: 2em)[
    #outline(title: lot-title, target: figure.where(kind: "quarto-float-tbl"));
    ]
  }

  doc
}

#set table(
  inset: 6pt,
  stroke: none
)
#set page(binding: auto)

#set bibliography(title: [References], style: "apa")

#show bibliography: it => {
  counter(heading).update(0)
  pagebreak()
  it
}
#let brand-color = (:)
#let brand-color-background = (:)
#let brand-logo = (:)

#set page(
  paper: "a4",
  margin: (x: 1.25in, y: 1.25in),
  numbering: "1",
  columns: 1,
)
// Logo is handled by orange-book's cover page, not as a page background
// NOTE: marginalia.setup is called in typst-show.typ AFTER book.with()
// to ensure marginalia's margins override the book format's default margins
#import "@preview/orange-book:0.7.1": book, part, chapter, appendices

#show: book.with(
  title: [A Workflow for Experiment Planning and Data Analysis in Education Research],
  author: "Richard Ramsey",
  date: "2026-12-29",
  main-color: brand-color.at("primary", default: blue),
  logo: {
    let logo-info = brand-logo.at("medium", default: none)
    if logo-info != none { image(logo-info.path, alt: logo-info.at("alt", default: none)) }
  },
  outline-depth: 3,
  supplement-chapter: "Chapter",
)


// Sets body text size directly, because the Typst book template
// doesn't apply the `fontsize` YAML option.
#set text(size: 12pt)

// Tables: left-aligned rather than justified, and no hyphenation,
// so narrow columns don't split words like "Justifica-tion".
#show table: set text(hyphenate: false)
#show table: set par(justify: false)

// Tables: slightly tighter cells, so tables take up less space.
#show table: set table(inset: (x: 5pt, y: 4pt))
// Reset Quarto's custom figure counters at each chapter (level-1 heading).
// Orange-book only resets kind:image and kind:table, but Quarto uses custom kinds.
// This list is generated dynamically from crossref.categories.
#show heading.where(level: 1): it => {
  counter(figure.where(kind: "quarto-float-fig")).update(0)
  counter(figure.where(kind: "quarto-float-tbl")).update(0)
  counter(figure.where(kind: "quarto-float-lst")).update(0)
  counter(figure.where(kind: "quarto-callout-Note")).update(0)
  counter(figure.where(kind: "quarto-callout-Warning")).update(0)
  counter(figure.where(kind: "quarto-callout-Caution")).update(0)
  counter(figure.where(kind: "quarto-callout-Tip")).update(0)
  counter(figure.where(kind: "quarto-callout-Important")).update(0)
  counter(math.equation).update(0)
  it
}

#heading(level: 1, numbering: none)[Preface]
<preface>
This book documents a data analysis workflow that might be useful for people in the #link("https://li.ethz.ch/")[Learning and Instruction Lab] at ETH Zürich. It might also be useful for researchers in education research more generally, as well as anyone else who analyses behavioural data from human participants.

#heading(level: 2, numbering: none)[Why this exists]
<why-this-exists>
After conversations with several lab members --- Martina R., Ipek, Charlotte, Martina V., and Christian --- a set of common themes emerged across otherwise distinct projects. Each project used a broadly similar design, collected similar types of data, and faced similar questions about planning and analysis. Rather than repeat my comments and feedback, I decided to outline my thoughts here in the form of a general workflow. The hope would be that lab members will find it a useful resource for planning experiments and analysing data.

#heading(level: 2, numbering: none)[What this book covers]
<what-this-book-covers>
The book follows the natural sequence of a study from planning to inference, split into two parts.

#emph[Part 1: Before data collection:] how to use pilot data or simulations to justify a sample size (#ref(<sec-planning>, supplement: [Chapter])), and what and how to preregister (#ref(<sec-prereg>, supplement: [Chapter])).

#emph[Part 2: After data collection:] how to process and visualise data (#ref(<sec-data-processing>, supplement: [Chapter])), fit a multilevel Bayesian regression model (#ref(<sec-modelling>, supplement: [Chapter])), and generate and communicate inferences (#ref(<sec-inference>, supplement: [Chapter])).

#heading(level: 2, numbering: none)[What this book does not cover]
<what-this-book-does-not-cover>
This is deliberately a workflow document, not a methods textbook. The most important scientific decisions, such as framing the theoretical context, specifying research questions, and choosing appropriate measures, are not covered here. Those decisions should come first, and nothing in this workflow substitutes for them.

#heading(level: 2, numbering: none)[A note on code]
<a-note-on-code>
All code is written in R and uses a #NormalTok("tidyverse"); + CmdStan/#NormalTok("brms"); stack. Slow-running chunks (model fitting, simulations) are pre-compiled. The book renders from saved outputs by default. See the reproducibility note in the README for details on refitting from scratch.

This book is designed to be read online, where all the code is available. The PDF version only shows the main code chunks, so please see the online version for the rest.

#heading(level: 2, numbering: none)[A note on data]
<a-note-on-data>
The data are simulated based on the structure and parameter estimates of a dataset collected by a member of the learning and instruction lab as part of their PhD research. The simulated data preserve the key features of the original, such as sample size, design structure, effect magnitudes, and variability, but contain no real participant data.

Simulated data are used for two reasons. First, they allow the book to be fully self-contained and publicly shareable without raising data privacy concerns. Second, because the true parameter values are known by construction, they make it easier to check that models are recovering what they should. This is a useful property when the goal is to outline a data analysis and modelling workflow.

#heading(level: 2, numbering: none)[Feedback]
<feedback>
This is a first draft version of the document, and therefore I welcome constructive feedback on things that could be improved or clarified.

#heading(level: 2, numbering: none)[Acknowledgments]
<acknowledgments>
Many thanks to Isabel Nigsch for helpful feedback on a previous version of this project.

I used Claude (Anthropic) for drafting code, as well as editing parts of the text. I reviewed and verified all suggestions.

#heading(level: 2, numbering: none)[Licence]
<licence>
© Rich Ramsey (2026).

Text and figures are licensed under #link("https://creativecommons.org/licenses/by/4.0/")[CC BY 4.0].

Code licensed under the #link("https://opensource.org/licenses/MIT")[MIT Licence].

The cover photo is used with permission © Emily S. Cross. It is not covered by the book's CC BY licence.

#heading(level: 2, numbering: none)[Citation]
<citation>
Please cite as:

Ramsey, R. (2026). #link("https://rich-ramsey.github.io/li-lab-workflow/")[#emph[A Workflow for Experiment Planning and Data Analysis in Education Research]] (Version 1.0.0). doi: #link("https://doi.org/10.5281/zenodo.25751282")[10.5281/zenodo.25751282].

#link("https://doi.org/10.5281/zenodo.25751282")[#box(image("index_files/mediabag/zenodo.25751282.svg", alt: "DOI"))]

#part[Before data collection]
= Planning
<sec-planning>
This chapter summarises one approach to planning a study. For a good summary of various approaches to sample size planning, see this paper by Daniel Lakens @lakensSampleSizeJustification2022. Here is a table from the paper (#ref(<tbl-lakens-justification>, supplement: [Table])).

#figure([
#show figure: set block(breakable: false)

#block[ // start block

  #let style-dict = (
    // tinytable style-dict after
    "1_1": 0, "3_1": 0, "5_1": 0, "1_0": 1, "3_0": 1, "5_0": 1, "0_0": 2, "2_0": 2, "4_0": 2, "6_0": 2, "0_1": 2, "2_1": 3, "4_1": 3, "6_1": 3
  )

  #let style-array = ( 
    // tinytable cell style after
    (background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (bold: true, background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (bold: true, fontsize: 0.9em, align: left,),
    (fontsize: 0.9em, align: left,),
  )

  // Helper function to get cell style
  #let get-style(x, y) = {
    let key = str(y) + "_" + str(x)
    if key in style-dict { style-array.at(style-dict.at(key)) } else { none }
  }

  #show table.cell: it => {
    if style-array.len() == 0 { return it }
    
    let style = get-style(it.x, it.y)
    if style == none { return it }
    
    let tmp = it
    if ("fontsize" in style) { tmp = text(size: style.fontsize, tmp) }
    if ("color" in style) { tmp = text(fill: style.color, tmp) }
    if ("indent" in style) { tmp = pad(left: style.indent, tmp) }
    if ("underline" in style) { tmp = underline(tmp) }
    if ("italic" in style) { tmp = emph(tmp) }
    if ("bold" in style) { tmp = strong(tmp) }
    if ("mono" in style) { tmp = text(font: "DejaVu Sans Mono", size: 0.95em, tmp) }
    if ("strikeout" in style) { tmp = strike(tmp) }
    if ("smallcaps" in style) { tmp = smallcaps(tmp) }
    tmp
  }

  // tinytable align-figure before

  #table( // tinytable table start
    columns: (25.00%, 75.00%),
    stroke: none,
    rows: auto,
    align: (x, y) => {
      let style = get-style(x, y)
      if style != none and "align" in style { style.align } else { left }
    },
    fill: (x, y) => {
      let style = get-style(x, y)
      if style != none and "background" in style { style.background }
    },
 table.hline(y: 2, start: 0, end: 2, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 3, start: 0, end: 2, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 4, start: 0, end: 2, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 5, start: 0, end: 2, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 6, start: 0, end: 2, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 7, start: 0, end: 2, stroke: 0.04em + rgb("#dddddd")),

 table.hline(y: 1, start: 0, end: 2, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 7, start: 0, end: 2, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 0, start: 0, end: 2, stroke: 0.06em + rgb("#999999")),
 table.vline(x: 0, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
    // tinytable lines before

    // tinytable header start
    table.header(
      repeat: true,
[Type of Justification], [When is this justification applicable?],
    ),
    // tinytable header end

    // tinytable cell content after
[Measure entire population], [A researcher can specify the entire population, it is finite, and it is possible to measure (almost) every entity in the population.],
[Resource constraints], [Limited resources are the primary reason for the choice of the sample size a researcher can collect.],
[Accuracy], [The research question focusses on the size of a parameter, and a researcher collects sufficient data to have an estimate with a desired level of accuracy.],
[A-priori power analysis], [The research question has the aim to test whether certain effect sizes can be statistically rejected with a desired statistical power.],
[Heuristics], [A researcher decides upon the sample size based on a heuristic, general rule or norm that is described in the literature, or communicated orally.],
[No justification], [A researcher has no reason to choose a specific sample size, or does not have a clearly specified inferential goal and wants to communicate this honestly.],

    // tinytable footer after

  ) // end table

  // tinytable align-figure after

] // end block
], caption: figure.caption(
position: top, 
[
Types of justification for sample size decisions, and when each applies. Adapted from Lakens (2022).
]), 
kind: "quarto-float-tbl", 
supplement: "Table", 
)
<tbl-lakens-justification>


Based on my conversations with various people in the learning and instruction lab, as well as many folks in other psychology and human neuroscience labs, there is a discrepancy between how people say they plan studies (or how they would like to plan studies) and how they plan studies in practice. Most people try to concoct an #emph[a-priori] power analysis, since that seems to be deemed more acceptable in mainstream journals and general discourse. But scratch beneath the surface and the most common approach #emph[in practice] is the "resource constraints" approach. This is not a criticism, it is simply an observation.

The resource constraints approach targets the maximum reasonable sample size possible based on the resources available. This resource-based approach lends itself to planning via determining the minimal statistically detectable effect, or a sensitivity power analysis (rather than an #emph[a-priori] power analysis; see #ref(<tbl-lakens-evaluation>, supplement: [Table])). Using resource constraints to determine effect size sensitivity would be a lot simpler than the simulation-based approaches outlined below, as it determines the size of an effect that one could detect with a specified research design and level of statistical power. So, before you get lost digging into the weeds below, I would strongly suggest that you have a conversation with your research group about the implications of a resource constraints approach within the context of your project. A resource constraints approach will save you a lot of time, and in the majority of cases it will more straightforwardly embody how your sample size is being set in practice.

For reasonably simple designs and analyses that avoid more complex, multi-level modelling approaches, a tool like #link("https://www.psychologie.hhu.de/arbeitsgruppen/allgemeine-psychologie-und-arbeitspsychologie/gpower")[G\*Power] can be very useful. And even if you plan on fitting a multi-level model, G\*Power can be useful to give you a quick-and-dirty ballpark estimate based on a simplified aspect of your research design. So, I would recommend becoming familiar with G\*Power.

#figure([
#show figure: set block(breakable: false)

#block[ // start block

  #let style-dict = (
    // tinytable style-dict after
    "1_1": 0, "3_1": 0, "5_1": 0, "1_0": 1, "3_0": 1, "5_0": 1, "0_0": 2, "2_0": 2, "4_0": 2, "6_0": 2, "0_1": 2, "2_1": 3, "4_1": 3, "6_1": 3
  )

  #let style-array = ( 
    // tinytable cell style after
    (background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (bold: true, background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (bold: true, fontsize: 0.9em, align: left,),
    (fontsize: 0.9em, align: left,),
  )

  // Helper function to get cell style
  #let get-style(x, y) = {
    let key = str(y) + "_" + str(x)
    if key in style-dict { style-array.at(style-dict.at(key)) } else { none }
  }

  #show table.cell: it => {
    if style-array.len() == 0 { return it }
    
    let style = get-style(it.x, it.y)
    if style == none { return it }
    
    let tmp = it
    if ("fontsize" in style) { tmp = text(size: style.fontsize, tmp) }
    if ("color" in style) { tmp = text(fill: style.color, tmp) }
    if ("indent" in style) { tmp = pad(left: style.indent, tmp) }
    if ("underline" in style) { tmp = underline(tmp) }
    if ("italic" in style) { tmp = emph(tmp) }
    if ("bold" in style) { tmp = strong(tmp) }
    if ("mono" in style) { tmp = text(font: "DejaVu Sans Mono", size: 0.95em, tmp) }
    if ("strikeout" in style) { tmp = strike(tmp) }
    if ("smallcaps" in style) { tmp = smallcaps(tmp) }
    tmp
  }

  // tinytable align-figure before

  #table( // tinytable table start
    columns: (25.00%, 75.00%),
    stroke: none,
    rows: auto,
    align: (x, y) => {
      let style = get-style(x, y)
      if style != none and "align" in style { style.align } else { left }
    },
    fill: (x, y) => {
      let style = get-style(x, y)
      if style != none and "background" in style { style.background }
    },
 table.hline(y: 2, start: 0, end: 2, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 3, start: 0, end: 2, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 4, start: 0, end: 2, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 5, start: 0, end: 2, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 6, start: 0, end: 2, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 7, start: 0, end: 2, stroke: 0.04em + rgb("#dddddd")),

 table.hline(y: 1, start: 0, end: 2, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 7, start: 0, end: 2, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 0, start: 0, end: 2, stroke: 0.06em + rgb("#999999")),
 table.vline(x: 0, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
    // tinytable lines before

    // tinytable header start
    table.header(
      repeat: true,
[Type of Evaluation], [Which question should a researcher ask?],
    ),
    // tinytable header end

    // tinytable cell content after
[Smallest effect size of interest], [What is the smallest effect size that is considered theoretically or practically interesting?],
[The minimal statistically detectable effect], [Given the test and sample size, what is the critical effect size that can be statistically significant?],
[Expected effect size], [Which effect size is expected based on theoretical predictions or previous research?],
[Width of confidence interval], [Which effect sizes are excluded based on the expected width of the confidence interval around the effect size?],
[Sensitivity power analysis], [Across a range of possible effect sizes, which effects does a design have sufficient power to detect when performing a hypothesis test?],
[Distribution of effect sizes in a research area], [What is the empirical range of effect sizes in a specific research area, in which effects are a priori unlikely to be observed?],

    // tinytable footer after

  ) // end table

  // tinytable align-figure after

] // end block
], caption: figure.caption(
position: top, 
[
Ways to evaluate which effect sizes are interesting when planning a study. Adapted from Lakens (2022).
]), 
kind: "quarto-float-tbl", 
supplement: "Table", 
)
<tbl-lakens-evaluation>


But, if you want to plan a study that does try to capture the nested or multi-level nature of the data, such as by allowing for variation across participants or measurement items @barrRandomEffectsStructure2013, then things get complicated fast. And we need to harness the power of data simulation. So, if you're a sucker for punishment, and if you want a more involved and simulation-based approach to planning a study, then continue reading.

The approach is primarily based on two resources: a series of #link("https://solomonkurz.netlify.app/tags/power/")[blog posts] by Solomon Kurz, and an R package called #link("https://www.scienceverse.org/faux/")[#NormalTok("faux");] by Lisa DeBruine (see this #link("https://www.youtube.com/watch?v=O8YRgcgsk2s")[talk]). There are also many other simulation-based approaches to plan studies with multi-level models (see the bottom of this #link("https://www.scienceverse.org/faux/")[link] for details). More generally, I would strongly recommend using data simulation for a variety of reasons throughout the scientific workflow that extend beyond planning @gelman2024before@debruineUnderstandingMixedEffectsModels2021. See these #link("https://debruine.github.io/talks/EMPSEB-fake-it-2023/#/title-slide")[slides] by Lisa DeBruine for a nice summary.

The basic approach that I follow here is as follows:

+ Find existing data.
+ Fit a model to the data.
+ Use the model to guide expectations on multi-level structure.
+ Use simulations to vary parameters and guide sample size decisions.

== Read in the data and models
<read-in-the-data-and-models>
Here we use simulated data, which is based on the structure of existing data from a PhD student project. So this is not real data, it is synthetic. But it has the structure of the dataset previously collected in the lab. And this is useful when it comes to guiding expectations regarding such things as typical effect sizes and variability that one might expect from very similar research designs, measures, populations and sample sizes.

Here I read the data in and simplify the research design for the ease of this worked example. I then look at the first few rows of data.

#block[
#Skylighting(([#NormalTok("sim_dat ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read_csv");#NormalTok("(");],
[#NormalTok("  ");#StringTok("\"data/sim_dat.csv\"");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("show_col_types =");#NormalTok(" ");#ConstantTok("FALSE");],
[#NormalTok(") ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(test_time ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"delay\"");#NormalTok(") ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#SpecialCharTok("-");#NormalTok("test_time) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("group =");#NormalTok(" ");#FunctionTok("factor");#NormalTok("(");],
[#NormalTok("      group,");],
[#NormalTok("      ");#AttributeTok("levels =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"control\"");#NormalTok(", ");#StringTok("\"embodied\"");#NormalTok(")");],
[#NormalTok("    )");],
[#NormalTok("  )");],
[#FunctionTok("head");#NormalTok("(sim_dat)");],));
#block[
#Skylighting(([#NormalTok("# A tibble: 6 × 5");],
[#NormalTok("  pid   item_id group   correct pre_score_z");],
[#NormalTok("  <chr>   <dbl> <fct>     <dbl>       <dbl>");],
[#NormalTok("1 P001       22 control       1       0.361");],
[#NormalTok("2 P001       23 control       1       0.361");],
[#NormalTok("3 P001       28 control       0       0.361");],
[#NormalTok("4 P001       25 control       0       0.361");],
[#NormalTok("5 P001       17 control       1       0.361");],
[#NormalTok("6 P001       19 control       0       0.361");],));
]
#Skylighting(([#CommentTok("# glimpse(sim_dat)");],
[#CommentTok("# summary(sim_dat)");],));
]
And read in a model object (if already computed, as they have been in this example project).

#block[
#Skylighting(([#NormalTok("fit_b1 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("readRDS");#NormalTok("(");#StringTok("\"models/fit_b1.rds\"");#NormalTok(")");],));
]
== Summarise and plot the data
<summarise-and-plot-the-data>
Summarise and plot the data (#ref(<fig-planning-data>, supplement: [Figure])).

#block[
#Skylighting(([#NormalTok("sim_summary ");#OtherTok("<-");#NormalTok(" sim_dat ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(");#SpecialCharTok("!");#FunctionTok("is.na");#NormalTok("(correct)) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("summarise");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("score =");#NormalTok(" ");#FunctionTok("sum");#NormalTok("(correct),");],
[#NormalTok("    ");#AttributeTok("n_items =");#NormalTok(" ");#FunctionTok("n");#NormalTok("(),");],
[#NormalTok("    ");#AttributeTok(".by =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(pid, group)");],
[#NormalTok("  ) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("arrange");#NormalTok("(pid, group)");],
[],
[#FunctionTok("head");#NormalTok("(sim_summary)");],));
#block[
#Skylighting(([#NormalTok("# A tibble: 6 × 4");],
[#NormalTok("  pid   group    score n_items");],
[#NormalTok("  <chr> <fct>    <dbl>   <int>");],
[#NormalTok("1 P001  control      4       8");],
[#NormalTok("2 P002  control      1       8");],
[#NormalTok("3 P003  embodied     2       8");],
[#NormalTok("4 P004  control      0       8");],
[#NormalTok("5 P006  control      3       8");],
[#NormalTok("6 P007  embodied     6       8");],));
]
#Skylighting(([#CommentTok("# glimpse(sim_summary)");],));
]
#figure([
#box(image("01-planning_files/figure-typst/fig-planning-data-1.svg"))
], caption: figure.caption(
position: bottom, 
[
Score (number of correct responses out of 8) by group in the simulated data. Dots show individual participants and histograms show the distribution of scores. Black points and vertical lines show the mean ± 1 standard error, and the line between them connects the group means.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-planning-data>


== Fit a model
<fit-a-model>
Here we fit a "maximal" model, which includes all varying effects specified by the design. Varying effects are called "random" effects in frequentist language. See #cite(<barrRandomEffectsStructure2013>, form: "prose") for a clear justification of the "maximal" approach.

To help develop understanding, I will build up to the maximal model here by showing the formulas for two other models first.

+ A single-level model, with no varying effects. The outcome (correct or not) is predicted by group (embodied vs control), and pre\_score\_z is standardised pre-test score regressor to adjust for differences across participants at baseline.

  #Skylighting(([#NormalTok("formula ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("bf");#NormalTok("(");],
  [#NormalTok("  correct ");#SpecialCharTok("~");#NormalTok(" group ");#SpecialCharTok("+");#NormalTok(" pre_score_z");],
  [#NormalTok(")");],));

+ Add varying intercepts by participant (#NormalTok("pid");).

  #Skylighting(([#NormalTok("formula ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("bf");#NormalTok("(");],
  [#NormalTok("  correct ");#SpecialCharTok("~");#NormalTok(" group ");#SpecialCharTok("+");#NormalTok(" pre_score_z ");#SpecialCharTok("+");],
  [#NormalTok("    (");#DecValTok("1");#NormalTok(" ");#SpecialCharTok("|");#NormalTok(" pid)");],
  [#NormalTok(")");],));

+ Add varying intercepts and varying slopes for group by item (#NormalTok("item_id");).

  #Skylighting(([#NormalTok("formula ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("bf");#NormalTok("(");],
  [#NormalTok("  correct ");#SpecialCharTok("~");#NormalTok(" group ");#SpecialCharTok("+");#NormalTok(" pre_score_z ");#SpecialCharTok("+");],
  [#NormalTok("    (");#DecValTok("1");#NormalTok(" ");#SpecialCharTok("|");#NormalTok(" pid) ");#SpecialCharTok("+");],
  [#NormalTok("    (");#DecValTok("1");#NormalTok(" ");#SpecialCharTok("+");#NormalTok(" group ");#SpecialCharTok("|");#NormalTok(" item_id)");],
  [#NormalTok(")");],));

Below, we will only fit one model using formula 3.

#block[
#Skylighting(([#DocumentationTok("## formula");],
[#NormalTok("formula ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("bf");#NormalTok("(");],
[#NormalTok("  correct ");#SpecialCharTok("~");],
[#NormalTok("    group ");#SpecialCharTok("+");],
[#NormalTok("    pre_score_z ");#SpecialCharTok("+");],
[#NormalTok("    (");#DecValTok("1");#NormalTok(" ");#SpecialCharTok("|");#NormalTok(" pid) ");#SpecialCharTok("+");],
[#NormalTok("    (");#DecValTok("1");#NormalTok(" ");#SpecialCharTok("+");#NormalTok(" group ");#SpecialCharTok("|");#NormalTok(" item_id)");],
[#NormalTok(")");],
[],
[#DocumentationTok("## check priors");],
[#FunctionTok("get_prior");#NormalTok("(formula, ");#AttributeTok("data =");#NormalTok(" sim_dat, ");#AttributeTok("family =");#NormalTok(" ");#FunctionTok("bernoulli");#NormalTok("())");],
[],
[#DocumentationTok("## set priors");],
[#NormalTok("priors ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");],
[#NormalTok("  ");#FunctionTok("prior");#NormalTok("(");#FunctionTok("normal");#NormalTok("(");#DecValTok("0");#NormalTok(", ");#DecValTok("2");#NormalTok("), ");#AttributeTok("class =");#NormalTok(" Intercept),");],
[#NormalTok("  ");#FunctionTok("prior");#NormalTok("(");#FunctionTok("normal");#NormalTok("(");#DecValTok("0");#NormalTok(", ");#DecValTok("1");#NormalTok("), ");#AttributeTok("class =");#NormalTok(" b),");],
[#NormalTok("  ");#FunctionTok("prior");#NormalTok("(");#FunctionTok("exponential");#NormalTok("(");#DecValTok("1");#NormalTok("), ");#AttributeTok("class =");#NormalTok(" sd),");],
[#NormalTok("  ");#FunctionTok("prior");#NormalTok("(");#FunctionTok("lkj");#NormalTok("(");#DecValTok("2");#NormalTok("), ");#AttributeTok("class =");#NormalTok(" cor)");],
[#NormalTok(")");],
[],
[#DocumentationTok("## fit the model");],
[#NormalTok("fit_b1 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("brm");#NormalTok("(");],
[#NormalTok("  ");#AttributeTok("formula =");#NormalTok(" formula,");],
[#NormalTok("  ");#AttributeTok("data =");#NormalTok(" sim_dat,");],
[#NormalTok("  ");#AttributeTok("family =");#NormalTok(" ");#FunctionTok("bernoulli");#NormalTok("(),");],
[#NormalTok("  ");#AttributeTok("prior =");#NormalTok(" priors,");],
[#NormalTok("  ");#AttributeTok("chains =");#NormalTok(" ");#DecValTok("4");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("cores =");#NormalTok(" ");#DecValTok("24");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("iter =");#NormalTok(" ");#DecValTok("4000");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("warmup =");#NormalTok(" ");#DecValTok("2000");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("seed =");#NormalTok(" ");#DecValTok("123");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("save_pars =");#NormalTok(" ");#FunctionTok("save_pars");#NormalTok("(");#AttributeTok("all =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok("),");],
[#NormalTok("  ");#AttributeTok("file =");#NormalTok(" ");#StringTok("\"models/fit_b1\"");],
[#NormalTok(")");],));
]
Here is the model summary, along with a posterior predictive check (#ref(<fig-ppcheck-b1>, supplement: [Figure])).

#Skylighting(([#CommentTok("# Summary");],
[#FunctionTok("summary");#NormalTok("(fit_b1)");],));
#block[
#Skylighting(([#NormalTok(" Family: bernoulli ");],
[#NormalTok("  Links: mu = logit ");],
[#NormalTok("Formula: correct ~ group + pre_score_z + (1 | pid) + (1 + group | item_id) ");],
[#NormalTok("   Data: sim_dat (Number of observations: 864) ");],
[#NormalTok("  Draws: 4 chains, each with iter = 4000; warmup = 2000; thin = 1;");],
[#NormalTok("         total post-warmup draws = 8000");],
[],
[#NormalTok("Multilevel Hyperparameters:");],
[#NormalTok("~item_id (Number of levels: 8) ");],
[#NormalTok("                             Estimate Est.Error l-95% CI u-95% CI");],
[#NormalTok("sd(Intercept)                    1.24      0.37     0.72     2.13");],
[#NormalTok("sd(groupembodied)                0.19      0.16     0.01     0.59");],
[#NormalTok("cor(Intercept,groupembodied)    -0.11      0.44    -0.85     0.74");],
[#NormalTok("                             Rhat Bulk_ESS Tail_ESS");],
[#NormalTok("sd(Intercept)                1.00     3567     5137");],
[#NormalTok("sd(groupembodied)            1.00     5716     4972");],
[#NormalTok("cor(Intercept,groupembodied) 1.00    13905     6087");],
[],
[#NormalTok("~pid (Number of levels: 108) ");],
[#NormalTok("              Estimate Est.Error l-95% CI u-95% CI Rhat Bulk_ESS");],
[#NormalTok("sd(Intercept)     1.03      0.14     0.76     1.34 1.00     3544");],
[#NormalTok("              Tail_ESS");],
[#NormalTok("sd(Intercept)     5113");],
[],
[#NormalTok("Regression Coefficients:");],
[#NormalTok("              Estimate Est.Error l-95% CI u-95% CI Rhat Bulk_ESS");],
[#NormalTok("Intercept        -0.17      0.47    -1.10     0.78 1.00     2864");],
[#NormalTok("groupembodied     0.15      0.27    -0.37     0.68 1.00     6588");],
[#NormalTok("pre_score_z       0.31      0.13     0.06     0.56 1.00     6161");],
[#NormalTok("              Tail_ESS");],
[#NormalTok("Intercept         4051");],
[#NormalTok("groupembodied     6915");],
[#NormalTok("pre_score_z       6059");],
[],
[#NormalTok("Draws were sampled using sample(hmc). For each parameter, Bulk_ESS");],
[#NormalTok("and Tail_ESS are effective sample size measures, and Rhat is the potential");],
[#NormalTok("scale reduction factor on split chains (at convergence, Rhat = 1).");],));
]
#Skylighting(([#CommentTok("# Diagnostics");],
[#FunctionTok("pp_check");#NormalTok("(fit_b1, ");#AttributeTok("ndraws =");#NormalTok(" ");#DecValTok("100");#NormalTok(", ");#AttributeTok("type =");#NormalTok(" ");#StringTok("\"bars_grouped\"");#NormalTok(", ");#AttributeTok("group =");#NormalTok(" ");#StringTok("\"group\"");#NormalTok(")");],));
#figure([
#box(image("01-planning_files/figure-typst/fig-ppcheck-b1-1.svg"))
], caption: figure.caption(
position: bottom, 
[
Posterior predictive check for model fit\_b1 by group. Bars show the observed number of incorrect (0) and correct (1) responses. Points and lines show the median and 90% interval of 100 datasets simulated from the model. Good agreement suggests that the model captures overall accuracy in each group.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-ppcheck-b1>


== Understanding effect sizes under the logit link
<sec-effect-sizes>
Only read this section (#ref(<sec-effect-sizes>, supplement: [Section])) if you want to read more on understanding effect sizes in logistic regression.

Before running simulations, it is worth establishing a clear mapping between the model's native parameterisation, and effect sizes that are interpretable to a general audience. This section documents that mapping as a reference point for collaborators and for later guidance on simulation-based design choices.

=== The scale problem
<the-scale-problem>
Model #NormalTok("fit_b1"); uses a Bernoulli likelihood with the logit link, so all regression coefficients live on the #strong[log-odds scale]. The posterior estimate for #NormalTok("groupembodied"); is 0.15 (95% CI: −0.37, 0.68). This means that being in the embodied group increases the log-odds of a correct response by 0.15 relative to control. A number that is essentially uninterpretable on its own.

There are three useful scales for communicating this effect, each suited to a different audience.

==== Scale 1 --- Odds ratio
<scale-1-odds-ratio>
Exponentiating the log-odds coefficient converts it to an #strong[odds ratio] (OR):

#block[
#Skylighting(([#FunctionTok("exp");#NormalTok("(");#FloatTok("0.15");#NormalTok(") ");#CommentTok("# point estimate → 1.16");],));
#block[
#Skylighting(([#NormalTok("[1] 1.161834");],));
]
#Skylighting(([#FunctionTok("exp");#NormalTok("(");#SpecialCharTok("-");#FloatTok("0.37");#NormalTok(") ");#CommentTok("# lower 95% CI  → 0.69");],));
#block[
#Skylighting(([#NormalTok("[1] 0.6907343");],));
]
#Skylighting(([#FunctionTok("exp");#NormalTok("(");#FloatTok("0.68");#NormalTok(") ");#CommentTok("# upper 95% CI  → 1.97");],));
#block[
#Skylighting(([#NormalTok("[1] 1.973878");],));
]
]
An OR of 1.16 means the odds of a correct response are 16% higher in the embodied group. ORs are standard in clinical and epidemiological reporting but still require some statistical literacy. Crucially, the 95% CI on the OR scale \[0.69, 1.97\] comfortably spans 1.0, reflecting the substantial uncertainty in this estimate.

==== Scale 2 --- Probability scale
<scale-2-probability-scale>
The most interpretable scale for a general audience is the #strong[probability] of a correct response. Converting from log-odds to probability requires a baseline, which is provided by the model intercept (−0.17 at #NormalTok("pre_score_z = 0");, reference group = control). The conversion uses the inverse-logit function #NormalTok("plogis()");:

#block[
#Skylighting(([#FunctionTok("plogis");#NormalTok("(");#SpecialCharTok("-");#FloatTok("0.17");#NormalTok(") ");#CommentTok("# control group baseline: ~0.46");],));
#block[
#Skylighting(([#NormalTok("[1] 0.4576021");],));
]
#Skylighting(([#FunctionTok("plogis");#NormalTok("(");#SpecialCharTok("-");#FloatTok("0.17");#NormalTok(" ");#SpecialCharTok("+");#NormalTok(" ");#FloatTok("0.15");#NormalTok(") ");#CommentTok("# embodied group:         ~0.50");],));
#block[
#Skylighting(([#NormalTok("[1] 0.4950002");],));
]
]
The implied effect in plain language is as follows. For an average participant with an average pre-test score, answering an average item, the model estimates roughly #strong[46% correct in control vs.~50% correct in embodied]. A difference of approximately 4 percentage points (Δ#emph[p] ≈ 0.04).

Note that this calculation uses fixed-effect point estimates only and sets the varying effects to zero. It therefore represents the predicted probability for a hypothetical average participant on a hypothetical average item, rather than the average probability across all participants and items. This is noteworthy because individual participants and items vary substantially around this value (see the varying effects SDs in #NormalTok("summary(fit_b1)");).

==== Scale 3 --- Cohen's #emph[h]
<scale-3-cohens-h>
For collaborators accustomed to thinking in terms of Cohen's #emph[d], #strong[Cohen's h] is the natural standardised effect size for a difference between two proportions:

#block[
#Skylighting(([#CommentTok("# h = 2 * arcsin(sqrt(p1)) - 2 * arcsin(sqrt(p2))");],
[#DecValTok("2");#NormalTok(" ");#SpecialCharTok("*");#NormalTok(" ");#FunctionTok("asin");#NormalTok("(");#FunctionTok("sqrt");#NormalTok("(");#FloatTok("0.50");#NormalTok(")) ");#SpecialCharTok("-");#NormalTok(" ");#DecValTok("2");#NormalTok(" ");#SpecialCharTok("*");#NormalTok(" ");#FunctionTok("asin");#NormalTok("(");#FunctionTok("sqrt");#NormalTok("(");#FloatTok("0.46");#NormalTok(")) ");#CommentTok("# → ~0.08");],));
#block[
#Skylighting(([#NormalTok("[1] 0.08008558");],));
]
]
Conventional benchmarks for #emph[h]: 0.2 = small, 0.5 = medium, 0.8 = large. The current point estimate (#emph[h] ≈ 0.08) is well below the conventional small-effect threshold, although the wide credible interval means that larger effects cannot be ruled out.

=== Summary table
<summary-table>
#ref(<tbl-effect-sizes>, supplement: [Table]) shows how different log-odds values translate across all three scales, anchored at the model's estimated baseline (intercept = −0.17, #emph[p]#sub[control] ≈ 0.46). These values define the simulation grid used in #ref(<sec-sims>, supplement: [Section]).

#figure([
#show figure: set block(breakable: false)

#block[ // start block

  #let style-dict = (
    // tinytable style-dict after
    "1_0": 0, "3_0": 0, "1_1": 1, "3_1": 1, "1_2": 1, "3_2": 1, "1_3": 1, "3_3": 1, "1_4": 1, "3_4": 1, "1_5": 1, "3_5": 1, "1_6": 1, "3_6": 1, "0_0": 2, "0_1": 3, "0_2": 3, "0_3": 3, "0_4": 3, "0_5": 3, "0_6": 3, "2_0": 4, "4_0": 4, "2_1": 5, "4_1": 5, "2_2": 5, "4_2": 5, "2_3": 5, "4_3": 5, "2_4": 5, "4_4": 5, "2_5": 5, "4_5": 5, "2_6": 5, "4_6": 5
  )

  #let style-array = ( 
    // tinytable cell style after
    (background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (background: rgb("#f2f2f2"), fontsize: 0.9em, align: right,),
    (bold: true, fontsize: 0.9em, align: left,),
    (bold: true, fontsize: 0.9em, align: right,),
    (fontsize: 0.9em, align: left,),
    (fontsize: 0.9em, align: right,),
  )

  // Helper function to get cell style
  #let get-style(x, y) = {
    let key = str(y) + "_" + str(x)
    if key in style-dict { style-array.at(style-dict.at(key)) } else { none }
  }

  #show table.cell: it => {
    if style-array.len() == 0 { return it }
    
    let style = get-style(it.x, it.y)
    if style == none { return it }
    
    let tmp = it
    if ("fontsize" in style) { tmp = text(size: style.fontsize, tmp) }
    if ("color" in style) { tmp = text(fill: style.color, tmp) }
    if ("indent" in style) { tmp = pad(left: style.indent, tmp) }
    if ("underline" in style) { tmp = underline(tmp) }
    if ("italic" in style) { tmp = emph(tmp) }
    if ("bold" in style) { tmp = strong(tmp) }
    if ("mono" in style) { tmp = text(font: "DejaVu Sans Mono", size: 0.95em, tmp) }
    if ("strikeout" in style) { tmp = strike(tmp) }
    if ("smallcaps" in style) { tmp = smallcaps(tmp) }
    tmp
  }

  // tinytable align-figure before

  #table( // tinytable table start
    columns: (27.00%, 13.00%, 12.00%, 12.00%, 15.00%, 9.00%, 12.00%),
    stroke: none,
    rows: auto,
    align: (x, y) => {
      let style = get-style(x, y)
      if style != none and "align" in style { style.align } else { left }
    },
    fill: (x, y) => {
      let style = get-style(x, y)
      if style != none and "background" in style { style.background }
    },
 table.hline(y: 2, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 3, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 4, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 5, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),

 table.hline(y: 1, start: 0, end: 7, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 5, start: 0, end: 7, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 0, start: 0, end: 7, stroke: 0.06em + rgb("#999999")),
 table.vline(x: 0, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 4, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 5, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 6, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 4, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 5, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 6, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 7, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),
    // tinytable lines before

    // tinytable header start
    table.header(
      repeat: true,
[Label], [Log-odds (β)], [Odds ratio], [p (control)], [p (embodied)], [Δp], [Cohen's h],
    ),
    // tinytable header end

    // tinytable cell content after
[Observed (model estimate)], [0.15], [1.16], [0.46], [0.50], [0.04], [0.08],
[Small], [0.40], [1.49], [0.46], [0.56], [0.10], [0.20],
[Small to medium], [0.87], [2.39], [0.46], [0.67], [0.21], [0.43],
[Medium to large], [1.39], [4.01], [0.46], [0.77], [0.31], [0.65],

    // tinytable footer after

  ) // end table

  // tinytable align-figure after

] // end block
], caption: figure.caption(
position: top, 
[
Effect size translations from log-odds to interpretable scales, anchored at the estimated baseline probability for the control group (p ≈ 0.46, corresponding to an intercept of −0.17 on the log-odds scale).
]), 
kind: "quarto-float-tbl", 
supplement: "Table", 
)
<tbl-effect-sizes>


The simulation grid varies #NormalTok("β"); across these four levels, crossed with a range of sample sizes. The log-odds value enters the data-generating process directly. The remaining columns are reported to make clear what each simulation scenario corresponds to substantively.

== From effect sizes to posterior inference
<from-effect-sizes-to-posterior-inference>
Once a simulated dataset has been generated and a model fitted, we can use the #NormalTok("add_epred_draws()"); function from the #NormalTok("tidybayes"); R package to express the effect on the probability scale. Unlike the point estimates used above, this gives a full posterior distribution, so it carries through the uncertainty in the fixed effects. Setting #NormalTok("re_formula = NA"); leaves out the varying effects, so the predictions are for an average participant on an average item:

#block[
#Skylighting(([#CommentTok("# newdata grid: one row per group, pre_score_z held at 0");],
[#NormalTok("nd ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("tibble");#NormalTok("(");],
[#NormalTok("  ");#AttributeTok("group =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"control\"");#NormalTok(", ");#StringTok("\"embodied\"");#NormalTok("),");],
[#NormalTok("  ");#AttributeTok("pre_score_z =");#NormalTok(" ");#DecValTok("0");],
[#NormalTok(")");],
[],
[#CommentTok("# posterior over Δp for a single fitted model");],
[#CommentTok("# sim_b1 is fitted later in this chapter");],
[#NormalTok("delta_p_post ");#OtherTok("<-");#NormalTok(" sim_b1 ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("add_epred_draws");#NormalTok("(");#AttributeTok("newdata =");#NormalTok(" nd, ");#AttributeTok("re_formula =");#NormalTok(" ");#ConstantTok("NA");#NormalTok(") ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("compare_levels");#NormalTok("(.epred, ");#AttributeTok("by =");#NormalTok(" group) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("summarise");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("median =");#NormalTok(" ");#FunctionTok("median");#NormalTok("(.epred),");],
[#NormalTok("    ");#AttributeTok("q025 =");#NormalTok(" ");#FunctionTok("quantile");#NormalTok("(.epred, ");#FloatTok("0.025");#NormalTok("),");],
[#NormalTok("    ");#AttributeTok("q975 =");#NormalTok(" ");#FunctionTok("quantile");#NormalTok("(.epred, ");#FloatTok("0.975");#NormalTok("),");],
[#NormalTok("    ");#AttributeTok("width =");#NormalTok(" q975 ");#SpecialCharTok("-");#NormalTok(" q025");],
[#NormalTok("  )");],));
]
Two notes on terminology worth clarifying for collaborators unfamiliar with #NormalTok("tidybayes"); functions:

- #strong[#NormalTok("add_epred_draws()");] returns the posterior over the #emph[expected probability] --- i.e., #NormalTok("plogis(η)"); for each draw --- and is the right tool for estimating and comparing group-level probabilities. It does #emph[not] return 0/1 outcomes.

- #strong[#NormalTok("add_predicted_draws()");] goes one step further, drawing a 0 or 1 from #NormalTok("Bernoulli(p)"); for each draw. This adds observation-level noise on top of parameter uncertainty and is primarily useful for posterior predictive checks (e.g., #NormalTok("pp_check()");).

=== Precision as the target, not just power
<precision-as-the-target-not-just-power>
In a Bayesian simulation study, the most natural design target is #strong[posterior precision], rather than a binary powered/underpowered verdict. Across simulation iterations, we can summarise:

- #strong[Directional accuracy]: proportion of iterations where the posterior median is in the correct direction.
- #strong[95% CI exclusion]: proportion of iterations where the 95% credible interval on Δ#emph[p] excludes zero (the NHST-adjacent criterion) or some other more relevant and justifiable reference value.
- #strong[Interval width]: mean width of the 95% CI on Δ#emph[p] across iterations --- how precisely can we estimate the accuracy difference at a given #emph[N]?

The last metric is arguably the most useful for design decisions. Rather than asking "can we detect the effect?", we ask "how precisely can we characterise it?". For example, an interval of ±5 percentage points (a width of 10) on Δ#emph[p] means we can estimate the accuracy difference to within that margin. For simplicity, the simulations below summarise the group effect on the log-odds scale, but the same approach works for Δ#emph[p].

== Before we simulate: key questions and considerations
<before-we-simulate-key-questions-and-considerations>
The previous section established how to read and translate the effect size estimates from model #NormalTok("fit_b1");. Before proceeding to formal simulations, it is worth pausing to ask a set of questions. This is not a mechanical step. It is a scientific one. The goal is to arrive at the simulation with a clear sense of #emph[what we are trying to learn] and #emph[what design choices are still open].

The three questions below are not independent. They have a natural dependency structure, and working through them in order may minimise the chances of developing a study that optimises precision for an effect that may not be worth pursuing, or scaling up a design that could be restructured more efficiently. For some really helpful background context to effect sizes in psychological research more generally, I recommend first reading this paper by #cite(<funderEvaluatingEffectSize2019>, form: "prose").

=== Is the effect plausibly large enough to be worth pursuing?
<is-the-effect-plausibly-large-enough-to-be-worth-pursuing>
This is the first and most important question, and it is one that pilot data with wide uncertainty can still inform to some degree. With this said, we should always keep in mind that if pilot data is based on a tiny fraction of a "typical" dataset, then it will suffer from sampling variability to a larger degree and may over- or underestimate the true population value of interest.

The posterior estimate for the group effect in #NormalTok("fit_b1"); is β = 0.15 on the log-odds scale (95% CI: −0.37, 0.68), corresponding to Δ#emph[p] ≈ 4 percentage points at the estimated baseline. Using the same conversions as in #ref(<sec-effect-sizes>, supplement: [Section]), even the upper bound of the credible interval (\~17 percentage points, #emph[h] ≈ 0.34) would constitute only a small-to-moderate effect by conventional benchmarks. The lower bound corresponds to a small negative effect (\~9 percentage points in favour of control).

This is not a reason to abandon the research question. But it does frame the simulation work that follows. It is not a situation where the effect is clearly present, and the only question is how much data we need to estimate it precisely. The situation is different and other questions need asking:

- What is the #strong[minimum effect size that would be theoretically meaningful] or practically relevant in this context? If a 4 percentage point improvement in accuracy is too small to justify adoption, then we need a design sensitive enough to rule it #emph[out] as well as detect it when present.
- What does the #strong[wider literature] on embodied learning suggest about plausible effect magnitudes? If comparable manipulations typically produce effects in the 10--20 percentage point range, and the pilot estimate is consistent with that kind of range, then the question shifts to precision. If the literature suggests larger effects, the pilot may be flagging a design problem rather than a small true effect.

The simulation grid in #ref(<sec-sims>, supplement: [Section]) varies β across the range established in #ref(<sec-effect-sizes>, supplement: [Section]) precisely to avoid committing to a single assumed effect size. Power and precision are reported as a function of β and sample size, so the reader can evaluate their own substantive threshold on the resulting curves.

=== What does more data buy us, and how much more is feasible?
<what-does-more-data-buy-us-and-how-much-more-is-feasible>
Assuming the effect is worth pursuing, the next question is whether #emph[more of the same design] (i.e., more participants, same between-person structure) is a viable path to adequate precision.

Two features of the pilot data are relevant here.

First, the #strong[between-person variance is large]. The varying intercept SD for participants is estimated at 1.03 on the log-odds scale. This is substantial. It means there is considerable variability in overall accuracy across individuals, and this variability is pure noise in a between-person comparison. It inflates the uncertainty around the group effect without contributing any information about it. Any between-person design is fighting against this variance to some degree.

Second, the #strong[item-level variance is also non-trivial] (SD(item intercept) = 1.24), and there is a varying slope for group across items (SD = 0.19). This means the effect of the intervention varies somewhat across items, which adds a further source of uncertainty that does not disappear with more participants.

We can already form a rough expectation before simulating. Increasing N within the current between-person design will reduce uncertainty in the group effect, but the rate of return will be modest because precision improves slowly as N increases. Also, some uncertainty comes from variation across items, which is not reduced by adding participants. The simulations in #ref(<sec-sims>, supplement: [Section]) quantify this explicitly, but the pilot data already suggest we should think carefully about whether there is a more efficient design available (see #ref(<sec-design-change>, supplement: [Section]) below).

A practical consideration also applies here. What sample sizes are actually feasible? The current dataset has 108 participants. Doubling to \~200 may be straightforward, but scaling to 500+ may not be. The simulation section reports precision as a function of N across a range that spans plausible sample sizes, so collaborators can make an informed judgement about whether the precision gain at a given N justifies the recruitment cost.

=== Does the design itself need to change?
<sec-design-change>
This is often the highest-leverage question, and one that is easy to overlook when the default assumption is that a larger version of the current design is the natural next step.

The current design is #strong[between-person]. Each participant is assigned to either the control or embodied condition group, contributing data to one group only. The large between-person variance identified above (SD ≈ 1.03) makes this design less precise. Random assignment prevents individual differences from systematically favouring one group, but chance differences between the groups remain, and these add uncertainty to the estimated group effect.

A #strong[within-person design], in which each participant experiences both conditions (on different items or at different time points), would largely remove these overall differences between people from the comparison. The "group" comparison would then be estimated from within-person differences, removing a major source of noise in the group comparison. In practical terms, this is often equivalent to running a study with substantially more participants for the same data collection effort, although it introduces its own considerations (order effects, fatigue, item overlap). And for many research designs in psychology and education research, it is simply not possible to use a within-person design.

=== Summary: a decision sequence
<summary-a-decision-sequence>
The three questions above have a natural ordering that structures the simulation work that follows:

#figure([
#block[

#block[
#box(image("01-planning_files/figure-typst/mermaid-figure-1.png", height: 6.57in, width: 5.97in))

]

]
], caption: figure.caption(
position: bottom, 
[
A flowchart for deciding whether to simulate.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-pre-sim-flowchart>


This framing means the simulations in #ref(<sec-sims>, supplement: [Section]) are not a mechanical power calculation. They are a tool for navigating these decisions with the pilot data as a starting point, and the effect size table in #ref(<tbl-effect-sizes>, supplement: [Table]) as the reference for what "large enough" means in interpretable units.

== Run some simulations
<sec-sims>
=== Background sources
<background-sources>
The basic structure and code follow the examples outlined by Solomon Kurz in his 'power' blog #link("https://solomonkurz.netlify.app/tags/power/")[posts], and Lisa DeBruine's R package #link("https://www.scienceverse.org/faux/")[#NormalTok("faux");] @debruineUnderstandingMixedEffectsModels2021. The #NormalTok("faux"); package #link("https://www.scienceverse.org/faux/articles/")[vignettes] are particularly useful and worth working through.

You could also look at some examples that I wrote, which show how you might simulate multi-level data for a range of factorial designs: #link("https://github.com/rich-ramsey/sim_demo").

=== General approach
<general-approach>
The basic workflow is as follows:

+ Fit a regression model to data (real or simulated).
+ Use the regression model parameters to simulate new data.
+ Write a function to create 100s or 1000s of datasets and vary parameters of interest (e.g., sample size, trial count, effect size).
+ Summarise the simulated data to estimate likely power or precision of the various research designs.

=== Simulate one dataset
<simulate-one-dataset>
==== A simplified example to show the process
<a-simplified-example-to-show-the-process>
Let's just pretend that this is a single-level model (no varying effects) with two groups and one testing time. This may not be a sensible design to use in reality, but simple designs can be useful for thinking about simulating data. There are just two fixed effects. b0 is the intercept (control group) and b1 is the effect of group (the difference between embodied and control).

Create the data using the #NormalTok("faux"); package and plot them (#ref(<fig-sim-fixed>, supplement: [Figure])).

#Skylighting(([#DocumentationTok("## set some values");],
[#NormalTok("subj_n ");#OtherTok("<-");#NormalTok(" ");#DecValTok("108");#NormalTok(" ");#CommentTok("# number of subjects in total");],
[#NormalTok("group_n ");#OtherTok("<-");#NormalTok(" ");#DecValTok("2");#NormalTok(" ");#CommentTok("# number of pid groups");],
[#NormalTok("item_n ");#OtherTok("<-");#NormalTok(" ");#DecValTok("8");#NormalTok(" ");#CommentTok("# number of items");],
[],
[#CommentTok("# fixed effects");],
[#NormalTok("b0 ");#OtherTok("<-");#NormalTok(" ");#SpecialCharTok("-");#FloatTok("0.17");#NormalTok(" ");#CommentTok("# intercept");],
[#NormalTok("b1 ");#OtherTok("<-");#NormalTok(" ");#FloatTok("0.15");#NormalTok(" ");#CommentTok("# fixed effect groupembodied");],
[],
[#DocumentationTok("## make it reproducible");],
[#FunctionTok("set.seed");#NormalTok("(");#DecValTok("1");#NormalTok(")");],
[#DocumentationTok("## create the data");],
[#NormalTok("d0 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("add_random");#NormalTok("(");#AttributeTok("subj =");#NormalTok(" subj_n, ");#AttributeTok("item =");#NormalTok(" item_n) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("add_between");#NormalTok("(");#StringTok("\"subj\"");#NormalTok(", ");#AttributeTok("group =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"control\"");#NormalTok(", ");#StringTok("\"embodied\"");#NormalTok(")) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("add_contrast");#NormalTok("(");],
[#NormalTok("    ");#StringTok("\"group\"");#NormalTok(",");],
[#NormalTok("    ");#StringTok("\"treatment\"");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("add_cols =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("colnames =");#NormalTok(" ");#StringTok("\"group_contrast\"");],
[#NormalTok("  ) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#DocumentationTok("## calculate DV in log odds");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("y =");#NormalTok(" b0 ");#SpecialCharTok("+");#NormalTok(" b1 ");#SpecialCharTok("*");#NormalTok(" group_contrast) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#DocumentationTok("## convert log odds to probability");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("prob =");#NormalTok(" ");#FunctionTok("plogis");#NormalTok("(y)) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#DocumentationTok("## calculate outcome");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("correct =");#NormalTok(" ");#FunctionTok("rbinom");#NormalTok("(");#FunctionTok("n");#NormalTok("(), ");#AttributeTok("size =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");#AttributeTok("prob =");#NormalTok(" prob))");],
[],
[#FunctionTok("head");#NormalTok("(d0)");],));
#block[
#Skylighting(([#NormalTok("# A tibble: 6 × 7");],
[#NormalTok("  subj    item  group   group_contrast     y  prob correct");],
[#NormalTok("  <chr>   <chr> <fct>            <dbl> <dbl> <dbl>   <int>");],
[#NormalTok("1 subj001 item1 control              0 -0.17 0.458       0");],
[#NormalTok("2 subj001 item2 control              0 -0.17 0.458       0");],
[#NormalTok("3 subj001 item3 control              0 -0.17 0.458       1");],
[#NormalTok("4 subj001 item4 control              0 -0.17 0.458       1");],
[#NormalTok("5 subj001 item5 control              0 -0.17 0.458       0");],
[#NormalTok("6 subj001 item6 control              0 -0.17 0.458       1");],));
]
#Skylighting(([#CommentTok("# glimpse(d0)");],
[],
[#DocumentationTok("## check");],
[#CommentTok("# d0 |>");],
[#CommentTok("#   group_by(subj, group) |>");],
[#CommentTok("#   tally()");],
[],
[#DocumentationTok("## quick plots");],
[#NormalTok("d0 ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("ggplot");#NormalTok("(");#FunctionTok("aes");#NormalTok("(");#AttributeTok("x =");#NormalTok(" group, ");#AttributeTok("y =");#NormalTok(" prob, ");#AttributeTok("colour =");#NormalTok(" group, ");#AttributeTok("fill =");#NormalTok(" group)) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_jitter");#NormalTok("(");#AttributeTok("alpha =");#NormalTok(" ");#FloatTok("0.5");#NormalTok(", ");#AttributeTok("height =");#NormalTok(" ");#DecValTok("0");#NormalTok(", ");#AttributeTok("width =");#NormalTok(" ");#FloatTok("0.3");#NormalTok(") ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("scale_y_continuous");#NormalTok("(");#AttributeTok("limits =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#DecValTok("0");#NormalTok(", ");#DecValTok("1");#NormalTok(")) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("facet_wrap");#NormalTok("(");#SpecialCharTok("~");#NormalTok("item, ");#AttributeTok("nrow =");#NormalTok(" ");#DecValTok("2");#NormalTok(")");],
[],
[#DocumentationTok("## and zoom in to make the tiny effect of group easier to see");],
[#NormalTok("d0 ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("ggplot");#NormalTok("(");#FunctionTok("aes");#NormalTok("(");#AttributeTok("x =");#NormalTok(" group, ");#AttributeTok("y =");#NormalTok(" prob, ");#AttributeTok("colour =");#NormalTok(" group, ");#AttributeTok("fill =");#NormalTok(" group)) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_jitter");#NormalTok("(");#AttributeTok("alpha =");#NormalTok(" ");#FloatTok("0.5");#NormalTok(", ");#AttributeTok("height =");#NormalTok(" ");#DecValTok("0");#NormalTok(", ");#AttributeTok("width =");#NormalTok(" ");#FloatTok("0.3");#NormalTok(") ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("scale_y_continuous");#NormalTok("(");#AttributeTok("limits =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#FloatTok("0.45");#NormalTok(", ");#FloatTok("0.5");#NormalTok(")) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("facet_wrap");#NormalTok("(");#SpecialCharTok("~");#NormalTok("item, ");#AttributeTok("nrow =");#NormalTok(" ");#DecValTok("2");#NormalTok(")");],));
#quarto_super(
kind: 
"quarto-float-fig"
, 
caption: 
[
Probability of a correct response in data simulated with fixed effects only. Each panel is an item and each dot is a participant. Everyone in the same group has the same probability, for every item.
]
, 
label: 
<fig-sim-fixed>
, 
position: 
bottom
, 
supplement: 
"Figure"
, 
subcapnumbering: 
"(a)"
, 
[
#figure([
#box(image("01-planning_files/figure-typst/fig-sim-fixed-1.svg"))
], caption: figure.caption(
position: bottom, 
[
Full probability scale.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-sim-fixed-1>


#block[
#figure([
#box(image("01-planning_files/figure-typst/fig-sim-fixed-2.svg"))
], caption: figure.caption(
position: bottom, 
[
Zoomed in to show the small difference between groups.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-sim-fixed-2>


]
]
)
The point here is just to see that a "fixed-effects only" model has the same probability estimate for all participants in a group (dots in #ref(<fig-sim-fixed>, supplement: [Figure])) and all items (panels in #ref(<fig-sim-fixed>, supplement: [Figure])). That is nothing new, it merely shows what a fixed-effects only model is doing. And it makes clear the relatively unrealistic assumptions that that kind of model entails. It is not that these models cannot be useful, just that when you study human beings, as well as a variety of different stimuli/items, they are likely to be more variable than is captured by this kind of model. And for this kind of fixed-effects only model, if you are OK with using frequentist stats, then a programme like G\*Power would be fine to give you a ballpark estimate of power. But in most cases, a more complex model would seem better suited to studying human behaviour @barrRandomEffectsStructure2013@mcelreathStatisticalRethinkingBayesian2020.

==== A more realistic model
<a-more-realistic-model>
We already have the model object (fit\_b1) fitted to existing data, so (1) in the above general workflow has been completed.

Look at the model summary as a reminder.

#block[
#block[
#Skylighting(([#NormalTok(" Family: bernoulli ");],
[#NormalTok("  Links: mu = logit ");],
[#NormalTok("Formula: correct ~ group + pre_score_z + (1 | pid) + (1 + group | item_id) ");],
[#NormalTok("   Data: sim_dat (Number of observations: 864) ");],
[#NormalTok("  Draws: 4 chains, each with iter = 4000; warmup = 2000; thin = 1;");],
[#NormalTok("         total post-warmup draws = 8000");],
[],
[#NormalTok("Multilevel Hyperparameters:");],
[#NormalTok("~item_id (Number of levels: 8) ");],
[#NormalTok("                             Estimate Est.Error l-95% CI u-95% CI");],
[#NormalTok("sd(Intercept)                    1.24      0.37     0.72     2.13");],
[#NormalTok("sd(groupembodied)                0.19      0.16     0.01     0.59");],
[#NormalTok("cor(Intercept,groupembodied)    -0.11      0.44    -0.85     0.74");],
[#NormalTok("                             Rhat Bulk_ESS Tail_ESS");],
[#NormalTok("sd(Intercept)                1.00     3567     5137");],
[#NormalTok("sd(groupembodied)            1.00     5716     4972");],
[#NormalTok("cor(Intercept,groupembodied) 1.00    13905     6087");],
[],
[#NormalTok("~pid (Number of levels: 108) ");],
[#NormalTok("              Estimate Est.Error l-95% CI u-95% CI Rhat Bulk_ESS");],
[#NormalTok("sd(Intercept)     1.03      0.14     0.76     1.34 1.00     3544");],
[#NormalTok("              Tail_ESS");],
[#NormalTok("sd(Intercept)     5113");],
[],
[#NormalTok("Regression Coefficients:");],
[#NormalTok("              Estimate Est.Error l-95% CI u-95% CI Rhat Bulk_ESS");],
[#NormalTok("Intercept        -0.17      0.47    -1.10     0.78 1.00     2864");],
[#NormalTok("groupembodied     0.15      0.27    -0.37     0.68 1.00     6588");],
[#NormalTok("pre_score_z       0.31      0.13     0.06     0.56 1.00     6161");],
[#NormalTok("              Tail_ESS");],
[#NormalTok("Intercept         4051");],
[#NormalTok("groupembodied     6915");],
[#NormalTok("pre_score_z       6059");],
[],
[#NormalTok("Draws were sampled using sample(hmc). For each parameter, Bulk_ESS");],
[#NormalTok("and Tail_ESS are effective sample size measures, and Rhat is the potential");],
[#NormalTok("scale reduction factor on split chains (at convergence, Rhat = 1).");],));
]
]
Set some values based on the model.

#block[
#Skylighting(([#DocumentationTok("## set some values");],
[],
[#NormalTok("subj_n ");#OtherTok("<-");#NormalTok(" ");#DecValTok("108");#NormalTok(" ");#CommentTok("# number of subjects in total");],
[#NormalTok("group_n ");#OtherTok("<-");#NormalTok(" ");#DecValTok("2");#NormalTok(" ");#CommentTok("# number of pid groups");],
[#NormalTok("item_n ");#OtherTok("<-");#NormalTok(" ");#DecValTok("8");#NormalTok(" ");#CommentTok("# number of items");],
[],
[#CommentTok("# fixed effects");],
[#NormalTok("b0 ");#OtherTok("<-");#NormalTok(" ");#SpecialCharTok("-");#FloatTok("0.17");#NormalTok(" ");#CommentTok("# intercept");],
[#NormalTok("b1 ");#OtherTok("<-");#NormalTok(" ");#FloatTok("0.15");#NormalTok(" ");#CommentTok("# fixed effect groupembodied");],
[#NormalTok("b2 ");#OtherTok("<-");#NormalTok(" ");#FloatTok("0.31");#NormalTok(" ");#CommentTok("# fixed effect pre_score_z");],
[],
[#CommentTok("# varying effects");],
[#DocumentationTok("## item_id");],
[#NormalTok("u0i_sd ");#OtherTok("<-");#NormalTok(" ");#FloatTok("1.24");#NormalTok(" ");#CommentTok("# varying intercept SD for items");],
[#NormalTok("u1i_sd ");#OtherTok("<-");#NormalTok(" ");#FloatTok("0.19");#NormalTok(" ");#CommentTok("# varying b1 slope SD for items (effect of groupembodied)");],
[#NormalTok("r01i ");#OtherTok("<-");#NormalTok(" ");#SpecialCharTok("-");#FloatTok("0.11");#NormalTok(" ");#CommentTok("# correlation between varying effects 0 and 1 for items");],
[],
[#DocumentationTok("## subject id");],
[#NormalTok("u0s_sd ");#OtherTok("<-");#NormalTok(" ");#FloatTok("1.03");#NormalTok(" ");#CommentTok("# varying intercept SD for subjects");],));
]
Create the data using the #NormalTok("faux"); package and plot them (#ref(<fig-sim-varying>, supplement: [Figure])).

#Skylighting(([#DocumentationTok("## make it reproducible");],
[#FunctionTok("set.seed");#NormalTok("(");#DecValTok("1");#NormalTok(")");],
[#DocumentationTok("## create the data");],
[#NormalTok("d1 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("add_random");#NormalTok("(");#AttributeTok("subj =");#NormalTok(" subj_n, ");#AttributeTok("item =");#NormalTok(" item_n) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("add_between");#NormalTok("(");#StringTok("\"subj\"");#NormalTok(", ");#AttributeTok("group =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"control\"");#NormalTok(", ");#StringTok("\"embodied\"");#NormalTok(")) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("add_contrast");#NormalTok("(");],
[#NormalTok("    ");#StringTok("\"group\"");#NormalTok(",");],
[#NormalTok("    ");#StringTok("\"treatment\"");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("add_cols =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("colnames =");#NormalTok(" ");#StringTok("\"group_contrast\"");],
[#NormalTok("  ) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#DocumentationTok("## add varying intercepts or slopes by subj and item");],
[#NormalTok("  ");#FunctionTok("add_ranef");#NormalTok("(");#StringTok("\"subj\"");#NormalTok(", ");#AttributeTok("u0s =");#NormalTok(" u0s_sd, ");#AttributeTok("pre_score_z =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");#AttributeTok(".cors =");#NormalTok(" ");#DecValTok("0");#NormalTok(") ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("add_ranef");#NormalTok("(");#StringTok("\"item\"");#NormalTok(", ");#AttributeTok("u0i =");#NormalTok(" u0i_sd, ");#AttributeTok("u1i =");#NormalTok(" u1i_sd, ");#AttributeTok(".cors =");#NormalTok(" r01i) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#DocumentationTok("## calculate DV in log odds");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("y =");#NormalTok(" b0 ");#SpecialCharTok("+");#NormalTok(" u0s ");#SpecialCharTok("+");#NormalTok(" u0i ");#SpecialCharTok("+");#NormalTok(" (b1 ");#SpecialCharTok("+");#NormalTok(" u1i) ");#SpecialCharTok("*");#NormalTok(" group_contrast ");#SpecialCharTok("+");#NormalTok(" b2 ");#SpecialCharTok("*");#NormalTok(" pre_score_z) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#DocumentationTok("## convert log odds to probability");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("prob =");#NormalTok(" ");#FunctionTok("plogis");#NormalTok("(y)) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#DocumentationTok("## calculate outcome");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("correct =");#NormalTok(" ");#FunctionTok("rbinom");#NormalTok("(");#FunctionTok("n");#NormalTok("(), ");#AttributeTok("size =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");#AttributeTok("prob =");#NormalTok(" prob))");],
[],
[#FunctionTok("head");#NormalTok("(d1)");],));
#block[
#Skylighting(([#NormalTok("# A tibble: 6 × 11");],
[#NormalTok("  subj   item  group group_contrast   u0s pre_score_z      u0i     u1i");],
[#NormalTok("  <chr>  <chr> <fct>          <dbl> <dbl>       <dbl>    <dbl>   <dbl>");],
[#NormalTok("1 subj0… item1 cont…              0 0.645      -0.384  0.387    0.212 ");],
[#NormalTok("2 subj0… item2 cont…              0 0.645      -0.384  1.55    -0.367 ");],
[#NormalTok("3 subj0… item3 cont…              0 0.645      -0.384 -0.795    0.0763");],
[#NormalTok("4 subj0… item4 cont…              0 0.645      -0.384  0.0607   0.302 ");],
[#NormalTok("5 subj0… item5 cont…              0 0.645      -0.384  2.15    -0.0743");],
[#NormalTok("6 subj0… item6 cont…              0 0.645      -0.384 -0.00350 -0.0496");],
[#NormalTok("# ℹ 3 more variables: y <dbl>, prob <dbl>, correct <int>");],));
]
#Skylighting(([#CommentTok("# glimpse(d1)");],
[],
[#DocumentationTok("## run some checks - some of these have been commented out. Uncomment them to run them yourself.");],
[],
[#DocumentationTok("## test it for row 1 of the dataframe");],
[#CommentTok("# y = b0    + u0s   + u0i   + (b1   + u1i)  * group_contrast + b2   * pre_score_z");],
[#CommentTok("#   = -0.17 + 0.757 + 0.387 + (0.15 + 0.212) * 0             + 0.31 * 0.250");],
[#CommentTok("#   = -0.17 + 0.757 + 0.387 + 0                               + 0.0775");],
[#CommentTok("#   = 1.0515");],
[],
[#DocumentationTok("## that seems in the right range - but run a quick sim to check");],
[#CommentTok("# replicate(1000, {");],
[#CommentTok("#   dat <- add_random(subj = subj_n, item = item_n) |>");],
[#CommentTok("#     add_between(\"subj\", group = c(\"control\", \"embodied\")) |>");],
[#CommentTok("#     add_ranef(\"subj\", u0s = u0s_sd, pre_score_z = 1, .cors = 0) |>");],
[#CommentTok("#     summarise(u0s = first(u0s), pre_score_z = first(pre_score_z), .by = subj)");],
[#CommentTok("#   cor(dat$u0s, dat$pre_score_z)");],
[#CommentTok("# }) |>");],
[#CommentTok("#   quantile(c(0.025, 0.5, 0.975))");],
[#DocumentationTok("## this looks sensible");],
[#CommentTok("#  2.5%          50%        97.5%");],
[#CommentTok("# -0.171272951 -0.001374927  0.186254182");],
[],
[#DocumentationTok("## check some counts");],
[#CommentTok("# d1 |>");],
[#CommentTok("#   group_by(subj, group) |>");],
[#CommentTok("#   tally()");],
[],
[#DocumentationTok("## a quick plot");],
[#NormalTok("d1 ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("ggplot");#NormalTok("(");#FunctionTok("aes");#NormalTok("(");#AttributeTok("x =");#NormalTok(" group, ");#AttributeTok("y =");#NormalTok(" prob, ");#AttributeTok("colour =");#NormalTok(" group, ");#AttributeTok("fill =");#NormalTok(" group)) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_jitter");#NormalTok("(");#AttributeTok("alpha =");#NormalTok(" ");#FloatTok("0.5");#NormalTok(", ");#AttributeTok("height =");#NormalTok(" ");#DecValTok("0");#NormalTok(", ");#AttributeTok("width =");#NormalTok(" ");#FloatTok("0.3");#NormalTok(") ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("scale_y_continuous");#NormalTok("(");#AttributeTok("limits =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#DecValTok("0");#NormalTok(", ");#DecValTok("1");#NormalTok(")) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("facet_wrap");#NormalTok("(");#SpecialCharTok("~");#NormalTok("item, ");#AttributeTok("nrow =");#NormalTok(" ");#DecValTok("2");#NormalTok(")");],));
#figure([
#box(image("01-planning_files/figure-typst/fig-sim-varying-1.svg"))
], caption: figure.caption(
position: bottom, 
[
Probability of a correct response in data simulated with varying effects. Each panel is an item and each dot is a participant. Unlike the fixed effects only simulation, probabilities now vary across participants and items.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-sim-varying>


#ref(<tbl-dgp-terms>, supplement: [Table]) adds some notes on the parameters.

#figure([
#show figure: set block(breakable: false)

#block[ // start block

  #let style-dict = (
    // tinytable style-dict after
    "1_1": 0, "3_1": 0, "5_1": 0, "1_2": 0, "3_2": 0, "5_2": 0, "1_3": 0, "3_3": 0, "5_3": 0, "0_1": 1, "0_2": 1, "0_3": 1, "0_0": 2, "2_1": 3, "4_1": 3, "2_2": 3, "4_2": 3, "2_3": 3, "4_3": 3, "1_0": 4, "3_0": 4, "5_0": 4, "2_0": 5, "4_0": 5
  )

  #let style-array = ( 
    // tinytable cell style after
    (background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (bold: true, fontsize: 0.9em, align: left,),
    (bold: true, mono: true, fontsize: 0.9em, align: left,),
    (fontsize: 0.9em, align: left,),
    (mono: true, background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (mono: true, fontsize: 0.9em, align: left,),
  )

  // Helper function to get cell style
  #let get-style(x, y) = {
    let key = str(y) + "_" + str(x)
    if key in style-dict { style-array.at(style-dict.at(key)) } else { none }
  }

  #show table.cell: it => {
    if style-array.len() == 0 { return it }
    
    let style = get-style(it.x, it.y)
    if style == none { return it }
    
    let tmp = it
    if ("fontsize" in style) { tmp = text(size: style.fontsize, tmp) }
    if ("color" in style) { tmp = text(fill: style.color, tmp) }
    if ("indent" in style) { tmp = pad(left: style.indent, tmp) }
    if ("underline" in style) { tmp = underline(tmp) }
    if ("italic" in style) { tmp = emph(tmp) }
    if ("bold" in style) { tmp = strong(tmp) }
    if ("mono" in style) { tmp = text(font: "DejaVu Sans Mono", size: 0.95em, tmp) }
    if ("strikeout" in style) { tmp = strike(tmp) }
    if ("smallcaps" in style) { tmp = smallcaps(tmp) }
    tmp
  }

  // tinytable align-figure before

  #table( // tinytable table start
    columns: (22.00%, 20.00%, 20.00%, 38.00%),
    stroke: none,
    rows: auto,
    align: (x, y) => {
      let style = get-style(x, y)
      if style != none and "align" in style { style.align } else { left }
    },
    fill: (x, y) => {
      let style = get-style(x, y)
      if style != none and "background" in style { style.background }
    },
 table.hline(y: 2, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 3, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 4, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 5, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 6, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),

 table.hline(y: 1, start: 0, end: 4, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 6, start: 0, end: 4, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 0, start: 0, end: 4, stroke: 0.06em + rgb("#999999")),
 table.vline(x: 0, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 4, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
    // tinytable lines before

    // tinytable header start
    table.header(
      repeat: true,
[Term], [Type], [Value], [Interpretation],
    ),
    // tinytable header end

    // tinytable cell content after
[b0], [Fixed effect], [\-0.17], [Average log\-odds of correct for a control participant on an average item with average pre\-score],
[u0s], [Varying effect (subject)], [SD \= 1.03], [This participant's deviation from average — are they generally more or less accurate?],
[u0i], [Varying effect (item)], [SD \= 1.24], [This item's deviation from average — is it generally harder or easier?],
[(b1 \+ u1i) \* group\_contrast], [Fixed \+ varying effect (group × item)], [b1 \= 0.15, SD(u1i) \= 0.19], [The group effect: average across items (b1) plus this item's specific deviation (u1i), active only when group\_contrast \= 1],
[b2 \* pre\_score\_z], [Fixed effect (covariate)], [b2 \= 0.31], [Pre\-test score contribution — each SD shift in pre\-score moves log\-odds by 0.31],

    // tinytable footer after

  ) // end table

  // tinytable align-figure after

] // end block
], caption: figure.caption(
position: top, 
[
Decomposition of the linear predictor in the data-generating process. Each term corresponds directly to a parameter estimated by model #NormalTok("fit_b1");. group\_contrast = 0 for control participants, so the entire group effect term drops out for that group.
]), 
kind: "quarto-float-tbl", 
supplement: "Table", 
)
<tbl-dgp-terms>


=== Fit a model to the simulated data d1
<fit-a-model-to-the-simulated-data-d1>
Here we fit a model and look at the output.

And now we can update the fit to save time.

First, simulate new data and have a look (#ref(<fig-sim-varying-2>, supplement: [Figure])).

#block[
#Skylighting(([#NormalTok("# A tibble: 6 × 11");],
[#NormalTok("  subj    item  group group_contrast   u0s pre_score_z    u0i      u1i");],
[#NormalTok("  <chr>   <chr> <fct>          <dbl> <dbl>       <dbl>  <dbl>    <dbl>");],
[#NormalTok("1 subj001 item1 cont…              0 0.924       0.421 -1.51   0.0127 ");],
[#NormalTok("2 subj001 item2 cont…              0 0.924       0.421  1.64  -0.117  ");],
[#NormalTok("3 subj001 item3 cont…              0 0.924       0.421  1.41  -0.00742");],
[#NormalTok("4 subj001 item4 cont…              0 0.924       0.421 -2.08  -0.133  ");],
[#NormalTok("5 subj001 item5 cont…              0 0.924       0.421 -0.492  0.0791 ");],
[#NormalTok("6 subj001 item6 cont…              0 0.924       0.421 -0.895 -0.411  ");],
[#NormalTok("# ℹ 3 more variables: y <dbl>, prob <dbl>, correct <int>");],));
]
#figure([
#box(image("01-planning_files/figure-typst/fig-sim-varying-2-1.svg"))
], caption: figure.caption(
position: bottom, 
[
A second dataset, simulated with the same parameter values but a different random seed. Each panel is an item and each dot is a participant. Differences from the first dataset are due to sampling variability.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-sim-varying-2>


And now update the fit. Using the update function is probably unnecessary here, as the model fits are fast anyway. But it would be useful for model fits that take a longer period of time.

=== Create a function to simulate and fit multiple datasets
<create-a-function-to-simulate-and-fit-multiple-datasets>
#block[
#Skylighting(([#CommentTok("# these can be changed when calling the function");],
[#NormalTok("sim ");#OtherTok("<-");#NormalTok(" ");#ControlFlowTok("function");#NormalTok("(");],
[#NormalTok("  ");#AttributeTok("subj_n =");#NormalTok(" ");#DecValTok("100");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("item_n =");#NormalTok(" ");#DecValTok("8");#NormalTok(",");],
[#NormalTok("  ");#CommentTok("# fixed effects");],
[#NormalTok("  ");#AttributeTok("b0 =");#NormalTok(" ");#SpecialCharTok("-");#FloatTok("0.17");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("b1 =");#NormalTok(" ");#FloatTok("0.15");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("b2 =");#NormalTok(" ");#FloatTok("0.31");#NormalTok(",");],
[#NormalTok("  ");#CommentTok("# varying effects by items");],
[#NormalTok("  ");#AttributeTok("u0i_sd =");#NormalTok(" ");#FloatTok("1.24");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("u1i_sd =");#NormalTok(" ");#FloatTok("0.19");#NormalTok(",");],
[#NormalTok("  ");#CommentTok("# varying effects by subjects");],
[#NormalTok("  ");#AttributeTok("u0s_sd =");#NormalTok(" ");#FloatTok("1.03");#NormalTok(",");],
[#NormalTok("  ");#CommentTok("# cors");],
[#NormalTok("  ");#AttributeTok("r01i =");#NormalTok(" ");#SpecialCharTok("-");#FloatTok("0.11");#NormalTok(", ");#CommentTok("# correlation between varying effects 0 and 1 for items");],
[#NormalTok("  ... ");#CommentTok("# helps the function work with pmap() below");],
[#NormalTok(") {");],
[#NormalTok("  ");#CommentTok("# set up data structure");],
[#NormalTok("  data ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("add_random");#NormalTok("(");#AttributeTok("subj =");#NormalTok(" subj_n, ");#AttributeTok("item =");#NormalTok(" item_n) ");#SpecialCharTok("|>");],
[#NormalTok("    ");#FunctionTok("add_between");#NormalTok("(");#StringTok("\"subj\"");#NormalTok(", ");#AttributeTok("group =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"control\"");#NormalTok(", ");#StringTok("\"embodied\"");#NormalTok(")) ");#SpecialCharTok("|>");],
[#NormalTok("    ");#FunctionTok("add_contrast");#NormalTok("(");],
[#NormalTok("      ");#StringTok("\"group\"");#NormalTok(",");],
[#NormalTok("      ");#StringTok("\"treatment\"");#NormalTok(",");],
[#NormalTok("      ");#AttributeTok("add_cols =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("      ");#AttributeTok("colnames =");#NormalTok(" ");#StringTok("\"embodied\"");],
[#NormalTok("    ) ");#SpecialCharTok("|>");],
[#NormalTok("    ");#DocumentationTok("## add varying intercepts or slopes by subj and items");],
[#NormalTok("    ");#FunctionTok("add_ranef");#NormalTok("(");#StringTok("\"subj\"");#NormalTok(", ");#AttributeTok("u0s =");#NormalTok(" u0s_sd, ");#AttributeTok("pre_score_z =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");#AttributeTok(".cors =");#NormalTok(" ");#DecValTok("0");#NormalTok(") ");#SpecialCharTok("|>");],
[#NormalTok("    ");#FunctionTok("add_ranef");#NormalTok("(");#StringTok("\"item\"");#NormalTok(", ");#AttributeTok("u0i =");#NormalTok(" u0i_sd, ");#AttributeTok("u1i =");#NormalTok(" u1i_sd, ");#AttributeTok(".cors =");#NormalTok(" r01i) ");#SpecialCharTok("|>");],
[#NormalTok("    ");#DocumentationTok("## calculate DV in log odds");],
[#NormalTok("    ");#FunctionTok("mutate");#NormalTok("(");],
[#NormalTok("      ");#AttributeTok("y =");#NormalTok(" b0 ");#SpecialCharTok("+");#NormalTok(" u0s ");#SpecialCharTok("+");#NormalTok(" u0i ");#SpecialCharTok("+");#NormalTok(" (b1 ");#SpecialCharTok("+");#NormalTok(" u1i) ");#SpecialCharTok("*");#NormalTok(" embodied ");#SpecialCharTok("+");#NormalTok(" b2 ");#SpecialCharTok("*");#NormalTok(" pre_score_z");],
[#NormalTok("    ) ");#SpecialCharTok("|>");],
[#NormalTok("    ");#DocumentationTok("## convert log odds to probability");],
[#NormalTok("    ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("prob =");#NormalTok(" ");#FunctionTok("plogis");#NormalTok("(y)) ");#SpecialCharTok("|>");],
[#NormalTok("    ");#DocumentationTok("## calculate outcome");],
[#NormalTok("    ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("correct =");#NormalTok(" ");#FunctionTok("rbinom");#NormalTok("(");#FunctionTok("n");#NormalTok("(), ");#AttributeTok("size =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");#AttributeTok("prob =");#NormalTok(" prob)) ");#SpecialCharTok("|>");],
[#NormalTok("    ");#DocumentationTok("## rename to match fit_b1 column names");],
[#NormalTok("    ");#FunctionTok("rename");#NormalTok("(");#AttributeTok("pid =");#NormalTok(" subj, ");#AttributeTok("item_id =");#NormalTok(" item)");],
[#NormalTok("  ");#CommentTok("#glimpse(data) # only use this when testing the code");],
[#NormalTok("}");],));
]
Here's a quick example of how our function works.

#block[
#Skylighting(([#FunctionTok("sim");#NormalTok("(");#AttributeTok("subj_n =");#NormalTok(" ");#DecValTok("100");#NormalTok(")");],
[#CommentTok("# if you uncomment glimpse above, it will let you glimpse the data that's generated.");],
[#CommentTok("# this is useful for checking / testing code purposes.");],
[#CommentTok("# and you can vary any parameters, as you wish.");],));
]
=== Iterate through multiple simulations
<iterate-through-multiple-simulations>
Let's scale it up to multiple repeated iterations and only save the parameters of interest rather than the full #NormalTok("brms"); model and the data.

Note 1: the advantage of not saving the brms model and data is that it saves memory, which can easily be exhausted with 1000s of simulations. The disadvantage is that your data and model objects cannot be explored/summarised afterwards because they are not kept. This just means you want to pilot and test which variables you want to keep before running 1000s of simulations.

Note 2: model size/complexity of course determines how long this process will take. For example, if a model takes 10s, 1 minute or 5 hours to build, then there could be legitimate constraints placed on simulations and maybe using a high-performance computing cluster might be useful, or even necessary in some situations.

Here is an example of how you might run 100 iterations (rep) and vary 3 sample sizes (subj\_n) and 4 effect sizes (b1). Some of the code below is more complicated than it needs to be because I tried to show how you might use parallel processing via the #NormalTok("furrr"); package to speed things up.

#block[
#Skylighting(([#DocumentationTok("## now try 100 iterations");],
[#NormalTok("x_100 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("crossing");#NormalTok("(");],
[#NormalTok("  ");#AttributeTok("rep =");#NormalTok(" ");#DecValTok("1");#SpecialCharTok(":");#DecValTok("100");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("subj_n =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#DecValTok("100");#NormalTok(", ");#DecValTok("150");#NormalTok(", ");#DecValTok("200");#NormalTok("),");],
[#NormalTok("  ");#AttributeTok("b1 =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#FloatTok("0.15");#NormalTok(", ");#FloatTok("0.40");#NormalTok(", ");#FloatTok("0.87");#NormalTok(", ");#FloatTok("1.39");#NormalTok("),");],
[#NormalTok(") ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("d =");#NormalTok(" ");#FunctionTok("pmap");#NormalTok("(");#FunctionTok("pick");#NormalTok("(");#FunctionTok("everything");#NormalTok("()), sim)) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("params =");#NormalTok(" ");#FunctionTok("future_map2");#NormalTok("(");],
[#NormalTok("      d,");],
[#NormalTok("      rep,");],
[#NormalTok("      \\(data, seed) {");],
[#NormalTok("        ");#FunctionTok("update");#NormalTok("(fit_b1, ");#AttributeTok("newdata =");#NormalTok(" data, ");#AttributeTok("seed =");#NormalTok(" seed, ");#AttributeTok("cores =");#NormalTok(" ");#DecValTok("1");#NormalTok(") ");#SpecialCharTok("|>");],
[#NormalTok("          ");#FunctionTok("fixef");#NormalTok("() ");#SpecialCharTok("|>");],
[#NormalTok("          ");#FunctionTok("data.frame");#NormalTok("() ");#SpecialCharTok("|>");],
[#NormalTok("          ");#FunctionTok("rownames_to_column");#NormalTok("(");#StringTok("\"parameter\"");#NormalTok(")");],
[#NormalTok("      },");],
[#NormalTok("      ");#AttributeTok(".options =");#NormalTok(" ");#FunctionTok("furrr_options");#NormalTok("(");],
[#NormalTok("        ");#AttributeTok("seed =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("        ");#AttributeTok("packages =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"brms\"");#NormalTok(", ");#StringTok("\"tibble\"");#NormalTok(")");],
[#NormalTok("      ),");],
[#NormalTok("      ");#AttributeTok(".progress =");#NormalTok(" ");#ConstantTok("TRUE");],
[#NormalTok("    )");],
[#NormalTok("  ) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#SpecialCharTok("-");#NormalTok("d)");],
[],
[#FunctionTok("head");#NormalTok("(x_100)");],
[#FunctionTok("glimpse");#NormalTok("(x_100)");],
[],
[#NormalTok("p_100 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("unnest");#NormalTok("(x_100, params) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("parameter =");#NormalTok(" ");#FunctionTok("str_replace");#NormalTok("(parameter, ");#StringTok("\"groupgroup_contrast\"");#NormalTok(", ");#StringTok("\"groupembodied\"");#NormalTok(")");],
[#NormalTok("  )");],
[#FunctionTok("head");#NormalTok("(p_100)");],
[],
[#FunctionTok("write_csv");#NormalTok("(p_100, ");#StringTok("\"data/p_100_sims.csv\"");#NormalTok(")");],));
]
== Let's look at the output
<lets-look-at-the-output>
=== Quick plots and summaries
<quick-plots-and-summaries>
The intercept and pre\_score\_z parameters should be fairly constant, as they do not vary by the effect size b1. And of course, b1 should vary and be within touching distance of the target values.

#quarto_super(
kind: 
"quarto-float-fig"
, 
caption: 
[
Parameter recovery across 100 simulations for each combination of sample size (x-axis) and true group effect (b1, panels). Distributions show the estimates from the simulations, with the median (point) and the 66% and 95% intervals (lines). Dashed red lines show the true values.
]
, 
label: 
<fig-param-recovery>
, 
position: 
bottom
, 
supplement: 
"Figure"
, 
subcapnumbering: 
"(a)"
, 
[
#figure([
#box(image("01-planning_files/figure-typst/fig-param-recovery-1.svg"))
], caption: figure.caption(
position: bottom, 
[
Intercept.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-param-recovery-1>


#block[
#figure([
#box(image("01-planning_files/figure-typst/fig-param-recovery-2.svg"))
], caption: figure.caption(
position: bottom, 
[
Pre-test score (pre\_score\_z).
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-param-recovery-2>


]
#block[
#figure([
#box(image("01-planning_files/figure-typst/fig-param-recovery-3.svg"))
], caption: figure.caption(
position: bottom, 
[
Group effect (groupembodied).
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-param-recovery-3>


]
]
)
OK, at this point the parameter recovery looks sensible (#ref(<fig-param-recovery>, supplement: [Figure])), such that the distributions nicely overlap their target values.

But what about statistical "power" or precision?

=== Calculate power (% of Q2.5 intervals above zero)
<calculate-power-of-q2.5-intervals-above-zero>
#block[
#block[
#Skylighting(([#NormalTok("# A tibble: 12 × 3");],
[#NormalTok("   subj_n b1     power");],
[#NormalTok("   <fct>  <fct>  <dbl>");],
[#NormalTok(" 1 100    0.15  0.0300");],
[#NormalTok(" 2 100    0.4   0.230 ");],
[#NormalTok(" 3 100    0.87  0.74  ");],
[#NormalTok(" 4 100    1.39  1     ");],
[#NormalTok(" 5 150    0.15  0.050 ");],
[#NormalTok(" 6 150    0.4   0.36  ");],
[#NormalTok(" 7 150    0.87  0.9   ");],
[#NormalTok(" 8 150    1.39  1     ");],
[#NormalTok(" 9 200    0.15  0.050 ");],
[#NormalTok("10 200    0.4   0.4   ");],
[#NormalTok("11 200    0.87  1     ");],
[#NormalTok("12 200    1.39  1     ");],));
]
]
#ref(<fig-power>, supplement: [Figure]) shows the power for each combination of effect size and sample size.

#figure([
#box(image("01-planning_files/figure-typst/fig-power-1.svg"))
], caption: figure.caption(
position: bottom, 
[
Power by true group effect (b1, in log-odds) and total sample size (subj\_n). Values show the proportion of 100 simulations in which the 95% interval for the group effect was entirely above zero.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-power>


Next, we plot the estimates from every simulation, with power as a text label. First, we wrangle the data.

#block[
#block[
#Skylighting(([#NormalTok("# A tibble: 6 × 10");],
[#NormalTok("    rep subj_n b1    parameter     Estimate Est.Error   Q2.5 Q97.5");],
[#NormalTok("  <dbl> <fct>  <fct> <chr>            <dbl>     <dbl>  <dbl> <dbl>");],
[#NormalTok("1     1 100    0.15  groupembodied   -0.248     0.319 -0.871 0.383");],
[#NormalTok("2     1 100    0.4   groupembodied    0.319     0.318 -0.305 0.949");],
[#NormalTok("3     1 100    0.87  groupembodied    0.930     0.270  0.396 1.47 ");],
[#NormalTok("4     1 100    1.39  groupembodied    1.19      0.324  0.568 1.83 ");],
[#NormalTok("5     1 150    0.15  groupembodied    0.283     0.286 -0.280 0.845");],
[#NormalTok("6     1 150    0.4   groupembodied    0.291     0.274 -0.260 0.831");],
[#NormalTok("# ℹ 2 more variables: below_zero <fct>, power <dbl>");],));
]
]
#ref(<fig-sim-estimates>, supplement: [Figure]) shows the estimates.

#figure([
#box(image("01-planning_files/figure-typst/fig-sim-estimates-1.svg"))
], caption: figure.caption(
position: bottom, 
[
Estimated group effect and 95% interval in each simulation, by true effect size (b1, rows) and total sample size (columns). Grey intervals are entirely above zero and black intervals are not. The red line marks zero and the blue line marks the true effect size for that row. Percentages show power.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-sim-estimates>


=== Let's now consider widths and precision, rather than NHST and power
<lets-now-consider-widths-and-precision-rather-than-nhst-and-power>
Here we plot the same estimates again, but ordered by the lower limit of each interval (#ref(<fig-sim-ordered>, supplement: [Figure])).

#block[
#Skylighting(([#NormalTok("# A tibble: 6 × 9");],
[#NormalTok("    rep subj_n b1    parameter  Estimate Est.Error   Q2.5  Q97.5  rank");],
[#NormalTok("  <dbl> <fct>  <fct> <chr>         <dbl>     <dbl>  <dbl>  <dbl> <int>");],
[#NormalTok("1    33 100    0.15  groupembo…   -0.537     0.292 -1.12  0.0504     1");],
[#NormalTok("2    29 100    0.15  groupembo…   -0.292     0.340 -0.960 0.376      2");],
[#NormalTok("3    60 100    0.15  groupembo…   -0.379     0.283 -0.925 0.190      3");],
[#NormalTok("4    70 100    0.15  groupembo…   -0.329     0.294 -0.905 0.247      4");],
[#NormalTok("5    32 100    0.15  groupembo…   -0.302     0.293 -0.889 0.271      5");],
[#NormalTok("6    99 100    0.15  groupembo…   -0.333     0.281 -0.888 0.218      6");],));
]
#figure([
#box(image("01-planning_files/figure-typst/fig-sim-ordered-1.svg"))
], caption: figure.caption(
position: bottom, 
[
Estimated group effect and 95% interval in each simulation, ordered by the lower limit of the interval. Rows show the true effect size (b1) and columns show the total sample size. The red line marks zero.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-sim-ordered>


This arrangement highlights the differences in widths among the intervals. The wider the interval, the less precise the estimate. Some intervals were wider than others, but all tended to hover in a similar range. We might quantify those ranges by computing a width variable.

#block[
#block[
#Skylighting(([#NormalTok("# A tibble: 6 × 10");],
[#NormalTok("    rep subj_n b1    parameter  Estimate Est.Error   Q2.5  Q97.5  rank");],
[#NormalTok("  <dbl> <fct>  <fct> <chr>         <dbl>     <dbl>  <dbl>  <dbl> <int>");],
[#NormalTok("1    33 100    0.15  groupembo…   -0.537     0.292 -1.12  0.0504     1");],
[#NormalTok("2    29 100    0.15  groupembo…   -0.292     0.340 -0.960 0.376      2");],
[#NormalTok("3    60 100    0.15  groupembo…   -0.379     0.283 -0.925 0.190      3");],
[#NormalTok("4    70 100    0.15  groupembo…   -0.329     0.294 -0.905 0.247      4");],
[#NormalTok("5    32 100    0.15  groupembo…   -0.302     0.293 -0.889 0.271      5");],
[#NormalTok("6    99 100    0.15  groupembo…   -0.333     0.281 -0.888 0.218      6");],
[#NormalTok("# ℹ 1 more variable: width <dbl>");],));
]
]
#ref(<fig-interval-widths>, supplement: [Figure]) shows the distribution of widths.

#figure([
#box(image("01-planning_files/figure-typst/fig-interval-widths-1.svg"))
], caption: figure.caption(
position: bottom, 
[
Distribution of 95% interval widths (in log-odds) for the group effect, by total sample size (panels) and combined across effect sizes. Tick marks show individual simulations. Narrower intervals indicate more precise estimates.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-interval-widths>


Instead of focusing on rejecting a null hypothesis, we might instead determine the sample size we need to have most of our 95% intervals come in at a certain level of precision. This has been termed the accuracy in parameter estimation approach @maxwellSampleSizePlanning2008. See also the approach by #cite(<kruschkeDoingBayesianData2015>, form: "prose") for sample size planning.

Thinking in terms of precision, let's say we wanted widths of 1.2, 1.0, 0.8 or smaller. These are just arbitrary values based on the output of the simulations we have run so far. They have no inherent meaning beyond the research context and typical precision that is expected. Note that these widths are on the log-odds scale, because the simulations saved the model coefficients rather than Δ#emph[p]. #ref(<tbl-precision>, supplement: [Table]) shows what the widths looked like in our simulations.

#Skylighting(([#NormalTok("lower_q ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("summarise");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("avg_width =");#NormalTok(" ");#FunctionTok("mean");#NormalTok("(width),");],
[#NormalTok("    ");#AttributeTok("below_12 =");#NormalTok(" ");#FunctionTok("mean");#NormalTok("(width ");#SpecialCharTok("<");#NormalTok(" ");#FloatTok("1.2");#NormalTok(") ");#SpecialCharTok("*");#NormalTok(" ");#DecValTok("100");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("below_10 =");#NormalTok(" ");#FunctionTok("mean");#NormalTok("(width ");#SpecialCharTok("<");#NormalTok(" ");#FloatTok("1.0");#NormalTok(") ");#SpecialCharTok("*");#NormalTok(" ");#DecValTok("100");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("below_08 =");#NormalTok(" ");#FunctionTok("mean");#NormalTok("(width ");#SpecialCharTok("<");#NormalTok(" ");#FloatTok("0.8");#NormalTok(") ");#SpecialCharTok("*");#NormalTok(" ");#DecValTok("100");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok(".by =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(b1, subj_n)");],
[#NormalTok("  ) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("setNames");#NormalTok("(");#FunctionTok("c");#NormalTok("(");],
[#NormalTok("    ");#StringTok("\"True effect (b1)\"");#NormalTok(",");],
[#NormalTok("    ");#StringTok("\"N\"");#NormalTok(",");],
[#NormalTok("    ");#StringTok("\"Average width\"");#NormalTok(",");],
[#NormalTok("    ");#StringTok("\"< 1.2 (%)\"");#NormalTok(",");],
[#NormalTok("    ");#StringTok("\"< 1.0 (%)\"");#NormalTok(",");],
[#NormalTok("    ");#StringTok("\"< 0.8 (%)\"");],
[#NormalTok("  )) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("tt");#NormalTok("() ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("format_tt");#NormalTok("(");#AttributeTok("j =");#NormalTok(" ");#DecValTok("3");#NormalTok(", ");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("2");#NormalTok(", ");#AttributeTok("num_fmt =");#NormalTok(" ");#StringTok("\"decimal\"");#NormalTok(", ");#AttributeTok("num_zero =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("format_tt");#NormalTok("(");#AttributeTok("j =");#NormalTok(" ");#DecValTok("4");#SpecialCharTok(":");#DecValTok("6");#NormalTok(", ");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("0");#NormalTok(", ");#AttributeTok("num_fmt =");#NormalTok(" ");#StringTok("\"decimal\"");#NormalTok(") ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("style_tt");#NormalTok("(");#AttributeTok("align =");#NormalTok(" ");#StringTok("\"r\"");#NormalTok(")");],));
#figure([
#show figure: set block(breakable: false)

#block[ // start block

  #let style-dict = (
    // tinytable style-dict after
    "1_0": 0, "3_0": 0, "5_0": 0, "7_0": 0, "9_0": 0, "11_0": 0, "1_1": 0, "3_1": 0, "5_1": 0, "7_1": 0, "9_1": 0, "11_1": 0, "1_2": 0, "3_2": 0, "5_2": 0, "7_2": 0, "9_2": 0, "11_2": 0, "1_3": 0, "3_3": 0, "5_3": 0, "7_3": 0, "9_3": 0, "11_3": 0, "1_4": 0, "3_4": 0, "5_4": 0, "7_4": 0, "9_4": 0, "11_4": 0, "1_5": 0, "3_5": 0, "5_5": 0, "7_5": 0, "9_5": 0, "11_5": 0, "0_0": 1, "0_1": 1, "0_2": 1, "0_3": 1, "0_4": 1, "0_5": 1, "2_0": 2, "4_0": 2, "6_0": 2, "8_0": 2, "10_0": 2, "12_0": 2, "2_1": 2, "4_1": 2, "6_1": 2, "8_1": 2, "10_1": 2, "12_1": 2, "2_2": 2, "4_2": 2, "6_2": 2, "8_2": 2, "10_2": 2, "12_2": 2, "2_3": 2, "4_3": 2, "6_3": 2, "8_3": 2, "10_3": 2, "12_3": 2, "2_4": 2, "4_4": 2, "6_4": 2, "8_4": 2, "10_4": 2, "12_4": 2, "2_5": 2, "4_5": 2, "6_5": 2, "8_5": 2, "10_5": 2, "12_5": 2
  )

  #let style-array = ( 
    // tinytable cell style after
    (background: rgb("#f2f2f2"), fontsize: 0.9em, align: right,),
    (bold: true, fontsize: 0.9em, align: right,),
    (fontsize: 0.9em, align: right,),
  )

  // Helper function to get cell style
  #let get-style(x, y) = {
    let key = str(y) + "_" + str(x)
    if key in style-dict { style-array.at(style-dict.at(key)) } else { none }
  }

  #show table.cell: it => {
    if style-array.len() == 0 { return it }
    
    let style = get-style(it.x, it.y)
    if style == none { return it }
    
    let tmp = it
    if ("fontsize" in style) { tmp = text(size: style.fontsize, tmp) }
    if ("color" in style) { tmp = text(fill: style.color, tmp) }
    if ("indent" in style) { tmp = pad(left: style.indent, tmp) }
    if ("underline" in style) { tmp = underline(tmp) }
    if ("italic" in style) { tmp = emph(tmp) }
    if ("bold" in style) { tmp = strong(tmp) }
    if ("mono" in style) { tmp = text(font: "DejaVu Sans Mono", size: 0.95em, tmp) }
    if ("strikeout" in style) { tmp = strike(tmp) }
    if ("smallcaps" in style) { tmp = smallcaps(tmp) }
    tmp
  }

  // tinytable align-figure before

  #table( // tinytable table start
    columns: (auto, auto, auto, auto, auto, auto),
    stroke: none,
    rows: auto,
    align: (x, y) => {
      let style = get-style(x, y)
      if style != none and "align" in style { style.align } else { left }
    },
    fill: (x, y) => {
      let style = get-style(x, y)
      if style != none and "background" in style { style.background }
    },
 table.hline(y: 2, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 3, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 4, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 5, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 6, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 7, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 8, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 9, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 10, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 11, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 12, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 13, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),

 table.hline(y: 1, start: 0, end: 6, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 13, start: 0, end: 6, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 0, start: 0, end: 6, stroke: 0.06em + rgb("#999999")),
 table.vline(x: 0, start: 0, end: 13, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 13, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 13, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 13, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 4, start: 0, end: 13, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 5, start: 0, end: 13, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 13, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 13, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 13, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 4, start: 0, end: 13, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 5, start: 0, end: 13, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 6, start: 0, end: 13, stroke: 0.04em + rgb("#dddddd")),
    // tinytable lines before

    // tinytable header start
    table.header(
      repeat: true,
[True effect (b1)], [N], [Average width], [< 1.2 (%)], [< 1.0 (%)], [< 0.8 (%)],
    ),
    // tinytable header end

    // tinytable cell content after
[0.15], [100], [1.16], [71], [4], [0],
[0.15], [150], [0.97], [98], [67], [0],
[0.15], [200], [0.86], [98], [91], [34],
[0.4], [100], [1.17], [59], [8], [0],
[0.4], [150], [0.97], [99], [63], [3],
[0.4], [200], [0.88], [98], [89], [25],
[0.87], [100], [1.20], [57], [3], [0],
[0.87], [150], [0.99], [98], [58], [1],
[0.87], [200], [0.87], [100], [89], [25],
[1.39], [100], [1.22], [44], [3], [0],
[1.39], [150], [1.02], [94], [45], [0],
[1.39], [200], [0.92], [98], [87], [8],

    // tinytable footer after

  ) // end table

  // tinytable align-figure after

] // end block
], caption: figure.caption(
position: top, 
[
Precision by effect size and sample size. The last three columns show the percentage of simulations with a 95% interval narrower than 1.2, 1.0 and 0.8 (log-odds).
]), 
kind: "quarto-float-tbl", 
supplement: "Table", 
)
<tbl-precision>


With N=150 in total (75 per group) or more, there is a high probability of achieving 95% CI widths below 1.2. Widths below 1.0 are achieved approximately 90% of the time with N=200, but only 45--67% of the time with N=150. Widths below 0.8 are rarely achieved, even with N=200 (34% at most).

The average width for N=150 in total (75 per group) is around 1, so each interval extends about 0.5 either side of the estimate. That does not mean that a true effect of 0.5 would be consistently distinguished from zero. Estimates vary from study to study, so around half of them would fall below 0.5, and their intervals would include zero. In other words, an effect of 0.5 would give approximately 50% power. For approximately 80% power at this level of precision, the true effect would need to be around 0.7 on the log-odds scale.

= Preregistration
<sec-prereg>
There are many different ways to preregister a study, such as a #link("https://help.osf.io/article/330-welcome-to-registrations")[preregistration vs.~a registered report]. And there are different philosophies of how to approach preregistration, in terms of the amount of depth and detail required. See the following link for a justification and an example of a #link("https://datacolada.org/64")[minimalist approach to preregistration]. A minimalist approach is not always possible, but I do like the idea of stripping the experiment back to the key verifiable aspects, and leaving the justification for the introduction to the paper.

You should also ask yourself if you need to preregister the study based on the aims and objectives of the science. Preregistration has several benefits by design, as it prevents p-hacking, HARKing, publication bias and places constraints on underpowered studies @scheelExcessPositiveResults2021@lakensBenefitsPreregistrationRegistered2024. But it is not magic. You could still preregister a fundamentally flawed study, simply because you can preregister #emph[anything].

I think the key point is that preregistration adds an objective and verifiable aspect of transparency, which formally links thinking before and after the data were collected. And in my experience over the last \~10 years or so working with PhD students and postdocs on preregistrations, the biggest win is that it forces everyone to address concrete questions about the links between research questions, hypotheses, analyses, and inference #strong[BEFORE] you collect the data. It moves the timeline and the type of conversation between team members from a more diffuse and abstract sense of this is the general research question, design and type of analysis to what #strong[EXACTLY] will we do and how will we analyse the data to evaluate our hypotheses. So, in my experience, it is an extremely valuable process to go through as a scientific team.

But not all science needs to be preregistered. This should be an obvious point. If you are trying to generate hypotheses to test in the future then there may well be no need to preregister anything. Likewise, if you are working from a computational or mathematical model of a system, which is in the public domain, and which generates explicit hypotheses, then you could simply refer to that model as the foundation for your hypotheses. Alternatively, maybe the approach to science that you are using is an iterative, model building exercise, which emerges more organically and cannot be boiled down to a snapshot of questions and hypotheses. This is all fine.

I would just say that for the vast majority of contemporary research in psychological and brain science, as well as related disciplines, preregistrations can and should be a sensible default expectation. But this statement probably says as much about the dominant monoculture of modern psychological and brain science, rather than the universal need for preregistration. In other words, I think science would be far better served by a broader and more diverse research base. But until then, preregistration will probably serve a useful purpose for many active researchers.

And you can preregister exploratory work also, and this is not a contradiction. It is not necessary to preregister exploratory work, but it could have advantages. As one example, if you have a question in mind, and you plan to access a large secondary dataset to address the question, it might be worth preregistering your intent, if not an exact and specific analysis pipeline. This intent might be that of the 2000 variables available in the dataset, you only have interest in 12 to address your stated research question.

== Preregistration templates
<preregistration-templates>
I recommend starting from an existing template rather than writing your own. The standard option is the #link("https://doi.org/10.31222/osf.io/epgjd")[OSF Prereg template], developed by Bowman and colleagues at the Center for Open Science and elsewhere. James Bartlett has adapted it so that it #link("https://osf.io/t3xw8/files/fqs6j")[can be completed alongside your code], and he explains the process in this #link("https://www.youtube.com/watch?v=VdhtdsKtac0")[video]. Once completed, submit it to your preferred preregistration site and keep a copy in your project folder.

== A worked example
<sec-prereg-example>
Here is a short example, based on the study design used throughout this book. It is only an illustration, because a real preregistration would be written before the data were collected. It follows the minimalist approach, so it only covers the key decisions.

=== Research question
<research-question>
Does embodied learning improve performance on a delayed test, compared to a control condition?

=== Hypothesis
<hypothesis>
The probability of a correct response will be higher in the embodied group than in the control group.

=== Design
<design>
A between-person design with one factor (group: control vs.~embodied). Participants will be randomly assigned to groups in equal numbers.

=== Measures
<measures>
The outcome is accuracy (correct or incorrect) on each of 8 items in the delayed test. The covariate is the standardised pre-test score.

=== Sample size
<sample-size>
We will recruit 200 participants (100 per group) and then stop. In our simulations, this gave a 95% credible interval narrower than 1.0 on the log-odds scale approximately 90% of the time (see #ref(<sec-sims>, supplement: [Section])). Power was approximately 100% for a small-to-medium effect (0.87 in log-odds), but only 40% for a small effect (0.40).

=== Exclusions and missing data
<exclusions-and-missing-data>
Participants who do not complete both the pre-test and the delayed test will be excluded. Individual missing responses will be removed, and the participant's other responses will be kept.

=== Statistical model
<statistical-model>
We will fit a Bayesian multi-level logistic regression model in #NormalTok("brms");, using the priors specified in #ref(<sec-modelling>, supplement: [Chapter]). This is the regression formula:

#Skylighting(([#NormalTok("correct ");#SpecialCharTok("~");#NormalTok(" group ");#SpecialCharTok("+");#NormalTok(" pre_score_z ");#SpecialCharTok("+");#NormalTok(" (");#DecValTok("1");#NormalTok(" ");#SpecialCharTok("|");#NormalTok(" pid) ");#SpecialCharTok("+");#NormalTok(" (");#DecValTok("1");#NormalTok(" ");#SpecialCharTok("+");#NormalTok(" group ");#SpecialCharTok("|");#NormalTok(" item_id)");],));
=== Inference criteria
<inference-criteria>
We will take an estimation approach, where inferences are guided by the sign, size and precision of the estimated effect, rather than by a single threshold @cummingNewStatisticsWhy2014@frankExperimentology2025@mcelreathStatisticalRethinkingBayesian2020@kruschkeBayesianNewStatistics2018. The effect of interest is the difference between groups in the probability of a correct response, for an average participant on an average item. We will evaluate three aspects of its posterior distribution together:

- #strong[Sign:] is the effect in the predicted direction? We will report the proportion of the posterior above zero, and whether the 95% credible interval excludes zero.
- #strong[Size:] how large is the effect? We will report the posterior median in percentage points.
- #strong[Precision:] how certain is the estimate? We will report the width of the 95% credible interval.

We will interpret a positive effect with an interval that excludes zero as support for the hypothesis, and the support will be stronger when the estimate is also large and precise. If the interval is wide and includes zero, we will describe the result as inconclusive, rather than as evidence of no effect.

=== Exploratory analyses
<exploratory-analyses>
Any other analyses will be reported as exploratory.

=== What to add in a full preregistration
<what-to-add-in-a-full-preregistration>
In a full preregistration, you might want to add more detail, such as how the groups differ, how participants are recruited and how the items are scored. But even this short version fixes the decisions that matter most, such as the research question, hypothesis, modelling approach, sampling plan, exclusions, and what would count as support for the hypothesis.

#part[After data collection]
= Data processing
<sec-data-processing>
This chapter uses #link("https://tidyverse.org/")[#NormalTok("tidyverse");] tools to reshape, summarise and plot the data, and to get it ready for modelling. For more on this topic, see these two extremely helpful textbooks, which can be read online #link("https://wrangling.tidyver.se/")[here] and #link("https://r4ds.hadley.nz/")[here] @wickhamDataScience2023@hussey-data-book-26

The basic structure here is as follows:

+ Read in wide format data.
+ Wrangle to re-shape it into long format.
+ Filter and create factors.
+ Run some data checks.
+ Plot the data.
+ Save out the data ready for modelling.

== Read in the data
<read-in-the-data>
#block[
#Skylighting(([#NormalTok("dat_wide ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read_csv");#NormalTok("(");],
[#NormalTok("  ");#StringTok("\"data/sim_dat_wide.csv\"");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("show_col_types =");#NormalTok(" ");#ConstantTok("FALSE");],
[#NormalTok(")");],
[],
[#FunctionTok("head");#NormalTok("(dat_wide)");],));
#block[
#Skylighting(([#NormalTok("# A tibble: 6 × 12");],
[#NormalTok("  pid   group    test_time pre_score_z item_22 item_23 item_28 item_17");],
[#NormalTok("  <chr> <chr>    <chr>           <dbl>   <dbl>   <dbl>   <dbl>   <dbl>");],
[#NormalTok("1 P001  control  post            0.361       0       1       1       1");],
[#NormalTok("2 P002  control  post            1.33        1       1       0       0");],
[#NormalTok("3 P003  embodied post           -0.608       1       1       0       0");],
[#NormalTok("4 P004  control  post           -1.09        0       0       0       0");],
[#NormalTok("5 P006  control  post           -0.124       1       1       1       0");],
[#NormalTok("6 P007  embodied post           -0.608       1       1       1       1");],
[#NormalTok("# ℹ 4 more variables: item_1 <dbl>, item_26 <dbl>, item_25 <dbl>,");],
[#NormalTok("#   item_19 <dbl>");],));
]
#Skylighting(([#CommentTok("#glimpse(dat_wide)");],
[#CommentTok("#summary(dat_wide)");],));
]
== Reshape from wide to long
<reshape-from-wide-to-long>
#block[
#Skylighting(([#NormalTok("dat_long ");#OtherTok("<-");#NormalTok(" dat_wide ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("pivot_longer");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("cols =");#NormalTok(" ");#FunctionTok("starts_with");#NormalTok("(");#StringTok("\"item_\"");#NormalTok("),");],
[#NormalTok("    ");#AttributeTok("names_to =");#NormalTok(" ");#StringTok("\"item_id\"");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("names_prefix =");#NormalTok(" ");#StringTok("\"item_\"");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("values_to =");#NormalTok(" ");#StringTok("\"correct\"");],
[#NormalTok("  ) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");#AttributeTok("item_id =");#NormalTok(" ");#FunctionTok("as.numeric");#NormalTok("(item_id)) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("relocate");#NormalTok("(item_id, ");#AttributeTok(".after =");#NormalTok(" ");#StringTok("\"pid\"");#NormalTok(")");],
[],
[#FunctionTok("head");#NormalTok("(dat_long)");],));
#block[
#Skylighting(([#NormalTok("# A tibble: 6 × 6");],
[#NormalTok("  pid   item_id group   test_time pre_score_z correct");],
[#NormalTok("  <chr>   <dbl> <chr>   <chr>           <dbl>   <dbl>");],
[#NormalTok("1 P001       22 control post            0.361       0");],
[#NormalTok("2 P001       23 control post            0.361       1");],
[#NormalTok("3 P001       28 control post            0.361       1");],
[#NormalTok("4 P001       17 control post            0.361       1");],
[#NormalTok("5 P001        1 control post            0.361       0");],
[#NormalTok("6 P001       26 control post            0.361       0");],));
]
#Skylighting(([#CommentTok("# glimpse(dat_long)");],
[#CommentTok("# summary(dat_long)");],));
]
== Filter and create factors for plotting
<filter-and-create-factors-for-plotting>
#block[
#Skylighting(([#NormalTok("dat ");#OtherTok("<-");#NormalTok(" dat_long ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(test_time ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"delay\"");#NormalTok(") ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#SpecialCharTok("-");#NormalTok("test_time) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("group =");#NormalTok(" ");#FunctionTok("factor");#NormalTok("(");],
[#NormalTok("      group,");],
[#NormalTok("      ");#AttributeTok("levels =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"control\"");#NormalTok(", ");#StringTok("\"embodied\"");#NormalTok(")");],
[#NormalTok("    )");],
[#NormalTok("  )");],
[],
[#FunctionTok("head");#NormalTok("(dat)");],));
#block[
#Skylighting(([#NormalTok("# A tibble: 6 × 5");],
[#NormalTok("  pid   item_id group   pre_score_z correct");],
[#NormalTok("  <chr>   <dbl> <fct>         <dbl>   <dbl>");],
[#NormalTok("1 P001       22 control       0.361       1");],
[#NormalTok("2 P001       23 control       0.361       1");],
[#NormalTok("3 P001       28 control       0.361       0");],
[#NormalTok("4 P001       17 control       0.361       1");],
[#NormalTok("5 P001        1 control       0.361       0");],
[#NormalTok("6 P001       26 control       0.361       1");],));
]
]
== Run some data checks
<run-some-data-checks>
At this point, it would be worth running some checks on the data. This will almost always involve data visualisation at the same time.

Basic checks might be:

- How many participants and trials per group?
- Are there any implausible values? For example, are there any values outside a sensible range, given the measure?
- Any missing data?
- Ceiling or floor effects per participant or item?
- What do the data distributions look like? Density/histrograms would be useful.
- Have exclusion criteria been applied accurately and as per the preregistration (if one exists)?

There will also be a bunch of other very sensible things that you should check and plot. And this is the engine room of data analysis, so seeking advice on good data hygiene and principles for data cleaning would be a good idea.

== Plot the data
<plot-the-data>
And now summarise and plot the data.

#block[
#Skylighting(([#NormalTok("dat_summary ");#OtherTok("<-");#NormalTok(" dat ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(");#SpecialCharTok("!");#FunctionTok("is.na");#NormalTok("(correct)) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("summarise");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("score =");#NormalTok(" ");#FunctionTok("sum");#NormalTok("(correct),");],
[#NormalTok("    ");#AttributeTok("n_items =");#NormalTok(" ");#FunctionTok("n");#NormalTok("(),");],
[#NormalTok("    ");#AttributeTok(".by =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(pid, group)");],
[#NormalTok("  ) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("arrange");#NormalTok("(pid, group)");],
[],
[#FunctionTok("head");#NormalTok("(dat_summary)");],));
#block[
#Skylighting(([#NormalTok("# A tibble: 6 × 4");],
[#NormalTok("  pid   group    score n_items");],
[#NormalTok("  <chr> <fct>    <dbl>   <int>");],
[#NormalTok("1 P001  control      4       8");],
[#NormalTok("2 P002  control      1       8");],
[#NormalTok("3 P003  embodied     2       8");],
[#NormalTok("4 P004  control      0       8");],
[#NormalTok("5 P006  control      3       8");],
[#NormalTok("6 P007  embodied     6       8");],));
]
]
And now plot the scores (#ref(<fig-wrangle-data>, supplement: [Figure])).

#Skylighting(([#NormalTok("group_colours ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#AttributeTok("control =");#NormalTok(" ");#StringTok("\"#4477AA\"");#NormalTok(", ");#AttributeTok("embodied =");#NormalTok(" ");#StringTok("\"#228833\"");#NormalTok(")");],
[],
[#NormalTok("p1 ");#OtherTok("<-");#NormalTok(" dat_summary ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("ggplot");#NormalTok("(");#FunctionTok("aes");#NormalTok("(");#AttributeTok("y =");#NormalTok(" score, ");#AttributeTok("fill =");#NormalTok(" group, ");#AttributeTok("colour =");#NormalTok(" group)) ");#SpecialCharTok("+");],
[#NormalTok("  ");#CommentTok("# histogram slab nudged right");],
[#NormalTok("  ");#FunctionTok("stat_slab");#NormalTok("(");],
[#NormalTok("    ");#FunctionTok("aes");#NormalTok("(");#AttributeTok("x =");#NormalTok(" ");#FunctionTok("as.numeric");#NormalTok("(group) ");#SpecialCharTok("+");#NormalTok(" ");#FloatTok("0.05");#NormalTok(", ");#AttributeTok("thickness =");#NormalTok(" ");#FunctionTok("after_stat");#NormalTok("(pdf)),");],
[#NormalTok("    ");#AttributeTok("side =");#NormalTok(" ");#StringTok("\"right\"");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("scale =");#NormalTok(" ");#FloatTok("0.4");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("alpha =");#NormalTok(" ");#FloatTok("0.5");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("density =");#NormalTok(" ");#StringTok("\"histogram\"");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("breaks =");#NormalTok(" ");#FunctionTok("breaks_fixed");#NormalTok("(");#AttributeTok("width =");#NormalTok(" ");#DecValTok("1");#NormalTok(")");],
[#NormalTok("  ) ");#SpecialCharTok("+");],
[#NormalTok("  ");#CommentTok("# dots nudged left with jitter");],
[#NormalTok("  ");#FunctionTok("geom_point");#NormalTok("(");],
[#NormalTok("    ");#FunctionTok("aes");#NormalTok("(");#AttributeTok("x =");#NormalTok(" ");#FunctionTok("as.numeric");#NormalTok("(group) ");#SpecialCharTok("-");#NormalTok(" ");#FloatTok("0.15");#NormalTok("),");],
[#NormalTok("    ");#AttributeTok("position =");#NormalTok(" ");#FunctionTok("position_jitter");#NormalTok("(");#AttributeTok("width =");#NormalTok(" ");#FloatTok("0.1");#NormalTok(", ");#AttributeTok("height =");#NormalTok(" ");#DecValTok("0");#NormalTok("),");],
[#NormalTok("    ");#AttributeTok("alpha =");#NormalTok(" ");#FloatTok("0.4");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("size =");#NormalTok(" ");#DecValTok("2");],
[#NormalTok("  ) ");#SpecialCharTok("+");],
[#NormalTok("  ");#CommentTok("# mean + SE at centre");],
[#NormalTok("  ");#FunctionTok("stat_summary");#NormalTok("(");],
[#NormalTok("    ");#FunctionTok("aes");#NormalTok("(");#AttributeTok("x =");#NormalTok(" ");#FunctionTok("as.numeric");#NormalTok("(group)),");],
[#NormalTok("    ");#AttributeTok("fun.data =");#NormalTok(" mean_se,");],
[#NormalTok("    ");#AttributeTok("geom =");#NormalTok(" ");#StringTok("\"pointrange\"");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("colour =");#NormalTok(" ");#StringTok("\"black\"");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("size =");#NormalTok(" ");#FloatTok("0.6");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("linewidth =");#NormalTok(" ");#FloatTok("1.2");],
[#NormalTok("  ) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("stat_summary");#NormalTok("(");],
[#NormalTok("    ");#FunctionTok("aes");#NormalTok("(");#AttributeTok("x =");#NormalTok(" ");#FunctionTok("as.numeric");#NormalTok("(group), ");#AttributeTok("group =");#NormalTok(" ");#DecValTok("1");#NormalTok("),");],
[#NormalTok("    ");#AttributeTok("fun =");#NormalTok(" mean,");],
[#NormalTok("    ");#AttributeTok("geom =");#NormalTok(" ");#StringTok("\"line\"");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("linewidth =");#NormalTok(" ");#DecValTok("1");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("colour =");#NormalTok(" ");#StringTok("\"black\"");],
[#NormalTok("  ) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("scale_x_continuous");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("breaks =");#NormalTok(" ");#DecValTok("1");#SpecialCharTok(":");#DecValTok("2");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("labels =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"control\"");#NormalTok(", ");#StringTok("\"embodied\"");#NormalTok("),");],
[#NormalTok("    ");#AttributeTok("expand =");#NormalTok(" ");#FunctionTok("expansion");#NormalTok("(");#AttributeTok("add =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#FloatTok("0.3");#NormalTok(", ");#SpecialCharTok("-");#FloatTok("0.3");#NormalTok(")) ");#CommentTok("# more space left, less right");],
[#NormalTok("  ) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("scale_fill_manual");#NormalTok("(");#AttributeTok("values =");#NormalTok(" group_colours, ");#AttributeTok("name =");#NormalTok(" ");#StringTok("\"group\"");#NormalTok(") ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("scale_colour_manual");#NormalTok("(");#AttributeTok("values =");#NormalTok(" group_colours, ");#AttributeTok("name =");#NormalTok(" ");#StringTok("\"group\"");#NormalTok(") ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("labs");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("title =");#NormalTok(" ");#StringTok("\"Score by group\"");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("x =");#NormalTok(" ");#ConstantTok("NULL");#NormalTok(",");],
[#NormalTok("    ");#AttributeTok("y =");#NormalTok(" ");#StringTok("\"Score\"");],
[#NormalTok("  ) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("theme");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("axis.text.x =");#NormalTok(" ");#FunctionTok("element_blank");#NormalTok("()");],
[#NormalTok("  )");],
[],
[#FunctionTok("print");#NormalTok("(p1)");],));
#figure([
#box(image("03-wrangle_files/figure-typst/fig-wrangle-data-1.svg"))
], caption: figure.caption(
position: bottom, 
[
Score (number of correct responses out of 8) by group, after reshaping and filtering the data. Dots show individual participants and histograms show the distribution of scores. Black points and vertical lines show the mean ± 1 standard error, and the line between them connects the group means.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-wrangle-data>


== Save out the data for modelling
<save-out-the-data-for-modelling>
#block[
#Skylighting(([#FunctionTok("write_csv");#NormalTok("(dat, ");#StringTok("\"data/dat.csv\"");#NormalTok(")");],));
]
= Modelling
<sec-modelling>
This chapter fits a Bayesian multi-level regression model to the data using #link("https://paulbuerkner.com/brms/")[#NormalTok("brms");] @burknerBrmsPackageBayesian2017 and #link("https://mc-stan.org/docs/cmdstan-guide/")[CmdStan]. The general approach largely follows Richard McElreath's textbook @mcelreathStatisticalRethinkingBayesian2020 and adopts a maximal varying effects structure @barrRandomEffectsStructure2013. #NormalTok("brms"); is handy for many reasons, one of which is that it uses the same formula syntax as #NormalTok("lme4");, which many people in psychology are already familiar with.

And for a helpful introduction to estimation approaches to regression, which I generally follow, I recommend reading this paper by #cite(<kruschkeBayesianNewStatistics2018>, form: "prose"). Figure 1 from #cite(<kruschkeBayesianNewStatistics2018>, form: "prose") is especially informative, as it compares estimation with hypothesis testing, for both frequentist and Bayesian approaches #ref(<fig-kruschke>, supplement: [Figure]).

#figure([
#box(image("04-model_files/figure-typst/fig-kruschke-1.svg"))
], caption: figure.caption(
position: bottom, 
[
Adapted from Figure 1 in #cite(<kruschkeBayesianNewStatistics2018>, form: "prose"). Frequentist and Bayesian approaches to hypothesis testing and estimation with uncertainty are illustrated. Top row, hypothesis testing. A p value of 0.031 versus a Bayes factor of 0.22. The Bayes factor is expressed in favour of the null, so values below 1 are evidence against the null. Bottom row, estimation with uncertainty. A maximum likelihood estimate of 0.778 with a 95% confidence interval from 0.53 to 0.92, versus a posterior distribution with mode 0.778 and a 95% highest density interval from 0.56 to 0.92. This figure is also used in #cite(<ramsey-doing-psych-brain-science-2026>, form: "prose").
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-kruschke>


== Read in the data
<read-in-the-data-1>
#block[
#Skylighting(([#NormalTok("dat ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read_csv");#NormalTok("(");],
[#NormalTok("  ");#StringTok("\"data/dat.csv\"");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("show_col_types =");#NormalTok(" ");#ConstantTok("FALSE");],
[#NormalTok(") ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("group =");#NormalTok(" ");#FunctionTok("factor");#NormalTok("(");],
[#NormalTok("      group,");],
[#NormalTok("      ");#AttributeTok("levels =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"control\"");#NormalTok(", ");#StringTok("\"embodied\"");#NormalTok(")");],
[#NormalTok("    )");],
[#NormalTok("  )");],
[#FunctionTok("head");#NormalTok("(dat)");],));
#block[
#Skylighting(([#NormalTok("# A tibble: 6 × 5");],
[#NormalTok("  pid   item_id group   pre_score_z correct");],
[#NormalTok("  <chr>   <dbl> <fct>         <dbl>   <dbl>");],
[#NormalTok("1 P001       22 control       0.361       1");],
[#NormalTok("2 P001       23 control       0.361       1");],
[#NormalTok("3 P001       28 control       0.361       0");],
[#NormalTok("4 P001       17 control       0.361       1");],
[#NormalTok("5 P001        1 control       0.361       0");],
[#NormalTok("6 P001       26 control       0.361       1");],));
]
#Skylighting(([#CommentTok("# glimpse(dat)");],
[#CommentTok("# summary(dat)");],));
]
== Plot and check
<plot-and-check>
It feels like good practice to look at the data again (#ref(<fig-model-data>, supplement: [Figure])).

#figure([
#box(image("04-model_files/figure-typst/fig-model-data-1.svg"))
], caption: figure.caption(
position: bottom, 
[
Score (number of correct responses out of 8) by group in the data used for modelling. Dots show individual participants and histograms show the distribution of scores. Black points and vertical lines show the mean ± 1 standard error, and the line between them connects the group means.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-model-data>


== Fit a model
<fit-a-model-1>
Here we fit a "maximal" model, which includes all varying effects specified by the design. Varying effects are called "random" effects in frequentist language. See #cite(<barrRandomEffectsStructure2013>, form: "prose") for a clear justification of the "maximal" approach.

To help develop understanding, I will build up to the maximal model here by showing the formulas for two other models first.

+ A single-level model, with no varying effects. The outcome (correct or not) is predicted by group (embodied vs control), and pre\_score\_z is standardised pre-test score regressor to adjust for differences across participants at baseline.

  #Skylighting(([#NormalTok("formula ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("bf");#NormalTok("(");],
  [#NormalTok("  correct ");#SpecialCharTok("~");#NormalTok(" group ");#SpecialCharTok("+");#NormalTok(" pre_score_z");],
  [#NormalTok(")");],));

+ Add varying intercepts by participant (#NormalTok("pid");).

  #Skylighting(([#NormalTok("formula ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("bf");#NormalTok("(");],
  [#NormalTok("  correct ");#SpecialCharTok("~");#NormalTok(" group ");#SpecialCharTok("+");#NormalTok(" pre_score_z ");#SpecialCharTok("+");],
  [#NormalTok("    (");#DecValTok("1");#NormalTok(" ");#SpecialCharTok("|");#NormalTok(" pid)");],
  [#NormalTok(")");],));

+ Add varying intercepts and varying slopes for group by item (#NormalTok("item_id");).

  #Skylighting(([#NormalTok("formula ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("bf");#NormalTok("(");],
  [#NormalTok("  correct ");#SpecialCharTok("~");#NormalTok(" group ");#SpecialCharTok("+");#NormalTok(" pre_score_z ");#SpecialCharTok("+");],
  [#NormalTok("    (");#DecValTok("1");#NormalTok(" ");#SpecialCharTok("|");#NormalTok(" pid) ");#SpecialCharTok("+");],
  [#NormalTok("    (");#DecValTok("1");#NormalTok(" ");#SpecialCharTok("+");#NormalTok(" group ");#SpecialCharTok("|");#NormalTok(" item_id)");],
  [#NormalTok(")");],));

But in the below, we will only fit one model using formula 3.

#block[
#Skylighting(([#DocumentationTok("## formula");],
[#NormalTok("formula ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("bf");#NormalTok("(");],
[#NormalTok("  correct ");#SpecialCharTok("~");],
[#NormalTok("    group ");#SpecialCharTok("+");],
[#NormalTok("    pre_score_z ");#SpecialCharTok("+");],
[#NormalTok("    (");#DecValTok("1");#NormalTok(" ");#SpecialCharTok("|");#NormalTok(" pid) ");#SpecialCharTok("+");],
[#NormalTok("    (");#DecValTok("1");#NormalTok(" ");#SpecialCharTok("+");#NormalTok(" group ");#SpecialCharTok("|");#NormalTok(" item_id)");],
[#NormalTok(")");],
[],
[#DocumentationTok("## check priors");],
[#FunctionTok("get_prior");#NormalTok("(formula, ");#AttributeTok("data =");#NormalTok(" dat, ");#AttributeTok("family =");#NormalTok(" ");#FunctionTok("bernoulli");#NormalTok("())");],
[],
[#DocumentationTok("## set priors");],
[#NormalTok("priors ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");],
[#NormalTok("  ");#FunctionTok("prior");#NormalTok("(");#FunctionTok("normal");#NormalTok("(");#DecValTok("0");#NormalTok(", ");#DecValTok("2");#NormalTok("), ");#AttributeTok("class =");#NormalTok(" Intercept),");],
[#NormalTok("  ");#FunctionTok("prior");#NormalTok("(");#FunctionTok("normal");#NormalTok("(");#DecValTok("0");#NormalTok(", ");#DecValTok("1");#NormalTok("), ");#AttributeTok("class =");#NormalTok(" b),");],
[#NormalTok("  ");#FunctionTok("prior");#NormalTok("(");#FunctionTok("exponential");#NormalTok("(");#DecValTok("1");#NormalTok("), ");#AttributeTok("class =");#NormalTok(" sd),");],
[#NormalTok("  ");#FunctionTok("prior");#NormalTok("(");#FunctionTok("lkj");#NormalTok("(");#DecValTok("2");#NormalTok("), ");#AttributeTok("class =");#NormalTok(" cor)");],
[#NormalTok(")");],
[],
[#DocumentationTok("## fit the model");],
[#NormalTok("fit_b2 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("brm");#NormalTok("(");],
[#NormalTok("  ");#AttributeTok("formula =");#NormalTok(" formula,");],
[#NormalTok("  ");#AttributeTok("data =");#NormalTok(" dat,");],
[#NormalTok("  ");#AttributeTok("family =");#NormalTok(" ");#FunctionTok("bernoulli");#NormalTok("(),");],
[#NormalTok("  ");#AttributeTok("prior =");#NormalTok(" priors,");],
[#NormalTok("  ");#AttributeTok("chains =");#NormalTok(" ");#DecValTok("4");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("cores =");#NormalTok(" ");#DecValTok("24");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("iter =");#NormalTok(" ");#DecValTok("4000");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("warmup =");#NormalTok(" ");#DecValTok("2000");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("seed =");#NormalTok(" ");#DecValTok("123");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("save_pars =");#NormalTok(" ");#FunctionTok("save_pars");#NormalTok("(");#AttributeTok("all =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok("),");],
[#NormalTok("  ");#AttributeTok("file =");#NormalTok(" ");#StringTok("\"models/fit_b2\"");],
[#NormalTok(")");],));
]
Here is the model summary, along with a posterior predictive check (#ref(<fig-ppcheck-b2>, supplement: [Figure])).

#Skylighting(([#CommentTok("# read in the model");],
[#NormalTok("fit_b2 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("readRDS");#NormalTok("(");#StringTok("\"models/fit_b2.rds\"");#NormalTok(")");],
[#CommentTok("# Summary");],
[#FunctionTok("summary");#NormalTok("(fit_b2)");],));
#block[
#Skylighting(([#NormalTok(" Family: bernoulli ");],
[#NormalTok("  Links: mu = logit ");],
[#NormalTok("Formula: correct ~ group + pre_score_z + (1 | pid) + (1 + group | item_id) ");],
[#NormalTok("   Data: dat (Number of observations: 864) ");],
[#NormalTok("  Draws: 4 chains, each with iter = 4000; warmup = 2000; thin = 1;");],
[#NormalTok("         total post-warmup draws = 8000");],
[],
[#NormalTok("Multilevel Hyperparameters:");],
[#NormalTok("~item_id (Number of levels: 8) ");],
[#NormalTok("                             Estimate Est.Error l-95% CI u-95% CI");],
[#NormalTok("sd(Intercept)                    1.26      0.38     0.73     2.17");],
[#NormalTok("sd(groupembodied)                0.19      0.16     0.01     0.58");],
[#NormalTok("cor(Intercept,groupembodied)    -0.12      0.44    -0.86     0.74");],
[#NormalTok("                             Rhat Bulk_ESS Tail_ESS");],
[#NormalTok("sd(Intercept)                1.00     3077     4576");],
[#NormalTok("sd(groupembodied)            1.00     6573     4954");],
[#NormalTok("cor(Intercept,groupembodied) 1.00    13550     6384");],
[],
[#NormalTok("~pid (Number of levels: 108) ");],
[#NormalTok("              Estimate Est.Error l-95% CI u-95% CI Rhat Bulk_ESS");],
[#NormalTok("sd(Intercept)     1.04      0.15     0.76     1.34 1.00     3713");],
[#NormalTok("              Tail_ESS");],
[#NormalTok("sd(Intercept)     5535");],
[],
[#NormalTok("Regression Coefficients:");],
[#NormalTok("              Estimate Est.Error l-95% CI u-95% CI Rhat Bulk_ESS");],
[#NormalTok("Intercept        -0.16      0.48    -1.13     0.78 1.00     2297");],
[#NormalTok("groupembodied     0.16      0.26    -0.37     0.67 1.00     5834");],
[#NormalTok("pre_score_z       0.31      0.13     0.06     0.56 1.00     5733");],
[#NormalTok("              Tail_ESS");],
[#NormalTok("Intercept         3384");],
[#NormalTok("groupembodied     5995");],
[#NormalTok("pre_score_z       6060");],
[],
[#NormalTok("Draws were sampled using sample(hmc). For each parameter, Bulk_ESS");],
[#NormalTok("and Tail_ESS are effective sample size measures, and Rhat is the potential");],
[#NormalTok("scale reduction factor on split chains (at convergence, Rhat = 1).");],));
]
#Skylighting(([#CommentTok("# Diagnostics");],
[#FunctionTok("pp_check");#NormalTok("(fit_b2, ");#AttributeTok("ndraws =");#NormalTok(" ");#DecValTok("100");#NormalTok(", ");#AttributeTok("type =");#NormalTok(" ");#StringTok("\"bars_grouped\"");#NormalTok(", ");#AttributeTok("group =");#NormalTok(" ");#StringTok("\"group\"");#NormalTok(")");],));
#figure([
#box(image("04-model_files/figure-typst/fig-ppcheck-b2-1.svg"))
], caption: figure.caption(
position: bottom, 
[
Posterior predictive check for model fit\_b2 by group. Bars show the observed number of incorrect (0) and correct (1) responses. Points and lines show the median and 90% interval of 100 datasets simulated from the model.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-ppcheck-b2>


At this point, you would run various model checks such as plotting chain convergence and other model checking metrics. These are skipped for now, given that this is a simple test workflow. But the basic idea would be that you wouldn't go to the next step of inference if the model had not been built in a satisfactory manner.

= Inference
<sec-inference>
This chapter uses posterior predictions to make inferences and evaluate hypotheses.

For more details on this kind of workflow for making inferences, I would suggest reading the following:

- #link("https://xcelab.net/rm/")[Statistical Rethinking] by Richard McElreath @mcelreathStatisticalRethinkingBayesian2020. This provides a nice overview of prediction in the context of Bayesian data analysis.

- #link("https://marginaleffects.com/")[Model to Meaning] by Vincent Arel-Bundock @arel-bundockModelMeaningHow2025, as well as these related journal articles @arel-bundockHowInterpretStatistical2024@rohrerModelsPredictionMachines2026. These articles provide the intuition and the tools to make it clear why it can often be advantageous to take a model and make predictions in the natural scale that data were recorded in, rather than parameters in a regression model.

== Read in the data and models
<read-in-the-data-and-models-1>
Read in the data.

#block[
#Skylighting(([#NormalTok("dat ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read_csv");#NormalTok("(");],
[#NormalTok("  ");#StringTok("\"data/dat.csv\"");#NormalTok(",");],
[#NormalTok("  ");#AttributeTok("show_col_types =");#NormalTok(" ");#ConstantTok("FALSE");],
[#NormalTok(") ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("group =");#NormalTok(" ");#FunctionTok("factor");#NormalTok("(");],
[#NormalTok("      group,");],
[#NormalTok("      ");#AttributeTok("levels =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"control\"");#NormalTok(", ");#StringTok("\"embodied\"");#NormalTok(")");],
[#NormalTok("    )");],
[#NormalTok("  )");],
[#FunctionTok("head");#NormalTok("(dat)");],));
#block[
#Skylighting(([#NormalTok("# A tibble: 6 × 5");],
[#NormalTok("  pid   item_id group   pre_score_z correct");],
[#NormalTok("  <chr>   <dbl> <fct>         <dbl>   <dbl>");],
[#NormalTok("1 P001       22 control       0.361       1");],
[#NormalTok("2 P001       23 control       0.361       1");],
[#NormalTok("3 P001       28 control       0.361       0");],
[#NormalTok("4 P001       17 control       0.361       1");],
[#NormalTok("5 P001        1 control       0.361       0");],
[#NormalTok("6 P001       26 control       0.361       1");],));
]
#Skylighting(([#CommentTok("# glimpse(dat)");],
[#CommentTok("# summary(dat)");],));
]
Read in the models, if already computed.

#block[
#Skylighting(([#NormalTok("fit_b2 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("readRDS");#NormalTok("(");#StringTok("\"models/fit_b2.rds\"");#NormalTok(")");],
[#CommentTok("# summary(fit_b2)");],));
]
== Calculate posterior predictions
<calculate-posterior-predictions>
Here we try a simple version, which is the predicted probability of a correct response for a hypothetical average participant on a hypothetical average item.

The parameters in the model summary in #ref(<sec-modelling>, supplement: [Chapter]) are on the log-odds scale, which is difficult to interpret directly. In contrast, #NormalTok("add_epred_draws()"); returns predictions on the probability scale, from 0 to 1. This is the natural scale for these data, because each response was either correct (1) or incorrect (0). The difference between groups is therefore a difference in the probability of a correct response.

First, calculate posterior predictions.

#block[
#Skylighting(([#CommentTok("# create a dataframe to make predictions on");],
[#CommentTok("# two groups, avg pre-test score");],
[#NormalTok("nd ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("tibble");#NormalTok("(");],
[#NormalTok("  ");#AttributeTok("group =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"control\"");#NormalTok(", ");#StringTok("\"embodied\"");#NormalTok("),");],
[#NormalTok("  ");#AttributeTok("pre_score_z =");#NormalTok(" ");#DecValTok("0");],
[#NormalTok(")");],
[],
[#CommentTok("# all draws per group");],
[#NormalTok("epred ");#OtherTok("<-");#NormalTok(" fit_b2 ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("add_epred_draws");#NormalTok("(");#AttributeTok("newdata =");#NormalTok(" nd, ");#AttributeTok("re_formula =");#NormalTok(" ");#ConstantTok("NA");#NormalTok(")");],
[],
[#CommentTok("# difference (all draws)");],
[#NormalTok("epred_diff ");#OtherTok("<-");#NormalTok(" epred ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("compare_levels");#NormalTok("(.epred, ");#AttributeTok("by =");#NormalTok(" group)");],));
]
Then plot them (#ref(<fig-posterior-preds>, supplement: [Figure])).

#figure([
#box(image("05-effects_files/figure-typst/fig-posterior-preds-1.svg"))
], caption: figure.caption(
position: bottom, 
[
Posterior predictions for an average participant on an average item. Left: predicted probability of a correct response in each group. Right: the difference between groups, where blue shows the part of the posterior that favours embodied and grey shows the part that favours control. Points show the median, and thick and thin lines show the 66% and 95% credible intervals. The dashed line marks no difference.
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-posterior-preds>


And summarise them (#ref(<tbl-posterior-preds>, supplement: [Table])).

#Skylighting(([#CommentTok("# percentage of the posterior difference above zero");],
[#NormalTok("above_zero ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("round");#NormalTok("(");#FunctionTok("mean");#NormalTok("(epred_diff");#SpecialCharTok("$");#NormalTok(".epred ");#SpecialCharTok(">");#NormalTok(" ");#DecValTok("0");#NormalTok(") ");#SpecialCharTok("*");#NormalTok(" ");#DecValTok("100");#NormalTok(")");],
[],
[#FunctionTok("bind_rows");#NormalTok("(");],
[#NormalTok("  epred ");#SpecialCharTok("|>");#NormalTok(" ");#FunctionTok("median_qi");#NormalTok("(.epred, ");#AttributeTok(".width =");#NormalTok(" ");#FloatTok("0.95");#NormalTok("),");],
[#NormalTok("  epred_diff ");#SpecialCharTok("|>");#NormalTok(" ");#FunctionTok("median_qi");#NormalTok("(.epred, ");#AttributeTok(".width =");#NormalTok(" ");#FloatTok("0.95");#NormalTok(")");],
[#NormalTok(") ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("ungroup");#NormalTok("() ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("mutate");#NormalTok("(");],
[#NormalTok("    ");#AttributeTok("above_zero =");#NormalTok(" ");#FunctionTok("if_else");#NormalTok("(");],
[#NormalTok("      group ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"embodied - control\"");#NormalTok(",");],
[#NormalTok("      ");#FunctionTok("as.character");#NormalTok("(above_zero),");],
[#NormalTok("      ");#StringTok("\"\"");#NormalTok(" ");#CommentTok("# blank for the two groups");],
[#NormalTok("    )");],
[#NormalTok("  ) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(group, .epred, .lower, .upper, above_zero) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("setNames");#NormalTok("(");#FunctionTok("c");#NormalTok("(");#StringTok("\"Group\"");#NormalTok(", ");#StringTok("\"Median\"");#NormalTok(", ");#StringTok("\"Lower 95%\"");#NormalTok(", ");#StringTok("\"Upper 95%\"");#NormalTok(", ");#StringTok("\"Above zero (%)\"");#NormalTok(")) ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("tt");#NormalTok("() ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("format_tt");#NormalTok("(");#AttributeTok("j =");#NormalTok(" ");#DecValTok("2");#SpecialCharTok(":");#DecValTok("4");#NormalTok(", ");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("2");#NormalTok(", ");#AttributeTok("num_fmt =");#NormalTok(" ");#StringTok("\"decimal\"");#NormalTok(", ");#AttributeTok("num_zero =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");#SpecialCharTok("|>");],
[#NormalTok("  ");#FunctionTok("style_tt");#NormalTok("(");#AttributeTok("j =");#NormalTok(" ");#DecValTok("2");#SpecialCharTok(":");#DecValTok("5");#NormalTok(", ");#AttributeTok("align =");#NormalTok(" ");#StringTok("\"r\"");#NormalTok(")");],));
#figure([
#show figure: set block(breakable: false)

#block[ // start block

  #let style-dict = (
    // tinytable style-dict after
    "1_0": 0, "3_0": 0, "1_1": 1, "3_1": 1, "1_2": 1, "3_2": 1, "1_3": 1, "3_3": 1, "1_4": 1, "3_4": 1, "0_0": 2, "0_1": 3, "0_2": 3, "0_3": 3, "0_4": 3, "2_0": 4, "2_1": 5, "2_2": 5, "2_3": 5, "2_4": 5
  )

  #let style-array = ( 
    // tinytable cell style after
    (background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (background: rgb("#f2f2f2"), fontsize: 0.9em, align: right,),
    (bold: true, fontsize: 0.9em, align: left,),
    (bold: true, fontsize: 0.9em, align: right,),
    (fontsize: 0.9em, align: left,),
    (fontsize: 0.9em, align: right,),
  )

  // Helper function to get cell style
  #let get-style(x, y) = {
    let key = str(y) + "_" + str(x)
    if key in style-dict { style-array.at(style-dict.at(key)) } else { none }
  }

  #show table.cell: it => {
    if style-array.len() == 0 { return it }
    
    let style = get-style(it.x, it.y)
    if style == none { return it }
    
    let tmp = it
    if ("fontsize" in style) { tmp = text(size: style.fontsize, tmp) }
    if ("color" in style) { tmp = text(fill: style.color, tmp) }
    if ("indent" in style) { tmp = pad(left: style.indent, tmp) }
    if ("underline" in style) { tmp = underline(tmp) }
    if ("italic" in style) { tmp = emph(tmp) }
    if ("bold" in style) { tmp = strong(tmp) }
    if ("mono" in style) { tmp = text(font: "DejaVu Sans Mono", size: 0.95em, tmp) }
    if ("strikeout" in style) { tmp = strike(tmp) }
    if ("smallcaps" in style) { tmp = smallcaps(tmp) }
    tmp
  }

  // tinytable align-figure before

  #table( // tinytable table start
    columns: (auto, auto, auto, auto, auto),
    stroke: none,
    rows: auto,
    align: (x, y) => {
      let style = get-style(x, y)
      if style != none and "align" in style { style.align } else { left }
    },
    fill: (x, y) => {
      let style = get-style(x, y)
      if style != none and "background" in style { style.background }
    },
 table.hline(y: 2, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 3, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 4, start: 0, end: 5, stroke: 0.04em + rgb("#dddddd")),

 table.hline(y: 1, start: 0, end: 5, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 4, start: 0, end: 5, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 0, start: 0, end: 5, stroke: 0.06em + rgb("#999999")),
 table.vline(x: 0, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 4, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 4, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 5, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
    // tinytable lines before

    // tinytable header start
    table.header(
      repeat: true,
[Group], [Median], [Lower 95%], [Upper 95%], [Above zero (%)],
    ),
    // tinytable header end

    // tinytable cell content after
[control], [0.46], [0.24], [0.69], [],
[embodied], [0.50], [0.27], [0.72], [],
[embodied - control], [0.04], [-0.09], [0.16], [73],

    // tinytable footer after

  ) // end table

  // tinytable align-figure after

] // end block
], caption: figure.caption(
position: top, 
[
Predicted probability of a correct response (posterior median and 95% interval), and the difference between groups. The last column shows the percentage of the posterior above zero, which only applies to the difference.
]), 
kind: "quarto-float-tbl", 
supplement: "Table", 
)
<tbl-posterior-preds>


== Evaluation and judgment
<evaluation-and-judgment>
Following the approach outlined in #ref(<sec-prereg-example>, supplement: [Section]), we consider the sign, size and precision of the estimated effect. For an average participant on an average item, the predicted probability of a correct response was 0.46 in the control group (95% CI: 0.24, 0.69) and 0.50 in the embodied group (95% CI: 0.27, 0.72). The estimated difference was approximately 4 percentage points in favour of the embodied group, but the 95% credible interval ranged from 9 percentage points in favour of control to 16 in favour of embodied. Approximately 73% of the posterior distribution was above zero, so a benefit of embodied learning is more likely than not, but the evidence is weak. Overall, the estimate is too imprecise to support a clear conclusion. The data are compatible with a moderate benefit, no difference, or a small cost of embodied learning. Remember that these are synthetic data, so this only illustrates the workflow and is not evidence about embodied learning itself.

#show: appendices.with("Appendices", hide-parent: true)
#heading(level: 1, numbering: none)[Appendices]
#heading(level: 1, numbering: none)[Data dictionary]
<sec-data-dictionary>
This appendix documents all datasets in the #NormalTok("data/"); folder. These files are pre-compiled and used throughout the book to avoid requiring model refits or long-running simulations during rendering.

#heading(level: 2, numbering: none)[sim\_dat.csv]
<sec-dict-sim-dat>
The primary simulated dataset used in #ref(<sec-planning>, supplement: [Chapter]) and #ref(<sec-data-processing>, supplement: [Chapter]). It is synthetic, generated to match the structure of previously collected data in the lab. It is not real data.

#show figure: set block(breakable: false)
#figure( // start preamble figure
  
  kind: table, // end preamble figure

block[ // start block

  #let style-dict = (
    // tinytable style-dict after
    "1_1": 0, "3_1": 0, "5_1": 0, "1_2": 0, "3_2": 0, "5_2": 0, "1_3": 0, "3_3": 0, "5_3": 0, "0_1": 1, "0_2": 1, "0_3": 1, "0_0": 2, "2_1": 3, "4_1": 3, "6_1": 3, "2_2": 3, "4_2": 3, "6_2": 3, "2_3": 3, "4_3": 3, "6_3": 3, "1_0": 4, "3_0": 4, "5_0": 4, "2_0": 5, "4_0": 5, "6_0": 5
  )

  #let style-array = ( 
    // tinytable cell style after
    (background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (bold: true, fontsize: 0.9em, align: left,),
    (bold: true, mono: true, fontsize: 0.9em, align: left,),
    (fontsize: 0.9em, align: left,),
    (mono: true, background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (mono: true, fontsize: 0.9em, align: left,),
  )

  // Helper function to get cell style
  #let get-style(x, y) = {
    let key = str(y) + "_" + str(x)
    if key in style-dict { style-array.at(style-dict.at(key)) } else { none }
  }

  #show table.cell: it => {
    if style-array.len() == 0 { return it }
    
    let style = get-style(it.x, it.y)
    if style == none { return it }
    
    let tmp = it
    if ("fontsize" in style) { tmp = text(size: style.fontsize, tmp) }
    if ("color" in style) { tmp = text(fill: style.color, tmp) }
    if ("indent" in style) { tmp = pad(left: style.indent, tmp) }
    if ("underline" in style) { tmp = underline(tmp) }
    if ("italic" in style) { tmp = emph(tmp) }
    if ("bold" in style) { tmp = strong(tmp) }
    if ("mono" in style) { tmp = text(font: "DejaVu Sans Mono", size: 0.95em, tmp) }
    if ("strikeout" in style) { tmp = strike(tmp) }
    if ("smallcaps" in style) { tmp = smallcaps(tmp) }
    tmp
  }

  // tinytable align-figure before

  #table( // tinytable table start
    columns: (18.00%, 15.00%, 27.00%, 40.00%),
    stroke: none,
    rows: auto,
    align: (x, y) => {
      let style = get-style(x, y)
      if style != none and "align" in style { style.align } else { left }
    },
    fill: (x, y) => {
      let style = get-style(x, y)
      if style != none and "background" in style { style.background }
    },
 table.hline(y: 2, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 3, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 4, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 5, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 6, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 7, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),

 table.hline(y: 1, start: 0, end: 4, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 7, start: 0, end: 4, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 0, start: 0, end: 4, stroke: 0.06em + rgb("#999999")),
 table.vline(x: 0, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 4, start: 0, end: 7, stroke: 0.04em + rgb("#dddddd")),
    // tinytable lines before

    // tinytable header start
    table.header(
      repeat: true,
[Variable], [Type], [Values], [Description],
    ),
    // tinytable header end

    // tinytable cell content after
[pid], [character], [P001–P165 (108 participants)], [Participant identifier],
[item\_id], [integer], [1–28 (8 items)], [Item identifier],
[group], [factor], [control, embodied], [Experimental condition (between\-person)],
[test\_time], [factor], [post, delay], [Testing occasion],
[correct], [integer], [0, 1], [Binary accuracy on each trial],
[pre\_score\_z], [double], [continuous], [Standardised pre\-test score],

    // tinytable footer after

  ) // end table

  // tinytable align-figure after

] // end block
) // end figure
#heading(level: 2, numbering: none)[sim\_dat\_wide.csv]
<sec-dict-sim-dat-wide>
A wide-format version of #NormalTok("sim_dat.csv");, used in #ref(<sec-data-processing>, supplement: [Chapter]) as a toy example for demonstrating #NormalTok("pivot_longer()");. Each row is one participant × test time combination, with one column per item.

#show figure: set block(breakable: false)
#figure( // start preamble figure
  
  kind: table, // end preamble figure

block[ // start block

  #let style-dict = (
    // tinytable style-dict after
    "1_1": 0, "3_1": 0, "5_1": 0, "1_2": 0, "3_2": 0, "5_2": 0, "1_3": 0, "3_3": 0, "5_3": 0, "0_1": 1, "0_2": 1, "0_3": 1, "0_0": 2, "2_1": 3, "4_1": 3, "2_2": 3, "4_2": 3, "2_3": 3, "4_3": 3, "1_0": 4, "3_0": 4, "5_0": 4, "2_0": 5, "4_0": 5
  )

  #let style-array = ( 
    // tinytable cell style after
    (background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (bold: true, fontsize: 0.9em, align: left,),
    (bold: true, mono: true, fontsize: 0.9em, align: left,),
    (fontsize: 0.9em, align: left,),
    (mono: true, background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (mono: true, fontsize: 0.9em, align: left,),
  )

  // Helper function to get cell style
  #let get-style(x, y) = {
    let key = str(y) + "_" + str(x)
    if key in style-dict { style-array.at(style-dict.at(key)) } else { none }
  }

  #show table.cell: it => {
    if style-array.len() == 0 { return it }
    
    let style = get-style(it.x, it.y)
    if style == none { return it }
    
    let tmp = it
    if ("fontsize" in style) { tmp = text(size: style.fontsize, tmp) }
    if ("color" in style) { tmp = text(fill: style.color, tmp) }
    if ("indent" in style) { tmp = pad(left: style.indent, tmp) }
    if ("underline" in style) { tmp = underline(tmp) }
    if ("italic" in style) { tmp = emph(tmp) }
    if ("bold" in style) { tmp = strong(tmp) }
    if ("mono" in style) { tmp = text(font: "DejaVu Sans Mono", size: 0.95em, tmp) }
    if ("strikeout" in style) { tmp = strike(tmp) }
    if ("smallcaps" in style) { tmp = smallcaps(tmp) }
    tmp
  }

  // tinytable align-figure before

  #table( // tinytable table start
    columns: (18.00%, 15.00%, 27.00%, 40.00%),
    stroke: none,
    rows: auto,
    align: (x, y) => {
      let style = get-style(x, y)
      if style != none and "align" in style { style.align } else { left }
    },
    fill: (x, y) => {
      let style = get-style(x, y)
      if style != none and "background" in style { style.background }
    },
 table.hline(y: 2, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 3, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 4, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 5, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 6, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),

 table.hline(y: 1, start: 0, end: 4, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 6, start: 0, end: 4, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 0, start: 0, end: 4, stroke: 0.06em + rgb("#999999")),
 table.vline(x: 0, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 4, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
    // tinytable lines before

    // tinytable header start
    table.header(
      repeat: true,
[Variable], [Type], [Values], [Description],
    ),
    // tinytable header end

    // tinytable cell content after
[pid], [character], [P001–P165 (108 participants)], [Participant identifier],
[group], [factor], [control, embodied], [Experimental condition (between\-person)],
[test\_time], [factor], [post, delay], [Testing occasion],
[pre\_score\_z], [double], [continuous], [Standardised pre\-test score],
[item\_1 … item\_28], [integer], [0, 1], [Binary accuracy, one column per item],

    // tinytable footer after

  ) // end table

  // tinytable align-figure after

] // end block
) // end figure
#heading(level: 2, numbering: none)[dat.csv]
<sec-dict-dat>
A simplified version of #NormalTok("sim_dat.csv"); used in #ref(<sec-modelling>, supplement: [Chapter]) and #ref(<sec-inference>, supplement: [Chapter]). It retains only the delayed-test observations and drops variables not needed for the modelling chapters, giving a cleaner starting point for readers focused on model fitting rather than data processing.

#show figure: set block(breakable: false)
#figure( // start preamble figure
  
  kind: table, // end preamble figure

block[ // start block

  #let style-dict = (
    // tinytable style-dict after
    "1_1": 0, "3_1": 0, "5_1": 0, "1_2": 0, "3_2": 0, "5_2": 0, "1_3": 0, "3_3": 0, "5_3": 0, "0_1": 1, "0_2": 1, "0_3": 1, "0_0": 2, "2_1": 3, "4_1": 3, "2_2": 3, "4_2": 3, "2_3": 3, "4_3": 3, "1_0": 4, "3_0": 4, "5_0": 4, "2_0": 5, "4_0": 5
  )

  #let style-array = ( 
    // tinytable cell style after
    (background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (bold: true, fontsize: 0.9em, align: left,),
    (bold: true, mono: true, fontsize: 0.9em, align: left,),
    (fontsize: 0.9em, align: left,),
    (mono: true, background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (mono: true, fontsize: 0.9em, align: left,),
  )

  // Helper function to get cell style
  #let get-style(x, y) = {
    let key = str(y) + "_" + str(x)
    if key in style-dict { style-array.at(style-dict.at(key)) } else { none }
  }

  #show table.cell: it => {
    if style-array.len() == 0 { return it }
    
    let style = get-style(it.x, it.y)
    if style == none { return it }
    
    let tmp = it
    if ("fontsize" in style) { tmp = text(size: style.fontsize, tmp) }
    if ("color" in style) { tmp = text(fill: style.color, tmp) }
    if ("indent" in style) { tmp = pad(left: style.indent, tmp) }
    if ("underline" in style) { tmp = underline(tmp) }
    if ("italic" in style) { tmp = emph(tmp) }
    if ("bold" in style) { tmp = strong(tmp) }
    if ("mono" in style) { tmp = text(font: "DejaVu Sans Mono", size: 0.95em, tmp) }
    if ("strikeout" in style) { tmp = strike(tmp) }
    if ("smallcaps" in style) { tmp = smallcaps(tmp) }
    tmp
  }

  // tinytable align-figure before

  #table( // tinytable table start
    columns: (18.00%, 15.00%, 27.00%, 40.00%),
    stroke: none,
    rows: auto,
    align: (x, y) => {
      let style = get-style(x, y)
      if style != none and "align" in style { style.align } else { left }
    },
    fill: (x, y) => {
      let style = get-style(x, y)
      if style != none and "background" in style { style.background }
    },
 table.hline(y: 2, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 3, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 4, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 5, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 6, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),

 table.hline(y: 1, start: 0, end: 4, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 6, start: 0, end: 4, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 0, start: 0, end: 4, stroke: 0.06em + rgb("#999999")),
 table.vline(x: 0, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 4, start: 0, end: 6, stroke: 0.04em + rgb("#dddddd")),
    // tinytable lines before

    // tinytable header start
    table.header(
      repeat: true,
[Variable], [Type], [Values], [Description],
    ),
    // tinytable header end

    // tinytable cell content after
[pid], [character], [P001–P165 (108 participants)], [Participant identifier],
[item\_id], [integer], [1–28 (8 items)], [Item identifier],
[group], [factor], [control, embodied], [Experimental condition (between\-person)],
[correct], [integer], [0, 1], [Binary accuracy on each trial],
[pre\_score\_z], [double], [continuous], [Standardised pre\-test score],

    // tinytable footer after

  ) // end table

  // tinytable align-figure after

] // end block
) // end figure
#heading(level: 2, numbering: none)[p\_100\_sims.csv]
<sec-dict-p-100-sims>
The output of the simulation study in #ref(<sec-sims>, supplement: [Section]). Each row is one parameter estimate from one fitted model across the simulation grid. This file is read in by the plotting and precision chunks, which render without needing to rerun the simulations.

#show figure: set block(breakable: false)
#figure( // start preamble figure
  
  kind: table, // end preamble figure

block[ // start block

  #let style-dict = (
    // tinytable style-dict after
    "1_1": 0, "3_1": 0, "5_1": 0, "7_1": 0, "1_2": 0, "3_2": 0, "5_2": 0, "7_2": 0, "1_3": 0, "3_3": 0, "5_3": 0, "7_3": 0, "0_1": 1, "0_2": 1, "0_3": 1, "0_0": 2, "2_1": 3, "4_1": 3, "6_1": 3, "8_1": 3, "2_2": 3, "4_2": 3, "6_2": 3, "8_2": 3, "2_3": 3, "4_3": 3, "6_3": 3, "8_3": 3, "1_0": 4, "3_0": 4, "5_0": 4, "7_0": 4, "2_0": 5, "4_0": 5, "6_0": 5, "8_0": 5
  )

  #let style-array = ( 
    // tinytable cell style after
    (background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (bold: true, fontsize: 0.9em, align: left,),
    (bold: true, mono: true, fontsize: 0.9em, align: left,),
    (fontsize: 0.9em, align: left,),
    (mono: true, background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (mono: true, fontsize: 0.9em, align: left,),
  )

  // Helper function to get cell style
  #let get-style(x, y) = {
    let key = str(y) + "_" + str(x)
    if key in style-dict { style-array.at(style-dict.at(key)) } else { none }
  }

  #show table.cell: it => {
    if style-array.len() == 0 { return it }
    
    let style = get-style(it.x, it.y)
    if style == none { return it }
    
    let tmp = it
    if ("fontsize" in style) { tmp = text(size: style.fontsize, tmp) }
    if ("color" in style) { tmp = text(fill: style.color, tmp) }
    if ("indent" in style) { tmp = pad(left: style.indent, tmp) }
    if ("underline" in style) { tmp = underline(tmp) }
    if ("italic" in style) { tmp = emph(tmp) }
    if ("bold" in style) { tmp = strong(tmp) }
    if ("mono" in style) { tmp = text(font: "DejaVu Sans Mono", size: 0.95em, tmp) }
    if ("strikeout" in style) { tmp = strike(tmp) }
    if ("smallcaps" in style) { tmp = smallcaps(tmp) }
    tmp
  }

  // tinytable align-figure before

  #table( // tinytable table start
    columns: (18.00%, 15.00%, 27.00%, 40.00%),
    stroke: none,
    rows: auto,
    align: (x, y) => {
      let style = get-style(x, y)
      if style != none and "align" in style { style.align } else { left }
    },
    fill: (x, y) => {
      let style = get-style(x, y)
      if style != none and "background" in style { style.background }
    },
 table.hline(y: 2, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 3, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 4, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 5, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 6, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 7, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 8, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 9, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),

 table.hline(y: 1, start: 0, end: 4, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 9, start: 0, end: 4, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 0, start: 0, end: 4, stroke: 0.06em + rgb("#999999")),
 table.vline(x: 0, start: 0, end: 9, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 9, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 9, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 9, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 9, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 9, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 9, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 4, start: 0, end: 9, stroke: 0.04em + rgb("#dddddd")),
    // tinytable lines before

    // tinytable header start
    table.header(
      repeat: true,
[Variable], [Type], [Values], [Description],
    ),
    // tinytable header end

    // tinytable cell content after
[rep], [integer], [1–100], [Simulation replicate index],
[subj\_n], [integer], [100, 150, 200], [Number of subjects in that simulation],
[b1], [double], [0.15, 0.40, 0.87, 1.39], [True group effect (log\-odds) used in data\-generating process],
[parameter], [character], [Intercept, groupembodied, pre\_score\_z], [Model parameter name],
[Estimate], [double], [continuous], [Posterior mean for that parameter],
[Est.Error], [double], [continuous], [Posterior SD],
[Q2.5], [double], [continuous], [2.5th percentile of posterior (lower 95% CI)],
[Q97.5], [double], [continuous], [97.5th percentile of posterior (upper 95% CI)],

    // tinytable footer after

  ) // end table

  // tinytable align-figure after

] // end block
) // end figure
#heading(level: 2, numbering: none)[Models]
<models>
Pre-fitted model objects are stored in #NormalTok("models/"); as #NormalTok(".rds"); files. All were fit with brms using CmdStan on the backend.

#show figure: set block(breakable: false)
#figure( // start preamble figure
  
  kind: table, // end preamble figure

block[ // start block

  #let style-dict = (
    // tinytable style-dict after
    "1_1": 0, "3_1": 0, "1_2": 0, "3_2": 0, "0_1": 1, "0_2": 1, "0_0": 2, "2_1": 3, "2_2": 3, "1_0": 4, "3_0": 4, "2_0": 5
  )

  #let style-array = ( 
    // tinytable cell style after
    (background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (bold: true, fontsize: 0.9em, align: left,),
    (bold: true, mono: true, fontsize: 0.9em, align: left,),
    (fontsize: 0.9em, align: left,),
    (mono: true, background: rgb("#f2f2f2"), fontsize: 0.9em, align: left,),
    (mono: true, fontsize: 0.9em, align: left,),
  )

  // Helper function to get cell style
  #let get-style(x, y) = {
    let key = str(y) + "_" + str(x)
    if key in style-dict { style-array.at(style-dict.at(key)) } else { none }
  }

  #show table.cell: it => {
    if style-array.len() == 0 { return it }
    
    let style = get-style(it.x, it.y)
    if style == none { return it }
    
    let tmp = it
    if ("fontsize" in style) { tmp = text(size: style.fontsize, tmp) }
    if ("color" in style) { tmp = text(fill: style.color, tmp) }
    if ("indent" in style) { tmp = pad(left: style.indent, tmp) }
    if ("underline" in style) { tmp = underline(tmp) }
    if ("italic" in style) { tmp = emph(tmp) }
    if ("bold" in style) { tmp = strong(tmp) }
    if ("mono" in style) { tmp = text(font: "DejaVu Sans Mono", size: 0.95em, tmp) }
    if ("strikeout" in style) { tmp = strike(tmp) }
    if ("smallcaps" in style) { tmp = smallcaps(tmp) }
    tmp
  }

  // tinytable align-figure before

  #table( // tinytable table start
    columns: (20.00%, 60.00%, 20.00%),
    stroke: none,
    rows: auto,
    align: (x, y) => {
      let style = get-style(x, y)
      if style != none and "align" in style { style.align } else { left }
    },
    fill: (x, y) => {
      let style = get-style(x, y)
      if style != none and "background" in style { style.background }
    },
 table.hline(y: 2, start: 0, end: 3, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 3, start: 0, end: 3, stroke: 0.04em + rgb("#dddddd")),
 table.hline(y: 4, start: 0, end: 3, stroke: 0.04em + rgb("#dddddd")),

 table.hline(y: 1, start: 0, end: 3, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 4, start: 0, end: 3, stroke: 0.06em + rgb("#999999")),
 table.hline(y: 0, start: 0, end: 3, stroke: 0.06em + rgb("#999999")),
 table.vline(x: 0, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 1, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 2, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
 table.vline(x: 3, start: 0, end: 4, stroke: 0.04em + rgb("#dddddd")),
    // tinytable lines before

    // tinytable header start
    table.header(
      repeat: true,
[File], [Description], [Chapter],
    ),
    // tinytable header end

    // tinytable cell content after
[fit\_b1.rds], [Bernoulli multilevel model fit to sim\_dat.csv (delayed test only)], [Planning],
[sim\_b1.rds], [Same formula as fit\_b1, fit to a single simulated dataset (d1) to validate the data\-generating process], [Planning],
[fit\_b2.rds], [Bernoulli multilevel model fit to dat.csv, the wrangled dataset used in the modelling and effects chapters], [Modelling],

    // tinytable footer after

  ) // end table

  // tinytable align-figure after

] // end block
) // end figure



#set bibliography(style: "apa.csl")

#bibliography(("references.bib"))

