# KiranaReport Architecture & Canonical Schema

KiranaReport is decoupled from `kirana.testing` through a tiny, JSON-serializable **`TestRunReport` v1.0** contract so any test runner (`TestRunner`, `kirana test --json`, or custom CI harnesses) can generate identical HTML, JSON, and JUnit XML reports.

## 1. Modular Architecture

```mermaid
flowchart LR
    Tests["kirana.testing (TestSuite / TestRunner)"] --> Schema["Canonical TestRunReport v1.0"]
    CLI["kirana test --json"] --> Schema
    Schema --> Multi["MultiReporter"]
    Multi --> HTML["HtmlReporter (Offline Dashboard)"]
    Multi --> JSON["JsonReporter (CI / Analytics)"]
    Multi --> XML["JUnitReporter (GitHub Actions / Jenkins)"]
```

- `src/kiranareport/schema.krn` — Normalizes inputs, recalculates KPIs (`total`, `passed`, `failed`, `errored`, `skipped`, `pass_rate_pct`, `duration_ms`), and provides safe HTML/XML escaping.
- `src/kiranareport/html_theme.krn` — Self-contained CSS variables (Light/Dark themes), pure-SVG pass/fail distribution bar, and lightweight filter/search JS (**zero external CDN dependencies**).
- `src/kiranareport/html_reporter.krn` — Renders executive KPI cards, filter pills, suite panels, and dark terminal log drawers into a single portable `.html` file.
- `src/kiranareport/json_reporter.krn` — Emits normalized `schema_version: "1.0"` JSON.
- `src/kiranareport/junit_reporter.krn` — Emits standard `<testsuites>` / `<testsuite>` / `<testcase>` JUnit XML.
- `cli/main.krn` — Compiles via `kirana build` to a standalone `dist/kiranareport.exe` binary.

## 2. Canonical `TestRunReport` v1.0 Schema

```json
{
  "schema_version": "1.0",
  "metadata": { "title": "...", "description": "...", "tested_by": "...", "generated_ms": 0 },
  "summary": { "total": 9, "passed": 7, "failed": 1, "errored": 0, "skipped": 1, "pass_rate_pct": 77.78, "duration_ms": 14 },
  "suites": [
    {
      "name": "Suite Name",
      "total": 1, "passed": 1, "failed": 0, "errored": 0, "skipped": 0, "duration_ms": 2,
      "cases": [
        { "name": "case_1", "suite": "Suite Name", "status": "passed", "duration_ms": 2, "error": "", "logs": ["..."] }
      ]
    }
  ]
}
```
