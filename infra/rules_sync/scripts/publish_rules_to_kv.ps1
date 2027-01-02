param(
    [Parameter(Mandatory = $true)]
    [string]$WorkerBaseUrl,

    [string]$RulesPath = "",
    [string]$WranglerBin = ""
)

$ErrorActionPreference = "Stop"

$scriptDir = $PSScriptRoot
$infraDir = Split-Path -Parent $scriptDir
$repoRoot = Split-Path -Parent (Split-Path -Parent $infraDir)
$workerDir = Join-Path $infraDir "cloudflare-worker"

if ([string]::IsNullOrWhiteSpace($RulesPath)) {
    $RulesPath = Join-Path $repoRoot "budget\assets\rules\vn_bank_rules.json"
}
if ([string]::IsNullOrWhiteSpace($WranglerBin)) {
    $WranglerBin = Join-Path $repoRoot "mcp_server\node_modules\.bin\wrangler.cmd"
}

if (-not (Test-Path $RulesPath)) {
    throw "Rules file not found: $RulesPath"
}
if (-not (Test-Path $WranglerBin)) {
    throw "Wrangler CLI not found: $WranglerBin"
}

$cleanBase = $WorkerBaseUrl.TrimEnd("/")
$rulesPublicUrl = "$cleanBase/v1/rules"
$validatorPy = Join-Path $scriptDir "validate_and_sign_rules.py"
$tempManifest = Join-Path $env:TEMP ("ezwallet_rules_manifest_" + [Guid]::NewGuid().ToString("N") + ".json")

try {
    Write-Host "1/3 Validating rules schema, ReDoS (<5ms), and generating manifest..." -ForegroundColor Cyan
    python $validatorPy $RulesPath $tempManifest $rulesPublicUrl
    if ($LASTEXITCODE -ne 0) {
        throw "validate_and_sign_rules.py failed (exit code $LASTEXITCODE)"
    }

    Write-Host "2/3 Uploading rules:pack and rules:manifest to remote Cloudflare KV..." -ForegroundColor Cyan
    Push-Location $workerDir
    try {
        & $WranglerBin kv key put --binding RULES_QUORUM_KV --remote "rules:pack" --path $RulesPath
        if ($LASTEXITCODE -ne 0) {
            throw "Failed uploading rules:pack to KV"
        }
        & $WranglerBin kv key put --binding RULES_QUORUM_KV --remote "rules:manifest" --path $tempManifest
        if ($LASTEXITCODE -ne 0) {
            throw "Failed uploading rules:manifest to KV"
        }
    } finally {
        Pop-Location
    }

    Write-Host "3/3 Verifying live endpoints and SHA-256 integrity..." -ForegroundColor Cyan
    $manifestResp = Invoke-WebRequest -Uri "$cleanBase/v1/rules/manifest" -UseBasicParsing -TimeoutSec 15
    if ($manifestResp.StatusCode -ne 200) {
        throw "Manifest endpoint returned HTTP $($manifestResp.StatusCode)"
    }
    $manifestObj = ([System.Text.Encoding]::UTF8.GetString($manifestResp.RawContentStream.ToArray())) | ConvertFrom-Json

    $rulesResp = Invoke-WebRequest -Uri $rulesPublicUrl -UseBasicParsing -TimeoutSec 15
    if ($rulesResp.StatusCode -ne 200) {
        throw "Rules endpoint returned HTTP $($rulesResp.StatusCode)"
    }
    $rulesBytes = $rulesResp.RawContentStream.ToArray()
    $sha256Alg = [System.Security.Cryptography.SHA256]::Create()
    try {
        $liveSha = ($sha256Alg.ComputeHash($rulesBytes) | ForEach-Object { $_.ToString("x2") }) -join ""
    } finally {
        $sha256Alg.Dispose()
    }

    if ($liveSha -ne $manifestObj.sha256.ToLowerInvariant()) {
        throw "SHA-256 mismatch! live=$liveSha manifest=$($manifestObj.sha256)"
    }

    Write-Host "OK: Published rulesVersion=$($manifestObj.rulesVersion), sha256=$liveSha" -ForegroundColor Green
} finally {
    if (Test-Path $tempManifest) {
        Remove-Item -Path $tempManifest -Force -ErrorAction SilentlyContinue
    }
}
