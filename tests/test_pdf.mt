// test_pdf.mt — end-to-end document serialization checks (structure, xref
// geometry, idempotence, save round-trip, multipage, Latin-1 text).
import "src/lib" as pdf;

fn check(cond: bool, msg: string) {
    if not cond {
        throw "FAIL: " + msg;
    }
}

/// Exact byte view of a PDF byte buffer: every byte < 256 maps to exactly
/// one char, so string index positions match byte offsets.
fn bytes_to_ascii(b) -> string {
    let out = "";
    for v in b.to_list() {
        out = out + chr(v);
    }
    return out;
}

fn prefix(b, n: int) -> string {
    let out = "";
    let lst = b.to_list();
    let i = 0;
    while i < n and i < lst.len() {
        out = out + chr(lst[i]);
        i += 1;
    }
    return out;
}

fn suffix(b, n: int) -> string {
    let out = "";
    let lst = b.to_list();
    let start = lst.len() - n;
    if start < 0 {
        start = 0;
    }
    let i = start;
    while i < lst.len() {
        out = out + chr(lst[i]);
        i += 1;
    }
    return out;
}

fn main() {
    // --- hello world document -------------------------------------------------
    let doc = pdf.pdf_new();
    check(pdf.pdf_page_count(doc) == 0, "new doc has no pages");
    pdf.pdf_page_add(doc);
    pdf.pdf_set_font(doc, "Helvetica", 14.0);
    check(pdf.pdf_text(doc, 72, 720, "Hello (Spid3r) \\PDF").is_ok(), "text with specials ok");
    pdf.pdf_fill_color(doc, 0.0, 0.0, 0.8);
    pdf.pdf_rect(doc, 72, 640, 200, 60, true);
    pdf.pdf_stroke_color(doc, 0, 0, 0);
    pdf.pdf_line(doc, 72, 620, 272, 620);
    check(pdf.pdf_page_count(doc) == 1, "one page");

    let b1 = pdf.pdf_bytes(doc);
    check(b1.is_ok(), "pdf_bytes ok");
    let raw = b1.unwrap();
    check(raw.len() > 400, "file has reasonable length");

    // header and EOF
    check(prefix(raw, 8) == "%PDF-1.7", "header is %PDF-1.7");
    check(suffix(raw, 6) == "%%EOF\n", "file ends with %%EOF + newline");

    // serialization is idempotent
    let b2 = pdf.pdf_bytes(doc);
    check(b2.is_ok(), "pdf_bytes second call ok");
    check(b2.unwrap().to_list() == raw.to_list(), "pdf_bytes is idempotent");

    // save round-trip
    let sv = pdf.pdf_save(doc, "_scratch/golden_hello.pdf");
    check(sv.is_ok(), "pdf_save ok");
    let rb = read_bytes("_scratch/golden_hello.pdf");
    check(rb.is_ok(), "saved file readable");
    check(rb.unwrap().to_list() == raw.to_list(), "saved bytes identical to pdf_bytes");

    // --- structural checks on an uncompressed document -----------------------
    let doc2 = pdf.pdf_new();
    doc2["compress_streams"] = false;
    pdf.pdf_page_add(doc2);
    pdf.pdf_set_font(doc2, "Helvetica", 12.0);
    pdf.pdf_text(doc2, 72, 720, "caf" + chr(233));   // Latin-1, octal-escaped
    pdf.pdf_set_font(doc2, "Times-Roman", 10.0);
    pdf.pdf_text(doc2, 72, 700, "second font");
    let b3 = pdf.pdf_bytes(doc2);
    check(b3.is_ok(), "uncompressed pdf_bytes ok");
    let txt = bytes_to_ascii(b3.unwrap());

    check(txt.index_of("/Type /Catalog") >= 0, "catalog object present");
    check(txt.index_of("/Type /Pages") >= 0, "pages object present");
    check(txt.index_of("/Count 1") >= 0, "pages count 1");
    check(txt.index_of("/MediaBox [0 0 595 842]") >= 0, "A4 mediabox");
    check(txt.index_of("/BaseFont /Helvetica") >= 0, "Helvetica font object");
    check(txt.index_of("/BaseFont /Times-Roman") >= 0, "Times-Roman font object");
    check(txt.index_of("/Encoding /WinAnsiEncoding") >= 0, "WinAnsi encoding declared");
    check(txt.index_of("/F1 ") >= 0 and txt.index_of("/F2 ") >= 0,
        "both font resources referenced");
    check(txt.index_of("/Length ") >= 0, "stream length declared");
    check(txt.index_of("(caf\\351) Tj") >= 0, "Latin-1 text octal-escaped in stream");
    check(txt.index_of("BT") >= 0 and txt.index_of("Tj ET") >= 0, "text operators present");

    // xref geometry: free entry + N entries, each exactly 20 bytes
    let xr = txt.index_of("0000000000 65535 f ");
    check(xr > 0, "xref free entry present");
    let tr = txt.index_of("trailer");
    check(tr > xr, "trailer after xref entries");
    check((tr - xr) % 20 == 0, "xref region is a whole number of 20-byte entries");
    let entries = (tr - xr) / 20;
    check(entries == 2 + 2 * 1 + 2 + 1, "entry count matches 2+2P+C+F layout");
    check(txt.index_of("startxref") > tr, "startxref after trailer");
    check(txt.index_of("%%EOF") > txt.index_of("startxref"), "EOF last");

    // --- multipage + custom page size -----------------------------------------
    let doc3 = pdf.pdf_new();
    pdf.pdf_page_add(doc3);
    pdf.pdf_page_add_sized(doc3, 612, 792);   // US Letter
    pdf.pdf_set_font(doc3, "Courier", 10.0);
    pdf.pdf_text(doc3, 40, 750, "page two");
    let b4 = pdf.pdf_bytes(doc3);
    check(b4.is_ok(), "multipage pdf_bytes ok");
    let txt3 = bytes_to_ascii(b4.unwrap());
    check(txt3.index_of("/Count 2") >= 0, "two pages counted");
    check(txt3.index_of("/MediaBox [0 0 612 792]") >= 0, "custom mediabox");
    check(txt3.index_of("/BaseFont /Courier") >= 0, "Courier font object");
    check(pdf.pdf_page_count(doc3) == 2, "page_count 2");

    println("test_pdf: all passed");
}
