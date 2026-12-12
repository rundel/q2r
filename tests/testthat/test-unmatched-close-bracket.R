# q2 49b1e9fa9 (#1551, refs GH #1549, bd-d8ch2ewl, crossed in the v2.0.52 sync): a `]` with no
# matching `[` used to be an uncoded "Parse error". It is now Q-2-63 "Unmatched Closing Bracket",
# pointing at the bracket, with a hint for the `\[value]` spelling.

test_that("a stray ] in a paragraph is Q-2-63 at the bracket", {
  pd = parse_qmd("It shows a] then.\n", quiet = TRUE)
  expect_true(has_error_diagnostics(pd))
  expect_length(pd@diagnostics, 1L)
  d = pd@diagnostics[[1]]
  expect_identical(d@kind, "error")
  expect_identical(d@code, "Q-2-63")
  expect_identical(d@title, "Unmatched Closing Bracket")
  expect_match(d@problem$text, "escape it as '\\]'", fixed = TRUE)
  expect_match(d@hints, "Escape both: '\\[value\\]'", fixed = TRUE)
  expect_identical(d@location$start_column, 11L)
  expect_identical(d@location$end_column, 12L)

  expect_error(parse_qmd("It shows a] then.\n"), "Unmatched Closing Bracket")
})

test_that("Q-2-63 covers a block-start ] and a half-escaped pair", {
  d = parse_qmd("] then.\n", quiet = TRUE)@diagnostics
  expect_identical(purrr::map_chr(d, \(x) x@code), "Q-2-63")
  expect_identical(d[[1]]@location$start_column, 1L)

  d = parse_qmd("n is \\[value] here.\n", quiet = TRUE)@diagnostics
  expect_identical(purrr::map_chr(d, \(x) x@code), "Q-2-63")
  expect_identical(d[[1]]@location$start_column, 13L)

  d = parse_qmd("It shows a] then.\n", ast = "ts", quiet = TRUE)@diagnostics
  expect_identical(purrr::map_chr(d, \(x) x@code), "Q-2-63")
})

test_that("matched and escaped brackets stay clean", {
  expect_length(parse_qmd("[a] b\n", quiet = TRUE)@diagnostics, 0L)
  expect_length(parse_qmd("n is \\[value\\] here.\n", quiet = TRUE)@diagnostics, 0L)
  expect_length(parse_qmd("It shows a\\] then.\n", quiet = TRUE)@diagnostics, 0L)
})
