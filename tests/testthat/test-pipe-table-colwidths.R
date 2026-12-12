# q2 733e63f82 (crossed in the v2.0.51 sync): the reader applies pandoc's pipe-table width rule.
# When any header, delimiter, or body line is longer than 72 characters, each column's width is
# its delimiter cell's length over the delimiter row's total; otherwise widths stay default (NULL).

col_widths = function(src) {
  pd = parse_qmd(src, quiet = TRUE)
  purrr::map(pd@blocks[[1]]@colspec, \(c) c@width)
}

pipe_row_table = function(n) {
  paste0("| a | b |\n|--|---|\n| 1 | ", strrep("2", n - 8), " |\n")
}

test_that("a short pipe table keeps default widths", {
  expect_identical(col_widths("| a | b |\n|:--|--:|\n| 1 | 2 |\n"), list(NULL, NULL))
})

test_that("a long body row sets widths from the delimiter cells", {
  src = paste0("| a | b |\n|:--|-----------:|\n| 1 | ", strrep("2", 80), " |\n")
  expect_equal(col_widths(src), list(0.2, 0.8))
})

test_that("whitespace inside delimiter cells counts toward the width", {
  src = paste0("| a | b |\n| :--- | ---: |\n| 1 | ", strrep("2", 80), " |\n")
  expect_equal(col_widths(src), list(0.5, 0.5))
})

test_that("the line-length threshold is 72 characters", {
  expect_identical(col_widths(pipe_row_table(72)), list(NULL, NULL))
  expect_equal(col_widths(pipe_row_table(73)), list(2 / 5, 3 / 5))
})

test_that("a short table round-trips with default widths", {
  pd = parse_qmd("| a | b |\n|:--|--:|\n| 1 | 2 |\n", quiet = TRUE)
  expect_pd_ast_equal(parse_qmd(to_qmd(pd), quiet = TRUE), pd)
})

test_that("a long table's widths survive the writer round trip", {
  skip("Known failure: q2#TBD-pipe-table-colwidths-writer (writer sizes pipe-table delimiters to content, not colspec widths)")
  src = paste0("| a | b |\n|:--|-----------:|\n| 1 | ", strrep("2", 80), " |\n")
  pd = parse_qmd(src, quiet = TRUE)
  expect_pd_ast_equal(parse_qmd(to_qmd(pd), quiet = TRUE), pd)
})

test_that("the ts tree of a long pipe table round-trips byte for byte", {
  src = paste0("| a | b |\n|:--|-----------:|\n| 1 | ", strrep("2", 80), " |\n")
  ts = parse_qmd(src, ast = "ts", quiet = TRUE)
  out = to_qmd(ts)
  expect_identical(out, src)
  expect_ts_ast_equal(parse_qmd(out, ast = "ts", quiet = TRUE), ts)
})
