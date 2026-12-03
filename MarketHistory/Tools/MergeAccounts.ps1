# MarketHistory - MergeAccounts (WoW Forever)
# Copies the MarketHistory data of every account to the other accounts' MarketHistory_Import addon.
# At the next login MarketHistory merges it in (nothing is added twice) and clears the import.
# Run it with WoW closed: WoW writes the saved data only when you log out.

$ErrorActionPreference = "Stop"
$utf8 = New-Object System.Text.UTF8Encoding $false

Write-Host "MarketHistory - merge accounts" -ForegroundColor Cyan

# WoW must be closed, otherwise it overwrites the files at logout
$wow = Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -like "Wow*" }
if ($wow) {
    Write-Host "WoW is running ($($wow[0].ProcessName)). Close every WoW window first, then run this again." -ForegroundColor Yellow
    exit 1
}

# this file: _forever_\Interface\AddOns\MarketHistory\Tools
$accountDir = Join-Path $PSScriptRoot "..\..\..\..\WTF\Account"
if (-not (Test-Path -LiteralPath $accountDir)) {
    Write-Host "WTF\Account folder not found: $accountDir" -ForegroundColor Red
    exit 1
}
$accountDir = (Resolve-Path -LiteralPath $accountDir).Path

$accounts = @()
foreach ($d in Get-ChildItem -LiteralPath $accountDir -Directory) {
    $f = Join-Path $d.FullName "SavedVariables\MarketHistory.lua"
    if (Test-Path -LiteralPath $f) {
        $text = [System.IO.File]::ReadAllText($f, $utf8)
        $i = $text.IndexOf("MarketHistoryDB = ")
        if ($i -ge 0) {
            $body = $text.Substring($i + "MarketHistoryDB = ".Length).TrimEnd()
            $accounts += [pscustomobject]@{ Name = $d.Name; Dir = $d.FullName; Body = $body; Size = $text.Length }
            Write-Host ("  found {0}  ({1:N0} KB)" -f $d.Name, ($text.Length / 1KB))
        }
    }
}

if ($accounts.Count -lt 2) {
    Write-Host "Only $($accounts.Count) account has MarketHistory data - log in with the other account once first." -ForegroundColor Yellow
    exit 1
}

foreach ($a in $accounts) {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append("`r`nMarketHistoryImportDB = {`r`n")
    $from = @()
    foreach ($b in $accounts) {
        if ($b.Name -ne $a.Name) {
            [void]$sb.Append($b.Body)
            [void]$sb.Append(",`r`n")
            $from += $b.Name
        }
    }
    [void]$sb.Append("}`r`n")
    $target = Join-Path $a.Dir "SavedVariables\MarketHistory_Import.lua"
    [System.IO.File]::WriteAllText($target, $sb.ToString(), $utf8)
    Write-Host ("  {0}  <-  {1}" -f $a.Name, ($from -join ", ")) -ForegroundColor Green
}

Write-Host ""
Write-Host "Done. Log in with each account: MarketHistory merges the data at login" -ForegroundColor Cyan
Write-Host "(make sure the MarketHistory Import addon is enabled)."
