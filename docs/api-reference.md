# KiranaReport API Reference

## Programmatic API (`from kiranareport import ...`)

### `HtmlReporter(out_path: str, title: str = "", description: str = "", tested_by: str = "")`
- Generates a self-contained offline interactive HTML dashboard with KPI cards, pure-SVG distribution bar, status filter pills, live search, Light/Dark theme toggle, and dark terminal logs.
- `on_run_end(report: dict) -> str` writes the HTML file and returns `out_path`.

### `JsonReporter(out_path: str, title: str = "", description: str = "", tested_by: str = "")`
- Writes normalized schema-v1.0 JSON to `out_path` and returns `out_path`.

### `JUnitReporter(out_path: str, title: str = "")`
- Writes standard JUnit XML (`<testsuites>`) to `out_path` and returns `out_path`.

### `MultiReporter(reporters: list)`
- Fans out `on_run_end(report)` to every attached reporter in order and returns the list of generated file paths.

### `generate_reports(report, html_path="", json_path="", junit_path="", title="", description="", tested_by="") -> list`
- One-line helper to emit any combination of HTML, JSON, and JUnit XML reports.

## CLI Reference (`cli/main.krn` / `dist/kiranareport.exe`)

```powershell
kiranareport <input.json> [--html out.html] [--json out.json] [--junit out.xml] [--title "Title"] [--description "Desc"] [--tested-by "CI"]
```
