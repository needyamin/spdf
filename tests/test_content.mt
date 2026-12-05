// test_content.mt — graphics operators and canonical number formatting.
import "src/lib" as pdf;

fn check(cond: bool, msg: string) {
    if not cond {
        throw "FAIL: " + msg;
    }
}

fn new_doc_with_page() -> map {
    let doc = pdf.pdf_new();
    pdf.pdf_page_add(doc);
    return doc;
}

fn last_ops(doc: map) -> list {
    let pages = doc["pages"];
    return pages[pages.len() - 1]["ops"];
}

fn main() {
    // fmt_num: canonical PDF numbers
    check(pdf.pdf_fmt_num(100.0) == "100", "100.0 formats without trailing .0");
    check(pdf.pdf_fmt_num(72.5) == "72.5", "72.5 keeps one decimal");
    check(pdf.pdf_fmt_num(0.1 + 0.2) == "0.3", "float artifacts rounded away");
    check(pdf.pdf_fmt_num(0.0) == "0", "zero formats clean");
    check(pdf.pdf_fmt_num(595.0) == "595", "integer float formats clean");
    check(pdf.pdf_fmt_num(842) == "842", "int input accepted");

    // ops: colors
    let doc = new_doc_with_page();
    let fc = pdf.pdf_fill_color(doc, 0.0, 0.0, 0.8);
    check(fc.is_ok(), "fill_color ok");
    let ops = last_ops(doc);
    check(ops.len() == 1, "one op emitted");
    check(string(ops[0]) == "0 0 0.8 rg", "fill_color emits rg");

    let sc = pdf.pdf_stroke_color(doc, 1.0, 0.5, 0.0);
    check(sc.is_ok(), "stroke_color ok");
    check(string(last_ops(doc)[1]) == "1 0.5 0 RG", "stroke_color emits RG");

    // out-of-range colors rejected
    check(pdf.pdf_fill_color(doc, 1.2, 0.0, 0.0).is_err(), "r > 1 rejected");
    check(pdf.pdf_stroke_color(doc, 0.0, -0.1, 0.0).is_err(), "negative rejected");

    // ops: line
    let ln = pdf.pdf_line(doc, 50, 50, 200, 150);
    check(ln.is_ok(), "line ok");
    check(string(last_ops(doc)[2]) == "50 50 m 200 150 l S", "line emits m/l/S");

    // ops: rect filled and stroked
    let rf = pdf.pdf_rect(doc, 72, 640, 200, 60, true);
    check(rf.is_ok(), "rect filled ok");
    check(string(last_ops(doc)[3]) == "72 640 200 60 re f", "filled rect emits re f");
    let rs = pdf.pdf_rect(doc, 72, 600, 200, 30, false);
    check(rs.is_ok(), "rect stroked ok");
    check(string(last_ops(doc)[4]) == "72 600 200 30 re S", "stroked rect emits re S");

    // no-page guard
    let empty_doc = pdf.pdf_new();
    check(pdf.pdf_line(empty_doc, 0, 0, 10, 10).is_err(), "line without page errs");
    check(pdf.pdf_reason(pdf.pdf_line(empty_doc, 0, 0, 10, 10)).index_of("pdf_page_add") >= 0,
        "no-page error mentions pdf_page_add");
    check(pdf.pdf_text(empty_doc, 0, 0, "x").is_err(), "text without page errs");

    // ops accumulate in order
    check(last_ops(doc).len() == 5, "five ops accumulated in order");

    println("test_content: all passed");
}
