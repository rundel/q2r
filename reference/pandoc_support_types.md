# Pandoc AST support types

Helper value types that appear inside concrete block and inline nodes:
attributes, ordered-list attributes, citations, captions,
definition-list items, and table cells/rows/columns. Each returns a
plain S7 object (these are not
[pandoc_node](https://rundel.github.io/q2r/reference/pandoc_node.md)
subclasses).

## Usage

``` r
pandoc_attr(id = "", classes = character(0), attributes = character(0))

pandoc_list_attributes(start = 1L, style = "Decimal", delim = "Period")

pandoc_citation(
  id = "",
  mode = "NormalCitation",
  prefix = pandoc_inlines(list()),
  suffix = pandoc_inlines(list()),
  note_num = 0L,
  hash = 0L
)

pandoc_caption(short = NULL, long = pandoc_blocks(list()))

pandoc_definition_item(term = pandoc_inlines(list()), defs = list())

pandoc_col_spec(alignment = "Default", width = NULL)

pandoc_cell(
  attr = pandoc_attr(),
  alignment = "Default",
  row_span = 1L,
  col_span = 1L,
  content = pandoc_blocks(list())
)

pandoc_row(attr = pandoc_attr(), cells = list())
```

## Arguments

- id:

  Identifier string (`pandoc_attr`, `pandoc_citation`).

- classes:

  Character vector of classes (`pandoc_attr`).

- attributes:

  Named character vector of key = value attributes (`pandoc_attr`).

- start, style, delim:

  Ordered-list numbering: start index (\>= 0), style (`"Default"`,
  `"Example"`, `"Decimal"`, `"LowerRoman"`, `"UpperRoman"`,
  `"LowerAlpha"`, `"UpperAlpha"`), and delimiter (`"Default"`,
  `"Period"`, `"OneParen"`, `"TwoParens"`).

- mode:

  Citation mode: `"NormalCitation"`, `"AuthorInText"`, or
  `"SuppressAuthor"`.

- prefix, suffix:

  Citation affixes as
  [`pandoc_inlines`](https://rundel.github.io/q2r/reference/pandoc_blocks.md).

- note_num, hash:

  Citation bookkeeping integers (\>= 0).

- short:

  `NULL` or a
  [`pandoc_inlines`](https://rundel.github.io/q2r/reference/pandoc_blocks.md)
  (`pandoc_caption`).

- long:

  A
  [`pandoc_blocks`](https://rundel.github.io/q2r/reference/pandoc_blocks.md)
  (`pandoc_caption`).

- term:

  A
  [`pandoc_inlines`](https://rundel.github.io/q2r/reference/pandoc_blocks.md)
  (`pandoc_definition_item`).

- defs:

  A list of
  [`pandoc_blocks`](https://rundel.github.io/q2r/reference/pandoc_blocks.md)
  (`pandoc_definition_item`).

- alignment:

  Column/cell alignment: `"Default"`, `"Left"`, `"Center"`, or
  `"Right"`.

- width:

  `NULL` or a relative column width (`pandoc_col_spec`).

- attr:

  A `pandoc_attr` (`pandoc_cell`, `pandoc_row`).

- row_span, col_span:

  Cell spans (\>= 1).

- content:

  Cell content as a
  [`pandoc_blocks`](https://rundel.github.io/q2r/reference/pandoc_blocks.md)
  (`pandoc_cell`).

- cells:

  A list of `pandoc_cell` objects (`pandoc_row`).

## Value

An S7 object of the named support type.

## Notes

For pandoc_caption, `short` is either `NULL` or a
[pandoc_inlines](https://rundel.github.io/q2r/reference/pandoc_blocks.md)
and `long` is a
[pandoc_blocks](https://rundel.github.io/q2r/reference/pandoc_blocks.md).

## See also

[pandoc_node](https://rundel.github.io/q2r/reference/pandoc_node.md),
[pandoc_block_constructors](https://rundel.github.io/q2r/reference/pandoc_block_constructors.md),
[pandoc_inline_constructors](https://rundel.github.io/q2r/reference/pandoc_inline_constructors.md)
