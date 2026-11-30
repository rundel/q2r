# Table head / body / foot

Table head / body / foot

## Usage

``` r
pandoc_table_head(attr = pandoc_attr(), rows = list())

pandoc_table_body(
  attr = pandoc_attr(),
  row_head_columns = 0L,
  head_rows = list(),
  body_rows = list()
)

pandoc_table_foot(attr = pandoc_attr(), rows = list())
```

## Arguments

- attr:

  A
  [`pandoc_attr`](https://rundel.github.io/q2r/reference/pandoc_support_types.md).

- rows:

  For the head and foot, a list of
  [`pandoc_row`](https://rundel.github.io/q2r/reference/pandoc_support_types.md)
  objects.

- row_head_columns:

  For a body, the number of leading row-header columns.

- head_rows, body_rows:

  For a body, lists of
  [`pandoc_row`](https://rundel.github.io/q2r/reference/pandoc_support_types.md)
  objects.

## Value

A `pandoc_table_head` / `pandoc_table_body` / `pandoc_table_foot` S7
object.
