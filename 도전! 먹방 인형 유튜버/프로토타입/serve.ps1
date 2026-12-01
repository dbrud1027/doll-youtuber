# 프로토타입 폴더를 http://localhost:8765/ 로 띄우는 간단한 로컬 서버 (설치 없이 PowerShell 만 사용)
# 실행: powershell -ExecutionPolicy Bypass -File serve.ps1   → 브라우저에서 http://localhost:8765/먹방선택/
param([int]$Port = 8765)
$root = $PSScriptRoot
$types = @{ '.html' = 'text/html; charset=utf-8'; '.js' = 'text/javascript; charset=utf-8'; '.css' = 'text/css; charset=utf-8'; '.json' = 'application/json'
            '.png' = 'image/png'; '.jpg' = 'image/jpeg'; '.jpeg' = 'image/jpeg'; '.webp' = 'image/webp'; '.svg' = 'image/svg+xml'
            '.mp3' = 'audio/mpeg'; '.wav' = 'audio/wav'; '.ogg' = 'audio/ogg' }
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "서버 실행 중: http://localhost:$Port/  (종료: Ctrl+C)"
try {
    while ($listener.IsListening) {
        $ctx = $listener.GetContext()
        $res = $ctx.Response
        try {
            $rel = [Uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath).TrimStart('/')
            $path = Join-Path $root $rel
            if (Test-Path -LiteralPath $path -PathType Container) { $path = Join-Path $path 'index.html' }
            $full = [IO.Path]::GetFullPath($path)
            if (-not $full.StartsWith($root, [StringComparison]::OrdinalIgnoreCase) -or -not (Test-Path -LiteralPath $full -PathType Leaf)) {
                $res.StatusCode = 404; $bytes = [Text.Encoding]::UTF8.GetBytes('404')
            } else {
                $ext = [IO.Path]::GetExtension($full).ToLower()
                $res.ContentType = if ($types.ContainsKey($ext)) { $types[$ext] } else { 'application/octet-stream' }
                $res.Headers.Add('Cache-Control', 'no-store')
                $bytes = [IO.File]::ReadAllBytes($full)
            }
            $res.ContentLength64 = $bytes.Length
            $res.OutputStream.Write($bytes, 0, $bytes.Length)
        } catch { $res.StatusCode = 500 } finally { $res.OutputStream.Close() }
    }
} finally { $listener.Stop() }
