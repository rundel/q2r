# q2 d2b52effd (#1455, GH #1428, bd-vgbx67th, crossed in the v2.0.50 sync): a
# paragraph made only of explicit raw HTML inlines (`<hr />`{=html}) naming
# block-level elements is still lifted to a RawBlock, but the block now holds
# the raw content instead of the source spelling with backticks and `{=html}`.

lifted_text = function(src) {
  pd = parse_qmd(src, quiet = TRUE)
  expect_no_error_diagnostics(pd)
  blocks = pd@blocks@content
  expect_length(blocks, 1L)
  expect_s7_class(blocks[[1]], pandoc_raw_block)
  expect_identical(blocks[[1]]@format, "html")
  blocks[[1]]@text
}

test_that("an explicit raw html inline alone lifts to its content", {
  pd = parse_qmd("Text before.\n\n`<hr />`{=html}\n", quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  expect_s7_class(pd@blocks[[1]], pandoc_paragraph)
  expect_s7_class(pd@blocks[[2]], pandoc_raw_block)
  expect_identical(pd@blocks[[2]]@text, "<hr />")
})

test_that("adjacent and multi-line explicit raw inlines keep their layout", {
  expect_identical(lifted_text("`<ol id=\"toc\">`{=html}`</ol>`{=html}\n"), "<ol id=\"toc\"></ol>")
  expect_identical(lifted_text("`<p>`{=html}\n`</p>`{=html}\n"), "<p>\n</p>")
  expect_identical(lifted_text("<div>\n`<hr />`{=html}\n"), "<div>\n<hr />")
})

test_that("an explicit raw html inline in a block quote lifts to its content", {
  pd = parse_qmd("> `<div class=\"x\">`{=html}\n> `</div>`{=html}\n", quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  quote = pd@blocks[[1]]
  expect_s7_class(quote, pandoc_block_quote)
  expect_s7_class(quote@content[[1]], pandoc_raw_block)
  expect_identical(quote@content[[1]]@text, "<div class=\"x\">\n</div>")
})

test_that("the lifted block writes bare html and round-trips", {
  srcs = c(
    "Text before.\n\n`<hr />`{=html}\n",
    "`<p>`{=html}\n`</p>`{=html}\n",
    "> `<div class=\"x\">`{=html}\n> `</div>`{=html}\n"
  )
  purrr::walk(srcs, function(src) {
    pd = parse_qmd(src, quiet = TRUE)
    out = to_qmd(pd)
    expect_false(grepl("{=html}", out, fixed = TRUE))
    expect_false(grepl("`", out, fixed = TRUE))
    expect_pd_ast_equal(parse_qmd(out, quiet = TRUE), pd)
  })
  expect_identical(to_qmd(parse_qmd("`<p>`{=html}\n`</p>`{=html}\n", quiet = TRUE)), "<p>\n</p>\n")
})

test_that("an inline raw tag with prose and a plain code span are not lifted", {
  pd = parse_qmd("`<b>`{=html} text\n", quiet = TRUE)
  para = pd@blocks[[1]]
  expect_s7_class(para, pandoc_paragraph)
  expect_s7_class(para@content[[1]], pandoc_raw_inline)
  expect_identical(para@content[[1]]@text, "<b>")
  expect_identical(to_qmd(pd), "`<b>`{=html} text\n")

  pd = parse_qmd("`<hr />`\n", quiet = TRUE)
  expect_s7_class(pd@blocks[[1]], pandoc_paragraph)
  expect_s7_class(pd@blocks[[1]]@content[[1]], pandoc_code)
  expect_identical(pd@blocks[[1]]@content[[1]]@text, "<hr />")
})

test_that("the ts tree of an explicit raw inline paragraph is byte-identical", {
  src = "`<p>`{=html}\n`</p>`{=html}\n"
  ts = parse_qmd(src, ast = "ts", quiet = TRUE)
  out = to_qmd(ts)
  expect_identical(out, src)
  expect_ts_ast_equal(parse_qmd(out, ast = "ts", quiet = TRUE), ts)
})
