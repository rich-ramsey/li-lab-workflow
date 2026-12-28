# Post-render script: replace orange-book's title page with a cover and an imprint page.
#   Page 1: cover image
#   Page 2: imprint (version, citation, contact, licence), compiled from _typst-imprint.typ
# The same number of pages is removed as added, so chapters stay on right-hand pages.
# Uses the qpdf command-line tool (not the R package) so the PDF's bookmarks and
# internal links are kept. On a Mac: brew install qpdf

## load packages
library(magick)
library(pdftools)

cover_file <- "book-cover/img/cover-a4.jpg"
imprint_file <- "book-cover/_typst-imprint.typ"

# Pages of the rendered book to remove from the front: orange-book's title page
# and the blank page behind it. Keep this an even number.
drop_pages <- 2

book_pdf <- "_book-pdf/A-Workflow-for-Experiment-Planning-and-Data-Analysis-in-Education-Research.pdf"

if (file.exists(book_pdf)) {
  # Page size of the book in points (1 pt = 1/72 inch)
  size <- pdf_pagesize(book_pdf)[1, ]
  page_ratio <- size$height / size$width

  # Cover: keep the image's own resolution and crop to the page shape
  cover <- image_read(cover_file)
  px_w <- image_info(cover)$width
  px_h <- round(px_w * page_ratio)
  cover <- cover |>
    image_resize(paste0(px_w, "x", px_h, "^")) |>
    image_crop(paste0(px_w, "x", px_h), gravity = "center")

  dpi <- px_w / (size$width / 72)
  cover_pdf <- tempfile(fileext = ".pdf")
  image_write(
    cover,
    cover_pdf,
    format = "pdf",
    density = dpi,
    compression = "JPEG",
    quality = 85
  )

  # Imprint: compile the Typst file at the book's page size
  imprint_pdf <- tempfile(fileext = ".pdf")
  status <- system2(
    "quarto",
    c(
      "typst",
      "compile",
      "--input",
      paste0("width=", size$width),
      "--input",
      paste0("height=", size$height),
      shQuote(imprint_file),
      shQuote(imprint_pdf)
    )
  )
  if (status != 0 || !file.exists(imprint_pdf)) {
    stop("Could not compile ", imprint_file)
  }

  # Cover + imprint + book minus its first pages.
  # The book is qpdf's main input, so its bookmarks and links are kept.
  combined <- tempfile(fileext = ".pdf")
  status <- system2(
    "qpdf",
    c(
      shQuote(book_pdf),
      "--pages",
      shQuote(cover_pdf),
      "1",
      shQuote(imprint_pdf),
      "1",
      shQuote(book_pdf),
      paste0(drop_pages + 1, "-z"),
      "--",
      shQuote(combined)
    )
  )
  if (status != 0 || !file.exists(combined)) {
    stop("qpdf could not combine the PDFs (is qpdf installed?)")
  }

  file.copy(combined, book_pdf, overwrite = TRUE)
  message("Replaced title page with cover and imprint in ", book_pdf)
}
