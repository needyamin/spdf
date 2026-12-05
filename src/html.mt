// html.mt — public HTML→PDF bridge (spatie/laravel-pdf-style, optional).
//
// Render pipeline: wrap_html injects @page CSS → temp HTML file (fixed
// name, overwritten per call) → Chrome/Edge headless print-to-pdf (direct
// exec, no shell) → temp PDF read back. Core spdf stays dependency-free;
// this module only runs when called, and degrades to an actionable error
// when no browser is installed.

import "browser" as browserm;
import "htmlcss" as css;

fn env_text(name: string) -> string {
    let v = env(name);
    if v.is_some() {
        let p = string(v.unwrap()).trim();
        if len(p) > 0 {
            return p;
        }
    }
    return "";
}

/// Temp directory with forward slashes (safe for file:/// URLs):
/// TEMP (Windows) → TMPDIR (unix) → /tmp.
fn temp_dir() -> string {
    let t = env_text("TEMP");
    if len(t) > 0 {
        return t.replace("\\", "/");
    }
    let u = env_text("TMPDIR");
    if len(u) > 0 {
        return u.replace("\\", "/");
    }
    return "/tmp";
}

/// Last ~200 chars of stderr, for actionable failure reports.
fn stderr_tail(s: string) -> string {
    let t = s.trim();
    if len(t) > 200 {
        return t.slice(t.len() - 200, t.len());
    }
    return t;
}

/// One print attempt with a given header-flag variant. Stale output from a
/// previous run is removed first so a dead attempt cannot fake success via
/// an old file. Payload: ok (exit 0 AND output produced), code, stderr tail.
fn attempt(browser_bin: string, html_tmp: string, pdf_tmp: string, header_flags: list) -> map {
    remove_file(pdf_tmp);
    let argv = list("--headless=new", "--disable-gpu", "--print-to-pdf=" + pdf_tmp);
    for flag in header_flags {
        argv.push(flag);
    }
    argv.push("file:///" + html_tmp);
    let r = exec_capture(browser_bin, argv, null);
    if r.is_err() {
        return map("ok", false, "code", -1, "stderr", string(r.unwrap_err()));
    }
    let cap = r.unwrap();
    let code = int(cap["code"]);
    let produced = read_bytes(pdf_tmp).is_ok();
    return map("ok", code == 0 and produced, "code", code, "stderr", stderr_tail(string(cap["stderr"])));
}

/// Render wrapped HTML to PDF bytes via the resolved browser.
///
/// Flag bring-up (empirical on Chrome/Edge 158, 2026-12): the current
/// `--no-pdf-header-footer` flag is accepted by headless=new. Older builds
/// want `--print-to-pdf-no-header`; if both are rejected the render falls
/// back to default headers/footers rather than failing outright.
fn render(html: string, opts: map) {
    let found = browserm.find_browser();
    if found.is_err() {
        return found;
    }
    let browser_bin = found.unwrap();
    let dir = temp_dir();
    let html_tmp = dir + "/spdf-html-render.html";
    let pdf_tmp = dir + "/spdf-html-render.pdf";

    let wrapped = css.wrap_html(html, opts);
    let w = write_bytes(html_tmp, bytes(wrapped));
    if w.is_err() {
        return err("spdf-html: cannot write temp file '" + html_tmp + "': " + string(w.unwrap_err()));
    }

    let a1 = attempt(browser_bin, html_tmp, pdf_tmp, list("--no-pdf-header-footer"));
    if a1["ok"] == true {
        return read_bytes(pdf_tmp);
    }
    let a2 = attempt(browser_bin, html_tmp, pdf_tmp, list("--print-to-pdf-no-header"));
    if a2["ok"] == true {
        return read_bytes(pdf_tmp);
    }
    let a3 = attempt(browser_bin, html_tmp, pdf_tmp, list());
    if a3["ok"] == true {
        return read_bytes(pdf_tmp);
    }
    return err("spdf-html: browser render failed (exit code " + string(a3["code"]) + "): " + string(a3["stderr"]));
}

/// Render HTML to a PDF file — spatie `Pdf::save($path)` parity.
/// ok(path) on success.
public fn save(html: string, path: string) {
    return save_opts(html, path, map());
}

/// Render HTML to a PDF file with print options (see htmlcss.page_css).
/// ok(path) on success.
public fn save_opts(html: string, path: string, opts: map) {
    let rendered = render(html, opts);
    if rendered.is_err() {
        return rendered;
    }
    try {
        write_bytes(path, rendered.unwrap());
    } catch (e) {
        return err("spdf-html: cannot write '" + path + "': " + string(e));
    }
    return ok(path);
}

/// Render HTML to PDF bytes in memory (temp PDF is removed afterwards).
public fn to_bytes(html: string) {
    return render(html, map());
}

/// Render HTML to PDF bytes in memory with print options.
public fn to_bytes_opts(html: string, opts: map) {
    return render(html, opts);
}

/// True when a usable Chromium-family browser is present on this machine.
public fn available() -> bool {
    return browserm.available();
}

/// Engine label ("chrome" / "msedge" / binary stem) of the resolved browser.
public fn browser_label() {
    return browserm.browser_label();
}
