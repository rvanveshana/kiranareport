# CLI Reference

Complete reference for the `kiranareport` command-line interface: invocation modes, options, default output behavior, input validation rules, and exit codes.

`kiranareport` converts a raw or canonical JSON test report (such as the file produced by `kirana test --json <results.json>`) into offline HTML, canonical schema v1.0 JSON, and/or JUnit XML 1.0 artifacts.

## Synopsis

```text
kiranareport <input.json> [--html out.html] [--json out.json] [--junit out.xml] [--title T] [--description D] [--tested-by U]
```

## Invocation Modes

| Mode | Command | When to Use |
| :--- | :--- | :--- |
| **Installed / Release binary** | `kiranareport <args...>` | Standard CI and local usage with a downloaded or built executable. |
| **Built local binary (Windows)** | `.\dist\kiranareport.exe <args...>` | After running `kirana build` in a checkout of this repo on Windows. |
| **Built local binary (Linux/macOS)** | `./dist/kiranareport <args...>` | After running `kirana build` in a checkout of this repo on Linux/macOS. |
| **From source (Kirana VM)** | `kirana run cli/main.krn -- <args...>` | Developing or running directly from the `kiranareport` checkout without compiling. |

## Arguments and Options

Every value option accepts both space-separated (`--flag value`) and inline equals (`--flag=value`) syntax. Options and `<input.json>` may appear in **any order**.

| Argument / Option | Syntax Forms | Default | Description |
| :--- | :--- | :--- | :--- |
| `<input.json>` | Positional (any position) | *(required unless `--help` or zero args)* | Path to the input JSON report file. At most one positional path is allowed. |
| `--html` | `--html <path>` or `--html=<path>` | `dist/reports/report.html` *only when neither `--html`, `--json`, nor `--junit` is passed* | Destination path for the single-file offline HTML5 dashboard. |
| `--json` | `--json <path>` or `--json=<path>` | `""` (not written) | Destination path for the canonical schema v1.0 JSON report. |
| `--junit` | `--junit <path>` or `--junit=<path>` | `""` (not written) | Destination path for the JUnit XML 1.0 report. |
| `--title` | `--title <text>` or `--title=<text>` | Input `metadata.title`, or `"Kirana Test Report"` | Overrides report heading in HTML `<title>`/`<h1>`, JSON `metadata.title`, and JUnit `<testsuites name="...">`. |
| `--description` | `--description <text>` or `--description=<text>` | Input `metadata.description`, or `""` | Overrides subtitle in HTML and `metadata.description` in JSON. |
| `--tested-by` | `--tested-by <text>` or `--tested-by=<text>` | Input `metadata.tested_by`, or `"KiranaLang"` | Overrides tester/CI label in HTML and `metadata.tested_by` in JSON. |
| `--help`, `-h` | `--help` or `-h` | — | Prints usage text to stdout and exits with `0`. |
| `--` | `--` | — | Ends option parsing; all subsequent tokens are treated as positional arguments (useful when an input filename begins with `-`). |

## Default HTML Output Rule

The parser applies the default HTML output path conditionally:

- **No output flags passed** (`kiranareport results.json`): writes `dist/reports/report.html`.
- **`--json` and/or `--junit` passed without `--html`** (`kiranareport --junit out.xml results.json`): suppresses the default HTML output and writes **only** the requested format(s), never overwriting `dist/reports/report.html`.
- **Explicit `--html=""` with no other output flags** (`kiranareport --html= results.json`): treated as having explicitly specified `--html` with an empty path; `run_cli()` rejects this with exit code `1` (`at least one output path (--html, --json, or --junit) must be non-empty`).

Missing parent directories for every output path are created automatically via `ensure_parent_dir()`.

## Output Format on Stdout

For each file written (in order: HTML, JSON, JUnit), `kiranareport` prints one line to stdout:

```text
Generated report: dist/reports/report.html
Generated report: dist/reports/report.json
Generated report: dist/reports/junit.xml
```

## Input Validation Rules

Before generating reports, `run_cli()` validates the input file and decoded payload in order:

1. **File existence:** `<input.json>` must exist and be a regular file (`exists(in_path) and is_file(in_path)`).
2. **Readability:** `read_text(in_path)` must succeed.
3. **JSON syntax:** `kirana.json.decode(raw)` must parse valid JSON.
4. **Top-level object:** Decoded value must be a JSON object (`dict`), not an array, string, number, boolean, or null.
5. **Required `suites` array:** Payload must contain `"suites"` with type `list`.
6. **Optional `metadata` object:** If `"metadata"` is present, its value must be a JSON object (`dict`).

## Exit Codes

| Exit Code | Meaning |
| :--- | :--- |
| `0` | All requested reports were generated successfully, `--help`/`-h` was passed, or zero arguments were supplied (usage printed). |
| `1` | Argument error (unknown option, missing option value, extra positional argument, missing `<input.json>`, all output paths empty), file I/O failure, invalid JSON syntax, or schema validation failure. |

> [!IMPORTANT]
> Exit code `0` indicates successful report rendering—not that all tests passed. See [How to Handle Failures, Skips, and Errors](../how-to/handle-failures-skips-and-errors.md) for propagating test failures in CI.

## Common Examples

```bash
# 1. Default offline HTML dashboard at dist/reports/report.html
kiranareport .kirana/artifacts/results.json

# 2. JUnit XML only (flags before input file; does not write HTML)
kiranareport --junit dist/reports/junit.xml .kirana/artifacts/results.json

# 3. All three formats with inline --flag=value syntax and CI metadata
kiranareport .kirana/artifacts/results.json \
  --html=dist/reports/report.html \
  --json=dist/reports/report.json \
  --junit=dist/reports/junit.xml \
  --title="Release v1.2" \
  --description="Linux x86_64 AOT" \
  --tested-by="GitHub Actions"

# 4. Input filename starting with a hyphen using --
kiranareport --junit dist/reports/junit.xml -- -results.json
```

## Programmatic CLI Entrypoints (`kiranareport.cli`)

You can also embed or unit-test the CLI directly from Kirana code:

- `usage_text() -> str`: Returns the formatted usage string.
- `parse_cli_args(args: list) -> dict`: Parses an argument list into `{input_path, html_path, json_path, junit_path, title, description, tested_by, show_help, error}`.
- `validate_report_payload(report, in_path: str) -> str`: Returns `""` when valid or a diagnostic error message.
- `run_cli(args: list) -> int`: Runs the full CLI workflow and returns `0` or `1` without calling `kirana.sys.exit()`.

## Related Documentation

- [Tutorial: Your First Test Report](../tutorials/01-first-test-report.md)
- [How to Integrate GitHub Actions and CI](../how-to/integrate-github-actions-and-ci.md)
- [JSON Schema Reference](../reference/json-schema.md)
