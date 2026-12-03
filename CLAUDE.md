# q2r

R package that wraps the `pampa` Rust crate from
[quarto-dev/q2](https://github.com/quarto-dev/q2) to expose Quarto’s QMD
parser to R. Exploratory. The single entry point is
[`parse_qmd()`](https://rundel.github.io/q2r/R/pampa.R), which returns
either an S7 [`pandoc`](https://rundel.github.io/q2r/R/pd-ast-pandoc.R)
object (the parsed Pandoc AST; the default `ast = "pd"`) or an S7
[`ts_tree`](https://rundel.github.io/q2r/R/ts-ast.R) (the tree-sitter
AST; `ast = "ts"`). It accepts text or a file path and attaches any
parse [`pampa_diagnostic`](https://rundel.github.io/q2r/R/diagnostic.R)
records to the returned object’s `@diagnostics` slot. Helper:
[`to_qmd()`](https://rundel.github.io/q2r/R/to-qmd.R) renders an R-held
AST back to QMD (pandoc → pampa writer; ts → byte-walk over `@text`).

## Architecture

### Rust

- [src/rust/src/lib.rs](https://rundel.github.io/q2r/src/rust/src/lib.rs)
  exposes seven `#[extendr]` functions (internal bindings, tagged
  `/// @noRd` so they are **not** R-exported; the R layer in
  [R/pampa.R](https://rundel.github.io/q2r/R/pampa.R),
  [R/to-qmd.R](https://rundel.github.io/q2r/R/to-qmd.R),
  [R/diagnostic.R](https://rundel.github.io/q2r/R/diagnostic.R),
  [R/ts-query.R](https://rundel.github.io/q2r/R/ts-query.R) wraps them).
  All parser entry points call
  [`pampa::readers::qmd::read`](https://rundel.github.io/forks/q2/crates/pampa/src/readers/qmd.rs)
  and convert each `DiagnosticMessage` into a structured R list via
  `diag_to_r::diag_to_r`. No pretty-printed diagnostic text is produced
  at parse time.
  - `pampa_parse_pd_impl(text, filename, prune_errors)` returns
    `list(pd_ast, diagnostics)`. `pd_ast` is the tagged nested list
    produced by `pd_ast_to_r::pandoc_to_r` (or `NULL` on error).
  - `pampa_parse_ts_impl(text, filename, prune_errors)` returns
    `list(ts_ast, diagnostics)`. `ts_ast` is built directly via
    `ts_ast_to_r::parse_ts_ast_to_r` (tree-sitter parsing never fails);
    diagnostics are still produced by running `qmd::read` and discarding
    the Pandoc result.
  - `pampa_write_qmd_text_impl(text, filename)` and
    `pampa_write_qmd_ast_impl(pandoc)` invoke
    `pampa::writers::qmd::write` from text input or from an S7 `pandoc`
    object (read directly in Rust via `r_to_pd_ast::pandoc_from_r`).
    Both return `list(text, diagnostics)`. `pampa_write_qmd_ast_impl` is
    the binding that `to_qmd(pandoc)` calls.
  - `pd_ast_from_s7_impl(pandoc)` runs the S7 reader and exports the
    result straight back as the tagged list `pampa_parse_pd_impl` emits,
    returning `list(pd_ast, error)`. Test/tooling only: it backs the
    internal R helper `pandoc_ast_list()`
    ([R/from-rust.R](https://rundel.github.io/q2r/R/from-rust.R)), the
    structural AST comparison used by `expect_pd_ast_equal`,
    `test-pd-list-roundtrip.R`, and the `tools/rt` sweeps.
  - `pampa_diag_format_impl(kind, code, title, problem, details, hints, location, source_text, source_filename, hyperlinks, color)`
    reconstructs a `DiagnosticMessage` from the slot values of a
    [`pampa_diagnostic`](https://rundel.github.io/q2r/R/diagnostic.R) S7
    object, builds a fresh `SourceContext` from `source_text` +
    `source_filename`, and calls
    `DiagnosticMessage::to_text_with_options` to render ariadne output.
    This is the “S7 → Rust → formatted text” path used by
    [`print()`](https://rdrr.io/r/base/print.html) /
    [`format()`](https://rdrr.io/r/base/format.html).
  - `ts_query_impl(text, query_text)` compiles and runs a tree-sitter
    `.scm` query (via `ts_query::run_ts_query`) against `text` parsed
    with tree-sitter-qmd, returning `list(matches, error)` (`error`
    non-`NULL` only when the query string fails to compile). Backs
    [`ts_query()`](https://rundel.github.io/q2r/R/ts-query.R).
- [src/rust/src/diag_to_r.rs](https://rundel.github.io/q2r/src/rust/src/diag_to_r.rs)
  owns both halves of the round trip:
  - `diag_to_r(&DiagnosticMessage, &SourceContext) -> Robj` flattens the
    message into a named list with `kind`, `code`, `title`, `problem`,
    `details`, `hints`, `location` (`map_offset`-resolved to `file`,
    `start_offset`/`row`/`column`, `end_offset`/`row`/`column`).
  - `format_diag(...)` + `reconstruct_diagnostic(...)` rebuild a
    `DiagnosticMessage` directly from those fields. `SourceInfo` is
    reconstructed as `Original { file_id: FileId(0), ... }` because the
    rebuilt `SourceContext` always has exactly one file at position 0;
    this is enough for ariadne rendering but drops any
    `Substring`/`Concat` transformation history that the original had.
- [src/rust/src/pd_ast_to_r.rs](https://rundel.github.io/q2r/src/rust/src/pd_ast_to_r.rs)
  and
  [src/rust/src/ts_ast_to_r.rs](https://rundel.github.io/q2r/src/rust/src/ts_ast_to_r.rs)
  convert the Pandoc AST (`pd_ast`) and tree-sitter AST (`ts_ast`) into
  tagged nested lists. Note on `ts_ast` `@text`: populated only where R
  cannot recover the source otherwise — on leaves (whose text is the
  sole carrier of the lexeme) and on “grammar-gap” non-leaves whose
  children do not cover the node’s full byte range (`pandoc_math`,
  `pandoc_display_math`, `code_fence_content`, `metadata` whose `---`
  delimiter lines are hidden tokens around the `yaml` body child, and
  structural leads like the `](` in `target`). Everywhere else the slot
  is `NULL`, and the text is obtainable by walking children. This is a
  deliberate stopgap: the gap cases exist because tree-sitter-qmd parses
  those bytes via anonymous regexes and never surfaces them as named
  nodes. When upstream promotes them to real nodes, `@text` on
  non-leaves (and the corresponding Rust logic here) should go away.
  `@text` is consumed exclusively by the ts byte-walk in
  [R/to-qmd.R](https://rundel.github.io/q2r/R/to-qmd.R).
- [src/rust/src/r_to_pd_ast.rs](https://rundel.github.io/q2r/src/rust/src/r_to_pd_ast.rs)
  reconstructs a `pampa::pandoc::Pandoc` value directly from an S7
  `pandoc` object (no intermediate R list). It dispatches on the most
  specific class-vector entry `q2r::<name>` whose `<name>` is in its
  `INLINE_CLASSES` / `BLOCK_CLASSES` tables, so user subclasses resolve
  to the q2r class they extend; a new node class needs an entry there
  and a match arm. Every property read goes through
  [src/rust/src/s7.rs](https://rundel.github.io/q2r/src/rust/src/s7.rs),
  which calls S7’s native `S7_get_prop` (resolved once via
  `R_GetCCallable("S7", "S7_get_prop")`, S7 \>= 1.0.0) so custom getters
  run exactly as `x@name` would. Each call is wrapped in
  `R_tryCatchError` so an erroring getter comes back as a Rust `Err`
  (reported as `reading @<prop>: <msg>`); do not use extendr’s
  `catch_r_error` there, since it panics inside an `extern "C"` cleanup
  callback, which aborts the process. Shortcode-argument records are
  plain R lists and are read with list-field helpers.
- Document metadata (`Pandoc.meta`, i.e. YAML frontmatter) round-trips
  through both converters as a value-only tagged list mirroring
  `ConfigValueKind` (`config_value_to_r` in `pd_ast_to_r.rs`,
  `config_value_from_s7` in `r_to_pd_ast.rs`), surfaced in R as a nested
  [`pandoc_meta_value`](https://rundel.github.io/q2r/R/pd-ast-support.R)
  tree. Its `kind` is one of
  `string`/`int`/`real`/`bool`/`null`/`inlines`/`blocks`/`list`/`map`/`path`/`glob`/`expr`;
  a `map`’s `@value` is a named list of child values, a `list`’s is
  unnamed. `source_info`, `key_source`, and `merge_op` are intentionally
  dropped (the writer ignores them, and dropping them keeps the
  round-trip AST comparison in `expect_pd_ast_equal` stable). Scalars
  cross the FFI via `serde_json` (a direct Cargo dep) to avoid a fragile
  direct `yaml_rust2` dependency. Two notes: the reader parses
  string-valued fields such as `title` as markdown `inlines` rather than
  plain `string` scalars; and a YAML real written with an explicit `.0`
  and no fractional part (e.g. `1.0`) reconstructs as `Yaml::Real("1")`
  and re-parses as an integer, so the value survives but the int/real
  distinction does not (no quarto-web fixture hits this; pinned in
  `test-meta-roundtrip.R`).
- [src/rust/src/ts_query.rs](https://rundel.github.io/q2r/src/rust/src/ts_query.rs)
  implements `run_ts_query`: parse `text` with tree-sitter-qmd, compile
  a `.scm` query against the grammar, and serialize each match’s
  captures (name + `ts_node`) into a tagged list. Backs `ts_query_impl`;
  this is the only Rust path that does not go through `qmd::read`.

### R

- [R/pampa.R](https://rundel.github.io/q2r/R/pampa.R) wraps the extendr
  bindings with
  [`parse_qmd()`](https://rundel.github.io/q2r/reference/parse_qmd.md)
  (its `ast` argument, `"pd"` default or `"ts"`, selects the Pandoc or
  tree-sitter AST and dispatches to the matching `*_impl` binding).
  Input heuristic (in `pampa_read_input`): string contains `\n` ⇒ text;
  else `file.exists() && !dir.exists()` ⇒ file; else text. The original
  `text` and `filename` are threaded into every `pampa_diagnostic` so
  each diagnostic is self-contained for later rendering.
  [`parse_qmd()`](https://rundel.github.io/q2r/reference/parse_qmd.md)
  accepts `quiet` (suppress signaling) and `prune_errors` (matches pampa
  CLI: dedupe parser-error diagnostics by tree-sitter `ERROR` node,
  keeping the earliest).
- [R/diagnostic.R](https://rundel.github.io/q2r/R/diagnostic.R) defines
  the `pampa_diagnostic` S7 class plus `pampa_signal_diagnostics()` (the
  function
  [`parse_qmd()`](https://rundel.github.io/q2r/reference/parse_qmd.md)
  calls to raise R warnings/errors when `quiet = FALSE`). Slots mirror
  the Rust list plus `source_text` / `source_filename`.
  `format(x, color = ...)` and `print(x, color = ...)` call back into
  Rust via `pampa_diag_format_impl`, passing `color` as both the
  `hyperlinks` and `color` render options, so `color = FALSE` yields
  text with no escape sequences straight from Rust (no post-hoc
  stripping). `color` is **only** a display-time argument;
  [`parse_qmd()`](https://rundel.github.io/q2r/reference/parse_qmd.md)
  has no `color` parameter.
- Diagnostics ride on the parsed object’s `@diagnostics` slot
  (`pandoc@diagnostics`, `ts_tree@diagnostics`).
- [R/to-qmd.R](https://rundel.github.io/q2r/R/to-qmd.R) defines the S7
  generic [`to_qmd()`](https://rundel.github.io/q2r/reference/to_qmd.md)
  with two top-level methods:
  - `to_qmd(pandoc)` runs `pampa_write_qmd_ast_impl(x)` — the AST is
    rebuilt in Rust from the S7 object via `r_to_pd_ast::pandoc_from_r`
    and written out by `pampa::writers::qmd::write`. Pampa is the sole
    source of truth for QMD writing.
  - `to_qmd(ts_tree)` recovers source bytes by walking the tree-sitter
    AST. Per-kind handlers in `ts_kind_handlers` either concatenate
    children or fall back to verbatim `@text` for grammar-gap nodes
    (where children don’t cover the parent’s full byte range). This is
    byte-recovery, not “writing” — pampa exposes no public
    `ts_ast → Pandoc` conversion that we could invoke independently, and
    a tree-sitter AST already represents source bytes, so byte-walk is
    the canonical inverse.
  - Sub-tree dispatch (calling
    [`to_qmd()`](https://rundel.github.io/q2r/reference/to_qmd.md) on a
    single block / inline / `ts_node`) is not supported. See TODO.
- [R/from-rust.R](https://rundel.github.io/q2r/R/from-rust.R) converts
  the tagged-list shape that `pampa_parse_pd_impl` /
  `pampa_parse_ts_impl` return into the S7 hierarchy (`pandoc_from_list`
  is the entry point used by
  [`parse_qmd()`](https://rundel.github.io/q2r/reference/parse_qmd.md)).
  Its `pd_fast` / `ts_*_fast` builders skip the S7 constructors (whose
  validators reject some reader output, e.g. a Str holding a space) and
  copy each class’s S7 header attributes (`class`, `_S7_version`,
  `_S7_class`) from a cached default-constructed prototype, so parsed
  nodes are [`identical()`](https://rdrr.io/r/base/identical.html) to
  constructor-built ones. The reverse direction has no R side: Rust
  reads the S7 objects itself (see `r_to_pd_ast.rs`).
- The `pandoc` S7 hierarchy itself is defined across
  [pd-ast-pandoc.R](https://rundel.github.io/q2r/R/pd-ast-pandoc.R),
  [pd-ast-block.R](https://rundel.github.io/q2r/R/pd-ast-block.R),
  [pd-ast-inline.R](https://rundel.github.io/q2r/R/pd-ast-inline.R),
  [pd-ast-support.R](https://rundel.github.io/q2r/R/pd-ast-support.R)
  (helper types: `pandoc_attr`, `pandoc_target`, `pandoc_caption`,
  citations, table cells, etc.), and
  [pd-ast-print.R](https://rundel.github.io/q2r/R/pd-ast-print.R) (S7
  `print`/`format` methods).

#### AST manipulation & query layer

A tidyselect-style query/rewrite vocabulary shared across **both** ASTs
(`pandoc` and `ts_tree`), not just the parse + `to_qmd` core. The verbs
are S7 generics so the same call works on either representation.

- [R/select.R](https://rundel.github.io/q2r/R/select.R) defines the
  generics — selectors `select_nodes` / `select_descendants` /
  `select_children` / `select_first` and mutators `walk_nodes` /
  `map_nodes` / `replace_nodes` / `delete_nodes` / `splice_nodes` /
  `insert_before` / `insert_after` — plus the predicate data mask:
  predicates in `...` are tidy-evaluated against each node with `@`-slot
  bindings and helpers (`has_class`, `has_id`, `has_attr`, `has_text`,
  `has_label`, `is`, `is_leaf`, …) exposed over a per-evaluation node
  (`has_text` greps the node’s flattened
  [`ast_text()`](https://rundel.github.io/q2r/reference/ast_text.md);
  `has_label` glob-matches `@attr@id`).
  [R/select-pd.R](https://rundel.github.io/q2r/R/select-pd.R) and
  [R/select-ts.R](https://rundel.github.io/q2r/R/select-ts.R) supply the
  per-AST methods (pandoc walks the S7 block/inline tree; ts walks
  `ts_node` children and rebuilds via `ts_rebuild_node`, which preserves
  `@text` for grammar-gap kinds — see the byte-recovery contract below).
  The genuinely shared piece is the predicate data mask in
  [R/select.R](https://rundel.github.io/q2r/R/select.R); the post-order
  rewrite walkers are per-AST: `pd_rewrite_node` / `pd_finalize_root`
  (descending via `pandoc_modify_children`) in
  [R/select-pd.R](https://rundel.github.io/q2r/R/select-pd.R) and
  `ts_rewrite_node` / `ts_finalize_root` (rebuilding via
  `ts_rebuild_node`) in
  [R/select-ts.R](https://rundel.github.io/q2r/R/select-ts.R).
- [R/ast-filter.R](https://rundel.github.io/q2r/R/ast-filter.R) is a
  Lua-filter-style
  [`ast_filter()`](https://rundel.github.io/q2r/reference/ast_filter.md)
  walker over the pandoc tree (per-type handlers,
  [`ast_skip()`](https://rundel.github.io/q2r/reference/ast_skip.md)
  sentinel).
  [R/ast-construct.R](https://rundel.github.io/q2r/R/ast-construct.R)
  (`as_blocks`, `as_inlines`, string→inline coercion),
  [R/ast-attr.R](https://rundel.github.io/q2r/R/ast-attr.R)
  (`get_attr`/`set_attr`/`has_class`/`add_class`/`get_id`/`set_id`/…
  over `pandoc_attr`),
  [R/ast-text.R](https://rundel.github.io/q2r/R/ast-text.R)
  ([`ast_text()`](https://rundel.github.io/q2r/reference/ast_text.md)
  extraction), and
  [R/pandoc-modify-children.R](https://rundel.github.io/q2r/R/pandoc-modify-children.R)
  (`pandoc_modify_children` generic) are the construction/attribute/text
  helpers these verbs build on.
- Document-level (top-level block stream) helpers, modeled on parsermd’s
  author-altitude verbs:
  [R/ast-sections.R](https://rundel.github.io/q2r/R/ast-sections.R)
  ([`ast_sections()`](https://rundel.github.io/q2r/reference/ast_sections.md)
  — per-block enclosing heading-title chain `h1`..`h6`, via a `@level`
  stack scan, the analog of `rmd_node_sections`),
  [R/select-section.R](https://rundel.github.io/q2r/R/select-section.R)
  ([`select_section()`](https://rundel.github.io/q2r/reference/select_section.md)
  — the contiguous block run under a glob-matched heading path up to the
  next equal-or-higher heading, analog of `by_section`; a dedicated verb
  rather than a mask helper because section membership needs document
  order),
  [R/ast-summary.R](https://rundel.github.io/q2r/R/ast-summary.R)
  ([`ast_summary()`](https://rundel.github.io/q2r/reference/ast_summary.md)
  — one-row-per-top-level-block `data.frame` with a `node` list-column
  of live S7 objects; the column displays as `<type>` via the
  `format(pandoc_node)` method in
  [R/pd-ast-print.R](https://rundel.github.io/q2r/R/pd-ast-print.R)),
  and [R/io.R](https://rundel.github.io/q2r/R/io.R)
  (`read_qmd`/`write_qmd`/`edit_qmd` file round-trip sugar over
  `parse_qmd`/`to_qmd`).
- [R/cell.R](https://rundel.github.io/q2r/R/cell.R) holds the Quarto
  code-cell helpers over a \[`pandoc_code_block`\] (engine carried as a
  braced class, options in leading `#|`/`//|`/`--|` lines inside
  `@text`): `is_code_cell`, `cell_engine`, `cell_label`, `cell_code`,
  `cell_options`, `set_cell_options`/`set_cell_label`, and
  `collect_code` (tangle), plus the mask predicates
  [`is_code_cell()`](https://rundel.github.io/q2r/reference/code_cell.md)/[`has_option()`](https://rundel.github.io/q2r/reference/code_cell.md)/[`has_engine()`](https://rundel.github.io/q2r/reference/code_cell.md).
- [R/table.R](https://rundel.github.io/q2r/R/table.R) bridges a
  \[`pandoc_table`\] and a base `data.frame`:
  [`as_df()`](https://rundel.github.io/q2r/reference/table_df.md)
  flattens a table (header row to names, cells via `ast_text`;
  alignment/caption/id ride along as `q2r_*` attributes) and
  [`as_table()`](https://rundel.github.io/q2r/reference/table_df.md)
  rebuilds one (round-tripping those attributes).
- [R/toc.R](https://rundel.github.io/q2r/R/toc.R) holds two
  document-order helpers:
  [`ast_toc()`](https://rundel.github.io/q2r/reference/ast_toc.md) (a
  nested \[`pandoc_bullet_list`\] of heading links, anchors from
  `@attr@id` or an approximate `pandoc_slug`) and
  [`split_sections()`](https://rundel.github.io/q2r/reference/split_sections.md)
  (partition the top-level block stream at a heading level into a named
  list of `pandoc` sub-documents).
- [R/render.R](https://rundel.github.io/q2r/R/render.R) defines
  [`render_qmd()`](https://rundel.github.io/q2r/reference/render_qmd.md)
  — the q2r analog of parsermd’s `render()`: write `to_qmd(x)` into a
  temp dir,
  [`quarto::quarto_render`](https://quarto-dev.github.io/quarto-r/reference/quarto_render.html)
  it, copy the artifacts out, and return the output path; `quarto` is in
  `Suggests`.
- Multi-document helpers, modeled on parsermd’s collections:
  [R/collection.R](https://rundel.github.io/q2r/R/collection.R) defines
  the S7 [`qmd_collection`](https://rundel.github.io/q2r/R/collection.R)
  class (`@docs` named list of `pandoc` + `@paths`),
  [`parse_qmd_dir()`](https://rundel.github.io/q2r/reference/qmd_collection.md)
  (regex-filter a directory via base `list.files`,
  [`purrr::map`](https://purrr.tidyverse.org/reference/map.html)
  `parse_qmd` over it),
  [`write_qmd_dir()`](https://rundel.github.io/q2r/reference/qmd_collection.md)
  (write each doc back in place or under a new dir), and the batch verb
  methods — the selection verbs
  (`select_nodes`/`select_descendants`/`select_children`/`select_first`)
  return a per-document named list, the mutation verbs
  (`map_nodes`/`replace_nodes`/`delete_nodes`/`splice_nodes`/`insert_before`/`insert_after`)
  return a new collection, and `ast_summary(qmd_collection)` binds the
  per-doc summaries with a leading `doc` column. The not-yet-built
  merge-into-one-document feature (parsermd’s `as_ast`) is tracked in
  `notes/parsermd_gap.md`.
- [R/ts-query.R](https://rundel.github.io/q2r/R/ts-query.R) exposes
  [`ts_query()`](https://rundel.github.io/q2r/reference/ts_query.md), a
  tree-sitter `.scm` query escape hatch backed by `ts_query_impl` /
  `ts_query.rs`.
- [tests/testthat/\_gen-quarto-web.R](https://rundel.github.io/q2r/tests/testthat/_gen-quarto-web.R)
  holds the two `gen_*_rt_test` factories (`gen_ts_rt_test`,
  `gen_pd_rt_test`) and the `QUARTO_WEB_SKIP` skip-map that
  `helper-quarto-web.R` sources (it lives under `tests/` rather than
  `R/` because it is dev-time test scaffolding, not package code) to
  (re)generate the sweep test files. Per-fixture skip lists are keyed by
  upstream q2 issue: each entry’s reason is
  `"q2#NNN (short description)"`, and the test surfaces it as
  `Known failure: q2#NNN ...`. When an upstream issue closes, remove its
  entries from `QUARTO_WEB_SKIP` and verify the previously-skipped
  fixtures pass. A generated test does **not** skip on an initial parse
  error: it asserts `expect_no_error_diagnostics(pd)` (which **fails**
  the test if the fixture produces an error diagnostic and is not in the
  skip map, forcing triage into `QUARTO_WEB_SKIP`) and then
  `if (has_error_diagnostics(pd)) return(invisible())` to short-circuit
  the round-trip that would otherwise error on a `NULL` AST. So a new
  unsupported-feature fixture surfaces as a failure until it is added to
  the skip map with a `q2#NNN` reason.

## Toolchain

- Rust **edition 2024** ⇒ **rustc ≥ 1.85** (declared in `DESCRIPTION`
  via `SystemRequirements`).
- Bridge: `extendr` + `rextendr` (matches Posit-authored Rust-backed R
  packages).
- Rebuild after Rust edits: `devtools::document()` (recompiles Rust and
  regenerates `R/extendr-wrappers.R`). Iterate interactively:
  `devtools::load_all()`.
- Running `devtools::test()` non-interactively: the `summary` reporter
  caps at 10 failures by default, which makes counts meaningless. Always
  raise the cap with `options(testthat.summary.max_reports = Inf)` when
  running for tally/comparison purposes (the per-reporter `max_fails` /
  env var / `set_max_fails()` knobs all silently no-op for the summary
  reporter — `testthat.summary.max_reports` is the only one that works).

## Round-trip iteration tools

The `tools/` directory (gitignored, in `.Rbuildignore`) holds throwaway
scripts for iterating on the QMD round-trip. All three load the package
via `devtools::load_all()`, call
[`to_qmd()`](https://rundel.github.io/q2r/reference/to_qmd.md) (which
routes pandoc through pampa’s writer and ts through the byte-walk), and
run against the `tests/fixtures/quarto-web/` submodule.

- [`tools/rt/rt.R`](https://rundel.github.io/q2r/tools/rt/rt.R) —
  round-trip a small named set of files through the pandoc path. Pass
  `-v` for diff context.

      Rscript tools/rt/rt.R about.qmd docs/authoring/_kbd.qmd
      Rscript tools/rt/rt.R -v docs/reference/globs.qmd

- [`tools/rt/rt-fails.R`](https://rundel.github.io/q2r/tools/rt/rt-fails.R)
  — sweep every quarto-web `.qmd` (or a regex-filtered subset) through
  the pandoc round-trip and print only failures with one-line diff
  context. ~100s for the full ~570-file sweep, much faster than running
  the testthat round-trip files.

      Rscript tools/rt/rt-fails.R              # all files
      Rscript tools/rt/rt-fails.R "_kbd|globs" # filter by regex

- [`tools/rt/rt-ts-fails.R`](https://rundel.github.io/q2r/tools/rt/rt-ts-fails.R)
  — same sweep idea for the **ts_ast** round-trip. Use this when
  iterating on `ts_kind_handlers` in `R/to-qmd.R`.

Each FAIL line from the pandoc sweep is followed by either a `rt-diag:`
reason (rendered output failed to re-parse) or an `ast | CTX/A/B` block
showing the first byte at which the original and re-rendered ASTs
diverge — useful for guessing the failing renderer.

Top-level
[`tools/config.R`](https://rundel.github.io/q2r/tools/config.R) and
[`tools/msrv.R`](https://rundel.github.io/q2r/tools/msrv.R) are **not**
throwaway: they run at install time from `configure` to validate the
rust toolchain and template `Makevars{,.win}.in`. Do not delete or
rename without updating `configure`.

## Pampa dependency

- A local working copy of `quarto-dev/q2` lives at `../forks/q2/` (under
  the `forks/` folder beside this project, not embedded). It is the
  canonical location for `/q2-sync` work and for capturing reprex output
  via the `pampa` CLI. Cargo fetches its own copy independently — see
  below — so the local checkout is a developer convenience, not a build
  dependency.
- `pampa` and `tree-sitter-qmd` are pulled via a Cargo git dependency on
  the whole `quarto-dev/q2` repo, pinned by `rev`; the other two crates
  (`quarto-source-map`, `quarto-error-reporting`) are published to
  crates.io and pulled by `version` (they were extracted from the q2
  workspace and published standalone as of q2’s `bd-egcyeym9` cutover).
  See
  [src/rust/Cargo.toml](https://rundel.github.io/q2r/src/rust/Cargo.toml).
- A whole-repo git dep is required for `pampa` because it has ~15
  workspace-local `path = "../quarto-*"` sibling crates; vendoring or
  depending on `pampa` alone does not resolve. Its `workspace = true`
  deps on the two published crates resolve to the same crates.io
  `version` we declare directly, so our direct deps unify with pampa’s
  transitive ones.
- Current pinned commit: `aba787af5eba9cc8fe20fa16b7b48dbbd0f89074` (q2
  release `v2.0.49`). `/q2-sync` tracks q2 GitHub releases: the latest
  stable release by default, or the `nightly` prerelease on request. The
  pin stays a `rev` set to the release tag’s commit (the `nightly` tag
  moves, so `tag =` would not be reproducible), with a `# q2 <release>`
  comment above it in `Cargo.toml`. Bumps are deliberate: update the
  `rev` **and** regenerate `Cargo.lock`. Only the two git deps (`pampa`,
  `tree-sitter-qmd`) carry a `rev` and must be bumped together; the
  other two q2 crates (`quarto-source-map`, `quarto-error-reporting`)
  are now consumed from crates.io by `version`
  (`quarto-source-map 0.3.1` and `quarto-error-reporting 0.4.1` as of
  this rev, unifying with pampa’s transitive deps) and move only when
  their published version changes; when they do, the `version` lines in
  `src/rust/Cargo.toml` have to move too, since pre-1.0 caret ranges
  (`0.1.0` vs `0.2.0`) do not unify. `quarto-yaml` (also crates.io,
  reached only transitively via `quarto-config`, `0.5.0` as of this rev,
  now parsing via `saphyr-parser` while still yielding
  `yaml_rust2::Yaml`) has to move in the lock with them: q2’s workspace
  manifest has under-declared it before (`0.1.2` while the code since
  `596ceb57` needed `0.1.3`, corrected at `c406ce5c` where all three
  moved together), so a `cargo update -p` narrowed to the four target
  crates can leave it stale and `quarto-config` fails to compile -
  always include `-p quarto-yaml` in the bump.
- `default-features = false` on `pampa` drops `terminal-support`,
  `json-filter`, `lua-filter`, `template-fs`, and (since q2#192)
  transitively the new `filters` feature these activate. Dropping
  `filters` removes `quarto-system-runtime` and its v8/deno_core
  transitive deps from the link graph — important for the R-package
  shared-library build on Linux, where v8 linkage is problematic. None
  of these features are needed for library-style parsing; disabling
  keeps builds lean and avoids Lua / subprocess linkage.
- `quarto-source-map` is a direct (crates.io `version`) dep because we
  construct a `SourceContext` ourselves on the `Err` branch of
  `qmd::read` (the reader only returns a context on `Ok`) and on every
  `pampa_diag_format_impl` call.
- `quarto-error-reporting` is a direct (crates.io `version`) dep because
  we need `TextRenderOptions` (hyperlink toggle) and to reconstruct
  `DiagnosticMessage` values. We reconstruct by manual struct-literal
  construction, not serde — so the crate’s `json` wire-shape feature
  (now default-off, dropping `schemars` from the link graph) is
  irrelevant to us, and we depend on it with default features.

## Reverse dependency: markermd

- [`markermd`](https://rundel.github.io/markermd) (sibling checkout at
  `/Users/rundel/Desktop/Projects/markermd`, `rundel/markermd`) is the
  primary downstream consumer of q2r: a Shiny-based interactive grading
  interface for R Markdown / Quarto assignments. It lists q2r under
  `Imports` with `Remotes: rundel/q2r`.
- It uses q2r’s public API:
  [`parse_qmd()`](https://rundel.github.io/q2r/reference/parse_qmd.md),
  [`to_qmd()`](https://rundel.github.io/q2r/reference/to_qmd.md), the
  `pandoc_*` block/inline constructors, `pandoc` / `pandoc_blocks` /
  `pandoc_attr`,
  [`ast_text()`](https://rundel.github.io/q2r/reference/ast_text.md),
  [`select_children()`](https://rundel.github.io/q2r/reference/select_nodes.md),
  the predicate-mask helpers inside quoted filter expressions (`is()`,
  [`is_code_cell()`](https://rundel.github.io/q2r/reference/code_cell.md),
  `has_*()`), and the cell accessors
  ([`cell_engine()`](https://rundel.github.io/q2r/reference/code_cell.md),
  [`cell_label()`](https://rundel.github.io/q2r/reference/code_cell.md),
  [`cell_code()`](https://rundel.github.io/q2r/reference/code_cell.md)).
  It does not touch the internals q2r drops (e.g. `pandoc_source_info`).
- Treat it as the reverse-dependency check for q2r’s exported surface: a
  breaking change to a q2r public symbol or to `parse_qmd` / `to_qmd` /
  `ast_text` behaviour should be validated by installing q2r
  (`devtools::install(quick = TRUE, upgrade = FALSE)`) and running
  `devtools::test()` in `../markermd`. Behaviour-only changes
  (e.g. `ast_text` of a citation) are the likeliest source of silent
  breakage since markermd builds its grading UI on the AST shape.

## ts_ast byte-recovery contract

- `to_qmd(ts_tree)` aims for **functional equivalence**: the output must
  re-parse to a `ts_ast` equal to the original (same kind tree and same
  `@text` slots). The correctness check used by the round-trip tests is
  `expect_ts_ast_equal(ts2, ts)` after
  `to_qmd(ts) -> parse_qmd(..., ast = "ts")`. Wrapper nodes that have a
  grammar gap (children don’t cover the full byte range) preserve the
  gap by falling back to verbatim `@text`; this is how blank lines,
  indentation, and other inter-element whitespace stay byte-identical
  across the round trip.
- This is byte-recovery, not “writing” — a tree-sitter AST already
  represents source bytes, and pampa does not expose a public
  `ts_ast → Pandoc` converter we could route through. The pandoc
  round-trip is the one that exercises pampa’s QMD writer.
- Per-kind handlers live in `ts_kind_handlers` in
  [R/to-qmd.R](https://rundel.github.io/q2r/R/to-qmd.R) and are derived
  empirically + by consulting
  [grammar.js](https://rundel.github.io/forks/q2/crates/tree-sitter-qmd/tree-sitter-markdown/grammar.js).
  Extending to a new kind: run a few parses, observe how that kind’s
  children map to source bytes, and add a handler. When adjusting a
  handler, verify the round-trip property holds.
- `@text` is read first by every `ts_text_or(...)` handler, not just
  three kinds. The behaviour is two-phase. On a fresh parse `@text` is
  present on leaves and on any non-leaf with a child-coverage gap (the
  byte-coverage rule in
  [ts_ast_to_r.rs](https://rundel.github.io/q2r/src/rust/src/ts_ast_to_r.rs)),
  so those handlers emit the verbatim span, and it is `NULL` elsewhere
  (so the handler walks children). After a mutation, `ts_rebuild_node`
  ([R/select-ts.R](https://rundel.github.io/q2r/R/select-ts.R))
  recomputes the inter-child gap whitespace for gap *containers*
  (section / block_quote / list), synthesizing junction separators for
  siblings created inside one rewrite group (insert/splice), and keeps
  verbatim `@text` only for the three grammar-gap *content* kinds
  (`pandoc_math`, `pandoc_display_math`, `code_fence_content`), where
  editing children is a no-op on output. A rebuilt node’s byte ranges
  are stale, so the tree-level mutation verbs render + reparse at
  finalize (`ts_finalize_root`): every returned `ts_tree` is internally
  consistent and chained verbs are safe, while `ts_node`-level verbs
  keep a single-pass guarantee. If upstream tree-sitter-qmd promotes
  those anonymous regexes to named nodes, those three content fallbacks
  (and the corresponding Rust exporter logic) can be removed.

## Diagnostic rendering contract

- Parse output carries only structured data — no pre-rendered strings.
- Pretty-printing is lazy: R calls `pampa_diag_format_impl` at
  print/format time. This means each `print(diag)` re-runs ariadne.
- Reconstruction is lossy for `SourceInfo` transformation chains (see
  above); if we ever need the original chain preserved (e.g., for
  diagnostics nested in language-block substrings), the reconstruction
  path will need to be revisited.
- Both ANSI colour and OSC 8 hyperlinks are toggled at render time:
  `TextRenderOptions::default().hyperlinks(..).color(..)`
  (quarto-error-reporting 0.4.0 builds ariadne with
  `Config::with_color(false)` when colour is off). The R-side `color`
  flag drives both; nothing is stripped after the fact.

## Style

- R: use `=` for assignment, `pkg::fn` over imports, minimize
  single-line comments.
- Rust: standard rustfmt; no decorative comments.
- Commit messages: one sentence, no body, no `Co-Authored-By` or other
  self-attribution trailers.

## Version control

This project opts in to GitButler: use `but` (following the installed
GitButler skill) for inspection and all version-control writes, not
plain git. Sync work lands by fast-forwarding `origin/main` directly,
with no pull requests.

## Notes folder

All ad-hoc notes, drafts, state logs, and upstream-bug write-ups live
under `notes/` (gitignored). This includes upstream issue drafts
(`notes/GH#<NNN-or-TBD>-<short-name>.md`), the sync-failure log
(`notes/q2-sync-notes.md`), and the running upstream issue list
(`notes/issues.md`). Do not put these at the project root or under
`../forks/q2/`.

Issue/PR draft filenames carry a `GH#NNN-` prefix once filed upstream
(same prefix whether NNN is an issue number or a PR number) or `GH#TBD-`
while unfiled. When a draft gets a number, rename the file in place and
move it from `notes/` to `notes/done/`. Multiple drafts can share a
number (follow-ups to a partial fix) — the trailing short-name
disambiguates.

`notes/done/` holds issue drafts that have been **filed upstream** (a q2
issue number now exists), regardless of whether they have since been
resolved. The skip reason in
[tests/testthat/\_gen-quarto-web.R](https://rundel.github.io/q2r/tests/testthat/_gen-quarto-web.R)
is the authoritative source of truth for whether a given upstream issue
is still affecting q2r tests — when an issue closes, drop its entries
from `QUARTO_WEB_SKIP` and verify the previously-skipped fixtures pass,
but leave the corresponding note in `notes/done/` as a historical
record.

`notes/qmd-syntax-helper/` holds the issue draft for upstream’s
`qmd-syntax-helper` crate: one consolidated file covering every
grid-table conversion blind spot as a numbered section with its own
reprex, using the same `GH#TBD-` / `GH#NNN-` naming; move it to
`notes/done/` once filed.

## Filing q2 issues

Draft upstream q2 bug reports to `notes/GH#TBD-<short-name>.md` (then
rename to `notes/done/GH#NNN-<short-name>.md` once filed). Format:

- Before running any pampa CLI command in `../forks/q2/` for a reprex,
  verify that `git -C ../forks/q2 rev-parse HEAD` matches the
  `rev = '...'` value pinned in
  [src/rust/Cargo.toml](https://rundel.github.io/q2r/src/rust/Cargo.toml).
  The local `../forks/q2/` checkout is independent of the cargo-fetched
  build cache, and a stale checkout will produce CLI output that
  disagrees with the behavior q2r actually sees — silently leading to
  misdiagnosed bug reports. If they differ,
  `git -C ../forks/q2 checkout <pinned-rev>` (and
  `git -C ../forks/q2 rev-parse HEAD` again) before capturing any output
  for the reprex.
- H1 with a one-line declarative summary of the bug. Sentence case. No
  “Title:” prefix, no headers like “Body” or “Reproduction” inside the
  file.
- One short paragraph stating what is wrong and the observable
  consequence. No “Expected:” footer; the reprex output is the
  expectation.
- A single four-backtick fenced block holding the reproduction. Inside
  it, run the pampa CLI three ways: reader-only
  (`cargo run --bin pampa --`), writer-only
  (`cargo run --bin pampa -- -t qmd`), and the round trip (the writer
  piped back into the reader). Show each `$ <cmd>` immediately followed
  by its output, separated by blank lines.
- Build the input via `printf -- '...'` from the smallest possible bytes
  that exhibit the bug and pipe it directly into pampa
  (`printf -- '...' | cargo run --bin pampa -- 2>&1`). Do not write to a
  temp file — pampa reads from stdin when no filename arg is given,
  which keeps each command self-contained and avoids stale-fixture
  pitfalls.
- Do not pass `--quiet` to `cargo run` in reprex commands, and always
  append `2>&1` so pampa’s diagnostics (which go to stderr) land in the
  captured output. Reprexes that only capture stdout silently drop the
  error and make the bug look like it isn’t reproducing.
- When the printf input spans multiple lines, lead the reprex with a
  bare `$ printf -- '...'` followed by its expanded output so a reader
  can see the source bytes before the pampa commands run on them.
- After the reprex, list 1-3 in-the-wild occurrences in the
  `tests/fixtures/quarto-web/` submodule as GitHub permalinks. Use
  `https://github.com/quarto-dev/quarto-web/blob/<upstream-sha>/<path>#L<line>`
  so the line numbers stay valid as upstream evolves. Get the SHA with
  `git -C tests/fixtures/quarto-web rev-parse origin/main` - **not**
  `rev-parse HEAD`: the submodule sits on the local `q2r-corrections`
  branch, whose `HEAD` is a local commit that was never pushed upstream,
  so a permalink built from it 404s on GitHub. Always pin permalinks to
  an `origin/main` ancestor (a real upstream commit), and confirm the
  cited path/line resolve there (a fixture may have moved - e.g. the
  blog `docs/blog/posts/*` → `docs/blog/_archive/posts/*` reorg).
- No bolding, no decorative prose. Target under 20 lines (excluding the
  in-the-wild list).

## Known risks

- First build fetches the entire q2 workspace (~40 crates) via cargo;
  subsequent builds cache.
- Users must have `rustc ≥ 1.85` installed (rustup is the reliable
  path).
- `default-features = false` has not yet been verified to build across
  all pampa library paths we call; if it fails, narrow the feature
  subset (never re-enable `lua-filter`).
- Deep nesting overflows the R C stack before pampa’s depth guard fires.
  pampa rejects a concrete tree deeper than 99 nodes (for nested block
  quotes that is 96 levels, since concrete depth is the nesting count
  plus 4) with Q-0-99, but the Rust conversion and `pd_ast_to_r`
  recursion run on R’s main thread, and in the debug build
  [`parse_qmd()`](https://rundel.github.io/q2r/reference/parse_qmd.md)
  on 58 to 95 nested block quotes raises R’s
  `segfault from C stack overflow` error instead (it was 28 levels
  before the c406ce5c bump shrank `SourceInfo`).
  `test-nesting-depth-limit.R` deliberately probes only 20 and 96+
  levels; do not add cases in between without moving the parse onto a
  spawned thread with a larger stack.
- The diagnostic reconstruction path assumes a single-file
  `SourceContext` and `SourceInfo::Original`. Diagnostics coming from
  pampa that point into `Substring`/`Concat` sources render correctly
  *because* `map_offset` has already resolved them to file-level byte
  offsets before we flatten to R; changes to pampa’s diagnostic shape
  (e.g., multi-file details) could break this silently.

## TODO

- Restore sub-tree
  [`to_qmd()`](https://rundel.github.io/q2r/reference/to_qmd.md)
  dispatch for pandoc blocks / inlines. `to_qmd(ts_node)` is registered
  (the ts path is pure byte-recovery), so the remaining gap is pd-side
  only: a fragment can be rendered by wrapping it in a minimal `pandoc`
  and routing through the pampa writer. The current contraction was
  deliberate (one source of truth for QMD writing), but the ergonomic
  loss is real for tests and tooling that want to render a sub-tree. As
  of `eda49bc4` pampa’s `writers::qmd` exports `write_single_block`,
  `write_single_inline`, `write_inlines`, and `write_inlines_fragment`
  (position-aware `#`/`>` escaping for mid-line splices), so a new
  extendr binding could call those directly instead of wrapping the
  fragment in a `pandoc`.
- Opt-in meta walking for the select/rewrite verbs. Document metadata
  (`@meta`, including `title` parsed as inlines) and nested shortcode
  args are outside the query layer today (documented in the
  `select_nodes` and `ast_text` help); an `include_meta =` knob (or a
  dedicated meta verb, mirroring Pandoc Lua’s separate Meta walk) would
  close the gap.
- ts collections:
  [`parse_qmd_dir()`](https://rundel.github.io/q2r/reference/qmd_collection.md)
  has no `ast` argument and `qmd_collection` requires `pandoc` docs.
  Supporting ts trees means relaxing the validator and auditing every
  batch verb (several are pandoc-only).
- A ts
  [`ast_text()`](https://rundel.github.io/q2r/reference/ast_text.md)
  method needs a markup-vs-text classification of tree-sitter kinds
  (which leaf kinds are content vs syntax); until then `ast_text` on a
  ts_tree aborts with a re-parse hint.
- Source positions on pandoc nodes. q2r drops `source_info` from every
  pd node, and since q2 `10e16e0c` (bd-ieldbghj) also drops
  `Math.text_source`, a `SourceInfo` that maps each byte of `Math.text`
  back to its source byte (the reader folds soft breaks to `\n` in
  inline math and strips the `>` / list-indent gutter from display math,
  so `text` is not a substring of the node span). If R users ever need
  positions, math already has the finer-grained answer upstream: export
  `text_source` as a table of text offset, source offset and length
  alongside `source_info`; the reverse direction stays
  `text_source: None` in `r_to_pd_ast.rs` (an R-edited `text` has no
  provenance, and the writer ignores the field).
