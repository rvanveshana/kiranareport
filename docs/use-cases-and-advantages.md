# KiranaReport Use Cases & Advantages

## Key Advantages

1. **Zero External Dependencies (100% Offline)**: Reports open instantly in any browser on air-gapped networks or CI artifacts with zero CDN requests, and the reporter itself requires zero Python/Node runtimes.
2. **Unified HTML + JSON + JUnit Output**: Share one clean test run across human QA reviewers (`report.html`), automated trend dashboards (`report.json`), and GitHub Actions / Jenkins (`junit.xml`).
3. **VM & Native AOT Parity**: Works both inline inside `kirana run` test scripts and compiled into a standalone ~1 MB `kiranareport.exe` CLI binary.

## Ideal Use Cases

- **CI/CD Quality Gates**: Run `kirana test --json` on every PR and upload `report.html` + `junit.xml` as GitHub Actions artifacts.
- **Desktop & Enterprise QA Sign-Off**: Share executive-ready HTML test dashboards with captured dark-terminal logs and exact millisecond timings.
- **Regression & Benchmark Trend Tracking**: Archive `report.json` across releases to alert on pass-rate drops or test latency regressions.
