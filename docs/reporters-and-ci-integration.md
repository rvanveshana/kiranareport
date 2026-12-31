# Test Reporters, Canonical Schema & CI Integration Guide

Generate interactive offline HTML dashboards, canonical v1.0 JSON metrics, and JUnit XML artifacts from `kirana.testing` suites and publish them automatically in GitHub Actions.

**KiranaReport** connects directly to `kirana.testing` (`TestSuite` and `TestRunner`) as well as `kirana test --json` output to emit three synchronized report formats—with **zero external CDNs, zero Node.js/Python dependencies, and full VM + Native AOT parity**.

```mermaid
flowchart LR
    Suite["kirana.testing (TestSuite / TestRunner)"] --> Norm["normalize_report() -> Schema v1.0"]
    CLIJson["kirana test --json results.json"] --> Norm
    Norm --> Multi["MultiReporter / generate_reports()"]
    Multi --> HTML["HtmlReporter (Offline Dark/Light HTML)"]
    Multi --> JSON["JsonReporter (Normalized JSON v1.0)"]
    Multi --> JUnit["JUnitReporter (JUnit XML)"]
    HTML --> Art["GitHub Actions Artifacts (QA Dashboard)"]
    JUnit --> PR["PR Test Annotations (GitHub / GitLab / Jenkins)"]
    JSON --> Trend["Regression & Pass-Rate Analytics"]
```

---

## Reporter Classes & Helpers Overview

Import all reporters and convenience helpers from the top-level `kiranareport` module:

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

| Symbol | Output Format | Return Value | Best Use Case |
| :--- | :--- | :--- | :--- |
| `HtmlReporter` | Single-file `.html` | Written file path (`str`) | Interactive offline QA & executive dashboards with filter pills and logs |
| `JsonReporter` | Canonical `.json` (v1.0) | Written file path (`str`) | Historical trend tracking, flake detection, custom CI dashboards |
| `JUnitReporter` | Standard `.xml` | Written file path (`str`) | Native test summaries in GitHub Actions, GitLab CI, Jenkins, Azure DevOps |
| `MultiReporter` | Composite fan-out | List of written paths (`list`) | Attach multiple reporters to `TestRunner.add_reporter(...)` |
| `generate_reports()` | 1–3 formats in one call | List of written paths (`list`) | Zero-boilerplate script or CLI post-processing |
| `normalize_report()` | In-memory `dict` (v1.0) | Normalized report `dict` | Custom reporters, assertions, or programmatic quality gates |

Every file-writing reporter automatically creates missing parent directories via `ensure_parent_dir(out_path)` before writing.

---

## 1. `HtmlReporter` — Offline Interactive Dashboard

```kirana
HtmlReporter(out_path: str, title: str = "", description: str = "", tested_by: str = "")
```

Calling `.on_run_end(report) -> str` normalizes `report` and writes a **100% self-contained single-file HTML5 dashboard** with inline CSS, inline SVG, and inline JavaScript (zero CDN calls—opens cleanly on air-gapped machines and downloaded CI artifacts).

### Built-In Dashboard Features

- **7 Executive KPI Cards**: `Total Tests`, `Passed`, `Failed`, `Errored`, `Skipped`, `Pass Rate` (formatted to one decimal digit via `format_pct()`, e.g., `95.5%`), and total `Duration` in milliseconds.
- **Pure-SVG Proportional Distribution Bar**: `build_svg_bar()` renders a crisp 1000-unit stacked `<svg>` bar colored by status (`#10b981` pass, `#f43f5e` fail, `#f59e0b` error, `#6366f1` skip).
- **Instant Status Filter Pills**: Filter test cases live across `All`, `Passed`, `Failed`, `Error`, and `Skipped` without reloading.
- **Live Case-Name Search**: Type in the search box (`Filter test cases...`) to combine text matching with the active status pill.
- **Light / Dark Theme Toggle**: Defaults to a high-contrast dark theme with one-click `Toggle Light / Dark` switching.
- **Dark Terminal Log & Error Drawers**: Any test case with captured `logs` or an `error` message renders an escaped monospace terminal pane with failure messages highlighted in rose red (`.term-err`).

```kirana
from kiranareport import HtmlReporter

rep = HtmlReporter(
    "dist/reports/nightly.html",
    title="Core Engine Nightly Suite",
    description="Windows x64 Native AOT Verification",
    tested_by="GitHub Actions"
)
written_path = rep.on_run_end(raw_report)
print("HTML dashboard written to:", written_path)
```

---

## 2. `JsonReporter` — Canonical Structured Metrics

```kirana
JsonReporter(out_path: str, title: str = "", description: str = "", tested_by: str = "")
```

Calling `.on_run_end(report) -> str` normalizes the report into the canonical **v1.0 schema**, encodes it with `kirana.json.encode`, and writes UTF-8 JSON (with a trailing newline) to `out_path`.

```kirana
from kiranareport import JsonReporter

json_path = JsonReporter(
    "dist/reports/report.json",
    title="Core Engine Nightly Suite",
    tested_by="GitHub Actions"
).on_run_end(raw_report)
```

---

## 3. `JUnitReporter` — CI-Native JUnit XML

```kirana
JUnitReporter(out_path: str, title: str = "")
```

Calling `.on_run_end(report) -> str` normalizes the report and emits standard UTF-8 JUnit XML (`<testsuites>` -> `<testsuite>` -> `<testcase>`):

- Converts integer millisecond durations into exact 3-decimal second strings (e.g., `42 ms` -> `time="0.042"`, `1205 ms` -> `time="1.205"`).
- XML-escapes (`&`, `<`, `>`, `"`, `'`) all suite names, test names, and error messages via `esc_xml()`.
- Maps statuses to standard JUnit child tags:
  - `"passed"` -> self-closing `<testcase classname="..." name="..." time="..." />`
  - `"skipped"` -> `<skipped message="..." />`
  - `"failed"` -> `<failure message="...">...</failure>`
  - any other status (`"error"` / `"errored"`) -> `<error message="...">...</error>`

### Example JUnit XML Output

```xml
<?xml version="1.0" encoding="UTF-8"?>
<testsuites name="Billing Suite" tests="3" failures="1" errors="0" skipped="1" time="0.014">
  <testsuite name="Payments" tests="3" failures="1" errors="0" skipped="1" time="0.014">
    <testcase classname="Payments" name="adds tax cleanly" time="0.002" />
    <testcase classname="Payments" name="gpu benchmark" time="0.000"><skipped message="skipped in unit suite" /></testcase>
    <testcase classname="Payments" name="currency rounding" time="0.012"><failure message="expected 118, got 117">expected 118, got 117</failure></testcase>
  </testsuite>
</testsuites>
```

---

## 4. `MultiReporter` & `generate_reports()`

### `MultiReporter(reporters: list)`

Fans out a single `on_run_end(report)` invocation to any list of reporter objects implementing `.on_run_end(report)` and returns a `list` of all generated file paths. This is the recommended way to attach multiple output formats to `kirana.testing.TestRunner`.

```kirana
from kiranareport import HtmlReporter, JsonReporter, JUnitReporter, MultiReporter

multi = MultiReporter([
    HtmlReporter("dist/reports/report.html", "Billing Suite", "PR Verification", "CI"),
    JsonReporter("dist/reports/report.json"),
    JUnitReporter("dist/reports/junit.xml")
])
paths = multi.on_run_end(report)
```

### `generate_reports()` — One-Call Convenience Helper

When you already have a report dictionary (for example, decoded from `kirana test --json` or returned by `suite.to_report()`), `generate_reports()` emits any combination of HTML, JSON, and JUnit XML in one call. Any path left as `""` is skipped.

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
for p in written:
    print("Wrote:", p)
```

---

## Canonical v1.0 Report JSON Schema (`normalize_report`)

All three reporters pass input dictionaries through `normalize_report(report, title="", description="", tested_by="")` before rendering. This guarantees consistent totals, metadata defaults, and status classification regardless of whether input came from `TestSuite.to_report()`, `TestRunner.run()`, `kirana test --json`, or a custom test harness.

### Normalization Rules

1. **Metadata override precedence**: Explicit arguments (`title`, `description`, `tested_by`) take precedence over `report["metadata"]`, which falls back to `"Kirana Test Report"`, `""`, and `"KiranaLang"`. `generated_ms` is populated automatically via `kirana.time.now_ms()`.
2. **Status classification**:
   - `"passed"` increments `passed`
   - `"failed"` increments `failed`
   - `"skipped"` increments `skipped`
   - **Any other status** (e.g., `"error"`, `"errored"`, `"timeout"`) increments `errored`
3. **Pass-rate calculation**: `pass_rate_pct = (passed * 100.0) / total` when `total > 0`, or `100.0` when `total == 0`.
4. **Duration rollup**: Suite `duration_ms` is the exact sum of its cases' integer `duration_ms` values; top-level `summary.duration_ms` is the exact sum across all suites.

### Exact v1.0 JSON Schema Example

```json
{
  "schema_version": "1.0",
  "metadata": {
    "title": "KiranaReport Self-Test",
    "description": "Offline Interactive HTML Dashboard",
    "tested_by": "Kirana CI",
    "generated_ms": 1767164000123
  },
  "summary": {
    "total": 9,
    "passed": 7,
    "failed": 1,
    "errored": 0,
    "skipped": 1,
    "pass_rate_pct": 77.77777777777777,
    "duration_ms": 14
  },
  "suites": [
    {
      "name": "Math & Assertions",
      "description": "Core numeric and collection assertions",
      "total": 7,
      "passed": 6,
      "failed": 0,
      "errored": 0,
      "skipped": 1,
      "duration_ms": 10,
      "cases": [
        {
          "name": "exact and float assertions",
          "suite": "Math & Assertions",
          "status": "passed",
          "duration_ms": 4,
          "error": "",
          "logs": [
            "Checking integer, float, and comparison assertions"
          ]
        },
        {
          "name": "gpu benchmark",
          "suite": "Math & Assertions",
          "status": "skipped",
          "duration_ms": 0,
          "error": "skipped in unit suite",
          "logs": []
        }
      ]
    },
    {
      "name": "Reporter Diagnostics",
      "description": "Verifies failed & errored status rendering",
      "total": 2,
      "passed": 1,
      "failed": 1,
      "errored": 0,
      "skipped": 0,
      "duration_ms": 4,
      "cases": [
        {
          "name": "intentional assertion fail",
          "suite": "Reporter Diagnostics",
          "status": "failed",
          "duration_ms": 3,
          "error": "sample mismatch: expected 99, got 10",
          "logs": []
        }
      ]
    }
  ]
}
```

### Schema Field Reference

| Path | Type | Default / Derivation |
| :--- | :--- | :--- |
| `schema_version` | `string` | Always `"1.0"` |
| `metadata.title` | `string` | Override arg -> `report.metadata.title` -> `"Kirana Test Report"` |
| `metadata.description` | `string` | Override arg -> `report.metadata.description` -> `""` |
| `metadata.tested_by` | `string` | Override arg -> `report.metadata.tested_by` -> `"KiranaLang"` |
| `metadata.generated_ms` | `int` | Generation epoch timestamp from `kirana.time.now_ms()` |
| `summary.total` | `int` | `passed + failed + errored + skipped` |
| `summary.passed` / `failed` / `errored` / `skipped` | `int` | Summed across all suites |
| `summary.pass_rate_pct` | `float` | `100.0` if `total == 0`, else `(passed * 100.0) / total` |
| `summary.duration_ms` | `int` | Total elapsed milliseconds across all suites |
| `suites[].name` / `description` | `string` | Defaults to `"Suite"` and `""` |
| `suites[].cases[].name` / `suite` | `string` | Defaults to `"unnamed"` and parent suite name (or `"default"`) |
| `suites[].cases[].status` | `string` | Defaults to `"passed"` (`"passed"`, `"failed"`, `"skipped"`, or error status) |
| `suites[].cases[].duration_ms` | `int` | Defaults to `0` |
| `suites[].cases[].error` | `string` | Failure/error/skip message; defaults to `""` |
| `suites[].cases[].logs` | `list[str]` | Captured `suite.log(...)` lines; defaults to `[]` |

---

## Integrating with `kirana.testing` (`TestSuite` & `TestRunner`)

KiranaReport plugs natively into `kirana.testing` lifecycle hooks, parameterized subtests, conditional skips, and structured logging:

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

    # Pass true (default) to fail the process on any test failure, or false to inspect the dict first
    report = runner.run(false)
    print("Total:", report["summary"]["total"], "Passed:", report["summary"]["passed"])

main()
```

> [!TIP]
> For single-suite scripts without `TestRunner`, call `report = suite.to_report()` and pass `report` directly into `generate_reports(...)` or any reporter's `.on_run_end(report)`.

---

## Standalone CLI Post-Processor (`kiranareport`)

KiranaReport includes `cli/main.krn`, which compiles into a standalone native binary (`kirana build`) to convert `kirana test --json` output into HTML, JSON, and JUnit XML reports in any CI job.

### CLI Flags

| Flag | Default | Description |
| :--- | :--- | :--- |
| `<input.json>` | *(required)* | Raw JSON file produced by `kirana test --json` |
| `--html <path>` | `dist/reports/report.html` | Output path for the single-file interactive HTML dashboard |
| `--json <path>` | `""` (skipped) | Output path for canonical v1.0 JSON report |
| `--junit <path>` | `""` (skipped) | Output path for JUnit XML report |
| `--title <text>` | `""` (uses input metadata) | Report title override |
| `--description <text>` | `""` (uses input metadata) | Report subtitle / run description override |
| `--tested-by <text>` | `""` (uses input metadata) | Engineer or CI runner name override |

```bash
# 1. Execute all tests/*_test.krn files and write raw JSON results
kirana test --json .kirana/artifacts/results.json

# 2. Generate HTML + canonical JSON + JUnit XML using the standalone binary
./dist/kiranareport .kirana/artifacts/results.json \
  --html dist/reports/report.html \
  --json dist/reports/report.json \
  --junit dist/reports/junit.xml \
  --title "Kirana App CI Suite" \
  --description "Commit ${{ github.sha }}" \
  --tested-by "GitHub Actions"
```

---

## GitHub Actions CI Integration (JUnit + HTML Artifacts)

The workflow below runs your KiranaLang test suite, generates JUnit XML, canonical JSON, and the offline HTML dashboard **even if tests fail** (`if: always()`), posts inline JUnit test summaries directly onto the Pull Request, and uploads `report.html` + `report.json` as downloadable build artifacts.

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

      - name: Upload Interactive HTML & JSON Artifacts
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
> Setting `continue-on-error: true` on the test execution step and failing explicitly in the final step guarantees that your QA team always gets the interactive `report.html` dashboard and inline JUnit PR annotations when a test fails—while still blocking merges on red builds.

---

## Next Steps

- Review the internal module breakdown in [Architecture & Canonical Schema](architecture.md).
- See real-world enterprise QA and regression workflows in [Use Cases & Advantages](use-cases-and-advantages.md).
- Browse every class and helper signature in the [API Reference](../api/kiranareport/).
