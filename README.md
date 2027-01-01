# KiranaReport — Offline HTML, Structured JSON & JUnit XML Test Reporters for KiranaLang

[![Docs](https://img.shields.io/badge/docs-GitHub%20Pages-14b8a6.svg)](https://rvanveshana.github.io/kiranareport/) [![Sponsor: RV Anveshana](https://img.shields.io/badge/sponsor-RV%20Anveshana-8b5cf6.svg)](https://rvanveshana.com) [![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE) [![Pure KiranaLang](https://img.shields.io/badge/Dependencies-100%25%20Pure%20Kirana-10b981.svg)](docs/architecture.md) [![Formats: HTML + JSON + JUnit XML](https://img.shields.io/badge/Formats-HTML%20%2B%20JSON%20%2B%20JUnit-6366f1.svg)](docs/reporters-and-ci-integration.md)

**Author:** Ravikirana Byadarahalli · **Sponsor:** [RV Anveshana](https://rvanveshana.com) · **[Documentation & API Reference](https://rvanveshana.github.io/kiranareport/)**

**KiranaReport** is a zero-dependency, pure-KiranaLang test reporting library and standalone CLI for the `kirana.testing` ecosystem (inspired by `HTMLTestRunner-rv`). From a single test run—whether invoked programmatically via `TestRunner` or post-processed from `kirana test --json`—it emits three synchronized, CI-ready artifacts across **Windows, Linux, and macOS**:

- **Interactive Single-File HTML Dashboards (`report.html`)** — 100% offline HTML5 reports with zero CDN calls, 7 executive KPI cards, an accurate pure-SVG status distribution bar, instant status filter pills (`All`, `Passed`, `Failed`, `Error`, `Skipped`), live case-name search, collapsible suite sections, Light/Dark theme toggle, and dark terminal log panes.
- **Canonical v1.0 JSON Reports (`report.json`)** — strict schema-normalized run metadata, closed-enum statuses, clamped millisecond timings, and pass-rate metrics built for trend dashboards and regression gates.
- **Spec-Compliant JUnit XML (`junit.xml`)** — valid XML 1.0 test results with control-character sanitization, `<system-out>` log capture, and exact millisecond-to-second durations for GitHub Actions, GitLab CI, Jenkins, and Azure DevOps.

---

## Why Teams Choose KiranaReport

| Capability | KiranaReport | Plain Console Output | External Python / Node Reporters |
| :--- | :---: | :---: | :---: |
| **100% pure KiranaLang (VM + Native AOT CLI)** | **Yes (zero DLLs)** | Built-in | Requires Python or Node.js |
| **Single-file offline HTML dashboard (zero CDN)** | **Yes** | No | Often relies on external assets |
| **Unified HTML + Schema v1.0 JSON + JUnit XML** | **Built-in** | No | Separate plugins per format |
| **XSS-safe HTML & XML 1.0 control-char sanitization** | **Defense-in-depth** | N/A | Varies widely |
| **Collapsible suites, filter pills, search & terminal logs** | **Built-in** | No | Requires custom templates |
| **Programmatic API + flag-order-independent CLI** | **Both** | N/A | Usually one or the other |

---

## Quick Start

### 1. Programmatic Reporting (`TestRunner` + `MultiReporter`)

Attach `HtmlReporter`, `JsonReporter`, and `JUnitReporter` directly to any `kirana.testing.TestRunner` run:

```kirana
# kirana: language=en
from kirana.testing import TestSuite, TestRunner, assert_eq
from kiranareport import HtmlReporter, JsonReporter, JUnitReporter, MultiReporter

suite = TestSuite("Payments", "Core billing unit tests")
suite.test("calculates tax accurately", lambda: (
    suite.log("Computing 18% GST on subtotal=100"),
    assert_eq(100 + 18, 118)
))

runner = TestRunner("Billing Suite", "Pull Request Verification", "CI Bot")
runner.add(suite)
runner.add_reporter(MultiReporter([
    HtmlReporter("dist/reports/report.html"),
    JsonReporter("dist/reports/report.json"),
    JUnitReporter("dist/reports/junit.xml")
]))
runner.run()
```

### 2. One-Call Convenience API (`generate_reports`)

Already have a report dictionary from `suite.to_report()` or `kirana.json.decode()`? Emit any combination of formats in one call:

```kirana
from kiranareport import generate_reports

written = generate_reports(
    report,
    html_path="dist/reports/report.html",
    json_path="dist/reports/report.json",
    junit_path="dist/reports/junit.xml",
    title="Nightly Regression Suite",
    description="Linux x86_64 AOT Build",
    tested_by="GitHub Actions"
)
```

### 3. CLI Post-Processing (`kirana test --json` -> `kiranareport`)

Running tests and rendering reports are two separate steps:
1. **`kirana test --json <results.json>`** executes your project's `tests/*_test.krn` suites and saves raw test results as JSON.
2. **`kiranareport`** (the standalone reporter CLI binary) reads that JSON file and renders HTML, canonical JSON, and/or JUnit XML.

The CLI accepts `<input.json>` in **any position relative to flags** and only defaults to `dist/reports/report.html` when neither `--html`, `--json`, nor `--junit` is explicitly requested:

```bash
# 1. Run all tests/*_test.krn suites in your project and capture raw JSON results
kirana test --json .kirana/artifacts/results.json

# 2. Emit JUnit XML only (does NOT overwrite dist/reports/report.html)
kiranareport --junit dist/reports/junit.xml .kirana/artifacts/results.json

# 3. Emit HTML, canonical JSON, and JUnit XML together
kiranareport .kirana/artifacts/results.json \
  --html dist/reports/report.html \
  --json dist/reports/report.json \
  --junit dist/reports/junit.xml \
  --title "Release Verification" \
  --tested-by "CI Pipeline"
```

> **Running from `kiranareport` source (without a prebuilt binary):** inside a checkout of this repository, replace `kiranareport` above with `kirana run cli/main.krn --` (here `cli/main.krn` is `kiranareport`'s own CLI entrypoint, not your application).

### 4. Compile & Run the Standalone Native CLI Binary

Build a self-contained native executable (`dist/kiranareport` on Linux/macOS, `dist/kiranareport.exe` on Windows):

```powershell
# Windows (PowerShell)
kirana build
.\dist\kiranareport.exe --junit dist\reports\junit.xml --html dist\reports\report.html .kirana\artifacts\results.json
```

```bash
# Linux / macOS
kirana build
./dist/kiranareport --junit dist/reports/junit.xml --html dist/reports/report.html .kirana/artifacts/results.json
```

---

## Security & Reliability Guarantees

- **Stored XSS Protection**: Case statuses are canonicalized to the closed enum `{"passed", "failed", "skipped", "error"}` in `normalize_report()`, and `HtmlReporter` additionally escapes every interpolated attribute and text node (`title`, `description`, `tested_by`, suite/case names, status badges, logs, and errors) via `esc_html()`.
- **Valid XML 1.0 JUnit Artifacts**: `esc_xml()` strips illegal XML 1.0 control characters (`0x00–0x08`, `0x0B`, `0x0C`, `0x0E–0x1F`) while preserving valid whitespace (`\t`, `\n`, `\r`), clamps negative durations to `0.000`, and emits `<system-out>` for captured test logs.
- **Accurate Metrics & Visuals**: Empty runs (`total == 0`) report `pass_rate_pct = 0.0` (`0.0%`); `format_pct()` rounds half-up to one decimal place; and the inline SVG status bar allocates rounding remainders strictly to non-zero categories so zero-skipped runs never draw phantom segments.
- **Strict CLI Validation**: Missing input files, malformed JSON, non-object payloads, missing `suites` arrays, and unknown flags return clear diagnostics and exit code `1`.

---

## Documentation

| Guide | What You'll Learn |
| :--- | :--- |
| **[Architecture & Canonical Schema](docs/architecture.md)** | Module layout, `TestRunReport` v1.0 schema contract, status canonicalization, XSS/XML sanitization, and SVG math |
| **[Reporters, CLI & CI Integration](docs/reporters-and-ci-integration.md)** | Full API walkthrough (`HtmlReporter`, `JsonReporter`, `JUnitReporter`, `MultiReporter`, `generate_reports`), CLI flags, and GitHub Actions YAML |
| **[Use Cases & Advantages](docs/use-cases-and-advantages.md)** | Air-gapped QA sign-off, PR quality gates, regression trend pipelines, and VM/AOT deployment patterns |
| **[Generated API Reference](https://rvanveshana.github.io/kiranareport/latest/api/kiranareport/)** | Auto-generated KDoc reference for every public class and function |

---

## Development & Verification

```powershell
# Run the full test suite (assertions, XSS, SVG bar, XML 1.0, CLI flag order & validation)
kirana test

# Enforce KEP-001 style, public stdlib usage, and KEP-002 KDoc coverage
kiranalint --kdoc --strict src
kiranalint --kdoc --strict cli
kiranalint --kdoc --strict tests
```

---

## Part of the KiranaLang Official Ecosystem

[KiranaLang](https://github.com/rvanveshana/kiranalang) · [KiranaLint](https://github.com/rvanveshana/kiranalint) · [KiranaDoc](https://github.com/rvanveshana/kiranadoc) · [KiranaUI](https://github.com/rvanveshana/kiranaui) · [KiranaDB](https://github.com/rvanveshana/kiranadb) · [KiranaIMG](https://github.com/rvanveshana/kiranaimg) · [KiranaONNX](https://github.com/rvanveshana/kiranaonnx) · [KiranaVec](https://github.com/rvanveshana/kiranavec) · [kproc](https://github.com/rvanveshana/kproc)

---

## Sponsors & Support

**KiranaReport** is free, open-source software (MIT License) maintained independently by **Ravikirana Byadarahalli**. Sponsors receive visible logo, name, and link credit across our documentation sites, repository READMEs, and releases.

| Tier | Sponsors | How to Sponsor |
| :--- | :--- | :--- |
| **Founding & Platinum** | **[RV Anveshana](https://rvanveshana.com)** — *Open-Source Systems & AI Research* | [Contact RV Anveshana](https://rvanveshana.com/contact/) *(corporate sponsorship, invoices & priority support)* |
| **Gold & Community Backers** | *Your name or company logo here!* | [Support via Razorpay (UPI / Card)](https://razorpay.me/@ravikiranabyadarahalli) |

## Contributing

Bug reports, pull requests, documentation refinements, and new reporter ideas are welcome. Read **[CONTRIBUTING.md](CONTRIBUTING.md)** to get started, or star the repository to support the KiranaLang ecosystem.
