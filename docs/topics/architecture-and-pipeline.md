# Architecture and Pipeline

Understand how KiranaReport decouples test execution from report rendering through a single normalization stage and three synchronized output emitters.

KiranaReport is written in pure KiranaLang using only public standard library modules (`kirana.path`, `kirana.sys`, `kirana.json`, `kirana.time`). It runs identically under the Kirana bytecode VM (`kirana run` / `kirana test`) and compiled native AOT binaries (`kirana build`) on Windows, Linux, and macOS.

## End-to-End Pipeline

Every input—whether an in-memory dictionary from `kirana.testing.TestRunner`, a raw JSON file from `kirana test --json`, or a custom harness dictionary—flows through `kiranareport.schema.normalize_report()` before any renderer touches it.

```mermaid
flowchart LR
    Runner["kirana.testing.TestRunner"] --> Norm["schema.normalize_report()"]
    File["kirana test --json results.json"] --> CLI["cli.parse_cli_args() + validate_report_payload()"]
    CLI --> Norm
    Custom["Custom harness dict"] --> Norm
    Norm --> Fan["MultiReporter / generate_reports()"]
    Fan --> HTML["HtmlReporter + html_theme"]
    Fan --> JSON["JsonReporter"]
    Fan --> JUnit["JUnitReporter"]
```

Centralizing normalization has two practical consequences:

1. **Guaranteed cross-format agreement:** Total counts, pass rates, suite rollups, status categories, and clamped millisecond durations are computed once in `schema.krn`. HTML KPI cards, `report.json` summaries, and JUnit `<testsuites>` attributes never drift out of sync.
2. **Defense against partial or malformed inputs:** Reporters never assume optional keys exist or have valid types. Non-dict suite/case elements are skipped, negative or string durations are sanitized, and arbitrary status strings collapse into a closed 4-value enum.

## Module Layout

The repository is split into small, focused modules under `src/` and `cli/`, each kept within the repository's 450-line budget:

| Module | Public Surface | Responsibility |
| :--- | :--- | :--- |
| `src/kiranareport.krn` | `normalize_report`, `HtmlReporter`, `JsonReporter`, `JUnitReporter`, `MultiReporter`, `generate_reports` | Top-level public facade; re-exports core reporters and provides composite fan-out helpers. |
| `src/kiranareport/schema.krn` | `ensure_dir`, `ensure_parent_dir`, `canonical_status`, `esc_html`, `esc_xml`, `format_pct`, `normalize_report` | Canonical v1.0 schema normalization, defensive type guards, HTML/XML escaping, percentage formatting, and recursive directory creation. |
| `src/kiranareport/html_theme.krn` | `report_css`, `build_svg_bar`, `report_js` | Embedded dark/light CSS variables, 1000-unit stacked SVG distribution bar, and client-side filter/search/collapse/theme JS. |
| `src/kiranareport/html_reporter.krn` | `HtmlReporter` | Renders normalized reports into self-contained HTML5 files using `html_theme` and `esc_html()`. |
| `src/kiranareport/json_reporter.krn` | `JsonReporter` | Encodes normalized v1.0 reports via `kirana.json.encode` with a trailing newline. |
| `src/kiranareport/junit_reporter.krn` | `JUnitReporter` | Emits XML 1.0 `<testsuites>` / `<testsuite>` / `<testcase>` files with millisecond-to-second conversion and `<system-out>`. |
| `src/kiranareport/cli.krn` | `usage_text`, `parse_cli_args`, `validate_report_payload`, `run_cli` | Order-independent CLI flag parser, JSON schema validator, and testable process runner returning exit codes. |
| `cli/main.krn` | `main` | Thin binary entrypoint that invokes `run_cli(argv())` and calls `kirana.sys.exit(code)` on non-zero exit. |

## Normalization Lifecycle

When `normalize_report(report, title="", description="", tested_by="")` runs, it executes four deterministic steps:

### 1. Metadata Resolution

Metadata follows a three-tier precedence chain:

1. Explicit non-empty override passed to the reporter constructor, `generate_reports()`, or CLI flag (`--title`, `--description`, `--tested-by`).
2. Existing non-empty value in `report["metadata"]`.
3. Built-in fallback (`"Kirana Test Report"` for `title`, `""` for `description`, `"KiranaLang"` for `tested_by`).

`metadata["generated_ms"]` is always stamped fresh using `kirana.time.now_ms()`.

### 2. Defensive Suite and Case Iteration

- If `report` is not a `dict`, it is treated as `{}`.
- If `suites` is absent or not a `list`, it defaults to `[]`.
- Any element inside `suites` or `cases` that is not a `dict` is silently skipped instead of raising a runtime type error.
- Missing suite names default to `"Suite"` for the suite's own `name` field and `"default"` as the fallback `case["suite"]` value when a case omits `"suite"`.

### 3. Case Field Canonicalization

For each case dictionary:

- **`status`:** Missing status defaults to `"passed"`; all values pass through `canonical_status()`, which preserves `"passed"`, `"failed"`, and `"skipped"` and maps everything else (`"error"`, `"errored"`, `"crash"`, `"timeout"`, unknown or hostile strings) to `"error"`.
- **`duration_ms`:** `_safe_duration_ms()` accepts `int`, `float` (truncated toward zero via `int(val)`), or numeric `str` (parsed via `int(val)` inside `try`/`except`). Negative values, non-numeric strings, and unsupported types clamp to `0`.
- **`logs`:** Non-list or missing `logs` become `[]`; every list item is coerced via `str(line)`.
- **`name` / `error`:** Missing `name` defaults to `"unnamed"`; missing `error` defaults to `""`.

### 4. Bottom-Up Summary Rollup

Rather than trusting incoming summary totals (which may be stale, hand-edited, or omitted), `normalize_report()` recomputes every count and `duration_ms` bottom-up from the normalized cases:

- Per-suite: `total = sp + sf + se + ss`, `duration_ms = sum(case.duration_ms)`.
- Run-level: `total = tot_p + tot_f + tot_e + tot_s`, `duration_ms = sum(suite.duration_ms)`.
- Pass rate: `(float(tot_p) * 100.0 / float(total))` when `total > 0`, and **`0.0`** when `total == 0`.

> [!NOTE]
> `kirana.testing.TestRunner` sets `pass_rate_pct` to `100.0` when `total == 0`. KiranaReport deliberately overrides this to `0.0` during normalization so empty runs (for example, a broken test glob in CI) are never mistaken for 100% passing suites.

## Security and Reliability Boundaries

Because test names, error text, and captured stdout frequently contain untrusted fixture data, KiranaReport enforces output-specific escaping at every boundary:

- **HTML boundary (`esc_html`):** Replaces `&`, `<`, `>`, `"`, and `'` with `&amp;`, `&lt;`, `&gt;`, `&quot;`, and `&#39;` across all metadata, suite headers, case rows, status attributes (`data-status`), badge classes (`b-<status>`), logs, and errors. Zero report data is ever interpolated into `<script>`.
- **XML 1.0 boundary (`esc_xml`):** Scans for disallowed XML 1.0 control codepoints (`0x00–0x08`, `0x0B`, `0x0C`, `0x0E–0x1F`) using a zero-allocation fast path when clean, strips illegal codepoints while keeping `\t`, `\n`, and `\r`, and then escapes XML entities via `esc_html()`.
- **Filesystem boundary (`ensure_parent_dir`):** Recursively creates missing parent directories before calling `write_text()`, so nested paths like `dist/reports/nightly/report.html` work on first run without prior `mkdir -p`.
- **CLI boundary (`run_cli` vs. `cli/main.krn`):** Keeping `run_cli(args) -> int` free of `kirana.sys.exit()` lets the test suite verify all CLI error paths in-process while `cli/main.krn` cleanly translates non-zero returns into OS exit status codes.

## Related Documentation

- [Offline HTML Design](../topics/offline-html-design.md)
- [JSON Schema Reference](../reference/json-schema.md)
- [JUnit XML Format Reference](../reference/junit-xml-format.md)
- [CLI Reference](../reference/cli.md)
