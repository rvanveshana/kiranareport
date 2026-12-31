# KiranaReport Architecture, Security Model & Canonical v1.0 Schema

KiranaReport separates **test execution** from **report rendering** through a compact, versioned JSON contract (`TestRunReport` v1.0). Any producer—`kirana.testing.TestSuite`, `TestRunner`, `kirana test --json`, or an external CI harness—feeds into a single normalization pipeline so HTML dashboards, JSON metrics, and JUnit XML artifacts always agree on counts, statuses, and durations.

---

## 1. End-to-End Pipeline Architecture

```mermaid
flowchart LR
    Tests["kirana.testing (TestSuite / TestRunner)"] --> Norm["kiranareport.schema.normalize_report()"]
    CLIJson["kirana test --json results.json"] --> CLI["kiranareport.cli (parse & validate)"]
    CLI --> Norm
    Norm --> Multi["MultiReporter / generate_reports()"]
    Multi --> HTML["HtmlReporter + html_theme (Offline HTML5)"]
    Multi --> JSON["JsonReporter (Schema v1.0 JSON)"]
    Multi --> XML["JUnitReporter (XML 1.0 + system-out)"]
```

### Module Responsibilities

Every module is pure KiranaLang built strictly on public standard library APIs (`kirana.path`, `kirana.sys`, `kirana.json`, `kirana.time`), compiles cleanly under both the bytecode VM and native AOT (`kirana build`), and stays well under the 450-line maintainability budget:

| Module | Responsibility |
| :--- | :--- |
| `src/kiranareport.krn` | Public facade exporting `HtmlReporter`, `JsonReporter`, `JUnitReporter`, `MultiReporter`, `generate_reports`, and `normalize_report`. |
| `src/kiranareport/schema.krn` | Canonical v1.0 normalization, closed-enum status mapping (`canonical_status`), safe duration parsing, half-up percentage rounding (`format_pct`), HTML/XML escaping (`esc_html`, `esc_xml`), and recursive directory creation (`ensure_dir`, `ensure_parent_dir`). |
| `src/kiranareport/html_theme.krn` | Embedded Light/Dark CSS variables, zero-phantom-segment pure-SVG status bar (`build_svg_bar`), and inline JavaScript for filter pills, search, collapsible suites, and theme toggling. |
| `src/kiranareport/html_reporter.krn` | Renders the single-file offline HTML5 dashboard with defense-in-depth `esc_html()` escaping across all interpolated values. |
| `src/kiranareport/json_reporter.krn` | Serializes normalized v1.0 report dictionaries to UTF-8 JSON files. |
| `src/kiranareport/junit_reporter.krn` | Emits spec-compliant XML 1.0 `<testsuites>` / `<testsuite>` / `<testcase>` files with clamped durations and `<system-out>` log capture. |
| `src/kiranareport/cli.krn` | Order-independent CLI option parser (`parse_cli_args`), JSON schema validator (`validate_report_payload`), and process runner (`run_cli`). |
| `cli/main.krn` | Thin executable entrypoint invoking `run_cli(argv())` and propagating non-zero exit codes via `kirana.sys.exit`. |

---

## 2. Canonical `TestRunReport` v1.0 Schema

All reporters normalize incoming dictionaries via `normalize_report(report, title="", description="", tested_by="")`.

```json
{
  "schema_version": "1.0",
  "metadata": {
    "title": "Billing Service CI Suite",
    "description": "Linux x86_64 Native AOT Run",
    "tested_by": "GitHub Actions",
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
      "name": "Payments",
      "description": "Core billing unit tests",
      "total": 2,
      "passed": 1,
      "failed": 1,
      "errored": 0,
      "skipped": 0,
      "duration_ms": 5,
      "cases": [
        {
          "name": "calculates tax accurately",
          "suite": "Payments",
          "status": "passed",
          "duration_ms": 2,
          "error": "",
          "logs": ["Computing 18% GST on subtotal=100"]
        },
        {
          "name": "rejects negative invoice total",
          "suite": "Payments",
          "status": "failed",
          "duration_ms": 3,
          "error": "AssertionError: expected error, got 0",
          "logs": []
        }
      ]
    }
  ]
}
```

### Normalization & Invariant Rules

1. **Closed Status Enum (`canonical_status`)**:
   - `"passed"`, `"failed"`, and `"skipped"` are preserved verbatim.
   - `"error"`, `"errored"`, `"crash"`, `"timeout"`, or **any other string** maps deterministically to `"error"`.
   - Because both `summary.errored` and `cases[].status` derive from the canonical value, HTML `Error` filter pills (`data-status='error'`), `.b-error` badges, JUnit `<error>` elements, and JSON summary counts always match 100%.
2. **Defensive Schema Guards**:
   - Non-dict entries inside `suites` or `cases` are skipped safely rather than throwing runtime type errors.
   - `duration_ms` accepts `int`, `float` (truncated toward zero), or numeric strings; negative or unparseable values clamp cleanly to `0`.
   - Every element inside `logs` is coerced to `str` (`[]` when absent or non-list).
3. **Pass Rate & Rounding**:
   - When `total > 0`, `pass_rate_pct = (passed * 100.0) / total`.
   - When `total == 0`, `pass_rate_pct = 0.0` (an empty test suite never claims `100.0%`).
   - `format_pct(val)` rounds half-up to one decimal place via `int(val * 10.0 + 0.5)` (e.g., `77.7777` renders as `"77.8%"`).

---

## 3. Security & Correctness Design

### Stored XSS Defense-in-Depth (HTML Reports)

Test names, assertion error messages, and captured stdout logs frequently come from untrusted fixtures, fuzzers, or third-party API payloads. KiranaReport applies two independent layers of protection:

1. **Schema-Level Canonicalization**: `canonical_status()` restricts `status` to four safe ASCII tokens (`passed`, `failed`, `skipped`, `error`).
2. **Template-Level Escaping**: `HtmlReporter` wraps every interpolated field—including `status` in `data-status`, CSS class names (`b-<status>`), and badge text—through `esc_html()`, replacing `&`, `<`, `>`, `"`, and `'` with HTML entities. No user-controlled data is ever interpolated inside `<script>` blocks.

### Spec-Compliant XML 1.0 Sanitization (JUnit Reports)

Many CI JUnit parsers (Jenkins, GitHub Actions `action-junit-report`, GitLab CI) reject an entire report file if a single log line contains a NUL byte (`\x00`), bell (`\x07`), or form feed (`\x0C`). `esc_xml()` removes all illegal XML 1.0 control codepoints (`0x00–0x08`, `0x0B`, `0x0C`, `0x0E–0x1F`) while preserving valid XML whitespace (`0x09` tab, `0x0A` newline, `0x0D` carriage return) before escaping XML entities.

### Proportional SVG Bar Rounding

The inline SVG breakdown bar uses a 1000-unit `viewBox`. Each category width is computed as `(count * 1000) // total` only when `count > 0` (otherwise `0`). Any integer floor remainder (`1000 - wp - wf - we - ws`) is assigned to the **last non-zero category** (`skipped` -> `errored` -> `failed` -> `passed`). This ensures:

- Total bar width is always exactly `1000` units with no trailing gap.
- Zero-count categories (such as `skipped == 0` on a `2 passed, 1 failed` run) **never** receive a phantom 1px segment.
- Empty runs (`total == 0`) render a single neutral slate bar (`#262f42`).

---

## Related Guides

- [Test Reporters, CLI & CI Integration Guide](reporters-and-ci-integration.md)
- [Use Cases & Advantages](use-cases-and-advantages.md)
