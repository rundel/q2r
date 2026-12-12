# q2 8c7ef6043 (#1538, GH #1519, bd-f7fv29ky, crossed in the v2.0.52 sync): like pandoc, a
# backtick fence's `{...}` attribute block may contain backticks when only whitespace follows its
# closing brace, and a `}` inside a quoted value does not close it. The scanner used to reject any
# backtick in the info string, so the whole cell became a paragraph holding a code span.

ts_kinds = function(node) {
  c(node@kind, unlist(purrr::map(node@children@content, ts_kinds)))
}

src = "```{.python code-summary=\"How `x` is **made**\"}\ncode\n```\n"

test_that("a backtick inside a quoted fence attribute value gives a code block", {
  pd = parse_qmd(src, quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  expect_length(pd@blocks, 1L)
  cb = pd@blocks[[1]]
  expect_s7_class(cb, pandoc_code_block)
  expect_identical(cb@text, "code")
  expect_identical(cb@attr@classes, "python")
  expect_identical(cb@attr@attributes, c(`code-summary` = "How `x` is **made**"))

  kinds = ts_kinds(parse_qmd(src, ast = "ts", quiet = TRUE)@root)
  expect_true("pandoc_code_block" %in% kinds)
  expect_identical(sum(kinds == "key_value_value"), 1L)
  expect_false("pandoc_code_span" %in% kinds)
})

test_that("a quoted } with a backtick and trailing spaces still closes the block", {
  cb = parse_qmd("```{.x a=\"}`\"}  \ncode\n```\n", quiet = TRUE)@blocks[[1]]
  expect_s7_class(cb, pandoc_code_block)
  expect_identical(cb@attr@attributes, c(a = "}`"))
})

test_that("a backtick block followed by more text is still a paragraph", {
  for (s in c("```{.x a=\"`\"} `z`\ncode\n```\n", "```{.x a=\"`\"}y\ncode\n```\n")) {
    pd = parse_qmd(s, quiet = TRUE)
    expect_s7_class(pd@blocks[[1]], pandoc_paragraph)
    expect_s7_class(pd@blocks[[1]]@content[[1]], pandoc_code)
    expect_false("pandoc_code_block" %in% ts_kinds(parse_qmd(s, ast = "ts", quiet = TRUE)@root))
  }
})

test_that("the fence with a backtick attribute round-trips on both paths", {
  pd = parse_qmd(src, quiet = TRUE)
  out = to_qmd(pd)
  expect_identical(out, src)
  expect_pd_ast_equal(parse_qmd(out, quiet = TRUE), pd)

  cb = parse_qmd("```{.x a=\"}`\"}  \ncode\n```\n", quiet = TRUE)
  out = to_qmd(cb)
  expect_identical(out, "```{.x a=\"}`\"}\ncode\n```\n")
  expect_pd_ast_equal(parse_qmd(out, quiet = TRUE), cb)

  ts = parse_qmd(src, ast = "ts", quiet = TRUE)
  ts_out = to_qmd(ts)
  expect_identical(ts_out, src)
  expect_ts_ast_equal(parse_qmd(ts_out, ast = "ts", quiet = TRUE), ts)
})
