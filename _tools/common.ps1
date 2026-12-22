# 通用函数：供 install.ps1 / restore.ps1 点引用（. "$PSScriptRoot\common.ps1"）
$ErrorActionPreference = 'Stop'

$script:ModPrefixes  = @('mods/sp_svd_1p78/', 'mods/sp_pkm/', 'mods/sp_psg1/', 'mods/sp_ks23/')
$script:Autoloads    = @(
    @{ Key = 'autoload/SpSvd1p78'; Val = '*res://mods/sp_svd_1p78/attach.gd' },
    @{ Key = 'autoload/SpPkm'; Val = '*res://mods/sp_pkm/attach.gd' },
    @{ Key = 'autoload/SpPsg1'; Val = '*res://mods/sp_psg1/attach.gd' },
    @{ Key = 'autoload/SpKs23'; Val = '*res://mods/sp_ks23/attach.gd' }
)
$script:LegacySidecars = @(
    'Standard_Procedures.pck.sppsg1_restore.bin',
    'Standard_Procedures.pck.sppkm_restore.bin',
    'Standard_Procedures.pck.sp1p78_restore.bin'
)
$script:ReplaceOrder = @(
    'project.binary'
)
$script:AddOrder     = @(
    '.godot/imported/icon_ks23_0.png-f626f4c35a5f721d37535fa832001033.ctex',
    '.godot/imported/icon_ks23_1.png-50195fe3210f0eec42cec260d25c60a4.ctex',
    '.godot/imported/icon_ks23_2.png-feb7882dead7b4822a2d1246e756a64b.ctex',
    '.godot/imported/icon_magazine_ks23_0.png-135bf60620ff93558dece0c9219b8fbf.ctex',
    '.godot/imported/icon_magazine_ks23_1.png-ecda52ddff8cd987f198a9fd21aeb017.ctex',
    '.godot/imported/icon_magazine_ks23_2.png-7f2972a5ad3b7a28f58e13f53ab2b487.ctex',
    '.godot/imported/icon_magazine_ks23_flash_0.png-553a1e4792defda40c0c4e00a6c50107.ctex',
    '.godot/imported/icon_magazine_ks23_flash_1.png-f77c2ce7c879a4faf24b66cf5e754980.ctex',
    '.godot/imported/icon_magazine_ks23_flash_2.png-85ba309813821909514777bdbd37e967.ctex',
    '.godot/imported/icon_magazine_ks23_gray_0.png-277fd8647186adeedaf76649f75360ff.ctex',
    '.godot/imported/icon_magazine_ks23_gray_1.png-999647c11913b506db9609e481cf3cb1.ctex',
    '.godot/imported/icon_magazine_ks23_gray_2.png-0041206bd8726698d42d88ef9c3a1fa1.ctex',
    '.godot/imported/icon_magazine_pkm_0.png-bf6cfdef9a7cdb08f1cb6a9bc38a9e9f.ctex',
    '.godot/imported/icon_magazine_pkm_1.png-d71efd35d5e2ae61efd43d20c348739f.ctex',
    '.godot/imported/icon_magazine_pkm_2.png-9a9464d0d64e5ad7abae8ebcfd3b8398.ctex',
    '.godot/imported/icon_magazine_psg1_0.png-e980685cad6ebdc2b3530068ba08538d.ctex',
    '.godot/imported/icon_magazine_psg1_1.png-97852a0ae8089fab2e090109aae1dba4.ctex',
    '.godot/imported/icon_magazine_psg1_2.png-dd6f8e7a03c8f0cb61d88fafb6a8e634.ctex',
    '.godot/imported/icon_pkm_0.png-affa7a67c8354b6d833e2abce7f34d7b.ctex',
    '.godot/imported/icon_pkm_1.png-0c84823486919437bc9d8ef193cbb3f7.ctex',
    '.godot/imported/icon_pkm_2.png-1291262f24027ccae45a2c26d6101b1f.ctex',
    '.godot/imported/icon_psg1_0.png-afdb0d48dfbfa1461659071215d7467c.ctex',
    '.godot/imported/icon_psg1_1.png-f9d35b12a271835ad8f58619ceba73f6.ctex',
    '.godot/imported/icon_psg1_2.png-8b11e914066c4a8703317c84344d27aa.ctex',
    '.godot/imported/icon_svds_1p78_0.png-6fa254092229fc6dd0d14d5a90d36725.ctex',
    '.godot/imported/icon_svds_1p78_1.png-a452423262ceedba820f01bc1d52afec.ctex',
    '.godot/imported/icon_svds_1p78_2.png-4aa3acac325add9bda1aabbc63edf6bb.ctex',
    'assets/textures/item/inventory_icons/icon_ks23_0.png.import',
    'assets/textures/item/inventory_icons/icon_ks23_1.png.import',
    'assets/textures/item/inventory_icons/icon_ks23_2.png.import',
    'assets/textures/item/inventory_icons/icon_magazine_ks23_0.png.import',
    'assets/textures/item/inventory_icons/icon_magazine_ks23_1.png.import',
    'assets/textures/item/inventory_icons/icon_magazine_ks23_2.png.import',
    'assets/textures/item/inventory_icons/icon_magazine_ks23_flash_0.png.import',
    'assets/textures/item/inventory_icons/icon_magazine_ks23_flash_1.png.import',
    'assets/textures/item/inventory_icons/icon_magazine_ks23_flash_2.png.import',
    'assets/textures/item/inventory_icons/icon_magazine_ks23_gray_0.png.import',
    'assets/textures/item/inventory_icons/icon_magazine_ks23_gray_1.png.import',
    'assets/textures/item/inventory_icons/icon_magazine_ks23_gray_2.png.import',
    'assets/textures/item/inventory_icons/icon_magazine_pkm_0.png.import',
    'assets/textures/item/inventory_icons/icon_magazine_pkm_1.png.import',
    'assets/textures/item/inventory_icons/icon_magazine_pkm_2.png.import',
    'assets/textures/item/inventory_icons/icon_magazine_psg1_0.png.import',
    'assets/textures/item/inventory_icons/icon_magazine_psg1_1.png.import',
    'assets/textures/item/inventory_icons/icon_magazine_psg1_2.png.import',
    'assets/textures/item/inventory_icons/icon_pkm_0.png.import',
    'assets/textures/item/inventory_icons/icon_pkm_1.png.import',
    'assets/textures/item/inventory_icons/icon_pkm_2.png.import',
    'assets/textures/item/inventory_icons/icon_psg1_0.png.import',
    'assets/textures/item/inventory_icons/icon_psg1_1.png.import',
    'assets/textures/item/inventory_icons/icon_psg1_2.png.import',
    'assets/textures/item/inventory_icons/icon_svds_1p78_0.png.import',
    'assets/textures/item/inventory_icons/icon_svds_1p78_1.png.import',
    'assets/textures/item/inventory_icons/icon_svds_1p78_2.png.import',
    'mods/sp_gun_ext/version.txt',
    'mods/sp_ks23/attach.gd',
    'mods/sp_ks23/ks23.glb',
    'mods/sp_ks23/ks23_bullet.gd',
    'mods/sp_ks23/ks23_label.png',
    'mods/sp_ks23/ks23_label_flash.png',
    'mods/sp_ks23/ks23_label_gray.png',
    'mods/sp_ks23/ks23_weapon.gd',
    'mods/sp_ks23/shell23.glb',
    'mods/sp_ks23/shell23_flash.glb',
    'mods/sp_ks23/shell23_gray.glb',
    'mods/sp_ks23/version.txt',
    'mods/sp_pkm/attach.gd',
    'mods/sp_pkm/pkm.glb',
    'mods/sp_pkm/pkm_belt.glb',
    'mods/sp_pkm/pkm_cover.glb',
    'mods/sp_pkm/pkm_handle.glb',
    'mods/sp_pkm/pkm_mag.glb',
    'mods/sp_pkm/pkm_weapon.gd',
    'mods/sp_pkm/snd/pkm_shoot_01.ogg',
    'mods/sp_pkm/snd/pkm_shoot_02.ogg',
    'mods/sp_pkm/snd/pkm_shoot_03.ogg',
    'mods/sp_pkm/snd/pkm_shoot_04.ogg',
    'mods/sp_pkm/snd/pkm_shoot_05.ogg',
    'mods/sp_pkm/snd/pkm_shoot_06.ogg',
    'mods/sp_psg1/attach.gd',
    'mods/sp_psg1/psg1_bolt.glb',
    'mods/sp_psg1/psg1_gun.glb',
    'mods/sp_psg1/psg1_mag.glb',
    'mods/sp_psg1/psg1_reticle.png',
    'mods/sp_psg1/psg1_weapon.gd',
    'mods/sp_svd_1p78/1p78-1_dovetail_mount.glb',
    'mods/sp_svd_1p78/1p78-1_eyecup.glb',
    'mods/sp_svd_1p78/1p78-1_reticle.png',
    'mods/sp_svd_1p78/1p78-1_scope.glb',
    'mods/sp_svd_1p78/attach.gd'
)
$script:PayloadMd5 = @{
    '.godot/imported/icon_ks23_0.png-f626f4c35a5f721d37535fa832001033.ctex' = 'FBACF79968419C2A84D55D2B735A69BF'
    '.godot/imported/icon_ks23_1.png-50195fe3210f0eec42cec260d25c60a4.ctex' = 'F3A8D7C8A38996C25EE017BFBA8EDA45'
    '.godot/imported/icon_ks23_2.png-feb7882dead7b4822a2d1246e756a64b.ctex' = '37757130E30877EB2A4ADDE6A5829D97'
    '.godot/imported/icon_magazine_ks23_0.png-135bf60620ff93558dece0c9219b8fbf.ctex' = '73E02F0ACE03551040CC6FAFFADBCC19'
    '.godot/imported/icon_magazine_ks23_1.png-ecda52ddff8cd987f198a9fd21aeb017.ctex' = '32F4AB81FC956402848580DBB9C6C16F'
    '.godot/imported/icon_magazine_ks23_2.png-7f2972a5ad3b7a28f58e13f53ab2b487.ctex' = 'E9D1FEFC7E38DE4A66D886B8CB42801A'
    '.godot/imported/icon_magazine_ks23_flash_0.png-553a1e4792defda40c0c4e00a6c50107.ctex' = '73E02F0ACE03551040CC6FAFFADBCC19'
    '.godot/imported/icon_magazine_ks23_flash_1.png-f77c2ce7c879a4faf24b66cf5e754980.ctex' = '32F4AB81FC956402848580DBB9C6C16F'
    '.godot/imported/icon_magazine_ks23_flash_2.png-85ba309813821909514777bdbd37e967.ctex' = 'E9D1FEFC7E38DE4A66D886B8CB42801A'
    '.godot/imported/icon_magazine_ks23_gray_0.png-277fd8647186adeedaf76649f75360ff.ctex' = '73E02F0ACE03551040CC6FAFFADBCC19'
    '.godot/imported/icon_magazine_ks23_gray_1.png-999647c11913b506db9609e481cf3cb1.ctex' = '32F4AB81FC956402848580DBB9C6C16F'
    '.godot/imported/icon_magazine_ks23_gray_2.png-0041206bd8726698d42d88ef9c3a1fa1.ctex' = 'E9D1FEFC7E38DE4A66D886B8CB42801A'
    '.godot/imported/icon_magazine_pkm_0.png-bf6cfdef9a7cdb08f1cb6a9bc38a9e9f.ctex' = 'C53D4732487627581637C58F57618680'
    '.godot/imported/icon_magazine_pkm_1.png-d71efd35d5e2ae61efd43d20c348739f.ctex' = '703E880F5831AD78EB70C5FE124A3421'
    '.godot/imported/icon_magazine_pkm_2.png-9a9464d0d64e5ad7abae8ebcfd3b8398.ctex' = 'D1E1D55AB9764C724F777F009C03EBC3'
    '.godot/imported/icon_magazine_psg1_0.png-e980685cad6ebdc2b3530068ba08538d.ctex' = '13A0C46A931C91DD9150B5491BE88256'
    '.godot/imported/icon_magazine_psg1_1.png-97852a0ae8089fab2e090109aae1dba4.ctex' = 'AC2DA3D0BB81FDE7B65A77B3EC9970DB'
    '.godot/imported/icon_magazine_psg1_2.png-dd6f8e7a03c8f0cb61d88fafb6a8e634.ctex' = 'B7D81DE3AB41764A0C09AE9A4E7D477D'
    '.godot/imported/icon_pkm_0.png-affa7a67c8354b6d833e2abce7f34d7b.ctex' = '129770E8EBE76337692672788BD677BE'
    '.godot/imported/icon_pkm_1.png-0c84823486919437bc9d8ef193cbb3f7.ctex' = 'C33B92B5E2C84B7104085C9660776F1B'
    '.godot/imported/icon_pkm_2.png-1291262f24027ccae45a2c26d6101b1f.ctex' = '9CBD9D1A4D5CA358827F20DA28F77A90'
    '.godot/imported/icon_psg1_0.png-afdb0d48dfbfa1461659071215d7467c.ctex' = '10C6B0C80304CD0E511B919153C87DD0'
    '.godot/imported/icon_psg1_1.png-f9d35b12a271835ad8f58619ceba73f6.ctex' = 'F25A775F87F2137DCBB9ECAB1710AC08'
    '.godot/imported/icon_psg1_2.png-8b11e914066c4a8703317c84344d27aa.ctex' = 'DBE3C2FD94CB3C0022AF6678B90BDA82'
    '.godot/imported/icon_svds_1p78_0.png-6fa254092229fc6dd0d14d5a90d36725.ctex' = '7C00F65EA523EF08E9A771FD7FD14E25'
    '.godot/imported/icon_svds_1p78_1.png-a452423262ceedba820f01bc1d52afec.ctex' = '7C00F65EA523EF08E9A771FD7FD14E25'
    '.godot/imported/icon_svds_1p78_2.png-4aa3acac325add9bda1aabbc63edf6bb.ctex' = '7C00F65EA523EF08E9A771FD7FD14E25'
    'assets/textures/item/inventory_icons/icon_ks23_0.png.import' = '07907F2CCD1245C6E885CCE99D39F923'
    'assets/textures/item/inventory_icons/icon_ks23_1.png.import' = '354885859B5279A6B0D77576352E1C64'
    'assets/textures/item/inventory_icons/icon_ks23_2.png.import' = 'B86B17AF7CA3968998FE5058A7A3B717'
    'assets/textures/item/inventory_icons/icon_magazine_ks23_0.png.import' = '12BB5A501C997EB10CF18821F7D6CD1E'
    'assets/textures/item/inventory_icons/icon_magazine_ks23_1.png.import' = 'DCA3149224F1BDEEFC73F5E570BE1008'
    'assets/textures/item/inventory_icons/icon_magazine_ks23_2.png.import' = 'DFDB60662655355C9ED53D2F734BB872'
    'assets/textures/item/inventory_icons/icon_magazine_ks23_flash_0.png.import' = '94870732CB8AAB499CEC070419712137'
    'assets/textures/item/inventory_icons/icon_magazine_ks23_flash_1.png.import' = '63AB8F946DF731057838EF368A24A164'
    'assets/textures/item/inventory_icons/icon_magazine_ks23_flash_2.png.import' = '96C1BD3202BCCC9C456A8D0804EDAAA3'
    'assets/textures/item/inventory_icons/icon_magazine_ks23_gray_0.png.import' = 'CBF502431083A3215801FADC0A8FD9B3'
    'assets/textures/item/inventory_icons/icon_magazine_ks23_gray_1.png.import' = '15CAC29CDC99B550C841FD6D87EFEC4C'
    'assets/textures/item/inventory_icons/icon_magazine_ks23_gray_2.png.import' = 'A299EAC838107AD74AF1282775CCE107'
    'assets/textures/item/inventory_icons/icon_magazine_pkm_0.png.import' = '077CD31B5889BE2D3957BF730829AC2B'
    'assets/textures/item/inventory_icons/icon_magazine_pkm_1.png.import' = '7D69D8F3D00B490372754B407CB9336B'
    'assets/textures/item/inventory_icons/icon_magazine_pkm_2.png.import' = '78D4E13AEAA28C6954E8AEE0DC12531F'
    'assets/textures/item/inventory_icons/icon_magazine_psg1_0.png.import' = '05862D6E3FCFAE00EEC5B1F00F4D48AC'
    'assets/textures/item/inventory_icons/icon_magazine_psg1_1.png.import' = 'A2519F48CAEB82F809DB4C881BC369F4'
    'assets/textures/item/inventory_icons/icon_magazine_psg1_2.png.import' = '142DBC72E83EC195D3943A55C546DA61'
    'assets/textures/item/inventory_icons/icon_pkm_0.png.import' = 'AA2DF080F055D49126C904212C9ED0A4'
    'assets/textures/item/inventory_icons/icon_pkm_1.png.import' = 'D0A79CC28A04692AFE0D298F8E8C2D81'
    'assets/textures/item/inventory_icons/icon_pkm_2.png.import' = '8A8D5ED24A58CE4B8CF491D7B7477D75'
    'assets/textures/item/inventory_icons/icon_psg1_0.png.import' = '5D6938CEED424BE5467512370EE661FD'
    'assets/textures/item/inventory_icons/icon_psg1_1.png.import' = '4E22B2E22C5EAA982B42EE7EDB983C37'
    'assets/textures/item/inventory_icons/icon_psg1_2.png.import' = '8CAB990A804BEB1A15F16ED1803EBE81'
    'assets/textures/item/inventory_icons/icon_svds_1p78_0.png.import' = 'DADCB7CD2E5B2D39A4670AC8ADC6E078'
    'assets/textures/item/inventory_icons/icon_svds_1p78_1.png.import' = '030780A8C5107D695F03EA3866ACBE3F'
    'assets/textures/item/inventory_icons/icon_svds_1p78_2.png.import' = '2A2C7551828DD77CA0FBAAAD0BB6AE8E'
    'mods/sp_gun_ext/version.txt' = '44B732A6709D52E07DB0367D4938965C'
    'mods/sp_ks23/attach.gd' = 'DC86B00DEA4476A0F86606059C21EE6B'
    'mods/sp_ks23/ks23.glb' = 'DBAE90C5481BAF4C3514BE13D1D69959'
    'mods/sp_ks23/ks23_bullet.gd' = 'B611DC6CEE5C2B0FD09A1905A8FB82E6'
    'mods/sp_ks23/ks23_label.png' = '55F7EA4720E898537A562BF83EACB510'
    'mods/sp_ks23/ks23_label_flash.png' = '7708FDD6DF24704F8CF3E63B0EAB15DA'
    'mods/sp_ks23/ks23_label_gray.png' = 'C2CE440481317E1748C4010D8505619F'
    'mods/sp_ks23/ks23_weapon.gd' = 'FD170EA9372560B1DFB21E5D6B45683C'
    'mods/sp_ks23/shell23.glb' = '3704D0C76C4356E8BB1495A85BB1F8FC'
    'mods/sp_ks23/shell23_flash.glb' = '103D77F79D6251D93723E32524E3B79B'
    'mods/sp_ks23/shell23_gray.glb' = '58E2F39BA2A6E07D98FA080556578FE2'
    'mods/sp_ks23/version.txt' = '4FDA350B2148254BCD9E67BBDBECDC93'
    'mods/sp_pkm/attach.gd' = '9325B230883B91B146AC6059118DF9FA'
    'mods/sp_pkm/pkm.glb' = '86BDF3A78793783A98414F5FAF67FE64'
    'mods/sp_pkm/pkm_belt.glb' = 'D86DA99905EB8F44849DB4C2FDEC647D'
    'mods/sp_pkm/pkm_cover.glb' = 'FF67E61B3270FB24FE908A7389E212C2'
    'mods/sp_pkm/pkm_handle.glb' = '25B851820A6DE7033A0F41EFB30CC670'
    'mods/sp_pkm/pkm_mag.glb' = 'B0AC0EC915EEFE951BC3B807F08ECD8A'
    'mods/sp_pkm/pkm_weapon.gd' = '6012A598FBFC46EE70D94F0AD7E23B38'
    'mods/sp_pkm/snd/pkm_shoot_01.ogg' = '98F352F0D76F9FE577EDDDA71E07A2B9'
    'mods/sp_pkm/snd/pkm_shoot_02.ogg' = 'D8A060A6CE3AF743C6200301DE061CFC'
    'mods/sp_pkm/snd/pkm_shoot_03.ogg' = '43E7CE4D1CFA6D3F19D4C48578120658'
    'mods/sp_pkm/snd/pkm_shoot_04.ogg' = '6D24BBCB49164094FE69AA89EDF02A78'
    'mods/sp_pkm/snd/pkm_shoot_05.ogg' = 'E953C351F9A6F49BCBA0D226957DEDAE'
    'mods/sp_pkm/snd/pkm_shoot_06.ogg' = '88E1B5F068A79C91BF98AD345DBA1D2F'
    'mods/sp_psg1/attach.gd' = '362945DE601BB0733A17393DB622F195'
    'mods/sp_psg1/psg1_bolt.glb' = '6A9CB03E6F5313CF079107B8F7A3FD0A'
    'mods/sp_psg1/psg1_gun.glb' = 'ED4C097B04ECE203583420F8EAAFB628'
    'mods/sp_psg1/psg1_mag.glb' = '6FC095280519BC9300C94EAC8A9B15E4'
    'mods/sp_psg1/psg1_reticle.png' = '38689FD68B7EBB8ED825FCF4611492A4'
    'mods/sp_psg1/psg1_weapon.gd' = 'A720CA879E79C2217AD8343C47B19625'
    'mods/sp_svd_1p78/1p78-1_dovetail_mount.glb' = '430BBD3C91645E59F445D291A262A30B'
    'mods/sp_svd_1p78/1p78-1_eyecup.glb' = '5C3448995C3D0C406AD65F6128217352'
    'mods/sp_svd_1p78/1p78-1_reticle.png' = 'AF00B3EEA49F78BCF11FEDD2B3FF39F4'
    'mods/sp_svd_1p78/1p78-1_scope.glb' = '39B166C7008CDF0F585A3175D6C91A31'
    'mods/sp_svd_1p78/attach.gd' = '510803A46DA4B517BC291287C3C636FB'
}
$script:GameExe = 'Standard_Procedures.exe'
$script:GamePck = 'Standard_Procedures.pck'
$script:SidecarName = 'Standard_Procedures.pck.sppall_restore.bin'
$script:SidecarMagic = 'SPALLR01'
$script:KnownSidecarMagics = @('SPALLR01', 'SPPSG1R1', 'SPPKMR01', 'S1P78R01')
$script:ModVersion = '0.2.0'
$script:VersionEntry = 'mods/sp_gun_ext/version.txt'

function Write-Step([string]$msg) { Write-Host "==> $msg" -ForegroundColor Cyan }
function Write-Ok([string]$msg)   { Write-Host "    [OK] $msg" -ForegroundColor Green }
function Write-Warn2([string]$msg){ Write-Host "    [!] $msg" -ForegroundColor Yellow }
function Write-Err([string]$msg)  { Write-Host "    [X] $msg" -ForegroundColor Red }

function Get-Md5([string]$path) {
    return (Get-FileHash -Algorithm MD5 -LiteralPath $path).Hash.ToUpperInvariant()
}

function Get-BytesMd5([byte[]]$bytes) {
    $md5 = [System.Security.Cryptography.MD5]::Create()
    try { return ([System.BitConverter]::ToString($md5.ComputeHash($bytes)) -replace '-', '').ToUpperInvariant() }
    finally { $md5.Dispose() }
}

function Find-GameDir([string]$Hint) {
    $cands = New-Object System.Collections.Generic.List[string]
    if ($Hint) {
        try {
            $h = $Hint.Trim().Trim('"')
            if ([System.IO.File]::Exists([System.IO.Path]::Combine($h, $script:GameExe))) { $cands.Add($h) }
        } catch { }
    }
    if ($env:SP_GAME_DIR) { $cands.Add($env:SP_GAME_DIR) }

    $steamRoots = @()
    foreach ($k in @('HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'HKLM:\SOFTWARE\Valve\Steam')) {
        try {
            if (Test-Path $k) {
                $p = Get-ItemProperty -Path $k -ErrorAction SilentlyContinue
                if ($p) {
                    foreach ($name in @('SteamPath', 'InstallPath')) {
                        $prop = $p.PSObject.Properties[$name]
                        if ($prop -and $prop.Value) { $steamRoots += [string]$prop.Value }
                    }
                }
            }
        } catch { }
    }
    $steamRoots = @($steamRoots | Select-Object -Unique)

    $libs = @()
    foreach ($sr in $steamRoots) {
        $sr = $sr -replace '/', '\'
        $vdf = [System.IO.Path]::Combine($sr, 'steamapps\libraryfolders.vdf')
        if ([System.IO.File]::Exists($vdf)) {
            foreach ($line in (Get-Content -LiteralPath $vdf -ErrorAction SilentlyContinue)) {
                if ($line -match '"path"\s+"([^"]+)"') {
                    $libs += ($Matches[1] -replace '\\\\', '\')
                }
            }
        }
        $libs += $sr
    }
    $libs += @('D:\SteamLibrary', 'E:\SteamLibrary', 'F:\SteamLibrary', 'C:\SteamLibrary',
               'D:\Steam', 'E:\Steam', 'F:\Steam',
               'C:\Program Files (x86)\Steam', 'C:\Program Files\Steam')

    foreach ($lib in ($libs | Select-Object -Unique)) {
        if (-not $lib) { continue }
        if (-not [System.IO.Directory]::Exists($lib)) { continue }
        try {
            $cands.Add([System.IO.Path]::Combine($lib, 'steamapps\common\Standard Procedures'))
        } catch { }
    }

    foreach ($d in $cands) {
        if (-not $d) { continue }
        if (-not [System.IO.Directory]::Exists($d)) { continue }
        $exe = [System.IO.Path]::Combine($d, $script:GameExe)
        $pck = [System.IO.Path]::Combine($d, $script:GamePck)
        if ([System.IO.File]::Exists($exe) -and [System.IO.File]::Exists($pck)) {
            return [System.IO.Path]::GetFullPath($d)
        }
    }
    return $null
}

function Resolve-GameDirInteractive([string]$Hint) {
    $game = Find-GameDir $Hint
    if ($game) { Write-Ok "已找到游戏目录：$game"; return $game }
    Write-Warn2 '没有自动找到 Standard Procedures 游戏目录。'
    for ($try = 0; $try -lt 3; $try++) {
        $ans = Read-Host '请粘贴游戏目录（包含 Standard_Procedures.exe 的文件夹，可直接拖文件夹到本窗口）'
        if (-not $ans) { continue }
        $game = Find-GameDir $ans
        if ($game) { Write-Ok "使用目录：$game"; return $game }
        Write-Err "该目录里没有找到 $($script:GameExe) / $($script:GamePck)，请再试一次。"
    }
    return $null
}

function Test-GameRunning {
    $procs = @(Get-Process -Name 'Standard_Procedures' -ErrorAction SilentlyContinue)
    return ($procs.Count -gt 0)
}

function Read-Exact([System.IO.Stream]$s, [int]$n) {
    $buf = New-Object byte[] $n
    $got = 0
    while ($got -lt $n) {
        $r = $s.Read($buf, $got, $n - $got)
        if ($r -le 0) { throw "读取 pck 时意外到达文件尾" }
        $got += $r
    }
    return $buf
}

function Parse-DirBlob([byte[]]$blob) {
    $count = [System.BitConverter]::ToUInt32($blob, 0)
    $list = New-Object System.Collections.ArrayList
    $pos = 4
    for ($i = 0; $i -lt $count; $i++) {
        $sl = [System.BitConverter]::ToUInt32($blob, $pos); $pos += 4
        $name = [System.Text.Encoding]::UTF8.GetString($blob, $pos, $sl); $pos += $sl
        $ofs = [System.BitConverter]::ToUInt64($blob, $pos); $pos += 8
        $size = [System.BitConverter]::ToUInt64($blob, $pos); $pos += 8
        $md5f = New-Object byte[] 16
        [System.Array]::Copy($blob, $pos, $md5f, 0, 16); $pos += 16
        $fl = [System.BitConverter]::ToUInt32($blob, $pos); $pos += 4
        # 原版 pck 的目录路径会按 4 字节对齐补 \x00；Name 为去掉填充后的干净名（用于匹配），Path 保留原始字节（写回目录时原样输出）
        [void]$list.Add(@{ Path = $name; Name = $name.TrimEnd([char]0); Ofs = $ofs; Size = $size; Md5f = $md5f; Flags = $fl })
    }
    return $list
}

function Read-PckInfo([string]$path) {
    $fs = [System.IO.File]::OpenRead($path)
    try {
        $head = Read-Exact $fs 0x28
        if ([System.Text.Encoding]::ASCII.GetString($head, 0, 4) -ne 'GDPC') { throw "不是 Godot pck 文件：$path" }
        $fb = [System.BitConverter]::ToUInt64($head, 0x18)
        $doff = [System.BitConverter]::ToUInt64($head, 0x20)
        $size = [int64]$fs.Length
        if ($doff -ge $size) { throw "pck 目录偏移异常" }
        $fs.Position = [int64]$doff
        $blob = Read-Exact $fs ([int]($size - [int64]$doff))
    } finally { $fs.Close() }
    $entries = Parse-DirBlob $blob
    return @{ Header = $head; FileBase = $fb; DirOff = $doff; Size = $size; DirBlob = $blob; Entries = $entries }
}

function Find-Entry($info, [string]$path) {
    foreach ($e in $info.Entries) { if ($e.Name -eq $path) { return $e } }
    return $null
}

function Get-EntryBytes([string]$pckPath, $info, $entry) {
    $fs = [System.IO.File]::OpenRead($pckPath)
    try {
        $fs.Position = [int64]($info.FileBase + $entry.Ofs)
        return (Read-Exact $fs ([int]$entry.Size))
    } finally { $fs.Close() }
}

function Get-EntryMd5([string]$pckPath, $info, $entry) {
    return (Get-BytesMd5 (Get-EntryBytes $pckPath $info $entry))
}

function Test-BytesContain([byte[]]$bytes, [string]$needle) {
    $hay = [System.Text.Encoding]::GetEncoding(28591).GetString($bytes)
    return $hay.Contains($needle)
}

function Test-ModInstalled([string]$pckPath, $info) {
    foreach ($name in $script:AddOrder) {
        $e = Find-Entry $info $name
        if ($e -eq $null) { return $false }
        if ((Get-EntryMd5 $pckPath $info $e) -ne $script:PayloadMd5[$name]) { return $false }
    }
    foreach ($name in $script:ReplaceOrder) {
        if ($name -eq 'project.binary') { continue }
        $e = Find-Entry $info $name
        if ($e -eq $null) { return $false }
        if ((Get-EntryMd5 $pckPath $info $e) -ne $script:PayloadMd5[$name]) { return $false }
    }
    $pb = Find-Entry $info 'project.binary'
    if ($pb -eq $null) { return $false }
    $pbBytes = Get-EntryBytes $pckPath $info $pb
    foreach ($al in $script:Autoloads) {
        if (-not (Test-BytesContain $pbBytes $al.Key)) { return $false }
    }
    return $true
}

# 在 ECFG（project.binary）末尾追加/替换一条 String 配置：key = value
function Get-PatchedProjectBinary([byte[]]$orig, [string]$key, [string]$value) {
    if ($orig.Length -lt 8 -or [System.Text.Encoding]::ASCII.GetString($orig, 0, 4) -ne 'ECFG') { throw 'project.binary 不是 ECFG 格式' }
    $cnt = [System.BitConverter]::ToUInt32($orig, 4)
    $vb = [System.Text.Encoding]::UTF8.GetBytes($value)
    $valLen = 8 + $vb.Length
    while ($valLen % 4 -ne 0) { $valLen += 1 }
    $val = New-Object byte[] $valLen
    [System.BitConverter]::GetBytes([uint32]4).CopyTo($val, 0)
    [System.BitConverter]::GetBytes([uint32]$vb.Length).CopyTo($val, 4)
    [System.Array]::Copy($vb, 0, $val, 8, $vb.Length)
    $kb = [System.Text.Encoding]::UTF8.GetBytes($key)

    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $pos = 8; $replaced = $false
    for ($i = 0; $i -lt $cnt; $i++) {
        $sl = [System.BitConverter]::ToUInt32($orig, $pos); $pos += 4
        $k = New-Object byte[] $sl
        [System.Array]::Copy($orig, $pos, $k, 0, $sl); $pos += $sl
        $vl = [System.BitConverter]::ToUInt32($orig, $pos); $pos += 4
        $v = New-Object byte[] $vl
        [System.Array]::Copy($orig, $pos, $v, 0, $vl); $pos += $vl
        if ([System.Text.Encoding]::UTF8.GetString($k) -eq $key) {
            $bw.Write([uint32]$kb.Length); $bw.Write($kb)
            $bw.Write([uint32]$val.Length); $bw.Write($val)
            $replaced = $true
        } else {
            $bw.Write([uint32]$sl); $bw.Write($k)
            $bw.Write([uint32]$vl); $bw.Write($v)
        }
    }
    if (-not $replaced) {
        $bw.Write([uint32]$kb.Length); $bw.Write($kb)
        $bw.Write([uint32]$val.Length); $bw.Write($val)
    }
    $bw.Flush()
    $body = $ms.ToArray()
    $bw.Close(); $ms.Close()

    $out = New-Object System.IO.MemoryStream
    $out.Write([System.Text.Encoding]::ASCII.GetBytes('ECFG'), 0, 4)
    $newCnt = $cnt
    if (-not $replaced) { $newCnt = $cnt + 1 }
    $out.Write([System.BitConverter]::GetBytes([uint32]$newCnt), 0, 4)
    $out.Write($body, 0, $body.Length)
    $res = $out.ToArray()
    $out.Close()
    return $res
}

# 以现有 pck 为底：整体复制 + 末尾追加 payload + 重建目录（替换 project.binary 与图标条目，追加 mod 条目）；返回新目录偏移
function Build-PatchedPck([string]$basePath, [string]$outPath, [string]$payloadDir, $info, $override) {
    $appended = @{}
    $fsIn = [System.IO.File]::OpenRead($basePath)
    $fsOut = [System.IO.File]::Create($outPath)
    try {
        $buf = New-Object byte[] (4 * 1024 * 1024)
        while (($n = $fsIn.Read($buf, 0, $buf.Length)) -gt 0) { $fsOut.Write($buf, 0, $n) }
        $fb = [int64]$info.FileBase
        foreach ($name in ($script:ReplaceOrder + $script:AddOrder)) {
            if ($override -ne $null -and $override.ContainsKey($name)) {
                $data = [byte[]]$override[$name]
            } else {
                $data = [System.IO.File]::ReadAllBytes([System.IO.Path]::Combine($payloadDir, ($name -replace '/', '\')))
            }
            while ($fsOut.Position % 16 -ne 0) { $fsOut.WriteByte(0) }
            $ofs = [int64]$fsOut.Position - $fb
            $fsOut.Write($data, 0, $data.Length)
            $appended[$name] = @($ofs, [int64]$data.Length)
        }
        while ($fsOut.Position % 16 -ne 0) { $fsOut.WriteByte(0) }
        $newDirOff = [int64]$fsOut.Position

        $ms = New-Object System.IO.MemoryStream
        $bw = New-Object System.IO.BinaryWriter($ms)
        # 已存在的同名条目（重复安装 / 覆盖旧版模组）原地替换，只有真正的新条目才追加，避免目录里出现重复条目
        $existingNames = @{}
        foreach ($e in $info.Entries) { $existingNames[$e.Name] = $true }
        $newNames = @()
        foreach ($name in $script:AddOrder) { if (-not $existingNames.ContainsKey($name)) { $newNames += $name } }
        $bw.Write([uint32]($info.Entries.Count + $newNames.Count))
        foreach ($e in $info.Entries) {
            $pb = [System.Text.Encoding]::UTF8.GetBytes($e.Path)
            $ofs = $e.Ofs; $size = $e.Size
            if ($appended.ContainsKey($e.Name)) { $ofs = [uint64]$appended[$e.Name][0]; $size = [uint64]$appended[$e.Name][1] }
            $bw.Write([uint32]$pb.Length); $bw.Write($pb)
            $bw.Write([uint64]$ofs); $bw.Write([uint64]$size)
            $bw.Write([byte[]]$e.Md5f); $bw.Write([uint32]$e.Flags)
        }
        foreach ($name in $newNames) {
            $pb = [System.Text.Encoding]::UTF8.GetBytes($name)
            $bw.Write([uint32]$pb.Length); $bw.Write($pb)
            $bw.Write([uint64]$appended[$name][0]); $bw.Write([uint64]$appended[$name][1])
            $bw.Write((New-Object byte[] 16)); $bw.Write([uint32]0)
        }
        $bw.Flush()
        $dirOut = $ms.ToArray()
        $bw.Close(); $ms.Close()
        $fsOut.Write($dirOut, 0, $dirOut.Length)

        $head = New-Object byte[] 0x28
        [System.Array]::Copy($info.Header, $head, 0x28)
        [System.BitConverter]::GetBytes([uint64]$newDirOff).CopyTo($head, 0x20)
        $fsOut.Position = 0
        $fsOut.Write($head, 0, 0x28)
        $fsOut.Flush()
    } finally {
        $fsIn.Close(); $fsOut.Close()
    }
    return @{ DirOff = $newDirOff; Appended = $appended }
}

# 校验刚写出的 pck：结构 + 追加数据 MD5 / autoload 配置
function Test-PatchedPck([string]$pckPath, $origInfo, [int64]$newDirOff) {
    $ni = Read-PckInfo $pckPath
    if ($ni.DirOff -ne [uint64]$newDirOff) { throw "目录偏移不符" }
    $existingNames = @{}
    foreach ($e in $origInfo.Entries) { $existingNames[$e.Name] = $true }
    $expectCount = $origInfo.Entries.Count
    foreach ($name in $script:AddOrder) { if (-not $existingNames.ContainsKey($name)) { $expectCount += 1 } }
    if ($ni.Entries.Count -ne $expectCount) { throw "条目数不符（$($ni.Entries.Count)，应为 $expectCount）" }
    foreach ($name in ($script:ReplaceOrder + $script:AddOrder)) {
        $e = Find-Entry $ni $name
        if ($e -eq $null) { throw "缺少条目 $name" }
        $bytes = Get-EntryBytes $pckPath $ni $e
        if ($name -eq 'project.binary') {
            foreach ($al in $script:Autoloads) {
                if (-not (Test-BytesContain $bytes $al.Key)) { throw "project.binary 中未找到 autoload 配置：$($al.Key)" }
            }
        } else {
            $h = Get-BytesMd5 $bytes
            if ($h -ne $script:PayloadMd5[$name]) { throw "条目数据校验失败 $name" }
        }
    }
    return $ni
}

# 还原侧车：记录打补丁前 pck 的头 / 目录 / 大小 / MD5
function Write-Sidecar([string]$sidecarPath, $info, [string]$origMd5) {
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $bw.Write([System.Text.Encoding]::ASCII.GetBytes($script:SidecarMagic))
    $bw.Write([uint64]$info.Size)
    $bw.Write([uint64]$info.DirOff)
    $bw.Write([System.Text.Encoding]::ASCII.GetBytes($origMd5))
    $bw.Write([byte[]]$info.Header)
    $bw.Write([uint32]$info.DirBlob.Length)
    $bw.Write([byte[]]$info.DirBlob)
    $bw.Flush()
    $bytes = $ms.ToArray()
    $bw.Close(); $ms.Close()
    [System.IO.File]::WriteAllBytes($sidecarPath, $bytes)
}

function Read-Sidecar([string]$sidecarPath) {
    $b = [System.IO.File]::ReadAllBytes($sidecarPath)
    $magic = [System.Text.Encoding]::ASCII.GetString($b, 0, 8)
    if ($magic -notin $script:KnownSidecarMagics) { throw "还原备份文件格式不符（magic=$magic）" }
    $r = @{}
    $r.OrigSize = [System.BitConverter]::ToUInt64($b, 8)
    $r.OrigDirOff = [System.BitConverter]::ToUInt64($b, 16)
    $r.OrigMd5 = [System.Text.Encoding]::ASCII.GetString($b, 24, 32)
    $r.Header = New-Object byte[] 0x28
    [System.Array]::Copy($b, 56, $r.Header, 0, 0x28)
    $dlen = [System.BitConverter]::ToUInt32($b, 56 + 0x28)
    $r.DirBlob = New-Object byte[] $dlen
    [System.Array]::Copy($b, 56 + 0x28 + 4, $r.DirBlob, 0, $dlen)
    return $r
}

function Restore-PckWith([string]$pckPath, [byte[]]$header, [int64]$dirOff, [byte[]]$dirBlob, [int64]$size, [string]$expectMd5) {
    $fs = [System.IO.File]::Open($pckPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite)
    $oldHead = $null; $oldReg = $null; $oldLen = [int64]0
    try {
        # snapshot the bytes we are about to overwrite so a failed MD5 check can roll back without corrupting the pck
        $oldLen = [int64]$fs.Length
        $fs.Position = 0
        $oldHead = Read-Exact $fs 0x28
        if ($dirOff -lt $oldLen) {
            $regLen = [int64][Math]::Min([int64]$dirBlob.Length, $oldLen - $dirOff)
            if ($regLen -gt 0) {
                $fs.Position = $dirOff
                $oldReg = Read-Exact $fs ([int]$regLen)
            }
        }
        $fs.Position = 0; $fs.Write($header, 0, 0x28)
        $fs.Position = $dirOff; $fs.Write($dirBlob, 0, $dirBlob.Length)
        $fs.SetLength($size)
        $fs.Flush()
    } finally { $fs.Close() }
    $h = Get-Md5 $pckPath
    if ($h -ne $expectMd5) {
        # rollback
        try {
            $fs2 = [System.IO.File]::Open($pckPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite)
            try {
                $fs2.Position = 0; $fs2.Write($oldHead, 0, 0x28)
                if ($oldReg -ne $null) { $fs2.Position = $dirOff; $fs2.Write($oldReg, 0, $oldReg.Length) }
                $fs2.SetLength($oldLen)
                $fs2.Flush()
            } finally { $fs2.Close() }
        } catch { }
        throw "还原后 MD5 不一致（$h，应为 $expectMd5）；已回滚，pck 保持原样"
    }
}

function Test-HasModEntries($info) {
    foreach ($e in $info.Entries) {
        foreach ($p in $script:ModPrefixes) {
            if ($e.Name.StartsWith($p)) { return $true }
        }
    }
    return $false
}

# 用已有侧车数据（OrigSize/OrigDirOff/OrigMd5/Header/DirBlob）写出合并模组自己的还原侧车
function Write-SidecarFromSc([string]$sidecarPath, $sc) {
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $bw.Write([System.Text.Encoding]::ASCII.GetBytes($script:SidecarMagic))
    $bw.Write([uint64]$sc.OrigSize)
    $bw.Write([uint64]$sc.OrigDirOff)
    $bw.Write([System.Text.Encoding]::ASCII.GetBytes([string]$sc.OrigMd5))
    $bw.Write([byte[]]$sc.Header)
    $bw.Write([uint32]$sc.DirBlob.Length)
    $bw.Write([byte[]]$sc.DirBlob)
    $bw.Flush()
    $bytes = $ms.ToArray()
    $bw.Close(); $ms.Close()
    [System.IO.File]::WriteAllBytes($sidecarPath, $bytes)
}

# 校验“当前 pck 是否基于该侧车记录的原版/SPMod 底座追加出来的”：
# 原版 pck = 头(0x28) + 数据区[0, OrigDirOff) + 原目录 DirBlob；补丁版 pck 原样保留了数据区 [0, OrigDirOff)。
# 用 当前 pck 的 [0, OrigDirOff) + 侧车里的原头 + 侧车里的原目录 拼回“原版 pck”，算 MD5 与侧车 OrigMd5 比对。
function Test-PckBaseMatchesSidecar([string]$pckPath, $sc) {
    $dirOff = [int64]$sc.OrigDirOff
    $dirBlob = [byte[]]$sc.DirBlob
    $fsInfo = New-Object System.IO.FileInfo($pckPath)
    if ($dirOff -le 0 -or $dirOff -gt $fsInfo.Length) { return $false }
    $md5 = [System.Security.Cryptography.MD5]::Create()
    try {
        $fs = [System.IO.File]::OpenRead($pckPath)
        try {
            $buf = New-Object byte[] (4 * 1024 * 1024)
            $obuf = New-Object byte[] (4 * 1024 * 1024)
            $first = $true
            $remain = $dirOff
            while ($remain -gt 0) {
                $want = [int][Math]::Min([int64]$buf.Length, $remain)
                $got = $fs.Read($buf, 0, $want)
                if ($got -le 0) { return $false }
                if ($first) {
                    [System.Array]::Copy([byte[]]$sc.Header, 0, $buf, 0, 0x28)
                    $first = $false
                }
                [void]$md5.TransformBlock($buf, 0, $got, $obuf, 0)
                $remain -= $got
            }
            [void]$md5.TransformFinalBlock($dirBlob, 0, $dirBlob.Length)
            $h = ([System.BitConverter]::ToString($md5.Hash) -replace '-', '').ToUpperInvariant()
            return ($h -eq [string]$sc.OrigMd5)
        } finally { $fs.Close() }
    } finally { $md5.Dispose() }
}
