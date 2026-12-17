## Shared look for the whole book: printed output, figures and tables.
## Source this in each chapter's setup chunk, after the library() calls.
## ggplot2 must be loaded first. Chapters with tables also need tinytable.

# ---- Printed output ----
## keep printed output within the PDF page width
options(width = 70)

# ---- Figures ----
## larger figure text online than in the PDF
fig_text <- if (knitr::is_html_output()) 14 else 11

theme_set(
  theme_bw() +
    theme(
      text = element_text(size = fig_text, face = "bold"),
      title = element_text(size = fig_text, face = "bold"),
      legend.position = "bottom"
    )
)

# ---- Tables ----
# Book-wide tinytable theme: kable/Bootstrap look in HTML, matching look in Typst.
theme_book <- function(x, ...) {
  n <- nrow(x)

  # Left-align everything (Quarto centres table floats); chunks can override
  x <- style_tt(x, align = "l")

  # Bold header in every format
  x <- style_tt(x, i = 0, bold = TRUE)

  # ---- HTML ----
  # Quarto's Bootstrap theme draws stripes, hover and rules,
  # so they follow Solar, Cosmo, or any light/dark theme.
  x <- theme_html(
    x,
    engine = "bootstrap",
    class = "table table-striped table-hover table-bordered"
  )
  # Slightly smaller text, like the kable tables
  x <- style_tt(x, fontsize = 0.9, output = "html")

  # ---- Typst ----
  x <- style_tt(x, fontsize = 0.9, output = "typst")
  x <- style_tt(
    x,
    i = seq(1, n, by = 2),
    background = "#f2f2f2",
    output = "typst"
  )
  x <- style_tt(
    x,
    i = 0,
    line = "tb",
    line_color = "#999999",
    line_width = 0.06,
    output = "typst"
  )
  x <- style_tt(
    x,
    i = seq_len(n),
    line = "b",
    line_color = "#dddddd",
    line_width = 0.04,
    output = "typst"
  )
  x <- style_tt(
    x,
    i = n,
    line = "b",
    line_color = "#999999",
    line_width = 0.06,
    output = "typst"
  )
  # Vertical lines between and around columns
  x <- style_tt(
    x,
    i = 0:n,
    line = "lr",
    line_color = "#dddddd",
    line_width = 0.04,
    output = "typst"
  )

  x <- style_tt(x, finalize = function(tab) {
    # HTML: full width with browser-sized columns (like kable), unless widths were set
    if (identical(tab@output, "html")) {
      tab@table_string <- sub(
        "width: auto; margin-left: auto; margin-right: auto;",
        "width: 100%;",
        tab@table_string,
        fixed = TRUE
      )
      # Drop Bootstrap's padded .container wrapper so tables match the text width
      tab@table_string <- sub(
        '<div class="container">',
        "<div>",
        tab@table_string,
        fixed = TRUE
      )
    }
    # Typst: tinytable's monospace only affects maths; use a monospace font instead
    if (identical(tab@output, "typst")) {
      tab@table_string <- gsub(
        "math.mono(tmp)",
        'text(font: "DejaVu Sans Mono", size: 0.95em, tmp)',
        tab@table_string,
        fixed = TRUE
      )
    }
    tab
  })

  x
}

options(tinytable_tt_theme = theme_book)
