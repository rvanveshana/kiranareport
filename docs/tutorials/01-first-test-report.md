# Tutorial: Your First Test Report

Run a KiranaLang test suite, capture raw JSON results, and generate an offline HTML dashboard, canonical JSON metrics, and JUnit XML using the KiranaReport CLI.

This tutorial takes you from a small KiranaLang project to three synchronized report artifacts on disk. You will write a runnable test file, execute it with `kirana test --json`, inspect the generated files, and build the standalone `kiranareport` binary.

## Prerequisites

- KiranaLang (`kirana`) installed and available on your `PATH`.
- Either a prebuilt `kiranareport` binary from [GitHub Releases](https://github.com/rvanveshana/kiranareport/releases) or a local checkout of the `kiranareport` repository.

If you are working inside a checkout of `kiranareport` without a prebuilt binary, substitute `kirana run cli/main.krn --` wherever this tutorial invokes `kiranareport`.

## Step 1: Write a Test Suite

Create a test file at `tests/billing_test.krn` using `kirana.testing`. Include a passing test with logs, a skipped test, and a parameterized subtest so you can see how each state appears in the finished report.

```kirana
# kirana: language=en
from kirana.testing import TestSuite, TestRunner, assert_eq, assert_gt

def main():
    suite = TestSuite("Billing", "Tax and discount calculations")

    suite.test("applies 18% GST", lambda: (
        suite.log("subtotal=100, rate=18%"),
        assert_eq(100 + 18, 118)
    ))

    suite.subtest("discounts reduce positive totals", [100, 250, 500], lambda amt: (
        assert_gt(amt, amt - 10)
    ))

    suite.skip("currency API integration", "requires staging credentials")

    runner = TestRunner("Billing Service", "Local smoke check", "dev-workstation")
    runner.add(suite)
    runner.run()

main()
```

## Step 2: Run Tests and Capture Raw JSON

Execute the test suite with `kirana test --json` to save raw results to `.kirana/artifacts/results.json`:

```bash
kirana test --json .kirana/artifacts/results.json
```

Expected console output:

```text
  PASS Billing :: applies 18% GST (0ms)
  PASS Billing :: discounts reduce positive totals[0=100] (0ms)
  PASS Billing :: discounts reduce positive totals[1=250] (0ms)
  PASS Billing :: discounts reduce positive totals[2=500] (0ms)
  SKIP Billing :: currency API integration (requires staging credentials)
```

Verify that `.kirana/artifacts/results.json` now exists. This file holds the raw suites and test cases collected during the run.

## Step 3: Generate the Default Offline HTML Dashboard

Invoke `kiranareport` with just the input JSON file:

```bash
kiranareport .kirana/artifacts/results.json
```

Expected output:

```text
Generated report: dist/reports/report.html
```

Because you did not pass `--html`, `--json`, or `--junit`, the CLI defaults to writing an offline HTML dashboard at `dist/reports/report.html` and creates the `dist/reports/` directory automatically.

Open `dist/reports/report.html` in any browser:

- The header displays the title (`Billing Service`) and subtitle (`Local smoke check · Tested by dev-workstation`).
- Seven KPI cards summarize **Total Tests** (`5`), **Passed** (`4`), **Failed** (`0`), **Errored** (`0`), **Skipped** (`1`), **Pass Rate** (`80.0%`), and **Duration** in milliseconds.
- The inline SVG bar shows green (passed) and indigo (skipped) segments with no phantom red or amber slivers.
- Clicking **Skipped (1)** filters the list to `currency API integration`, showing its reason (`requires staging credentials`) inside the dark terminal pane.
- Clicking the **Billing** suite header collapses or expands the suite.

## Step 4: Emit HTML, Canonical JSON, and JUnit XML Together

To generate all three artifacts from the same test run and override metadata for a release or CI job, pass explicit output flags:

```bash
kiranareport .kirana/artifacts/results.json \
  --html dist/reports/report.html \
  --json dist/reports/report.json \
  --junit dist/reports/junit.xml \
  --title "Billing Release Verification" \
  --description "macOS arm64 local check" \
  --tested-by "Release Engineer"
```

Expected output:

```text
Generated report: dist/reports/report.html
Generated report: dist/reports/report.json
Generated report: dist/reports/junit.xml
```

Flags and `<input.json>` can appear in any order. For example, to generate only JUnit XML without touching `dist/reports/report.html`:

```bash
kiranareport --junit dist/reports/junit.xml .kirana/artifacts/results.json
```

When `--json` or `--junit` is passed without `--html`, the CLI suppresses the default HTML output so it never silently overwrites an existing dashboard.

## Step 5: Inspect the Generated JSON and JUnit XML

The JSON file at `dist/reports/report.json` follows KiranaReport schema `"1.0"` with normalized counts and `pass_rate_pct`:

```json
{
  "schema_version": "1.0",
  "metadata": {
    "title": "Billing Release Verification",
    "description": "macOS arm64 local check",
    "tested_by": "Release Engineer",
    "generated_ms": 1767164000123
  },
  "summary": {
    "total": 5,
    "passed": 4,
    "failed": 0,
    "errored": 0,
    "skipped": 1,
    "pass_rate_pct": 80.0,
    "duration_ms": 1
  },
  "suites": [
    {
      "name": "Billing",
      "description": "Tax and discount calculations",
      "total": 5,
      "passed": 4,
      "failed": 0,
      "errored": 0,
      "skipped": 1,
      "duration_ms": 1,
      "cases": [
        {
          "name": "applies 18% GST",
          "suite": "Billing",
          "status": "passed",
          "duration_ms": 0,
          "error": "",
          "logs": ["subtotal=100, rate=18%"]
        }
      ]
    }
  ]
}
```

The JUnit XML file at `dist/reports/junit.xml` maps each case to a standard `<testcase>` element, capturing `suite.log(...)` lines inside `<system-out>`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<testsuites name="Billing Release Verification" tests="5" failures="0" errors="0" skipped="1" time="0.001">
  <testsuite name="Billing" tests="5" failures="0" errors="0" skipped="1" time="0.001">
    <testcase classname="Billing" name="applies 18% GST" time="0.000"><system-out>subtotal=100, rate=18%</system-out></testcase>
    <testcase classname="Billing" name="discounts reduce positive totals[0=100]" time="0.000" />
    <testcase classname="Billing" name="discounts reduce positive totals[1=250]" time="0.000" />
    <testcase classname="Billing" name="discounts reduce positive totals[2=500]" time="0.000" />
    <testcase classname="Billing" name="currency API integration" time="0.000"><skipped message="requires staging credentials" /></testcase>
  </testsuite>
</testsuites>
```

## Step 6: Build the Standalone Native Binary (Optional)

Inside a checkout of `kiranareport`, compile a zero-dependency native executable with `kirana build`:

```powershell
# Windows (PowerShell)
kirana build
.\dist\kiranareport.exe --help
```

```bash
# Linux / macOS
kirana build
./dist/kiranareport --help
```

`kirana.json` configures `entry: "cli/main.krn"` and `binName: "kiranareport"`, producing `dist/kiranareport.exe` on Windows or `dist/kiranareport` on Linux and macOS.

## Next Steps

- Emit reports directly from Kirana code without an intermediate JSON file in [Tutorial: Programmatic Reporting](../tutorials/02-programmatic-reporting.md).
- Wire JUnit annotations and HTML artifacts into CI in [How to Integrate GitHub Actions and CI](../how-to/integrate-github-actions-and-ci.md).
- Look up every CLI option and exit code in the [CLI Reference](../reference/cli.md).
