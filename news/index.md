# Changelog

## q2r 0.0.0.9000

- Initial development version, wrapping the `pampa` Rust crate from
  [quarto-dev/q2](https://github.com/quarto-dev/q2) to expose Quarto’s
  QMD parser to R. Pins q2 at `4ecbd278` (v0.36.0).
- [`parse_qmd()`](https://rundel.github.io/q2r/reference/parse_qmd.md)
  returns a Pandoc AST (`pandoc`) or a tree-sitter AST (`ts_tree`), with
  parse diagnostics attached and signalled as `q2r_parse_error` /
  `q2r_parse_warning` conditions.
- [`to_qmd()`](https://rundel.github.io/q2r/reference/to_qmd.md) renders
  either AST back to QMD source.
- Query and rewrite verbs that work on both ASTs:
  [`select_nodes()`](https://rundel.github.io/q2r/reference/select_nodes.md),
  [`select_descendants()`](https://rundel.github.io/q2r/reference/select_nodes.md),
  [`select_children()`](https://rundel.github.io/q2r/reference/select_nodes.md),
  [`select_first()`](https://rundel.github.io/q2r/reference/select_nodes.md),
  [`walk_nodes()`](https://rundel.github.io/q2r/reference/select_nodes.md),
  [`map_nodes()`](https://rundel.github.io/q2r/reference/select_nodes.md),
  [`replace_nodes()`](https://rundel.github.io/q2r/reference/select_nodes.md),
  [`delete_nodes()`](https://rundel.github.io/q2r/reference/select_nodes.md),
  [`splice_nodes()`](https://rundel.github.io/q2r/reference/select_nodes.md),
  [`insert_before()`](https://rundel.github.io/q2r/reference/select_nodes.md),
  [`insert_after()`](https://rundel.github.io/q2r/reference/select_nodes.md),
  plus the Lua-filter-style
  [`ast_filter()`](https://rundel.github.io/q2r/reference/ast_filter.md).
- Document helpers:
  [`ast_summary()`](https://rundel.github.io/q2r/reference/ast_summary.md),
  [`ast_sections()`](https://rundel.github.io/q2r/reference/ast_sections.md),
  [`select_section()`](https://rundel.github.io/q2r/reference/select_section.md),
  [`ast_toc()`](https://rundel.github.io/q2r/reference/ast_toc.md),
  [`split_sections()`](https://rundel.github.io/q2r/reference/split_sections.md),
  [`ast_text()`](https://rundel.github.io/q2r/reference/ast_text.md),
  and attribute accessors such as
  [`get_attr()`](https://rundel.github.io/q2r/reference/ast_attr.md) /
  [`set_attr()`](https://rundel.github.io/q2r/reference/ast_attr.md) /
  [`has_class()`](https://rundel.github.io/q2r/reference/ast_attr.md).
- Code-cell helpers
  ([`cell_options()`](https://rundel.github.io/q2r/reference/code_cell.md),
  [`set_cell_options()`](https://rundel.github.io/q2r/reference/code_cell.md),
  [`set_cell_engine()`](https://rundel.github.io/q2r/reference/code_cell.md),
  [`set_cell_code()`](https://rundel.github.io/q2r/reference/code_cell.md),
  [`collect_code()`](https://rundel.github.io/q2r/reference/code_cell.md))
  and table bridges
  ([`as_df()`](https://rundel.github.io/q2r/reference/table_df.md),
  [`as_table()`](https://rundel.github.io/q2r/reference/table_df.md)).
- File and collection I/O:
  [`read_qmd()`](https://rundel.github.io/q2r/reference/read_qmd.md),
  [`write_qmd()`](https://rundel.github.io/q2r/reference/read_qmd.md),
  [`edit_qmd()`](https://rundel.github.io/q2r/reference/read_qmd.md),
  [`parse_qmd_dir()`](https://rundel.github.io/q2r/reference/qmd_collection.md),
  [`write_qmd_dir()`](https://rundel.github.io/q2r/reference/qmd_collection.md),
  and
  [`render_qmd()`](https://rundel.github.io/q2r/reference/render_qmd.md).
  Writers refuse to overwrite documents with parse errors unless
  `force = TRUE`.
- [`ts_query()`](https://rundel.github.io/q2r/reference/ts_query.md)
  runs a tree-sitter `.scm` query against a document.
