// lib.mt — Public facade for the Spid3r spdf package.
//
// Consumers import only this module:
//
//   import "spdf/lib" as pdf;
//
// Every public function is re-exported flat with a pdf_ prefix; the README
// groups them as namespaces (document / pages / text / graphics / output)
// for readability. Serialization internals live in objects.mt + xref.mt,
// content operators in content.mt, base-14 text in text.mt and stream
// compression in flate.mt.

import "errors" as errors;
import "objects" as objects;
import "content" as content;
import "text" as textm;
import "flate" as flate;
import "html" as html;

public const VERSION: string = "0.1.0";

// ---------------------------------------------------------------------------
// Document & pages
// ---------------------------------------------------------------------------

/// Create an empty PDF document. Defaults: Helvetica 12, FlateDecode on.
public fn pdf_new() -> map {
    return objects.doc_new();
}

/// Register a raw pre-serialized object body (advanced use) and return its
/// object number. Regular users never need this.
public fn pdf_obj_add(doc: map, body: bytes) -> int {
    return objects.obj_add(doc, body);
}

/// Add an A4 portrait page (595 x 842 pt); returns the page map. Content
/// operators append to the ops list of the LAST page added.
public fn pdf_page_add(doc: map) -> map {
    return objects.page_add(doc);
}

/// Add a page of custom w x h size in points (1 pt = 1/72 inch).
public fn pdf_page_add_sized(doc: map, w: int, h: int) -> map {
    return objects.page_add_sized(doc, w, h);
}

/// Number of pages currently in the document.
public fn pdf_page_count(doc: map) -> int {
    return objects.page_count(doc);
}

// ---------------------------------------------------------------------------
// Output
// ---------------------------------------------------------------------------

/// Serialize the document into complete PDF file bytes: header, objects,
/// FlateDecode streams, xref table, trailer, startxref, %%EOF.
public fn pdf_bytes(doc: map) {
    return objects.pdf_bytes(doc);
}

/// Serialize and write the PDF to a path in one shot; ok(path) on success.
public fn pdf_save(doc: map, path: string) {
    return objects.pdf_save(doc, path);
}

// ---------------------------------------------------------------------------
// Text (base-14 fonts, WinAnsi/Latin-1)
// ---------------------------------------------------------------------------

/// Select a base-14 font and size for following text calls.
public fn pdf_set_font(doc: map, name: string, size) {
    return textm.set_font(doc, name, size);
}

/// Draw a string at (x, y) in the current font:
/// BT /Fn size Tf x y Td (escaped) Tj ET
public fn pdf_text(doc: map, x, y, s: string) {
    return textm.text(doc, x, y, s);
}

/// True when name is one of the 14 standard PDF fonts.
public fn pdf_font_is_base14(name: string) -> bool {
    return textm.font_is_base14(name);
}

/// PDF literal-string escaping: backslash, parens, plus octal escapes for
/// non-ASCII/control chars so streams stay pure ASCII under WinAnsiEncoding.
public fn pdf_escape_text(s: string) -> string {
    return textm.escape_text(s);
}

/// Validate text for base-14 fonts: rejects empty and anything outside
/// Latin-1 (code point > 255) with an actionable error.
public fn pdf_validate_text(s: string) {
    return textm.validate_text(s);
}

/// Resource key ("F1", "F2", ...) for a font name in first-use order;
/// registers the font on the document at first use.
public fn pdf_font_key(doc: map, name: string) {
    return textm.font_key(doc, name);
}

// ---------------------------------------------------------------------------
// Graphics
// ---------------------------------------------------------------------------

/// Set the fill color (RGB components 0..1) — emits `r g b rg`.
public fn pdf_fill_color(doc: map, r, g, b) {
    return content.fill_color(doc, r, g, b);
}

/// Set the stroke color (RGB components 0..1) — emits `r g b RG`.
public fn pdf_stroke_color(doc: map, r, g, b) {
    return content.stroke_color(doc, r, g, b);
}

/// Draw a line from (x1, y1) to (x2, y2) — emits `x1 y1 m x2 y2 l S`.
public fn pdf_line(doc: map, x1, y1, x2, y2) {
    return content.line(doc, x1, y1, x2, y2);
}

/// Rectangle at (x, y) sized w x h; filled with the fill color or stroked.
public fn pdf_rect(doc: map, x, y, w, h, filled: bool) {
    return content.rect(doc, x, y, w, h, filled);
}

/// Canonical PDF number text: rounded to 4 decimals, no trailing ".0"
/// (100.0 -> "100", 72.5 -> "72.5", 0.1+0.2 -> "0.3").
public fn pdf_fmt_num(v) -> string {
    return content.fmt_num(v);
}

// ---------------------------------------------------------------------------
// Streams (FlateDecode)
// ---------------------------------------------------------------------------

/// Compress a string into a zlib stream (0x78 0x9C header) usable as a PDF
/// FlateDecode stream; guards Latin-1 input.
public fn pdf_flate_compress(s: string) {
    return flate.flate_compress(s);
}

/// Decompress a zlib stream back to text (strips the 2-byte header).
public fn pdf_flate_decompress(b) {
    return flate.flate_decompress(b);
}

/// Compressed byte length of a zlib stream.
public fn pdf_flate_len(b) -> int {
    return flate.flate_len(b);
}

// ---------------------------------------------------------------------------
// Result helpers
// ---------------------------------------------------------------------------

/// True when a Result holds an error (netstack-style naming).
public fn pdf_is_fail(res) -> bool {
    return errors.is_fail(res);
}

/// Error text from a failed Result, "" when it succeeded.
public fn pdf_reason(res) -> string {
    return errors.reason(res);
}

// ---------------------------------------------------------------------------
// HTML rendering (optional, v0.2.0) — requires Chrome or Edge on desktop
// ---------------------------------------------------------------------------

/// True when a Chromium-family browser was found for HTML rendering.
public fn pdf_html_available() -> bool {
    return html.available();
}

/// Label of the browser used for HTML rendering ("chrome", "msedge", ...).
public fn pdf_html_browser() {
    return html.browser_label();
}

/// Render an HTML string to a PDF file (spatie/laravel-pdf-style, one shot).
public fn pdf_html_save(html_in: string, path: string) {
    return html.save(html_in, path);
}

/// Render HTML to a PDF file with opts: size / landscape / margin / background.
public fn pdf_html_save_opts(html_in: string, path: string, opts: map) {
    return html.save_opts(html_in, path, opts);
}

/// Render an HTML string to complete PDF file bytes.
public fn pdf_html_bytes(html_in: string) {
    return html.to_bytes(html_in);
}

/// Render HTML to PDF bytes with opts: size / landscape / margin / background.
public fn pdf_html_bytes_opts(html_in: string, opts: map) {
    return html.to_bytes_opts(html_in, opts);
}
