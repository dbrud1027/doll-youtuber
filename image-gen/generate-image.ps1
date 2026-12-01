<#
OpenAI 이미지 API 로 이미지를 만들어 output 폴더에 PNG 로 저장합니다.

예시:
  .\generate-image.ps1 -Prompt "귀여운 젤리 슬라임 캐릭터, 정면, 단색 배경" -Name slime
  .\generate-image.ps1 -Prompt "게임 아이콘: 황금 열쇠" -Background transparent -Name key
  .\generate-image.ps1 -Prompt "이 화풍으로 고양이 캐릭터" -Reference ..\화풍참고_1.png -Name cat
#>
param(
    [Parameter(Mandatory = $true)][string]$Prompt,
    [string]$Name = (Get-Date -Format 'yyyyMMdd_HHmmss'),
    [ValidateSet('1024x1024', '1024x1536', '1536x1024', 'auto')][string]$Size = '1024x1024',
    [ValidateSet('low', 'medium', 'high', 'auto')][string]$Quality = 'medium',
    [ValidateSet('auto', 'transparent', 'opaque')][string]$Background = 'auto',
    [ValidateRange(1, 10)][int]$Count = 1,
    [string[]]$Reference,
    [string]$OutDir = (Join-Path $PSScriptRoot 'output'),
    [string]$Model
)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object Text.UTF8Encoding $false

# --- 설정 읽기 (.env -> 환경변수 순) ---
$cfg = @{}
$envPath = Join-Path $PSScriptRoot '.env'
if (Test-Path $envPath) {
    foreach ($l in [IO.File]::ReadAllLines($envPath, $utf8)) {
        if ($l -match '^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$') { $cfg[$matches[1]] = $matches[2].Trim('"', "'") }
    }
}
$key = $cfg['OPENAI_API_KEY']
if (-not $key) { $key = $env:OPENAI_API_KEY }
if (-not $key -or $key -like 'sk-여기에*') {
    throw "OpenAI API 키가 없습니다. 먼저 '$PSScriptRoot\set-openai-key.ps1' 을 실행해 키를 저장하세요."
}
if (-not $Model) { $Model = $cfg['OPENAI_IMAGE_MODEL'] }
if (-not $Model) { $Model = 'gpt-image-2.6-flare' }

$curl = (Get-Command curl.exe -ErrorAction Stop).Source
New-Item -ItemType Directory -Force $OutDir | Out-Null
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('oaiimg_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $tmp | Out-Null

try {
    # 키는 명령줄에 노출되지 않도록 임시 헤더 파일로 전달
    $hdr = Join-Path $tmp 'h.txt'
    [IO.File]::WriteAllText($hdr, "Authorization: Bearer $key`n", $utf8)
    $respFile = Join-Path $tmp 'resp.json'
    $promptFile = Join-Path $tmp 'prompt.txt'
    [IO.File]::WriteAllText($promptFile, $Prompt, $utf8)

    if ($Reference) {
        # 참고 이미지가 있으면 edits 엔드포인트 사용 (화풍/캐릭터 참고)
        $curlArgs = @('-sS', '-X', 'POST', 'https://api.openai.com/v1/images/edits', '-H', "@$hdr",
            '-F', "model=$Model", '-F', "prompt=<$promptFile", '-F', "size=$Size",
            '-F', "quality=$Quality", '-F', "background=$Background", '-F', "n=$Count")
        $i = 0
        foreach ($r in $Reference) {
            $full = (Resolve-Path -LiteralPath $r).ProviderPath
            $ext = [IO.Path]::GetExtension($full).ToLower()
            $mime = switch ($ext) { '.png' { 'image/png' } '.webp' { 'image/webp' } { $_ -in '.jpg', '.jpeg' } { 'image/jpeg' } default { throw "지원하지 않는 참고 이미지 형식: $ext (png/jpg/webp 만 가능)" } }
            # 한글 경로 문제를 피하려고 영문 이름으로 복사해서 업로드
            $copy = Join-Path $tmp "ref$i$ext"
            Copy-Item -LiteralPath $full -Destination $copy
            $curlArgs += @('-F', "image[]=@$copy;type=$mime")
            $i++
        }
    } else {
        $body = @{ model = $Model; prompt = $Prompt; size = $Size; quality = $Quality; background = $Background; n = $Count }
        Add-Type -AssemblyName System.Web.Extensions
        $bodyFile = Join-Path $tmp 'body.json'
        [IO.File]::WriteAllText($bodyFile, (New-Object System.Web.Script.Serialization.JavaScriptSerializer).Serialize($body), $utf8)
        $curlArgs = @('-sS', '-X', 'POST', 'https://api.openai.com/v1/images/generations', '-H', "@$hdr",
            '-H', 'Content-Type: application/json', '--data-binary', "@$bodyFile")
    }
    $curlArgs += @('-o', $respFile, '-w', '%{http_code}', '--max-time', '300')

    Write-Host "이미지 생성 중... (모델: $Model, 크기: $Size, 품질: $Quality, 장수: $Count)"
    $code = & $curl @curlArgs
    if (-not (Test-Path $respFile)) { throw "API 요청 실패 (curl 종료 코드 $LASTEXITCODE)" }

    Add-Type -AssemblyName System.Web.Extensions
    $ser = New-Object System.Web.Script.Serialization.JavaScriptSerializer
    $ser.MaxJsonLength = [int]::MaxValue
    $raw = [IO.File]::ReadAllText($respFile, $utf8)
    try { $json = $ser.DeserializeObject($raw) } catch { throw "응답을 해석할 수 없습니다 (HTTP $code): $raw" }
    if ($code -ne '200') {
        $msg = $raw
        if ($json -and $json.ContainsKey('error')) { $msg = $json['error']['message'] }
        throw "OpenAI API 오류 (HTTP $code): $msg"
    }

    $saved = @()
    $n = 0
    foreach ($item in $json['data']) {
        $suffix = if ($json['data'].Count -gt 1) { "_$($n + 1)" } else { '' }
        $path = Join-Path $OutDir "$Name$suffix.png"
        $k = 2
        while (Test-Path -LiteralPath $path) { $path = Join-Path $OutDir "$Name${suffix}_v$k.png"; $k++ }
        [IO.File]::WriteAllBytes($path, [Convert]::FromBase64String($item['b64_json']))
        $saved += $path
        $n++
    }

    # 어떤 프롬프트로 만들었는지 기록
    $refText = if ($Reference) { ($Reference -join ', ') } else { '-' }
    foreach ($p in $saved) {
        $log = "[{0}] {1} | model={2} size={3} quality={4} bg={5} ref={6}`r`n  {7}`r`n" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), [IO.Path]::GetFileName($p), $Model, $Size, $Quality, $Background, $refText, $Prompt
        [IO.File]::AppendAllText((Join-Path $OutDir 'prompts.log'), $log, $utf8)
    }
    $saved | ForEach-Object { Write-Host "저장됨: $_" -ForegroundColor Green }
}
finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
