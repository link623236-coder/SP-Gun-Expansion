# 一键安装：把 SP枪械扩展 模组（HK PSG-1 / SVD 1P78 / PKM / KS-23 四把新武器）写入游戏 pck（差量补丁，不替换原版任何武器）
. "$PSScriptRoot\common.ps1"

$root    = Split-Path -Parent $PSScriptRoot
$payload = Join-Path $root 'payload'
$hint    = $null
foreach ($a in $args) { $s0 = [string]$a; if ($s0 -and -not $s0.StartsWith('-')) { $hint = $s0; break } }

Write-Host ''
Write-Host "========= SP枪械扩展 v$($script:ModVersion) · 一键安装 =========" -ForegroundColor White
Write-Host ''

# 0. GitHub 热更新检测（可用 -SkipUpdateCheck 跳过）：依次尝试多个镜像读取仓库 version.json，若线上版本更新则自动下载并替换本地安装文件
if ($false -and -not ($args -contains '-SkipUpdateCheck')) {
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $wcU = New-Object System.Net.WebClient
        $wcU.Encoding = [System.Text.Encoding]::UTF8
        $wcU.Headers.Add('User-Agent', 'SP-Gun-Extension-Installer')
        $uj = $null
        $verUrls = @(
            'https://api.github.com/repos/link623236-coder/SP-Gun-Expansion/contents/version.json',
            'https://fastly.jsdelivr.net/gh/link623236-coder/SP-Gun-Expansion@main/version.json',
            'https://gcore.jsdelivr.net/gh/link623236-coder/SP-Gun-Expansion@main/version.json',
            'https://raw.githubusercontent.com/link623236-coder/SP-Gun-Expansion/main/version.json'
        )
        foreach ($verUrl in $verUrls) {
            try {
                $txt = $wcU.DownloadString($verUrl)
                if ($verUrl -like '*api.github.com*') {
                    $bj = $txt | ConvertFrom-Json
                    $txt = [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String(([string]$bj.content -replace '\s', '')))
                }
                $uj = $txt | ConvertFrom-Json
                if ([string]$uj.version -ne '') { break }
                $uj = $null
            } catch { $uj = $null }
        }
        if ($uj -ne $null) {
            $latest = [string]$uj.version
            $hasNewer = $false
            if ($latest -ne '' -and $latest -ne $script:ModVersion) {
                $va = @($script:ModVersion.Split('.')); $vb = @($latest.Split('.'))
                for ($i = 0; $i -lt [Math]::Max($va.Count, $vb.Count); $i++) {
                    $x = if ($i -lt $va.Count) { [int]$va[$i] } else { 0 }
                    $y = if ($i -lt $vb.Count) { [int]$vb[$i] } else { 0 }
                    if ($y -gt $x) { $hasNewer = $true; break }
                    if ($y -lt $x) { break }
                }
            }
            if ($hasNewer -and [string]$uj.asset_url -ne '') {
                Write-Step "GitHub 检测到新版本 v$latest（当前 v$($script:ModVersion)），正在自动热更新安装文件 ..."
                $uzip = Join-Path $env:TEMP ("SPGunExpansion_v" + $latest + ".zip")
                $wcU.DownloadFile([string]$uj.asset_url, $uzip)
                Expand-Archive -LiteralPath $uzip -DestinationPath $root -Force
                try { [System.IO.File]::Delete($uzip) } catch { }
                Write-Ok "安装文件已热更新到 v$latest，正在用新版本继续安装 ..."
                $fwd = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath)
                if ($hint) { $fwd += $hint }
                $fwd += '-SkipUpdateCheck'
                & powershell @fwd
                exit $LASTEXITCODE
            }
        }
    } catch { }
}

# 1. 校验安装包内的 payload 文件
Write-Step '校验安装包文件 ...'
foreach ($k in ($script:PayloadMd5.Keys | Sort-Object)) {
    $fp = [System.IO.Path]::Combine($payload, ($k -replace '/', '\'))
    if (-not [System.IO.File]::Exists($fp)) {
        Write-Err "安装包缺少文件：$fp"
        Write-Err '请确认 一键安装.bat 与 payload、_tools 文件夹放在一起，不要把脚本单独移动。'
        exit 1
    }
    $h = Get-Md5 $fp
    if ($h -ne $script:PayloadMd5[$k]) {
        Write-Err "payload 校验失败：$k（MD5=$h，应为 $($script:PayloadMd5[$k])）"
        exit 1
    }
}
Write-Ok "安装包 payload 校验通过（$($script:PayloadMd5.Count) 个模组文件）"

# 2. 找游戏目录
Write-Step '定位游戏目录 ...'
$game = Resolve-GameDirInteractive $hint
if (-not $game) { Write-Err '找不到游戏目录，安装取消。'; exit 1 }

if (Test-GameRunning) {
    Write-Err '检测到 Standard Procedures 正在运行，请先完全退出游戏再安装。'
    exit 1
}

$dstPck = Join-Path $game $script:GamePck
try {
    $info = Read-PckInfo $dstPck
} catch {
    Write-Err "无法解析游戏 pck：$($_.Exception.Message)"
    exit 1
}

# 3. 版本检测 + 已安装判断：读取已安装模组的版本标记（mods/sp_gun_ext/version.txt，v0.1.1 起随包写入 pck）
$installedVer = ''
$ve = Find-Entry $info $script:VersionEntry
if ($ve -ne $null) {
    try { $installedVer = ([System.Text.Encoding]::UTF8.GetString((Get-EntryBytes $dstPck $info $ve))).Trim() } catch { $installedVer = '' }
}
if (Test-ModInstalled $dstPck $info) {
    Write-Ok "游戏里已经是当前安装包版本 v$($script:ModVersion)（文件校验一致），无需重复安装。"
    Write-Host ''
    Write-Host '完成：无需改动。' -ForegroundColor Green
    exit 0
}
if (Test-HasModEntries $info) {
    if ($installedVer -ne '') {
        Write-Step "检测到已安装模组 v$installedVer，当前安装包 v$($script:ModVersion)：覆盖安装 / 升级 ..."
    } else {
        Write-Step '检测到已安装旧版模组（无版本标记，v0.1.0 及更早），当前安装包 v' + $script:ModVersion + '：覆盖安装 / 升级 ...'
    }
} else {
    Write-Ok "当前安装包版本：v$($script:ModVersion)"
}

# 4. 基础环境检查：只要是完整的 Standard Procedures pck 即可（原版 vanilla 与 SPMod 均支持）
$pbEntry = Find-Entry $info 'project.binary'
if ($pbEntry -eq $null) {
    Write-Err '当前游戏 pck 里找不到 project.binary，看起来不是完整的 Standard Procedures 游戏包（原版 / SPMod 均可），为安全起见安装取消。'
    exit 1
}

# 5. 还原侧车（记录“安装本模组前”的状态）。
#    - 当前 pck 没有任何模组条目：直接以当前 pck 为还原点；
#    - 当前 pck 已装过单个模组（如之前单独装过 PSG-1 / PKM / 1P78）且没有整合侧车：自动沿用它的还原侧车，
#      这样一键还原仍然能回到干净底座（而不是只回到单模组状态）。
$sidecar = Join-Path $game $script:SidecarName
$hasModEntries = Test-HasModEntries $info
$sc = $null
if ([System.IO.File]::Exists($sidecar)) {
    try { $sc = Read-Sidecar $sidecar } catch { $sc = $null }
}
$curMd5 = Get-Md5 $dstPck
$scValid = $false
if ($sc -ne $null) {
    if (-not $hasModEntries) {
        if ([string]$sc.OrigMd5 -eq $curMd5) { $scValid = $true }
    } elseif (Test-PckBaseMatchesSidecar $dstPck $sc) {
        $scValid = $true
    }
}
if ($hasModEntries) {
    if ($scValid) {
        Write-Ok '沿用现有还原备份（当前 pck 基于该备份对应的底座，一键还原可回到安装模组前的状态）'
    } else {
        # 旧侧车可能不止一个能对上当前 pck：链式安装过多个单模组时，后装模组的侧车记录的“原 pck”其实是前面模组的
        # 补丁态。必须选“最早的那份底座”（OrigDirOff 最小），一键还原才能回到干净底座而不是中间的半成品状态。
        $bestSc = $null; $bestName = $null
        foreach ($ln in $script:LegacySidecars) {
            $lp = Join-Path $game $ln
            if (-not [System.IO.File]::Exists($lp)) { continue }
            try {
                $lsc = Read-Sidecar $lp
                if (Test-PckBaseMatchesSidecar $dstPck $lsc) {
                    if ($bestSc -eq $null -or [int64]$lsc.OrigDirOff -lt [int64]$bestSc.OrigDirOff) {
                        $bestSc = $lsc; $bestName = $ln
                    }
                }
            } catch { }
        }
        if ($bestSc -ne $null) {
            Write-Step '检测到之前安装过的旧版 / 单武器版，沿用其还原备份作为本模组的还原点 ...'
            Write-SidecarFromSc $sidecar $bestSc
            $sc = $bestSc; $scValid = $true
            Write-Ok "已沿用 $bestName 的备份信息 → $($script:SidecarName)"
        } else {
            Write-Warn2 '游戏里已存在模组条目但没有匹配的还原备份，将按当前 pck 记录还原点（一键还原会回到当前状态）。'
            Write-Step '记录还原用备份信息（约 1.2 MB，存于游戏目录）...'
            Write-Sidecar $sidecar $info $curMd5
            Write-Ok "已保存：$($script:SidecarName)"
        }
    }
} else {
    if (-not $scValid) {
        Write-Step '记录还原用备份信息（约 1.2 MB，存于游戏目录）...'
        Write-Sidecar $sidecar $info $curMd5
        Write-Ok "已保存：$($script:SidecarName)"
    } else {
        Write-Ok '沿用现有还原备份'
    }
}

# 6. 以当前游戏 pck 的 project.binary 为底，追加四个 autoload（原版 / SPMod 各自的配置原样保留）
Write-Step '生成补丁版 pck（在当前 pck 末尾追加约 1 MB 模组数据，约 2~5 秒）...'
$override = @{}
try {
    $pbOrig = Get-EntryBytes $dstPck $info $pbEntry
    $pbNew = $pbOrig
    foreach ($al in $script:Autoloads) {
        $pbNew = Get-PatchedProjectBinary $pbNew $al.Key $al.Val
    }
    $override['project.binary'] = $pbNew
} catch {
    Write-Err "处理 project.binary 失败：$($_.Exception.Message)"
    exit 1
}
$tmpPck = "$dstPck.sppall_new"
if ([System.IO.File]::Exists($tmpPck)) { [System.IO.File]::Delete($tmpPck) }
try {
    $res = Build-PatchedPck $dstPck $tmpPck $payload $info $override
    $null = Test-PatchedPck $tmpPck $info ([int64]$res.DirOff)
} catch {
    Write-Err "生成/校验失败：$($_.Exception.Message)"
    if ([System.IO.File]::Exists($tmpPck)) { [System.IO.File]::Delete($tmpPck) }
    exit 1
}
$newMd5 = Get-Md5 $tmpPck
Write-Ok "补丁版 pck 生成并自检通过（$([math]::Round((Get-Item -LiteralPath $tmpPck).Length / 1MB, 1)) MB，MD5=$newMd5）"

# 7. 替换游戏 pck
Write-Step '替换游戏 pck ...'
try {
    [System.IO.File]::Delete($dstPck)
    [System.IO.File]::Move($tmpPck, $dstPck)
} catch {
    Write-Err "写入失败：$($_.Exception.Message)"
    Write-Err '请右键 一键安装.bat 选择“以管理员身份运行”后再试一次。'
    exit 1
}
$finMd5 = Get-Md5 $dstPck
if ($finMd5 -ne $newMd5) {
    Write-Err "安装后校验不一致（MD5=$finMd5）。请运行 一键还原.bat 恢复后重试。"
    exit 1
}
Write-Ok "游戏 pck 已更新（MD5=$finMd5）"

# 8. 旧的单模组还原侧车已并入整合侧车，清理掉避免混淆
foreach ($ln in $script:LegacySidecars) {
    $lp = Join-Path $game $ln
    if ([System.IO.File]::Exists($lp)) { try { [System.IO.File]::Delete($lp) } catch { } }
}

Write-Host ''
Write-Host "安装完成！SP枪械扩展 v$($script:ModVersion) 已安装（四把新武器）：" -ForegroundColor Green
Write-Host '  · 游戏目录：' $game
Write-Host '  · [HK PSG-1] 独立新武器 psg1（枪重 8.0kg、后坐力 2.2、固定 3.5× 镜 + Mil-Dot 分划）—— 匪方 800P 档 = HK PSG-1 / PKM / RPD 各约 1/3'
Write-Host '  · [SVD 1P78] 独立新武器 svds_1p78（1P78-1 瞄具，原版 SVD 不动）—— 警方 800P 档的 SVD 卡片上方 ◀ ▶ 切换 标准 SVD（800P）/ 1P78 瞄具版（1000P）'
Write-Host '  · [PKM]     独立新武器 pkm + 弹链盒 magazine_pkm（原版 RPD 不动）—— 警匪双方刷新：人质 800P 档警方由模组掷骰约 1/3 换成 PKM（其余保留原版 SVD / Groza，游戏 1.0.7 另有原版 RPK），匪方 = HK PSG-1 / PKM / RPD 各约 1/3；单发伤害 ×1.45、全枪重 7.5kg、售价 1000P'
Write-Host '  · [KS-23]   霰弹枪模组 v1.8.0：人质 400P 档约 1/3 出 KS-23（其余保留原版 400P 套装）；免费卡 / 竞技场每次刷新每种模组武器最多 1 张（原版卡必出）；低致命弹仅晕眩不致死；闪光弹正前方 135° 致盲 5s（戴防毒面具 2s）；商店卡片缩小 / 预设面板上移'
Write-Host '  · 想还原：双击同文件夹里的 一键还原.bat（秒还原到安装 SP枪械扩展 之前的状态）'
Write-Host '  · [SPMod 联动] 检测到 SPMod v0.6.5+ 时本模组作为可选模组 gun_ext 注册并默认休眠，由房主在人质模式等待室「启用枪械扩展」开关控制；未安装 SPMod 时独立运行（与旧版一致）'
Write-Host '  · 注意：Steam 验证游戏文件完整性 / 更新或重装 SPMod 后需重新运行本安装'
exit 0
