# How to Customize the HTML Dashboard

Configure report titles, environment metadata, failure inspection, timing breakdowns, Light/Dark viewing, and custom styling for offline KiranaReport HTML dashboards.

`HtmlReporter` generates a single, self-contained HTML5 file with embedded CSS, pure-SVG graphics, and vanilla JavaScript. You can tailor its header metadata directly from the CLI or API, use its built-in interactive controls during triage, or compose a custom HTML wrapper from KiranaReport's theme primitives.

## Setting Title, Description, and Tester Metadata

Every dashboard header renders three metadata fields:

- **Title (`<h1>` and `<title>`):** Defaults to `report["metadata"]["title"]`, or `"Kirana Test Report"` when absent.
- **Description (left side of `.meta`):** Defaults to `report["metadata"]["description"]`, or omitted cleanly (with no dangling `·` separator) when empty.
- **Tested by (`Tested by <label>` in `.meta`):** Defaults to `report["metadata"]["tested_by"]`, or `"KiranaLang"` when absent.

Override them on the CLI:

```bash
kiranareport .kirana/artifacts/results.json \
  --html dist/reports/release-v1.4.html \
  --title "Payments Core v1.4.0" \
  --description "Ubuntu 24.04 x86_64 Native AOT" \
  --tested-by "Release Engineering"
```

Or pass them when instantiating `HtmlReporter` or calling `generate_reports()`:

```kirana
from kiranareport import HtmlReporter

HtmlReporter(
    "dist/reports/release-v1.4.html",
    title="Payments Core v1.4.0",
    description="Ubuntu 24.04 x86_64 Native AOT",
    tested_by="Release Engineering"
).on_run_end(report)
```

All metadata strings pass through `esc_html()`, so characters like `<`, `>`, `&`, `"`, and `'` in branch names, commit subjects, or author handles render safely as literal text.

## Switching Between Dark and Light Themes

The dashboard defaults to dark mode (`:root` variables in `html_theme.krn`) and includes a **Toggle Light / Dark** button in the top-right header. Clicking it executes `toggleTheme()`, toggling `document.documentElement.dataset.theme` between `'light'` and `'dark'`.

- Use **Dark mode** (default) for screen triage and reading monospace `.term` log panes.
- Switch to **Light mode** before capturing screenshots for release tickets, audit packets, or PDF printouts.

## Reading Failure Messages and Diagnostic Logs

Each test case renders inside a `.case` row. When a case has captured `logs` (from `suite.log(...)`) or a non-empty `error` string, `HtmlReporter` adds a monospace terminal drawer (`.term`) directly underneath the case title:

- Captured log lines render in light blue (`#d1e4ff`) preserving newlines and indentation (`white-space: pre-wrap`).
- The case's `error` string renders at the end of the drawer inside `<span class='term-err'>` in rose red (`#fda4af`), making assertion mismatches (`AssertionError: expected 2, got 1`) or skip reasons stand out immediately.
- Passing cases with empty `logs` omit the `.term` block to keep large suites compact.

To surface rich failure context inside the drawer—such as expected vs. actual payloads or HTTP status codes—log structured lines right before asserting:

```kirana
suite.test("parses webhook signature", lambda: (
    suite.log("header: t=1767164000,v1=deadbeef"),
    suite.log("expected_status: 200"),
    assert_eq(resp_status, 200, "webhook rejected valid HMAC")
))
```

## Reviewing Timing Breakdowns

Execution time is surfaced at three levels, all clamped to non-negative integer milliseconds:

1. **Run total:** The **Duration** KPI card (`summary["duration_ms"]`, shown as `<n>ms`).
2. **Suite rollup:** The right side of every `.suite-hdr` bar displays `<passed> pass · <failed> fail · <errored> err · <skipped> skip · <duration_ms> ms`.
3. **Per-case duration:** The right side of each `.case-top` row shows `<duration_ms> ms` in monospace font (`.dur`).

To isolate slow or failing cases in large runs:

1. Click a status filter pill (**Failed**, **Error**, **Skipped**, or **Passed**).
2. Type a substring into the **Filter test cases...** search box (`#q`); search matches case names case-insensitively and combines with the active status pill.
3. Click any suite header (or focus it and press `Enter` or `Space`) to collapse suites you have already verified.

## Sharing Dashboards Offline

Because `report.html` embeds `report_css()`, `build_svg_bar()`, and `report_js()` inline with zero CDN links and system-native font stacks, you can:

- Attach the single `.html` file directly to Jira tickets, release emails, or compliance archives.
- Open it via `file://` on an air-gapped machine with no internet access and no local HTTP server.
- Archive it in CI artifact storage (`actions/upload-artifact`, GitLab artifacts, Jenkins `archiveArtifacts`) without worrying about broken relative asset paths.

## Building a Custom-Branded HTML Reporter

If you want to adjust colors, add a company banner, or default to Light mode on load, reuse KiranaReport's public `normalize_report()`, `report_css()`, `build_svg_bar()`, `report_js()`, `esc_html()`, and `format_pct()` helpers inside your own reporter class.

The example below wraps `HtmlReporter` and injects a CSS variable override block so the report opens with a custom brand accent and light theme by default:

```kirana
# kirana: language=en
from kirana.path import read_text, write_text
from kiranareport import HtmlReporter

class BrandedHtmlReporter:
    def __init__(out_path: str, title: str = "", description: str = "", tested_by: str = ""):
        self._inner = HtmlReporter(out_path, title, description, tested_by)
        self.out_path = out_path

    def on_run_end(report: dict) -> str:
        path = self._inner.on_run_end(report)
        html = read_text(path)
        # Default to light theme and customize pass/skip accent tokens
        html = html.replace("<html lang='en'>", "<html lang='en' data-theme='light'>")
        override = "<style>:root{--pass:#059669;--skip:#4f46e5;}</style></head>"
        html = html.replace("</head>", override)
        write_text(path, html)
        return path
```

This keeps all XSS escaping, SVG rounding, filtering, and suite collapse logic intact while letting you override any of the 11 CSS custom properties (`--bg`, `--surface`, `--surface2`, `--border`, `--text`, `--muted`, `--pass`, `--fail`, `--err`, `--skip`, `--term`).

## Related Guides

- [Offline HTML Design](../topics/offline-html-design.md)
- [Architecture and Pipeline](../topics/architecture-and-pipeline.md)
- [CLI Reference](../reference/cli.md)
