# spdf v0.2.0 — HTML→PDF bridge (spatie/laravel-pdf-style, optional) — PLAN

Date: 2026-12-06 · Status: approved for implementation

## Goal

Let spdf users render HTML to PDF the way `spatie/laravel-pdf` does — **optionally**.
Core spdf stays pure (zero deps, no exec); the HTML bridge activates only when called
and degrades gracefully when no browser is available.

- Like spatie: `html in → PDF out`, backgrounds/landscaping via options.
- Unlike spatie: no Node/Puppeteer — Spid3r execs the browser binary directly
  (house pattern: Connectivity execs curl/netsh, no shell ever).

## Non-goals (v0.2.0)

- No mixing of HTML pages into native spdf documents (needs image embedding; the
  natural path is Chrome screenshot → JPEG → DCTDecode in a later version).
- No CSS layout engine in pure Spid3r — Chrome does rendering.
- Not available under WASM/sandbox targets (no process execution there).

## Architecture

```
html + opts ──► wrap_html (inject @page CSS + charset skeleton for fragments)
            ──► temp file: <TEMP>/spdf-html-render.html (fixed name, overwritten)
            ──► exec_capture(browser, [--headless=new --disable-gpu
                     --print-to-pdf=<TEMP>/spdf-html-render.pdf
                     --no-pdf-header-footer file:///<html>])
            ──► read_bytes + optional remove_file + Result(bytes)
```

### Modules

1. **src/browser.mt** — discovery + execution
   - `find_browser_from(candidates: list) -> Result(string)` — pure/testable: probe
     candidates in order; each must pass `exec_capture(bin, ["--version"], null)` with
     code 0. Direct binary path only, never a shell.
   - `find_browser() -> Result(string)` — candidate list by platform:
     - env `SPID3R_PDF_BROWSER` (absolute path) first
     - Windows: chrome.exe in Program Files / Program Files (x86) / LocalAppData,
       then msedge.exe (Edge ships with Windows, reliable fallback)
     - macOS: /Applications/Google Chrome.app/.../MacOS/Google Chrome, Chromium
     - Linux PATH: google-chrome, google-chrome-stable, chromium, chromium-browser, msedge
   - `available() -> bool`, `browser_label() -> Result(string)` (e.g. "chrome", "msedge")

2. **src/htmlcss.mt** — options → CSS (pure, unit-testable)
   - `page_css(opts: map) -> string` — `@page { size: <size>[ landscape]; margin: <m> }`
     plus `* { -webkit-print-color-adjust: exact !important; print-color-adjust: exact !important; }`
     when opts["background"] != false.
   - opts: `"size"` ("A4" default; "Letter"/"Legal"/"A3"/"A5" or custom like "210mm 297mm"),
     `"landscape"` (bool, default false), `"margin"` (CSS margin, default "12mm"),
     `"background"` (bool, default true).
   - `wrap_html(html: string, opts: map) -> string` — if the input lacks `<head>`,
     wrap in a UTF-8 skeleton; inject `<style>` with page_css into the head.

3. **src/html.mt** — public bridge API
   - `save(html: string, path: string) -> Result(string)` — spatie `->save($path)` parity
   - `save_opts(html: string, path: string, opts: map) -> Result(string)`
   - `bytes(html: string) -> Result(bytes)` / `bytes_opts(html, opts) -> Result(bytes)`
     — render to temp, read, best-effort remove of the temp pdf
   - Errors are actionable: no browser → "no Chromium browser found (set SPID3R_PDF_BROWSER)";
     non-zero browser exit → include stderr tail.

### Facade (src/lib.mt)

`pdf_html_available`, `pdf_html_browser`, `pdf_html_save`, `pdf_html_save_opts`,
`pdf_html_bytes`, `pdf_html_bytes_opts` — flat re-exports, netstack style.

### Manifest / docs

- spider.toml → `version = "0.2.0"`
- README: new "HTML rendering (optional)" section: requirements (Chrome/Edge),
  desktop-targets-only note, example, spatie-parity note; roadmap renumber
  (JPEG → 0.3.0, reader-lite → 0.4.0).

## Chrome flag verification (empirical, bring-up step)

- `--headless=new --print-to-pdf` + `--no-pdf-header-footer` on installed Chrome/Edge;
  if the header flag is rejected by the installed version, fall back to
  `--print-to-pdf-no-header`, and if both fail render with defaults (document it).

## Temp strategy

Fixed file names in TEMP (`spdf-html-render.html/.pdf`) overwritten per call — no
accumulation, no delete-required correctness. TEMP via `env("TEMP")` (Windows) /
`env("TMPDIR")` (unix), fallback "/tmp". `env()` returns an **Option** (is_some/unwrap).

## Test strategy

- `tests/test_html_css.mt` — pure: page_css/wrap_html output (no browser needed).
- `tests/test_html_detect.mt` — find_browser_from with explicit candidate lists:
  picks first working candidate, skips broken, errs on empty list with actionable message.
- `tests/test_html_render.mt` — guarded: skip (pass with note) when no browser.
  When available: save() a minimal styled HTML → structural checks (%PDF-1.7 prefix,
  size > 500 bytes) and a landscape/opts render.
- Lead verification: pypdf strict parse of rendered files incl. landscape page size.

## Risks & mitigations

| Risk | Mitigation |
|---|---|
| No browser installed | Actionable error + `pdf_html_available()` for capability checks |
| Chrome flag differences across versions | Empirical bring-up + fallback flag order |
| Non-ASCII HTML | UTF-8 charset skeleton; write temp file as UTF-8 text |
| Browser hangs | Document; timeouts are an exec_capture concern (accepted for v0.2) |
| Shell injection | None — direct binary path, args as list (Connectivity rule) |
