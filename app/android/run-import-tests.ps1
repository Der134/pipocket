$ErrorActionPreference = 'Stop'
$cache = if ($env:GRADLE_USER_HOME) { $env:GRADLE_USER_HOME } else { Join-Path $env:USERPROFILE '.gradle' }
$jars = Get-ChildItem (Join-Path $cache 'caches/modules-2/files-2.1') -Recurse -Filter '*.jar' |
    Where-Object { $_.FullName -match '(kotlin-compiler-embeddable\\2.4.0|kotlin-stdlib\\2.4.0|kotlin-script-runtime\\2.4.0|kotlin-reflect\\|trove4j\\|kotlinx-coroutines-core-jvm\\|annotations\\)' }
if (-not ($jars | Where-Object Name -eq 'kotlin-compiler-embeddable-2.4.0.jar')) { throw 'Cached Kotlin 2.4.0 compiler required' }
$compilerCp = $jars.FullName -join ';'
$java = Join-Path $env:JAVA_HOME 'bin/java.exe'
$testTemp = Join-Path ([IO.Path]::GetTempPath()) ('pipocket-import-tests-' + [Guid]::NewGuid())
New-Item -ItemType Directory -Path $testTemp | Out-Null
try {
    $packagePath = 'app/src/main/kotlin/com/pipocket/pipocket'
    $sources = @((Join-Path $PSScriptRoot "$packagePath/SafeImporter.kt"),
        (Join-Path $PSScriptRoot "$packagePath/SafePickedFile.kt"),
        (Join-Path $PSScriptRoot "$packagePath/FgsCompletion.kt")) +
        (Get-ChildItem (Join-Path $PSScriptRoot 'app/src/test/kotlin/com/pipocket/pipocket') -Filter '*.kt').FullName
    $jar = Join-Path $testTemp 'tests.jar'
    & $java -cp $compilerCp org.jetbrains.kotlin.cli.jvm.K2JVMCompiler -no-stdlib -no-reflect -classpath $compilerCp -d $jar $sources
    if ($LASTEXITCODE -ne 0) { throw 'Kotlin test compilation failed' }
    $failed = 0
    foreach ($entry in @('ImportSafetyTestKt', 'ImportBoundaryTestKt', 'PickedFileTestKt', 'FgsCompletionTestKt', 'OrphanRecoveryTestKt', 'PlatformContractTestKt')) {
        & $java -cp "$jar;$compilerCp" "com.pipocket.pipocket.$entry" $PSScriptRoot
        if ($LASTEXITCODE -ne 0) { $failed++ }
    }
    if ($failed -gt 0) { throw "$failed Kotlin test programs failed" }
} finally {
    $resolved = [IO.Path]::GetFullPath($testTemp)
    if ([IO.Path]::GetDirectoryName($resolved) -ne [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')) {
        throw 'Unexpected test cleanup path'
    }
    Remove-Item -LiteralPath $resolved -Recurse -Force
}
