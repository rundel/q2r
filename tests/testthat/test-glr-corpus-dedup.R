# q2 a0bd9e56f (#1378, closes q2#230; crossed in the v2.0.49 sync): when an
# earlier error forks the GLR parse and two versions fail at the same position,
# the version whose state matches the error corpus wins, so an unclosed `*`
# after an attribute-order error is Q-2-12 instead of a generic "Parse error".

test_that("an unclosed star after an attribute-order error is Q-2-12", {
  src = "# Heading {key=val .class}\n\nSecond *bad paragraph.\n"
  pd = parse_qmd(src, quiet = TRUE)
  codes = purrr::map_chr(pd@diagnostics, function(d) d@code)
  expect_identical(codes, c("Q-2-3", "Q-2-12"))
  expect_identical(pd@diagnostics[[2]]@title, "Unclosed Star Emphasis")
  expect_identical(pd@diagnostics[[2]]@location$start_row, 3L)
})

test_that("an unclosed star on its own is still Q-2-12", {
  codes = purrr::map_chr(parse_qmd("Second *bad paragraph.\n", quiet = TRUE)@diagnostics, function(d) d@code)
  expect_identical(codes, "Q-2-12")
})
