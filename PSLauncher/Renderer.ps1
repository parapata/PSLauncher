# -------------------------------------------------------------------
# Get-StringWidth: 全角・半角混在文字列のコンソール表示幅を返す
#   半角: 1、全角: 2 として計算する
# -------------------------------------------------------------------
function Get-StringWidth {
    param([string]$String)
    # StrConv で全文字を全角に変換した文字列を用意する
    $wide  = [Microsoft.VisualBasic.Strings]::StrConv($String, [Microsoft.VisualBasic.VbStrConv]::Wide)
    $width = 0
    for ($i = 0; $i -lt $String.Length; $i++) {
        $width++
        # 全角化しても変化しなかった文字 = 元から全角 → さらに1加算
        if ($String[$i] -eq $wide[$i]) { $width++ }
    }
    return $width
}

# -------------------------------------------------------------------
# Format-PadRight: 表示幅を考慮した右パディング
# -------------------------------------------------------------------
function Format-PadRight {
    param([string]$String, [int]$Width)
    $displayWidth = Get-StringWidth -String $String
    # .NET の PadRight は文字数基準のため、全角分のズレを補正する
    return $String.PadRight($Width - ($displayWidth - $String.Length))
}

# -------------------------------------------------------------------
# Format-Center: 表示幅を考慮した中央揃え
# -------------------------------------------------------------------
function Format-Center {
    param([string]$String, [int]$Width)
    $displayWidth = Get-StringWidth -String $String
    $padding      = [Math]::Max(0, [Math]::Floor(($Width - $displayWidth) / 2))
    $left         = " " * $padding
    return Format-PadRight -String ($left + $String) -Width $Width
}

# -------------------------------------------------------------------
# New-HRule: 指定幅の水平罫線文字列を生成する
# -------------------------------------------------------------------
function New-HRule {
    param([int]$Width, [string]$Char = "-")
    return $Char * $Width
}

# -------------------------------------------------------------------
# Show-Launcher: ランチャー画面全体を描画する
#   ページング（表示範囲内のみ描画）と階層（パンくずリスト）に対応
# -------------------------------------------------------------------
function Show-Launcher {
    param(
        [PSCustomObject]$Config,
        [int]$Cursor,
        [int]$ScrollOffset,
        [int]$VisibleCount,
        $MenuStack
    )

    # null セーフな Count 取得（StrictMode 対策）
    $stackDepth = if ($null -ne $MenuStack) { $MenuStack.Count } else { 0 }

    Clear-Host

    # タイトル + 罫線（常にルートのタイトルを固定表示する）
    if ($stackDepth -gt 0) {
        $stackArray = [array]($MenuStack.ToArray())
        [array]::Reverse($stackArray)
        $rootTitle  = $stackArray[0].Config.title
        # パンくず: ルートを除いたパス + 現在のタイトルを ▶ で連結する
        $crumbParts = @()
        if ($stackArray.Count -gt 1) {
            $crumbParts = @($stackArray[1..($stackArray.Count - 1)] | ForEach-Object { $_.Config.title })
        }
        $crumbParts += @($Config.title)
        $crumbText  = "▶ " + ($crumbParts -join " ▶ ")
    } else {
        $rootTitle  = $Config.title
    }
    Write-Host (Format-Center -String $rootTitle -Width $WIN_WIDTH) -ForegroundColor Cyan
    Write-Host (New-HRule -Width $WIN_WIDTH) -ForegroundColor DarkGray

    # パンくずリスト（サブメニュー階層内のみ表示する・ルートタイトルは省略）
    if ($stackDepth -gt 0) {
        Write-Host (" " + $crumbText) -ForegroundColor $BREADCRUMB_COLOR
    } else {
        Write-Host ""
    }

    Write-Host ""

    # 上スクロールインジケータ（表示範囲より上に項目がある場合）
    if ($ScrollOffset -gt 0) {
        Write-Host (Format-Center -String "-- ↑ ($ScrollOffset 件) --" -Width $WIN_WIDTH) -ForegroundColor DarkGray
    } else {
        Write-Host ""
    }

    # 項目一覧（$ScrollOffset から $VisibleCount 件のみ描画する）
    $end = [Math]::Min($ScrollOffset + $VisibleCount, $Config.items.Count)
    for ($i = $ScrollOffset; $i -lt $end; $i++) {
        $item        = $Config.items[$i]
        $mark        = if ($i -eq $Cursor) { $CURSOR_MARK } else { $BLANK_MARK }
        # 番号ショートカット: 1〜9 は数字、10 は 0、11 以降はスペース
        $num         = if ($i -lt 9) { "$($i + 1)." } elseif ($i -eq 9) { "0." } else { "  " }
        # サブメニューを持つ項目かどうかを判定する
        $submenuProp = $item.PSObject.Properties['submenu']
        $hasSubmenu  = ($null -ne $submenuProp -and $null -ne $submenuProp.Value)
        $suffix      = if ($hasSubmenu) { " ▶" } else { "" }
        $label       = Format-PadRight -String ($mark + $num + " " + $item.label + $suffix) -Width ($WIN_WIDTH - 2)

        if ($i -eq $Cursor) {
            # 選択中の項目を反転表示する
            Write-Host $label -BackgroundColor White -ForegroundColor Black
        } elseif ($hasSubmenu) {
            # サブメニュー項目は緑色で表示して通常項目と区別する
            Write-Host $label -ForegroundColor Green
        } else {
            Write-Host $label
        }
    }

    # 下スクロールインジケータ（表示範囲より下に項目がある場合）
    $remaining = $Config.items.Count - ($ScrollOffset + $VisibleCount)
    if ($remaining -gt 0) {
        Write-Host (Format-Center -String "-- ↓ ($remaining 件) --" -Width $WIN_WIDTH) -ForegroundColor DarkGray
    } else {
        Write-Host ""
    }

    # フッター（説明文 + 操作ガイド）
    Write-Host ""
    Write-Host (New-HRule -Width $WIN_WIDTH) -ForegroundColor DarkGray

    # 選択中の項目の説明文を表示する
    $desc = $Config.items[$Cursor].description
    Write-Host (" " + $desc) -ForegroundColor Yellow

    # 操作ガイド（サブメニュー層では [←] 戻るを追加、[Esc] は常に終了）
    $backLabel    = if ($stackDepth -gt 0) { "  [←] 戻る" } else { "" }
    Write-Host (Format-Center -String "[↑↓] 移動  [1-9/0] 選択  [→] サブメニュー  [Enter] 実行$backLabel  [Esc] 終了" -Width $WIN_WIDTH) -ForegroundColor DarkGray
}

