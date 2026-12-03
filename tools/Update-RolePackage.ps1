<#
.SYNOPSIS
  Exastro ITA の「Ansible-LegacyRole > ロールパッケージ管理」のロールパッケージを、zip で更新する。

.DESCRIPTION
  1. zip ファイルを Base64 に変換する
  2. ロールパッケージ一覧（filter API）から、対象パッケージの項番と最終更新日時を取る
  3. maintenance/all API に Update を送る

  ・curl は Windows 標準の curl.exe を使う（PowerShell の curl エイリアス＝Invoke-WebRequest ではない）。
  ・本文は一時ファイルに UTF-8（BOM なし）で書き、curl.exe に --data-binary "@ファイル" で渡す。
    Base64 が長く、コマンドラインに直接書くと長さ制限にかかるため。
  ・パスワードはスクリプトに書かない。実行時に入力する。

  このファイルは日本語を含むため「UTF-8（BOM 付き）」で保存すること（Windows PowerShell 5.1 対策）。

.EXAMPLE
  PS> .\Update-RolePackage.ps1
  PS> .\Update-RolePackage.ps1 -ItaUrl "https://exastro.example.local:30080" -Insecure
#>
[CmdletBinding()]
param(
    # Exastro の URL（画面の URL の「/myorg/...」より前）
    [string]$ItaUrl = "http://<Exastroのホスト>:<ポート>",
    [string]$Organization = "myorg",
    [string]$Workspace = "dev1",
    # 自己署名証明書の https で使う（curl の -k）
    [switch]$Insecure
)

$ErrorActionPreference = "Stop"

# ---- ハードコーディングする値 ----------------------------------------------
$PackageName = "ログ収集自動化"
$ZipFileName = "log_collect_auto_role_package.zip"
$ZipPath     = Join-Path $PSScriptRoot $ZipFileName   # スクリプトと同じフォルダに zip を置く
# ---------------------------------------------------------------------------

$ItaApi = "$ItaUrl/api/$Organization/workspaces/$Workspace/ita"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

if (-not (Test-Path -LiteralPath $ZipPath)) {
    throw "zip が見つかりません: $ZipPath"
}

# ---- 認証情報（Basic 認証。ヘッダーは一時ファイルで curl.exe に渡す）--------------
$User = Read-Host "Exastro ユーザー名"
$SecPass = Read-Host "パスワード" -AsSecureString
$Bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecPass)
try {
    $Plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($Bstr)
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($Bstr)
}
$BasicValue = [Convert]::ToBase64String($Utf8NoBom.GetBytes("${User}:${Plain}"))
$Plain = $null

$TmpDir     = Join-Path ([IO.Path]::GetTempPath()) ("ita_" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $TmpDir | Out-Null
$HeaderFile = Join-Path $TmpDir "header.txt"
$BodyFile   = Join-Path $TmpDir "body.json"
$RespFile   = Join-Path $TmpDir "response.json"

[IO.File]::WriteAllText($HeaderFile,
    "Authorization: Basic $BasicValue`r`nContent-Type: application/json`r`n", $Utf8NoBom)
$BasicValue = $null

# curl.exe で POST し、応答 JSON をオブジェクトで返す
function Invoke-ItaPost {
    param([string]$Path, [string]$Json)

    [IO.File]::WriteAllText($BodyFile, $Json, $Utf8NoBom)

    $curlArgs = @("-s", "-S", "-X", "POST",
                  "-H", "@$HeaderFile",
                  "--data-binary", "@$BodyFile",
                  "-o", $RespFile,
                  "-w", "%{http_code}",
                  "$ItaApi$Path")
    if ($Insecure) { $curlArgs = @("-k") + $curlArgs }

    $status = & curl.exe @curlArgs
    if ($LASTEXITCODE -ne 0) { throw "curl.exe が失敗しました（終了コード $LASTEXITCODE）: $Path" }

    $text = [IO.File]::ReadAllText($RespFile, [Text.Encoding]::UTF8)
    if ($status -ne "200") { throw "HTTP $status : $Path`n$text" }
    return ($text | ConvertFrom-Json)
}

try {
    # ---- 1. zip を Base64 に変換 ------------------------------------------------
    $ZipB64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($ZipPath))
    Write-Host ("zip を Base64 に変換しました: {0}（{1:N0} バイト）" -f $ZipFileName, (Get-Item -LiteralPath $ZipPath).Length)

    # ---- 2. 今の項番・最終更新日時を取る --------------------------------------
    $list = Invoke-ItaPost -Path "/menu/role_package_list/filter/" -Json "{}"
    $cur = @($list.data | ForEach-Object { $_.parameter } |
             Where-Object { $_.role_package_name -eq $PackageName -and $_.discard -eq "0" })

    if ($cur.Count -ne 1) {
        throw "ロールパッケージ「$PackageName」が $($cur.Count) 件見つかりました（1件である必要があります）。"
    }
    $cur = $cur[0]
    Write-Host "更新対象: $PackageName（項番 $($cur.item_no) / 最終更新 $($cur.last_update_date_time)）"

    # ---- 3. Update を送る ------------------------------------------------------
    $body = @(
        [ordered]@{
            type      = "Update"
            parameter = [ordered]@{
                item_no                      = $cur.item_no
                role_package_name            = $PackageName
                zip_format_role_package_file = $ZipFileName
                description                  = $cur.description
                last_update_date_time        = $cur.last_update_date_time
                discard                      = "0"
            }
            file      = [ordered]@{
                zip_format_role_package_file = $ZipB64
            }
        }
    )
    # 要素1つの配列を ConvertTo-Json に渡すと配列が外れるため、-InputObject で渡す
    $json = ConvertTo-Json -InputObject $body -Depth 5 -Compress

    $res = Invoke-ItaPost -Path "/menu/role_package_list/maintenance/all/" -Json $json

    if ($res.message -eq "SUCCESS") {
        Write-Host "更新しました（Update 件数: $($res.data.Update)）。" -ForegroundColor Green
    } else {
        throw "更新に失敗しました: $($res | ConvertTo-Json -Depth 10)"
    }
}
finally {
    # 認証ヘッダー・本文（Base64）を残さない
    Remove-Item -LiteralPath $TmpDir -Recurse -Force -ErrorAction SilentlyContinue
}
