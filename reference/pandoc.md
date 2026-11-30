# Top-level Pandoc document

Top-level Pandoc document

## Usage

``` r
pandoc(
  meta = pandoc_meta_value(),
  blocks = pandoc_blocks(list()),
  diagnostics = list()
)
```

## Arguments

- meta:

  Document metadata as a
  [`pandoc_meta_value`](https://rundel.github.io/q2r/reference/pandoc_meta_value.md)
  tree (the parsed YAML frontmatter).

- blocks:

  The document's top-level blocks as a
  [`pandoc_blocks`](https://rundel.github.io/q2r/reference/pandoc_blocks.md).

- diagnostics:

  List of
  [`pampa_diagnostic`](https://rundel.github.io/q2r/reference/pampa_diagnostic.md)
  records attached by
  [`parse_qmd()`](https://rundel.github.io/q2r/reference/parse_qmd.md).

## Value

A `pandoc` S7 object.
