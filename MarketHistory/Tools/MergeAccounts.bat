@echo off
rem MarketHistory - share prices, trades and sales between your WoW accounts.
rem Close WoW first, then double-click this file.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0MergeAccounts.ps1"
echo.
pause
