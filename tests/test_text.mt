// test_text.mt — base-14 fonts, validation, escaping and font keys.
import "src/lib" as pdf;

fn check(cond: bool, msg: string) {
    if not cond {
        throw "FAIL: " + msg;
    }
}

fn main() {
    // base-14 recognition
    check(pdf.pdf_font_is_base14("Helvetica"), "Helvetica is base-14");
    check(pdf.pdf_font_is_base14("Times-BoldItalic"), "Times-BoldItalic is base-14");
    check(pdf.pdf_font_is_base14("ZapfDingbats"), "ZapfDingbats is base-14");
    check(pdf.pdf_font_is_base14("Comic Sans") == false, "non-base-14 rejected");
    check(pdf.pdf_font_is_base14("Helvetica-Narrow") == false, "Helvetica-Narrow is NOT base-14");

    // escaping: specials
    check(pdf.pdf_escape_text("a\\b") == "a\\\\b", "backslash escaped first");
    check(pdf.pdf_escape_text("(x)") == "\\(x\\)", "parens escaped");
    check(pdf.pdf_escape_text("plain") == "plain", "plain text untouched");

    // escaping: non-ASCII becomes 3-digit octal (pure ASCII output)
    let esc = pdf.pdf_escape_text("caf" + chr(233));
    check(esc == "caf\\351", "e-acute becomes octal 351");
    check(pdf.pdf_escape_text(chr(233) + chr(174)) == "\\351\\256",
        "two non-ASCII chars both escaped");

    // escaping: control chars also octal
    check(pdf.pdf_escape_text("a" + chr(9) + "b") == "a\\011b", "tab becomes octal 011");

    // validation: empty rejected
    check(pdf.pdf_validate_text("").is_err(), "empty text rejected");

    // validation: Latin-1 accepted
    check(pdf.pdf_validate_text("caf" + chr(233)).is_ok(), "Latin-1 text accepted");

    // validation: above Latin-1 rejected with actionable message
    let bad = pdf.pdf_validate_text("cost " + chr(8364));
    check(bad.is_err(), "code point 8364 rejected");
    check(pdf.pdf_reason(bad).index_of("Latin-1") >= 0, "error mentions Latin-1 limit");

    // font_key: first-use order defines F1, F2...
    let doc = pdf.pdf_new();
    let k1 = pdf.pdf_font_key(doc, "Helvetica");
    check(k1.is_ok() and k1.unwrap() == "F1", "first font gets F1");
    let k2 = pdf.pdf_font_key(doc, "Times-Roman");
    check(k2.is_ok() and k2.unwrap() == "F2", "second font gets F2");
    let k1b = pdf.pdf_font_key(doc, "Helvetica");
    check(k1b.is_ok() and k1b.unwrap() == "F1", "repeat font keeps its key");
    check(pdf.pdf_page_count(doc) == 0, "font_key does not add pages");

    // set_font: valid + invalid
    let doc2 = pdf.pdf_new();
    let sf = pdf.pdf_set_font(doc2, "Helvetica-Bold", 14.0);
    check(sf.is_ok(), "set_font base-14 ok");
    check(string(doc2["cur_font"]) == "Helvetica-Bold", "cur_font updated");
    let bad_font = pdf.pdf_set_font(doc2, "Comic Sans", 12.0);
    check(bad_font.is_err(), "set_font rejects non-base-14");
    check(pdf.pdf_reason(bad_font).index_of("base-14") >= 0, "font error mentions base-14");

    println("test_text: all passed");
}
