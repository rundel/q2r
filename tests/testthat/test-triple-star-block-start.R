# q2 21d74afbe (#1550, GH #1547, bd-htm7qhfv, crossed in the v2.0.52 sync): `***` is Q-2-32 at
# the start of any block. The error corpus only claimed mid-line and the start of the document,
# so `***x***` opening a later block, a list item, or a block quote was an uncoded "Parse error".

q2_codes = function(src) {
  purrr::map_chr(parse_qmd(src, quiet = TRUE)@diagnostics, \(x) x@code)
}

test_that("*** opening a later paragraph is Q-2-32 at the stars", {
  d = parse_qmd("a\n\n***x***\n", quiet = TRUE)@diagnostics
  expect_length(d, 1L)
  expect_identical(d[[1]]@kind, "error")
  expect_identical(d[[1]]@code, "Q-2-32")
  expect_identical(d[[1]]@title, "Triple star emphasis disallowed")
  expect_match(d[[1]]@problem$text, "doesn't support `***`", fixed = TRUE)
  expect_identical(d[[1]]@location$start_row, 3L)
  expect_identical(d[[1]]@location$start_column, 1L)
})

test_that("*** at the start of a list item, block quote, or soft-broken line is Q-2-32", {
  expect_identical(q2_codes("- ***x***\n"), "Q-2-32")
  expect_identical(q2_codes("> ***x***\n"), "Q-2-32")
  expect_identical(q2_codes("a\n***x***\n"), "Q-2-32")
  expect_identical(q2_codes("::: d\n***x***\n:::\n"), "Q-2-32")
})

test_that("the contexts claimed before the fix keep Q-2-32", {
  expect_identical(q2_codes("***x***\n"), "Q-2-32")
  expect_identical(q2_codes("a ***x***\n"), "Q-2-32")
})

test_that("a thematic break and the *__ spelling are not errors", {
  expect_length(parse_qmd("a\n\n***\n\nb\n", quiet = TRUE)@diagnostics, 0L)
  expect_length(parse_qmd("a\n\n*__x__*\n", quiet = TRUE)@diagnostics, 0L)
})
