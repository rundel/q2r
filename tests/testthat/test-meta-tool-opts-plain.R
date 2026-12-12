# q2 258a0ef7e (bd-hcyzeuc2, crossed in the v2.0.51 sync): option lists for external tools
# (`latex-makeindex`, `latex-makeindex-opts`, `latex-tlmgr-opts`, `pdf-engine-opts`,
# `pdf-engine-opt`, top level and under `format.*`) are read as plain strings, so smart
# typography no longer turns `--debug` into an en dash. Prose keys such as `title` still parse
# as markdown inlines.

src = paste0(
  "---\n",
  "latex-makeindex: texindy\n",
  "latex-makeindex-opts: [\"--debug\", \"markup\"]\n",
  "pdf-engine-opt: \"--output-directory\"\n",
  "format:\n  pdf:\n    latex-tlmgr-opts: [\"--usermode\"]\n",
  "title: \"A -- B\"\n",
  "---\n\nx\n"
)

test_that("external tool options are plain strings with literal dashes", {
  meta = parse_qmd(src, quiet = TRUE)@meta@value
  expect_identical(meta[["latex-makeindex"]]@kind, "string")
  expect_identical(meta[["latex-makeindex"]]@value, "texindy")
  opts = meta[["latex-makeindex-opts"]]
  expect_identical(opts@kind, "list")
  expect_identical(purrr::map_chr(opts@value, \(v) v@kind), c("string", "string"))
  expect_identical(purrr::map_chr(opts@value, \(v) v@value), c("--debug", "markup"))
  expect_identical(meta[["pdf-engine-opt"]]@kind, "string")
  expect_identical(meta[["pdf-engine-opt"]]@value, "--output-directory")
  tlmgr = meta[["format"]]@value[["pdf"]]@value[["latex-tlmgr-opts"]]
  expect_identical(tlmgr@value[[1]]@kind, "string")
  expect_identical(tlmgr@value[[1]]@value, "--usermode")
})

test_that("prose keys still get smart typography", {
  title = parse_qmd(src, quiet = TRUE)@meta@value[["title"]]
  expect_identical(title@kind, "inlines")
  expect_identical(ast_text(title@value), "A – B")
})

test_that("the metadata round-trips", {
  pd = parse_qmd(src, quiet = TRUE)
  expect_pd_ast_equal(parse_qmd(to_qmd(pd), quiet = TRUE), pd)
})
