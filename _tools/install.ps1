# 一键安装：把 HK PSG-1 + SVD 1P78 + PKM 三个模组整合写入游戏 pck（差量补丁，不替换原版任何武器）
. "$PSScriptRoot\common.ps1"

$root    = Split-Path -Parent $PSScriptRoot
$payload = Join-Path $root 'payload'
$hint    = if ($args.Count -ge 1) { [string]$args[0] } else { $null }

Write-Host ''
Write-Host '========= HK PSG-1 + SVD 1P78 + PKM 整合模组 · 一键安装 =========' -ForegroundColor White
Write-Host ''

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

# 3. 已安装则直接结束
if (Test-ModInstalled $dstPck $info) {
    Write-Ok '游戏里已经是整合模组版本（文件校验一致），无需重复安装。'
    Write-Host ''
    Write-Host '完成：无需改动。' -ForegroundColor Green
    exit 0
}

# 4. 基础环境检查：只要是完整的 Standard Procedures pck 即可（原版 vanilla 与 SPMod 均支持）
$pbEntry = Find-Entry $info 'project.binary'
if ($pbEntry -eq $null) {
    Write-Err '当前游戏 pck 里找不到 project.binary，看起来不是完整的 Standard Procedures 游戏包（原版 / SPMod 均可），为安全起见安装取消。'
    exit 1
}

# 5. 还原侧车（记录“安装整合模组前”的状态）。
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
            Write-Step '检测到之前单独安装过的模组，沿用其还原备份作为整合模组的还原点 ...'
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

# 6. 以当前游戏 pck 的 project.binary 为底，追加三个 autoload（原版 / SPMod 各自的配置原样保留）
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
Write-Host '安装完成！三个模组已整合安装：' -ForegroundColor Green
Write-Host '  · 游戏目录：' $game
Write-Host '  · [HK PSG-1] 独立新武器 psg1（枪重 8.0kg、后坐力 2.2、固定 3.5× 镜 + Mil-Dot 分划）—— 匪方 800P 档约 1/3 概率刷成「冷枪手」套装'
Write-Host '  · [SVD 1P78] 独立新武器 svds_1p78（1P78-1 瞄具，原版 SVD 不动）—— 警方购买界面「狙击手」卡片上方 ◀ ▶ 切换 标准 SVD / 1P78 瞄具版'
Write-Host '  · [PKM]     独立新武器 pkm + 弹链盒 magazine_pkm（原版 RPD 不动）—— 警方 800P 档约 1/3 概率刷成「机枪手」套装'
Write-Host '  · 想还原：双击同文件夹里的 一键还原.bat（秒还原到安装整合模组之前的状态）'
Write-Host '  · 注意：Steam 验证游戏文件完整性 / 更新或重装 SPMod 后需重新运行本安装'
exit 0
