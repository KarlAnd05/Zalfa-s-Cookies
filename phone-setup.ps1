# One-time setup so phones on the same Wi-Fi can open Zalfa's Cookies on this PC.
# Needs administrator rights (phone-setup.bat asks Windows for them).
# It makes two changes, both only for the shop's port:
#   1. lets the shop server answer devices other than this PC (a Windows "URL reservation")
#   2. a firewall rule that lets devices on your local network (not the internet) reach that port
# Undo both:  phone-setup.bat remove
param([int]$port = 8765, [string]$user = "$env:USERDOMAIN\$env:USERNAME", [switch]$remove)

if ($user -eq 'remove') { $remove = $true; $user = '' }
if (-not $user) { $user = "$env:USERDOMAIN\$env:USERNAME" }
$rule = "Zalfa's Cookies shop (port $port)"
$url = "http://+:$port/"

netsh http delete urlacl url=$url 2>&1 | Out-Null
Get-NetFirewallRule -DisplayName $rule -ErrorAction SilentlyContinue | Remove-NetFirewallRule

if ($remove) {
  Write-Host "Removed. Phones can no longer open the shop; it still works on this PC." -ForegroundColor Green
  exit 0
}

$out = netsh http add urlacl url=$url user="$user"
if ($LASTEXITCODE -ne 0) { Write-Host "Could not allow the shop server: $out" -ForegroundColor Red; exit 1 }

New-NetFirewallRule -DisplayName $rule -Direction Inbound -Action Allow -Protocol TCP -LocalPort $port `
  -RemoteAddress LocalSubnet -Profile Any | Out-Null

Write-Host ""
Write-Host "Done. Phones on the same Wi-Fi can now open the shop." -ForegroundColor Green
Write-Host "Close the shop window if it is open, then double-click start-shop.bat."
Write-Host "The shop window shows the address to type on your phone."
