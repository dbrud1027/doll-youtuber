# OpenAI API 키를 이 폴더의 .env 에 저장합니다. 입력한 키는 화면에 표시되지 않습니다.
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$envPath = Join-Path $PSScriptRoot '.env'
$utf8 = New-Object Text.UTF8Encoding $false

$secure = Read-Host 'OpenAI API 키를 붙여넣고 Enter (화면에 표시되지 않음)' -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try { $key = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr).Trim() }
finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }

if ([string]::IsNullOrWhiteSpace($key)) { Write-Host '키가 입력되지 않아 취소했습니다.' -ForegroundColor Yellow; exit 1 }
if (-not $key.StartsWith('sk-')) { Write-Warning "보통 OpenAI 키는 'sk-' 로 시작합니다. 그래도 저장은 합니다." }

# 기존 .env 의 다른 설정(모델 등)은 유지하고 키만 교체
$lines = @()
if (Test-Path $envPath) {
    $lines = @([IO.File]::ReadAllLines($envPath, $utf8) | Where-Object { $_ -notmatch '^\s*OPENAI_API_KEY\s*=' })
}
if (-not ($lines -match '^\s*OPENAI_IMAGE_MODEL\s*=')) { $lines += 'OPENAI_IMAGE_MODEL=gpt-image-2.6-flare' }
$lines = @("OPENAI_API_KEY=$key") + $lines
[IO.File]::WriteAllLines($envPath, [string[]]$lines, $utf8)
Write-Host "저장 완료: $envPath  (키 끝 4자리: ...$($key.Substring([Math]::Max(0, $key.Length - 4))))" -ForegroundColor Green

# 키가 실제로 동작하는지 확인
try {
    $null = Invoke-RestMethod -Uri 'https://api.openai.com/v1/models' -Headers @{ Authorization = "Bearer $key" } -Method Get
    Write-Host '키 확인 성공: OpenAI API 에 정상 접속됩니다.' -ForegroundColor Green
} catch {
    $status = $null
    if ($_.Exception.Response) { $status = [int]$_.Exception.Response.StatusCode }
    if ($status -eq 401) { Write-Host '키 확인 실패(401): 키가 올바르지 않습니다. 다시 실행해서 입력해 주세요.' -ForegroundColor Red }
    else { Write-Host "키 확인 중 오류(상태 $status): $($_.Exception.Message)" -ForegroundColor Yellow }
}
