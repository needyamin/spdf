// text.mt — Font registration, text validation and text operators for spdf.
//
// spdf v0.1.0 supports the 14 standard Type 1 base-14 fonts only. Fonts are
// registered on the document in first-use order; their position in the
// document's "fonts" list defines the resource key /F1, /F2, ... used by the
// page resource dictionary and by Tf operators in the content stream.
//
// PDF operators emitted by this module:
//   BT / ET — begin / end a text object (each text() call emits one pair)
//   Tf      — select a font from the page resource dictionary
//   Td      — move the text position to (x, y)
//   Tj      — show a literal string

import "content" as content;

// The 14 standard base-14 PDF font names.
const BASE14_FONTS: list = [
    "Helvetica",
    "Helvetica-Bold",
    "Helvetica-Oblique",
    "Helvetica-BoldOblique",
    "Times-Roman",
    "Times-Bold",
    "Times-Italic",
    "Times-BoldItalic",
    "Courier",
    "Courier-Bold",
    "Courier-Oblique",
    "Courier-BoldOblique",
    "Symbol",
    "ZapfDingbats"
];

/// True when `name` is one of the 14 standard PDF base-14 fonts.
public fn font_is_base14(name: string) -> bool {
    let want = string(name);
    for fname in BASE14_FONTS {
        if fname == want {
            return true;
        }
    }
    return false;
}

/// 3-digit octal escape for a byte value, e.g. 233 -> "\351".
fn octal3(n: int) -> string {
    return "\\" + chr(48 + (n / 64)) + chr(48 + ((n % 64) / 8)) + chr(48 + (n % 8));
}

/// Escape a string for use inside a PDF literal string:
///   - backslash, "(" and ")" are prefixed with a backslash (backslash first,
///     so already-inserted escapes are not double-escaped);
///   - characters outside printable ASCII (code < 32 or > 127) are written
///     as 3-digit octal escapes, which keeps the content stream pure ASCII
///     and renders correctly under WinAnsiEncoding in base-14 fonts.
public fn escape_text(s: string) -> string {
    let out = "";
    let i = 0;
    while i < len(s) {
        let c = s.slice(i, i + 1);
        if c == "\\" {
            out = out + "\\\\";
        } else if c == "(" {
            out = out + "\\(";
        } else if c == ")" {
            out = out + "\\)";
        } else {
            let code = ord(c);
            if code < 32 or code > 127 {
                out = out + octal3(code);
            } else {
                out = out + c;
            }
        }
        i += 1;
    }
    return out;
}

/// Validate text for base-14 font rendering: it must not be empty and must
/// contain only Latin-1 characters (code point <= 255, the WinAnsi limit).
/// spdf v0.1.0 supports Latin-1 text only.
public fn validate_text(s: string) {
    let t = string(s);
    if len(t) == 0 {
        return err("text must not be empty");
    }
    let i = 0;
    while i < len(t) {
        let code = ord(t.slice(i, i + 1));
        if code > 255 {
            return err("text contains non-Latin-1 character at position " + string(i)
                + " (code " + string(code) + "): spdf v0.1.0 supports Latin-1 text only");
        }
        i += 1;
    }
    return ok(t);
}

/// Return the resource key ("F1", "F2", ...) for a font name, appending the
/// name to the document's "fonts" list on first use. The list position of a
/// font defines its resource key for the whole document.
public fn font_key(doc: map, name: string) {
    let fonts = doc["fonts"];
    let i = 0;
    while i < len(fonts) {
        if string(fonts[i]) == name {
            return ok("F" + string(i + 1));
        }
        i += 1;
    }
    fonts.push(name);
    return ok("F" + string(len(fonts)));
}

/// Select the current font and size for subsequent text() calls on the
/// document. No operator is emitted: text() writes a BT/Tf/Td/Tj/ET group
/// per call using the font selected here.
public fn set_font(doc: map, name: string, size) {
    if not font_is_base14(name) {
        return err("unsupported font '" + name + "': spdf v0.1.0 supports the 14 base-14 fonts only");
    }
    doc["cur_font"] = name;
    doc["cur_size"] = size;
    return ok(doc);
}

/// Append a text-showing operator group to the last page's content stream:
/// `BT /F<n> <size> Tf <x> <y> Td (<escaped>) Tj ET`, using the document's
/// current font and size. Coordinates and size are formatted canonically.
public fn text(doc: map, x, y, s: string) {
    let v = validate_text(s);
    if v.is_err() {
        return v;
    }
    let key = font_key(doc, doc["cur_font"]);
    if key.is_err() {
        return key;
    }
    let ops_list = doc["pages"];
    if len(ops_list) == 0 {
        return err("no page: call pdf_page_add first");
    }
    let page = ops_list[len(ops_list) - 1];
    let op = "BT /" + key.unwrap() + " " + content.fmt_num(doc["cur_size"])
        + " Tf " + content.fmt_num(x) + " " + content.fmt_num(y)
        + " Td (" + escape_text(v.unwrap()) + ") Tj ET";
    page["ops"].push(op);
    return ok(doc);
}
