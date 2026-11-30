# Node-level predicate helpers

**\[experimental\]**

## Usage

``` r
has_id(x, id)

has_attr(x, key, value)

has_text(x, pattern, fixed = FALSE)

has_label(x, pattern)
```

## Arguments

- x:

  A pandoc AST node.

- id:

  The expected `@attr@id` string.

- key:

  The attribute key to look up.

- value:

  The expected attribute value; when missing, tests for presence of the
  key only.

- pattern:

  For `has_text()`, regular expression(s) matched against the node's
  [`ast_text()`](https://rundel.github.io/q2r/reference/ast_text.md);
  for `has_label()`, glob pattern(s) matched against the node's label
  (`@attr@id`, or a code cell's `label` option).

- fixed:

  Treat `pattern` as a literal string.

## Value

A single logical.

## Details

Node-first versions of the predicate-mask helpers from
[`select_nodes()`](https://rundel.github.io/q2r/reference/select_nodes.md),
usable as ordinary functions on a node you already hold (the zero-node
forms of the same names remain available inside predicates). All return
a single `TRUE`/`FALSE`, and are silently `FALSE` on nodes without the
relevant slot (including the whole tree-sitter AST).
[`has_option()`](https://rundel.github.io/q2r/reference/code_cell.md) /
[`has_engine()`](https://rundel.github.io/q2r/reference/code_cell.md)
are documented with the other cell helpers in
[`is_code_cell()`](https://rundel.github.io/q2r/reference/code_cell.md).
