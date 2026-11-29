@echo off
rem Live Notes 실행 파일: 켤 때마다 깃헙(jinyoung-plus/live-notes) 최신 판을 확인해 바꾼 뒤 프로그램을 켭니다.
rem 이 파일 하나만 있어도 처음 실행하면 바탕화면 'Live Notes' 폴더에 프로그램을 설치합니다.
set "LN_BAT=%~f0"
if defined LN_DONE goto run
rem 받아쓰기 화면의 [다시 켜기]로 켠 경우(회의 중)는 판을 바꾸지 않고 바로 켬
if /i "%~1"=="/fromviewer" goto run
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:LN_BAT,[Text.Encoding]::GetEncoding(949)); & ([ScriptBlock]::Create($t.Substring($t.LastIndexOf('##LNPS##'))))"
set "UPRC=%errorlevel%"
if "%UPRC%"=="20" exit /b 0
if "%UPRC%"=="21" (pause & exit /b 1)
set "LN_DONE=1"
if exist "%~f0.new" (move /y "%~f0.new" "%~f0" >nul & "%~f0" %* & exit /b 0)
:run
set "LN_DONE="
if not exist "%~dp0프로그램 구성 파일\save-livecaptions.ps1" (echo [안내] '프로그램 구성 파일' 폴더를 찾지 못했습니다. 인터넷 연결을 확인한 뒤 다시 실행하세요. & pause & exit /b 1)
set "EXTRA="
if /i "%~1"=="/fromviewer" set "EXTRA=-FromViewer"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0프로그램 구성 파일\save-livecaptions.ps1" %EXTRA%
set "RC=%errorlevel%"
if "%RC%"=="5" exit /b 0
if "%RC%"=="3" exit /b 0
if "%RC%"=="0" (echo [정상 저장] 바탕화면 자동저장노트 폴더를 확인하세요.) else if "%RC%"=="1" (echo [확인 필요] 일부 내용을 _복구.txt 파일에 따로 저장했습니다. 자동저장노트 폴더를 확인하세요.) else if "%RC%"=="2" (echo [저장 실패] 저장하지 못한 내용이 있습니다. 위 화면의 내용을 복사해 두세요.) else if "%RC%"=="7" (echo [안내] 받아쓰기 프로그램이 이미 실행 중입니다. 열려 있는 보기 화면이나 다른 검은 창을 확인하세요.) else if "%RC%"=="4" (echo [안내] 받아쓰기를 시작하지 않고 프로그램을 끝냈습니다.) else if "%RC%"=="6" (echo [확인 필요] 받아쓰는 중 오류가 있어 일부 발언이 빠졌을 수 있습니다. 위 화면의 오류 내용과 다시보기 영상을 확인하세요.) else (echo [실행 오류] 프로그램이 예상치 못하게 끝났습니다. 코드 %RC%. 위 화면의 내용을 확인하세요.)
pause
exit /b

##LNPS##
# ── 여기부터는 PowerShell이 읽는 부분(설치·최신화). 위의 실행 파일 줄이 이 부분을 읽어 실행합니다. ──
# 내려받는 곳은 아래 저장소의 '릴리즈'로만 고정. 받은 압축 파일은 구성과 판 번호(필요하면 SHA-256)를 확인한 뒤에만 바꿈.
# 결과: 0 = 그대로 켬, 20 = 다른 폴더의 실행 파일을 켰으니 이 창은 닫음, 21 = 멈춤(안내 후 pause)
$ErrorActionPreference = 'Stop'
$Repo = 'jinyoung-plus/live-notes'
$AssetName = 'live-notes.zip'
$CoreName = '프로그램 구성 파일'
$BatName = 'Live Notes 실행.bat'
$ReadmeName = '★처음 읽어 주세요.txt'
$HomeName = 'Live Notes'
$UA = 'LiveNotes-Updater'
function Say([string]$m, [string]$c = 'Gray') { try { Write-Host $m -ForegroundColor $c } catch { Write-Host $m } }
function Done([int]$code) { [Environment]::Exit($code) }
try { $host.UI.RawUI.WindowTitle = 'Live Notes 준비 중' } catch { }

# ① Windows 11인지 확인 (Windows 11 = 빌드 22000 이상)
$build = 0
try { $build = [int](Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop).CurrentBuildNumber } catch { }
if ($build -gt 0 -and $build -lt 22000) {
    Say ''
    Say 'Live Notes는 Windows 11에서만 동작합니다.' 'Yellow'
    Say '이 PC는 Windows 11이 아니어서 설치·실행을 멈춥니다. (Windows 11의 ''라이브 캡션'' 기능이 필요합니다)' 'Yellow'
    Done 21
}
# Windows 11 첫 판(21H2, 빌드 22000)에는 라이브 캡션이 없음 (22H2 = 빌드 22621부터)
if ($build -ge 22000 -and $build -lt 22621) {
    Say ''
    Say '이 PC의 Windows 11은 라이브 캡션이 없는 초기 판(21H2)입니다.' 'Yellow'
    Say '설정 → Windows 업데이트에서 최신 판(22H2 이상)으로 업데이트한 뒤 다시 실행하세요.' 'Yellow'
    Done 21
}

try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }

function Set-Proxy($req) {
    try { $p = [Net.WebRequest]::DefaultWebProxy; if ($p) { $p.Credentials = [Net.CredentialCache]::DefaultCredentials; $req.Proxy = $p } } catch { }
}
# 최신 릴리즈의 판 번호: '…/releases/latest/download/live-notes.zip' 이 가리키는 주소(…/download/v판번호/…)에서 읽음
function Get-Latest {
    $req = [Net.HttpWebRequest]::Create("https://github.com/$Repo/releases/latest/download/$AssetName")
    $req.Method = 'GET'; $req.AllowAutoRedirect = $false; $req.Timeout = 8000; $req.ReadWriteTimeout = 8000; $req.UserAgent = $UA
    Set-Proxy $req
    $res = $null
    try {
        try { $res = $req.GetResponse() } catch [Net.WebException] { $res = $_.Exception.Response; if (-not $res) { throw } }
        $loc = [string]$res.Headers['Location']
    } finally { if ($res) { $res.Close() } }
    $m = [regex]::Match($loc, "^https://github\.com/$([regex]::Escape($Repo))/releases/download/v(\d{4}\.\d{2}\.\d{2}(?:-\d{1,3})?)/$([regex]::Escape($AssetName))$")
    if (-not $m.Success) { throw "최신 판 주소를 알아보지 못했습니다." }
    return $m.Groups[1].Value
}
# 설치된 판 번호: save-livecaptions.ps1 둘째 줄 '# 판: 2026.11.29-6'
function Get-Ver([string]$ps1) {
    try {
        $head = [IO.File]::ReadAllLines($ps1, [Text.Encoding]::UTF8) | Select-Object -First 5
        foreach ($l in $head) { $m = [regex]::Match($l, '판:\s*(\d{4}\.\d{2}\.\d{2}(?:-\d{1,3})?)'); if ($m.Success) { return $m.Groups[1].Value } }
    } catch { }
    return ''
}
# 판 번호 비교용 값: 2026.11.29-7 → '20261129007' (뒤 번호 없으면 000). 알아볼 수 없으면 빈 값
function Get-VerKey([string]$v) {
    $m = [regex]::Match($v, '^(\d{4})\.(\d{2})\.(\d{2})(?:-(\d{1,3}))?$')
    if (-not $m.Success) { return '' }
    $n = 0; if ($m.Groups[4].Success) { $n = [int]$m.Groups[4].Value }
    return ($m.Groups[1].Value + $m.Groups[2].Value + $m.Groups[3].Value + $n.ToString('000'))
}
# 깃헙이 알려 주는 첨부 파일 SHA-256 (알 수 없으면 빈 값: 그때는 구성·판 번호 확인만 함)
function Get-Digest([string]$ver) {
    try {
        $req = [Net.HttpWebRequest]::Create("https://api.github.com/repos/$Repo/releases/tags/v$ver")
        $req.Timeout = 8000; $req.UserAgent = $UA; $req.Accept = 'application/vnd.github+json'
        Set-Proxy $req
        $res = $req.GetResponse()
        try { $sr = New-Object IO.StreamReader($res.GetResponseStream(), [Text.Encoding]::UTF8); $json = $sr.ReadToEnd() } finally { $res.Close() }
        $obj = $json | ConvertFrom-Json
        foreach ($a in $obj.assets) {
            if ($a.name -eq $AssetName -and $a.digest -and ([string]$a.digest).StartsWith('sha256:')) { return ([string]$a.digest).Substring(7).ToLower() }
        }
    } catch { }
    return ''
}
# 내려받아 임시 폴더에 풀고 확인. 실패하면 오류를 냄(기존 판은 건드리지 않음)
function Get-Package([string]$ver) {
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('LiveNotes_' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp -Force | Out-Null
    $zip = Join-Path $tmp $AssetName
    $wc = New-Object Net.WebClient
    $wc.Headers['User-Agent'] = $UA
    try { $p = [Net.WebRequest]::DefaultWebProxy; if ($p) { $p.Credentials = [Net.CredentialCache]::DefaultCredentials; $wc.Proxy = $p } } catch { }
    try { $wc.DownloadFile("https://github.com/$Repo/releases/download/v$ver/$AssetName", $zip) } finally { $wc.Dispose() }
    $len = (Get-Item -LiteralPath $zip).Length
    if ($len -lt 10KB -or $len -gt 30MB) { throw "받은 파일 크기가 이상합니다($len 바이트)." }
    $want = Get-Digest $ver
    if ($want) {
        $sha = [Security.Cryptography.SHA256]::Create(); $fs = [IO.File]::OpenRead($zip)
        try { $got = -join ($sha.ComputeHash($fs) | ForEach-Object { $_.ToString('x2') }) } finally { $fs.Close(); $sha.Dispose() }
        if ($got -ne $want) { throw '받은 파일이 깃헙에 올라간 파일과 다릅니다(SHA-256 불일치).' }
    }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $out = Join-Path $tmp 'x'
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, $out)
    $ps1 = Get-ChildItem -LiteralPath $out -Recurse -Filter 'save-livecaptions.ps1' -File | Where-Object { $_.Directory.Name -eq $CoreName } | Select-Object -First 1
    if (-not $ps1) { throw "압축 파일 안에 '$CoreName' 폴더가 없습니다." }
    $root = $ps1.Directory.Parent.FullName
    foreach ($need in @((Join-Path $root $BatName), (Join-Path $root "$CoreName\받아쓰기보기.html"))) {
        if (-not (Test-Path -LiteralPath $need)) { throw "압축 파일에 필요한 파일이 없습니다: $(Split-Path -Leaf $need)" }
    }
    $pv = Get-Ver $ps1.FullName
    if ($pv -ne $ver) { throw "압축 파일의 판($pv)이 릴리즈 판($ver)과 다릅니다." }
    return @{ Tmp = $tmp; Root = $root }
}
function Remove-Tmp($pkg) { if ($pkg -and $pkg.Tmp) { try { Remove-Item -LiteralPath $pkg.Tmp -Recurse -Force -ErrorAction Stop } catch { } } }
# 받아쓰기 프로그램이 이미 켜져 있는지 (켜져 있으면 파일을 바꾸지 않음)
function Test-Running {
    try { $mx = $null; if ([Threading.Mutex]::TryOpenExisting('SaveLiveCaptions_SingleInstance', [ref]$mx)) { $mx.Dispose(); return $true } } catch { }
    return $false
}
# 시작 페이지의 [▶ 프로그램 시작](livenotes://)이 이 PC의 실행 파일을 켜도록 사용자 범위에 등록 (관리자 권한 불필요)
function Register-Livenotes([string]$bat) {
    try {
        $k = 'HKCU:\Software\Classes\livenotes'
        $cmd = '"' + $env:ComSpec + '" /c ""' + $bat + '""'
        $now = $null
        try { $now = (Get-Item -LiteralPath "$k\shell\open\command" -ErrorAction Stop).GetValue('') } catch { }
        if ($now -ne $cmd) {
            New-Item -Path "$k\shell\open\command" -Force | Out-Null
            Set-Item -LiteralPath $k -Value 'URL:Live Notes 시작'
            New-ItemProperty -LiteralPath $k -Name 'URL Protocol' -Value '' -PropertyType String -Force | Out-Null
            Set-Item -LiteralPath "$k\shell\open\command" -Value $cmd
        }
    } catch { Say "시작 페이지 버튼 등록에 실패했습니다(실행 파일을 두 번 클릭해 켜면 됩니다): $($_.Exception.Message)" 'Yellow' }
}
function Start-Bat([string]$bat) {
    Start-Process -FilePath $env:ComSpec -ArgumentList ('/c ""' + $bat + '""') -WorkingDirectory (Split-Path -Parent $bat)
}
# 설치 폴더(dir)의 프로그램 구성 파일을 새 판으로 바꿈. 바꾸는 도중 실패하면 예전 판으로 되돌림
function Install-Package($pkg, [string]$dir, [string]$newBatPath) {
    $core = Join-Path $dir $CoreName
    $old = Join-Path $dir ($CoreName + '_예전판')
    if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force }
    # 아주 예전 판처럼 구성 파일 폴더에 위원명단·관심키워드가 있으면 바탕화면 자동저장노트로 먼저 옮겨 둠
    $settings = Join-Path ([Environment]::GetFolderPath('Desktop')) '자동저장노트'
    foreach ($nm in @('위원명단.txt', '관심키워드.txt')) {
        $f = Join-Path $core $nm; $g = Join-Path $settings $nm
        if ((Test-Path -LiteralPath $f) -and -not (Test-Path -LiteralPath $g)) {
            try { New-Item -ItemType Directory -Path $settings -Force | Out-Null; Copy-Item -LiteralPath $f -Destination $g } catch { }
        }
    }
    $hadOld = Test-Path -LiteralPath $core
    if ($hadOld) { Rename-Item -LiteralPath $core -NewName ($CoreName + '_예전판') }
    try {
        Copy-Item -LiteralPath (Join-Path $pkg.Root $CoreName) -Destination $dir -Recurse -Force
        if (-not (Test-Path -LiteralPath (Join-Path $core 'save-livecaptions.ps1'))) { throw '새 파일을 복사하지 못했습니다.' }
    } catch {
        try { if (Test-Path -LiteralPath $core) { Remove-Item -LiteralPath $core -Recurse -Force } } catch { }
        if ($hadOld) { try { Rename-Item -LiteralPath $old -NewName $CoreName } catch { } }
        throw
    }
    if ($hadOld) { try { Remove-Item -LiteralPath $old -Recurse -Force } catch { } }
    try { Copy-Item -LiteralPath (Join-Path $pkg.Root $ReadmeName) -Destination (Join-Path $dir $ReadmeName) -Force } catch { }
    # 실행 파일은 지금 실행 중이므로 '.new'로 두고, 실행 파일 줄이 바꿔 끼운 뒤 다시 켬
    $src = Join-Path $pkg.Root $BatName
    # 자동 최신화 기능이 없는 예전 판의 실행 파일로는 바꾸지 않음 (예전 판 릴리즈를 받았을 때도 최신화 기능을 지킴)
    $srcText = [IO.File]::ReadAllText($src, [Text.Encoding]::GetEncoding(949))
    if ($srcText.IndexOf('##' + 'LNPS##') -lt 0) {
        if (-not (Test-Path -LiteralPath $newBatPath)) { Copy-Item -LiteralPath $batPath -Destination ($newBatPath + '.new') -Force }
        return
    }
    if (-not (Test-Path -LiteralPath $newBatPath) -or ((Get-FileHash -LiteralPath $src).Hash -ne (Get-FileHash -LiteralPath $newBatPath).Hash)) {
        Copy-Item -LiteralPath $src -Destination ($newBatPath + '.new') -Force
    }
}

$batPath = $env:LN_BAT
$here = Split-Path -Parent $batPath
$installed = Test-Path -LiteralPath (Join-Path $here "$CoreName\save-livecaptions.ps1")

if (-not $installed) {
    # ② 실행 파일만 받은 경우: 바탕화면 'Live Notes' 폴더에 설치하고 그 폴더의 실행 파일을 켬
    $target = Join-Path ([Environment]::GetFolderPath('Desktop')) $HomeName
    $tBat = Join-Path $target $BatName
    if ((Test-Path -LiteralPath (Join-Path $target "$CoreName\save-livecaptions.ps1")) -and (Test-Path -LiteralPath $tBat)) {
        Say "바탕화면 '$HomeName' 폴더의 프로그램을 켭니다."
        Start-Bat $tBat
        Done 20
    }
    Say 'Live Notes를 처음 설치합니다. 잠시 기다려 주세요…' 'Cyan'
    $pkg = $null
    try {
        $ver = Get-Latest
        Say "최신 판 $ver 을 내려받는 중…"
        $pkg = Get-Package $ver
        New-Item -ItemType Directory -Path $target -Force | Out-Null
        Install-Package $pkg $target $tBat
        if (Test-Path -LiteralPath ($tBat + '.new')) { Move-Item -LiteralPath ($tBat + '.new') -Destination $tBat -Force }
    } catch {
        Say ''
        Say "설치하지 못했습니다: $($_.Exception.Message)" 'Yellow'
        Say '인터넷 연결을 확인한 뒤 다시 실행하세요. 계속 안 되면 기관 보안 설정이 깃헙 내려받기를 막는 것일 수 있습니다.' 'Yellow'
        Remove-Tmp $pkg
        Done 21
    }
    Remove-Tmp $pkg
    Register-Livenotes $tBat
    Say "설치를 마쳤습니다. 바탕화면 '$HomeName' 폴더에 있습니다. 프로그램을 켭니다." 'Green'
    $env:LN_DONE = '1'   # 방금 받은 판이므로 다시 확인하지 않음
    Start-Bat $tBat
    Done 20
}

# ③ 이미 설치된 폴더: 최신 판인지 확인하고, 아니면 바꾼 뒤 켬 (안 되면 지금 판으로 그대로 켬)
Register-Livenotes $batPath
if (Test-Running) { Done 0 }
$local = Get-Ver (Join-Path $here "$CoreName\save-livecaptions.ps1")
try { $ver = Get-Latest } catch { Say "최신 판을 확인하지 못해 지금 판($local)으로 켭니다."; Done 0 }
# 릴리즈가 지금 판보다 새것일 때만 바꿈 (먼저 받아 둔 시험판을 예전 릴리즈로 되돌리지 않음)
$lk = Get-VerKey $local; $rk = Get-VerKey $ver
if ($ver -eq $local -or ($lk -and $rk -and ($rk -le $lk))) { Done 0 }
Say "새 판 $ver 이 있습니다(지금 $local). 바꾸는 중…" 'Cyan'
$pkg = $null
try {
    $pkg = Get-Package $ver
    Install-Package $pkg $here $batPath
    Say "새 판 $ver 으로 바꾸었습니다." 'Green'
} catch {
    Say "새 판으로 바꾸지 못해 지금 판($local)으로 켭니다: $($_.Exception.Message)" 'Yellow'
}
Remove-Tmp $pkg
Done 0
