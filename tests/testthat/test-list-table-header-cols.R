# q2 e7ffaccad (#1335, crossed in the v2.0.49 sync): a list-table's
# `header-cols` (default 0) becomes the body's rowhead_columns, as in
# pandoc-ext/list-table, and the writer emits it back as `header-cols`. A pipe
# table cannot express row heads, so such a table is always written as a
# list-table.

src = "::: {.list-table header-cols=\"1\"}\n- - A\n  - B\n- - c\n  - d\n:::\n"

test_that("header-cols sets the body's row_head_columns", {
  pd = parse_qmd(src, quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  tbl = pd@blocks[[1]]
  expect_s7_class(tbl, pandoc_table)
  expect_identical(tbl@bodies[[1]]@row_head_columns, 1L)
  expect_false("header-cols" %in% names(tbl@attr@attributes))
})

test_that("row head columns are written as a list-table header-cols", {
  pd = parse_qmd(src, quiet = TRUE)
  out = to_qmd(pd)
  expect_match(out, "::: {.list-table header-cols=\"1\"}", fixed = TRUE)
  expect_pd_ast_equal(parse_qmd(out, quiet = TRUE), pd)
})

test_that("a list-table without header-cols has no row heads and writes as a pipe table", {
  pd = parse_qmd("::: {.list-table}\n- - A\n  - B\n- - c\n  - d\n:::\n", quiet = TRUE)
  expect_identical(pd@blocks[[1]]@bodies[[1]]@row_head_columns, 0L)
  expect_match(to_qmd(pd), "^\\| A")
})
