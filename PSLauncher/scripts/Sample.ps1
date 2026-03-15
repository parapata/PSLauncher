Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Invoke-Main {
    # ここに処理を記述する
    Write-Host "サンプルスクリプトを実行しました。"
    pause
}

# スクリプトとして直接実行された場合のみ Invoke-Main を呼び出す
if ($MyInvocation.InvocationName -notin '&', '.') {
    Invoke-Main
}

