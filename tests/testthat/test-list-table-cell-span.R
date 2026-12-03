# q2 514008b38 (#1338, crossed in the v2.0.49 sync): a list-table cell that
# starts with a non-empty span carrying colspan/rowspan (`[text]{colspan=2}`)
# keeps those attributes on the span, so pampa now warns Q-2-61 and suggests
# the empty-span spelling (`[]{colspan=2} text`) that does merge cells.

test_that("a non-empty colspan span in a list-table cell warns Q-2-61", {
  for (key in c("colspan", "rowspan")) {
    src = paste0("::: {.list-table}\n- - [Merged]{", key, "=2}\n- - a\n  - b\n:::\n")
    pd = parse_qmd(src, quiet = TRUE)
    expect_length(pd@diagnostics, 1L)
    d = pd@diagnostics[[1]]
    expect_identical(d@code, "Q-2-61")
    expect_identical(d@kind, "warning")
    expect_identical(d@title, "List-table cell span is not empty")
    expect_identical(d@hints, paste0("Put the attributes on an empty span at the start of the cell: `[]{", key, "=2} Merged`?"))
    expect_false(has_error_diagnostics(pd))
    expect_s7_class(pd@blocks[[1]], pandoc_table)
    expect_warning(parse_qmd(src), "Q-2-61")
  }
})

test_that("the empty-span spelling merges cells without a warning", {
  src = "::: {.list-table}\n- - []{colspan=2} Merged\n- - a\n  - b\n:::\n"
  pd = parse_qmd(src, quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
  cell = pd@blocks[[1]]@head@rows[[1]]@cells[[1]]
  expect_identical(cell@col_span, 2L)
  expect_identical(ast_text(cell), "Merged")
  expect_pd_ast_equal(parse_qmd(to_qmd(pd), quiet = TRUE), pd)
})

test_that("a non-empty span without span attributes does not warn", {
  pd = parse_qmd("::: {.list-table}\n- - [x]{data-x=2}\n- - a\n  - b\n:::\n", quiet = TRUE)
  expect_length(pd@diagnostics, 0L)
})
