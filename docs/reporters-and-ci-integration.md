# Test Reporters, CLI Reference & CI Integration Guide

Generate interactive offline HTML dashboards, canonical v1.0 JSON metrics, and spec-compliant JUnit XML artifacts from `kirana.testing` suites—locally or automatically inside GitHub Actions, GitLab CI, and Jenkins.

**KiranaReport** connects directly to `kirana.testing` (`TestSuite` / `TestRunner`) and `kirana test --json` output with **zero external CDNs, zero Python/Node runtimes, and full VM + Native AOT parity** across Windows, Linux, and macOS.

```mermaid
flowchart LR
    Suite["kirana.testing (TestSuite / TestRunner)"] --> Norm["normalize_report() -> Schema v1.0"]
    CLIJson["kirana test --json results.json"] --> Norm
    Norm --> Multi["MultiReporter / generate_reports()"]
    Multi --> HTML["HtmlReporter (Offline Dark/Light HTML)"]
    Multi --> JSON["JsonReporter (Canonical JSON v1.0)"]
    Multi --> JUnit["JUnitReporter (XML 1.0 + system-out)"]
    HTML --> Art["CI Artifacts (QA Dashboard)"]
    JUnit --> PR["PR Test Annotations (GitHub / GitLab / Jenkins)"]
    JSON --> Trend["Regression & Pass-Rate Analytics"]
```

---

## Public API Summary

Import all reporters and helpers from the top-level `kiranareport` package:

```kirana
from kiranareport import (
    HtmlReporter,
    JsonReporter,
    JUnitReporter,
    MultiReporter,
    generate_reports,
    normalize_report
)
```

| Symbol | Output | Return Value | Best Used For |
| :--- | :--- | :--- | :--- |
| `HtmlReporter` | Single-file `.html` | Written file path (`str`) | Interactive offline QA & executive dashboards |
| `JsonReporter` | Canonical `.json` (v1.0) | Written file path (`str`) | Pass-rate history, flake detection, custom analytics |
| `JUnitReporter` | XML 1.0 `.xml` | Written file path (`str`) | Native PR test annotations in GitHub Actions, GitLab CI, Jenkins |
| `MultiReporter` | Fan-out composite | List of written paths (`list`) | Attaching multiple reporters to `TestRunner.add_reporter(...)` |
| `generate_reports()` | 1–3 formats in one call | List of written paths (`list`) | Concise scripts and post-processing hooks |
| `normalize_report()` | In-memory `dict` (v1.0) | Normalized report `dict` | Custom reporters, quality gates, and schema assertions |

Every file-writing reporter automatically creates missing parent directories via `ensure_parent_dir(out_path)` using public `kirana.path` APIs.

---

## 1. `HtmlReporter` — Offline Interactive Dashboard

```kirana
HtmlReporter(out_path: str, title: str = "", description: str = "", tested_by: str = "")
```

Calling `.on_run_end(report) -> str` normalizes `report` and writes a **100% self-contained HTML5 dashboard** with inline CSS, inline SVG, and inline JavaScript.

### Dashboard Capabilities

- **7 Executive KPI Cards**: `Total Tests`, `Passed`, `Failed`, `Errored`, `Skipped`, `Pass Rate` (half-up rounded via `format_pct()`, e.g., `77.8%`; `0.0%` on empty runs), and total `Duration` in milliseconds.
- **Accurate SVG Distribution Bar**: `build_svg_bar()` renders a 1000-unit stacked `<svg>` bar (`#10b981` pass, `#f43f5e` fail, `#f59e0b` error, `#6366f1` skip) that never draws phantom segments for zero-count categories.
- **Instant Status Filter Pills**: Filter live across `All`, `Passed`, `Failed`, `Error`, and `Skipped`. Because all non-standard error states (`"errored"`, `"crash"`, `"timeout"`, etc.) canonicalize to `"error"`, the `Error` pill always matches the `Errored` KPI count.
- **Live Case-Name Search**: Combines substring filtering with the active status pill in real time.
- **Collapsible Suite Sections**: Click any suite header (or press `Enter` / `Space` when focused) to collapse or expand its test cases while preserving active filter states.
- **Light / Dark Theme Toggle**: Defaults to high-contrast dark mode with one-click switching.
- **XSS-Safe Terminal Log Drawers**: Captured `logs` and `error` messages render inside an escaped monospace pane with failures highlighted in rose red (`.term-err`).

```kirana
from kiranareport import HtmlReporter

path = HtmlReporter(
    "dist/reports/nightly.html",
    title="Core Engine Nightly Suite",
    description="Linux x86_64 Native AOT Verification",
    tested_by="GitHub Actions"
).on_run_end(raw_report)
print("HTML dashboard written to:", path)
```

---

## 2. `JsonReporter` — Canonical Structured Metrics

```kirana
JsonReporter(out_path: str, title: str = "", description: str = "", tested_by: str = "")
```

Normalizes `report` into schema version `"1.0"`, serializes it with `kirana.json.encode`, and writes UTF-8 JSON with a trailing newline to `out_path`.

```kirana
from kiranareport import JsonReporter

json_path = JsonReporter(
    "dist/reports/report.json",
    title="Core Engine Nightly Suite",
    tested_by="GitHub Actions"
).on_run_end(raw_report)
```

---

## 3. `JUnitReporter` — Spec-Compliant JUnit XML 1.0

```kirana
JUnitReporter(out_path: str, title: str = "")
```

Writes UTF-8 JUnit XML (`<testsuites>` -> `<testsuite>` -> `<testcase>`) compatible with major CI parsers:

- **Clamped Durations**: Negative durations clamp cleanly to `0`, formatted to exact 3-decimal seconds (e.g., `42 ms` -> `time="0.042"`, `-5 ms` -> `time="0.000"`).
- **XML 1.0 Control-Char Stripping**: `esc_xml()` strips illegal control characters (`0x00–0x08`, `0x0B`, `0x0C`, `0x0E–0x1F`), preserves `\t`, `\n`, and `\r`, and escapes `&`, `<`, `>`, `"`, `'`.
- **Captured Log Output**: When `case["logs"]` is non-empty, emits `<system-out>...</system-out>` inside `<testcase>` for both passing and failing tests.
- **Canonical Status Mapping**:
  - `"passed"` -> self-closing `<testcase ... />` (or `<testcase ...><system-out>...</system-out></testcase>` when logs exist)
  - `"skipped"` -> `<skipped message="..." />`
  - `"failed"` -> `<failure message="...">...</failure>`
  - `"error"` -> `<error message="...">...</error>`

### Example JUnit XML Output

```xml
<?xml version="1.0" encoding="UTF-8"?>
<testsuites name="Billing Suite" tests="3" failures="1" errors="0" skipped="1" time="0.014">
  <testsuite name="Payments" tests="3" failures="1" errors="0" skipped="1" time="0.014">
    <testcase classname="Payments" name="calculates tax accurately" time="0.002"><system-out>Computing 18% GST on subtotal=100</system-out></testcase>
    <testcase classname="Payments" name="gpu benchmark" time="0.000"><skipped message="skipped in unit suite" /></testcase>
    <testcase classname="Payments" name="currency rounding" time="0.012"><failure message="expected 118, got 117">expected 118, got 117</failure></testcase>
  </testsuite>
</testsuites>
```

---

## 4. `MultiReporter` & `generate_reports()`

### `MultiReporter(reporters: list)`

Dispatches one `on_run_end(report)` call across multiple reporters and returns all generated file paths:

```kirana
from kiranareport import HtmlReporter, JsonReporter, JUnitReporter, MultiReporter

multi = MultiReporter([
    HtmlReporter("dist/reports/report.html", "Billing Suite", "PR Verification", "CI"),
    JsonReporter("dist/reports/report.json"),
    JUnitReporter("dist/reports/junit.xml")
])
paths = multi.on_run_end(report)
```

### `generate_reports()`

Emits any combination of HTML, JSON, and JUnit XML in a single call. Empty paths (`""`) are skipped:

```kirana
from kiranareport import generate_reports

written = generate_reports(
    report,
    html_path="dist/reports/report.html",
    json_path="dist/reports/report.json",
    junit_path="dist/reports/junit.xml",
    title="Release Candidate Suite",
    description="Full regression run",
    tested_by="Release Bot"
)
```

---

## 5. Integrating with `kirana.testing`

```kirana
# kirana: language=en
from kirana.testing import (
    TestSuite, TestRunner,
    assert_eq, assert_almost_eq, assert_gt, assert_true, assert_raises_msg
)
from kiranareport import HtmlReporter, JsonReporter, JUnitReporter, MultiReporter

def test_arithmetic(suite):
    suite.log("Verifying integer and floating-point tolerances")
    assert_eq(21 * 2, 42)
    assert_almost_eq(3.14159, 3.1416, 0.001)

def main():
    math_suite = TestSuite("Math & Assertions", "Core numeric verification")
    math_suite.before_all(lambda: math_suite.log("Suite setup started"))
    math_suite.after_all(lambda: math_suite.log("Suite teardown finished"))

    math_suite.test("exact and float assertions", lambda: test_arithmetic(math_suite))
    math_suite.test("error message verification", lambda: assert_raises_msg(lambda: assert_eq(1, 2), "expected 2, got 1"))
    math_suite.subtest("squares grow strictly", [2, 4, 6], lambda n: assert_gt(n * n, n))
    math_suite.skip("gpu stress benchmark", "requires discrete GPU runner")
    math_suite.skip_if(false, "fast path check", "enabled on CI", lambda: assert_true(true))

    runner = TestRunner("Core Verification Suite", "PR CI Run", "GitHub Actions")
    runner.add(math_suite)
    runner.add_reporter(MultiReporter([
        HtmlReporter("dist/reports/report.html", "Core Verification Suite", "Offline HTML Dashboard", "GitHub Actions"),
        JsonReporter("dist/reports/report.json"),
        JUnitReporter("dist/reports/junit.xml")
    ]))

    # Pass true (default) to fail the process on any failure, or false to inspect report first
    report = runner.run(false)
    print("Total:", report["summary"]["total"], "Passed:", report["summary"]["passed"])

main()
```

---

## 6. Standalone CLI Reference (`kiranareport`)

Use the standalone `kiranareport` binary (downloaded from [GitHub Releases](https://github.com/rvanveshana/kiranareport/releases) or compiled from this repo with `kirana build`) to convert the JSON output of `kirana test --json <results.json>` into HTML, canonical JSON, or JUnit XML.

> **From source:** If you haven't built the native `kiranareport` executable yet, you can run `kiranareport`'s own CLI entrypoint directly inside this repository via `kirana run cli/main.krn -- <args...>`.

### Options & Behavior

| Option | Default | Behavior |
| :--- | :--- | :--- |
| `<input.json>` | *(required)* | Input JSON report path; accepted in **any position** before or after flags |
| `--html <path>` | `dist/reports/report.html` *only when `--json` and `--junit` are omitted* | Output path for single-file interactive HTML dashboard; accepts `--html=path` |
| `--json <path>` | `""` (skipped) | Output path for canonical v1.0 JSON report; accepts `--json=path` |
| `--junit <path>` | `""` (skipped) | Output path for JUnit XML 1.0 report; accepts `--junit=path` |
| `--title <text>` | Input metadata | Overrides report title; accepts `--title=...` |
| `--description <text>` | Input metadata | Overrides report subtitle / description; accepts `--description=...` |
| `--tested-by <text>` | Input metadata | Overrides runner / author label; accepts `--tested-by=...` |
| `--help`, `-h` | — | Prints CLI usage and exits with `0` |
| `--` | — | Ends option parsing so filenames starting with `-` can be passed positionally |

### CLI Examples

```bash
# Default HTML output (writes dist/reports/report.html)
kiranareport .kirana/artifacts/results.json

# Flags before input path; emits JUnit XML ONLY (does NOT overwrite dist/reports/report.html)
kiranareport --junit dist/reports/junit.xml .kirana/artifacts/results.json

# All three formats with inline --flag=value syntax
kiranareport .kirana/artifacts/results.json \
  --html=dist/reports/report.html \
  --json=dist/reports/report.json \
  --junit=dist/reports/junit.xml \
  --title="Nightly Build" \
  --tested-by="GitHub Actions"
```

### Exit Codes

- `0`: Reports generated successfully or `--help` displayed.
- `1`: Unknown flag, missing flag value, missing `<input.json>`, file not found, malformed JSON, or invalid report schema (non-object JSON or missing `suites` array).

---

## 7. GitHub Actions CI Integration (JUnit PR Annotations + HTML Artifacts)

The workflow below executes your KiranaLang tests, renders HTML, JSON, and JUnit XML **even when tests fail** (`if: always()`), posts inline JUnit failure summaries on Pull Requests, uploads the offline HTML dashboard as an artifact, and enforces a red build on failures:

```yaml
name: Test & Publish KiranaReport

on:
  push:
    branches: [main]
  pull_request:

permissions:
  contents: read
  checks: write
  pull-requests: write

jobs:
  test-and-report:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout Repository
        uses: actions/checkout@v4

      - name: Run KiranaLang Tests (JSON Output)
        id: run_tests
        continue-on-error: true
        run: |
          mkdir -p .kirana/artifacts dist/reports
          kirana test --json .kirana/artifacts/results.json

      - name: Generate HTML, JSON & JUnit XML Reports
        if: always() && hashFiles('.kirana/artifacts/results.json') != ''
        run: |
          kiranareport .kirana/artifacts/results.json \
            --html dist/reports/report.html \
            --json dist/reports/report.json \
            --junit dist/reports/junit.xml \
            --title "${{ github.repository }} CI Report" \
            --description "Branch: ${{ github.ref_name }} | Commit: ${{ github.sha }}" \
            --tested-by "GitHub Actions"

      - name: Publish JUnit Test Summary to Pull Request
        if: always() && hashFiles('dist/reports/junit.xml') != ''
        uses: mikepenz/action-junit-report@v4
        with:
          report_paths: 'dist/reports/junit.xml'
          check_name: 'KiranaLang Test Results'
          fail_on_failure: false

      - name: Upload Interactive HTML, JSON & JUnit Artifacts
        if: always() && hashFiles('dist/reports/report.html') != ''
        uses: actions/upload-artifact@v4
        with:
          name: kiranareport-artifacts
          path: |
            dist/reports/report.html
            dist/reports/report.json
            dist/reports/junit.xml
          retention-days: 30

      - name: Enforce Test Exit Status
        if: steps.run_tests.outcome == 'failure'
        run: exit 1
```

> [!IMPORTANT]
> Pairing `continue-on-error: true` on the test step with an explicit exit check at the end ensures reviewers always receive the interactive `report.html` dashboard and JUnit PR annotations on failing builds while still blocking broken merges.

---

## Next Steps

- Dive into the canonical schema, XSS/XML security layers, and SVG bar math in [Architecture & Canonical Schema](architecture.md).
- Explore production CI/CD and enterprise QA patterns in [Use Cases & Advantages](use-cases-and-advantages.md).
- Browse every class and helper signature in the [API Reference](../api/kiranareport/).
