// test_html_render.mt — guarded end-to-end HTML→PDF rendering.
// Skips (with a note) when no Chromium-family browser is available.
//
// Note on the magic prefix: Chrome/Edge emit "%PDF-1.4" (their own writer
// version), so only the "%PDF-" magic is asserted — "%PDF-1.7" is the
// core spdf serializer's header, not the bridge's.
import "src/html" as html;

fn check(cond: bool, msg: string) {
    if not cond {
        throw "FAIL: " + msg;
    }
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

fn main() {
    if not html.available() {
        println("test_html_render: skipped (no Chromium browser available; set SPID3R_PDF_BROWSER)");
        return;
    }

    let doc = "<html><body><h1 style=\"background:#336699;color:white;padding:20px\">spdf html bridge</h1><p>caf\u{00e9} test</p></body></html>";

    // save(): minimal styled HTML -> _scratch/html_out.pdf
    let sv = html.save(doc, "_scratch/html_out.pdf");
    if sv.is_err() {
        throw "FAIL: html save err: " + string(sv.unwrap_err());
    }
    let rb = read_bytes("_scratch/html_out.pdf");
    check(rb.is_ok(), "rendered file readable");
    let raw = rb.unwrap();
    check(prefix(raw, 5) == "%PDF-", "output has PDF magic prefix");
    check(raw.len() > 500, "rendered file has real content");

    // save_opts(): landscape, zero margin -> _scratch/html_land.pdf
    let land = html.save_opts(doc, "_scratch/html_land.pdf", map("landscape", true, "margin", "0"));
    if land.is_err() {
        throw "FAIL: landscape save err: " + string(land.unwrap_err());
    }
    let rb2 = read_bytes("_scratch/html_land.pdf");
    check(rb2.is_ok(), "landscape file readable");
    check(rb2.unwrap().len() > 500, "landscape render non-trivial");

    // to_bytes(): same renderer, bytes in memory
    let bb = html.to_bytes(doc);
    check(bb.is_ok(), "to_bytes ok");
    check(bb.unwrap().len() > 500, "to_bytes output non-trivial");

    println("test_html_render: all passed");
}
