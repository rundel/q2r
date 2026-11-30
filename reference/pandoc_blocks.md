# Typed list wrappers

`pandoc_blocks()` and `pandoc_inlines()` validate that every element of
the supplied list is of the appropriate kind. The wrappers behave like
lists for the common verbs:
[`length()`](https://rdrr.io/r/base/length.html), `[[`, `[`
(re-wrapped), and [`as.list()`](https://rdrr.io/r/base/list.html) all
delegate to `@content`.

## Usage

``` r
pandoc_blocks(content = list())

pandoc_inlines(content = list())
```

## Arguments

- content:

  A list of
  [`pandoc_block`](https://rundel.github.io/q2r/reference/pandoc_node.md)
  (for `pandoc_blocks()`) or
  [`pandoc_inline`](https://rundel.github.io/q2r/reference/pandoc_node.md)
  (for `pandoc_inlines()`) objects.

## Value

A `pandoc_blocks` / `pandoc_inlines` wrapper object.
