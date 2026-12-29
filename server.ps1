# Kleiner lokaler Webserver (nur auf diesem Computer erreichbar). Beenden mit Strg+C.
param([int]$Port = 8080, [switch]$Open)
$root = [IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\') + '\'
$types = @{ '.html'='text/html; charset=utf-8'; '.css'='text/css; charset=utf-8'; '.js'='text/javascript; charset=utf-8'
            '.svg'='image/svg+xml'; '.png'='image/png'; '.woff2'='font/woff2'; '.txt'='text/plain; charset=utf-8' }
$listener = New-Object Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "Wachstums-Labor: http://localhost:$Port/"
if ($Open) { Start-Process "http://localhost:$Port/" }
try {
  while ($listener.IsListening) {
    # Kurz warten statt blockieren, damit Strg+C funktioniert
    $task = $listener.GetContextAsync()
    while (-not $task.Wait(250)) { }
    $res = $task.Result.Response
    try {
      $url = $task.Result.Request.Url.AbsolutePath
      $file = [IO.Path]::GetFullPath((Join-Path $root ([Uri]::UnescapeDataString($url).TrimStart('/'))))
      $inside = ($file.TrimEnd('\') + '\').StartsWith($root, [StringComparison]::OrdinalIgnoreCase)
      if ($inside -and [IO.Directory]::Exists($file)) {
        if (-not $url.EndsWith('/')) { $res.Redirect("$url/"); continue }
        $file = Join-Path $file 'index.html'
      }
      $type = $types[[IO.Path]::GetExtension($file).ToLower()]
      if ($inside -and $type -and [IO.File]::Exists($file)) {
        $bytes = [IO.File]::ReadAllBytes($file)
        $res.ContentType = $type
        $res.Headers.Add('Cache-Control', 'no-cache')
      } else {
        $res.StatusCode = 404
        $bytes = [Text.Encoding]::UTF8.GetBytes('404')
      }
      $res.ContentLength64 = $bytes.Length
      if ($task.Result.Request.HttpMethod -ne 'HEAD') { $res.OutputStream.Write($bytes, 0, $bytes.Length) }
    } catch { Write-Host "Fehler: $_" } finally { try { $res.Close() } catch { } }
  }
} finally { $listener.Close() }
