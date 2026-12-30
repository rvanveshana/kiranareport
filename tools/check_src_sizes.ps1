$ErrorActionPreference = "Stop"
$limit = 450
$files = Get-ChildItem -Path "src", "cli", "tests" -Recurse -File -Include *.krn -ErrorAction SilentlyContinue
$violations = @()
foreach ($f in $files) {
    $lines = (Get-Content $f.FullName | Measure-Object -Line).Lines
    if ($lines -gt $limit) {
        $violations += [PSCustomObject]@{ File = $f.FullName; Lines = $lines; Limit = $limit }
    }
}
if ($violations.Count -gt 0) {
    $violations | Format-Table -AutoSize
    exit 1
}
Write-Host "All kiranareport files satisfy the $limit-line budget."
