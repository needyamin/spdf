// xref.mt — Cross-reference table and trailer writer for spdf.
//
// PDF 1.7 classic xref layout: each entry line is EXACTLY 20 bytes —
// a 10-digit zero-padded offset, one space, the 5-digit generation
// "00000", one space, the type letter ("n" for in-use, "f" for free),
// one space and a line feed. Viewers and repair tools rely on that
// fixed width, so it is never deviated from here.

/// Zero-pad a decimal number to exactly 10 digits.
fn pad10(v: int) -> string {
    let s = string(v);
    while len(s) < 10 {
        s = "0" + s;
    }
    return s;
}

/// Build the cross-reference table and trailer dictionary as bytes.
///
/// `offsets` holds one byte offset per xref entry: index 0 is the
/// free-entry placeholder (its value is unused — the free entry is
/// always "0000000000 65535 f") and offsets[i] is the byte offset of
/// object i. `size` is the PDF /Size value (highest object number + 1)
/// and also the number of xref entries, so len(offsets) must equal size.
/// `root_num` is the object number of the catalog, written to /Root.
///
/// The startxref offset is appended by the serializer in objects.mt:
/// it is the only place that knows where the xref table will land, so
/// this function stops after the trailer dictionary.
public fn xref_bytes(offsets: list, size: int, root_num: int) -> bytes {
    let text = "xref\n0 " + string(size) + "\n";
    // Free entry for object 0: exactly 20 bytes including the trailing space.
    text = text + "0000000000 65535 f \n";
    let i = 1;
    while i < size {
        text = text + pad10(offsets[i]) + " 00000 n \n";
        i += 1;
    }
    text = text + "trailer\n<< /Size " + string(size) + " /Root "
        + string(root_num) + " 0 R >>\n";
    return bytes(text);
}
