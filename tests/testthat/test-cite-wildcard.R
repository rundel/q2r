# q2 8477595d6 (bd-ae2i9ei1, crossed in the v2.0.49 sync) lets a citation key
# start with `*`, as Pandoc's simpleCiteIdentifier does: `@*` is the
# cite-everything key for nocite and `@*foo` is the key `*foo`. tree-sitter-qmd
# widened the citation_id_* regexes; no node kind changed.

ts_kinds = function(node) {
  c(node@kind, unlist(purrr::map(node@children@content, ts_kinds)))
}

test_that("`@*` and `@*foo` parse as citations", {
  pd = parse_qmd("@* and [-@*] and @*foo\n", quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  cites = select_nodes(pd, is(pandoc_cite))
  expect_length(cites, 3L)
  cits = purrr::map(cites, function(x) x@citations[[1]])
  expect_identical(purrr::map_chr(cits, function(x) x@id), c("*", "*", "*foo"))
  expect_identical(
    purrr::map_chr(cits, function(x) x@mode),
    c("AuthorInText", "SuppressAuthor", "AuthorInText")
  )
})

test_that("wildcard citations round-trip on both ASTs", {
  src = "@* and [-@*] and @*foo\n"
  pd = parse_qmd(src, quiet = TRUE)
  expect_identical(to_qmd(pd), src)
  expect_pd_ast_equal(parse_qmd(to_qmd(pd), quiet = TRUE), pd)

  ts = parse_qmd(src, ast = "ts", quiet = TRUE)
  kinds = ts_kinds(ts@root)
  expect_false("ERROR" %in% kinds)
  expect_identical(sum(kinds == "citation_id_author_in_text"), 2L)
  expect_identical(sum(kinds == "citation_id_suppress_author"), 1L)
  expect_identical(to_qmd(ts), src)
  expect_ts_ast_equal(parse_qmd(to_qmd(ts), ast = "ts", quiet = TRUE), ts)
})

test_that("a `*` after a key is still not part of it", {
  pd = parse_qmd("@foo* x\n", quiet = TRUE)
  cite = select_first(pd, is(pandoc_cite))
  expect_identical(cite@citations[[1]]@id, "foo")
})
