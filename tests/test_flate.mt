// test_flate.mt — FlateDecode wrapper checks (compression round-trips).
import "src/lib" as pdf;

fn check(cond: bool, msg: string) {
    if not cond {
        throw "FAIL: " + msg;
    }
}

fn main() {
    // round trip: plain ASCII
    let c = pdf.pdf_flate_compress("hello hello hello hello world");
    check(c.is_ok(), "flate_compress ascii ok");
    let d = pdf.pdf_flate_decompress(c.unwrap());
    check(d.is_ok(), "flate_decompress ok");
    check(d.unwrap() == "hello hello hello hello world", "flate round-trip equal");

    // round trip: Latin-1 text with accents (built via chr to avoid
    // relying on non-ASCII in the test source itself)
    let accented = "caf" + chr(233) + " r" + chr(233) + "sum" + chr(233);
    let c2 = pdf.pdf_flate_compress(accented);
    check(c2.is_ok(), "flate_compress latin1 ok");
    let d2 = pdf.pdf_flate_decompress(c2.unwrap());
    check(d2.is_ok(), "flate_decompress latin1 ok");
    check(d2.unwrap() == accented, "flate latin1 round-trip equal");

    // zlib header bytes: first byte 0x78 (120), second 0x9C (156)
    let raw = c.unwrap();
    check(raw.len() >= 3, "flate stream has bytes");
    check(raw[0] == 120, "zlib CMF byte is 0x78");
    check(raw[1] == 156, "zlib FLG byte is 0x9C");

    // flate_len matches byte length
    check(pdf.pdf_flate_len(raw) == raw.len(), "flate_len equals byte length");

    // compression actually shrinks repetitive text
    check(raw.len() < 29, "repetitive text compresses below raw length");

    // rejection: char code above Latin-1 (euro sign, U+20AC = 8364)
    let bad = pdf.pdf_flate_compress("costs 100 " + chr(8364));
    check(bad.is_err(), "flate_compress rejects > Latin-1");

    // empty input rejected per contract
    let empty = pdf.pdf_flate_compress("");
    check(empty.is_err(), "flate_compress rejects empty string");

    println("test_flate: all passed");
}
