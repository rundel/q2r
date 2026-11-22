use crate::pd_enums::{
    alignment_from_str, citation_mode_from_str, list_number_delim_from_str,
    list_number_style_from_str, math_type_from_str, quote_type_from_str,
};
use crate::s7::{class_label, prop, q2r_class};
use extendr_api::Result as ERResult;
use extendr_api::prelude::*;
use hashlink::LinkedHashMap;
use pampa::pandoc::attr::{AttrSourceInfo, TargetSourceInfo, empty_attr};
use pampa::pandoc::block::{
    BlockQuote, BulletList, CaptionBlock, CodeBlock, DefinitionList, Div, Figure, Header,
    HorizontalRule, LineBlock, MetaBlock, NoteDefinitionFencedBlock, NoteDefinitionPara,
    OrderedList, Paragraph, Plain, RawBlock,
};
use pampa::pandoc::caption::Caption;
use pampa::pandoc::inline::{
    Citation, Cite, Code, Delete, EditComment, Emph, Highlight, Image, InlineAttr, Insert,
    LineBreak, Link, Math, Note, NoteReference, Quoted, RawInline, SmallCaps, SoftBreak, Space,
    Span, Str, Strikeout, Strong, Subscript, Superscript, Underline,
};
use pampa::pandoc::list::ListAttributes;
use pampa::pandoc::table::{Cell, ColSpec, ColWidth, Row, Table, TableBody, TableFoot, TableHead};
use pampa::pandoc::{
    Attr, Block, ConfigMapEntry, ConfigValue, ConfigValueKind, Inline, MergeOp, Pandoc, Shortcode,
    ShortcodeArg,
};
use quarto_source_map::{FileId, SourceInfo};
use std::collections::HashMap;

fn default_si() -> SourceInfo {
    SourceInfo::original(FileId(0), 0, 0)
}

fn empty_caption() -> Caption {
    Caption {
        short: None,
        long: None,
        source_info: default_si(),
    }
}

fn opt_str(r: &Robj) -> Option<String> {
    if r.is_null() {
        return None;
    }
    if let Ok(s) = <&str>::try_from(r) {
        return Some(s.to_string());
    }
    if let Ok(sv) = <Vec<String>>::try_from(r) {
        if sv.len() == 1 {
            return Some(sv.into_iter().next().unwrap());
        }
    }
    None
}

fn opt_i32(r: &Robj) -> Option<i32> {
    if r.is_null() {
        return None;
    }
    if let Ok(v) = i32::try_from(r) {
        return Some(v);
    }
    if let Ok(v) = <Vec<i32>>::try_from(r) {
        if v.len() == 1 {
            return Some(v[0]);
        }
    }
    if let Ok(v) = f64::try_from(r) {
        return Some(v as i32);
    }
    None
}

fn opt_bool(r: &Robj) -> Option<bool> {
    if r.is_null() {
        return None;
    }
    if let Ok(v) = bool::try_from(r) {
        return Some(v);
    }
    if let Some(slice) = r.as_logical_slice() {
        if slice.len() == 1 {
            return Some(slice[0].to_bool());
        }
    }
    None
}

fn opt_f64(r: &Robj) -> Option<f64> {
    if r.is_null() {
        return None;
    }
    if let Ok(v) = f64::try_from(r) {
        return Some(v);
    }
    if let Ok(v) = <Vec<f64>>::try_from(r) {
        if v.len() == 1 {
            return Some(v[0]);
        }
    }
    None
}

fn str_vec(r: &Robj) -> Vec<String> {
    if r.is_null() {
        return Vec::new();
    }
    if let Ok(v) = <Vec<String>>::try_from(r) {
        return v;
    }
    if let Ok(s) = <&str>::try_from(r) {
        return vec![s.to_string()];
    }
    Vec::new()
}

fn list_items(r: &Robj) -> ERResult<Vec<Robj>> {
    if r.is_null() {
        return Ok(Vec::new());
    }
    let lst = List::try_from(r.clone())
        .map_err(|_| Error::Other(format!("expected a list, got <{}>", class_label(r))))?;
    Ok(lst.values().collect())
}

// Plain-list access, used only for the shortcode-argument records, which are
// stored as ordinary R lists rather than S7 objects.

fn field(list: &List, name: &str) -> Option<Robj> {
    list.iter().find(|(nm, _)| *nm == name).map(|(_, v)| v)
}

fn as_list(r: &Robj) -> ERResult<List> {
    List::try_from(r.clone()).map_err(|_| Error::Other("expected a list".into()))
}

// S7 property access. Every read goes through `S7_get_prop`, so the values
// seen here are exactly what `x@name` returns in R.

fn node_err(obj: &Robj, name: &str, what: &str) -> Error {
    Error::Other(format!("<{}>@{} {}", class_label(obj), name, what))
}

fn p_str(obj: &Robj, name: &'static str) -> ERResult<String> {
    opt_str(&prop(obj, name)?).ok_or_else(|| node_err(obj, name, "is not a single string"))
}

fn p_str_or_empty(obj: &Robj, name: &'static str) -> ERResult<String> {
    Ok(opt_str(&prop(obj, name)?).unwrap_or_default())
}

fn p_i32(obj: &Robj, name: &'static str) -> ERResult<i32> {
    opt_i32(&prop(obj, name)?).ok_or_else(|| node_err(obj, name, "is not a single integer"))
}

fn p_i32_or(obj: &Robj, name: &'static str, default: i32) -> ERResult<i32> {
    Ok(opt_i32(&prop(obj, name)?).unwrap_or(default))
}

fn p_items(obj: &Robj, name: &'static str) -> ERResult<Vec<Robj>> {
    list_items(&prop(obj, name)?)
}

fn inlines_from_wrapper(w: &Robj) -> ERResult<Vec<Inline>> {
    if w.is_null() {
        return Ok(Vec::new());
    }
    p_items(w, "content")?.iter().map(inline_from_s7).collect()
}

fn blocks_from_wrapper(w: &Robj) -> ERResult<Vec<Block>> {
    if w.is_null() {
        return Ok(Vec::new());
    }
    p_items(w, "content")?.iter().map(block_from_s7).collect()
}

fn p_inlines(obj: &Robj, name: &'static str) -> ERResult<Vec<Inline>> {
    inlines_from_wrapper(&prop(obj, name)?)
}

fn p_blocks(obj: &Robj, name: &'static str) -> ERResult<Vec<Block>> {
    blocks_from_wrapper(&prop(obj, name)?)
}

fn attr_from_s7(a: &Robj) -> ERResult<Attr> {
    if a.is_null() {
        return Ok(empty_attr());
    }
    let id = p_str_or_empty(a, "id")?;
    let classes = str_vec(&prop(a, "classes")?);
    let kv = prop(a, "attributes")?;
    let keys: Vec<String> = kv
        .names()
        .map(|n| n.map(str::to_string).collect())
        .unwrap_or_default();
    let values = str_vec(&kv);
    let mut map: LinkedHashMap<String, String> = LinkedHashMap::new();
    for (k, v) in keys.into_iter().zip(values) {
        map.insert(k, v);
    }
    Ok((id, classes, map).into())
}

fn p_attr(obj: &Robj) -> ERResult<Attr> {
    attr_from_s7(&prop(obj, "attr")?)
}

fn caption_from_s7(c: &Robj) -> ERResult<Caption> {
    if c.is_null() {
        return Ok(empty_caption());
    }
    let short_r = prop(c, "short")?;
    let short = if short_r.is_null() {
        None
    } else {
        Some(inlines_from_wrapper(&short_r)?)
    };
    let long_blocks = p_blocks(c, "long")?;
    let long = if long_blocks.is_empty() {
        None
    } else {
        Some(long_blocks)
    };
    Ok(Caption {
        short,
        long,
        source_info: default_si(),
    })
}

fn colspec_from_s7(c: &Robj) -> ERResult<ColSpec> {
    let alignment = alignment_from_str(&p_str_or_empty(c, "alignment")?);
    let width = match opt_f64(&prop(c, "width")?) {
        Some(v) => ColWidth::Percentage(v),
        None => ColWidth::Default,
    };
    Ok((alignment, width))
}

fn cell_from_s7(c: &Robj) -> ERResult<Cell> {
    Ok(Cell {
        attr: p_attr(c)?,
        alignment: alignment_from_str(&p_str_or_empty(c, "alignment")?),
        row_span: p_i32_or(c, "row_span", 1)? as usize,
        col_span: p_i32_or(c, "col_span", 1)? as usize,
        content: p_blocks(c, "content")?,
        source_info: default_si(),
        attr_source: AttrSourceInfo::empty(),
    })
}

fn row_from_s7(r: &Robj) -> ERResult<Row> {
    Ok(Row {
        attr: p_attr(r)?,
        cells: p_items(r, "cells")?
            .iter()
            .map(cell_from_s7)
            .collect::<ERResult<_>>()?,
        source_info: default_si(),
        attr_source: AttrSourceInfo::empty(),
    })
}

fn p_rows(obj: &Robj, name: &'static str) -> ERResult<Vec<Row>> {
    p_items(obj, name)?.iter().map(row_from_s7).collect()
}

fn table_head_from_s7(h: &Robj) -> ERResult<TableHead> {
    if h.is_null() {
        return Ok(TableHead {
            attr: empty_attr(),
            rows: Vec::new(),
            source_info: default_si(),
            attr_source: AttrSourceInfo::empty(),
        });
    }
    Ok(TableHead {
        attr: p_attr(h)?,
        rows: p_rows(h, "rows")?,
        source_info: default_si(),
        attr_source: AttrSourceInfo::empty(),
    })
}

fn table_body_from_s7(b: &Robj) -> ERResult<TableBody> {
    Ok(TableBody {
        attr: p_attr(b)?,
        rowhead_columns: p_i32_or(b, "row_head_columns", 0)? as usize,
        head: p_rows(b, "head_rows")?,
        body: p_rows(b, "body_rows")?,
        source_info: default_si(),
        attr_source: AttrSourceInfo::empty(),
    })
}

fn table_foot_from_s7(f: &Robj) -> ERResult<TableFoot> {
    if f.is_null() {
        return Ok(TableFoot {
            attr: empty_attr(),
            rows: Vec::new(),
            source_info: default_si(),
            attr_source: AttrSourceInfo::empty(),
        });
    }
    Ok(TableFoot {
        attr: p_attr(f)?,
        rows: p_rows(f, "rows")?,
        source_info: default_si(),
        attr_source: AttrSourceInfo::empty(),
    })
}

fn table_from_s7(t: &Robj) -> ERResult<Table> {
    Ok(Table {
        attr: p_attr(t)?,
        caption: caption_from_s7(&prop(t, "caption")?)?,
        colspec: p_items(t, "colspec")?
            .iter()
            .map(colspec_from_s7)
            .collect::<ERResult<_>>()?,
        head: table_head_from_s7(&prop(t, "head")?)?,
        bodies: p_items(t, "bodies")?
            .iter()
            .map(table_body_from_s7)
            .collect::<ERResult<_>>()?,
        foot: table_foot_from_s7(&prop(t, "foot")?)?,
        source_info: default_si(),
        attr_source: AttrSourceInfo::empty(),
    })
}

fn citation_from_s7(c: &Robj) -> ERResult<Citation> {
    Ok(Citation {
        id: p_str_or_empty(c, "id")?,
        prefix: p_inlines(c, "prefix")?,
        suffix: p_inlines(c, "suffix")?,
        mode: citation_mode_from_str(&p_str_or_empty(c, "mode")?),
        note_num: p_i32_or(c, "note_num", 0)? as usize,
        hash: p_i32_or(c, "hash", 0)? as usize,
        id_source: None,
    })
}

fn shortcode_arg_from_r(r: &Robj) -> ERResult<ShortcodeArg> {
    let lst = as_list(r)?;
    let kind = field(&lst, "kind")
        .and_then(|k| opt_str(&k))
        .unwrap_or_else(|| "string".to_string());
    let value = field(&lst, "value")
        .ok_or_else(|| Error::Other(format!("shortcode arg '{}' missing 'value'", kind)))?;
    Ok(match kind.as_str() {
        "string" => ShortcodeArg::String(
            opt_str(&value)
                .ok_or_else(|| Error::Other("shortcode arg 'string' value not a string".into()))?,
        ),
        "number" => ShortcodeArg::Number(
            opt_f64(&value)
                .ok_or_else(|| Error::Other("shortcode arg 'number' value not numeric".into()))?,
        ),
        "boolean" => ShortcodeArg::Boolean(
            opt_bool(&value)
                .ok_or_else(|| Error::Other("shortcode arg 'boolean' value not boolean".into()))?,
        ),
        "shortcode" => ShortcodeArg::Shortcode(shortcode_from_s7(&value)?),
        "kv_group" => {
            let mut map: HashMap<String, ShortcodeArg> = HashMap::new();
            for item in list_items(&value)? {
                let (k, v) = shortcode_kv(&item)?;
                map.insert(k, v);
            }
            ShortcodeArg::KeyValue(map)
        }
        other => {
            return Err(Error::Other(format!(
                "unknown shortcode arg kind '{}'",
                other
            )));
        }
    })
}

fn shortcode_kv(item: &Robj) -> ERResult<(String, ShortcodeArg)> {
    let lst = as_list(item)?;
    let k = field(&lst, "key")
        .and_then(|k| opt_str(&k))
        .unwrap_or_default();
    let v = field(&lst, "value")
        .ok_or_else(|| Error::Other("shortcode keyword arg missing 'value'".into()))?;
    Ok((k, shortcode_arg_from_r(&v)?))
}

fn shortcode_from_s7(s: &Robj) -> ERResult<Shortcode> {
    if q2r_class(s, &["pandoc_shortcode"]).is_none() {
        return Err(Error::Other(format!(
            "expected a <q2r::pandoc_shortcode>, got <{}>",
            class_label(s)
        )));
    }
    let positional_args = p_items(s, "positional_args")?
        .iter()
        .map(shortcode_arg_from_r)
        .collect::<ERResult<_>>()?;
    let mut keyword_args: LinkedHashMap<String, ShortcodeArg> = LinkedHashMap::new();
    for item in p_items(s, "keyword_args")? {
        let (k, v) = shortcode_kv(&item)?;
        keyword_args.insert(k, v);
    }
    Ok(Shortcode {
        is_escaped: opt_bool(&prop(s, "is_escaped")?).unwrap_or(false),
        name: p_str(s, "name")?,
        positional_args,
        keyword_args,
        source_info: default_si(),
    })
}

fn unsupported(class: &str, tag: &str) -> Error {
    Error::Other(format!(
        "{} is not yet supported by the QMD writer (pampa cannot render {} back to QMD)",
        class, tag
    ))
}

const INLINE_CLASSES: &[&str] = &[
    "pandoc_str",
    "pandoc_space",
    "pandoc_soft_break",
    "pandoc_line_break",
    "pandoc_emph",
    "pandoc_underline",
    "pandoc_strong",
    "pandoc_strikeout",
    "pandoc_superscript",
    "pandoc_subscript",
    "pandoc_small_caps",
    "pandoc_code",
    "pandoc_math",
    "pandoc_raw_inline",
    "pandoc_quoted",
    "pandoc_link",
    "pandoc_image",
    "pandoc_note",
    "pandoc_span",
    "pandoc_cite",
    "pandoc_note_reference",
    "pandoc_attr_inline",
    "pandoc_insert",
    "pandoc_delete",
    "pandoc_highlight",
    "pandoc_edit_comment",
    "pandoc_shortcode",
    "pandoc_custom_inline",
];

const BLOCK_CLASSES: &[&str] = &[
    "pandoc_plain",
    "pandoc_paragraph",
    "pandoc_line_block",
    "pandoc_code_block",
    "pandoc_raw_block",
    "pandoc_block_quote",
    "pandoc_ordered_list",
    "pandoc_bullet_list",
    "pandoc_definition_list",
    "pandoc_header",
    "pandoc_horizontal_rule",
    "pandoc_figure",
    "pandoc_div",
    "pandoc_note_definition_para",
    "pandoc_note_definition_fenced_block",
    "pandoc_caption_block",
    "pandoc_table",
    "pandoc_block_metadata",
    "pandoc_custom_block",
];

fn inline_from_s7(x: &Robj) -> ERResult<Inline> {
    let si = default_si();
    let asi = AttrSourceInfo::empty;
    let tsi = TargetSourceInfo::empty;
    Ok(match q2r_class(x, INLINE_CLASSES).unwrap_or("") {
        "pandoc_str" => Inline::Str(Str {
            text: p_str(x, "text")?,
            source_info: si,
        }),
        "pandoc_space" => Inline::Space(Space { source_info: si }),
        "pandoc_soft_break" => Inline::SoftBreak(SoftBreak { source_info: si }),
        "pandoc_line_break" => Inline::LineBreak(LineBreak { source_info: si }),
        "pandoc_emph" => Inline::Emph(Emph {
            content: p_inlines(x, "content")?,
            source_info: si,
        }),
        "pandoc_underline" => Inline::Underline(Underline {
            content: p_inlines(x, "content")?,
            source_info: si,
        }),
        "pandoc_strong" => Inline::Strong(Strong {
            content: p_inlines(x, "content")?,
            source_info: si,
        }),
        "pandoc_strikeout" => Inline::Strikeout(Strikeout {
            content: p_inlines(x, "content")?,
            source_info: si,
        }),
        "pandoc_superscript" => Inline::Superscript(Superscript {
            content: p_inlines(x, "content")?,
            source_info: si,
        }),
        "pandoc_subscript" => Inline::Subscript(Subscript {
            content: p_inlines(x, "content")?,
            source_info: si,
        }),
        "pandoc_small_caps" => Inline::SmallCaps(SmallCaps {
            content: p_inlines(x, "content")?,
            source_info: si,
        }),
        "pandoc_code" => Inline::Code(Box::new(Code {
            attr: p_attr(x)?,
            text: p_str(x, "text")?,
            source_info: si,
            attr_source: asi(),
        })),
        "pandoc_math" => Inline::Math(Box::new(Math {
            math_type: math_type_from_str(&p_str_or_empty(x, "math_type")?),
            text: p_str(x, "text")?,
            source_info: si,
            text_source: None,
        })),
        "pandoc_raw_inline" => Inline::RawInline(Box::new(RawInline {
            format: p_str(x, "format")?,
            text: p_str(x, "text")?,
            source_info: si,
        })),
        "pandoc_quoted" => Inline::Quoted(Box::new(Quoted {
            quote_type: quote_type_from_str(&p_str_or_empty(x, "quote_type")?),
            content: p_inlines(x, "content")?,
            source_info: si,
        })),
        "pandoc_link" => Inline::Link(Box::new(Link {
            attr: p_attr(x)?,
            content: p_inlines(x, "content")?,
            target: (p_str_or_empty(x, "url")?, p_str_or_empty(x, "title")?),
            source_info: si,
            attr_source: asi(),
            target_source: tsi(),
        })),
        "pandoc_image" => Inline::Image(Box::new(Image {
            attr: p_attr(x)?,
            content: p_inlines(x, "content")?,
            target: (p_str_or_empty(x, "url")?, p_str_or_empty(x, "title")?),
            source_info: si,
            attr_source: asi(),
            target_source: tsi(),
        })),
        "pandoc_note" => Inline::Note(Note {
            content: p_blocks(x, "content")?,
            source_info: si,
        }),
        "pandoc_span" => Inline::Span(Box::new(Span {
            attr: p_attr(x)?,
            content: p_inlines(x, "content")?,
            source_info: si,
            attr_source: asi(),
        })),
        "pandoc_cite" => Inline::Cite(Box::new(Cite {
            citations: p_items(x, "citations")?
                .iter()
                .map(citation_from_s7)
                .collect::<ERResult<_>>()?,
            content: p_inlines(x, "content")?,
            source_info: si,
        })),
        "pandoc_note_reference" => Inline::NoteReference(NoteReference {
            id: p_str(x, "id")?,
            source_info: si,
        }),
        "pandoc_attr_inline" => Inline::Attr(Box::new(InlineAttr::new(p_attr(x)?, asi(), si))),
        "pandoc_insert" => Inline::Insert(Box::new(Insert {
            attr: p_attr(x)?,
            content: p_inlines(x, "content")?,
            source_info: si,
            attr_source: asi(),
        })),
        "pandoc_delete" => Inline::Delete(Box::new(Delete {
            attr: p_attr(x)?,
            content: p_inlines(x, "content")?,
            source_info: si,
            attr_source: asi(),
        })),
        "pandoc_highlight" => Inline::Highlight(Box::new(Highlight {
            attr: p_attr(x)?,
            content: p_inlines(x, "content")?,
            source_info: si,
            attr_source: asi(),
        })),
        "pandoc_edit_comment" => Inline::EditComment(Box::new(EditComment {
            attr: p_attr(x)?,
            content: p_inlines(x, "content")?,
            source_info: si,
            attr_source: asi(),
        })),
        "pandoc_shortcode" => Inline::Shortcode(Box::new(shortcode_from_s7(x)?)),
        "pandoc_custom_inline" => return Err(unsupported("pandoc_custom_inline", "CustomInline")),
        _ => {
            return Err(Error::Other(format!(
                "unhandled inline class <{}>",
                class_label(x)
            )));
        }
    })
}

fn block_from_s7(x: &Robj) -> ERResult<Block> {
    let si = default_si();
    let asi = AttrSourceInfo::empty;
    Ok(match q2r_class(x, BLOCK_CLASSES).unwrap_or("") {
        "pandoc_plain" => Block::Plain(Plain {
            content: p_inlines(x, "content")?,
            source_info: si,
        }),
        "pandoc_paragraph" => Block::Paragraph(Paragraph {
            content: p_inlines(x, "content")?,
            source_info: si,
        }),
        "pandoc_line_block" => Block::LineBlock(LineBlock {
            content: p_items(x, "content")?
                .iter()
                .map(inlines_from_wrapper)
                .collect::<ERResult<_>>()?,
            source_info: si,
        }),
        "pandoc_code_block" => Block::CodeBlock(Box::new(CodeBlock {
            attr: p_attr(x)?,
            text: p_str(x, "text")?,
            source_info: si,
            attr_source: asi(),
        })),
        "pandoc_raw_block" => Block::RawBlock(Box::new(RawBlock {
            format: p_str(x, "format")?,
            text: p_str(x, "text")?,
            source_info: si,
        })),
        "pandoc_block_quote" => Block::BlockQuote(BlockQuote {
            content: p_blocks(x, "content")?,
            source_info: si,
        }),
        "pandoc_ordered_list" => {
            let la = prop(x, "attr")?;
            let attr: ListAttributes = (
                p_i32(&la, "start")? as usize,
                list_number_style_from_str(&p_str_or_empty(&la, "style")?),
                list_number_delim_from_str(&p_str_or_empty(&la, "delim")?),
            );
            Block::OrderedList(Box::new(OrderedList {
                attr,
                content: p_items(x, "content")?
                    .iter()
                    .map(blocks_from_wrapper)
                    .collect::<ERResult<_>>()?,
                source_info: si,
            }))
        }
        "pandoc_bullet_list" => Block::BulletList(BulletList {
            content: p_items(x, "content")?
                .iter()
                .map(blocks_from_wrapper)
                .collect::<ERResult<_>>()?,
            source_info: si,
        }),
        "pandoc_definition_list" => {
            let mut content = Vec::new();
            for item in p_items(x, "content")? {
                let term = p_inlines(&item, "term")?;
                let defs = p_items(&item, "defs")?
                    .iter()
                    .map(blocks_from_wrapper)
                    .collect::<ERResult<Vec<_>>>()?;
                content.push((term, defs));
            }
            Block::DefinitionList(DefinitionList {
                content,
                source_info: si,
            })
        }
        "pandoc_header" => Block::Header(Box::new(Header {
            level: p_i32(x, "level")? as usize,
            attr: p_attr(x)?,
            content: p_inlines(x, "content")?,
            source_info: si,
            attr_source: asi(),
        })),
        "pandoc_horizontal_rule" => Block::HorizontalRule(HorizontalRule { source_info: si }),
        "pandoc_figure" => Block::Figure(Box::new(Figure {
            attr: p_attr(x)?,
            caption: caption_from_s7(&prop(x, "caption")?)?,
            content: p_blocks(x, "content")?,
            source_info: si,
            attr_source: asi(),
        })),
        "pandoc_div" => Block::Div(Box::new(Div {
            attr: p_attr(x)?,
            content: p_blocks(x, "content")?,
            source_info: si,
            attr_source: asi(),
        })),
        "pandoc_note_definition_para" => Block::NoteDefinitionPara(Box::new(NoteDefinitionPara {
            id: p_str(x, "id")?,
            content: p_inlines(x, "content")?,
            source_info: si,
        })),
        "pandoc_note_definition_fenced_block" => {
            Block::NoteDefinitionFencedBlock(Box::new(NoteDefinitionFencedBlock {
                id: p_str(x, "id")?,
                content: p_blocks(x, "content")?,
                source_info: si,
            }))
        }
        "pandoc_caption_block" => Block::CaptionBlock(CaptionBlock {
            content: p_inlines(x, "content")?,
            source_info: si,
        }),
        "pandoc_table" => Block::Table(Box::new(table_from_s7(x)?)),
        "pandoc_block_metadata" => Block::BlockMetadata(Box::new(MetaBlock {
            meta: config_value_from_s7(&prop(x, "meta")?)?,
            source_info: si,
        })),
        "pandoc_custom_block" => return Err(unsupported("pandoc_custom_block", "CustomBlock")),
        _ => {
            return Err(Error::Other(format!(
                "unhandled block class <{}>",
                class_label(x)
            )));
        }
    })
}

fn scalar(value: serde_json::Value, what: &str) -> ERResult<ConfigValue> {
    let value: ConfigValueKind = serde_json::from_value(serde_json::json!({ "Scalar": value }))
        .map_err(|e| Error::Other(format!("meta {}: {}", what, e)))?;
    Ok(ConfigValue {
        value,
        source_info: default_si(),
        merge_op: MergeOp::Concat,
    })
}

fn config_value_from_s7(m: &Robj) -> ERResult<ConfigValue> {
    let kind = p_str(m, "kind")?;
    let v = prop(m, "value")?;
    let si = default_si();
    let need_str = || opt_str(&v).ok_or_else(|| node_err(m, "value", "is not a single string"));
    Ok(match kind.as_str() {
        "map" => {
            let keys: Vec<String> = v
                .names()
                .map(|n| n.map(str::to_string).collect())
                .unwrap_or_default();
            let values = list_items(&v)?;
            if keys.len() != values.len() {
                return Err(Error::Other(format!(
                    "meta map: {} keys but {} values",
                    keys.len(),
                    values.len()
                )));
            }
            let mut entries = Vec::with_capacity(keys.len());
            for (key, val) in keys.into_iter().zip(values.iter()) {
                entries.push(ConfigMapEntry {
                    key,
                    key_source: default_si(),
                    value: config_value_from_s7(val)?,
                });
            }
            ConfigValue::new_map(entries, si)
        }
        "list" => ConfigValue::new_array(
            list_items(&v)?
                .iter()
                .map(config_value_from_s7)
                .collect::<ERResult<_>>()?,
            si,
        ),
        "string" => ConfigValue::new_string(need_str()?, si),
        "path" => ConfigValue::new_path(need_str()?, si),
        "glob" => ConfigValue::new_glob(need_str()?, si),
        "expr" => ConfigValue::new_expr(need_str()?, si),
        "bool" => ConfigValue::new_bool(
            opt_bool(&v).ok_or_else(|| node_err(m, "value", "is not a single logical"))?,
            si,
        ),
        "null" => ConfigValue::null(si),
        "int" => {
            let n = opt_f64(&v).ok_or_else(|| node_err(m, "value", "is not a single number"))?;
            scalar(serde_json::json!(n as i64), "int")?
        }
        "real" => {
            let f = opt_f64(&v).ok_or_else(|| node_err(m, "value", "is not a single number"))?;
            let num = serde_json::Number::from_f64(f)
                .ok_or_else(|| Error::Other("meta real: non-finite value".into()))?;
            scalar(serde_json::Value::Number(num), "real")?
        }
        "inlines" => ConfigValue::new_inlines(inlines_from_wrapper(&v)?, si),
        "blocks" => ConfigValue::new_blocks(blocks_from_wrapper(&v)?, si),
        other => {
            return Err(Error::Other(format!("unknown meta kind '{}'", other)));
        }
    })
}

/// Rebuild a pampa `Pandoc` value directly from an S7 `q2r::pandoc`
/// object, reading every property through S7's native `S7_get_prop`.
pub fn pandoc_from_r(r: &Robj) -> ERResult<Pandoc> {
    if q2r_class(r, &["pandoc"]).is_none() {
        return Err(Error::Other(format!(
            "expected a <q2r::pandoc> object, got <{}>",
            class_label(r)
        )));
    }
    let meta_r = prop(r, "meta")?;
    let meta = if meta_r.is_null() {
        ConfigValue::default()
    } else {
        config_value_from_s7(&meta_r)?
    };
    Ok(Pandoc {
        meta,
        blocks: p_blocks(r, "blocks")?,
    })
}
