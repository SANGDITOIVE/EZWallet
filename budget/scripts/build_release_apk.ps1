param(
    [Parameter(Mandatory = $true)]
    [string]$VersionName,

    [Parameter(Mandatory = $true)]
    [int]$VersionCode,

    [string]$ApkBaseUrl = "",
    [string]$GithubRepo = "https://github.com/SANGDITOIVE/EZWallet",
    [string]$Changelog = "",
    [switch]$ForceUpdate,
    [string]$FlutterBin = "D:\SDK\flutter\bin\flutter.bat"
)

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot
Push-Location $projectRoot

try {
    $keyProps = Join-Path $projectRoot "android\key.properties"
    if (-not (Test-Path $keyProps)) {
        throw "Thieu android\key.properties. Hay tao keystore co dinh truoc khi build release."
    }

    if ([string]::IsNullOrWhiteSpace($env:ANDROID_HOME) -and (Test-Path "D:\SDK\platforms")) {
        $env:ANDROID_HOME = "D:\SDK"
        $env:ANDROID_SDK_ROOT = "D:\SDK"
    }
    if ([string]::IsNullOrWhiteSpace($env:JAVA_HOME)) {
        $candidateJdks = @(
            "D:\Applications\ANDROIDSTUDIO\jbr",
            "C:\Program Files\Android\Android Studio\jbr"
        )
        foreach ($jdk in $candidateJdks) {
            if (Test-Path (Join-Path $jdk "bin\javac.exe")) {
                $env:JAVA_HOME = $jdk
                $env:PATH = "$(Join-Path $jdk 'bin');$env:PATH"
                break
            }
        }
    }

    Write-Host "Building signed release APK v$VersionName ($VersionCode)..." -ForegroundColor Cyan
    $debugInfoDir = Join-Path $projectRoot "build\debug-info"
    New-Item -ItemType Directory -Path $debugInfoDir -Force | Out-Null
    $buildArgs = @(
        "build", "apk", "--release",
        "--build-name=$VersionName",
        "--build-number=$VersionCode",
        "--obfuscate",
        "--split-debug-info=$debugInfoDir"
    )
    $oauthDefines = Join-Path $projectRoot "oauth_defines.json"
    if (Test-Path $oauthDefines) {
        Write-Host "Using OAuth defines from oauth_defines.json" -ForegroundColor DarkCyan
        $buildArgs += "--dart-define-from-file=$oauthDefines"
    }
    & $FlutterBin @buildArgs
    if ($LASTEXITCODE -ne 0) {
        throw "flutter build apk that bai (exit code $LASTEXITCODE)."
    }

    $sourceApk = Join-Path $projectRoot "build\app\outputs\flutter-apk\app-release.apk"
    if (-not (Test-Path $sourceApk)) {
        throw "Khong tim thay $sourceApk"
    }

    $distDir = Join-Path $projectRoot "build\release-dist"
    New-Item -ItemType Directory -Path $distDir -Force | Out-Null

    $apkFileName = "ezwallet-$VersionName+$VersionCode.apk"
    $destApk = Join-Path $distDir $apkFileName
    Copy-Item -Path $sourceApk -Destination $destApk -Force

    $sha256 = (Get-FileHash -Path $destApk -Algorithm SHA256).Hash.ToLowerInvariant()
    $githubAssetFileName = $apkFileName -replace '\+', '.'
    $cleanBase = $ApkBaseUrl.TrimEnd("/")
    if ([string]::IsNullOrWhiteSpace($cleanBase) -and -not [string]::IsNullOrWhiteSpace($GithubRepo)) {
        $cleanRepo = $GithubRepo.TrimEnd("/")
        $cleanBase = "$cleanRepo/releases/download/v$VersionName+$VersionCode"
    }
    $apkUrl = if ([string]::IsNullOrWhiteSpace($cleanBase)) {
        "https://REPLACE_WITH_YOUR_HOST/$githubAssetFileName"
    } else {
        "$cleanBase/$githubAssetFileName"
    }

    $manifest = [ordered]@{
        versionCode = $VersionCode
        versionName = $VersionName
        apkUrl      = $apkUrl
        sha256      = $sha256
        changelog   = $Changelog
        forceUpdate = [bool]$ForceUpdate
        publishedAt = (Get-Date).ToUniversalTime().ToString("o")
    }

    $manifestJson = $manifest | ConvertTo-Json -Depth 4
    $manifestPath = Join-Path $distDir "version.json"
    [System.IO.File]::WriteAllText($manifestPath, $manifestJson, [System.Text.UTF8Encoding]::new($false))

    # Keep only the 3 newest APKs in build\release-dist to prevent disk bloat
    $oldApks = Get-ChildItem -LiteralPath $distDir -Filter "ezwallet-*.apk" -File |
        Sort-Object LastWriteTime -Descending |
        Select-Object -Skip 3
    foreach ($oldApk in $oldApks) {
        Remove-Item -LiteralPath $oldApk.FullName -Force -ErrorAction SilentlyContinue
    }

    Write-Host ""
    Write-Host "Build thanh cong!" -ForegroundColor Green
    Write-Host "APK     : $destApk"
    Write-Host "Manifest: $manifestPath"
    Write-Host "SHA-256 : $sha256"
} finally {
    Pop-Location
}
