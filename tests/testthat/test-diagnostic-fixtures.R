# A catalog of one fixture per pampa reader diagnostic code, in
# tests/testthat/fixtures/diagnostics as <code>-<slug>.qmd. quarto-web parses almost clean (it
# triggers none of the codes added in the v2.0.52 sync, Q-2-63 / Q-2-64), so the sweeps never
# exercise these paths. Inputs come from pampa's error corpus (resources/error-corpus) and its
# programmatic emit sites. Q-2-24 (unclosed code span) is dormant upstream (bd-ilv8p) and has no
# fixture; Q-3-1 (writer IO error into an in-memory buffer) is unreachable.

fixture_dir = test_path("fixtures", "diagnostics")
fixture_files = list.files(fixture_dir, "[.]qmd$", full.names = TRUE)

fixture_code = function(path) {
  regmatches(basename(path), regexpr("^Q-[0-9]+-[0-9]+", basename(path)))
}

warning_fixtures = c(
  "Q-1-20-meta-markdown", "Q-2-9-html-to-raw", "Q-2-35-list-table-structure",
  "Q-2-54-orphan-caption-attr", "Q-2-61-list-table-span-content", "Q-2-64-empty-attr"
)

diag_codes = function(x) purrr::map_chr(x@diagnostics, \(d) d@code)

test_that("the catalog has a fixture for every reachable reader code", {
  expected = c(
    "Q-0-99", "Q-1-1", "Q-1-20",
    paste0("Q-2-", c(
      1, 2, 3, 5, 7, 9, 10, 11, 12, 13, 15, 16, 17, 18, 19, 20, 21, 22, 23, 25, 26, 27, 28, 29,
      31, 32, 33, 34, 35, 36, 37, 38, 39, 41, 50, 52, 53, 54, 55, 56, 59, 60, 61, 62, 63, 64
    ))
  )
  codes = purrr::map_chr(fixture_files, fixture_code)
  expect_setequal(unique(codes), expected)
  expect_true(all(tools::file_path_sans_ext(warning_fixtures) %in%
    tools::file_path_sans_ext(basename(fixture_files))))
})

purrr::walk(fixture_files, function(path) {
  stem = tools::file_path_sans_ext(basename(path))
  code = fixture_code(path)
  kind = if (stem %in% warning_fixtures) "warning" else "error"

  test_that(paste0(stem, " raises ", kind, " ", code), {
    pd = parse_qmd(path, quiet = TRUE)
    expect_gte(length(pd@diagnostics), 1L)
    d = pd@diagnostics[[1]]
    expect_identical(d@code, code)
    expect_identical(d@kind, kind)
    expect_true(nzchar(d@title))
    if (code == "Q-0-99") {
      expect_null(d@location$file)
    } else {
      expect_identical(basename(d@location$file), basename(path))
    }
    expect_match(format(d, color = FALSE), paste0("[", code, "]"), fixed = TRUE)
    expect_identical(has_error_diagnostics(pd), kind == "error")

    ts = parse_qmd(path, ast = "ts", quiet = TRUE)
    expect_identical(diag_codes(ts), diag_codes(pd))

    if (kind == "error") {
      expect_error(parse_qmd(path), d@title, fixed = TRUE)
    } else {
      expect_warning(parse_qmd(path), d@title, fixed = TRUE)
    }
  })
})

writer_error = function(x) tryCatch(to_qmd(x), to_qmd_error = identity)

test_that("to_qmd() surfaces Q-3-21 for a standalone caption block", {
  x = pandoc(blocks = pandoc_blocks(list(
    pandoc_caption_block(content = pandoc_inlines(list(pandoc_str("cap"))))
  )))
  cnd = writer_error(x)
  expect_s3_class(cnd, "to_qmd_error")
  codes = purrr::map_chr(cnd$diagnostics, \(d) d@code)
  expect_identical(codes, "Q-3-21")
  expect_identical(cnd$diagnostics[[1]]@kind, "error")
  expect_identical(cnd$diagnostics[[1]]@title, "Caption block not supported")
})

test_that("to_qmd() surfaces Q-3-40 for metadata that is not a map", {
  x = pandoc(
    meta = pandoc_meta_value(kind = "string", value = "x"),
    blocks = pandoc_blocks(list(pandoc_paragraph(content = pandoc_inlines(list(pandoc_str("a"))))))
  )
  cnd = writer_error(x)
  expect_s3_class(cnd, "to_qmd_error")
  codes = purrr::map_chr(cnd$diagnostics, \(d) d@code)
  expect_identical(codes, "Q-3-40")
  expect_identical(cnd$diagnostics[[1]]@title, "Invalid metadata structure")
})
