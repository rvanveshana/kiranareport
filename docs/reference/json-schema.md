# JSON Schema Reference (v1.0)

Complete specification of the canonical KiranaReport v1.0 JSON schema produced by `normalize_report()` and `JsonReporter`, including all field types, defaults, and invariants.

Every `JsonReporter` output file is a single UTF-8 JSON object terminated with `\n`. The same normalized structure is used internally by `HtmlReporter` and `JUnitReporter`, and can be re-ingested as input to the `kiranareport` CLI.

## Top-Level Object

| Field | Type | Required | Description |
| :--- | :--- | :---: | :--- |
| `schema_version` | `string` | Yes | Always `"1.0"`. |
| `metadata` | `object` | Yes | Run attribution and generation timestamp. |
| `summary` | `object` | Yes | Aggregated counts, pass rate, and total duration across all suites. |
| `suites` | `array<Suite>` | Yes | Ordered list of normalized test suites. May be empty (`[]`). |

## `metadata` Object

| Field | Type | Default / Fallback | Description |
| :--- | :--- | :--- | :--- |
| `title` | `string` | `"Kirana Test Report"` | Report title. Explicit override > `input.metadata.title` > default. |
| `description` | `string` | `""` | Optional run subtitle or environment info. Explicit override > `input.metadata.description` > `""`. |
| `tested_by` | `string` | `"KiranaLang"` | Author, runner, or CI identifier. Explicit override > `input.metadata.tested_by` > default. |
| `generated_ms` | `integer` | `kirana.time.now_ms()` | Unix epoch timestamp in milliseconds stamped when `normalize_report()` ran. |

Note that extra keys present in raw input metadata (such as `started_ms` or `finished_ms` from `kirana.testing.TestRunner`) are not carried into the normalized `metadata` object.

## `summary` Object

| Field | Type | Invariant | Description |
| :--- | :--- | :--- | :--- |
| `total` | `integer` | `passed + failed + errored + skipped` | Total normalized test cases across all suites. |
| `passed` | `integer` | `>= 0` | Count of cases with canonical status `"passed"`. |
| `failed` | `integer` | `>= 0` | Count of cases with canonical status `"failed"`. |
| `errored` | `integer` | `>= 0` | Count of cases with canonical status `"error"`. |
| `skipped` | `integer` | `>= 0` | Count of cases with canonical status `"skipped"`. |
| `pass_rate_pct` | `float` | `0.0` if `total == 0`, else `(passed * 100.0) / total` | Unrounded floating-point pass percentage in `[0.0, 100.0]`. |
| `duration_ms` | `integer` | `>= 0` | Sum of all suite `duration_ms` values in milliseconds. |

## `Suite` Object (`suites[]`)

| Field | Type | Default / Invariant | Description |
| :--- | :--- | :--- | :--- |
| `name` | `string` | `"Suite"` if omitted | Suite display name. |
| `description` | `string` | `""` if omitted | Optional human-readable suite description. |
| `total` | `integer` | `passed + failed + errored + skipped` | Total normalized cases in this suite. |
| `passed` | `integer` | `>= 0` | Passed case count in this suite. |
| `failed` | `integer` | `>= 0` | Failed case count in this suite. |
| `errored` | `integer` | `>= 0` | Errored case count in this suite. |
| `skipped` | `integer` | `>= 0` | Skipped case count in this suite. |
| `duration_ms` | `integer` | `>= 0` | Sum of normalized `duration_ms` across `cases`. |
| `cases` | `array<Case>` | `[]` if omitted or non-list | Ordered list of normalized test cases. |

Non-object elements inside input `suites` are ignored during normalization.

## `Case` Object (`suites[].cases[]`)

| Field | Type | Default / Invariant | Description |
| :--- | :--- | :--- | :--- |
| `name` | `string` | `"unnamed"` if omitted | Test case name. |
| `suite` | `string` | Parent suite's `name` (or `"default"` if suite omitted `name`) | Owning suite name. |
| `status` | `string` | `"passed"` if omitted; closed enum `{"passed", "failed", "skipped", "error"}` | Canonical case status. Any value other than `"passed"`, `"failed"`, or `"skipped"` becomes `"error"`. |
| `duration_ms` | `integer` | `0` if omitted, negative, or unparseable | Non-negative integer execution time in milliseconds. Floats truncate toward zero; numeric strings are parsed to `int`. |
| `error` | `string` | `""` if omitted | Failure message, runtime error text, or skip reason. |
| `logs` | `array<string>` | `[]` if omitted or non-list | Ordered captured log lines; every element is coerced via `str()`. |

Non-object elements inside input `cases` are ignored during normalization.

## Minimal Valid Input Payload

When feeding custom JSON to the `kiranareport` CLI, only a top-level object containing a `"suites"` array is required by `validate_report_payload()`:

```json
{
  "suites": [
    {
      "name": "Smoke",
      "cases": [
        {"name": "healthcheck", "status": "passed", "duration_ms": 4}
      ]
    }
  ]
}
```

## Full Multi-Suite Canonical Example

```json
{
  "schema_version": "1.0",
  "metadata": {
    "title": "Checkout Service CI",
    "description": "Linux x86_64 Native AOT Build #108",
    "tested_by": "GitHub Actions",
    "generated_ms": 1767164000123
  },
  "summary": {
    "total": 5,
    "passed": 2,
    "failed": 1,
    "errored": 1,
    "skipped": 1,
    "pass_rate_pct": 40.0,
    "duration_ms": 63
  },
  "suites": [
    {
      "name": "Payments",
      "description": "Tax and invoice rules",
      "total": 3,
      "passed": 1,
      "failed": 1,
      "errored": 0,
      "skipped": 1,
      "duration_ms": 18,
      "cases": [
        {
          "name": "calculates 18% GST",
          "suite": "Payments",
          "status": "passed",
          "duration_ms": 5,
          "error": "",
          "logs": ["subtotal=100, tax=18"]
        },
        {
          "name": "rejects negative total",
          "suite": "Payments",
          "status": "failed",
          "duration_ms": 13,
          "error": "AssertionError: expected error, got 0",
          "logs": ["input_total=-1"]
        },
        {
          "name": "live gateway settlement",
          "suite": "Payments",
          "status": "skipped",
          "duration_ms": 0,
          "error": "requires sandbox API key",
          "logs": []
        }
      ]
    },
    {
      "name": "Webhooks",
      "description": "Signature verification and retry queue",
      "total": 2,
      "passed": 1,
      "failed": 0,
      "errored": 1,
      "skipped": 0,
      "duration_ms": 45,
      "cases": [
        {
          "name": "verifies HMAC-SHA256 header",
          "suite": "Webhooks",
          "status": "passed",
          "duration_ms": 3,
          "error": "",
          "logs": []
        },
        {
          "name": "connects to retry broker",
          "suite": "Webhooks",
          "status": "error",
          "duration_ms": 42,
          "error": "ConnectionRefusedError: 127.0.0.1:5672",
          "logs": ["attempt=1", "attempt=2"]
        }
      ]
    }
  ]
}
```

## Related Documentation

- [Architecture and Pipeline](../topics/architecture-and-pipeline.md)
- [JUnit XML Format Reference](../reference/junit-xml-format.md)
- [CLI Reference](../reference/cli.md)
