// objects.mt — spdf document model and byte-exact PDF serialization.
//
// The document is an opaque map built by doc_new(); consumers never touch
// its internals — content operators (content.mt / text.mt) append ASCII op
// strings to the last page's "ops" list and register font names in the
// document's "fonts" list, and pdf_bytes() turns the whole thing into a
// finished PDF file with a byte-exact classic xref table.
//
// Object numbering follows the fixed layout produced here:
//   1            catalog
//   2            page tree (/Pages)
//   3 .. 3+P-1   page objects (one per page, in page order)
//   3+P ..       content streams (one per page, same order as pages)
//   rest         font objects (/F1, /F2, ... in first-use order)
// Because objects are added in ascending number order and serialized in
// the same order, offsets are trivially sequential.

import "xref" as xrefm;
import "flate" as flate;

/// Minimal valid content stream substituted when a page has no operators.
/// flate_compress rejects empty input, and an all-empty PDF is still
/// required to carry a syntactically valid stream.
const MIN_STREAM: string = "0 w";

/// Create an empty document. cur_font / cur_size are the defaults used by
/// text operators until pdf_set_font changes them; compress_streams selects
/// FlateDecode (zlib) content streams and can be set to false for plain,
/// uncompressed streams (handy for debugging).
public fn doc_new() -> map {
    return map(
        "objects", [],
        "next_num", 1,
        "pages", [],
        "fonts", [],
        "cur_font", "Helvetica",
        "cur_size", 12.0,
        "compress_streams", true
    );
}

/// Append an object with the next free number and return that number.
/// Objects must be added in final file order so offsets stay sequential.
public fn obj_add(doc: map, body: bytes) -> int {
    let num = doc["next_num"];
    doc["objects"].push(map("num", num, "body", body));
    doc["next_num"] = num + 1;
    return num;
}

/// Add an A4 portrait page (595 x 842 points) and return the page map.
public fn page_add(doc: map) -> map {
    return page_add_sized(doc, 595, 842);
}

/// Add a page of a custom size (w x h points) and return the page map.
/// Content operators append to the ops list of the LAST page added.
public fn page_add_sized(doc: map, w: int, h: int) -> map {
    let page = map("w", w, "h", h, "ops", []);
    doc["pages"].push(page);
    return page;
}

/// Number of pages currently in the document.
public fn page_count(doc: map) -> int {
    return len(doc["pages"]);
}

/// Join op strings with newlines into one content-stream text.
fn join_ops(ops: list) -> string {
    let s = "";
    let i = 0;
    while i < len(ops) {
        if i > 0 {
            s = s + "\n";
        }
        s = s + string(ops[i]);
        i += 1;
    }
    return s;
}

/// Append the bytes of `part` to the accumulator list `buf`.
fn push_bytes(buf: list, part: bytes) {
    for v in part.to_list() {
        buf.push(v);
    }
}

/// Append the ASCII bytes of `s` to the accumulator list `buf`.
fn push_str(buf: list, s: string) {
    for v in bytes(s).to_list() {
        buf.push(v);
    }
}

/// Build the stream object body for one page's ops: a dictionary followed
/// by stream data. Compressed via FlateDecode when doc["compress_streams"]
/// is true (the default); otherwise an uncompressed stream.
fn stream_body(doc: map, ops: list) {
    let use_flate = true;
    if doc.has("compress_streams") {
        use_flate = doc["compress_streams"];
    }
    let text = join_ops(ops);
    let body: list = [];
    if use_flate {
        let payload = text;
        if len(payload) == 0 {
            payload = MIN_STREAM;
        }
        let z = flate.flate_compress(payload);
        if z.is_err() {
            return err("spdf: " + string(z.unwrap_err()));
        }
        let zb = z.unwrap();
        push_str(body, "<< /Length " + string(zb.len())
            + " /Filter /FlateDecode >>\nstream\n");
        push_bytes(body, zb);
        push_str(body, "\nendstream");
    } else {
        if len(text) == 0 {
            text = MIN_STREAM;
        }
        push_str(body, "<< /Length " + string(len(text))
            + " >>\nstream\n" + text + "\nendstream");
    }
    return ok(bytes(body));
}

/// Serialize the document into complete PDF file bytes: header, body
/// objects, cross-reference table, trailer and startxref/%%EOF.
/// All assembly happens in one accumulator pushed byte by byte — binary
/// data is never routed through strings. Calling pdf_bytes twice on the
/// same document produces identical output (serialization state resets).
public fn pdf_bytes(doc: map) {
    doc["objects"] = [];
    doc["next_num"] = 1;

    let pages = doc["pages"];
    let page_n = len(pages);
    if page_n == 0 {
        return err("spdf: document has no pages; call pdf_page_add first");
    }
    let fonts = doc["fonts"];
    let font_n = len(fonts);

    let first_page = 3;
    let first_content = first_page + page_n;
    let first_font = first_content + page_n;
    let total = first_font - 1 + font_n;  // = 2 + 2P + F

    // --- object bodies, added in ascending object-number order -----------

    // 1: catalog
    obj_add(doc, bytes("<< /Type /Catalog /Pages 2 0 R >>"));

    // 2: page tree
    let kids = "";
    let i = 0;
    while i < page_n {
        if i > 0 {
            kids = kids + " ";
        }
        kids = kids + string(first_page + i) + " 0 R";
        i += 1;
    }
    obj_add(doc, bytes("<< /Type /Pages /Kids [" + kids + "] /Count "
        + string(page_n) + " >>"));

    // Page resource dictionary: every font registered on the document,
    // keyed /F1, /F2, ... by first-use order (matches text.mt font keys).
    let res_fonts = "";
    let j = 0;
    while j < font_n {
        res_fonts = res_fonts + "/F" + string(j + 1) + " "
            + string(first_font + j) + " 0 R ";
        j += 1;
    }

    // 3 .. 3+P-1: page objects
    i = 0;
    while i < page_n {
        let page = pages[i];
        obj_add(doc, bytes("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 "
            + string(page["w"]) + " " + string(page["h"])
            + "] /Resources << /Font << " + res_fonts + ">> >> /Contents "
            + string(first_content + i) + " 0 R >>"));
        i += 1;
    }

    // 3+P .. 3+2P-1: content streams
    i = 0;
    while i < page_n {
        let built = stream_body(doc, pages[i]["ops"]);
        if built.is_err() {
            return built;
        }
        obj_add(doc, built.unwrap());
        i += 1;
    }

    // remaining: font objects
    j = 0;
    while j < font_n {
        obj_add(doc, bytes("<< /Type /Font /Subtype /Type1 /BaseFont /"
            + string(fonts[j]) + " /Encoding /WinAnsiEncoding >>"));
        j += 1;
    }

    // --- serialization ----------------------------------------------------

    let out: list = [];

    // Header: version, then a binary-marker comment whose four high bytes
    // tell downstream tools the file contains binary data. Pushed as ints
    // so the raw bytes survive unchanged.
    push_str(out, "%PDF-1.7\n%");
    out.push(226);  // 0xE2
    out.push(227);  // 0xE3
    out.push(207);  // 0xCF
    out.push(211);  // 0xD3
    push_str(out, "\n");

    // Body objects 1..total, recording the exact byte offset of each.
    let offsets = [0];  // index 0: free-entry placeholder for object 0
    let num = 1;
    while num <= total {
        let body = doc["objects"][num - 1]["body"];
        offsets.push(len(out));
        push_str(out, string(num) + " 0 obj\n");
        push_bytes(out, body);
        push_str(out, "\nendobj\n");
        num += 1;
    }

    // Cross-reference table and trailer; root is always the catalog (1).
    let xref_off = len(out);
    push_bytes(out, xrefm.xref_bytes(offsets, total + 1, 1));
    push_str(out, "startxref\n" + string(xref_off) + "\n%%EOF\n");

    return ok(bytes(out));
}

/// Serialize the document and write it to `path` in one shot.
/// Returns ok(path) on success.
public fn pdf_save(doc: map, path: string) {
    let built = pdf_bytes(doc);
    if built.is_err() {
        return built;
    }
    try {
        write_bytes(path, built.unwrap());
    } catch (e) {
        return err("spdf: cannot write '" + path + "': " + string(e));
    }
    return ok(path);
}
