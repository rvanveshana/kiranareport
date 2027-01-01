# KiranaReport — Offline HTML, Structured JSON & JUnit XML Test Reporters for KiranaLang

[![Docs](https://img.shields.io/badge/docs-GitHub%20Pages-14b8a6.svg)](https://rvanveshana.github.io/kiranareport/) [![Sponsor: RV Anveshana](https://img.shields.io/badge/sponsor-RV%20Anveshana-8b5cf6.svg)](https://rvanveshana.com) [![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE) [![Pure KiranaLang](https://img.shields.io/badge/Dependencies-100%25%20Pure%20Kirana-10b981.svg)](docs/topics/architecture-and-pipeline.md) [![Formats: HTML + JSON + JUnit XML](https://img.shields.io/badge/Formats-HTML%20%2B%20JSON%20%2B%20JUnit-6366f1.svg)](docs/reference/cli.md)

**Author:** Ravikirana Byadarahalli · **Sponsor:** [RV Anveshana](https://rvanveshana.com) · **[Online Documentation & API Reference](https://rvanveshana.github.io/kiranareport/)**

**KiranaReport** is a zero-dependency, pure-KiranaLang test reporting library and standalone CLI for the `kirana.testing` ecosystem (inspired by `HTMLTestRunner-rv`). From a single test run—either attached directly to `kirana.testing.TestRunner` or post-processed from `kirana test --json`—it emits three synchronized outputs across **Windows, Linux, and macOS**:

- **Offline Single-File HTML Dashboards (`report.html`)** — zero-CDN HTML5 with 7 KPI cards, a pure-SVG status bar, status filter pills (`All`, `Passed`, `Failed`, `Error`, `Skipped`), live case-name search, collapsible suites, Light/Dark toggle, and escaped terminal log panes.
- **Canonical v1.0 JSON Reports (`report.json`)** — normalized metadata, closed-enum statuses, clamped millisecond durations, and accurate pass-rate metrics (`0.0%` on empty runs) for regression gates and trend tracking.
- **XML 1.0 JUnit Artifacts (`junit.xml`)** — valid `<testsuites>` / `<testsuite>` / `<testcase>` files with XML 1.0 control-character sanitization, `<system-out>` log capture, and 3-decimal second timings for GitHub Actions, GitLab CI, Jenkins, and Azure DevOps.

---

## First Steps

New to KiranaReport? Run tests with `kirana test --json` and render all three formats in two commands:

```bash
# 1. Execute your tests/*_test.krn suites and capture raw JSON results
kirana test --json .kirana/artifacts/results.json

# 2. Generate offline HTML, canonical JSON, and JUnit XML reports
kiranareport .kirana/artifacts/results.json \
  --html dist/reports/report.html \
  --json dist/reports/report.json \
  --junit dist/reports/junit.xml \
  --title "Release Verification" \
  --tested-by "CI Pipeline"
```

Or attach reporters directly inside a KiranaLang test script:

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

> **Running from a checkout of `kiranareport` without a prebuilt binary:** replace `kiranareport` with `kirana run cli/main.krn --`, or compile a native executable with `kirana build` (`dist/kiranareport.exe` on Windows, `dist/kiranareport` on Linux/macOS).

---

## Documentation

KiranaReport's documentation is organized into four pathways depending on what you need:

### Tutorials *(step-by-step hands-on guides)*

- **[Your First Test Report](docs/tutorials/01-first-test-report.md)** — Write a test suite, run `kirana test --json`, generate HTML/JSON/JUnit outputs with the CLI, and build the native binary.
- **[Programmatic Reporting](docs/tutorials/02-programmatic-reporting.md)** — Wire `MultiReporter` to `TestRunner`, call `generate_reports()`, enforce quality gates with `normalize_report()`, and report from custom harnesses.

### How-to Guides *(practical recipes for specific tasks)*

- **[Integrate GitHub Actions and CI](docs/how-to/integrate-github-actions-and-ci.md)** — Publish JUnit PR test summaries, upload offline HTML artifacts, and propagate test exit codes in GitHub Actions, GitLab CI, and Jenkins.
- **[Customize the HTML Dashboard](docs/how-to/customize-html-dashboard.md)** — Set report headers and tester metadata, switch Dark/Light themes, inspect failure drawers and timing breakdowns, and build a custom-branded HTML wrapper.
- **[Handle Failures, Skips, and Errors](docs/how-to/handle-failures-skips-and-errors.md)** — Understand `failed` vs. `error` vs. `skipped` classification, log capture, `TestRunner.run()` vs. CLI exit codes, and empty-suite guards.

### Topic Guides *(architecture and design)*

- **[Architecture and Pipeline](docs/topics/architecture-and-pipeline.md)** — Module responsibilities, the `normalize_report()` lifecycle, metadata precedence, and security boundaries across HTML, XML, and CLI layers.
- **[Offline HTML Design](docs/topics/offline-html-design.md)** — Single-file document anatomy, CSS custom property tokens, remainder-safe pure-SVG bar math, and keyboard-accessible filtering and collapsing.

### Reference *(complete specifications)*

- **[CLI Reference](docs/reference/cli.md)** — Every flag, `--flag=value` and `--` handling, conditional default HTML rules, input validation checks, and exit codes.
- **[JSON Schema Reference (v1.0)](docs/reference/json-schema.md)** — Exact fields, types, defaults, and invariants for `metadata`, `summary`, `suites[]`, and `cases[]`, with a full multi-suite example.
- **[JUnit XML Format Reference](docs/reference/junit-xml-format.md)** — `<testsuites>`, `<testsuite>`, `<testcase>`, and `<system-out>` mappings, millisecond-to-second conversion, XML 1.0 control-character stripping, and CI parser notes.

### API Reference *(auto-generated from KEP-002 KDoc)*

- **[Generated API Reference](https://rvanveshana.github.io/kiranareport/latest/api/kiranareport/)** — Complete class, method, and helper reference for `kiranareport`, `kiranareport.schema`, `kiranareport.html_reporter`, `kiranareport.html_theme`, `kiranareport.json_reporter`, `kiranareport.junit_reporter`, and `kiranareport.cli`.

---

## Development & Verification

```powershell
# Run the full verification suite (assertions, XSS, SVG bar, XML 1.0, CLI parsing & validation)
kirana test

# Enforce KEP-001 style and KEP-002 KDoc coverage
kiranalint --kdoc --strict src cli

# Build the standalone native CLI binary (dist/kiranareport or dist/kiranareport.exe)
kirana build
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
