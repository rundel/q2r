# q2 d9d17e096 (#1358, fixing q2#1158; crossed in the v2.0.49 sync): a loose
# list-table row (cells separated by blank lines) reads with Para cells, and
# the writer now emits a blank line between that row's cells so they re-read
# as Para rather than Plain. Closing q2#1158 removed 15 quarto-web fixtures
# from QUARTO_WEB_SKIP.

src = "::: {.list-table}\n\n* * a\n  * b\n\n* * x\n\n  * ```\n    code\n    ```\n\n:::\n"

test_that("a loose row reads with paragraph cells", {
  pd = parse_qmd(src, quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  tbl = pd@blocks[[1]]
  expect_s7_class(tbl@head@rows[[1]]@cells[[1]]@content[[1]], pandoc_plain)
  row = tbl@bodies[[1]]@body_rows[[1]]
  expect_s7_class(row@cells[[1]]@content[[1]], pandoc_paragraph)
  expect_s7_class(row@cells[[2]]@content[[1]], pandoc_code_block)
})

test_that("a loose row is written with blank lines between its cells", {
  pd = parse_qmd(src, quiet = TRUE)
  out = to_qmd(pd)
  expect_match(out, "* - x\n\n  - ```", fixed = TRUE)
  expect_match(out, "* - a\n  - b\n", fixed = TRUE)
  expect_pd_ast_equal(parse_qmd(out, quiet = TRUE), pd)
})
