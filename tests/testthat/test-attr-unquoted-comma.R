# q2 b6b2e48cc (#1401, closes q2#1339; crossed in the v2.0.49 sync): an
# unquoted attribute value containing a comma (`widths=1,3`, as written in
# pandoc-ext/list-table's README) is error Q-2-62 instead of a bare uncoded
# "Parse error". The code desynchronizes, so the follow-on errors at later
# `:::` fences are dropped with a "not reported" hint.

test_that("an unquoted comma value is a single Q-2-62 error", {
  src = "::: {.list-table widths=1,3}\n- - A\n  - B\n:::\n\nText.\n\n::: {.note}\nLater div.\n:::\n"
  pd = parse_qmd(src, quiet = TRUE)
  expect_length(pd@diagnostics, 1L)
  d = pd@diagnostics[[1]]
  expect_identical(d@code, "Q-2-62")
  expect_identical(d@kind, "error")
  expect_identical(d@title, "Unquoted attribute value containing a comma")
  expect_match(d@problem$text, "widths=\"1,3\"", fixed = TRUE)
  expect_match(d@hints[length(d@hints)], "not reported", fixed = TRUE)
  expect_identical(d@location$start_row, 1L)
  expect_error(parse_qmd(src), class = "q2r_parse_error")
})

test_that("every attribute host reports Q-2-62", {
  srcs = c("A [x]{aligns=l,c} b\n", "## Heading {widths=1,3}\n", "![x](y.png){a=1,3}\n", "`x`{a=1,3}\n")
  for (src in srcs) {
    codes = purrr::map_chr(parse_qmd(src, quiet = TRUE)@diagnostics, function(d) d@code)
    expect_identical(codes, "Q-2-62")
  }
})

test_that("other rejected value characters keep the generic error", {
  d = parse_qmd("A [x]{a=l;c} b\n", quiet = TRUE)@diagnostics
  expect_length(d, 1L)
  expect_true(is.na(d[[1]]@code))
  expect_identical(d[[1]]@title, "Parse error")
})

test_that("a quoted comma value parses cleanly", {
  pd = parse_qmd("::: {.list-table widths=\"1,3\"}\n- - A\n  - B\n:::\n", quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  expect_s7_class(pd@blocks[[1]], pandoc_table)
})
