# How to Integrate GitHub Actions and CI

Publish JUnit XML test summaries, upload offline HTML report artifacts, and enforce failing build status in GitHub Actions, GitLab CI, and Jenkins.

When tests fail in CI, you still want the interactive HTML dashboard and JUnit failure annotations published before the job turns red. The key pattern is:

1. Run `kirana test --json <results.json>` while recording its exit status without aborting the job immediately.
2. Run `kiranareport` whenever `<results.json>` exists to emit HTML, JSON, and JUnit XML.
3. Publish the JUnit XML and upload the HTML/JSON artifacts.
4. Re-exit with a non-zero status if step 1 failed.

> [!IMPORTANT]
> `kiranareport` exits with `0` whenever it renders reports cleanly, **even if the input JSON contains failing tests**. Always propagate the exit status of `kirana test --json` (not `kiranareport`) to block broken merges.

## GitHub Actions

This workflow posts inline Pull Request test summaries via `mikepenz/action-junit-report`, uploads `report.html`, `report.json`, and `junit.xml` as downloadable artifacts, and fails the job when any test fails.

```yaml
name: Test and Report

on:
  push:
    branches: [main]
  pull_request:

permissions:
  contents: read
  checks: write
  pull-requests: write

jobs:
  test-and-report:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout repository
        uses: actions/checkout@v4

      - name: Run KiranaLang tests
        id: run_tests
        continue-on-error: true
        run: |
          mkdir -p .kirana/artifacts dist/reports
          kirana test --json .kirana/artifacts/results.json

      - name: Generate HTML, JSON, and JUnit XML reports
        if: always() && hashFiles('.kirana/artifacts/results.json') != ''
        run: |
          kiranareport .kirana/artifacts/results.json \
            --html dist/reports/report.html \
            --json dist/reports/report.json \
            --junit dist/reports/junit.xml \
            --title "${{ github.repository }} CI Report" \
            --description "Branch: ${{ github.ref_name }} | Commit: ${{ github.sha }}" \
            --tested-by "GitHub Actions"

      - name: Publish JUnit PR test summary
        if: always() && hashFiles('dist/reports/junit.xml') != ''
        uses: mikepenz/action-junit-report@v4
        with:
          report_paths: 'dist/reports/junit.xml'
          check_name: 'KiranaLang Test Results'
          fail_on_failure: false

      - name: Upload report artifacts
        if: always() && hashFiles('dist/reports/report.html') != ''
        uses: actions/upload-artifact@v4
        with:
          name: kiranareport-artifacts
          path: |
            dist/reports/report.html
            dist/reports/report.json
            dist/reports/junit.xml
          retention-days: 30

      - name: Enforce test exit status
        if: steps.run_tests.outcome == 'failure'
        run: exit 1
```

### Matrix Builds (Linux, Windows, macOS)

When running a matrix strategy, include the OS or target name in both the `--description` flag and the uploaded artifact name so artifacts do not collide:

```yaml
      - name: Upload report artifacts
        if: always() && hashFiles('dist/reports/report.html') != ''
        uses: actions/upload-artifact@v4
        with:
          name: kiranareport-${{ matrix.target }}
          path: dist/reports/
```

On Windows PowerShell runners, invoke the compiled native binary with `.\dist\kiranareport.exe` and guard missing files with `Test-Path`:

```powershell
$rc = 0
kirana test --json .kirana/artifacts/results.json
if ($LASTEXITCODE -ne 0) { $rc = $LASTEXITCODE }

if (Test-Path .kirana/artifacts/results.json) {
    .\dist\kiranareport.exe .kirana/artifacts/results.json `
      --html dist/reports/report.html `
      --json dist/reports/report.json `
      --junit dist/reports/junit.xml `
      --title "Windows x86_64 CI" `
      --tested-by "GitHub Actions"
    if ($LASTEXITCODE -ne 0 -and $rc -eq 0) { $rc = $LASTEXITCODE }
}
exit $rc
```

## GitLab CI

GitLab CI displays JUnit test suites natively in Merge Request widgets when declared under `artifacts:reports:junit`, while `artifacts:paths` preserves the offline HTML dashboard for download.

```yaml
test:
  stage: test
  script:
    - mkdir -p .kirana/artifacts dist/reports
    - |
      set +e
      kirana test --json .kirana/artifacts/results.json
      TEST_RC=$?
      set -e
      if [ -f .kirana/artifacts/results.json ]; then
        kiranareport .kirana/artifacts/results.json \
          --html dist/reports/report.html \
          --json dist/reports/report.json \
          --junit dist/reports/junit.xml \
          --title "$CI_PROJECT_PATH Pipeline #$CI_PIPELINE_ID" \
          --description "Branch: $CI_COMMIT_REF_NAME | Commit: $CI_COMMIT_SHORT_SHA" \
          --tested-by "GitLab CI"
      fi
      exit $TEST_RC
  artifacts:
    when: always
    expire_in: 30 days
    paths:
      - dist/reports/report.html
      - dist/reports/report.json
      - dist/reports/junit.xml
    reports:
      junit: dist/reports/junit.xml
```

## Jenkins (Declarative Pipeline)

Use `post { always { ... } }` to render reports and archive both the JUnit XML (for Jenkins' built-in test trend chart) and the standalone HTML dashboard:

```groovy
pipeline {
  agent any
  stages {
    stage('Test') {
      steps {
        sh '''
          mkdir -p .kirana/artifacts dist/reports
          kirana test --json .kirana/artifacts/results.json
        '''
      }
    }
  }
  post {
    always {
      sh '''
        if [ -f .kirana/artifacts/results.json ]; then
          kiranareport .kirana/artifacts/results.json \
            --html dist/reports/report.html \
            --json dist/reports/report.json \
            --junit dist/reports/junit.xml \
            --title "${JOB_NAME} #${BUILD_NUMBER}" \
            --description "Branch: ${BRANCH_NAME:-local}" \
            --tested-by "Jenkins"
        fi
      '''
      junit allowEmptyResults: true, testResults: 'dist/reports/junit.xml'
      archiveArtifacts artifacts: 'dist/reports/report.html,dist/reports/report.json', allowEmptyArchive: true
    }
  }
}
```

## Troubleshooting CI Pipelines

- **JUnit parser fails with "invalid XML character":** Make sure you pass the XML produced by `JUnitReporter` (which strips illegal XML 1.0 control characters `0x00–0x08`, `0x0B`, `0x0C`, `0x0E–0x1F` via `esc_xml()`), rather than hand-crafting XML from raw logs.
- **No report files appear when tests crash early:** If `kirana test` aborts due to a syntax or compile error before writing `results.json`, the file check (`hashFiles(...) != ''` or `[ -f ... ]`) avoids masking the compile failure with a `kiranareport` missing-file error.
- **`dist/reports/report.html` is unexpectedly created:** Check that you passed `--junit` or `--json`. The CLI only falls back to `dist/reports/report.html` when none of `--html`, `--json`, or `--junit` is provided.

## Related Guides

- [CLI Reference](../reference/cli.md)
- [JUnit XML Format Reference](../reference/junit-xml-format.md)
- [How to Handle Failures, Skips, and Errors](../how-to/handle-failures-skips-and-errors.md)
