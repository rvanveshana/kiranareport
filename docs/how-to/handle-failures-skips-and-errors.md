# How to Handle Failures, Skips, and Errors

Understand how KiranaLang classifies assertion failures, runtime errors, and skipped tests, how diagnostics are preserved, and how exit codes propagate.

Accurate failure triage depends on separating broken assertions from unexpected crashes and intentional skips. KiranaReport preserves this distinction consistently across HTML dashboards, canonical JSON, and JUnit XML.

## How Statuses Are Classified

### Inside `kirana.testing.TestSuite`

When `suite.test(label, fn_case)` executes a test callable:

| Outcome | Trigger in `kirana.testing` | Recorded `status` | Recorded `error` |
| :--- | :--- | :--- | :--- |
| **Passed** | `fn_case()` returns without raising | `"passed"` | `""` |
| **Failed** | Raises an error whose text contains `"AssertionError"` (all `assert_*` helpers and `fail()`) | `"failed"` | `"AssertionError: <detail>"` |
| **Error** | Raises any other exception (e.g., division by zero, missing key, custom `raise "db unreachable"`) | `"error"` | `str(err)` |
| **Skipped** | Registered via `suite.skip(label, reason)` or `suite.skip_if(true, ...)` | `"skipped"` | `reason` (default `"skipped"`) |

### Inside `kiranareport.schema.canonical_status()`

When normalizing external JSON files or custom test harnesses, `canonical_status(raw)` enforces a closed 4-value enum:

- `"passed"` -> `"passed"`
- `"failed"` -> `"failed"`
- `"skipped"` -> `"skipped"`
- `"error"`, `"errored"`, `"crash"`, `"timeout"`, or **any unrecognized string** -> `"error"`

Because normalization runs before rendering, `summary["errored"]`, the HTML **Error** filter pill (`data-status='error'`), the `.b-error` badge, and JUnit `<error>` elements always report identical counts.

## Recording Skips and Conditional Skips

Use `suite.skip()` for unconditionally skipped tests and `suite.skip_if()` for environment-gated tests:

```kirana
from kirana.testing import TestSuite, assert_true

suite = TestSuite("Platform Storage")

# Always skipped; recorded with duration_ms=0 and error="requires NVMe runner"
suite.skip("direct io benchmark", "requires NVMe runner")

# Skipped only when condition is true
is_windows = true
suite.skip_if(
    is_windows,
    "posix symlink permissions",
    "POSIX-only test",
    lambda: assert_true(true)
)
```

Skipped cases do not run `before_each` or `after_each` hooks, record `duration_ms: 0`, and store the skip reason in `case["error"]` so it appears in both the HTML `.term` drawer and JUnit `<skipped message="..." />`.

## Capturing Error Context and Teardown Failures

KiranaReport stores two diagnostic fields on every case:

- `case["error"]`: The stringified exception message (or skip reason).
- `case["logs"]`: An ordered list of strings recorded via `suite.log(msg)`.

To make failures actionable without re-running locally, log input parameters and intermediate state inside the test:

```kirana
suite.test("decodes invoice payload", lambda: (
    suite.log("payload_bytes=128, version=2"),
    assert_eq(parsed_total, 420, "invoice total mismatch for fixture #7")
))
```

If a `suite.after_each()` teardown hook throws an exception after a test body finishes, `TestSuite` catches it and appends `"after_each error: " + str(after_err)` to `case["logs"]` rather than discarding the original test outcome. Both the HTML `.term` drawer and JUnit `<system-out>` display those teardown lines.

### Handling Control Characters and Markup in Errors

Failure messages and logs from parsers, fuzzers, or HTTP clients often contain HTML tags or binary bytes:

- **HTML reports** escape `error` and every entry in `logs` with `esc_html()`, so `<script>` tags or quotes in an assertion diff display safely as plain text.
- **JUnit XML reports** pass `error` and `logs` through `esc_xml()`, stripping illegal XML 1.0 control bytes (`0x00–0x08`, `0x0B`, `0x0C`, `0x0E–0x1F`) while preserving tabs (`\t`), newlines (`\n`), and carriage returns (`\r`).

## Controlling Exit Code Propagation

Exit codes behave differently in programmatic mode vs. CLI post-processing mode.

### Programmatic Mode (`TestRunner.run`)

`TestRunner.run(raise_on_fail: bool = true)` invokes **all registered reporters first**, and only then checks whether any test failed or errored:

```kirana
runner = TestRunner("Service Tests", "CI Run", "CI")
runner.add(suite)
runner.add_reporter(MultiReporter([
    HtmlReporter("dist/reports/report.html"),
    JUnitReporter("dist/reports/junit.xml")
]))

# Default raise_on_fail=true:
# 1. Writes report.html and junit.xml
# 2. Raises AssertionError (causing non-zero process exit) if failed > 0 or errored > 0
runner.run()
```

If you want to run extra inspection or generate secondary reports before failing the process, pass `false` and raise explicitly afterward:

```kirana
rep = runner.run(false)
if rep["summary"]["failed"] > 0 or rep["summary"]["errored"] > 0:
    raise "Build failed: " + str(rep["summary"]["failed"]) + " failed, " + str(rep["summary"]["errored"]) + " errored"
```

Note that `skipped` cases do **not** cause `TestRunner.run()` to fail.

### CLI Post-Processing Mode (`kiranareport`)

The `kiranareport` CLI is a report renderer, not a test runner:

- Returns **`0`** when `<input.json>` is valid and all requested report files are written—**even when the report contains failures or errors**.
- Returns **`1`** only on CLI/input errors: unknown flags, missing option values, missing `<input.json>`, file-not-found or read errors, malformed JSON, or invalid top-level schema (non-object JSON, missing `suites` array, or non-object `metadata`).

In shell scripts and CI pipelines, capture the exit status of `kirana test --json`, run `kiranareport`, and then exit with the saved test exit code:

```bash
set +e
kirana test --json .kirana/artifacts/results.json
TEST_EXIT=$?
set -e

if [ -f .kirana/artifacts/results.json ]; then
  kiranareport .kirana/artifacts/results.json \
    --html dist/reports/report.html \
    --junit dist/reports/junit.xml
fi

exit $TEST_EXIT
```

## Guarding Against Silent Zero-Test Runs

A misconfigured glob or filter can produce an empty test run (`suites: []` or suites with zero cases). When normalized by KiranaReport:

- `summary["total"]` is `0`.
- `summary["pass_rate_pct"]` is `0.0` (rendered as `0.0%` in HTML).
- The HTML SVG bar renders as a neutral slate bar (`#262f42`).

In automated quality gates reading `report.json`, check `summary["total"] > 0` explicitly so an empty test run never slips past CI as green.

## Related Guides

- [How to Integrate GitHub Actions and CI](../how-to/integrate-github-actions-and-ci.md)
- [JSON Schema Reference](../reference/json-schema.md)
- [JUnit XML Format Reference](../reference/junit-xml-format.md)
