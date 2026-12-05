// htmlcss.mt — print CSS generation for the HTML→PDF bridge.
//
// Pure string building, no exec and no browser: options in, @page CSS out.
// This module decides what Chrome prints; html.mt only ferries bytes.

fn opt_text(opts: map, key: string, fallback: string) -> string {
    if opts.has(key) {
        let v = string(opts[key]).trim();
        if len(v) > 0 {
            return v;
        }
    }
    return fallback;
}

fn opt_flag(opts: map, key: string, fallback: bool) -> bool {
    if opts.has(key) {
        return opts[key] == true;
    }
    return fallback;
}

/// Build the @page rule plus the background forcing rule.
///
/// opts (all optional):
///   "size"       — CSS page size: "A4" (default), "Letter", "Legal",
///                  "A3", "A5" or custom like "210mm 297mm"
///   "landscape"  — bool, default false (appended to the size: `A4 landscape`)
///   "margin"     — CSS margin, default "12mm" ("0" for edge-to-edge)
///   "background" — bool, default true (false drops the print-color-adjust
///                  rule so backgrounds follow default print behavior)
public fn page_css(opts: map) -> string {
    let page_size = opt_text(opts, "size", "A4");
    let margin = opt_text(opts, "margin", "12mm");
    let landscape = opt_flag(opts, "landscape", false);

    let rule = "@page { size: " + page_size;
    if landscape {
        rule = rule + " landscape";
    }
    rule = rule + "; margin: " + margin + "; }";

    if not opt_flag(opts, "background", true) {
        return rule;
    }
    return rule + " * { -webkit-print-color-adjust: exact !important; print-color-adjust: exact !important; }";
}

/// Prepare HTML for printing:
/// - a fragment (no <head>) is wrapped in a UTF-8 skeleton with the page
///   CSS in a <style> tag, so non-ASCII content renders correctly;
/// - a full document keeps its <head> content and gains the <style> block
///   right before </head>.
public fn wrap_html(html: string, opts: map) -> string {
    let style = "<style>" + page_css(opts) + "</style>";
    let lower = html.lower();

    if lower.contains("<head") {
        let close = lower.index_of("</head>");
        if close >= 0 {
            return html.slice(0, close) + style + html.slice(close);
        }
        return html;
    }
    return "<!DOCTYPE html><html><head><meta charset=\"utf-8\">" + style + "</head><body>" + html + "</body></html>";
}
