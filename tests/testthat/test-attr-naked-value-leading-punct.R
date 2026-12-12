# q2 b5b2dc1e5 (#1489, GH #1462, crossed in the v2.0.51 sync): an unquoted attribute value may
# start with `-`, `.` or `_`, as in pandoc (`k=-1`, `k=.5`). The scanner used to route those
# characters to list markers or thematic breaks, so the attribute block failed to parse.

ts_kinds = function(node) {
  c(node@kind, unlist(purrr::map(node@children@content, ts_kinds)))
}

src = "[x]{k=-1 j=.5 m=_y}\n"

test_that("naked values with a leading -, . or _ parse as key-value attributes", {
  pd = parse_qmd(src, quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  span = pd@blocks[[1]]@content[[1]]
  expect_s7_class(span, pandoc_span)
  expect_identical(span@attr@attributes, c(k = "-1", j = ".5", m = "_y"))
})

test_that("the ts tree has one key_value_specifier per pair", {
  ts = parse_qmd(src, ast = "ts", quiet = TRUE)
  kinds = ts_kinds(ts@root)
  expect_identical(sum(kinds == "key_value_specifier"), 3L)
  expect_identical(sum(kinds == "key_value_value"), 3L)
  expect_false("ERROR" %in% kinds)
})

test_that("the writer quotes the values and both paths round-trip", {
  pd = parse_qmd(src, quiet = TRUE)
  out = to_qmd(pd)
  expect_identical(out, "[x]{k=\"-1\" j=\".5\" m=\"_y\"}\n")
  expect_pd_ast_equal(parse_qmd(out, quiet = TRUE), pd)

  ts = parse_qmd(src, ast = "ts", quiet = TRUE)
  ts_out = to_qmd(ts)
  expect_identical(ts_out, src)
  expect_ts_ast_equal(parse_qmd(ts_out, ast = "ts", quiet = TRUE), ts)
})

test_that("a leading - on a code block attribute value parses too", {
  pd = parse_qmd("```{.r k=-1}\nx\n```\n", quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  expect_identical(pd@blocks[[1]]@attr@attributes, c(k = "-1"))
})
