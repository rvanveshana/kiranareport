# KiranaReport — Interactive HTML, Structured JSON & JUnit XML Test Reporters for KiranaLang

[![Docs](https://img.shields.io/badge/docs-GitHub%20Pages-14b8a6.svg)](https://rvanveshana.github.io/kiranareport/) [![Sponsor: RV Anveshana](https://img.shields.io/badge/sponsor-RV%20Anveshana-8b5cf6.svg)](https://rvanveshana.com)

**Author:** Ravikirana Byadarahalli · **Sponsor:** [RV Anveshana](https://rvanveshana.com) · **[Documentation & API Reference](https://rvanveshana.github.io/kiranareport/)**

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Zero Native DLLs](https://img.shields.io/badge/Dependencies-100%25%20Pure%20Kirana-10b981.svg)](docs/architecture.md)
[![Formats: HTML + JSON + JUnit XML](https://img.shields.io/badge/Formats-HTML%20%2B%20JSON%20%2B%20JUnit-6366f1.svg)](https://rvanveshana.github.io/kiranareport/latest/api/kiranareport/)

**KiranaReport** is a modern, zero-dependency, 100% pure-KiranaLang test reporting suite inspired by **`HTMLTestRunner-rv`**. It transforms `kirana.testing` (`TestSuite` / `TestRunner`) runs and `kirana test --json` outputs into:

- **Offline Interactive Single-File HTML Reports** (`report.html`) — executive KPI cards, pure-SVG breakdown bar, instant status filter pills (`All`, `Passed`, `Failed`, `Error`, `Skipped`), live case search, Light/Dark theme toggle, and dark terminal log panes.
- **Schema-Versioned JSON Reports** (`report.json`) — machine-readable run metadata, pass-rate summary, per-suite & per-case millisecond timings, captured logs, and error details for CI pipelines and dashboards.
- **Standard JUnit XML Reports** (`junit.xml`) — plug-and-play test summaries for GitHub Actions, GitLab CI, Jenkins, and Azure DevOps.

---

## Why KiranaReport?

| Capability | KiranaReport | Plain Console Output | External Python / JS Reporters |
| :--- | :---: | :---: | :---: |
| **100% pure KiranaLang (VM + Native AOT `.exe`)** | **Yes (0 DLLs)** | Built-in | Requires Python or Node.js |
| **Single-file offline interactive HTML dashboard** | **Yes (zero CDN)** | No | Often needs external CSS/JS |
| **Structured schema-v1.0 JSON + JUnit XML** | **Built-in** | No | Separate plugins |
| **Per-test millisecond timings & dark terminal logs** | **Yes** | Manual | Varies |
| **Works both programmatically & as CLI post-processor** | **Yes** | N/A | Usually one or the other |

---

## Quick Start

### 1. Programmatic (`TestRunner` + `MultiReporter`)

```kirana
from kirana.testing import TestSuite, TestRunner, assert_eq
from kiranareport import HtmlReporter, JsonReporter, JUnitReporter, MultiReporter

suite = TestSuite("Payments", "Core billing unit tests")
suite.test("adds tax cleanly", lambda: (
    suite.log("Computing tax on subtotal=100"),
    assert_eq(100 + 18, 118)
))

runner = TestRunner("Billing Suite", "Unit verification", "CI Bot")
runner.add(suite)
runner.add_reporter(MultiReporter([
    HtmlReporter("dist/reports/report.html"),
    JsonReporter("dist/reports/report.json"),
    JUnitReporter("dist/reports/junit.xml")
]))
runner.run()
```

### 2. Whole-Project CLI Pipeline (`kirana test --json` -> `kiranareport`)

```powershell
# 1. Discover and run all tests/*_test.krn files and emit canonical JSON
kirana test --json .kirana/artifacts/results.json

# 2. Render interactive HTML + JSON + JUnit XML reports
kirana run cli/main.krn -- .kirana/artifacts/results.json --html dist/reports/report.html --json dist/reports/report.json --junit dist/reports/junit.xml
```

### 3. Build Standalone Native `dist/kiranareport.exe`

```powershell
kirana build
.\dist\kiranareport.exe .kirana/artifacts/results.json --html dist/reports/report.html
```

---

## Documentation

| Guide | Description |
| :--- | :--- |
| [Architecture & Schema](docs/architecture.md) | Canonical `TestRunReport` v1.0 JSON schema, pluggable reporter protocol, offline single-file HTML design |
| [Complete API Reference](https://rvanveshana.github.io/kiranareport/latest/api/kiranareport/) | `HtmlReporter`, `JsonReporter`, `JUnitReporter`, `MultiReporter`, `generate_reports` & CLI flags |
| [Use Cases & Advantages](docs/use-cases-and-advantages.md) | CI/CD reporting, QA sign-off artifacts, offline desktop test dashboards |

---

## Part of the KiranaLang Official Ecosystem

- [KiranaLang](https://github.com/rvanveshana/kiranalang) · [KiranaUI](https://github.com/rvanveshana/kiranaui) · [KiranaDB](https://github.com/rvanveshana/kiranadb) · [KiranaIMG](https://github.com/rvanveshana/kiranaimg) · [KiranaONNX](https://github.com/rvanveshana/kiranaonnx) · [KiranaVec](https://github.com/rvanveshana/kiranavec) · [kproc](https://github.com/rvanveshana/kproc)

---

## Documentation, Author & Sponsor

- **Documentation & API Reference**: [https://rvanveshana.github.io/kiranareport/](https://rvanveshana.github.io/kiranareport/)
- **Author**: Ravikirana Byadarahalli
- **Sponsored by**: **[RV Anveshana](https://rvanveshana.com)** ([https://rvanveshana.com](https://rvanveshana.com))
- **License**: MIT
---

## Sponsors & Support

**KiranaReport** is free, open-source software maintained independently by **Ravikirana Byadarahalli**. Sponsors receive visible logo, name, and link credit across our documentation sites, repository READMEs, and releases.

| Tier | Sponsors | How to Sponsor |
| :--- | :--- | :--- |
| **Founding & Platinum** | **[RV Anveshana](https://rvanveshana.com)** — *Open-Source Systems & AI Research* | [Contact RV Anveshana](https://rvanveshana.com/contact/) *(corporate sponsorship, invoices & priority support)* |
| **Gold & Community Backers** | *Your name or company logo here!* | [Support via Razorpay (UPI / Card)](https://razorpay.me/@ravikiranabyadarahalli) |

## Contributing

Contributions of every kind — bug fixes, new features, tests, benchmarks, documentation improvements, and examples — are warmly welcomed! See **[CONTRIBUTING.md](CONTRIBUTING.md)** to get started, or support the project for free by starring the repository and sharing your feedback.