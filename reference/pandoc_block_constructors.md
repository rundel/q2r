# Block constructors

Constructors for the concrete Pandoc block-level node classes. Each
returns an S7 object extending
[pandoc_block](https://rundel.github.io/q2r/reference/pandoc_node.md).
See [pandoc_node](https://rundel.github.io/q2r/reference/pandoc_node.md)
for the abstract hierarchy and
[pandoc_inline_constructors](https://rundel.github.io/q2r/reference/pandoc_inline_constructors.md)
for the inline nodes.

## Usage

``` r
pandoc_plain(content = pandoc_inlines(list()))

pandoc_paragraph(content = pandoc_inlines(list()))

pandoc_line_block(content = list())

pandoc_code_block(attr = pandoc_attr(), text = "")

pandoc_raw_block(format = "", text = "")

pandoc_block_quote(content = pandoc_blocks(list()))

pandoc_ordered_list(attr = pandoc_list_attributes(), content = list())

pandoc_bullet_list(content = list())

pandoc_definition_list(content = list())

pandoc_header(
  level = 1L,
  attr = pandoc_attr(),
  content = pandoc_inlines(list())
)

pandoc_horizontal_rule()

pandoc_figure(
  attr = pandoc_attr(),
  caption = pandoc_caption(),
  content = pandoc_blocks(list())
)

pandoc_div(attr = pandoc_attr(), content = pandoc_blocks(list()))

pandoc_table(
  attr = pandoc_attr(),
  caption = pandoc_caption(),
  colspec = list(),
  head = pandoc_table_head(),
  bodies = list(),
  foot = pandoc_table_foot()
)

pandoc_block_metadata(meta = pandoc_meta_value())

pandoc_note_definition_para(id = "", content = pandoc_inlines(list()))

pandoc_note_definition_fenced_block(id = "", content = pandoc_blocks(list()))

pandoc_caption_block(content = pandoc_inlines(list()))

pandoc_custom_block(type_name = "", slots = list(), attr = pandoc_attr())
```

## Arguments

- content:

  The node's children: a
  [`pandoc_inlines`](https://rundel.github.io/q2r/reference/pandoc_blocks.md)
  or
  [`pandoc_blocks`](https://rundel.github.io/q2r/reference/pandoc_blocks.md)
  wrapper, or a list of wrappers for the multi-item containers (lists,
  line blocks, definition lists).

- attr:

  A
  [`pandoc_attr`](https://rundel.github.io/q2r/reference/pandoc_support_types.md)
  (a
  [`pandoc_list_attributes`](https://rundel.github.io/q2r/reference/pandoc_support_types.md)
  for `pandoc_ordered_list()`).

- text:

  Verbatim text content (code blocks, raw blocks).

- format:

  Output format name of a raw block (e.g. `"html"`).

- level:

  Heading level, 1-6.

- caption:

  A
  [`pandoc_caption`](https://rundel.github.io/q2r/reference/pandoc_support_types.md).

- colspec:

  A list of
  [`pandoc_col_spec`](https://rundel.github.io/q2r/reference/pandoc_support_types.md)
  objects, one per column.

- head, foot:

  A
  [`pandoc_table_head`](https://rundel.github.io/q2r/reference/pandoc_table_head.md)
  /
  [`pandoc_table_foot`](https://rundel.github.io/q2r/reference/pandoc_table_head.md).

- bodies:

  A list of
  [`pandoc_table_body`](https://rundel.github.io/q2r/reference/pandoc_table_head.md)
  objects.

- meta:

  A
  [`pandoc_meta_value`](https://rundel.github.io/q2r/reference/pandoc_meta_value.md)
  (parse-only, see Notes).

- id:

  Note-definition identifier.

- type_name:

  Custom node type name (parse-only, see Notes).

- slots:

  Custom node payload (never populated, see Notes).

## Value

An S7 object of the named block class.

## Notes

`pandoc_block_metadata()` carries a mid-document metadata block (e.g. a
`---` fenced `_scope:` block) as a
[`pandoc_meta_value`](https://rundel.github.io/q2r/reference/pandoc_meta_value.md)
tree in `@meta`, and round-trips through
[`to_qmd()`](https://rundel.github.io/q2r/reference/to_qmd.md) via
pampa's metadata writer.

`pandoc_custom_block()` (and
[`pandoc_custom_inline()`](https://rundel.github.io/q2r/reference/pandoc_inline_constructors.md))
`@slots` and `@attr` are never populated from a parse: the Rust exporter
emits only the node's `type_name`, so custom-node content is currently
invisible to the R side, and
[`to_qmd()`](https://rundel.github.io/q2r/reference/to_qmd.md) cannot
write custom nodes back.

## See also

[pandoc_inline_constructors](https://rundel.github.io/q2r/reference/pandoc_inline_constructors.md),
[pandoc_node](https://rundel.github.io/q2r/reference/pandoc_node.md),
[pandoc_support_types](https://rundel.github.io/q2r/reference/pandoc_support_types.md)
