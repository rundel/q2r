# Quarto code-cell helpers

**\[experimental\]**

## Usage

``` r
is_code_cell(x)

cell_engine(x)

cell_options(x)

has_option(x, key, value)

has_engine(x, ...)

cell_code(x)

cell_label(x)

set_cell_options(x, ...)

set_cell_label(x, value)

set_cell_engine(x, engine)

set_cell_code(x, code)

collect_code(x, engine = NULL, eval_only = FALSE, label_comments = TRUE)
```

## Arguments

- x:

  For the accessors and setters, a
  [`pandoc_code_block`](https://rundel.github.io/q2r/reference/pandoc_block_constructors.md):
  the accessors return empty / `NA` on a non-cell, and the setters
  require an executable cell (braced engine). For `collect_code()`, any
  node or document to gather cells from.

- key:

  For `has_option()`, the option name to look up.

- value:

  For `set_cell_label()`, the new label string; for `has_option()`, the
  expected option value (missing tests presence only).

- ...:

  For `set_cell_options()`, named `key = value` option pairs; for
  `has_engine()`, one or more engine names.

- engine:

  For `collect_code()`, keep only cells with this engine; for
  `set_cell_engine()`, the new engine name.

- code:

  For `set_cell_code()`, the new cell body: a single string or a
  character vector of lines.

- eval_only:

  For `collect_code()`, drop cells whose `eval` option is `FALSE`.

- label_comments:

  For `collect_code()`, prefix each cell's code with a `# <label>`
  comment when it has a label.

## Value

Accessors return a scalar (or named list, for `cell_options()`); setters
return a new
[`pandoc_code_block`](https://rundel.github.io/q2r/reference/pandoc_block_constructors.md);
`collect_code()` returns a single string.

## Details

A Quarto executable cell parses to a
[`pandoc_code_block`](https://rundel.github.io/q2r/reference/pandoc_block_constructors.md)
whose engine is carried as a braced class (`{r}`, `{python}`, `{ojs}`,
...) and whose cell options live in leading `#|` (or `//|` / `--|`)
comment lines inside `@text`. None of that is surfaced by the raw node,
so these helpers read and edit it: they are the q2r analog of mq's
`.code(lang)` selector and of parsermd's `rmd_node_engine()` /
`rmd_node_label()` / `rmd_node_options()` family.

A plain fenced code block (```` ```r ````, class `r` with no braces) is
*not* a cell: `is_code_cell()` is `FALSE`, `cell_engine()` is `NA`, and
`cell_options()` is empty.

## Helpers

- `is_code_cell(x)` `TRUE` when `x` is an executable cell (a
  [`pandoc_code_block`](https://rundel.github.io/q2r/reference/pandoc_block_constructors.md)
  with a braced engine class).

- `cell_engine(x)` the engine name (`"r"`, `"python"`, ...) or `NA`.

- `cell_label(x)` the `label` option, falling back to `@attr@id`, or
  `NA`.

- `cell_code(x)` the cell body with the leading option lines stripped.

- `cell_options(x)` the `#|` options parsed from YAML into a named list.

- `set_cell_options(x, ...)` returns a new cell with options set from
  named `key = value` pairs (a `NULL` value removes that option,
  mirroring
  [`set_attr()`](https://rundel.github.io/q2r/reference/ast_attr.md)).
  The option block is reserialized as a whole, so `#|` comment lines
  inside it are not preserved; `!expr` values keep their tag. If the
  existing block is not valid YAML the setter aborts rather than
  silently dropping the unreadable options.

- `set_cell_label(x, value)` convenience for
  `set_cell_options(x, label = value)`.

- `set_cell_engine(x, engine)` swaps the braced engine class (e.g. `{r}`
  to `{python}`), keeping any other classes and options.

- `set_cell_code(x, code)` replaces the cell body, keeping the option
  block; `code` is a single string or a character vector of lines.

- `collect_code(x, engine = NULL, eval_only = FALSE, label_comments = TRUE)`
  tangles the code of every cell under `x` into one string.

- `has_option(x, key)` / `has_option(x, key, value)` and
  `has_engine(x, engine)` test a cell's options and engine as ordinary
  node-first functions (numeric option values compare across
  integer/double).

Inside a
[`select_nodes()`](https://rundel.github.io/q2r/reference/select_nodes.md)
/
[`map_nodes()`](https://rundel.github.io/q2r/reference/select_nodes.md)
predicate the mask also exposes `is_code_cell()` (zero-argument, tests
the current node) and `has_option(key)` / `has_option(key, value)`, so
`select_nodes(doc, is_code_cell() & has_option("eval", FALSE))` works.

## Examples

``` r
if (FALSE) { # \dontrun{
doc = parse_qmd("```{r}\n#| label: fig-1\n#| echo: false\nplot(1)\n```\n")
cell = select_first(doc, is(pandoc_code_block))
cell_engine(cell)
cell_options(cell)
set_cell_options(cell, echo = TRUE, eval = NULL)
} # }
```
