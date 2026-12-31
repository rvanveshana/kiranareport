# Test Reporters Cookbook (HTML, JSON & JUnit XML)

**KiranaReport** is a **100% pure KiranaLang** test reporting library inspired by `HTMLTestRunner-rv`. It connects directly to `kirana.testing` (`TestSuite` / `kirana test --json`) to generate interactive dark/light HTML dashboards, structured JSON reports, and CI-ready JUnit XML files.

```mermaid
flowchart LR
    Tests["kirana.testing TestSuite"] --> Norm["normalize_report()"]
    Norm --> HTML["HtmlReporter (Self-Contained Dashboard)"]
    Norm --> JSON["JsonReporter (Structured Metrics)"]
    Norm --> JUnit["JUnitReporter (GitHub Actions / Jenkins XML)"]
```

## 1. Generating Interactive HTML, JSON & JUnit Reports

```kirana
from kirana.testing import TestSuite, assert_eq
from kiranareport import HtmlReporter, JsonReporter, JUnitReporter

def test_addition():
    assert_eq(2 + 2, 4)

def test_strings():
    assert_eq("kirana".upper(), "KIRANA")

suite = TestSuite("Core Math & Strings")
suite.test("adds integers accurately", test_addition)
suite.test("uppercases strings", test_strings)
report = suite.to_report()

HtmlReporter("reports/test_report.html", "Kirana Core Suite", "Nightly verification", "CI Runner").on_run_end(report)
JsonReporter("reports/test_report.json", "Kirana Core Suite").on_run_end(report)
JUnitReporter("reports/junit.xml", "Kirana Core Suite").on_run_end(report)
```

## Output Formats Comparison

| Reporter Class | Output File | Ideal Use Case |
| :--- | :--- | :--- |
| `HtmlReporter` | `.html` (single file, zero external CSS/JS) | Shareable executive & QA test reports with pass/fail filters |
| `JsonReporter` | `.json` | Trend dashboards, historical regression tracking |
| `JUnitReporter` | `.xml` | Native GitHub Actions, GitLab CI, Azure DevOps, and Jenkins test tabs |
