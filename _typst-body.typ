// Sets body text size directly, because the Typst book template
// doesn't apply the `fontsize` YAML option.
#set text(size: 12pt)

// Tables: left-aligned rather than justified, and no hyphenation,
// so narrow columns don't split words like "Justifica-tion".
#show table: set text(hyphenate: false)
#show table: set par(justify: false)

// Tables: slightly tighter cells, so tables take up less space.
#show table: set table(inset: (x: 5pt, y: 4pt))