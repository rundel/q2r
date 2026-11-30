# Does a parsed document carry error-kind diagnostics?

**\[experimental\]**

## Usage

``` r
has_error_diagnostics(x)
```

## Arguments

- x:

  A parsed [`pandoc`](https://rundel.github.io/q2r/reference/pandoc.md)
  or [`ts_tree`](https://rundel.github.io/q2r/reference/ts_point.md)
  object.

## Value

A single logical.

## Details

`TRUE` when any entry in the object's `@diagnostics` slot has
`@kind == "error"`, i.e. the source did not fully parse and the AST is
the parser's partial recovery.
[`write_qmd()`](https://rundel.github.io/q2r/reference/read_qmd.md) and
[`write_qmd_dir()`](https://rundel.github.io/q2r/reference/qmd_collection.md)
refuse (without `force = TRUE`) to write such documents.
