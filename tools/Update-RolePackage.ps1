<#
.SYNOPSIS
  Update an Exastro ITA role package (Ansible-LegacyRole > Role package list) with a zip file.

.DESCRIPTION
  1. Convert the zip file to Base64.
  2. Get item_no and last_update_date_time of the package (filter API).
  3. Send an Update to the maintenance/all API.

  Notes:
  - This file is ASCII only and uses no double quotes, so it works with any
    file encoding (with or without BOM) on Windows PowerShell 5.1 and PowerShell 7.
    The package name (Japanese) is built from Unicode code points below.
  - curl.exe (Windows built-in) is used, not the PowerShell alias 'curl'.
  - The request body is written to a temp file (UTF-8 without BOM) and passed
    with --data-binary @file, because the Base64 text is too long for a command line.
  - The password is not stored in this file. It is asked at run time.

.EXAMPLE
  PS> .\Update-RolePackage.ps1 -ItaUrl 'http://<host>:<port>'
  PS> .\Update-RolePackage.ps1 -ItaUrl 'https://<host>:<port>' -Insecure
#>
[CmdletBinding()]
param(
    # Exastro URL (the part of the browser URL before '/myorg/...')
    [string]$ItaUrl = 'http://<host>:<port>',
    [string]$Organization = 'myorg',
    [string]$Workspace = 'dev1',
    # Use with https and a self-signed certificate (curl -k)
    [switch]$Insecure
)

$ErrorActionPreference = 'Stop'

# ---- Hard-coded values ------------------------------------------------------
# Package name: U+30ED U+30B0 U+53CE U+96C6 U+81EA U+52D5 U+5316
$PackageName = -join ([char[]](0x30ED, 0x30B0, 0x53CE, 0x96C6, 0x81EA, 0x52D5, 0x5316))
$ZipFileName = 'log_collect_auto_role_package.zip'
$ZipPath     = Join-Path $PSScriptRoot $ZipFileName   # put the zip next to this script
# -----------------------------------------------------------------------------

$ItaApi    = '{0}/api/{1}/workspaces/{2}/ita' -f $ItaUrl, $Organization, $Workspace
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$CrLf      = [string][char]13 + [char]10

if (-not (Test-Path -LiteralPath $ZipPath)) {
    throw ('zip not found: {0}' -f $ZipPath)
}

# ---- Credentials (Basic auth; the header is passed to curl.exe via a temp file) ----
$User    = Read-Host 'Exastro user'
$SecPass = Read-Host 'Password' -AsSecureString
$Bstr    = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecPass)
try {
    $Plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($Bstr)
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($Bstr)
}
$BasicValue = [Convert]::ToBase64String($Utf8NoBom.GetBytes($User + ':' + $Plain))
$Plain = $null

$TmpDir     = Join-Path ([IO.Path]::GetTempPath()) ('ita_' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $TmpDir | Out-Null
$HeaderFile = Join-Path $TmpDir 'header.txt'
$BodyFile   = Join-Path $TmpDir 'body.json'
$RespFile   = Join-Path $TmpDir 'response.json'

$headerText = 'Authorization: Basic ' + $BasicValue + $CrLf + 'Content-Type: application/json' + $CrLf
[IO.File]::WriteAllText($HeaderFile, $headerText, $Utf8NoBom)
$BasicValue = $null
$headerText = $null

# POST with curl.exe and return the response JSON as an object
function Invoke-ItaPost {
    param([string]$Path, [string]$Json)

    [IO.File]::WriteAllText($BodyFile, $Json, $Utf8NoBom)

    $curlArgs = @('-s', '-S', '-X', 'POST',
                  '-H', ('@' + $HeaderFile),
                  '--data-binary', ('@' + $BodyFile),
                  '-o', $RespFile,
                  '-w', '%{http_code}',
                  ($ItaApi + $Path))
    if ($Insecure) { $curlArgs = @('-k') + $curlArgs }

    $status = & curl.exe @curlArgs
    if ($LASTEXITCODE -ne 0) {
        throw ('curl.exe failed (exit code {0}): {1}' -f $LASTEXITCODE, $Path)
    }

    $text = [IO.File]::ReadAllText($RespFile, [Text.Encoding]::UTF8)
    if ($status -ne '200') {
        throw ('HTTP {0} : {1}{2}{3}' -f $status, $Path, $CrLf, $text)
    }
    return ($text | ConvertFrom-Json)
}

try {
    # ---- 1. zip -> Base64 --------------------------------------------------------
    $ZipB64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($ZipPath))
    Write-Host ('Base64 converted: {0} ({1:N0} bytes)' -f $ZipFileName, (Get-Item -LiteralPath $ZipPath).Length)

    # ---- 2. Current item_no / last_update_date_time -----------------------------
    $list = Invoke-ItaPost -Path '/menu/role_package_list/filter/' -Json '{}'
    $cur = @($list.data | ForEach-Object { $_.parameter } |
             Where-Object { $_.role_package_name -eq $PackageName -and $_.discard -eq '0' })

    if ($cur.Count -ne 1) {
        throw ('Role package {0} found {1} times (must be exactly 1).' -f $PackageName, $cur.Count)
    }
    $cur = $cur[0]
    Write-Host ('Target: {0} (item_no {1} / last update {2})' -f $PackageName, $cur.item_no, $cur.last_update_date_time)

    # ---- 3. Send Update ----------------------------------------------------------
    $body = @(
        [ordered]@{
            type      = 'Update'
            parameter = [ordered]@{
                item_no                      = $cur.item_no
                role_package_name            = $PackageName
                zip_format_role_package_file = $ZipFileName
                description                  = $cur.description
                last_update_date_time        = $cur.last_update_date_time
                discard                      = '0'
            }
            file      = [ordered]@{
                zip_format_role_package_file = $ZipB64
            }
        }
    )
    # Pass with -InputObject so that a one-element array stays an array
    $json = ConvertTo-Json -InputObject $body -Depth 5 -Compress

    $res = Invoke-ItaPost -Path '/menu/role_package_list/maintenance/all/' -Json $json

    if ($res.message -eq 'SUCCESS') {
        Write-Host ('Updated (Update count: {0}).' -f $res.data.Update) -ForegroundColor Green
    } else {
        throw ('Update failed: {0}' -f ($res | ConvertTo-Json -Depth 10))
    }
}
finally {
    # Do not leave the auth header or the body (Base64) on disk
    Remove-Item -LiteralPath $TmpDir -Recurse -Force -ErrorAction SilentlyContinue
}
