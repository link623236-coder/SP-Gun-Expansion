# 一键还原：把游戏 pck 恢复成安装整合模组（HK PSG-1 + SVD 1P78 + PKM）之前的状态
. "$PSScriptRoot\common.ps1"

$root    = Split-Path -Parent $PSScriptRoot
$payload = Join-Path $root 'payload'
$hint    = if ($args.Count -ge 1) { [string]$args[0] } else { $null }

Write-Host ''
Write-Host '========= HK PSG-1 + SVD 1P78 + PKM 整合模组 · 一键还原 =========' -ForegroundColor White
Write-Host ''

Write-Step '定位游戏目录 ...'
$game = Resolve-GameDirInteractive $hint
if (-not $game) { Write-Err '找不到游戏目录，还原取消。'; exit 1 }

if (Test-GameRunning) {
    Write-Err '检测到 Standard Procedures 正在运行，请先完全退出游戏再还原。'
    exit 1
}

$dstPck = Join-Path $game $script:GamePck
try {
    $info = Read-PckInfo $dstPck
} catch {
    Write-Err "无法解析游戏 pck：$($_.Exception.Message)"
    exit 1
}

# 当前是否含本整合模组的条目
if (-not (Test-HasModEntries $info)) {
    Write-Ok '游戏 pck 里没有整合模组的条目，已经是未安装状态，无需还原。'
    Write-Host ''
    Write-Host '完成：无需改动。' -ForegroundColor Green
    exit 0
}

$sidecar = Join-Path $game $script:SidecarName

# 优先用安装时记录的还原侧车（精确恢复安装前的 pck 头/目录/大小）
if ([System.IO.File]::Exists($sidecar)) {
    Write-Step '用安装时保存的备份信息恢复原 pck ...'
    try {
        $sc = Read-Sidecar $sidecar
        Restore-PckWith $dstPck $sc.Header ([int64]$sc.OrigDirOff) $sc.DirBlob ([int64]$sc.OrigSize) $sc.OrigMd5
    } catch {
        Write-Err "还原失败：$($_.Exception.Message)"
        Write-Err '请右键 一键还原.bat 选择“以管理员身份运行”后再试一次。'
        exit 1
    }
    [System.IO.File]::Delete($sidecar)
    $tmp = "$dstPck.sppall_new"
    if ([System.IO.File]::Exists($tmp)) { [System.IO.File]::Delete($tmp) }
    foreach ($ln in $script:LegacySidecars) {
        $lp = Join-Path $game $ln
        if ([System.IO.File]::Exists($lp)) { try { [System.IO.File]::Delete($lp) } catch { } }
    }
    Write-Ok "游戏 pck 已恢复（MD5=$(Get-Md5 $dstPck)）"
    Write-Host ''
    Write-Host '还原完成！' -ForegroundColor Green
    Write-Host '  · 游戏目录：' $game
    Write-Host '  · 已回到安装整合模组之前的状态（原版 / SPMod 及其它内容均原样保留），HK PSG-1 / SVD 1P78 / PKM 的物品、图标、分划板与脚本全部移除'
    Write-Host '  · 提示：如果之后又安装了其它模组，还原会回到安装整合模组之前的状态；多个模组请按安装的逆序还原'
    exit 0
}

# 没有整合侧车时：若之前只单独安装过单模组（旧侧车可校验对上当前 pck），也可一键还原回其底座。
# 多个旧侧车都能对上时选 OrigDirOff 最小的（最早、最干净的底座）。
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
    Write-Step "检测到之前单独安装过的模组（$bestName），用其还原备份恢复原 pck ..."
    try {
        Restore-PckWith $dstPck $bestSc.Header ([int64]$bestSc.OrigDirOff) $bestSc.DirBlob ([int64]$bestSc.OrigSize) $bestSc.OrigMd5
    } catch {
        Write-Err "还原失败：$($_.Exception.Message)"
        Write-Err '请右键 一键还原.bat 选择“以管理员身份运行”后再试一次。'
        exit 1
    }
    $tmp = "$dstPck.sppall_new"
    if ([System.IO.File]::Exists($tmp)) { [System.IO.File]::Delete($tmp) }
    foreach ($ln in $script:LegacySidecars) {
        $lp = Join-Path $game $ln
        if ([System.IO.File]::Exists($lp)) { try { [System.IO.File]::Delete($lp) } catch { } }
    }
    Write-Ok "游戏 pck 已恢复（MD5=$(Get-Md5 $dstPck)）"
    Write-Host ''
    Write-Host '还原完成！' -ForegroundColor Green
    Write-Host '  · 游戏目录：' $game
    Write-Host '  · 已回到安装模组之前的状态（原版 / SPMod 及其它内容均原样保留），HK PSG-1 / SVD 1P78 / PKM 的物品、图标、分划板与脚本全部移除'
    exit 0
}

Write-Err "找不到还原所需的备份文件（游戏目录里的 $($script:SidecarName)），无法自动还原。"
Write-Err '如遇此情况请在 Steam 中“验证游戏文件完整性”或重装 SPMod 恢复。'
exit 1
