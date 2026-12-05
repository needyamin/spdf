// content.mt — Content-stream operator builders for spdf.
//
// A page's content stream is a list of ASCII operator strings ("ops") stored
// on the last page map of the document. Every function here appends one
// self-contained operator sequence to that list and returns ok(doc), or
// err(...) when there is no page to draw on or an argument is invalid.
//
// PDF operators emitted by this module:
//   rg — set non-stroking (fill) color as RGB, components 0..1
//   RG — set stroking (stroke) color as RGB, components 0..1
//   m  — move to (x, y) and begin a new subpath
//   l  — append a straight line from the current point to (x, y)
//   S  — stroke the current path
//   re — append a rectangle (x, y, w, h) to the path
//   f  — fill the current path with the non-stroking color

/// Canonical PDF number formatting: floats are rounded to 4 decimal places
/// and trailing zeros are trimmed, so 100.0 -> "100", 72.5 -> "72.5" and
/// 0.30000000000000004 -> "0.3". PDF operators must never receive ".0"
/// tails or floating-point artifacts.
public fn fmt_num(v) -> string {
    let num = v;
    let neg = num < 0;
    if neg {
        num = 0 - num;
    }
    // Round to 4 decimals in integer space to avoid float artifacts.
    let n = int(num * 10000 + 0.5);
    if n % 10000 == 0 {
        let whole = string(n / 10000);
        if neg and n != 0 {
            return "-" + whole;
        }
        return whole;
    }
    let s = string(n);
    while len(s) < 5 {
        s = "0" + s;
    }
    let whole = s.slice(0, len(s) - 4);
    let frac = s.slice(len(s) - 4);
    let cut = 4;
    while cut > 0 and frac.slice(cut - 1, cut) == "0" {
        cut -= 1;
    }
    let out = whole + "." + frac.slice(0, cut);
    if neg {
        out = "-" + out;
    }
    return out;
}

/// Content-stream target for op builders: the ops list of the last page.
/// Fails when the document has no page yet.
fn page_ops(doc: map) {
    let pages = doc["pages"];
    if len(pages) == 0 {
        return err("no page: call pdf_page_add first");
    }
    let page = pages[len(pages) - 1];
    return ok(page["ops"]);
}

/// Validate an RGB component in the 0..1 range.
fn check_component(v, which: string) {
    let c = v;
    if c < 0 or c > 1 {
        return err(which + " color component must be between 0.0 and 1.0, got " + fmt_num(c));
    }
    return ok(c);
}

/// Append a fill-color operator (`r g b rg`). Components must be in 0..1.
/// The fill color applies to `f` (fill) and `B` operations that follow.
public fn fill_color(doc: map, r, g, b) {
    let rc = check_component(r, "red");
    if rc.is_err() {
        return rc;
    }
    let gc = check_component(g, "green");
    if gc.is_err() {
        return gc;
    }
    let bc = check_component(b, "blue");
    if bc.is_err() {
        return bc;
    }
    let ops = page_ops(doc);
    if ops.is_err() {
        return ops;
    }
    ops.unwrap().push(fmt_num(rc.unwrap()) + " " + fmt_num(gc.unwrap()) + " " + fmt_num(bc.unwrap()) + " rg");
    return ok(doc);
}

/// Append a stroke-color operator (`r g b RG`). Components must be in 0..1.
/// The stroke color applies to `S` (stroke) operations that follow.
public fn stroke_color(doc: map, r, g, b) {
    let rc = check_component(r, "red");
    if rc.is_err() {
        return rc;
    }
    let gc = check_component(g, "green");
    if gc.is_err() {
        return gc;
    }
    let bc = check_component(b, "blue");
    if bc.is_err() {
        return bc;
    }
    let ops = page_ops(doc);
    if ops.is_err() {
        return ops;
    }
    ops.unwrap().push(fmt_num(rc.unwrap()) + " " + fmt_num(gc.unwrap()) + " " + fmt_num(bc.unwrap()) + " RG");
    return ok(doc);
}

/// Append a straight line drawn from (x1, y1) to (x2, y2)
/// (`x1 y1 m x2 y2 l S`): move, line, stroke.
public fn line(doc: map, x1, y1, x2, y2) {
    let ops = page_ops(doc);
    if ops.is_err() {
        return ops;
    }
    ops.unwrap().push(fmt_num(x1) + " " + fmt_num(y1) + " m " + fmt_num(x2) + " " + fmt_num(y2) + " l S");
    return ok(doc);
}

/// Append a rectangle. When `filled` is true the rectangle is painted with
/// the current fill color (`x y w h re f`); otherwise it is stroked with the
/// current stroke color (`x y w h re S`).
public fn rect(doc: map, x, y, w, h, filled: bool) {
    let ops = page_ops(doc);
    if ops.is_err() {
        return ops;
    }
    let base = fmt_num(x) + " " + fmt_num(y) + " " + fmt_num(w) + " " + fmt_num(h) + " re ";
    if filled {
        ops.unwrap().push(base + "f");
    } else {
        ops.unwrap().push(base + "S");
    }
    return ok(doc);
}
