// browser.mt — Chromium-family browser discovery for the HTML→PDF bridge.
//
// The browser binary is executed DIRECTLY by absolute path or PATH name —
// no shell interpreter, arguments passed as a list (house Connectivity
// rule). Every candidate must survive a `--version` probe (exit code 0)
// before it is considered usable, so a stale install path never wins over
// a working fallback.

/// Probe candidates in order; ok(path) for the first one whose `--version`
/// exits 0. An empty or all-dead list errs with an actionable message.
public fn find_browser_from(candidates: list) {
    for cand in candidates {
        let bin = string(cand).trim();
        if len(bin) > 0 {
            let probe = exec_capture(bin, list("--version"), null);
            if probe.is_ok() {
                let cap = probe.unwrap();
                if int(cap["code"]) == 0 {
                    return ok(bin);
                }
            }
        }
    }
    return err("no usable Chromium-family browser found (set SPID3R_PDF_BROWSER to the full path of a Chrome/Edge/Chromium binary)");
}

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

/// Host OS: "windows", "macos" or "linux" (same detection order as the
/// Connectivity package: env override first, then `uname`).
fn host_os() -> string {
    let win = env("OS");
    if win.is_some() {
        let w = string(win.unwrap()).lower();
        if w.contains("windows") {
            return "windows";
        }
    }
    let u = exec_capture("uname", list("-s"), null);
    if u.is_ok() {
        let cap = u.unwrap();
        if int(cap["code"]) == 0 {
            let s = string(cap["stdout"]).trim().lower();
            if s.contains("darwin") {
                return "macos";
            }
            if s.contains("linux") {
                return "linux";
            }
        }
    }
    return "linux";
}

/// Install-location candidates per platform, in probe order. Chrome first,
/// then Edge (ships with Windows, reliable fallback). Unix names are
/// resolved from PATH by exec_capture itself.
fn platform_candidates(os_name: string) -> list {
    let cands = list();
    if os_name == "windows" {
        cands.push("C:/Program Files/Google/Chrome/Application/chrome.exe");
        cands.push("C:/Program Files (x86)/Google/Chrome/Application/chrome.exe");
        let local = env_text("LOCALAPPDATA");
        if len(local) > 0 {
            cands.push(local.replace("\\", "/") + "/Google/Chrome/Application/chrome.exe");
        }
        cands.push("C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe");
        cands.push("C:/Program Files/Microsoft/Edge/Application/msedge.exe");
    } elif os_name == "macos" {
        cands.push("/Applications/Google Chrome.app/Contents/MacOS/Google Chrome");
        cands.push("/Applications/Chromium.app/Contents/MacOS/Chromium");
    } else {
        cands.push("google-chrome");
        cands.push("google-chrome-stable");
        cands.push("chromium");
        cands.push("chromium-browser");
        cands.push("msedge");
    }
    return cands;
}

/// Resolve a usable browser: env override SPID3R_PDF_BROWSER wins, then
/// platform install locations / PATH names.
public fn find_browser() {
    let forced = env_text("SPID3R_PDF_BROWSER");
    if len(forced) > 0 {
        let from_env = find_browser_from(list(forced));
        if from_env.is_ok() {
            return from_env;
        }
        return err("SPID3R_PDF_BROWSER is set but not usable: '" + forced + "' (its `--version` probe failed)");
    }
    return find_browser_from(platform_candidates(host_os()));
}

/// True when a usable Chromium-family browser is present on this machine.
public fn available() -> bool {
    return find_browser().is_ok();
}

/// Human-facing engine name derived from the resolved path:
/// "chrome", "msedge", or the binary stem for other builds.
fn label_from_path(path: string) -> string {
    let p = path.replace("\\", "/").lower();
    if p.contains("msedge") {
        return "msedge";
    }
    if p.contains("chrome") {
        return "chrome";
    }
    let parts = p.split("/");
    let stem = string(parts[parts.len() - 1]);
    let dot = stem.index_of(".");
    if dot > 0 {
        return stem.slice(0, dot);
    }
    return stem;
}

/// Engine label ("chrome" / "msedge" / binary stem) for the resolved browser.
public fn browser_label() {
    let found = find_browser();
    if found.is_err() {
        return found;
    }
    return ok(label_from_path(found.unwrap()));
}
