# Zalfa's Cookies - small web server for this PC and the phones on the same Wi-Fi.
# Run:  powershell -ExecutionPolicy Bypass -File serve.ps1            (port 8765)
#       powershell -ExecutionPolicy Bypass -File serve.ps1 -port 8080
#       -publicUrl https://shop.example.com   (if the shop is reachable at another address)
# Stop: press Ctrl+C or close the window.
# Phones can only connect after phone-setup.bat has been run once.
# Design pictures from custom orders are saved in the "orders" folder.
param([int]$port = 8765, [switch]$open, [string]$publicUrl = '')

$root = (Resolve-Path $PSScriptRoot).Path.TrimEnd('\') + '\'
$orders = Join-Path $root 'orders'
if (-not (Test-Path $orders)) { New-Item -ItemType Directory $orders | Out-Null }
$maxUpload = 8MB
$types = @{
  '.html'='text/html; charset=utf-8'; '.css'='text/css; charset=utf-8'; '.js'='text/javascript; charset=utf-8'
  '.json'='application/json'; '.jpg'='image/jpeg'; '.jpeg'='image/jpeg'; '.png'='image/png'; '.webp'='image/webp'
  '.gif'='image/gif'; '.svg'='image/svg+xml'; '.ico'='image/x-icon'
}

# This PC's address on the home network (the connection that has a router).
$lan = $null
try { $lan = (Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway -and $_.NetAdapter.Status -eq 'Up' } | Select-Object -First 1).IPv4Address.IPAddress } catch {}

# Listen for every device on the network; without the one-time setup Windows only allows this PC.
$phones = $true
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://+:$port/")
try { $listener.Start() } catch {
  $phones = $false
  $listener = New-Object System.Net.HttpListener
  $listener.Prefixes.Add("http://localhost:$port/")
  try { $listener.Start() } catch {
    Write-Host "Port $port is already in use. Close the other shop window, or try: serve.ps1 -port 8080" -ForegroundColor Red
    exit 1
  }
}

$local = "http://localhost:$port/"
$phoneUrl = if ($lan) { "http://${lan}:$port/" } else { $null }
$base = if ($publicUrl) { $publicUrl.TrimEnd('/') + '/' } elseif ($phones -and $phoneUrl) { $phoneUrl } else { $local }

Write-Host ""
Write-Host "  Zalfa's Cookies is running" -ForegroundColor Green
Write-Host "  On this PC:      $local"
if ($phones -and $phoneUrl) {
  Write-Host "  On your phone:   $phoneUrl   (same Wi-Fi as this PC)" -ForegroundColor Green
} else {
  Write-Host "  Phones can't connect yet: double-click phone-setup.bat once, then start the shop again." -ForegroundColor Yellow
}
Write-Host "  Design pictures are saved in $orders"
Write-Host "  Press Ctrl+C or close this window to stop."
Write-Host ""
if ($open) { Start-Process $local }

function Send-Bytes($res, [byte[]]$bytes, $type) {
  $res.ContentType = $type
  $res.Headers.Add('Cache-Control', 'no-cache')
  $res.ContentLength64 = $bytes.Length
  $res.OutputStream.Write($bytes, 0, $bytes.Length)
}
function Send-Json($res, $text) { Send-Bytes $res ([Text.Encoding]::UTF8.GetBytes($text)) 'application/json; charset=utf-8' }

try {
  while ($listener.IsListening) {
    # wait in short steps: a plain GetContext() blocks Ctrl+C until the next visitor arrives
    $wait = $listener.GetContextAsync()
    while (-not $wait.AsyncWaitHandle.WaitOne(250)) {}
    $ctx = $wait.GetAwaiter().GetResult()
    $req = $ctx.Request; $res = $ctx.Response
    $status = 200
    try {
      $path = [Uri]::UnescapeDataString($req.Url.AbsolutePath).TrimStart('/')

      if ($path -eq 'api/ping') {
        Send-Json $res '{"zalfa":true}'
      }
      elseif ($path -eq 'api/designs') {
        # A custom order's design picture: a PNG, saved under a name the server picks.
        if ($req.HttpMethod -ne 'POST') { $status = 405 }
        elseif ($req.ContentLength64 -le 0 -or $req.ContentLength64 -gt $maxUpload) { $status = 413 }
        else {
          $ms = New-Object IO.MemoryStream
          $req.InputStream.CopyTo($ms)
          $bytes = $ms.ToArray()
          $png = $bytes.Length -gt 8 -and $bytes[0] -eq 0x89 -and $bytes[1] -eq 0x50 -and $bytes[2] -eq 0x4E -and $bytes[3] -eq 0x47
          if (-not $png -or $bytes.Length -gt $maxUpload) { $status = 400 }
          else {
            $name = 'design-{0}-{1}.png' -f (Get-Date -Format 'yyyy-MM-dd-HHmmss'), ([Guid]::NewGuid().ToString('N').Substring(0, 6))
            [IO.File]::WriteAllBytes((Join-Path $orders $name), $bytes)
            Send-Json $res ('{"url":"' + $base + 'orders/' + $name + '"}')
            Write-Host ("{0}  New design picture saved: orders\{1}" -f (Get-Date -Format 'HH:mm:ss'), $name) -ForegroundColor Magenta
          }
        }
      }
      else {
        if ($path -eq '' -or $path.EndsWith('/')) { $path += 'index.html' }
        $file = [IO.Path]::GetFullPath((Join-Path $root $path))
        $inside = $file.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)
        $hidden = $inside -and ($file.Substring($root.Length) -match '(^|\\)\.')   # no .claude or other dot folders
        $script = ([IO.Path]::GetExtension($file).ToLower() -in @('.ps1', '.bat'))
        if (($req.HttpMethod -in @('GET', 'HEAD')) -and $inside -and -not $hidden -and -not $script -and (Test-Path $file -PathType Leaf)) {
          $ext = [IO.Path]::GetExtension($file).ToLower()
          $type = if ($types[$ext]) { $types[$ext] } else { 'application/octet-stream' }
          Send-Bytes $res ([IO.File]::ReadAllBytes($file)) $type
        } else { $status = 404 }
      }
      if ($status -ne 200) { $res.StatusCode = $status }
      Write-Host ("{0}  {1}  {2}  /{3}" -f (Get-Date -Format 'HH:mm:ss'), $status, $req.RemoteEndPoint.Address, $path)
    } catch {
      try { $res.StatusCode = 500 } catch {}
    } finally {
      try { $res.Close() } catch {}
    }
  }
} finally {
  $listener.Stop()
}
