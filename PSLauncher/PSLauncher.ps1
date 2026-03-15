Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
# 出力エンコーディングをコンソールに合わせる（文字化け防止）
$OutputEncoding = [Console]::OutputEncoding

trap {
    $ErrorActionPreference = "Continue"
    Write-Error $_
    pause
    exit 1
}

# 全角・半角混在の文字幅計算に VB ランタイムを使用する
Add-Type -AssemblyName "Microsoft.VisualBasic"

# ウィンドウサイズ（文字数単位）
Set-Variable -Name WIN_WIDTH  -Value 80 -Option Constant
Set-Variable -Name WIN_HEIGHT -Value 25 -Option Constant

# ランチャー表示領域の定数（ページング計算に使用）
# タイトル(1) + 罫線(1) + パンくず(1) + 空行(1) + スクロール上(1) = 5
Set-Variable -Name HEADER_HEIGHT  -Value 5  -Option Constant
# スクロール下(1) + 空行(1) + 罫線(1) + 説明(1) + ガイド(1) = 5
Set-Variable -Name FOOTER_HEIGHT  -Value 5  -Option Constant

# 選択中の項目を示すカーソル文字
Set-Variable -Name CURSOR_MARK    -Value "> " -Option Constant
Set-Variable -Name BLANK_MARK     -Value "  " -Option Constant

# パンくずリストの文字色（使用できる色名は Renderer.ps1 の配色変更の説明を参照）
Set-Variable -Name BREADCRUMB_COLOR -Value "DarkGreen" -Option Constant

# 描画ユーティリティをドットソースで読み込む
. "${PSScriptRoot}\Renderer.ps1"

# -------------------------------------------------------------------
# Invoke-Main: ランチャーのエントリポイント
# -------------------------------------------------------------------
function Invoke-Main {
    # ウィンドウ・バッファサイズを設定する
    $rawUI = $host.UI.RawUI
    $buf = $rawUI.BufferSize
    $win = $rawUI.WindowSize

    # ウィンドウはバッファより大きくできないため先に縮小してからバッファを変更する
    $win.Width  = [Math]::Min($WIN_WIDTH,  $buf.Width)
    $win.Height = [Math]::Min($WIN_HEIGHT, $buf.Height)
    $rawUI.WindowSize = $win

    $buf.Width  = $WIN_WIDTH
    $buf.Height = $WIN_HEIGHT
    $rawUI.BufferSize = $buf

    $win.Width  = $WIN_WIDTH
    $win.Height = $WIN_HEIGHT
    $rawUI.WindowSize = $win

    # スクリプトのあるディレクトリに移動（相対パスで JSON を参照するため）
    Set-Location $PSScriptRoot

    # 設定を読み込んでランチャーを起動する
    $config = Get-Config
    Start-Launcher -Config $config
}

# -------------------------------------------------------------------
# Get-Config: Launcher.json を読み込んでオブジェクトとして返す
# -------------------------------------------------------------------
function Get-Config {
    $path = Join-Path $PSScriptRoot "Launcher.json"
    return Get-Content -Raw -Path $path -Encoding utf8 | ConvertFrom-Json
}

# -------------------------------------------------------------------
# Push-Submenu: サブメニューへの移動処理（Enter と RightArrow で共用）
#   サブメニューがあれば現在の状態をスタックに積んで移動し、$true を返す
# -------------------------------------------------------------------
function Push-Submenu {
    param(
        [PSCustomObject]$SelectedItem,
        [ref]$ConfigRef,
        [ref]$ItemsRef,
        [ref]$ItemCountRef,
        [ref]$CursorRef,
        [ref]$ScrollOffsetRef,
        $MenuStack
    )
    $submenuProp = $SelectedItem.PSObject.Properties['submenu']
    if ($null -ne $submenuProp -and $null -ne $submenuProp.Value) {
        $MenuStack.Push(@{
            Config       = $ConfigRef.Value
            Cursor       = $CursorRef.Value
            ScrollOffset = $ScrollOffsetRef.Value
        })
        $ConfigRef.Value       = $SelectedItem.submenu
        $ItemsRef.Value        = @($ConfigRef.Value.items)
        $ItemCountRef.Value    = $ItemsRef.Value.Count
        $CursorRef.Value       = 0
        $ScrollOffsetRef.Value = 0
        return $true
    }
    return $false
}

# -------------------------------------------------------------------
# Set-ScrollOffset: カーソル位置に応じてスクロールオフセットを調整する
# -------------------------------------------------------------------
function Set-ScrollOffset {
    param([int]$Cursor, [int]$VisibleCount, [ref]$OffsetRef)
    if ($Cursor -lt $OffsetRef.Value) {
        $OffsetRef.Value = $Cursor
    } elseif ($Cursor -ge $OffsetRef.Value + $VisibleCount) {
        $OffsetRef.Value = $Cursor - $VisibleCount + 1
    }
}

# -------------------------------------------------------------------
# Start-Launcher: ランチャーのメインループ
#   矢印キーまたは数字キーで選択、Enter で実行/サブメニューへ、← で戻る、Esc で終了する
# -------------------------------------------------------------------
function Start-Launcher {
    param(
        [PSCustomObject]$Config,
        $MenuStack = $null
    )

    if ($null -eq $MenuStack) {
        # New-Object を使用して PS 5.1 との互換性を確保する
        $MenuStack = New-Object System.Collections.Stack
    }

    $items        = @($Config.items)   # @() で配列を強制（単一要素 JSON 対策）
    $itemCount    = $items.Count
    $cursor       = 0
    $scrollOffset = 0
    # 1画面に表示できる項目数を計算する
    $visibleCount = $WIN_HEIGHT - $HEADER_HEIGHT - $FOOTER_HEIGHT

    while ($true) {
        Show-Launcher -Config $Config -Cursor $cursor -ScrollOffset $scrollOffset -VisibleCount $visibleCount -MenuStack $MenuStack

        # キー入力を取得する（$true でエコーしない）
        $key = [Console]::ReadKey($true)

        switch ($key.Key) {
            "UpArrow" {
                # カーソルを上に移動（先頭で末尾に折り返す）
                if ($cursor -gt 0) { $cursor-- } else { $cursor = $itemCount - 1 }
                # カーソルが表示範囲外に出たらオフセットを調整する
                Set-ScrollOffset -Cursor $cursor -VisibleCount $visibleCount -OffsetRef ([ref]$scrollOffset)
            }
            "DownArrow" {
                # カーソルを下に移動（末尾で先頭に折り返す）
                if ($cursor -lt $itemCount - 1) { $cursor++ } else { $cursor = 0 }
                # カーソルが表示範囲外に出たらオフセットを調整する
                Set-ScrollOffset -Cursor $cursor -VisibleCount $visibleCount -OffsetRef ([ref]$scrollOffset)
            }
            "Enter" {
                $selectedItem = $items[$cursor]
                if (-not (Push-Submenu -SelectedItem $selectedItem -ConfigRef ([ref]$Config) -ItemsRef ([ref]$items) -ItemCountRef ([ref]$itemCount) -CursorRef ([ref]$cursor) -ScrollOffsetRef ([ref]$scrollOffset) -MenuStack $MenuStack)) {
                    # サブメニューがなければスクリプトまたはコマンドを実行する
                    Invoke-LauncherItem -Item $selectedItem
                }
            }
            "RightArrow" {
                # サブメニューを持つ項目の場合のみ下の階層へ移動する
                Push-Submenu -SelectedItem $items[$cursor] -ConfigRef ([ref]$Config) -ItemsRef ([ref]$items) -ItemCountRef ([ref]$itemCount) -CursorRef ([ref]$cursor) -ScrollOffsetRef ([ref]$scrollOffset) -MenuStack $MenuStack | Out-Null
            }
            "Escape" {
                # 階層に関わらず常に終了する
                Clear-Host
                return
            }
            "LeftArrow" {
                if ($null -ne $MenuStack -and $MenuStack.Count -gt 0) {
                    # 親メニューに戻る: スタックから状態を復元する
                    $prev         = $MenuStack.Pop()
                    $Config       = $prev.Config
                    $items        = @($Config.items)   # @() で配列を強制
                    $itemCount    = $items.Count
                    $cursor       = $prev.Cursor
                    $scrollOffset = $prev.ScrollOffset
                }
            }
            default {
                # 数字キー (1-9, 0) で対応する番号の項目にカーソルを移動する
                # 文字コード: '1'=49〜'9'=57、'0'=48
                $charCode  = [int]$key.KeyChar
                if ($charCode -ge 49 -and $charCode -le 57) {
                    $targetIdx = $charCode - 49          # '1'→0, '9'→8
                } elseif ($charCode -eq 48) {
                    $targetIdx = 9                       # '0'→10番目
                } else {
                    $targetIdx = -1
                }

                if ($targetIdx -ge 0 -and $targetIdx -lt $itemCount) {
                    $cursor = $targetIdx
                    # カーソルが表示範囲外に出たらオフセットを調整する
                    Set-ScrollOffset -Cursor $cursor -VisibleCount $visibleCount -OffsetRef ([ref]$scrollOffset)
                }
            }
        }
    }
}

# -------------------------------------------------------------------
# Invoke-LauncherItem: 選択された項目に応じてスクリプトまたはコマンドを起動する
# -------------------------------------------------------------------
function Invoke-LauncherItem {
    param(
        [PSCustomObject]$Item
    )

    if (-not [string]::IsNullOrEmpty($Item.scriptfile)) {
        # ps1 ファイルを新しい PowerShell プロセスで実行する（完了まで待機する）
        Start-Process powershell -ArgumentList @("-ExecutionPolicy", "Bypass", "-File", $Item.scriptfile) -Wait
    } elseif (-not [string]::IsNullOrEmpty($Item.command)) {
        # コマンドを実行ファイルと引数に分割する
        # cmd /c を使うと余分なコンソールウィンドウが開くため Start-Process で直接起動する
        $parts   = $Item.command -split ' ', 2
        $exe     = $parts[0]
        $argList = if ($parts.Count -gt 1) { $parts[1] } else { $null }
        # GUI アプリは -Wait 不要（ランチャーがアプリ終了まで固まるのを防ぐ）
        if ($argList) {
            Start-Process $exe -ArgumentList $argList
        } else {
            Start-Process $exe
        }
    }
}

# スクリプトとして直接実行された場合のみ Invoke-Main を呼び出す
# （ドットソースや & による呼び出し時は実行しない）
if ($MyInvocation.InvocationName -notin '&', '.') {
    Invoke-Main
}

