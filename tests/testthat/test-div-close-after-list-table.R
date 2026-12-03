# q2 37f692629 (#1333, crossed in the v2.0.49 sync): when a pipe table ends a
# list item inside a fenced div, the scanner now re-matches the open list item
# against the `:::` line, so the fence closes the div instead of being read as
# list-item content. The table-directly-in-a-div case (#206) already worked.

ts_kinds = function(node) {
  c(node@kind, unlist(purrr::map(node@children@content, ts_kinds)))
}

src_list = "::: {.note}\n- | c | d |\n  |---|---|\n  | e | f |\n:::\n\nafter\n"
src_direct = "::: {.note}\n| c | d |\n|---|---|\n| e | f |\n:::\n\nafter\n"

test_that("`:::` after a table ending a list item closes the div", {
  pd = parse_qmd(src_list, quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  expect_length(pd@blocks@content, 2L)
  div = pd@blocks[[1]]
  expect_s7_class(div, pandoc_div)
  expect_identical(div@attr@classes, "note")
  expect_s7_class(div@content[[1]], pandoc_bullet_list)
  expect_s7_class(div@content[[1]]@content[[1]][[1]], pandoc_table)
  expect_s7_class(pd@blocks[[2]], pandoc_paragraph)
  expect_identical(ast_text(pd@blocks[[2]]), "after")
})

test_that("the list-item case round-trips on both ASTs", {
  pd = parse_qmd(src_list, quiet = TRUE)
  expect_pd_ast_equal(parse_qmd(to_qmd(pd), quiet = TRUE), pd)

  ts = parse_qmd(src_list, ast = "ts", quiet = TRUE)
  expect_false("ERROR" %in% ts_kinds(ts@root))
  expect_identical(to_qmd(ts), src_list)
  expect_ts_ast_equal(parse_qmd(to_qmd(ts), ast = "ts", quiet = TRUE), ts)
})

test_that("a table directly in a div still closes it", {
  pd = parse_qmd(src_direct, quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  expect_length(pd@blocks@content, 2L)
  expect_s7_class(pd@blocks[[1]]@content[[1]], pandoc_table)
  expect_pd_ast_equal(parse_qmd(to_qmd(pd), quiet = TRUE), pd)
})
