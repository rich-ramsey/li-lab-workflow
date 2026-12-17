// Sets body text size directly, because the Typst book template
// doesn't apply the `fontsize` YAML option.
#set text(size: 12pt)

// Tables: slightly smaller text, left-aligned rather than justified, and no
// hyphenation, so narrow columns don't split words like "Justifica-tion".
#show table: set text(size: 10pt, hyphenate: false)
#show table: set par(justify: false)

// Tables: add space between columns so adjacent cells don't run together.
#show table: set table(inset: (x: 5pt, y: 4pt))