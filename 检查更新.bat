@echo off
chcp 65001 >nul
set "SPGX_HOME=%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText('%~f0',[Text.Encoding]::UTF8); $k='#SPGX'+'_PS_START'; $i=$t.IndexOf($k); if($i -lt 0){Write-Host 'script broken'; exit 1}; Invoke-Expression $t.Substring($i)"
echo.
pause
exit /b
#SPGX_PS_START
# ============================================================
#  SP枪械扩展（SP Gun Expansion）· 检查更新
#  用法：把本文件放在模组安装包文件夹里（与 一键安装.bat、_tools、payload 同级），双击运行
#  流程：读本地安装包版本 -> 多镜像读取 GitHub version.json -> 比较版本
#        -> 有新版：下载 Release 压缩包并校验 -> 覆盖更新本地安装文件 -> 调用 _tools\install.ps1 安装/更新
#  环境变量（可选）：SPGX_UPDATE_YES=1 自动确认；SPGX_NO_INSTALL=1 只更新文件不安装；SPGX_GAME_DIR=游戏目录
# ============================================================
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Repo = 'link623236-coder/SP-Gun-Expansion'
$Root = $env:SPGX_HOME
if (-not $Root) { $Root = (Get-Location).Path }
$Root = [IO.Path]::GetFullPath($Root.Trim().Trim('"')).TrimEnd('\')
$tmpDir = $null

function Get-FileMd5([string]$p) {
    $md5 = [System.Security.Cryptography.MD5]::Create()
    $fs = [System.IO.File]::OpenRead($p)
    try { $h = $md5.ComputeHash($fs) } finally { $fs.Close(); $md5.Dispose() }
    return ([BitConverter]::ToString($h) -replace '-', '').ToLower()
}

function Remove-Tmp {
    if ($script:tmpDir -and (Test-Path -LiteralPath $script:tmpDir)) {
        Remove-Item -LiteralPath $script:tmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Stop-U([string]$msg) {
    Write-Host ''
    Write-Host $msg -ForegroundColor Red
    Remove-Tmp
    exit 1
}

function Get-LocalVersion {
    $p = Join-Path $Root '_tools\common.ps1'
    if (Test-Path -LiteralPath $p) {
        try {
            $m = [regex]::Match([IO.File]::ReadAllText($p, [Text.Encoding]::UTF8), "\`$script:ModVersion\s*=\s*'([0-9\.]+)'")
            if ($m.Success) { return $m.Groups[1].Value }
        } catch {}
    }
    $vp = Join-Path $Root 'payload\mods\sp_gun_ext\version.txt'
    if (Test-Path -LiteralPath $vp) { return ([IO.File]::ReadAllText($vp, [Text.Encoding]::UTF8)).Trim() }
    return ''
}

function Test-Newer([string]$remote, [string]$local) {
    if (-not $remote) { return $false }
    if (-not $local) { return $true }
    try {
        $a = @($local.Split('.')); $b = @($remote.Split('.'))
        for ($i = 0; $i -lt [Math]::Max($a.Count, $b.Count); $i++) {
            $x = if ($i -lt $a.Count) { [int]$a[$i] } else { 0 }
            $y = if ($i -lt $b.Count) { [int]$b[$i] } else { 0 }
            if ($y -gt $x) { return $true }
            if ($y -lt $x) { return $false }
        }
        return $false
    } catch { return ($remote -ne $local) }
}

function Download-File([string]$url, [string]$outFile, [bool]$progress) {
    $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
    if ($curl) {
        if ($progress) {
            & curl.exe -fL --ssl-no-revoke --retry 3 --retry-delay 2 --connect-timeout 20 -C - --progress-bar -o $outFile $url
        } else {
            & curl.exe -fsSL --ssl-no-revoke --connect-timeout 15 --max-time 45 -o $outFile $url
        }
        if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $outFile)) { return $true }
        return $false
    }
    try {
        Invoke-WebRequest -Uri $url -OutFile $outFile -UseBasicParsing -TimeoutSec 900
        return (Test-Path -LiteralPath $outFile)
    } catch { return $false }
}

function Find-GameDir {
    $cands = New-Object System.Collections.Generic.List[string]
    try { $sp = (Get-ItemProperty -Path 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath; if ($sp) { $cands.Add($sp) } } catch {}
    try { $sp2 = (Get-ItemProperty -Path 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam' -ErrorAction SilentlyContinue).InstallPath; if ($sp2) { $cands.Add($sp2) } } catch {}
    $cands.Add('D:\steam'); $cands.Add('C:\Program Files (x86)\Steam'); $cands.Add('C:\Steam')
    try { foreach ($drv in (Get-PSDrive -PSProvider FileSystem)) { if ($drv.Root) { $cands.Add((Join-Path $drv.Root 'Steam')) } } } catch {}
    $libs = New-Object System.Collections.Generic.List[string]
    foreach ($c in $cands) {
        if (-not $c) { continue }
        if (-not $libs.Contains($c)) { $libs.Add($c) }
        if (-not (Test-Path -LiteralPath $c)) { continue }
        $vdf = Join-Path $c 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            try {
                $txt = Get-Content -LiteralPath $vdf -Raw -Encoding UTF8
                foreach ($m in [regex]::Matches($txt, '"path"\s+"([^"]+)"')) {
                    $p = $m.Groups[1].Value -replace '\\\\', '\'
                    if ($p -and (Test-Path -LiteralPath $p) -and -not $libs.Contains($p)) { $libs.Add($p) }
                }
            } catch {}
        }
    }
    foreach ($lib in $libs) {
        if (-not $lib -or -not (Test-Path -LiteralPath $lib)) { continue }
        $d = Join-Path $lib 'steamapps\common\Standard Procedures'
        if ((Test-Path -LiteralPath (Join-Path $d 'Standard_Procedures.exe')) -and (Test-Path -LiteralPath (Join-Path $d 'Standard_Procedures.pck'))) { return $d }
    }
    return ''
}

Write-Host ''
Write-Host '========== SP枪械扩展 · 检查更新 ==========' -ForegroundColor Cyan
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}

if (-not (Test-Path -LiteralPath (Join-Path $Root '_tools\install.ps1')) -or -not (Test-Path -LiteralPath (Join-Path $Root 'payload'))) {
    Stop-U ('没有在当前文件夹找到模组安装包（_tools / payload）：' + $Root + "`n请把本「检查更新.bat」放在安装包文件夹里（与 一键安装.bat 同级）再运行。")
}
$localVer = Get-LocalVersion
if (-not $localVer) { Stop-U '无法读取本地安装包版本（_tools\common.ps1 或 payload\mods\sp_gun_ext\version.txt）。' }
Write-Host ('安装包目录：' + $Root)
Write-Host ('当前安装包版本：v' + $localVer)

Write-Host ''
Write-Host '正在获取线上版本信息 ...'
$tmpDir = Join-Path $env:TEMP ('spgx_update_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force -Path $tmpDir | Out-Null
$infoPath = Join-Path $tmpDir 'version.json'
$verUrls = @(
    ('https://api.github.com/repos/' + $Repo + '/contents/version.json'),
    ('https://fastly.jsdelivr.net/gh/' + $Repo + '@main/version.json'),
    ('https://gcore.jsdelivr.net/gh/' + $Repo + '@main/version.json'),
    ('https://raw.githubusercontent.com/' + $Repo + '/main/version.json')
)
$latest = $null
foreach ($vu in $verUrls) {
    if (Test-Path -LiteralPath $infoPath) { Remove-Item -LiteralPath $infoPath -Force -ErrorAction SilentlyContinue }
    if (-not (Download-File $vu $infoPath $false)) { continue }
    try {
        $raw = [IO.File]::ReadAllText($infoPath, [Text.Encoding]::UTF8)
        if ($vu -like '*api.github.com*') {
            $bj = $raw | ConvertFrom-Json
            $raw = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String(([string]$bj.content -replace '\s', '')))
        }
        $j = $raw | ConvertFrom-Json
        if ([string]$j.version) { $latest = $j; break }
    } catch {}
}
if ($latest -eq $null) {
    Stop-U ("无法从 GitHub 或镜像获取更新信息（网络可能连不上）。`n`n请稍后重试，或手动下载最新压缩包解压覆盖本文件夹后双击「一键安装.bat」。")
}
$newVer = ([string]$latest.version).Trim().TrimStart('v')
$notes = [string]$latest.notes
Write-Host ('线上最新版本：v' + $newVer + '（当前安装包 v' + $localVer + '）')
if ($notes) { Write-Host ('更新说明：' + $notes) }
Write-Host ''

$hasNewer = Test-Newer $newVer $localVer
if (-not $hasNewer) {
    Write-Host ('安装包已是最新版本 v' + $localVer + '，无需更新。') -ForegroundColor Green
} else {
    Write-Host ('发现新版本 v' + $newVer + '！') -ForegroundColor Yellow
    $ans = 'Y'
    if ($env:SPGX_UPDATE_YES -ne '1') {
        $ans = Read-Host ('是否更新到 v' + $newVer + '？（输入 Y 开始更新，其他取消）')
    }
    if ($ans -notmatch '^[Yy]') { Write-Host '已取消。'; Remove-Tmp; exit 0 }
    $zipPath = Join-Path $tmpDir 'SPGunExpansion_update.zip'
    $baseUrl = [string]$latest.asset_url
    if (-not $baseUrl) { Stop-U '更新信息里缺少下载地址（asset_url）。' }
    $urls = @($baseUrl, ('https://gh-proxy.com/' + $baseUrl), ('https://ghfast.top/' + $baseUrl))
    $downloaded = $false
    foreach ($u in $urls) {
        Write-Host ('正在下载：' + $u)
        if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force -ErrorAction SilentlyContinue }
        if (Download-File $u $zipPath $true) { $downloaded = $true; break }
        Write-Host '该地址下载失败，尝试下一个地址...' -ForegroundColor Yellow
    }
    if (-not $downloaded) {
        Stop-U ("所有下载源均失败（GitHub 与镜像都无法连接）。`n`n请稍后重试，或手动下载最新压缩包覆盖本文件夹。")
    }
    Write-Host ''
    Write-Host '正在校验更新包 ...'
    $zipMd5 = ([string]$latest.zip_md5).ToLower()
    if ($zipMd5 -and ((Get-FileMd5 $zipPath) -ne $zipMd5)) {
        Stop-U '更新包 md5 校验失败（下载可能不完整），请重新运行本脚本重试。'
    }
    $extDir = Join-Path $tmpDir 'pkg'
    New-Item -ItemType Directory -Force -Path $extDir | Out-Null
    $extracted = $false
    try { Expand-Archive -LiteralPath $zipPath -DestinationPath $extDir -Force; $extracted = $true } catch { $extracted = $false }
    if (-not $extracted) {
        try { & tar.exe -xf $zipPath -C $extDir; if ($LASTEXITCODE -eq 0) { $extracted = $true } } catch {}
    }
    if (-not $extracted) { Stop-U '解压更新包失败，请手动下载最新压缩包覆盖本文件夹。' }
    $pkgRoot = $extDir
    if (-not (Test-Path -LiteralPath (Join-Path $pkgRoot '_tools\install.ps1'))) {
        $sub = Get-ChildItem -LiteralPath $extDir -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($sub -and (Test-Path -LiteralPath (Join-Path $sub.FullName '_tools\install.ps1'))) { $pkgRoot = $sub.FullName }
    }
    if (-not (Test-Path -LiteralPath (Join-Path $pkgRoot '_tools\install.ps1')) -or -not (Test-Path -LiteralPath (Join-Path $pkgRoot 'payload\mods\sp_gun_ext\version.txt'))) {
        Stop-U '更新包内容不完整（缺少 _tools\install.ps1 或 payload），请手动下载最新压缩包覆盖本文件夹。'
    }
    $zipVer = ([IO.File]::ReadAllText((Join-Path $pkgRoot 'payload\mods\sp_gun_ext\version.txt'), [Text.Encoding]::UTF8)).Trim()
    if ($zipVer -ne $newVer) {
        Stop-U ('更新包版本不符（包内 v' + $zipVer + '，应为 v' + $newVer + '），请稍后重试或手动下载。')
    }
    Write-Host ('正在更新安装文件到 v' + $newVer + ' ...')
    $nFiles = 0
    foreach ($f in (Get-ChildItem -LiteralPath $pkgRoot -Recurse -File)) {
        $rel = $f.FullName.Substring($pkgRoot.Length).TrimStart('\')
        $dst = Join-Path $Root $rel
        $dstDir = Split-Path -Parent $dst
        if (-not (Test-Path -LiteralPath $dstDir)) { New-Item -ItemType Directory -Force -Path $dstDir | Out-Null }
        try {
            Copy-Item -LiteralPath $f.FullName -Destination $dst -Force -ErrorAction Stop
        } catch {
            # 正在运行的本脚本自身无法直接被覆盖：先改名挪开再复制
            $old = $dst + '.old_' + [guid]::NewGuid().ToString('N').Substring(0, 6)
            try {
                Move-Item -LiteralPath $dst -Destination $old -Force -ErrorAction Stop
                Copy-Item -LiteralPath $f.FullName -Destination $dst -Force -ErrorAction Stop
                Remove-Item -LiteralPath $old -Force -ErrorAction SilentlyContinue
            } catch {
                Write-Host ('  [!] 跳过被占用的文件：' + $rel + '（可稍后手动覆盖）') -ForegroundColor Yellow
            }
        }
        $nFiles++
    }
    $localVer = $newVer
    Write-Host ('安装文件已更新到 v' + $newVer + '（覆盖 ' + $nFiles + ' 个文件）。') -ForegroundColor Green
}

if ($env:SPGX_NO_INSTALL -eq '1') {
    Write-Host '已跳过安装（SPGX_NO_INSTALL=1）。如需安装请双击「一键安装.bat」。'
    Remove-Tmp
    exit 0
}

$GameDir = ''
if ($env:SPGX_GAME_DIR) { $GameDir = $env:SPGX_GAME_DIR } else { $GameDir = Find-GameDir }
if ($GameDir) { $GameDir = $GameDir.Trim().Trim('"').TrimEnd('\') }
if (-not $GameDir -or -not (Test-Path -LiteralPath (Join-Path $GameDir 'Standard_Procedures.pck'))) {
    Write-Host ''
    Write-Host '没有自动找到游戏目录（Standard Procedures）。' -ForegroundColor Yellow
    $GameDir = (Read-Host '请把游戏文件夹拖到这里后按回车（含 Standard_Procedures.exe 的目录）').Trim().Trim('"').TrimEnd('\')
}
if (-not $GameDir -or -not (Test-Path -LiteralPath (Join-Path $GameDir 'Standard_Procedures.pck'))) {
    Stop-U ('找不到游戏目录：' + $GameDir + "`n请确认路径里包含 Standard_Procedures.pck；也可直接双击「一键安装.bat」手动安装。")
}

$instVer = ''
$pckPath = Join-Path $GameDir 'Standard_Procedures.pck'
try {
    . (Join-Path $Root '_tools\common.ps1')
    $pckInfo = Read-PckInfo $pckPath
    $ve = Find-Entry $pckInfo $script:VersionEntry
    if ($ve -ne $null) {
        $instVer = ([Text.Encoding]::UTF8.GetString((Get-EntryBytes $pckPath $pckInfo $ve))).Trim()
    }
} catch { $instVer = '' }

$latestVer = Get-LocalVersion
Write-Host ''
Write-Host ('游戏目录：' + $GameDir)
if ($instVer) { Write-Host ('游戏内已安装版本：v' + $instVer) } else { Write-Host '游戏内当前未安装本模组（或为早期无版本标记的旧版）。' }
if ($instVer -and $instVer -eq $latestVer) {
    Write-Host ('游戏里已是最新版本 v' + $instVer + '，无需更新。') -ForegroundColor Green
    Remove-Tmp
    exit 0
}
$act = '安装'
if ($instVer) { $act = '覆盖安装 / 更新' }
if ($env:SPGX_UPDATE_YES -ne '1') {
    $ans2 = Read-Host ('是否' + $act + ' SP枪械扩展 v' + $latestVer + ' 到游戏？（输入 Y 开始，其他取消）')
    if ($ans2 -notmatch '^[Yy]') { Write-Host '已取消安装（安装文件已就绪，可随时双击「一键安装.bat」）。'; Remove-Tmp; exit 0 }
}
if (Get-Process -Name 'Standard_Procedures' -ErrorAction SilentlyContinue) {
    Write-Host '检测到游戏正在运行，请先关闭 Standard Procedures 游戏。' -ForegroundColor Yellow
    Read-Host '关闭后按回车继续（或直接关闭本窗口取消）' | Out-Null
    if (Get-Process -Name 'Standard_Procedures' -ErrorAction SilentlyContinue) {
        Stop-U '游戏仍在运行，已取消。请关闭游戏后再运行本脚本。'
    }
}
Write-Host ''
Write-Host ('正在' + $act + ' SP枪械扩展 v' + $latestVer + ' ...')
$ins = Join-Path $Root '_tools\install.ps1'
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $ins $GameDir -SkipUpdateCheck
$rc = $LASTEXITCODE
if ($rc -ne 0) { Stop-U ('安装脚本执行失败（退出码 ' + $rc + '），请查看上方提示，或双击「一键还原.bat」后再运行「一键安装.bat」。') }
$afterVer = ''
try {
    $pckInfo = Read-PckInfo $pckPath
    $ve = Find-Entry $pckInfo $script:VersionEntry
    if ($ve -ne $null) { $afterVer = ([Text.Encoding]::UTF8.GetString((Get-EntryBytes $pckPath $pckInfo $ve))).Trim() }
} catch { $afterVer = '' }
if ($afterVer -ne $latestVer) {
    Stop-U ('安装后校验不一致（游戏内版本 v' + $afterVer + '，应为 v' + $latestVer + '），请重新运行或双击「一键还原.bat」恢复后重试。')
}
Write-Host ''
Write-Host ('更新完成！SP枪械扩展 v' + $latestVer + ' 已安装到游戏。') -ForegroundColor Green
Write-Host ('提示：联机时请确认队友使用同一版本（v' + $latestVer + '）。')
Remove-Tmp
exit 0
