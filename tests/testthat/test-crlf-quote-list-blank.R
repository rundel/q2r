# q2 a453b07b9 (#1452, crossed in the v2.0.50 sync): in CRLF input a blank `>`
# line after a list inside a block quote no longer ends the quote. The scanner
# stepped over only the `\r`, leaving a `\n` that the next line's `>` marker
# failed to match, so CRLF and LF sources parsed differently.

ts_kinds = function(node) {
  c(node@kind, unlist(purrr::map(node@children@content, ts_kinds)))
}

src_lf = "> - a\n> - b\n> \n> q\n"
src_crlf = gsub("\n", "\r\n", src_lf, fixed = TRUE)

test_that("a CRLF blank quote line after a list keeps the quote open", {
  pd = parse_qmd(src_crlf, quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  expect_length(pd@blocks@content, 1L)
  quote = pd@blocks[[1]]
  expect_s7_class(quote, pandoc_block_quote)
  expect_length(quote@content, 2L)
  expect_s7_class(quote@content[[1]], pandoc_bullet_list)
  expect_s7_class(quote@content[[2]], pandoc_paragraph)
  expect_identical(ast_text(quote@content[[2]]), "q")
})

test_that("CRLF and LF sources give the same pandoc and ts structure", {
  expect_pd_ast_equal(parse_qmd(src_crlf, quiet = TRUE), parse_qmd(src_lf, quiet = TRUE))
  expect_identical(
    ts_kinds(parse_qmd(src_crlf, ast = "ts", quiet = TRUE)@root),
    ts_kinds(parse_qmd(src_lf, ast = "ts", quiet = TRUE)@root)
  )
})

test_that("the CRLF source round-trips on both paths", {
  pd = parse_qmd(src_crlf, quiet = TRUE)
  expect_pd_ast_equal(parse_qmd(to_qmd(pd), quiet = TRUE), pd)

  ts = parse_qmd(src_crlf, ast = "ts", quiet = TRUE)
  out = to_qmd(ts)
  expect_identical(out, src_crlf)
  expect_ts_ast_equal(parse_qmd(out, ast = "ts", quiet = TRUE), ts)
})

test_that("a CRLF blank line without the `>` marker still ends the quote", {
  pd = parse_qmd(gsub("\n", "\r\n", "> - a\n\nq\n", fixed = TRUE), quiet = TRUE)
  expect_length(pd@blocks@content, 2L)
  expect_s7_class(pd@blocks[[1]], pandoc_block_quote)
  expect_s7_class(pd@blocks[[2]], pandoc_paragraph)
})
