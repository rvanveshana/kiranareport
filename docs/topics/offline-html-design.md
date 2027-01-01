# Offline HTML Design

How KiranaReport builds a zero-CDN, single-file HTML5 dashboard with accurate SVG math, accessible suite collapsing, live filtering, and dark/light theming.

Many HTML test reporters depend on external JavaScript bundles, CDN-hosted chart libraries, or sidecar CSS directories. Those break behind corporate proxies, fail to load over `file://` in strict browsers, or lose styling when someone downloads a single artifact from CI. KiranaReport emits one self-contained `.html` file with all CSS, SVG, and JavaScript inlined.

## Single-File Document Anatomy

`HtmlReporter.on_run_end()` assembles the document in a single linear pass using a list of string fragments joined once at the end (`"".join(parts)`):

```mermaid
flowchart TD
    Doc["HTML5 Document (UTF-8)"] --> Head["head: title + inline style (report_css)"]
    Doc --> Wrap["div.wrap (max-width: 1180px)"]
    Wrap --> Hdr["header.hdr: h1 + meta + Toggle Light/Dark button"]
    Wrap --> KPIs["section.kpis: 7 responsive KPI cards"]
    Wrap --> Bar["div.bar-card: inline 1000-unit SVG bar (build_svg_bar)"]
    Wrap --> Ctrl["div.controls: 5 status filter pills + search input #q"]
    Wrap --> Suites["section.suite (1 per suite): collapsible .suite-hdr + .case rows"]
    Wrap --> Foot["footer.foot + inline script (report_js)"]
```

- **Zero network requests:** No `<link rel="stylesheet">`, no `<script src="...">`, and no external web fonts. Typography uses the OS system UI stack (`-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif`) and monospace logs use `ui-monospace, Consolas, monospace`.
- **No script interpolation:** Report data lives exclusively in HTML text nodes and `data-status` / `data-name` attributes (all escaped through `esc_html()`). The embedded `<script>` block is 100% static JavaScript returned by `report_js()`.

## CSS Custom Properties and Theme Toggling

`report_css()` defines 11 CSS custom properties on `:root` for the default dark palette, and overrides the surface, border, and text tokens under `[data-theme='light']`:

| Token | Dark Mode (`:root`) | Light Mode (`[data-theme='light']`) | Role |
| :--- | :--- | :--- | :--- |
| `--bg` | `#0b0e14` | `#f8fafc` | Page background |
| `--surface` | `#131722` | `#ffffff` | Card, suite, and header panels |
| `--surface2` | `#1b2130` | `#f1f5f9` | Suite headers and theme toggle button |
| `--border` | `#262f42` | `#e2e8f0` | Card and row borders |
| `--text` | `#eef2f8` | `#0f172a` | Primary text |
| `--muted` | `#94a3b8` | `#475569` | Secondary labels, durations, metadata |
| `--pass` | `#10b981` | `#10b981` | Passed KPI, badge, active pill, SVG segment |
| `--fail` | `#f43f5e` | `#f43f5e` | Failed KPI, badge, SVG segment |
| `--err` | `#f59e0b` | `#f59e0b` | Errored KPI, badge, SVG segment |
| `--skip` | `#6366f1` | `#6366f1` | Skipped KPI, badge, SVG segment |
| `--term` | `#07090e` | `#0f172a` | Terminal log pane background (stays dark in both themes) |

Notice that `--term` remains dark (`#0f172a`) even in Light mode so `.term` light-blue log text (`#d1e4ff`) and `.term-err` rose-red failure text (`#fda4af`) preserve contrast in both themes.

Clicking **Toggle Light / Dark** calls `toggleTheme()`:

```javascript
function toggleTheme(){
  const r = document.documentElement;
  r.dataset.theme = r.dataset.theme === 'light' ? 'dark' : 'light';
}
```

## Proportional SVG Bar Math

Instead of pulling in a charting library, `build_svg_bar(passed, failed, errored, skipped)` renders a pure `<svg width='100%' height='14' viewBox='0 0 1000 14'>` stacked horizontal bar.

### Preventing Phantom Segments

A common bug in stacked bar charts is computing the last segment width as `1000 - wp - wf - we`. When `passed = 2`, `failed = 1`, `errored = 0`, `skipped = 0`, integer floor division yields `wp = 666`, `wf = 333`, leaving a remainder of `1`. Assigning that remainder unconditionally to `skipped` draws a phantom 1-unit indigo sliver even though zero tests were skipped.

`build_svg_bar()` avoids this in three steps:

1. Clamp negative inputs to `0`. If `total <= 0`, return a single full-width neutral slate bar (`fill='#262f42'`).
2. Compute each non-zero segment width with integer floor division: `(count * 1000) // total` (and `0` if `count == 0`).
3. Compute `rem = 1000 - wp - wf - we - ws`. If `rem > 0`, add `rem` to the **last category whose count is strictly greater than 0**, checked in reverse display order: `skipped` -> `errored` -> `failed` -> `passed`.

Example widths:

- `build_svg_bar(2, 1, 0, 0)` -> `wp = 666` (`#10b981`), `wf = 334` (`#f43f5e`), no `#f59e0b` or `#6366f1` `<rect>`.
- `build_svg_bar(1, 1, 1, 0)` -> `wp = 333` (`#10b981`), `wf = 333` (`#f43f5e`), `we = 334` (`#f59e0b`), no `#6366f1` `<rect>`.
- `build_svg_bar(0, 0, 0, 0)` -> single 1000-unit neutral bar (`#262f42`).

## Client-Side Filtering, Search, and Collapsible Suites

All interactive state is handled by three small functions in `report_js()`:

### Combined Status Pill + Substring Search

Every `.case` element stores two HTML-escaped data attributes:

```html
<div class='case' data-status='failed' data-name='rejects negative invoice total'>
```

When the user clicks a filter pill (`setFilter(f, btn)`) or types into `#q` (`oninput='applyFilters()'`), `applyFilters()` evaluates every `.case` against both predicates:

```javascript
const ok = (curFilter === 'all' || st === curFilter) && (q === '' || txt.indexOf(q) >= 0);
el.classList.toggle('hidden', !ok);
```

Because `canonical_status()` guarantees `data-status` is always one of `'passed'`, `'failed'`, `'error'`, or `'skipped'`, the **Error** pill (`setFilter('error', this)`) matches every errored test—including inputs originally labeled `"errored"`, `"crash"`, or `"timeout"`.

### Keyboard-Accessible Suite Collapsing

Each suite header is rendered with ARIA button semantics:

```html
<div class='suite-hdr' role='button' tabindex='0' aria-expanded='true' onclick='toggleSuite(this)'>
```

Clicking the header—or focusing it via `Tab` and pressing `Enter` or `Space`—calls `toggleSuite(hdr)`, which toggles `.collapsed` on the parent `<section class='suite'>` and updates `aria-expanded` to `'false'` or `'true'`. CSS handles the chevron rotation (`.suite.collapsed .suite-hdr .chev { transform: rotate(-90deg); }`) and hides child cases (`.suite.collapsed .case { display: none !important; }`) independently of `.hidden`, so expanding a suite preserves the active status filter and search query.

## KPI Pass Rate Formatting

The **Pass Rate** KPI card formats `summary["pass_rate_pct"]` through `format_pct(val)` using integer half-up rounding to one decimal place:

```kirana
clamped = val if val > 0.0 else 0.0
tenths = int(clamped * 10.0 + 0.5)
```

For example, `77.7777` displays as `77.8%`, `99.96` displays as `100.0%`, and both `0.0` and negative values display as `0.0%`.

## Related Documentation

- [How to Customize the HTML Dashboard](../how-to/customize-html-dashboard.md)
- [Architecture and Pipeline](../topics/architecture-and-pipeline.md)
- [JSON Schema Reference](../reference/json-schema.md)
