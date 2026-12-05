// test_html_css.mt — pure print-CSS generation for the HTML bridge
// (no browser, no exec).
import "src/htmlcss" as css;

fn check(cond: bool, msg: string) {
    if not cond {
        throw "FAIL: " + msg;
    }
}

fn main() {
    // page_css defaults: A4, 12mm margin, background rule present
    let d = css.page_css(map());
    check(d.contains("@page"), "default css has @page rule");
    check(d.contains("size: A4"), "default size is A4");
    check(d.contains("margin: 12mm"), "default margin is 12mm");
    check(d.contains("print-color-adjust: exact"), "background rule present by default");
    check(d.contains("-webkit-print-color-adjust"), "webkit-prefixed background rule present");

    // landscape + Letter + zero margin
    let l = css.page_css(map("size", "Letter", "landscape", true, "margin", "0"));
    check(l.contains("size: Letter landscape"), "landscape appended to size");
    check(l.contains("margin: 0"), "custom margin honored");

    // background=false omits print-color-adjust entirely
    let nb = css.page_css(map("background", false));
    check(not nb.contains("print-color-adjust"), "background=false omits color-adjust");
    check(nb.contains("@page"), "background=false keeps @page rule");

    // custom size passthrough
    let cs = css.page_css(map("size", "210mm 297mm"));
    check(cs.contains("size: 210mm 297mm"), "custom size passthrough");
    check(cs.contains("print-color-adjust"), "custom size keeps background rule");

    // wrap_html: fragment gets UTF-8 skeleton + injected style
    let w = css.wrap_html("<p>hi</p>", map());
    check(w.contains("<!DOCTYPE html>"), "fragment wrapped in doctype skeleton");
    check(w.contains("charset=\"utf-8\""), "skeleton declares utf-8");
    check(w.contains("<style>") and w.contains("@page"), "style with page css injected");
    check(w.contains("<p>hi</p>"), "original fragment kept");
    check(w.contains("</head><body>"), "fragment lands inside body");

    // wrap_html: full document keeps user head content, style before </head>
    let full = "<html><head><title>t</title></head><body>x</body></html>";
    let w2 = css.wrap_html(full, map());
    check(w2.contains("<title>t</title>"), "user head content kept");
    check(w2.contains("<style>"), "style injected into existing head");
    let si = w2.index_of("<style>");
    let hi = w2.index_of("</head>");
    check(si >= 0 and hi > si, "style appears before </head>");
    check(w2.contains("<body>x</body>"), "body untouched");

    println("test_html_css: all passed");
}
