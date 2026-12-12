# q2 e9439991d (#1552, GH #1542, bd-245wko5r, crossed in the v2.0.52 sync): an empty `{}` in
# running text that no element takes now raises the warning Q-2-64. It used to be dropped by the
# writers with no diagnostic. The AST is unchanged: the `{}` is still an AttrInline.

q2_64 = function(src) {
  d = parse_qmd(src, quiet = TRUE)@diagnostics
  purrr::keep(d, \(x) identical(x@code, "Q-2-64"))
}

test_that("an unattached {} in a paragraph warns with Q-2-64", {
  src = "An empty dict {} is the default.\n"
  pd = parse_qmd(src, quiet = TRUE)
  expect_length(pd@diagnostics, 1L)
  d = pd@diagnostics[[1]]
  expect_identical(d@kind, "warning")
  expect_identical(d@code, "Q-2-64")
  expect_identical(d@title, "Empty attribute attached to nothing")
  expect_match(d@problem$text, "removed from the output", fixed = TRUE)
  expect_match(d@hints, "escape them as `\\{\\}`", fixed = TRUE)
  expect_identical(d@location$start_row, 1L)
  expect_identical(d@location$start_column, 15L)
  expect_false(has_error_diagnostics(pd))

  inl = pd@blocks[[1]]@content
  expect_s7_class(inl[[7]], pandoc_attr_inline)

  expect_warning(parse_qmd(src), "Empty attribute attached to nothing")
})

test_that("the warning fires inside emphasis, mid-heading, and in a pipe-table cell", {
  expect_length(q2_64("*a {} b*\n"), 1L)
  expect_length(q2_64("# H {} x\n"), 1L)
  d = q2_64("| a |\n|---|\n| b {} c |\n")
  expect_length(d, 1L)
  expect_identical(d[[1]]@location$start_row, 3L)
})

test_that("an empty {} that attaches to something does not warn", {
  expect_length(parse_qmd("$x$ {}\n", quiet = TRUE)@diagnostics, 0L)
  expect_length(parse_qmd("$x${}\n", quiet = TRUE)@diagnostics, 0L)
  expect_length(parse_qmd("# H {}\n", quiet = TRUE)@diagnostics, 0L)
  expect_length(parse_qmd("[a]{}\n", quiet = TRUE)@diagnostics, 0L)
  expect_length(parse_qmd("An escaped \\{\\} pair.\n", quiet = TRUE)@diagnostics, 0L)
})

test_that("the paragraph with an unattached {} round-trips", {
  src = "An empty dict {} is the default.\n"
  pd = parse_qmd(src, quiet = TRUE)
  out = to_qmd(pd)
  expect_identical(out, src)
  expect_pd_ast_equal(parse_qmd(out, quiet = TRUE), pd)

  ts = parse_qmd(src, ast = "ts", quiet = TRUE)
  ts_out = to_qmd(ts)
  expect_identical(ts_out, src)
  expect_ts_ast_equal(parse_qmd(ts_out, ast = "ts", quiet = TRUE), ts)
})
