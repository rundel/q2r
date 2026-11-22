# Pins the two halves of the R <-> Rust pandoc bridge as structural inverses,
# independent of pampa's writer: the Rust S7 reader (r_to_pd_ast.rs, reading
# properties through S7's native API) and the R tagged-list importer
# (pandoc_from_list in from-rust.R). A desync between them would otherwise
# surface only indirectly through the slow writer-dependent quarto-web sweep.

expect_s7_rt_identical = function(pd) {
  rt = q2r:::pandoc_from_list(q2r:::pandoc_ast_list(pd))
  expect_identical(rt@meta, pd@meta)
  expect_identical(rt@blocks, pd@blocks)
}

test_that("the S7 reader and pandoc_from_list are inverses (rich doc)", {
  src = paste(
    "---", "title: Demo", "draft: false", "n: 3", "tags:", "  - a", "  - b",
    "---", "",
    "# Heading {#h .cls key=val}", "",
    "A paragraph with *emph*, **strong**, ~~strike~~, `code`, H~2~O, x^2^,",
    "[a link](u.html), and an ![image](i.png){#fig width=2}.", "",
    "> A block quote.", "",
    "- bullet one", "- bullet two", "",
    "1. ordered one", "2. ordered two", "",
    "```{r}", "#| label: chunk", "1 + 1", "```", "",
    "$$x^2$$", "",
    "::: {.note}", "Fenced div content.", ":::", "",
    "A footnote.[^1]", "", "[^1]: Note text.", "",
    sep = "\n"
  )
  pd = parse_qmd(src)
  expect_false(has_error_diagnostics(pd))
  expect_s7_rt_identical(pd)
})

test_that("the S7 reader and pandoc_from_list invert across quarto-web fixtures", {
  skip_if_no_quarto_web()
  for (rel in utils::head(quarto_web_files(), 40L)) {
    pd = parse_qmd(quarto_web_read(rel), quiet = TRUE)
    if (has_error_diagnostics(pd)) next
    expect_s7_rt_identical(pd)
  }
})

test_that("Figure caption short survives the converter round-trip", {
  fig = pandoc_figure(
    caption = pandoc_caption(short = as_inlines("Short"), long = as_blocks("Long")),
    content = pandoc_blocks(list(pandoc_plain(content = as_inlines("body"))))
  )
  doc = pandoc(blocks = pandoc_blocks(list(fig)))
  rt = q2r:::pandoc_from_list(q2r:::pandoc_ast_list(doc))@blocks@content[[1]]
  expect_equal(ast_text(rt@caption@short), "Short")
  expect_equal(ast_text(rt@caption@long), "Long")
})

test_that("mid-document metadata blocks round-trip with their payload", {
  src = "# A\n\ntext\n\n---\n_scope: lexical\nfoo: bar\n---\n\nmore\n"
  pd = parse_qmd(src, quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  mb = purrr::detect(pd@blocks@content, S7::S7_inherits, pandoc_block_metadata)
  expect_false(is.null(mb))
  expect_identical(mb@meta@kind, "map")
  expect_named(mb@meta@value, c("_scope", "foo"))
  expect_identical(to_qmd(pd), src)
})
