# q2 547e1e9ca (crossed in the v2.0.49 sync): the qmd writer percent-encodes
# link and image targets with escape_uri (whitespace and `<>|"{}[]^``), so a
# target holding a space is written in a form that re-parses. The reader keeps
# bare destinations verbatim, so targets holding a shortcode or a backtick do
# not survive the write; that is pinned below as a known failure.

test_that("a target with a space is written percent-encoded", {
  src = "[a](<my file.png>) ![](<b c.png>)\n"
  pd = parse_qmd(src, quiet = TRUE)
  expect_identical(pd@blocks[[1]]@content[[1]]@url, "my%20file.png")
  out = to_qmd(pd)
  expect_identical(out, "[a](my%20file.png) ![](b%20c.png)\n")
  expect_pd_ast_equal(parse_qmd(out, quiet = TRUE), pd)
})

test_that("an R-built target with a space is encoded by the writer", {
  link = pandoc_link(content = as_inlines("a"), url = "my file.png")
  doc = pandoc(blocks = pandoc_blocks(list(pandoc_paragraph(as_inlines(list(link))))))
  out = to_qmd(doc)
  expect_identical(out, "[a](my%20file.png)\n")
  expect_identical(parse_qmd(out, quiet = TRUE)@blocks[[1]]@content[[1]]@url, "my%20file.png")
})

test_that("plain targets are written unchanged", {
  src = "[b](plain/path.html?q=1&r=%22x%22#frag)\n"
  pd = parse_qmd(src, quiet = TRUE)
  expect_identical(to_qmd(pd), src)
})

test_that("a shortcode in a link target survives the writer", {
  skip("Known failure: q2#1458 (the writer percent-encodes the `{{< ... >}}` the reader keeps verbatim; see notes/done/GH#1458-writer-escape-uri-shortcode.md)")
  src = "[a](https://{{< meta site >}}/x)\n"
  pd = parse_qmd(src, quiet = TRUE)
  expect_identical(to_qmd(pd), src)
})
