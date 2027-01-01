# Tutorial: Programmatic Reporting

Attach KiranaReport directly to `kirana.testing.TestRunner` or invoke `generate_reports()` from Kirana code to build custom multi-suite test harnesses.

Instead of post-processing a JSON file on the command line, you can wire `HtmlReporter`, `JsonReporter`, and `JUnitReporter` straight into your test entrypoint. This is useful when you run multiple suites with lifecycle hooks, want to inspect summary metrics before exiting, or need to render reports from a custom verification harness.

## Step 1: Build Multiple Suites with Lifecycle Hooks

Create a script `scripts/run_verification.krn` that defines two `TestSuite` instances: one for core domain logic with `before_all` / `after_all` hooks, and one for edge-case diagnostics.

```kirana
# kirana: language=en
from kirana.testing import (
    TestSuite, TestRunner,
    assert_eq, assert_almost_eq, assert_raises_msg, assert_true
)
from kiranareport import (
    HtmlReporter, JsonReporter, JUnitReporter,
    MultiReporter, generate_reports, normalize_report
)

def build_pricing_suite():
    state = {"currency": "INR"}
    suite = TestSuite("Pricing Engine", "Tax, rounding, and coupon checks")

    suite.before_all(lambda: suite.log("Loaded tax table for " + state["currency"]))
    suite.after_all(lambda: state.clear())

    suite.test("computes subtotal with GST", lambda: (
        suite.log("Input subtotal=200, gst=18%"),
        assert_eq(200 + 36, 236)
    ))

    suite.test("rounds floating-point totals within tolerance", lambda: (
        assert_almost_eq(19.995, 20.0, 0.01)
    ))

    suite.test("rejects mismatched totals with clear message", lambda: (
        assert_raises_msg(lambda: assert_eq(10, 12), "expected 12, got 10")
    ))

    suite.skip("FX live rate fetch", "offline build environment")
    return suite

def build_auth_suite():
    suite = TestSuite("Auth Tokens", "Session expiry and role checks")
    suite.test("accepts active admin role", lambda: assert_true(true))
    suite.skip_if(false, "validates token length", "enabled on all OSes", lambda: assert_eq(32, 32))
    return suite
```

## Step 2: Attach `MultiReporter` to `TestRunner`

`TestRunner.add_reporter()` accepts any object implementing `on_run_end(report)`. Wrap all three built-in reporters inside `MultiReporter` so a single `runner.run()` call emits HTML, JSON, and JUnit XML in sequence.

```kirana
def run_with_multi_reporter():
    runner = TestRunner(
        "Checkout Service Verification",
        "Multi-suite local run",
        "Platform Team"
    )
    runner.add(build_pricing_suite()).add(build_auth_suite())
    runner.add_reporter(MultiReporter([
        HtmlReporter("dist/reports/checkout.html"),
        JsonReporter("dist/reports/checkout.json"),
        JUnitReporter("dist/reports/checkout.xml")
    ]))

    # Reports are written BEFORE TestRunner checks raise_on_fail.
    # Pass false if you want to inspect the report dictionary before exiting.
    raw_report = runner.run(false)
    return raw_report
```

Notice two behaviors when attaching reporters to `TestRunner`:

1. **Metadata inheritance:** Because `HtmlReporter`, `JsonReporter`, and `JUnitReporter` were constructed with empty `title`, `description`, and `tested_by` defaults, they inherit `"Checkout Service Verification"`, `"Multi-suite local run"`, and `"Platform Team"` from `TestRunner`.
2. **Override precedence:** Passing a non-empty `title`, `description`, or `tested_by` to an individual reporter overrides `TestRunner`'s metadata for that specific output file. For example:

```kirana
HtmlReporter(
    "dist/reports/executive.html",
    title="Checkout Release Sign-Off",
    description="Candidate v2.4.0",
    tested_by="QA Automation"
)
```

## Step 3: Emit Reports with `generate_reports()`

When you already have a report dictionary—either returned by `runner.run(false)`, decoded from disk via `kirana.json.decode()`, or assembled by a custom benchmark harness—use `generate_reports()` to write one, two, or all three formats in a single call. Empty path strings (`""`) are skipped cleanly.

```kirana
def emit_custom_bundle(raw_report: dict):
    written = generate_reports(
        raw_report,
        html_path="dist/reports/bundle.html",
        json_path="dist/reports/bundle.json",
        junit_path="dist/reports/bundle.xml",
        title="Nightly Regression Bundle",
        description="Combined Pricing + Auth suites",
        tested_by="Nightly Bot"
    )
    for path in written:
        print("Wrote:", path)
```

## Step 4: Enforce a Custom Quality Gate with `normalize_report()`

`normalize_report()` runs the exact same normalization pipeline used by every reporter without writing any files. Use it to enforce custom pass-rate thresholds or guard against accidentally running zero tests.

```kirana
def check_quality_gate(raw_report: dict):
    norm = normalize_report(raw_report)
    summary = norm["summary"]

    print(
        "Summary:",
        summary["passed"], "passed,",
        summary["failed"], "failed,",
        summary["errored"], "errored,",
        summary["skipped"], "skipped,",
        "pass_rate_pct =", summary["pass_rate_pct"]
    )

    if summary["total"] == 0:
        raise "Quality gate failed: zero tests executed"
    if summary["failed"] > 0 or summary["errored"] > 0:
        raise "Quality gate failed: failing or errored tests detected"
```

> [!NOTE]
> `kirana.testing.TestRunner` sets `pass_rate_pct` to `100.0` when zero tests run, whereas `normalize_report()` intentionally recomputes `pass_rate_pct` as `0.0` when `total == 0` so empty runs never trigger false-green dashboards.

## Step 5: Assemble and Run the Script

Add a `main()` call at the bottom of `scripts/run_verification.krn`:

```kirana
def main():
    report = run_with_multi_reporter()
    emit_custom_bundle(report)
    check_quality_gate(report)

main()
```

Execute it with `kirana run`:

```bash
kirana run scripts/run_verification.krn
```

Expected output:

```text
  PASS Pricing Engine :: computes subtotal with GST (0ms)
  PASS Pricing Engine :: rounds floating-point totals within tolerance (0ms)
  PASS Pricing Engine :: rejects mismatched totals with clear message (0ms)
  SKIP Pricing Engine :: FX live rate fetch (offline build environment)
  PASS Auth Tokens :: accepts active admin role (0ms)
  PASS Auth Tokens :: validates token length (0ms)
Wrote: dist/reports/bundle.html
Wrote: dist/reports/bundle.json
Wrote: dist/reports/bundle.xml
Summary: 5 passed, 0 failed, 0 errored, 1 skipped, pass_rate_pct = 83.33333333333333
```

## Feeding a Custom Harness Without `kirana.testing`

You do not need `TestSuite` or `TestRunner` to use KiranaReport. Any dictionary with a `"suites"` list works:

```kirana
from kiranareport import generate_reports

custom_run = {
    "metadata": {
        "title": "Hardware-in-the-Loop Smoke",
        "description": "Board Rev C",
        "tested_by": "Bench #3"
    },
    "suites": [
        {
            "name": "UART",
            "cases": [
                {"name": "baud 115200 loopback", "status": "passed", "duration_ms": 14, "logs": ["rx == tx (4096 bytes)"]},
                {"name": "parity framing fault", "status": "timeout", "duration_ms": 500, "error": "timed out after 500ms"}
            ]
        }
    ]
}

generate_reports(custom_run, html_path="dist/hil/report.html", junit_path="dist/hil/junit.xml")
```

Notice that `"status": "timeout"` is automatically canonicalized to `"error"` across the HTML dashboard, JSON summary, and JUnit `<error>` element.

## Next Steps

- Learn how failures, runtime errors, and skips propagate exit codes in [How to Handle Failures, Skips, and Errors](../how-to/handle-failures-skips-and-errors.md).
- Inspect every field of the canonical dictionary in the [JSON Schema Reference](../reference/json-schema.md).
- Read how the normalization pipeline connects all three reporters in [Architecture and Pipeline](../topics/architecture-and-pipeline.md).
