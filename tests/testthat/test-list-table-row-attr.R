# q2 c20c02611 (#1336, crossed in the v2.0.49 sync): a list-table row whose
# first block holds only an empty span moves that span's attributes onto the
# row, as in pandoc-ext/list-table. The writer emits row attributes back as an
# empty span before the cell list, and never writes such a table as a pipe
# table.

src = "::: {.list-table}\n- - A\n  - B\n- []{.myrow}\n  - c\n  - d\n:::\n"

test_that("a leading empty span becomes the row's attributes", {
  pd = parse_qmd(src, quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  tbl = pd@blocks[[1]]
  expect_s7_class(tbl, pandoc_table)
  row = tbl@bodies[[1]]@body_rows[[1]]
  expect_identical(row@attr@classes, "myrow")
  expect_length(row@cells, 2L)
  expect_identical(ast_text(row@cells[[1]]), "c")
})

test_that("row attributes are written as an empty span and round-trip", {
  pd = parse_qmd(src, quiet = TRUE)
  out = to_qmd(pd)
  expect_match(out, "* []{.myrow}\n  - c\n", fixed = TRUE)
  expect_pd_ast_equal(parse_qmd(out, quiet = TRUE), pd)
})

test_that("a span with content in the row stays a cell", {
  pd = parse_qmd("::: {.list-table}\n- - A\n  - B\n- - [c]{.x}\n  - d\n:::\n", quiet = TRUE)
  row = pd@blocks[[1]]@bodies[[1]]@body_rows[[1]]
  expect_length(row@attr@classes, 0L)
  expect_s7_class(row@cells[[1]]@content[[1]]@content[[1]], pandoc_span)
})
