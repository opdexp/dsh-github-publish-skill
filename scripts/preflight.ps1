[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectPath
)

# Read-only preflight for publishing a project to GitHub.
# Compatible with Windows PowerShell 5.1 and PowerShell 7+. ASCII-only output.
# Never prints matched secret values: only rule id, relative path, line number.

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

try {
    $root = (Resolve-Path -LiteralPath $ProjectPath -ErrorAction Stop).ProviderPath
} catch {
    Write-Output (@{ error = "project path not found: $ProjectPath" } | ConvertTo-Json)
    exit 1
}
if (-not (Test-Path -LiteralPath $root -PathType Container)) {
    Write-Output (@{ error = "not a directory: $root" } | ConvertTo-Json)
    exit 1
}
$root = $root.TrimEnd('\', '/')
if ($root -eq '') { $root = '\' }

$excludedDirNames = @(
    '.git', '.dsh', 'node_modules', '.pnpm-store', 'bower_components', 'jspm_packages',
    '.venv', 'venv', '.tox', '.nox', '__pycache__', '.pytest_cache', '.mypy_cache',
    '.ruff_cache', '.hypothesis', '.ipynb_checkpoints', 'site-packages',
    'dist', 'build', 'out', 'target', 'bin', 'obj', 'coverage', '.coverage',
    '.next', '.nuxt', '.output', '.svelte-kit', '.angular', '.turbo', '.parcel-cache',
    '.gradle', '.cache', '.idea', '.vs', 'DerivedData', 'Pods', '.dart_tool',
    '.terraform', '.serverless', 'vendor'
)

$filenameRules = @(
    @{ id = 'env-file';            pattern = '^\.env(\..+)?$'; exclude = '^\.env\.(example|sample|template)$' },
    @{ id = 'secret-file';         pattern = '(?i)^.*\.(pem|key|p12|pfx|jks|keystore|kdbx|ovpn|ppk)$' },
    @{ id = 'private-key-file';    pattern = '(?i)^id_(rsa|dsa|ecdsa|ed25519)$' },
    @{ id = 'credentials-file';    pattern = '(?i)^(\.npmrc|\.pypirc|\.netrc|_netrc|\.git-credentials|\.htpasswd)$' },
    @{ id = 'credentials-file';    pattern = '(?i)^(credentials?(\.json|\.ya?ml|\.toml|\.txt)?|client[_-]?secret.*\.json|service[-_]?account.*\.json|secrets?\.(json|ya?ml|toml|env))$' }
)

$rxGithub   = [regex]::new('\b(?:gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,})\b')
$rxPrivKey  = [regex]::new('-----BEGIN (?:[A-Z0-9]+ )?PRIVATE KEY-----')
$rxAws      = [regex]::new('\bAKIA[0-9A-Z]{16}\b')
$rxSk       = [regex]::new('\bsk-(?:proj-|ant-api\d+-|svcacct-)?[A-Za-z0-9_\-]{20,}\b')
$rxGoogle   = [regex]::new('\bAIza[0-9A-Za-z_\-]{35}\b')
$rxSlack    = [regex]::new('\bxox[baprs]-[A-Za-z0-9\-]{10,}\b')
$rxBearer   = [regex]::new('(?i)\bBearer\s+[A-Za-z0-9\-._~+/]{20,}=*')
$rxJwt      = [regex]::new('\beyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\b')
$rxConn     = [regex]::new('(?i)\b(?:postgres(?:ql)?|mysql|mongodb(?:\+srv)?|redis|amqp|mssql)://[^/\s:@]+:[^/\s@]+@')
$rxNpm      = [regex]::new('\bnpm_[A-Za-z0-9]{30,}\b')
$rxPypi     = [regex]::new('\bpypi-[A-Za-z0-9_\-]{20,}\b')
$rxGenericQuoted = [regex]::new(@'
(?i)["']?(?:api[_-]?key|apikey|secret(?:[_-]?key)?|client[_-]?secret|access[_-]?token|auth[_-]?token|refresh[_-]?token|password|passwd|pwd|token)["']?\s*[:=]\s*["'][^"'\r\n]{8,}["']
'@.Trim())
$rxGenericBare = [regex]::new(@'
(?i)^\s*["']?(?:api[_-]?key|apikey|secret(?:[_-]?key)?|client[_-]?secret|access[_-]?token|auth[_-]?token|refresh[_-]?token|password|passwd|pwd)["']?\s*[:=]\s*[A-Za-z0-9_\-./+@]{8,}\s*$
'@.Trim())

$contentRules = @(
    @{ id = 'github-token';            rx = $rxGithub },
    @{ id = 'private-key';             rx = $rxPrivKey },
    @{ id = 'aws-access-key';          rx = $rxAws },
    @{ id = 'sk-api-key';              rx = $rxSk },
    @{ id = 'google-api-key';          rx = $rxGoogle },
    @{ id = 'slack-token';             rx = $rxSlack },
    @{ id = 'bearer-token';            rx = $rxBearer },
    @{ id = 'jwt-token';               rx = $rxJwt },
    @{ id = 'connection-string-secret'; rx = $rxConn },
    @{ id = 'npm-token';               rx = $rxNpm },
    @{ id = 'pypi-token';              rx = $rxPypi },
    @{ id = 'secret-assignment';       rx = $rxGenericQuoted },
    @{ id = 'secret-assignment';       rx = $rxGenericBare }
)

$maxFindings = 200
$maxScanFileBytes = 2MB
$maxTotalScanBytes = 256MB
$largeWarnBytes = 50 * 1024 * 1024
$largeBlockBytes = 100 * 1024 * 1024
$maxListItems = 100

$findings = New-Object System.Collections.ArrayList
$largeFiles = New-Object System.Collections.ArrayList
$excludedDirs = New-Object System.Collections.ArrayList
$errors = New-Object System.Collections.ArrayList
$findingsTruncated = $false
$scanCapped = $false
$binarySkipped = 0
$oversizeSkipped = 0
$fileCount = 0
$totalBytes = [long]0
$scannedBytes = [long]0

function Add-Finding {
    param([string]$Rule, [string]$File, [int]$Line)
    if ($script:findings.Count -ge $script:maxFindings) {
        $script:findingsTruncated = $true
        return
    }
    [void]$script:findings.Add([pscustomobject]@{ rule = $Rule; file = $File; line = $Line })
}

function Get-RelativePath {
    param([string]$FullName)
    $r = $FullName.Substring($script:root.Length).TrimStart('\', '/')
    return ($r -replace '\\', '/')
}

try {
    $stack = New-Object System.Collections.Stack
    $stack.Push($root)

    while ($stack.Count -gt 0) {
        $dir = [string]$stack.Pop()
        try {
            $children = @(Get-ChildItem -LiteralPath $dir -Force -ErrorAction Stop)
        } catch {
            if ($script:errors.Count -lt $script:maxListItems) {
                [void]$script:errors.Add("cannot list directory: $(Get-RelativePath $dir)")
            }
            continue
        }

        foreach ($child in $children) {
            $rel = Get-RelativePath $child.FullName
            if ($child.PSIsContainer) {
                if (($child.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
                $name = $child.Name
                $skip = $false
                foreach ($ex in $script:excludedDirNames) {
                    if ([string]::Equals($ex, $name, [StringComparison]::OrdinalIgnoreCase)) { $skip = $true; break }
                }
                if ($skip) {
                    if ($script:excludedDirs.Count -lt $script:maxListItems) { [void]$script:excludedDirs.Add($rel) }
                    continue
                }
                $stack.Push($child.FullName)
                continue
            }

            $script:fileCount++
            $len = [long]$child.Length
            $script:totalBytes += $len

            if ($len -gt $script:largeBlockBytes) {
                if ($script:largeFiles.Count -lt $script:maxListItems) {
                    [void]$script:largeFiles.Add([pscustomobject]@{ file = $rel; bytes = $len; severity = 'block' })
                }
            } elseif ($len -gt $script:largeWarnBytes) {
                if ($script:largeFiles.Count -lt $script:maxListItems) {
                    [void]$script:largeFiles.Add([pscustomobject]@{ file = $rel; bytes = $len; severity = 'warn' })
                }
            }

            foreach ($rule in $script:filenameRules) {
                if ($child.Name -match $rule.pattern) {
                    if ($rule.exclude -and ($child.Name -match $rule.exclude)) { continue }
                    Add-Finding -Rule $rule.id -File $rel -Line 0
                }
            }

            if ($len -gt $script:maxScanFileBytes) {
                $script:oversizeSkipped++
                continue
            }
            if (($script:scannedBytes + $len) -gt $script:maxTotalScanBytes) {
                $script:scanCapped = $true
                continue
            }

            try {
                $bytes = [IO.File]::ReadAllBytes($child.FullName)
            } catch {
                if ($script:errors.Count -lt $script:maxListItems) {
                    [void]$script:errors.Add("cannot read file: $rel")
                }
                continue
            }

            $isBinary = $false
            $checkLen = [Math]::Min($bytes.Length, 8000)
            for ($i = 0; $i -lt $checkLen; $i++) {
                if ($bytes[$i] -eq 0) { $isBinary = $true; break }
            }
            if ($isBinary) {
                $script:binarySkipped++
                continue
            }

            $script:scannedBytes += $bytes.Length
            $text = [System.Text.Encoding]::UTF8.GetString($bytes)
            $lines = $text -split "`r?`n"
            for ($ln = 0; $ln -lt $lines.Length; $ln++) {
                $line = $lines[$ln]
                if ($line.Length -eq 0) { continue }
                foreach ($rule in $script:contentRules) {
                    if ($rule.rx.IsMatch($line)) {
                        Add-Finding -Rule $rule.id -File $rel -Line ($ln + 1)
                    }
                }
            }
        }
    }
} catch {
    [void]$errors.Add("preflight interrupted: $($_.Exception.Message)")
}

$result = [ordered]@{
    project            = $root
    fileCount          = $fileCount
    totalBytes         = $totalBytes
    scannedBytes       = $scannedBytes
    contentScanCapped  = $scanCapped
    findingsTruncated  = $findingsTruncated
    binarySkipped      = $binarySkipped
    oversizeSkipped    = $oversizeSkipped
    findings           = @($findings)
    largeFiles         = @($largeFiles)
    generatedDirs      = @($excludedDirs)
    errors             = @($errors)
    limits             = [ordered]@{
        maxFindings        = $maxFindings
        maxScanFileBytes   = $maxScanFileBytes
        maxTotalScanBytes  = $maxTotalScanBytes
        largeWarnBytes     = $largeWarnBytes
        largeBlockBytes    = $largeBlockBytes
    }
    note = 'Read-only heuristic scan. Matched values are intentionally omitted. Review every finding in context; this is not a guarantee.'
}

$result | ConvertTo-Json -Depth 6
exit 0
