# 一键跑纯逻辑测试（ISSUE-033）。
# 背景：本机 flutter test 起不来（Unable to connect to flutter_tester process，
# WebSocket upgrade 失败），所以测试走纯 dart 脚本；本脚本是它们的统一入口。
# 用法：powershell -File tools\run-logic-tests.ps1
# 退出码：0 = 全绿；1 = 有失败。

$ErrorActionPreference = 'Continue'
$dart = "F:\flutter-sdk\bin\cache\dart-sdk\bin\dart.exe"
if (-not (Test-Path $dart)) {
    Write-Output "找不到 dart.exe：$dart"
    exit 1
}

$testDir = Join-Path $PSScriptRoot "..\app\test\logic"
$failed = 0
$total = 0

Get-ChildItem -Path $testDir -Filter "*_test.dart" | Sort-Object Name | ForEach-Object {
    $total++
    Write-Output ""
    Write-Output "== $($_.Name) =="
    & $dart run $_.FullName
    if ($LASTEXITCODE -ne 0) {
        $failed++
        Write-Output "== $($_.Name) 失败 =="
    }
}

Write-Output ""
if ($failed -gt 0) {
    Write-Output "逻辑测试：$($total - $failed)/$total 通过，$failed 个文件失败"
    exit 1
}
Write-Output "逻辑测试：$total/$total 全部通过"
exit 0
