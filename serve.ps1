param([int]$Port = 8080)

$ErrorActionPreference = "Stop"
$root = (Split-Path -Parent $MyInvocation.MyCommand.Path).TrimEnd([char]92)
$CRLF = ([string][char]13) + ([string][char]10)

$mime = @{
  ".html" = "text/html; charset=utf-8"
  ".js"   = "text/javascript; charset=utf-8"
  ".mjs"  = "text/javascript; charset=utf-8"
  ".css"  = "text/css; charset=utf-8"
  ".json" = "application/json; charset=utf-8"
  ".svg"  = "image/svg+xml"
  ".png"  = "image/png"
  ".ico"  = "image/x-icon"
  ".txt"  = "text/plain; charset=utf-8"
  ".md"   = "text/plain; charset=utf-8"
}

$listener = $null
for ($i = 0; $i -lt 5; $i++) {
  $tryPort = $Port + $i
  try {
    $l = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $tryPort)
    $l.Start()
    $listener = $l
    $Port = $tryPort
    break
  } catch { }
}

if (-not $listener) {
  Write-Host "Failed: ports 8080-8084 are all in use."
  exit 1
}

Write-Host ""
Write-Host "  Interview Room is running"
Write-Host "  URL: http://localhost:$Port/"
Write-Host ""
Write-Host "  Browser opens automatically. Close this window to stop the server."
Write-Host ""

Start-Process "http://localhost:$Port/"

while ($true) {
  $client = $null
  try {
    $client = $listener.AcceptTcpClient()
    $client.ReceiveTimeout = 3000
    $client.SendTimeout = 15000
    $stream = $client.GetStream()

    $sb = New-Object System.Text.StringBuilder
    $buf = New-Object byte[] 4096
    while ($true) {
      $n = $stream.Read($buf, 0, $buf.Length)
      if ($n -le 0) { break }
      [void]$sb.Append([System.Text.Encoding]::ASCII.GetString($buf, 0, $n))
      if ($sb.ToString().Contains($CRLF + $CRLF)) { break }
    }

    $req = $sb.ToString()
    if ($req.Length -eq 0) { continue }

    $line = ($req -split [string][char]10)[0].Trim()
    $parts = $line -split " "
    $method = $parts[0]
    $target = $parts[1]
    if (-not $target) { continue }

    $q = $target.IndexOf([char]63)
    if ($q -ge 0) { $path = $target.Substring(0, $q) } else { $path = $target }
    $path = [Uri]::UnescapeDataString($path)
    if ($path -eq "/") { $path = "/index.html" }

    $rel = $path.TrimStart([char]47).Replace("/", ([string][char]92))
    $full = Join-Path $root $rel

    $bytes = $null
    $status = "404 Not Found"
    $ctype = "text/plain; charset=utf-8"

    $safe = $full.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)
    if ($safe -and (Test-Path $full -PathType Leaf)) {
      $bytes = [System.IO.File]::ReadAllBytes($full)
      $ext = [System.IO.Path]::GetExtension($full).ToLower()
      if ($mime.ContainsKey($ext)) { $ctype = $mime[$ext] } else { $ctype = "application/octet-stream" }
      $status = "200 OK"
    } else {
      $bytes = [System.Text.Encoding]::UTF8.GetBytes("not found")
    }

    $headerLines = @(
      "HTTP/1.1 $status",
      "Content-Type: $ctype",
      "Content-Length: $($bytes.Length)",
      "Connection: close",
      "Cache-Control: no-store"
    )

    $hb = [System.Text.Encoding]::ASCII.GetBytes(($headerLines -join $CRLF) + $CRLF + $CRLF)
    $stream.Write($hb, 0, $hb.Length)
    if ($method -ne "HEAD") {
      $stream.Write($bytes, 0, $bytes.Length)
    }
    $stream.Flush()
  } catch {
  } finally {
    if ($client) { try { $client.Close() } catch { } }
  }
}
