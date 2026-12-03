# q2 d3887df3d (#1313, crossed in the v2.0.49 sync) trims leading and trailing
# Space / SoftBreak from each citation prefix, as Pandoc's trimInlines does, so
# the space after `;` in `[@a; @b]` no longer starts `@b`'s prefix. The qmd
# writer puts one space back after a non-empty prefix; q2r's ast_text() for a
# cite does the same.

prefix_text = function(cit) purrr::map_chr(cit@prefix@content, function(i) class(i)[1])

test_that("citation prefixes are trimmed of surrounding space", {
  pd = parse_qmd("[see @a; also @b, 33]\n", quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  cite = pd@blocks[[1]]@content[[1]]
  expect_s7_class(cite, pandoc_cite)
  cits = cite@citations
  expect_length(cits, 2L)
  expect_identical(prefix_text(cits[[1]]), "q2r::pandoc_str")
  expect_identical(prefix_text(cits[[2]]), "q2r::pandoc_str")
  expect_identical(ast_text(cits[[1]]@prefix), "see")
  expect_identical(ast_text(cits[[2]]@prefix), "also")
  expect_identical(ast_text(cits[[2]]@suffix), ", 33")
})

test_that("the space after `;` does not become a prefix", {
  pd = parse_qmd("[@a; @b]\n", quiet = TRUE)
  cits = pd@blocks[[1]]@content[[1]]@citations
  expect_length(cits[[1]]@prefix@content, 0L)
  expect_length(cits[[2]]@prefix@content, 0L)
  expect_identical(ast_text(pd), "@a; @b")
})

test_that("ast_text restores the space after a non-empty prefix", {
  expect_identical(ast_text(parse_qmd("[see @ref; -@other]\n", quiet = TRUE)), "see @ref; -@other")
  expect_identical(ast_text(parse_qmd("[see @a; also @b, 33]\n", quiet = TRUE)), "see @a; also @b, 33")
})

test_that("an R-built prefix ending in a space is not doubled", {
  cit = pandoc_citation(id = "a", mode = "NormalCitation", prefix = as_inlines("see "))
  expect_identical(ast_text(pandoc_cite(citations = list(cit))), "see @a")
})

test_that("trimmed prefixes round-trip through the writer", {
  for (src in c("[see @a; also @b, 33]\n", "[@a; @b]\n", "[see -@a]\n")) {
    pd = parse_qmd(src, quiet = TRUE)
    expect_identical(to_qmd(pd), src)
    expect_pd_ast_equal(parse_qmd(to_qmd(pd), quiet = TRUE), pd)
  }
})
