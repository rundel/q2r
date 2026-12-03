# q2 29c0bf082 (#1403, crossed in the v2.0.49 sync) rewords Q-2-29: the title
# is now "Footnote Definition Has No Content On Its Line" and the messages no
# longer say "indented" when the label stands alone or the body sits on the
# next line unindented.

test_that("a footnote label with its text on the next line is the reworded Q-2-29", {
  for (body in c("[^1]:\nText.\n", "[^1]:\n")) {
    pd = parse_qmd(paste0("Some text[^1].\n\n", body), quiet = TRUE)
    expect_length(pd@diagnostics, 1L)
    d = pd@diagnostics[[1]]
    expect_identical(d@code, "Q-2-29")
    expect_identical(d@kind, "error")
    expect_identical(d@title, "Footnote Definition Has No Content On Its Line")
    expect_match(d@problem$text, "must start on the same line as its label", fixed = TRUE)
    expect_no_match(format(d, color = FALSE), "indented", fixed = TRUE)
  }
})

test_that("a footnote with text on the label line is fine", {
  pd = parse_qmd("Some text[^1].\n\n[^1]: Text.\n", quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  expect_pd_ast_equal(parse_qmd(to_qmd(pd), quiet = TRUE), pd)
})
