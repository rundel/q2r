# to_qmd(pandoc) hands the S7 object straight to Rust, which reads every
# property through S7's native `S7_get_prop`; these pin the behaviors that
# follow from that rather than from reading raw attributes.

para_doc = function(inline) {
  pandoc(blocks = pandoc_blocks(list(
    pandoc_paragraph(content = pandoc_inlines(list(inline)))
  )))
}

test_that("property getters on user subclasses are honored", {
  shout = S7::new_class("shout", parent = pandoc_str, properties = list(
    text = S7::new_property(S7::class_character, getter = function(self) "LOUD")
  ))
  expect_identical(to_qmd(para_doc(shout())), "LOUD\n")
})

test_that("an erroring getter surfaces as an R error naming the property", {
  boom = S7::new_class("boom", parent = pandoc_str, properties = list(
    text = S7::new_property(S7::class_character, getter = function(self) stop("kaboom"))
  ))
  expect_error(to_qmd(para_doc(boom())), "reading @text: kaboom", class = "to_qmd_error")
})

test_that("custom inlines and blocks are rejected with a clear message", {
  expect_error(
    to_qmd(para_doc(pandoc_custom_inline())),
    "pandoc_custom_inline is not yet supported by the QMD writer"
  )
  doc = pandoc(blocks = pandoc_blocks(list(pandoc_custom_block())))
  expect_error(to_qmd(doc), "pandoc_custom_block is not yet supported by the QMD writer")
})

test_that("the writer binding rejects non-pandoc input", {
  expect_match(q2r:::pampa_write_qmd_ast_impl(list(1))$error, "expected a <q2r::pandoc> object")
})
