# JUnit XML Format Reference

Exact XML 1.0 element structure, attribute mappings, duration formatting, control-character sanitization, and CI parser compatibility notes for `JUnitReporter`.

`JUnitReporter` writes UTF-8 XML 1.0 files rooted at `<testsuites>` so major CI platforms can parse test counts, timings, failure details, and captured `<system-out>` logs without post-processing.

## XML Declaration and Document Hierarchy

Every file starts with an explicit XML 1.0 UTF-8 declaration and terminates with a trailing newline:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<testsuites name="..." tests="..." failures="..." errors="..." skipped="..." time="...">
  <testsuite name="..." tests="..." failures="..." errors="..." skipped="..." time="...">
    <testcase classname="..." name="..." time="..." />
  </testsuite>
</testsuites>
```

## Element and Attribute Mapping

### `<testsuites>` (Root Element)

| Attribute | Source in Normalized Schema | Example |
| :--- | :--- | :--- |
| `name` | `esc_xml(metadata["title"])` | `"Billing Suite"` |
| `tests` | `summary["total"]` | `"5"` |
| `failures` | `summary["failed"]` | `"1"` |
| `errors` | `summary["errored"]` | `"1"` |
| `skipped` | `summary["skipped"]` | `"1"` |
| `time` | `_ms_to_sec_str(summary["duration_ms"])` | `"0.063"` |

`metadata["description"]` and `metadata["tested_by"]` are omitted because standard JUnit XML defines no attributes for them.

### `<testsuite>` (One per Suite in `norm["suites"]`)

| Attribute | Source in Normalized Schema | Example |
| :--- | :--- | :--- |
| `name` | `esc_xml(suite["name"])` | `"Payments"` |
| `tests` | `suite["total"]` | `"3"` |
| `failures` | `suite["failed"]` | `"1"` |
| `errors` | `suite["errored"]` | `"0"` |
| `skipped` | `suite["skipped"]` | `"1"` |
| `time` | `_ms_to_sec_str(suite["duration_ms"])` | `"0.018"` |

### `<testcase>` (One per Case in `suite["cases"]`)

| Attribute | Source in Normalized Schema | Example |
| :--- | :--- | :--- |
| `classname` | `esc_xml(suite["name"])` | `"Payments"` |
| `name` | `esc_xml(case["name"])` | `"calculates 18% GST"` |
| `time` | `_ms_to_sec_str(case["duration_ms"])` | `"0.005"` |

### Status-Specific Child Elements

| Canonical `status` | Without `logs` | With non-empty `logs` |
| :--- | :--- | :--- |
| `"passed"` | `<testcase ... />` | `<testcase ...><system-out>...</system-out></testcase>` |
| `"skipped"` | `<testcase ...><skipped message="ERR" /></testcase>` | `<testcase ...><skipped message="ERR" /><system-out>...</system-out></testcase>` |
| `"failed"` | `<testcase ...><failure message="ERR">ERR</failure></testcase>` | `<testcase ...><failure message="ERR">ERR</failure><system-out>...</system-out></testcase>` |
| `"error"` | `<testcase ...><error message="ERR">ERR</error></testcase>` | `<testcase ...><error message="ERR">ERR</error><system-out>...</system-out></testcase>` |

Here `ERR` is `esc_xml(case["error"])`. When `case["logs"]` has one or more entries, each entry is converted with `esc_xml(str(line))` and joined with `"\n"` inside `<system-out>...</system-out>`.

## Duration Formatting (`_ms_to_sec_str`)

Integer milliseconds are clamped at `0` (negative values never produce negative `time` attributes) and formatted with exactly three fractional digits:

| Input `duration_ms` | Rendered `time` Attribute |
| :--- | :--- |
| `-25` | `"0.000"` |
| `0` | `"0.000"` |
| `5` | `"0.005"` |
| `42` | `"0.042"` |
| `1250` | `"1.250"` |

## XML 1.0 Sanitization (`esc_xml`)

Strict XML 1.0 parsers reject control characters outside `#x9`, `#xA`, and `#xD`. `esc_xml()` sanitizes every attribute and text node in two steps:

1. **Control-character stripping:** Removes codepoints `0x00–0x08`, `0x0B` (vertical tab), `0x0C` (form feed), and `0x0E–0x1F`. Valid whitespace (`\t`, `\n`, `\r`) is preserved.
2. **Entity escaping:** Replaces `&` -> `&amp;`, `<` -> `&lt;`, `>` -> `&gt;`, `"` -> `&quot;`, and `'` -> `&#39;`.

When a string contains no illegal control codepoints, `_strip_illegal_xml_chars()` returns the original string immediately without allocating a character buffer.

## Complete Example Output

```xml
<?xml version="1.0" encoding="UTF-8"?>
<testsuites name="Checkout Service CI" tests="4" failures="1" errors="1" skipped="1" time="0.060">
  <testsuite name="Payments" tests="3" failures="1" errors="0" skipped="1" time="0.018">
    <testcase classname="Payments" name="calculates 18% GST" time="0.005"><system-out>subtotal=100, tax=18</system-out></testcase>
    <testcase classname="Payments" name="rejects negative total" time="0.013"><failure message="AssertionError: expected error, got 0">AssertionError: expected error, got 0</failure><system-out>input_total=-1</system-out></testcase>
    <testcase classname="Payments" name="live gateway settlement" time="0.000"><skipped message="requires sandbox API key" /></testcase>
  </testsuite>
  <testsuite name="Webhooks" tests="1" failures="0" errors="1" skipped="0" time="0.042">
    <testcase classname="Webhooks" name="connects to retry broker" time="0.042"><error message="ConnectionRefusedError: 127.0.0.1:5672">ConnectionRefusedError: 127.0.0.1:5672</error><system-out>attempt=1
attempt=2</system-out></testcase>
  </testsuite>
</testsuites>
```

## CI Parser Compatibility Notes

- **GitHub Actions (`mikepenz/action-junit-report`, `dorny/test-reporter`):** Reads `<testsuites>` / `<testsuite>` / `<testcase>`, renders `<failure>` and `<error>` messages inline on Pull Requests, and surfaces `<system-out>` in job summaries.
- **GitLab CI (`artifacts:reports:junit`):** Parses `<testsuite>` names, `<testcase classname="..." name="...">`, `<failure>`, `<error>`, `<skipped>`, and `<system-out>` in the Merge Request test widget.
- **Jenkins (JUnit Plugin):** Aggregates `tests`, `failures`, `errors`, `skipped`, and `time` into build trend graphs and displays `<system-out>` under each test case's standard output tab.
- **Azure DevOps (`PublishTestResults@2` with `testResultsFormat: JUnit`):** Accepts `<testsuites>` root documents with `time` in decimal seconds and XML 1.0 UTF-8 encoding.

## Related Documentation

- [How to Integrate GitHub Actions and CI](../how-to/integrate-github-actions-and-ci.md)
- [How to Handle Failures, Skips, and Errors](../how-to/handle-failures-skips-and-errors.md)
- [JSON Schema Reference](../reference/json-schema.md)
