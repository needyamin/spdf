// test_html_detect.mt — browser discovery: candidate probing, ordering,
// actionable errors. Browser-dependent checks skip when no browser exists.
import "src/browser" as browserm;

fn check(cond: bool, msg: string) {
    if not cond {
        throw "FAIL: " + msg;
    }
}

fn main() {
    // empty candidate list -> actionable error naming the env override
    let empty_res = browserm.find_browser_from(list());
    check(empty_res.is_err(), "empty candidate list errs");
    check(string(empty_res.unwrap_err()).contains("SPID3R_PDF_BROWSER"),
        "error mentions SPID3R_PDF_BROWSER");

    // a candidate that cannot execute is skipped; the working one is picked
    let usable = browserm.find_browser();
    if usable.is_err() {
        println("test_html_detect: browser-dependent checks skipped (no browser; set SPID3R_PDF_BROWSER)");
        return;
    }
    let good = usable.unwrap();

    let picked = browserm.find_browser_from(list("definitely/not/a/browser.exe", good));
    check(picked.is_ok(), "broken candidate skipped, working one picked");
    check(picked.unwrap() == good, "picked candidate is the working one");

    // first working candidate wins, even with duplicates
    let dup = browserm.find_browser_from(list(good, good));
    check(dup.is_ok(), "duplicate candidates probe ok");
    check(dup.unwrap() == good, "first working candidate wins with duplicates");

    // engine label derives chrome / msedge / binary stem from the path
    let lbl = browserm.browser_label();
    check(lbl.is_ok(), "browser_label ok when browser found");
    let name = lbl.unwrap();
    check(name.len() > 0, "label is a non-empty binary stem");

    println("test_html_detect: all passed");
}
