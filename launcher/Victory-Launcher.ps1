param(
    [string]$Profile = '',
    [string]$Quick = '',
    [switch]$SetHvci,
    [int]$HvciEnable = 0,
    [switch]$InstallApollo,
    [string]$ApolloScriptPath = '',
    [string]$ApolloCoverPath = '',
    [string]$RenderScreenshot = '',
    [string]$InitialTab = 'home'
)

$ErrorActionPreference = 'Continue'
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ScriptPath = $MyInvocation.MyCommand.Path

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
# Prevent WPF D3D9 black-window glitch on multi-adapter / virtual-display (Apollo/RDNA4) setups
try { [System.Windows.Media.RenderOptions]::ProcessRenderMode = [System.Windows.Interop.RenderMode]::SoftwareOnly } catch {}

try {
    Add-Type -Namespace 'Win32Dpi' -Name 'Native' -MemberDefinition @'
        [System.Runtime.InteropServices.DllImport("user32.dll")]
        public static extern bool SetProcessDpiAwarenessContext(System.IntPtr dpiContext);
'@ -ErrorAction SilentlyContinue
    [void][Win32Dpi.Native]::SetProcessDpiAwarenessContext([IntPtr](-4))
} catch {}

# ─── Elevated Helpers ──────────────────────────────────────────────────────────
if ($SetHvci) {
    try {
        $val = if ($HvciEnable -eq 1) { 1 } else { 0 }
        $dgPath = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'
        $hvPath = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'
        if (-not (Test-Path $dgPath)) { New-Item -Path $dgPath -Force | Out-Null }
        if (-not (Test-Path $hvPath)) { New-Item -Path $hvPath -Force | Out-Null }
        New-ItemProperty -Path $dgPath -Name 'EnableVirtualizationBasedSecurity' -Value $val -PropertyType DWord -Force | Out-Null
        if ($val -eq 0) {
            New-ItemProperty -Path $dgPath -Name 'RequirePlatformSecurityFeatures' -Value 0 -PropertyType DWord -Force | Out-Null
            New-ItemProperty -Path $dgPath -Name 'Locked' -Value 0 -PropertyType DWord -Force | Out-Null
        }
        New-ItemProperty -Path $hvPath -Name 'Enabled' -Value $val -PropertyType DWord -Force | Out-Null
        New-ItemProperty -Path $hvPath -Name 'WasEnabledBy' -Value $val -PropertyType DWord -Force | Out-Null
        if ($val -eq 0) {
            New-ItemProperty -Path $hvPath -Name 'Locked' -Value 0 -PropertyType DWord -Force | Out-Null
        }
        $bcdMode = if ($val -eq 1) { 'auto' } else { 'off' }
        & bcdedit.exe /set hypervisorlaunchtype $bcdMode | Out-Null
        exit 0
    } catch {
        [System.Windows.MessageBox]::Show("Ошибка HVCI/VBS:`n$($_.Exception.Message)", 'HVCI / VBS', 'OK', 'Error') | Out-Null
        exit 1
    }
}

if ($InstallApollo) {
    try {
        $appsPath = 'C:\Program Files\Apollo\config\apps.json'
        if (-not (Test-Path $appsPath)) {
            [System.Windows.MessageBox]::Show('Apollo apps.json не найден.', 'Apollo', 'OK', 'Error') | Out-Null
            exit 1
        }
        $bak = "$appsPath.before-revictory.bak"
        if (-not (Test-Path $bak)) { Copy-Item $appsPath $bak -Force }

        $imgField = ''
        if ($ApolloCoverPath -and (Test-Path $ApolloCoverPath)) {
            try {
                Copy-Item $ApolloCoverPath 'C:\Program Files\Apollo\assets\revictory-cover.png' -Force
                $imgField = 'revictory-cover.png'
            } catch {
                $imgField = $ApolloCoverPath
            }
        }

        Add-Type -AssemblyName System.Web.Extensions
        $ser = New-Object System.Web.Script.Serialization.JavaScriptSerializer
        $raw = [IO.File]::ReadAllText($appsPath, [Text.Encoding]::UTF8)
        $root = $ser.DeserializeObject($raw)
        $list = New-Object System.Collections.ArrayList
        foreach ($item in $root['apps']) {
            $nm = if ($item.ContainsKey('name') -and $item['name']) { "$($item['name'])" } else { '' }
            if ($nm -notlike 'ReVIctory*') { [void]$list.Add($item) }
        }
        $targetPs1 = if ($ApolloScriptPath) { $ApolloScriptPath } else { $ScriptPath }
        $cmdLine = "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -STA -File `"$targetPs1`" -Quick tv"
        $entry = @{
            'auto-detach' = $false
            'cmd' = $cmdLine
            'elevated' = $false
            'exclude-global-prep-cmd' = $false
            'exit-timeout' = 5
            'image-path' = $imgField
            'name' = 'ReVIctory (TV 4K)'
            'working-dir' = (Split-Path -Parent $targetPs1)
            'uuid' = '6A607A06-F1C0-4A4B-9D31-524556494354'
            'wait-all' = $true
            'prep-cmd' = @(@{ 'do' = ''; 'undo' = 'taskkill /IM victory.exe /F' })
        }
        $list.Insert(0, $entry)
        $root['apps'] = $list.ToArray()
        $json = $root | ConvertTo-Json -Depth 10
        [IO.File]::WriteAllText($appsPath, $json, [Text.UTF8Encoding]::new($false))

        & net.exe stop ApolloService 2>$null | Out-Null
        & net.exe start ApolloService 2>$null | Out-Null
        exit 0
    } catch {
        [System.Windows.MessageBox]::Show("Ошибка настройки Apollo:`n$($_.Exception.Message)", 'Apollo', 'OK', 'Error') | Out-Null
        exit 1
    }
}

# ─── Helper Functions ──────────────────────────────────────────────────────────
function Find-VictoryExe {
    $cands = @(
        (Join-Path $ScriptDir 'bin\victory.exe'),
        (Join-Path $ScriptDir 'victory.exe'),
        (Join-Path $ScriptDir 'target\release\victory.exe'),
        (Join-Path $ScriptDir '..\target\release\victory.exe')
    )
    foreach ($c in $cands) { if (Test-Path $c) { return (Resolve-Path $c).Path } }
    return $null
}

function Is-PortableLayout { return ((Test-Path (Join-Path $ScriptDir 'bin\victory.exe')) -or (Test-Path (Join-Path $ScriptDir 'victory.exe'))) }

function Find-FidelityFxDir {
    foreach ($sub in @('bin\fidelityfx', 'fidelityfx', 'bin\fidelityfx-2.4.0')) {
        $d = Join-Path $ScriptDir $sub
        if ((Test-Path $d) -and (Test-Path (Join-Path $d 'amd_fidelityfx_upscaler_dx12.dll'))) { return $d }
    }
    return $null
}

function Find-StreamlineDir {
    foreach ($sub in @('streamline', 'bin\streamline')) {
        $d = Join-Path $ScriptDir $sub
        if ((Test-Path $d) -and (Test-Path (Join-Path $d 'sl.interposer.dll'))) { return $d }
    }
    return $null
}

function Find-AssetFile([string]$fileName) {
    foreach ($c in @(
        (Join-Path $ScriptDir "assets\$fileName"),
        (Join-Path $ScriptDir "apps\victory\assets\$fileName"),
        (Join-Path $ScriptDir $fileName),
        (Join-Path $ScriptDir "..\ReVIctory\apps\victory\assets\$fileName")
    )) {
        if ($c -and (Test-Path $c)) { return (Resolve-Path $c).Path }
    }
    return $null
}

function Find-IconPath {
    $a = Find-AssetFile 'icon.ico'
    if ($a) { return $a }
    return (Find-VictoryExe)
}

function AutoFind-GameExe {
    $localExe = Join-Path $ScriptDir 'game_scarlett_master.exe'
    if (Test-Path $localExe) { return $localExe }

    $gtxt = Join-Path $ScriptDir 'game_path.txt'
    if (Test-Path $gtxt) {
        $saved = (Get-Content $gtxt -Raw -Encoding UTF8).Trim().Trim('"')
        if ($saved -and (Test-Path $saved -PathType Leaf)) { return $saved }
        if ($saved -and (Test-Path (Join-Path $saved 'game_scarlett_master.exe'))) { return (Join-Path $saved 'game_scarlett_master.exe') }
    }

    $toml = Join-Path $ScriptDir 'victory.toml'
    if (Test-Path $toml) {
        $txt = Get-Content $toml -Raw -Encoding UTF8
        if ($txt -match "(?m)^\s*game_dir\s*=\s*['""]([^'""]+)['""]") {
            $cand = Join-Path $Matches[1].Trim() 'game_scarlett_master.exe'
            if (Test-Path $cand) { return $cand }
        }
    }

    foreach ($c in @(
        (Join-Path $ScriptDir 'Game\game_scarlett_master.exe')
    )) {
        if (Test-Path $c) { return (Resolve-Path $c).Path }
    }
    return ''
}

function Detect-Hardware {
    $cores = [Environment]::ProcessorCount
    $cpuName = "CPU ($cores пот.)"
    try {
        $n = (Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0' -ErrorAction Stop).ProcessorNameString
        if ($n) { $cpuName = ($n.Trim() -replace '\s+', ' ') }
    } catch {}

    $vramGb = 16
    $gpuName = 'GPU'
    try {
        $maxBytes = [int64]0
        Get-ChildItem 'HKLM:\SYSTEM\ControlSet001\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}' -ErrorAction SilentlyContinue | ForEach-Object {
            if ($_.PSChildName.Length -ne 4) { return }
            $p = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
            $mem = $p.'HardwareInformation.qwMemorySize'
            if ($mem -is [byte[]] -and $mem.Length -ge 8) { $mem = [BitConverter]::ToInt64($mem, 0) }
            if ($mem -is [int64] -and $mem -gt $maxBytes -and $p.DriverDesc) {
                $maxBytes = $mem
                $gpuName = $p.DriverDesc.Trim()
            }
        }
        if ($maxBytes -gt 0) { $vramGb = [int][math]::Round($maxBytes / 1GB) }
    } catch {}

    $ramGb = 32
    try {
        $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
        if ($cs.TotalPhysicalMemory -gt 0) { $ramGb = [int][math]::Round($cs.TotalPhysicalMemory / 1GB) }
    } catch {}

    $gl = $gpuName.ToLowerInvariant()
    $isRdna4 = ($gl -match '9070|9060|9080|9090')
    $isRdna3 = (-not $isRdna4 -and ($gl -match '7900|7800|7700|7600'))
    $isAmd = ($isRdna4 -or $isRdna3 -or ($gl -match 'amd|radeon'))
    $isNvidia = ($gl -match 'nvidia|geforce|rtx')
    $isNvidia40Plus = ($isNvidia -and ($gl -match '40[5-9]0|50[5-9]0'))
    $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $isUw = (($bounds.Width * 100 / [math]::Max(1, $bounds.Height)) -ge 210)

    return [pscustomobject]@{
        CpuName = $cpuName
        LogicalCores = $cores
        RamGb = $ramGb
        GpuName = $gpuName
        VramGb = $vramGb
        IsAmd = $isAmd
        IsRdna4 = $isRdna4
        IsRdna3 = $isRdna3
        IsNvidia = $isNvidia
        IsNvidia40Plus = $isNvidia40Plus
        ScreenWidth = $bounds.Width
        ScreenHeight = $bounds.Height
        IsUltrawide = $isUw
    }
}

$ConfigPath = Join-Path $ScriptDir 'launcher-config.json'
function Load-Config($hw) {
    $cfg = $null
    if (Test-Path $ConfigPath) {
        try { $cfg = Get-Content $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $cfg = $null }
    }
    if (-not $cfg) {
        $prof = if ($hw.IsUltrawide) { 'ultrawide' } elseif ($hw.ScreenWidth -ge 3840) { 'tv4k' } elseif ($hw.ScreenWidth -ge 2560) { '2k' } else { '1080p' }
        $cfg = [pscustomobject]@{
            ConfigVersion  = 57
            GameExe        = (AutoFind-GameExe)
            DisplayProfile = $prof
            Upscaler       = $(if ($hw.IsNvidia40Plus) { 'dlss' } elseif ($hw.IsRdna4) { 'fsr4' } else { 'fsr3' })
            Scale          = $(if ($prof -eq 'tv4k' -and $hw.VramGb -le 18) { '0.67' } elseif ($hw.VramGb -le 13) { '0.67' } elseif ($hw.VramGb -gt 18 -and $prof -eq '2k') { '1.0' } elseif ($hw.VramGb -gt 18 -and $prof -eq 'ultrawide') { '0.85' } else { '0.75' })
            LodPreset      = $(if ($hw.VramGb -gt 18 -and $hw.LogicalCores -ge 16) { 'ultra' } elseif ($hw.LogicalCores -ge 16) { 'off' } else { 'mild' })
            MipDropMode    = $(if ($hw.VramGb -le 13) { 'on' } else { 'off' })
            FrameGen       = $true
            AsyncFrameGen  = [bool]$hw.IsRdna4
            Borderless     = $true
            SkipIntro      = $true
            LowVolumetrics = (-not ($hw.IsRdna4 -or $hw.VramGb -gt 18))
            Hdr            = $false
            CpuTurbo       = ($hw.LogicalCores -lt 16)
            DirectMouse    = $true
            HwRt            = $false
            Vrs             = $false
            CasSharpen      = $true
            MipBias         = ($hw.VramGb -gt 18)
            NightShadowLift = $false
            CompactHud      = $false
            ReverbBypass    = $false
            SplitUi1440p    = $false
            SmoothSteering  = $true
        }
        Save-Config $cfg
    }
    foreach ($pair in @(
        @('ConfigVersion', 0),
        @('Hdr', $false),
        @('CpuTurbo', ($hw.LogicalCores -lt 16)),
        @('DirectMouse', $true),
        @('HwRt', $false),
        @('Vrs', $false),
        @('CasSharpen', $true),
        @('MipBias', ($hw.VramGb -gt 18)),
        @('NightShadowLift', $false),
        @('CompactHud', $false),
        @('ReverbBypass', $false),
        @('SplitUi1440p', $false),
        @('SmoothSteering', $true)
    )) {
        if ($null -eq $cfg.PSObject.Properties[$pair[0]]) {
            $cfg | Add-Member -NotePropertyName $pair[0] -NotePropertyValue $pair[1] -Force
        }
    }
    if ([int]$cfg.ConfigVersion -lt 57) {
        # Auto-migrate to v65.9: real FSR RCAS sharpening ON, RDNA 3 on native FSR 3.1, 24GB 2K -> Native AA 1.0 + Ultra LOD + MipBias, VRS off
        if ($hw.IsRdna3 -and $cfg.Upscaler -eq 'fsr4') { $cfg.Upscaler = 'fsr3' }
        $cfg.CasSharpen = $true
        $cfg.Vrs = $false
        if ($hw.VramGb -gt 18) {
            $cfg.MipBias = $true
            if ($cfg.DisplayProfile -eq '2k' -and -not $cfg.HwRt -and $cfg.Scale -in @('0.75', '0.85')) { $cfg.Scale = '1.0' }
            elseif ($cfg.DisplayProfile -eq 'ultrawide' -and $cfg.Scale -eq '0.75') { $cfg.Scale = '0.85' }
            if ($hw.LogicalCores -ge 16) {
                if ($cfg.LodPreset -in @('off', 'mild', 'city', 'hydra', 'low')) { $cfg.LodPreset = 'ultra' }
                $cfg.LowVolumetrics = $false
            }
        }
        if ($cfg.Hdr -and $cfg.DisplayProfile -ne 'ultrawide') { $cfg.Hdr = $false }
        $cfg.ConfigVersion = 57
        Save-Config $cfg
    }
    if (-not $cfg.GameExe -or -not (Test-Path $cfg.GameExe)) {
        $det = AutoFind-GameExe
        if ($det) { $cfg.GameExe = $det; Save-Config $cfg }
    }
    if ($cfg.DisplayProfile -eq 'tv4k' -and $hw.VramGb -le 18 -and $cfg.Scale -ne '0.67') {
        $cfg.Scale = '0.67'; Save-Config $cfg
    }
    return $cfg
}

function Save-Config($cfg) {
    try {
        [IO.File]::WriteAllText($ConfigPath, ($cfg | ConvertTo-Json -Depth 4), [Text.UTF8Encoding]::new($false))
        if ($cfg.GameExe -and (Test-Path $cfg.GameExe)) {
            [IO.File]::WriteAllText((Join-Path $ScriptDir 'game_path.txt'), $cfg.GameExe, [Text.UTF8Encoding]::new($false))
        }
    } catch {}
}

function Is-BgVramInstalled { return $false }
function Is-BgVramRunning { return $false }
function Stop-BgVram {}
function Start-BgVram {}

function Get-HvciInfo {
    $vbsLive = $false; $hvciLive = $false
    try {
        $dg = Get-CimInstance -ClassName Win32_DeviceGuard -Namespace root\Microsoft\Windows\DeviceGuard -ErrorAction SilentlyContinue
        if ($dg) {
            if ($dg.VirtualizationBasedSecurityStatus -eq 2) { $vbsLive = $true }
            if ($dg.SecurityServicesRunning -contains 2) { $hvciLive = $true }
        }
    } catch {}
    return [pscustomobject]@{ VbsLive = $vbsLive; HvciLive = $hvciLive }
}

function Is-ApolloInstalled { return (Test-Path 'C:\Program Files\Apollo\config\apps.json') }
function Is-VictoryInApollo {
    if (-not (Is-ApolloInstalled)) { return $false }
    try {
        $txt = [IO.File]::ReadAllText('C:\Program Files\Apollo\config\apps.json', [Text.Encoding]::UTF8)
        return ($txt -like '*ReVIctory*' -and $txt -like '*Victory-Launcher.ps1*')
    } catch { return $false }
}

function Find-SettingsXmlFiles {
    $d = Join-Path $env:LOCALAPPDATA 'revictory\data'
    if (-not (Test-Path $d)) { return @() }
    return @(Get-ChildItem -Path (Join-Path $d '*\storage\settings\settings.xml') -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
}
function Are-RxTweaksApplied {
    foreach ($f in (Find-SettingsXmlFiles)) { if (Test-Path "$f.before-rx7000") { return $true } }
    return $false
}
function Toggle-RxTweaks([bool]$Apply) {
    if (Get-Process -Name 'victory' -ErrorAction SilentlyContinue) { return 'Сначала закрой игру.' }
    $files = Find-SettingsXmlFiles
    if ($files.Count -eq 0) { return 'settings.xml ещё не создан — сначала 1 раз зайди в игровой мир и выйди.' }
    $vals = [ordered]@{ grassLod = '0.500000'; shadowParticleShadows = 'false'; shadowAlphaTintedShadows = 'false' }
    $cnt = 0
    foreach ($file in $files) {
        $bak = "$file.before-rx7000"
        if (-not $Apply) {
            if (Test-Path $bak) { Copy-Item $bak $file -Force; Remove-Item $bak -Force; $cnt++ }
        } else {
            if (-not (Test-Path $bak)) { Copy-Item $file $bak }
            $t = [IO.File]::ReadAllText($file, [Text.Encoding]::UTF8)
            foreach ($k in $vals.Keys) { $t = [regex]::Replace($t, "(<$k value="")[^""]*(""\s*/>)", "`${1}$($vals[$k])`${2}") }
            [IO.File]::WriteAllText($file, $t, [Text.UTF8Encoding]::new($false))
            $cnt++
        }
    }
    return $(if ($Apply) { "Твики травы и теней применены ($cnt файл)." } else { "Оригинальные настройки восстановлены ($cnt файл)." })
}

function Sync-Ps5ProSettingsXml([bool]$Enable) {
    $files = Find-SettingsXmlFiles
    if ($files.Count -eq 0) { return }
    $vals = if ($Enable) {
        [ordered]@{
            directionalScreenSpaceShadowQuality    = '2.000000'
            rtLODLightShadows                      = 'true'
            shadowLongShadows                      = 'true'
            volumetricsRaymarchResolutionUnclamped = 'true'
            mapMSAA                                = 'true'
        }
    } else {
        [ordered]@{
            directionalScreenSpaceShadowQuality    = '0.000000'
            rtLODLightShadows                      = 'false'
            shadowLongShadows                      = 'false'
            volumetricsRaymarchResolutionUnclamped = 'false'
            mapMSAA                                = 'false'
        }
    }
    foreach ($file in $files) {
        try {
            $orig = [IO.File]::ReadAllText($file, [Text.Encoding]::UTF8)
            $t = $orig
            foreach ($k in $vals.Keys) {
                $t = [regex]::Replace($t, "(<$k value="")[^""]*(""\s*/>)", "`${1}$($vals[$k])`${2}")
            }
            if ($t -ne $orig) {
                [IO.File]::WriteAllText($file, $t, [Text.UTF8Encoding]::new($false))
            }
        } catch {}
    }
}

function Get-LogDir {
    if (Is-PortableLayout) { return (Join-Path $ScriptDir 'logs') }
    return (Join-Path $env:LOCALAPPDATA 'revictory\logs')
}

function Find-LatestLog {
    $dirs = @((Join-Path $ScriptDir 'logs'), (Join-Path $env:LOCALAPPDATA 'revictory\logs'))
    $all = @()
    foreach ($d in $dirs) { if (Test-Path $d) { $all += Get-ChildItem $d -Filter 'play-*.log' -ErrorAction SilentlyContinue } }
    $best = $all | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($best) { return $best.FullName }
    return $null
}

function Create-DesktopShortcut([string]$Name, [string]$ExtraArgs) {
    $desk = [Environment]::GetFolderPath('Desktop')
    $lnk = Join-Path $desk "$Name.lnk"
    $wsh = New-Object -ComObject WScript.Shell
    $s = $wsh.CreateShortcut($lnk)
    $s.TargetPath = 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe'
    $s.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -STA -File `"$ScriptPath`" $ExtraArgs".Trim()
    $s.WorkingDirectory = $ScriptDir
    $s.WindowStyle = 7
    $ico = Find-IconPath
    if ($ico) { $s.IconLocation = "$ico,0" }
    $s.Save()
}

function Build-EnvMap($cfg, $hw, [bool]$BgVramRunning) {
    $e = @{}
    if ($cfg.GameExe) { $e['VICTORY_GAME_DIR'] = (Split-Path -Parent $cfg.GameExe) }
    $ffx = Find-FidelityFxDir
    if ($ffx) { $e['VICTORY_FIDELITYFX_DIR'] = $ffx }
    $sl = Find-StreamlineDir
    if ($sl) { $e['VICTORY_STREAMLINE_DIR'] = $sl }

    $is16 = ($hw.LogicalCores -ge 28)
    $is8  = ($hw.LogicalCores -ge 16 -and $hw.LogicalCores -lt 28)

    # ── Official ReVIctory core + proven 7950X CCD0 threading (prevents 32-thread dstorage & 10ms thin spikes) ──
    $e['VICTORY_TEXTURE_NO_WAIT'] = '1'
    $e['VICTORY_RELAY_COPY'] = '1'
    $e['VICTORY_AMBIENT'] = '0.95'
    $e['VICTORY_FRAME_INTERVAL_MS'] = '0'

    # NOT_SAFE + dual-CCD threading (12 thin threads + THIN_SPLIT=1 parts=8 keeps thin 0.3ms vs 10ms, leaves CCD0 room for submit)
    $e['VICTORY_THIN'] = '1'
    $e['VICTORY_THIN_THREADS'] = $(if ($is16) { '12' } elseif ($is8) { '6' } else { '4' })
    $e['VICTORY_THIN_SPLIT'] = $(if ($is16 -or $is8) { '1' } else { '0' })
    $e['VICTORY_THIN_SPLIT_PARTS'] = $(if ($is16) { '8' } else { '2' })
    $e['VICTORY_LAND_THREADS'] = $(if ($is16) { '4' } elseif ($is8) { '3' } else { '2' })
    $e['VICTORY_DSTORAGE_WORKERS'] = $(if ($is16) { '8' } else { '4' })
    $e['VICTORY_DSTORAGE_PRIORITY'] = 'below'
    $e['VICTORY_DSTORAGE_WORKER_PRIORITY'] = 'below'
    $e['VICTORY_LIST_PRIORITY'] = '1'
    $e['VICTORY_JOIN_PARTS'] = '8'
    $e['VICTORY_UPLOAD_AHEAD'] = '1'

    # FAST (official defaults; worker threads left unset so victory auto-scales to CPU)
    $e['VICTORY_PORT_GUARD'] = '1'
    $e['VICTORY_PORT_JOURNAL'] = '1'
    $e['VICTORY_PORT_DESCRIPTORS'] = '1'
    $e['VICTORY_PORT_CONSTANTS'] = '1'
    $e['VICTORY_UP_QUEUE'] = '1'
    $e['VICTORY_JOIN_BARRIERS'] = '1'
    $e['VICTORY_WIDE_SPIN'] = '200'
    $e['VICTORY_PLACED_ORDER'] = '1'
    $e['VICTORY_GPU_ONLY'] = '1'
    $e['VICTORY_ASYNC_ALIAS'] = '1'
    $e['VICTORY_PIPELINE_WAIT_MS'] = '5'
    $e['VICTORY_PIPELINE_BOOK'] = '1'
    $e['VICTORY_PICKED_WRITES'] = '2'
    $e['VICTORY_PRECISE_BARRIERS'] = '1'
    $e['VICTORY_TITLE_CBV_ALIGN'] = '256'
    $e['VICTORY_TITLE_RING_PAGES'] = '64'
    $e['VICTORY_TITLE_PUMP_RETIRE'] = '1'
    $e['VICTORY_TITLE_PUMP_POLL'] = '1'
    $e['VICTORY_TITLE_PUMP_WAIT_US'] = '1500'
    $e['VICTORY_TITLE_POLL_MID'] = '1'
    $e['VICTORY_SEND_STAGE'] = '1'
    $e['VICTORY_TITLE_SUBMIT_MERGE'] = '1'

    # STREAM + SOFT_PAGES + FAST_SOFT (official defaults)
    $e['VICTORY_TITLE_STREAM_RING'] = '32'
    $e['VICTORY_TITLE_TEX_JOB_CAPS'] = '2'
    $e['VICTORY_SOFT_PAGES'] = '1'
    $e['VICTORY_SOFT_TITLE_MAPS'] = '2'
    $e['VICTORY_SOFT_WRITE_PAGES'] = '1'
    $e['VICTORY_INDIRECT_BATCH_WIDE'] = '1'
    $e['VICTORY_CLAMP_SCAN'] = '1'
    $e['VICTORY_JOIN_SEND'] = '1'

    # GPU_OPT (safe SHADER_OPT=63 matching 604KB lib, JOIN_BORROW=1; NO GPU_RO_SKIP / NO SKIP_PIPELINES so cloth/skinning never jitters)
    $e['VICTORY_JOIN_BARRIERS_MORE'] = '1'
    $e['VICTORY_JOIN_CLAMP_BARRIERS'] = '1'
    $e['VICTORY_TARGET_BARRIERS'] = '1'
    $e['VICTORY_CARD_BUFFERS_MIN_KB'] = '256'
    $e['VICTORY_CARD_BUFFERS_MB'] = '1024'
    $e['VICTORY_VRAM_TARGET_PERCENT'] = '83'
    $e['VICTORY_TEXTURE_ROOM_PERCENT'] = '88'
    $e['VICTORY_DRAWN_RESIDENCY'] = '0'
    $e['VICTORY_LEGACY_MUL'] = 'data'
    $e['VICTORY_SUBMIT_PREP'] = 'full'
    $e['VICTORY_PORT_CBV'] = '1'
    $e['VICTORY_WINDOWS_BAR_MB'] = '512'
    $e['VICTORY_SHADER_OPT'] = '255'
    $e['VICTORY_FAST_MATH'] = '1'
    $e['VICTORY_NATIVE_FP16'] = '1'
    $e['VICTORY_MESH_SPLIT'] = '0'
    if ($hw.IsAmd) {
        $e['VICTORY_MESH_WAVE32'] = '1'
    }
    $e['VICTORY_JOIN_BORROW'] = '1'
    $e['VICTORY_SAMPLE_MASK'] = '0'
    $e['VICTORY_RECOMP'] = '2'
    $e['VICTORY_LIGHTING_FIRST'] = '0'

    if ($cfg.HwRt) {
        $e['VICTORY_HW_RT'] = '1'
        # Full 4-layer Stock RT on 16+ GB GPUs (crisp foliage depth & 2x GI rays at ~0.2 FPS cost); balanced only on <=12 GB cards
        if ($hw.VramGb -lt 15) {
            $e['VICTORY_RT_PRESET'] = 'balanced'
        }
        $e['VICTORY_HWRT_SKIP_PROCEDURAL'] = '1'
        $e['VICTORY_HWRT_HIT_GUARD'] = '1'
    } else {
        # A/B #1 proven winner: NORT_PRUNE=0 is both brighter and faster than Tier 2
        $e['VICTORY_NORT_PRUNE'] = '0'
    }
    if ($hw.IsRdna3) { $e['VICTORY_LDS_BOUNDS'] = '1' }
    if ($cfg.Vrs) { $e['VICTORY_VRS'] = '1' }

    # ── NVIDIA official overrides (scripts/play.ps1) ──
    $e['VICTORY_NVIDIA'] = $(if ($hw.IsNvidia) { '1' } else { '0' })
    $e['VICTORY_DLSS'] = '0'
    $e['VICTORY_DLSS_FRAMEGEN'] = '0'
    if ($hw.IsNvidia) {
        $e['VICTORY_MESH_SPLIT'] = '1'
        $e['VICTORY_PORT_CBV'] = '0'
        $e['VICTORY_PORT_CONSTANTS'] = '0'
        $e['VICTORY_SUBMIT_PREP'] = '0'
        $e['VICTORY_RELAY_COPY'] = '0'
        $e['VICTORY_TITLE_CBV_ALIGN'] = 'all'
        $e['VICTORY_TITLE_RING_PAGES'] = '96'
        $e['VICTORY_CARD_BUFFERS_MIN_KB'] = '64'
        $e['VICTORY_CARD_BUFFERS_MB'] = '1536'
        $e['VICTORY_CARD_WINDOWS_MB'] = '0'
        $e['VICTORY_RIPE_BLOCKS'] = '0'
        $e['VICTORY_SYNC_FINE'] = '1'
        $e['VICTORY_WC_NO_BACK'] = '1'
        $e['VICTORY_WC_NO_BACK_MIN_KB'] = '1024'
        $e['VICTORY_NONCOHERENT_NO_BACK'] = '1'
        $e['VICTORY_GPU_RO_SKIP'] = '0'
        $e['VICTORY_LEAVE_OUT'] = '02384a60fda6f2d0,731a39171b568298'
        $e['VICTORY_FRAMEGEN_VERSION'] = '3'
    }
    if ($hw.RamGb -le 20) {
        $e['VICTORY_TILE_HEAP_MB'] = '3977'
        $e['VICTORY_WINDOWS_BAR_MB'] = '512'
        $e['VICTORY_SEGMENT_TIGHT'] = '1'
    }

    # ── Display, Window, HDR, Input & UX ──
    $e['VICTORY_BORDERLESS'] = $(if ($cfg.Borderless) { '1' } else { '0' })
    if ($cfg.SkipIntro) { $e['VICTORY_SKIP_BINK'] = 'intro' }
    $e['VICTORY_KBM_GTA'] = '1'
    $e['VICTORY_PROMPTS'] = 'auto'
    $e['VICTORY_MOUSE_RAW'] = '1'
    if ($cfg.DirectMouse) {
        $e['VICTORY_MOUSE_CAMERA'] = 'direct'
        $e['VICTORY_MAP_MOUSE'] = '1'
        $e['VICTORY_KEYBOARD_DRIVING'] = '1'
        $e['VICTORY_VEHICLE_AUTO_CENTER'] = 'auto'
    }
    $e['VICTORY_SMOOTH_STEERING'] = $(if ($cfg.SmoothSteering) { '1' } else { '0' })
    $e['VICTORY_HIDE_CURSOR'] = '1'
    $e['VICTORY_SCREENSHOT'] = '1'
    $e['VICTORY_FFX_RENDER_ALIGN'] = '8'

    $hdrOn = ($cfg.Hdr -and $cfg.DisplayProfile -ne 'tv4k')
    $e['VICTORY_HDR10'] = $(if ($hdrOn) { 'auto' } else { '0' })
    if ($hdrOn -and $cfg.DisplayProfile -eq 'ultrawide') {
        $e['VICTORY_HDR_PAPER_WHITE'] = '260'
    }

    $e['VICTORY_SHARPEN'] = $(if ($cfg.CasSharpen) { '0.35' } else { '0' })
    if ($cfg.MipBias) { $e['VICTORY_MIP_BIAS'] = 'auto-soft' }
    if ($cfg.NightShadowLift) { $e['VICTORY_SHADOW_LIFT'] = '0.35'; $e['VICTORY_AMBIENT_NIGHT'] = '1' }
    if ($cfg.CompactHud) { $e['VICTORY_HUD_SCALE'] = '0.85' }
    if ($cfg.ReverbBypass) { $e['VICTORY_DSP_BYPASS'] = '1' }
    if ($cfg.CpuTurbo) {
        $e['VICTORY_SHADOW_CASCADES'] = '2'
        $e['VICTORY_TREE_TESS'] = '1'
        $e['VICTORY_WORLD_DIST_SCALE'] = '0.6'
    }

    # ── Quality & LOD (crisp long-range shadows =2, full trees/imposters & volumetrics on Ultra) ──
    $volQ = if ($cfg.LowVolumetrics) { '1' } else { '2' }
    $volRay = if ($cfg.LowVolumetrics) { '0' } else { '1' }
    if ($cfg.LodPreset -eq 'ps5pro') {
        # PS5 Pro detail (VODKA 0.8 proDetail): High/Ultra shadows, GI, reflections, lighting, hair, tessellation, water; medium volumetrics.
        # VRS stays strictly controlled by $cfg.Vrs (never forced on).
        $e['VICTORY_TITLE_QUALITY'] = "directionalShadowQuality=2,localShadowQuality=2,globalIlluminationQuality=2,reflectionQuality=2,mirrorQuality=2,lightingQuality=2,particleQuality=2,tessellation=2,textureQuality=2,hairQuality=2,volumetricsQuality=1,volumetricsLightingQuality=1,volumetricsRaymarchQuality=1,waterQuality=2,waterReflectionQuality=2,waterLightingQuality=2,waterSimulationQuality=2,waterRefractionQuality=2,waterTessellationQuality=2,decalQuality=2,terrainQuality=2,terrainShadowQuality=2,treeQuality=2,imposterQuality=2,ambientLightingQuality=2,particleLightingQuality=2,scatteringVolumeQuality=2,computeScratchQuality=1"
    } elseif ($cfg.LodPreset -eq 'ultra') {
        $e['VICTORY_TITLE_QUALITY'] = "directionalShadowQuality=2,localShadowQuality=2,terrainQuality=2,terrainShadowQuality=2,treeQuality=2,imposterQuality=2,volumetricsQuality=$volQ,volumetricsRaymarchQuality=$volRay,waterQuality=2,waterReflectionQuality=2,decalQuality=2,computeScratchQuality=1"
    } elseif ($cfg.LodPreset -in @('mild', 'city', 'hydra', 'low')) {
        $e['VICTORY_TITLE_QUALITY'] = "directionalShadowQuality=1,localShadowQuality=1,volumetricsQuality=$volQ,volumetricsRaymarchQuality=0,waterQuality=2,waterReflectionQuality=2,decalQuality=2,computeScratchQuality=1"
    } else {
        $e['VICTORY_TITLE_QUALITY'] = "directionalShadowQuality=2,localShadowQuality=1,terrainShadowQuality=1,treeQuality=2,imposterQuality=2,volumetricsQuality=$volQ,volumetricsRaymarchQuality=0,waterQuality=2,waterReflectionQuality=2,decalQuality=2,computeScratchQuality=1"
    }

    switch ($cfg.LodPreset) {
        'ultra' { }
        'off'   { }
        'mild'  { $e['VICTORY_LOD_SCALE'] = '0.75'; $e['VICTORY_SMALL_CULL'] = '1.60' }
        'city'  { $e['VICTORY_LOD_SCALE'] = '0.50'; $e['VICTORY_SMALL_CULL'] = '2.0'; $e['VICTORY_VEHICLE_LOD_BIAS'] = '0.4' }
        'hydra' { $e['VICTORY_LOD_SCALE'] = '0.35'; $e['VICTORY_SMALL_CULL'] = '2.5'; $e['VICTORY_VEHICLE_LOD_BIAS'] = '0.5' }
        'low'   { $e['VICTORY_LOD_SCALE'] = '0.25'; $e['VICTORY_SMALL_CULL'] = '3.5'; $e['VICTORY_VEHICLE_LOD_BIAS'] = '0.6' }
        default { }
    }

    $useMip = ($cfg.MipDropMode -eq 'on') -or ($cfg.MipDropMode -eq 'auto' -and (($BgVramRunning -and $hw.VramGb -le 18) -or $hw.VramGb -le 13))
    if ($useMip) { $e['VICTORY_TEXTURE_MIP_DROP'] = '1' }

    switch ($cfg.DisplayProfile) {
        'ultrawide' { $e['VICTORY_OUTPUT'] = '3440x1440'; $e['VICTORY_ULTRAWIDE'] = '1' }
        '2k'        { $e['VICTORY_OUTPUT'] = '2560x1440'; if ($cfg.SplitUi1440p) { $e['VICTORY_SPLIT_UI_4K'] = '1' } }
        '1080p'     { $e['VICTORY_OUTPUT'] = '1920x1080'; $e['VICTORY_SPLIT_UI_4K'] = '1' }
        default     { } # tv4k = stock 3840x2160
    }

    if ($cfg.Upscaler -eq 'dlss' -and $hw.IsNvidia) {
        $e['VICTORY_DLSS'] = '1'
        $e['VICTORY_DLSS_PRESET'] = 'k'
        $e['VICTORY_FSR_4K'] = 'quality'
        $e['VICTORY_FSR_VERSION'] = '3'
        if ($cfg.Scale -and -not ($cfg.DisplayProfile -eq 'tv4k' -and $cfg.Scale -eq '0.67')) {
            $e['VICTORY_FSR_SCALE'] = $cfg.Scale
        }
        if ($hw.IsNvidia40Plus) {
            $e['VICTORY_DLSS_FRAMEGEN'] = $(if ($cfg.FrameGen) { '1' } else { '0' })
            $e['VICTORY_DLSS_FG_MULT'] = '2'
            $e['VICTORY_FSR_FRAMEGEN'] = '0'
        } else {
            $e['VICTORY_DLSS_FRAMEGEN'] = '0'
            $e['VICTORY_FSR_FRAMEGEN'] = $(if ($cfg.FrameGen) { '1' } else { '0' })
        }
        $e['VICTORY_FSR_FRAMEGEN_ASYNC'] = '0'
    } elseif ($cfg.Upscaler -ne 'native') {
        $e['VICTORY_FSR_4K'] = 'quality'
        $e['VICTORY_FSR_VERSION'] = $(if ($cfg.Upscaler -eq 'fsr3' -or $hw.IsNvidia) { '3' } else { '4' })
        if ($cfg.Scale -and -not ($cfg.DisplayProfile -eq 'tv4k' -and $cfg.Scale -eq '0.67')) {
            $e['VICTORY_FSR_SCALE'] = $cfg.Scale
        }
        $e['VICTORY_FSR_FRAMEGEN'] = $(if ($cfg.FrameGen) { '1' } else { '0' })
        $e['VICTORY_FSR_FRAMEGEN_ASYNC'] = $(if ($cfg.AsyncFrameGen) { '1' } else { '0' })
        $e['VICTORY_FRAMEGEN_HUDLESS'] = '1'
    } else {
        $e['VICTORY_FSR_4K'] = '0'
        $e['VICTORY_FSR_FRAMEGEN'] = '0'
        $e['VICTORY_FSR_FRAMEGEN_ASYNC'] = '0'
        if ($cfg.DisplayProfile -ne '1080p') { $e['VICTORY_OUTPUT'] = '1920x1080' }
    }
    return $e
}

function Apply-EnvToPsi($psi, $envMap) {
    $rem = @($psi.EnvironmentVariables.Keys | Where-Object { $_ -like 'VICTORY_*' })
    foreach ($k in $rem) { $psi.EnvironmentVariables.Remove($k) }
    foreach ($k in $envMap.Keys) { $psi.EnvironmentVariables[$k] = $envMap[$k] }
}

function Check-Cache($victoryExe, $envMap) {
    if (Get-Process -Name 'victory' -ErrorAction SilentlyContinue) {
        return [pscustomobject]@{ Checked = $false; ShadersFresh = $true; ShadersCount = 0; UsedMissing = 0; LibraryStale = $false; Error = 'Игра запущена' }
    }
    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo($victoryExe, 'warm --check')
        $psi.WorkingDirectory = (Split-Path -Parent $victoryExe)
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        Apply-EnvToPsi $psi $envMap
        $p = [System.Diagnostics.Process]::Start($psi)
        $p.BeginErrorReadLine()
        $out = $p.StandardOutput.ReadToEnd()
        $p.WaitForExit(30000) | Out-Null
        if ($out -match 'CACHE_STATUS\s+shaders_fresh=(\d+)\s+shaders_any=\d+\s+shaders_count=(\d+)\s+used_total=\d+\s+used_missing=(\d+)') {
            $shadersFresh = ($Matches[1] -eq '1')
            $shadersCount = [int]$Matches[2]
            $usedMissing  = [int]$Matches[3]
            $libStale = $false
            if ($envMap['VICTORY_NVIDIA'] -eq '1') {
            try {
                $cacheRoot = Join-Path $env:LOCALAPPDATA 'revictory\cache'
                $pipeDir   = Join-Path $cacheRoot 'pipelines'
                $isRt      = ($envMap['VICTORY_HW_RT'] -eq '1')
                $libFiles  = @(Get-ChildItem $pipeDir -Filter 'host-pipelines-*.bin' -ErrorAction SilentlyContinue | Where-Object {
                    $n = $_.Name
                    if ($n -like '*-delta.bin' -or $n -eq 'host-pipelines.bin') { return $false }
                    if ($isRt) { return ($n -like '*-hwrt.bin') } else { return ($n -notlike '*-hwrt*') }
                } | Sort-Object LastWriteTimeUtc -Descending)
                $libFile = $libFiles | Select-Object -First 1
                if (-not $libFile -or $libFile.Length -lt 102400) {
                    $libStale = $true
                } else {
                    $lbFile = Join-Path $cacheRoot 'shaders\last-build.txt'
                    $trFile = [IO.Path]::ChangeExtension($libFile.FullName, '.translator')
                    if ((Test-Path $lbFile) -and (Test-Path $trFile)) {
                        $lbHash = ((Get-Content $lbFile -Raw).Trim() -split '\s+')[0]
                        $trHash = (Get-Content $trFile -Raw).Trim()
                        if ($lbHash -and $trHash -and $lbHash -ne $trHash) { $libStale = $true }
                    }
                }
            } catch {}
            }
            return [pscustomobject]@{
                Checked = $true
                ShadersFresh = $shadersFresh
                ShadersCount = $shadersCount
                UsedMissing = $usedMissing
                LibraryStale = $libStale
                Error = ''
            }
        }
    } catch {}
    return [pscustomobject]@{ Checked = $false; ShadersFresh = $false; ShadersCount = 0; UsedMissing = 0; LibraryStale = $false; Error = 'Прогрев при запуске' }
}

function Run-VictorySync($victoryExe, [string]$arguments, $envMap) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo($victoryExe, $arguments)
    $psi.WorkingDirectory = (Split-Path -Parent $victoryExe)
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    Apply-EnvToPsi $psi $envMap
    $p = [System.Diagnostics.Process]::Start($psi)
    if ($arguments -like 'run *') {
        try { $p.PriorityClass = [System.Diagnostics.ProcessPriorityClass]::AboveNormal } catch {}
    }
    $p.WaitForExit()
    return $p.ExitCode
}

function Invoke-WarmUsed($victoryExe, $envMap, [switch]$Again) {
    $w = @{}
    foreach ($k in $envMap.Keys) { $w[$k] = $envMap[$k] }
    # VICTORY_WARM_LIBRARY=1 is for NVIDIA only (on AMD RDNA4 it deadlocks single-process StorePipeline)
    if ($envMap['VICTORY_NVIDIA'] -eq '1') { $w['VICTORY_WARM_LIBRARY'] = '1' } else { $w['VICTORY_WARM_LIBRARY'] = '0' }
    $argsStr = if ($Again) { 'warm --used --again' } else { 'warm --used' }
    return (Run-VictorySync $victoryExe $argsStr $w)
}

function Launch-GameAndWait($victoryExe, $gameExe, $envMap, [string]$modeTag) {
    $logDir = Get-LogDir
    New-Item -ItemType Directory -Force $logDir | Out-Null
    $logFile = Join-Path $logDir ("play-{0}-{1}.log" -f $modeTag, (Get-Date -Format 'yyyyMMdd-HHmmss'))
    $runEnv = @{}
    foreach ($k in $envMap.Keys) { $runEnv[$k] = $envMap[$k] }
    $runEnv['VICTORY_LOG_FILE'] = $logFile
    $code = Run-VictorySync $victoryExe ("run `"$gameExe`" --execute") $runEnv
    return [pscustomobject]@{ ExitCode = $code; LogFile = $logFile }
}

function Ensure-BenchToml {
    $benchDir = Join-Path (Split-Path -Parent (Get-LogDir)) 'bench'
    New-Item -ItemType Directory -Force $benchDir | Out-Null
    $tomlPath = Join-Path $benchDir 'fixed-ab-v2.toml'
    $content = @'
auto_enter_world = true
world_settle_s = 10.0
settle_s = 4.0
measure_s = 8.0
cruise_s = 16.0
cruise_speed = 42.0
cruise_z_offset = 8.0
hour = 16
minute = 30
weather = 0
exit_vehicle = true
free_move_s = 1.0
auto_exit = true

[[spot]]
name = "motel"
x = -2560.0
y = -5931.5
z = 3.4
heading = 45.0

[[spot]]
name = "downtown"
x = -2670.0
y = -6130.0
z = 5.0
heading = 0.0

[[spot]]
name = "city_shade"
x = -2610.0
y = -6280.0
z = 5.0
heading = 180.0
'@
    [IO.File]::WriteAllText($tomlPath, $content, [Text.UTF8Encoding]::new($false))
    return $tomlPath
}

function Run-BenchCase($victoryExe, $gameExe, $envMap, [string]$caseTag, [string]$caseLabel, [string]$benchToml) {
    $logDir = Get-LogDir
    New-Item -ItemType Directory -Force $logDir | Out-Null
    $safeTag = ($caseTag -replace '[^A-Za-z0-9_-]', '_')
    $logFile = Join-Path $logDir ("bench-{0}-{1}.log" -f $safeTag, (Get-Date -Format 'yyyyMMdd-HHmmss'))
    if (Test-Path $logFile) { Remove-Item $logFile -Force -ErrorAction SilentlyContinue }

    $runEnv = @{}
    foreach ($k in $envMap.Keys) { $runEnv[$k] = $envMap[$k] }
    $runEnv['VICTORY_LOG_FILE'] = $logFile
    $runEnv['VICTORY_BENCH'] = $benchToml
    $runEnv['VICTORY_BENCH_MUTE'] = '1'

    $psi = New-Object System.Diagnostics.ProcessStartInfo($victoryExe, ("run `"$gameExe`" --execute"))
    $psi.WorkingDirectory = (Split-Path -Parent $victoryExe)
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    Apply-EnvToPsi $psi $runEnv

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $p = [System.Diagnostics.Process]::Start($psi)
    $timedOut = $false
    if (-not $p.WaitForExit(260000)) {
        $timedOut = $true
        try { $p.Kill() } catch {}
        try { $p.WaitForExit(5000) | Out-Null } catch {}
    }
    $sw.Stop()
    $exitCode = if ($timedOut) { -1 } else { $p.ExitCode }

    $spots = [ordered]@{}
    $errCount = 0; $devHung = $false; $promptsOk = $false; $belowNormal = $false
    $slowHitches = 0; $evictedTotal = 0; $prepVals = @(); $drawVals = @(); $budgetVals = @()
    if (Test-Path $logFile) {
        foreach ($line in (Get-Content $logFile -Encoding UTF8 -ErrorAction SilentlyContinue)) {
            if ($line -match 'BENCH_SPOT_END\s+spot=(\S+)\s+elapsed_s=[\d.]+\s+frames=(\d+)\s+avg_fps=([\d.]+)\s+p1_low=([\d.]+)\s+p95_ms=([\d.]+)\s+p99_ms=([\d.]+)\s+max_ms=([\d.]+)\s+gt50=(\d+)\s+gt100=(\d+)') {
                $spots[$Matches[1]] = [pscustomobject]@{
                    Spot   = $Matches[1]
                    Frames = [int]$Matches[2]
                    AvgFps = [double]$Matches[3]
                    P1Low  = [double]$Matches[4]
                    P95Ms  = [double]$Matches[5]
                    P99Ms  = [double]$Matches[6]
                    MaxMs  = [double]$Matches[7]
                    Gt50   = [int]$Matches[8]
                    Gt100  = [int]$Matches[9]
                }
            }
            if ($line -match '\[gpu\] [\d.]+ fps \| [\d.]+ms \(prep ([\d.]+)ms.*draws=(\d+)') {
                $dr = [int]$Matches[2]
                if ($dr -gt 500) { $prepVals += [double]$Matches[1]; $drawVals += $dr }
            }
            if ($line -match '\[vram\] (\d+)/(\d+) MB.*evicted=(\d+)') {
                $budgetVals += [int]$Matches[2]; $evictedTotal += [int]$Matches[3]
            }
            if ($line -match 'problem recorded kind=Hitch\(SlowFrame\)') { $slowHitches++ }
            if ($line -match '\sERROR\s') { $errCount++ }
            if ($line -match 'DEVICE_HUNG|0x887A0006') { $devHung = $true }
            if ($line -match 'prompts: live icon sprite switched') { $promptsOk = $true }
            if ($line -match 'below_normal=true') { $belowNormal = $true }
        }
    }
    $avgPrep = if ($prepVals.Count) { [math]::Round(($prepVals | Measure-Object -Average).Average, 1) } else { 0.0 }
    $maxPrep = if ($prepVals.Count) { [math]::Round(($prepVals | Measure-Object -Maximum).Maximum, 1) } else { 0.0 }
    $avgDraws = if ($drawVals.Count) { [int][math]::Round(($drawVals | Measure-Object -Average).Average) } else { 0 }
    $minBudget = if ($budgetVals.Count) { [int]($budgetVals | Measure-Object -Minimum).Minimum } else { 0 }

    return [pscustomobject]@{
        Tag          = $caseTag
        Label        = $caseLabel
        ExitCode     = $exitCode
        TimedOut     = $timedOut
        DurationS    = [int]$sw.Elapsed.TotalSeconds
        LogFile      = $logFile
        Spots        = $spots
        Errors       = $errCount
        DeviceHung   = $devHung
        PromptsOk    = $promptsOk
        BelowNormal  = $belowNormal
        AvgPrepMs    = $avgPrep
        MaxPrepMs    = $maxPrep
        AvgDraws     = $avgDraws
        MinVramMB    = $minBudget
        EvictedTotal = $evictedTotal
        SlowHitches  = $slowHitches
    }
}

function Format-BenchReport($results, $hw, $baseCfg, [string]$title) {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("==========================================================================")
    [void]$sb.AppendLine("  ReVIctory RU v65 Auto-Bench v2 (3-spot heavy driving)  |  $title")
    [void]$sb.AppendLine("  Date: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
    [void]$sb.AppendLine("==========================================================================")
    [void]$sb.AppendLine(("CPU : {0} ({1} threads)" -f $hw.CpuName, $hw.LogicalCores))
    [void]$sb.AppendLine(("GPU : {0} ({1} GB VRAM)  |  RAM: {2} GB  |  Screen: {3}x{4}" -f $hw.GpuName, $hw.VramGb, $hw.RamGb, $hw.ScreenWidth, $hw.ScreenHeight))
    [void]$sb.AppendLine(("Base: profile={0}  upscaler={1}  scale={2}  lod={3}  fg={4}  hdr={5}" -f $baseCfg.DisplayProfile, $baseCfg.Upscaler, $baseCfg.Scale, $baseCfg.LodPreset, $baseCfg.FrameGen, $baseCfg.Hdr))
    [void]$sb.AppendLine("")

    $spotOrder = @('motel_idle', 'motel_cruise', 'downtown_idle', 'downtown_cruise', 'city_shade_idle', 'city_shade_cruise')
    foreach ($r in $results) {
        $status = if ($r.TimedOut) { 'TIMEOUT (260s)' } elseif ($r.DeviceHung) { 'DEVICE_HUNG!' } elseif ($r.ExitCode -eq 0) { 'OK' } else { ("EXIT 0x{0:X8}" -f $r.ExitCode) }
        $cAvg = if ($r.Spots.Count) { [math]::Round((($r.Spots.Values | ForEach-Object { $_.AvgFps }) | Measure-Object -Average).Average, 1) } else { 0.0 }
        $cP1  = if ($r.Spots.Count) { [math]::Round((($r.Spots.Values | ForEach-Object { $_.P1Low })  | Measure-Object -Average).Average, 1) } else { 0.0 }
        [void]$sb.AppendLine(("--- [{0}]  ({1}, {2}s, err={3}, hitches={4}, prep={5}/{6}ms, draws={7}, min_vram={8}MB, evicted={9}) ---" -f $r.Label, $status, $r.DurationS, $r.Errors, $r.SlowHitches, $r.AvgPrepMs, $r.MaxPrepMs, $r.AvgDraws, $r.MinVramMB, $r.EvictedTotal))
        [void]$sb.AppendLine(("  Composite: Avg={0:F1} FPS  |  1% Low={1:F1} FPS" -f $cAvg, $cP1))
        [void]$sb.AppendLine(("  {0,-18} {1,8} {2,8} {3,8} {4,8} {5,8} {6,6} {7,6}" -f 'Spot', 'Avg FPS', '1% low', 'p95 ms', 'p99 ms', 'max ms', '>50ms', '>100ms'))
        foreach ($sn in $spotOrder) {
            if ($r.Spots.Contains($sn)) {
                $s = $r.Spots[$sn]
                [void]$sb.AppendLine(("  {0,-18} {1,8:F2} {2,8:F2} {3,8:F1} {4,8:F1} {5,8:F1} {6,6} {7,6}" -f $s.Spot, $s.AvgFps, $s.P1Low, $s.P95Ms, $s.P99Ms, $s.MaxMs, $s.Gt50, $s.Gt100))
            } else {
                [void]$sb.AppendLine(("  {0,-18} {1}" -f $sn, '(no data)'))
            }
        }
        [void]$sb.AppendLine(("  Log: {0}" -f $r.LogFile))
        [void]$sb.AppendLine("")
    }

    if ($results.Count -eq 2) {
        $a = $results[0]; $b = $results[1]
        [void]$sb.AppendLine(("=== A/B DELTA: [{0}] vs [{1}] ===" -f $b.Label, $a.Label))
        [void]$sb.AppendLine(("  {0,-18} {1,10} {2,10} {3,10} {4,10}" -f 'Spot', 'A FPS', 'B FPS', 'Delta FPS', 'Delta 1%'))
        foreach ($sn in $spotOrder) {
            if ($a.Spots.Contains($sn) -and $b.Spots.Contains($sn)) {
                $sa = $a.Spots[$sn]; $sbSpot = $b.Spots[$sn]
                $dFps = $sbSpot.AvgFps - $sa.AvgFps
                $dP1  = $sbSpot.P1Low  - $sa.P1Low
                [void]$sb.AppendLine(("  {0,-18} {1,10:F2} {2,10:F2} {3,+10:F2} {4,+10:F2}" -f $sn, $sa.AvgFps, $sbSpot.AvgFps, $dFps, $dP1))
            }
        }
        [void]$sb.AppendLine(("  Telemetry: Hitches {0} -> {1}  |  Prep {2}ms -> {3}ms  |  MinVRAM {4} -> {5} MB" -f $a.SlowHitches, $b.SlowHitches, $a.AvgPrepMs, $b.AvgPrepMs, $a.MinVramMB, $b.MinVramMB))
        [void]$sb.AppendLine("")
    }
    return $sb.ToString()
}

function Upload-BenchBundleToGofile([string]$reportPath, [string[]]$logPaths) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $tmpDir = Join-Path $env:TEMP ("revictory-bench-up-" + (Get-Date -Format 'yyyyMMddHHmmss'))
    $zipPath = "$tmpDir.zip"
    try {
        New-Item -ItemType Directory -Force $tmpDir | Out-Null
        if ($reportPath -and (Test-Path $reportPath)) { Copy-Item $reportPath $tmpDir -Force }
        foreach ($lp in $logPaths) {
            if ($lp -and (Test-Path $lp)) { Copy-Item $lp $tmpDir -Force }
        }
        if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
        [IO.Compression.ZipFile]::CreateFromDirectory($tmpDir, $zipPath, [IO.Compression.CompressionLevel]::Optimal, $false)
        $resp = & curl.exe -sS --max-time 60 -F "file=@$zipPath" https://upload.gofile.io/uploadfile 2>&1
        if ($LASTEXITCODE -eq 0 -and ($resp -match '"downloadPage"\s*:\s*"([^"]+)"')) {
            return $Matches[1]
        }
        return $null
    } catch {
        return $null
    } finally {
        if (Test-Path $tmpDir) { Remove-Item $tmpDir -Recurse -Force -ErrorAction SilentlyContinue }
        if (Test-Path $zipPath) { Remove-Item $zipPath -Force -ErrorAction SilentlyContinue }
    }
}

function Show-BenchReportDialog([string]$reportText, [string]$reportPath, [string[]]$logPaths) {
    [xml]$dx = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="ReVIctory RU — Результаты Автобенча" Width="820" Height="560"
        WindowStartupLocation="CenterOwner" ResizeMode="CanResize"
        Background="#0D111C" Foreground="#EEF2FA">
    <Grid Margin="16">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>
        <TextBlock Grid.Row="0" Text="РЕЗУЛЬТАТЫ АВТОБЕНЧА (ФИКСИРОВАННЫЕ КООРДИНАТЫ)" FontFamily="Segoe UI Semibold" FontSize="13" Foreground="#00E5C0" Margin="0,0,0,10"/>
        <Border Grid.Row="1" CornerRadius="8" Background="#131928" BorderBrush="#26314A" BorderThickness="1" Padding="8">
            <TextBox x:Name="txtReport" IsReadOnly="True" TextWrapping="NoWrap"
                     VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto"
                     Background="Transparent" Foreground="#E4ECFF" BorderThickness="0"
                     FontFamily="Consolas" FontSize="12"/>
        </Border>
        <TextBlock x:Name="lblDlgStatus" Grid.Row="2" Text="" FontFamily="Segoe UI" FontSize="11.5" Foreground="#98A5C2" Margin="0,8,0,8" TextTrimming="CharacterEllipsis"/>
        <StackPanel Grid.Row="3" Orientation="Horizontal" HorizontalAlignment="Right">
            <Button x:Name="btnDlgCopy" Content="Скопировать текст" Padding="14,7" Margin="0,0,8,0" Background="#132B2E" Foreground="#00F0C8" BorderBrush="#00C4A7" BorderThickness="1" Cursor="Hand"/>
            <Button x:Name="btnDlgUpload" Content="Загрузить на gofile (ссылка)" Padding="14,7" Margin="0,0,8,0" Background="#1D2238" Foreground="#E2E9FA" BorderBrush="#394669" BorderThickness="1" Cursor="Hand"/>
            <Button x:Name="btnDlgOpen" Content="Открыть файл" Padding="14,7" Margin="0,0,8,0" Background="#1A2133" Foreground="#D4DDF2" BorderBrush="#313B56" BorderThickness="1" Cursor="Hand"/>
            <Button x:Name="btnDlgClose" Content="Закрыть" Padding="16,7" Background="#252C40" Foreground="#FFFFFF" BorderBrush="#3E4968" BorderThickness="1" Cursor="Hand"/>
        </StackPanel>
    </Grid>
</Window>
"@
    $dlg = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $dx))
    $dlg.Owner = $win
    $txtRep = $dlg.FindName('txtReport')
    $lblSt  = $dlg.FindName('lblDlgStatus')
    $txtRep.Text = $reportText
    $lblSt.Text = "Сохранено: $reportPath"

    $dlg.FindName('btnDlgCopy').Add_Click({
        try {
            [System.Windows.Clipboard]::SetText($reportText)
            $lblSt.Foreground = BrushHex '#00E5C0'
            $lblSt.Text = 'Отчёт скопирован в буфер обмена — можно сразу вставить в чат!'
        } catch {
            $lblSt.Foreground = BrushHex '#FFB347'
            $lblSt.Text = 'Не удалось скопировать в буфер.'
        }
    })
    $dlg.FindName('btnDlgUpload').Add_Click({
        $lblSt.Foreground = BrushHex '#FFB347'
        $lblSt.Text = 'Упаковка отчёта + логов и загрузка на gofile.io...'
        $dlg.Dispatcher.Invoke([Action]{}, [System.Windows.Threading.DispatcherPriority]::Background)
        $url = Upload-BenchBundleToGofile $reportPath $logPaths
        if ($url) {
            try { [System.Windows.Clipboard]::SetText($url) } catch {}
            $lblSt.Foreground = BrushHex '#00E5C0'
            $lblSt.Text = "Ссылка скопирована в буфер: $url"
        } else {
            $lblSt.Foreground = BrushHex '#FF6B7A'
            $lblSt.Text = 'Не удалось загрузить на gofile.io — используй «Скопировать текст».'
        }
    })
    $dlg.FindName('btnDlgOpen').Add_Click({
        if ($reportPath -and (Test-Path $reportPath)) { Start-Process notepad.exe "`"$reportPath`"" }
    })
    $dlg.FindName('btnDlgClose').Add_Click({ $dlg.Close() })
    [void]$dlg.ShowDialog()
}

function BrushHex([string]$hex) {
    return (New-Object System.Windows.Media.BrushConverter).ConvertFromString($hex)
}

function Load-BitmapImage([string]$path) {
    if (-not $path -or -not (Test-Path $path)) { return $null }
    try {
        $bi = New-Object System.Windows.Media.Imaging.BitmapImage
        $bi.BeginInit()
        $bi.UriSource = New-Object Uri($path)
        $bi.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $bi.EndInit()
        $bi.Freeze()
        return $bi
    } catch { return $null }
}

# ─── Quick Launch Mode (for TV Icon & Apollo) ──────────────────────────────────
$hw = Detect-Hardware
$cfg = Load-Config $hw
$victoryExe = Find-VictoryExe

if ($Quick) {
    $q = $Quick.ToLowerInvariant()
    if ($q -in @('tv', 'tv4k', 'apollo')) {
        $cfg.DisplayProfile = 'tv4k'
        $cfg.Borderless = $true
        $cfg.FrameGen = $true
        $cfg.Upscaler = $(if ($hw.IsNvidia40Plus) { 'dlss' } elseif ($hw.IsRdna4) { 'fsr4' } else { 'fsr3' })
        $cfg.Scale = '0.67'
        $cfg.AsyncFrameGen = [bool]$hw.IsRdna4
        if ($hw.ScreenWidth -eq 2560 -and $hw.ScreenHeight -eq 1440) { $cfg.DisplayProfile = '2k'; $cfg.Scale = '0.75' }
        elseif ($hw.ScreenWidth -eq 1920 -and $hw.ScreenHeight -eq 1080) { $cfg.DisplayProfile = '1080p'; $cfg.Scale = '0.75' }
    } elseif ($q -in @('ultrawide', '21-9')) {
        $cfg.DisplayProfile = 'ultrawide'; $cfg.Borderless = $true
    }

    if (-not $victoryExe) {
        [System.Windows.MessageBox]::Show('Не найден victory.exe.', 'ReVIctory RU Launcher', 'OK', 'Error') | Out-Null
        exit 1
    }
    if ($cfg.GameExe -and (Test-Path $cfg.GameExe)) {
        $envMap = Build-EnvMap $cfg $hw (Is-BgVramRunning)
        $ci = Check-Cache $victoryExe $envMap
        if ($ci.Checked -and (-not $ci.ShadersFresh -or $ci.ShadersCount -eq 0 -or $ci.UsedMissing -gt 0)) {
            if (-not $ci.ShadersFresh -or $ci.ShadersCount -eq 0) {
                Run-VictorySync $victoryExe 'shaders' $envMap | Out-Null
                Invoke-WarmUsed $victoryExe $envMap | Out-Null
            } else {
                Invoke-WarmUsed $victoryExe $envMap | Out-Null
            }
        }
        Sync-Ps5ProSettingsXml ($cfg.LodPreset -eq 'ps5pro')
        $res = Launch-GameAndWait $victoryExe $cfg.GameExe $envMap $cfg.DisplayProfile
        exit $res.ExitCode
    }
}

if ($Profile) { $cfg.DisplayProfile = $Profile.ToLowerInvariant() }

# ─── WPF UI — Clean Neon RU Edition ───────────────────────────────────────────
[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="ReVIctory RU v65.10 GOLD — Launcher"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        UseLayoutRounding="True" SnapsToDevicePixels="True"
        TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="ClearType"
        WindowStartupLocation="CenterScreen" Width="880" Height="590" ResizeMode="CanMinimize">
    <Border CornerRadius="14" Background="#0C0F18" BorderBrush="#2C354E" BorderThickness="1.2" SnapsToDevicePixels="True" UseLayoutRounding="True">
        <Border.Resources>
            <Style x:Key="NavTab" TargetType="Button">
                <Setter Property="Background" Value="Transparent"/>
                <Setter Property="Foreground" Value="#8A96B4"/>
                <Setter Property="FontFamily" Value="Segoe UI Semibold"/>
                <Setter Property="FontSize" Value="12.5"/>
                <Setter Property="Height" Value="32"/>
                <Setter Property="Padding" Value="14,0"/>
                <Setter Property="Cursor" Value="Hand"/>
                <Setter Property="Template">
                    <Setter.Value>
                        <ControlTemplate TargetType="Button">
                            <Border x:Name="bd" CornerRadius="7" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}">
                                <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <ControlTemplate.Triggers>
                                <Trigger Property="IsMouseOver" Value="True">
                                    <Setter TargetName="bd" Property="Background" Value="#1A2133"/>
                                    <Setter Property="Foreground" Value="#FFFFFF"/>
                                </Trigger>
                            </ControlTemplate.Triggers>
                        </ControlTemplate>
                    </Setter.Value>
                </Setter>
            </Style>

            <Style x:Key="ToolBtn" TargetType="Button">
                <Setter Property="Background" Value="#161C2B"/>
                <Setter Property="Foreground" Value="#E4EAF7"/>
                <Setter Property="BorderBrush" Value="#2A344D"/>
                <Setter Property="BorderThickness" Value="1"/>
                <Setter Property="FontFamily" Value="Segoe UI Semibold"/>
                <Setter Property="FontSize" Value="12"/>
                <Setter Property="Height" Value="34"/>
                <Setter Property="Padding" Value="13,0"/>
                <Setter Property="Cursor" Value="Hand"/>
                <Setter Property="Template">
                    <Setter.Value>
                        <ControlTemplate TargetType="Button">
                            <Border x:Name="bd" CornerRadius="8" Background="{TemplateBinding Background}"
                                    BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}"
                                    Padding="{TemplateBinding Padding}">
                                <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <ControlTemplate.Triggers>
                                <Trigger Property="IsMouseOver" Value="True">
                                    <Setter TargetName="bd" Property="Background" Value="#212A40"/>
                                    <Setter TargetName="bd" Property="BorderBrush" Value="#485980"/>
                                </Trigger>
                                <Trigger Property="IsEnabled" Value="False">
                                    <Setter Property="Opacity" Value="0.45"/>
                                </Trigger>
                            </ControlTemplate.Triggers>
                        </ControlTemplate>
                    </Setter.Value>
                </Setter>
            </Style>

            <Style x:Key="PresetCard" TargetType="Button">
                <Setter Property="Background" Value="#131826"/>
                <Setter Property="Foreground" Value="#DCE4F5"/>
                <Setter Property="BorderBrush" Value="#252E45"/>
                <Setter Property="BorderThickness" Value="1.2"/>
                <Setter Property="Height" Value="62"/>
                <Setter Property="Cursor" Value="Hand"/>
                <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
                <Setter Property="VerticalContentAlignment" Value="Center"/>
                <Setter Property="Template">
                    <Setter.Value>
                        <ControlTemplate TargetType="Button">
                            <Border x:Name="bd" CornerRadius="10" Background="{TemplateBinding Background}"
                                    BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}"
                                    Padding="13,8">
                                <ContentPresenter HorizontalAlignment="Stretch" VerticalAlignment="Center"/>
                            </Border>
                            <ControlTemplate.Triggers>
                                <Trigger Property="IsMouseOver" Value="True">
                                    <Setter TargetName="bd" Property="BorderBrush" Value="#FF3E8D"/>
                                    <Setter TargetName="bd" Property="Background" Value="#192033"/>
                                </Trigger>
                            </ControlTemplate.Triggers>
                        </ControlTemplate>
                    </Setter.Value>
                </Setter>
            </Style>

            <Style x:Key="ProfileBtn" TargetType="Button">
                <Setter Property="Background" Value="#131826"/>
                <Setter Property="Foreground" Value="#C4CEE4"/>
                <Setter Property="BorderBrush" Value="#252E45"/>
                <Setter Property="BorderThickness" Value="1.1"/>
                <Setter Property="Height" Value="54"/>
                <Setter Property="Cursor" Value="Hand"/>
                <Setter Property="Template">
                    <Setter.Value>
                        <ControlTemplate TargetType="Button">
                            <Border x:Name="bd" CornerRadius="9" Background="{TemplateBinding Background}"
                                    BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}"
                                    Padding="8,5">
                                <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <ControlTemplate.Triggers>
                                <Trigger Property="IsMouseOver" Value="True">
                                    <Setter TargetName="bd" Property="BorderBrush" Value="#FF3E8D"/>
                                </Trigger>
                            </ControlTemplate.Triggers>
                        </ControlTemplate>
                    </Setter.Value>
                </Setter>
            </Style>

            <Style x:Key="ToggleTile" TargetType="CheckBox">
                <Setter Property="Foreground" Value="#C4CEE4"/>
                <Setter Property="FontFamily" Value="Segoe UI Semibold"/>
                <Setter Property="FontSize" Value="12"/>
                <Setter Property="Cursor" Value="Hand"/>
                <Setter Property="Margin" Value="0,0,8,6"/>
                <Setter Property="Template">
                    <Setter.Value>
                        <ControlTemplate TargetType="CheckBox">
                            <Border x:Name="bd" CornerRadius="9" Background="#131826" BorderBrush="#262F46" BorderThickness="1" Padding="10,7">
                                <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                    <Border x:Name="track" Width="28" Height="16" CornerRadius="8" Background="#262F46" Margin="0,0,8,0" VerticalAlignment="Center">
                                        <Border x:Name="knob" Width="12" Height="12" CornerRadius="6" Background="#7D8AA8" HorizontalAlignment="Left" Margin="2,0,2,0" VerticalAlignment="Center"/>
                                    </Border>
                                    <ContentPresenter VerticalAlignment="Center"/>
                                </StackPanel>
                            </Border>
                            <ControlTemplate.Triggers>
                                <Trigger Property="IsChecked" Value="True">
                                    <Setter TargetName="bd" Property="Background" Value="#112728"/>
                                    <Setter TargetName="bd" Property="BorderBrush" Value="#00C4A7"/>
                                    <Setter TargetName="track" Property="Background" Value="#00C4A7"/>
                                    <Setter TargetName="knob" Property="HorizontalAlignment" Value="Right"/>
                                    <Setter TargetName="knob" Property="Background" Value="#091318"/>
                                    <Setter Property="Foreground" Value="#FFFFFF"/>
                                </Trigger>
                                <Trigger Property="IsMouseOver" Value="True">
                                    <Setter TargetName="bd" Property="BorderBrush" Value="#FF3E8D"/>
                                </Trigger>
                            </ControlTemplate.Triggers>
                        </ControlTemplate>
                    </Setter.Value>
                </Setter>
            </Style>

            <Style x:Key="RtToggleTile" TargetType="CheckBox" BasedOn="{StaticResource ToggleTile}">
                <Setter Property="Template">
                    <Setter.Value>
                        <ControlTemplate TargetType="CheckBox">
                            <Border x:Name="bd" CornerRadius="9" Background="#161426" BorderBrush="#352B52" BorderThickness="1.1" Padding="10,7">
                                <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                    <Border x:Name="track" Width="28" Height="16" CornerRadius="8" Background="#2B2442" Margin="0,0,8,0" VerticalAlignment="Center">
                                        <Border x:Name="knob" Width="12" Height="12" CornerRadius="6" Background="#8B82B0" HorizontalAlignment="Left" Margin="2,0,2,0" VerticalAlignment="Center"/>
                                    </Border>
                                    <ContentPresenter VerticalAlignment="Center"/>
                                </StackPanel>
                            </Border>
                            <ControlTemplate.Triggers>
                                <Trigger Property="IsChecked" Value="True">
                                    <Setter TargetName="bd" Property="Background" Value="#2A1228"/>
                                    <Setter TargetName="bd" Property="BorderBrush" Value="#FF3E8D"/>
                                    <Setter TargetName="track" Property="Background" Value="#FF3E8D"/>
                                    <Setter TargetName="knob" Property="HorizontalAlignment" Value="Right"/>
                                    <Setter TargetName="knob" Property="Background" Value="#FFFFFF"/>
                                    <Setter Property="Foreground" Value="#FFFFFF"/>
                                </Trigger>
                                <Trigger Property="IsMouseOver" Value="True">
                                    <Setter TargetName="bd" Property="BorderBrush" Value="#FF7EB3"/>
                                </Trigger>
                            </ControlTemplate.Triggers>
                        </ControlTemplate>
                    </Setter.Value>
                </Setter>
            </Style>

            <Style TargetType="ComboBox">
                <Setter Property="Foreground" Value="#F2F5FC"/>
                <Setter Property="Background" Value="#161C2B"/>
                <Setter Property="BorderBrush" Value="#2D3750"/>
                <Setter Property="FontFamily" Value="Segoe UI"/>
                <Setter Property="FontSize" Value="12.5"/>
                <Setter Property="Height" Value="34"/>
                <Setter Property="Cursor" Value="Hand"/>
                <Setter Property="Template">
                    <Setter.Value>
                        <ControlTemplate TargetType="ComboBox">
                            <Grid>
                                <ToggleButton Focusable="False"
                                              IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}"
                                              ClickMode="Press">
                                    <ToggleButton.Template>
                                        <ControlTemplate TargetType="ToggleButton">
                                            <Border x:Name="bd" CornerRadius="8" Background="#161C2B" BorderBrush="#2D3750" BorderThickness="1">
                                                <Grid>
                                                    <Grid.ColumnDefinitions>
                                                        <ColumnDefinition Width="*"/>
                                                        <ColumnDefinition Width="28"/>
                                                    </Grid.ColumnDefinitions>
                                                    <Path Grid.Column="1" HorizontalAlignment="Center" VerticalAlignment="Center"
                                                          Data="M 0 0 L 4.5 5 L 9 0 Z" Fill="#8A96B4"/>
                                                </Grid>
                                            </Border>
                                            <ControlTemplate.Triggers>
                                                <Trigger Property="IsMouseOver" Value="True">
                                                    <Setter TargetName="bd" Property="Background" Value="#1F273B"/>
                                                    <Setter TargetName="bd" Property="BorderBrush" Value="#FF3E8D"/>
                                                </Trigger>
                                            </ControlTemplate.Triggers>
                                        </ControlTemplate>
                                    </ToggleButton.Template>
                                </ToggleButton>
                                <ContentPresenter IsHitTestVisible="False" Content="{TemplateBinding SelectionBoxItem}"
                                                  ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"
                                                  Margin="11,0,30,0" VerticalAlignment="Center" HorizontalAlignment="Left"/>
                                <Popup Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}"
                                       AllowsTransparency="True" Focusable="False" PopupAnimation="Fade">
                                    <Border MinWidth="{TemplateBinding ActualWidth}" Margin="0,4,0,0"
                                            CornerRadius="8" Background="#141A28" BorderBrush="#3B486B" BorderThickness="1" Padding="4">
                                        <ScrollViewer MaxHeight="220">
                                            <StackPanel IsItemsHost="True"/>
                                        </ScrollViewer>
                                    </Border>
                                </Popup>
                            </Grid>
                        </ControlTemplate>
                    </Setter.Value>
                </Setter>
            </Style>

            <Style TargetType="ComboBoxItem">
                <Setter Property="Foreground" Value="#E4EAF7"/>
                <Setter Property="Background" Value="Transparent"/>
                <Setter Property="Padding" Value="10,6"/>
                <Setter Property="FontFamily" Value="Segoe UI"/>
                <Setter Property="FontSize" Value="12.5"/>
                <Setter Property="Template">
                    <Setter.Value>
                        <ControlTemplate TargetType="ComboBoxItem">
                            <Border x:Name="bd" CornerRadius="6" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}">
                                <ContentPresenter/>
                            </Border>
                            <ControlTemplate.Triggers>
                                <Trigger Property="IsHighlighted" Value="True">
                                    <Setter TargetName="bd" Property="Background" Value="#27314A"/>
                                    <Setter Property="Foreground" Value="#FFFFFF"/>
                                </Trigger>
                                <Trigger Property="IsSelected" Value="True">
                                    <Setter TargetName="bd" Property="Background" Value="#381832"/>
                                    <Setter Property="Foreground" Value="#FF7EB3"/>
                                </Trigger>
                            </ControlTemplate.Triggers>
                        </ControlTemplate>
                    </Setter.Value>
                </Setter>
            </Style>

            <Style TargetType="ScrollBar">
                <Setter Property="Width" Value="6"/>
                <Setter Property="Background" Value="Transparent"/>
                <Setter Property="Template">
                    <Setter.Value>
                        <ControlTemplate TargetType="ScrollBar">
                            <Track x:Name="PART_Track" IsDirectionReversed="True">
                                <Track.Thumb>
                                    <Thumb>
                                        <Thumb.Template>
                                            <ControlTemplate TargetType="Thumb">
                                                <Border CornerRadius="3" Background="#3A4766" Margin="1,2"/>
                                            </ControlTemplate>
                                        </Thumb.Template>
                                    </Thumb>
                                </Track.Thumb>
                            </Track>
                        </ControlTemplate>
                    </Setter.Value>
                </Setter>
            </Style>
        </Border.Resources>

        <Grid>
            <Grid.RowDefinitions>
                <RowDefinition Height="152"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="*"/>
                <RowDefinition Height="Auto"/>
            </Grid.RowDefinitions>

            <Border Grid.Row="0" CornerRadius="13,13,0,0" ClipToBounds="True">
                <Border.Background>
                    <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                        <GradientStop Color="#271136" Offset="0.0"/>
                        <GradientStop Color="#14182D" Offset="0.55"/>
                        <GradientStop Color="#0D2029" Offset="1.0"/>
                    </LinearGradientBrush>
                </Border.Background>
                <Grid x:Name="DragHeader">
                    <Image x:Name="imgHeroBg" Stretch="UniformToFill" Opacity="0.65" RenderOptions.BitmapScalingMode="HighQuality"/>
                    <Rectangle>
                        <Rectangle.Fill>
                            <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
                                <GradientStop Color="#2E090B14" Offset="0.0"/>
                                <GradientStop Color="#88100E1D" Offset="0.56"/>
                                <GradientStop Color="#FF0C0F18" Offset="1.0"/>
                            </LinearGradientBrush>
                        </Rectangle.Fill>
                    </Rectangle>
                    <Rectangle>
                        <Rectangle.Fill>
                            <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                                <GradientStop Color="#C40C0F18" Offset="0.0"/>
                                <GradientStop Color="#1A0C0F18" Offset="0.55"/>
                                <GradientStop Color="#550C0F18" Offset="1.0"/>
                            </LinearGradientBrush>
                        </Rectangle.Fill>
                    </Rectangle>
                    <Border Height="2.5" VerticalAlignment="Top">
                        <Border.Background>
                            <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                                <GradientStop Color="#FF3E8D" Offset="0.0"/>
                                <GradientStop Color="#FF8A4C" Offset="0.5"/>
                                <GradientStop Color="#00E5C0" Offset="1.0"/>
                            </LinearGradientBrush>
                        </Border.Background>
                    </Border>

                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,10,12,0">
                        <Button x:Name="btnMin" Content="—" Width="30" Height="26" Background="#55121726" Foreground="#D4DDF2" BorderThickness="0" FontSize="11.5" Cursor="Hand" Margin="0,0,4,0">
                            <Button.Template>
                                <ControlTemplate TargetType="Button">
                                    <Border x:Name="b" CornerRadius="6" Background="{TemplateBinding Background}">
                                        <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <ControlTemplate.Triggers>
                                        <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#AA28324D"/></Trigger>
                                    </ControlTemplate.Triggers>
                                </ControlTemplate>
                            </Button.Template>
                        </Button>
                        <Button x:Name="btnClose" Content="✕" Width="30" Height="26" Background="#55121726" Foreground="#D4DDF2" BorderThickness="0" FontSize="12" Cursor="Hand">
                            <Button.Template>
                                <ControlTemplate TargetType="Button">
                                    <Border x:Name="b" CornerRadius="6" Background="{TemplateBinding Background}">
                                        <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <ControlTemplate.Triggers>
                                        <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#CCDF305C"/></Trigger>
                                    </ControlTemplate.Triggers>
                                </ControlTemplate>
                            </Button.Template>
                        </Button>
                    </StackPanel>

                    <Grid Margin="22,12,22,12" VerticalAlignment="Bottom">
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                        </Grid.RowDefinitions>
                        <Grid Grid.Row="0" Margin="0,0,0,10">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <Image x:Name="imgLogo" Grid.Column="0" Height="54" Stretch="Uniform" VerticalAlignment="Center" Margin="0,0,14,0" RenderOptions.BitmapScalingMode="HighQuality"/>
                            <TextBlock x:Name="txtLogoFallback" Grid.Column="0" Text="ReVIctory RU" FontFamily="Segoe UI Black" FontSize="30" Foreground="#FF3E8D" VerticalAlignment="Center" Margin="0,0,14,0" Visibility="Collapsed"/>
                            <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                    <Border CornerRadius="5" Background="#CC10282A" BorderBrush="#00CFAF" BorderThickness="1" Padding="8,2">
                                        <TextBlock Text="v65.10 GOLD PGO · record_room 40k + PS5 Pro + RCAS + AMD Wave32 #146" FontFamily="Segoe UI Semibold" FontSize="11" Foreground="#00F0C8"/>
                                    </Border>
                                </StackPanel>
                                <TextBlock x:Name="lblHw" Text="Определение оборудования..." FontFamily="Segoe UI" FontSize="12" Foreground="#DCE4F5" Margin="0,5,0,0" TextTrimming="CharacterEllipsis"/>
                            </StackPanel>
                        </Grid>

                        <UniformGrid Grid.Row="1" Columns="3">
                            <Border x:Name="pillCache" CornerRadius="8" Background="#CC121725" BorderBrush="#2B3650" BorderThickness="1" Padding="10,6" Margin="0,0,7,0" Cursor="Hand" ToolTip="Нажми для прогрева кэша под выбранный режим">
                                <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                    <Ellipse x:Name="dotCache" Width="7" Height="7" Fill="#8A96B4" Margin="0,0,7,0"/>
                                    <TextBlock x:Name="txtCache" Text="Кэш: проверка..." FontFamily="Segoe UI Semibold" FontSize="11.5" Foreground="#C4CEE4" TextTrimming="CharacterEllipsis"/>
                                </StackPanel>
                            </Border>
                            <Border x:Name="pillHvci" CornerRadius="8" Background="#CC121725" BorderBrush="#2B3650" BorderThickness="1" Padding="10,6" Margin="3.5,0,3.5,0" Cursor="Hand" ToolTip="Изоляция ядра (HVCI / VBS)">
                                <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                    <Ellipse x:Name="dotHvci" Width="7" Height="7" Fill="#8A96B4" Margin="0,0,7,0"/>
                                    <TextBlock x:Name="txtHvci" Text="HVCI / VBS: проверка..." FontFamily="Segoe UI Semibold" FontSize="11.5" Foreground="#C4CEE4" TextTrimming="CharacterEllipsis"/>
                                </StackPanel>
                            </Border>
                            <Border x:Name="pillBgVram" CornerRadius="8" Background="#CC121725" BorderBrush="#2B3650" BorderThickness="1" Padding="10,3" Margin="7,0,0,0">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <Ellipse x:Name="dotBgVram" Grid.Column="0" Width="7" Height="7" Fill="#00E5C0" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                    <TextBlock x:Name="txtBgVram" Grid.Column="1" Text="DXR 1.1 Ready" FontFamily="Segoe UI Semibold" FontSize="11.5" Foreground="#C4CEE4" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                                    <Button x:Name="btnBgVramToggle" Grid.Column="2" Content="Вырубить" Height="22" Padding="8,0" FontSize="11" Style="{StaticResource ToolBtn}" Margin="6,0,0,0" Visibility="Collapsed"/>
                                </Grid>
                            </Border>
                        </UniformGrid>
                    </Grid>
                </Grid>
            </Border>

            <Border Grid.Row="1" Background="#101420" BorderBrush="#1E2538" BorderThickness="0,1,0,1" Padding="22,7">
                <Grid>
                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Left">
                        <Button x:Name="tabHome" Content="Главная" Style="{StaticResource NavTab}" Margin="0,0,4,0"/>
                        <Button x:Name="tabGraphics" Content="Графика" Style="{StaticResource NavTab}" Margin="0,0,4,0"/>
                        <Button x:Name="tabSystem" Content="Система" Style="{StaticResource NavTab}"/>
                    </StackPanel>
                    <TextBlock x:Name="txtLiveSummary" HorizontalAlignment="Right" VerticalAlignment="Center"
                               FontFamily="Segoe UI" FontSize="11.5" Foreground="#8391AD" TextTrimming="CharacterEllipsis" MaxWidth="460"/>
                </Grid>
            </Border>

            <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="22,16,18,12">
            <Grid>
                <StackPanel x:Name="pageHome" Visibility="Visible">
                    <TextBlock Text="РЕЖИМ" FontFamily="Segoe UI Semibold" FontSize="10.5" Foreground="#00D9B5" Margin="0,0,0,8"/>
                    <UniformGrid Columns="3" Margin="0,0,0,16">
                        <Button x:Name="btnPresetFps" Style="{StaticResource PresetCard}" Margin="0,0,8,0">
                            <StackPanel>
                                <TextBlock Text="Макс FPS" FontFamily="Segoe UI Bold" FontSize="13.5" Foreground="#FFFFFF"/>
                                <TextBlock Text="No-RT · макс плавность" FontSize="11.5" Foreground="#8A96B4" Margin="0,3,0,0"/>
                            </StackPanel>
                        </Button>
                        <Button x:Name="btnPresetRt" Style="{StaticResource PresetCard}" Margin="4,0,4,0">
                            <StackPanel>
                                <TextBlock Text="Ray Tracing" FontFamily="Segoe UI Bold" FontSize="13.5" Foreground="#FFFFFF"/>
                                <TextBlock Text="DXR 1.1 · свет и отражения" FontSize="11.5" Foreground="#8A96B4" Margin="0,3,0,0"/>
                            </StackPanel>
                        </Button>
                        <Button x:Name="btnPresetUltra" Style="{StaticResource PresetCard}" Margin="8,0,0,0">
                            <StackPanel>
                                <TextBlock Text="Ультра" FontFamily="Segoe UI Bold" FontSize="13.5" Foreground="#FFFFFF"/>
                                <TextBlock Text="LOD 1.0 · тени 2K · макс чёткость" FontSize="11.5" Foreground="#8A96B4" Margin="0,3,0,0"/>
                            </StackPanel>
                        </Button>
                    </UniformGrid>

                    <TextBlock Text="ЭКРАН" FontFamily="Segoe UI Semibold" FontSize="10.5" Foreground="#00D9B5" Margin="0,0,0,8"/>
                    <UniformGrid Columns="4" Margin="0,0,0,16">
                        <Button x:Name="btnProfUltrawide" Style="{StaticResource ProfileBtn}" Margin="0,0,8,0">
                            <StackPanel>
                                <TextBlock Text="Монитор 21:9" FontFamily="Segoe UI Semibold" FontSize="12.5" HorizontalAlignment="Center"/>
                                <TextBlock Text="3440×1440" FontSize="11" Opacity="0.7" HorizontalAlignment="Center" Margin="0,2,0,0"/>
                            </StackPanel>
                        </Button>
                        <Button x:Name="btnProfTv4k" Style="{StaticResource ProfileBtn}" Margin="4,0,4,0">
                            <StackPanel>
                                <TextBlock Text="ТВ · Apollo 4K" FontFamily="Segoe UI Semibold" FontSize="12.5" HorizontalAlignment="Center"/>
                                <TextBlock Text="3840×2160" FontSize="11" Opacity="0.7" HorizontalAlignment="Center" Margin="0,2,0,0"/>
                            </StackPanel>
                        </Button>
                        <Button x:Name="btnProf2k" Style="{StaticResource ProfileBtn}" Margin="4,0,4,0">
                            <StackPanel>
                                <TextBlock Text="Монитор 2K" FontFamily="Segoe UI Semibold" FontSize="12.5" HorizontalAlignment="Center"/>
                                <TextBlock Text="2560×1440" FontSize="11" Opacity="0.7" HorizontalAlignment="Center" Margin="0,2,0,0"/>
                            </StackPanel>
                        </Button>
                        <Button x:Name="btnProf1080p" Style="{StaticResource ProfileBtn}" Margin="8,0,0,0">
                            <StackPanel>
                                <TextBlock Text="Full HD" FontFamily="Segoe UI Semibold" FontSize="12.5" HorizontalAlignment="Center"/>
                                <TextBlock Text="1920×1080" FontSize="11" Opacity="0.7" HorizontalAlignment="Center" Margin="0,2,0,0"/>
                            </StackPanel>
                        </Button>
                    </UniformGrid>

                    <TextBlock Text="БЫСТРЫЕ ОПЦИИ" FontFamily="Segoe UI Semibold" FontSize="10.5" Foreground="#00D9B5" Margin="0,0,0,8"/>
                    <WrapPanel Orientation="Horizontal">
                        <CheckBox x:Name="chkHwRt" Content="Ray Tracing (DXR)" Style="{StaticResource RtToggleTile}"
                                  ToolTip="Аппаратный DXR 1.1 Ray Tracing (автопрогрев RT-кэша встроен)."/>
                        <CheckBox x:Name="chkFg" Content="FrameGen (×2)" Style="{StaticResource ToggleTile}"
                                  ToolTip="Генерация кадров: FSR FG на AMD/RTX 30, DLSS FG на RTX 40/50."/>
                        <CheckBox x:Name="chkHdr" Content="HDR10" Style="{StaticResource ToggleTile}"
                                  ToolTip="HDR10 с авто-подстройкой (только для HDR600+/OLED; на HDR400 лучше Выкл, чтобы не темнить тени; на ТВ 4K выкл авто)."/>
                        <CheckBox x:Name="chkDirectMouse" Content="ПК-мышь 1:1 + Карта" Style="{StaticResource ToggleTile}"
                                  ToolTip="Прямая камера мышью, перетаскивание/зум карты, управление W/S."/>
                        <CheckBox x:Name="chkSkipIntro" Content="Пропуск интро" Style="{StaticResource ToggleTile}"/>
                    </WrapPanel>
                </StackPanel>

                <StackPanel x:Name="pageGraphics" Visibility="Collapsed">
                    <Border CornerRadius="11" Background="#121725" BorderBrush="#232C42" BorderThickness="1" Padding="16,14" Margin="0,0,0,12">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="16"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="12"/>
                                <RowDefinition Height="Auto"/>
                            </Grid.RowDefinitions>

                            <StackPanel Grid.Row="0" Grid.Column="0">
                                <TextBlock Text="Апскейлер" FontSize="12" Foreground="#94A1BE" Margin="0,0,0,5"/>
                                <ComboBox x:Name="cmbUpscaler">
                                    <ComboBoxItem Content="FSR 4.1.2 (RDNA 4 / RDNA 3 INT8 — макс чёткость)"/>
                                    <ComboBoxItem Content="FSR 3.1.6 (быстрый / FG ×2 на RTX 30)"/>
                                    <ComboBoxItem Content="NVIDIA DLSS 4 Preset K (FG на RTX 40/50)"/>
                                    <ComboBoxItem Content="Натив 1080p (без апскейла)"/>
                                </ComboBox>
                            </StackPanel>

                            <StackPanel Grid.Row="0" Grid.Column="2">
                                <TextBlock Text="Масштаб рендера" FontSize="12" Foreground="#94A1BE" Margin="0,0,0,5"/>
                                <ComboBox x:Name="cmbScale">
                                    <ComboBoxItem Content="0.75 — Баланс (рекомендуется)"/>
                                    <ComboBoxItem Content="0.67 — Макс FPS / 4K ТВ / 12 ГБ VRAM"/>
                                    <ComboBoxItem Content="0.85 — Ультра-чёткость"/>
                                    <ComboBoxItem Content="1.00 — Натив AA (без даунскейла)"/>
                                </ComboBox>
                            </StackPanel>

                            <StackPanel Grid.Row="2" Grid.Column="0">
                                <TextBlock Text="Дальность / LOD (нагрузка на CPU)" FontSize="12" Foreground="#94A1BE" Margin="0,0,0,5"/>
                                <ComboBox x:Name="cmbLod">
                                    <ComboBoxItem Content="Ультра (1.0 + тени 2K)"/>
                                    <ComboBoxItem Content="Стандарт (1.0 — без LOD)"/>
                                    <ComboBoxItem Content="Mild (0.75 + cull 1.6 — баланс FPS)"/>
                                    <ComboBoxItem Content="City (0.50 — плотный город)"/>
                                    <ComboBoxItem Content="Hydra (0.35)"/>
                                    <ComboBoxItem Content="Low (0.25 — 6 ядер)"/>
                                    <ComboBoxItem Content="PS5 Pro (Ultra/High — как в VODKA 0.8)"/>
                                </ComboBox>
                            </StackPanel>

                            <StackPanel Grid.Row="2" Grid.Column="2">
                                <TextBlock Text="Экономия VRAM (MIP_DROP)" FontSize="12" Foreground="#94A1BE" Margin="0,0,0,5"/>
                                <ComboBox x:Name="cmbMipDrop">
                                    <ComboBoxItem Content="Авто (≤12 ГБ VRAM)"/>
                                    <ComboBoxItem Content="Выкл — полные текстуры"/>
                                    <ComboBoxItem Content="Вкл — экономия ~2 ГБ VRAM"/>
                                </ComboBox>
                            </StackPanel>
                        </Grid>
                    </Border>

                    <Border CornerRadius="11" Background="#121725" BorderBrush="#232C42" BorderThickness="1" Padding="16,14">
                        <StackPanel>
                            <TextBlock Text="ДОПОЛНИТЕЛЬНО" FontFamily="Segoe UI Semibold" FontSize="10.5" Foreground="#00D9B5" Margin="0,0,0,10"/>
                            <WrapPanel Orientation="Horizontal">
                                <CheckBox x:Name="chkAsyncFg" Content="Async FG (RDNA 4)" Style="{StaticResource ToggleTile}"/>
                                <CheckBox x:Name="chkBorderless" Content="Без рамок" Style="{StaticResource ToggleTile}"/>
                                <CheckBox x:Name="chkLowVol" Content="Лёгкий туман" Style="{StaticResource ToggleTile}"/>
                                <CheckBox x:Name="chkCpuTurbo" Content="CPU-турбо теней" Style="{StaticResource ToggleTile}"
                                          ToolTip="2 каскада теней, без тесселяции деревьев, LOD 0.6 — разгружает 6–8 ядерные CPU."/>
                                <CheckBox x:Name="chkCas" Content="Чёткость FSR RCAS" Style="{StaticResource ToggleTile}"
                                          ToolTip="Аппаратный FSR RCAS шарпенинг 0.35 (убирает мыло апскейла в 3D, не трогает текст и HUD; Выкл = 0)."/>
                                <CheckBox x:Name="chkMipBias" Content="Чёткие текстуры (MIP)" Style="{StaticResource ToggleTile}"
                                          ToolTip="VICTORY_MIP_BIAS=auto-soft — компенсирует размытие текстур при апскейле FSR без мерцания (заменяет консольный LOD bias)."/>
                                <CheckBox x:Name="chkNightLift" Content="Ночной свет теней" Style="{StaticResource ToggleTile}"
                                          ToolTip="Мягкий ночной shadow-lift 0.35 (высветляет глухие тени ночью, днём не влияет)."/>
                                <CheckBox x:Name="chkCompactHud" Content="Компактный HUD (85%)" Style="{StaticResource ToggleTile}"
                                          ToolTip="VICTORY_HUD_SCALE=0.85 — делает мини-карту и интерфейс аккуратнее на 21:9 и 2K."/>
                                <CheckBox x:Name="chkReverbBypass" Content="Байпас реверб (CPU)" Style="{StaticResource ToggleTile}"
                                          ToolTip="VICTORY_REVERB_BYPASS=1 — отключает тяжёлую CPU-свёртку эха (+1% Low в No-RT, экономит процессор)."/>
                                <CheckBox x:Name="chkSplitUi1440" Content="4K UI на 1440p" Style="{StaticResource ToggleTile}"
                                          ToolTip="VICTORY_SPLIT_UI_4K=1 для профиля 2K (2560×1440): чёткий 4K-интерфейс поверх сцены 1440p (#403)."/>
                                <CheckBox x:Name="chkSmoothSteering" Content="Плавный руль (A/D)" Style="{StaticResource ToggleTile}"
                                          ToolTip="VICTORY_SMOOTH_STEERING=1 — плавный прогрессивный поворот руля с клавиатуры (120 мс нарастание, быстрый возврат в центр, без резких рывков, #4329)."/>
                            </WrapPanel>
                        </StackPanel>
                    </Border>
                </StackPanel>

                <StackPanel x:Name="pageSystem" Visibility="Collapsed">
                    <Border CornerRadius="11" Background="#121725" BorderBrush="#232C42" BorderThickness="1" Padding="14,9" Margin="0,0,0,8">
                        <StackPanel>
                            <TextBlock Text="ПУТЬ К ИГРЕ" FontFamily="Segoe UI Semibold" FontSize="10.5" Foreground="#00D9B5" Margin="0,0,0,6"/>
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="Auto"/>
                                </Grid.ColumnDefinitions>
                                <Border Grid.Column="0" CornerRadius="8" Background="#181F30" BorderBrush="#2D3750" BorderThickness="1" Padding="10,0" Height="32">
                                    <TextBox x:Name="txtGameExe" IsReadOnly="True" Background="Transparent" Foreground="#E4EAF7" BorderThickness="0" VerticalAlignment="Center" FontSize="12"/>
                                </Border>
                                <Button x:Name="btnBrowse" Grid.Column="1" Content="Выбрать..." Style="{StaticResource ToolBtn}" Margin="10,0,0,0" Width="104"/>
                            </Grid>
                        </StackPanel>
                    </Border>

                    <Border CornerRadius="11" Background="#111A28" BorderBrush="#1F4A4F" BorderThickness="1" Padding="14,9" Margin="0,0,0,8">
                        <StackPanel>
                            <StackPanel Orientation="Horizontal" Margin="0,0,0,7">
                                <TextBlock Text="АВТОБЕНЧ (MOTEL + DOWNTOWN · 12:00)" FontFamily="Segoe UI Semibold" FontSize="10.5" Foreground="#00F0C8" VerticalAlignment="Center"/>
                                <TextBlock Text="  ·  idle 10с + езда 12с · FPS, 1% low, p99, фризы + ссылка gofile" FontSize="10.5" Foreground="#7FA2B0" VerticalAlignment="Center"/>
                            </StackPanel>
                            <WrapPanel Orientation="Horizontal">
                                <Button x:Name="btnBenchCurrent" Content="▶ Бенч (текущие)" Style="{StaticResource ToolBtn}" Margin="0,0,8,0"/>
                                <Button x:Name="btnBenchRtAb" Content="▶ A/B: No-RT vs DXR RT" Style="{StaticResource ToolBtn}" Margin="0,0,8,0"/>
                                <Button x:Name="btnBenchScaleAb" Content="▶ A/B: Масштаб (Scale)" Style="{StaticResource ToolBtn}" Margin="0,0,8,0"/>
                                <Button x:Name="btnBenchLast" Content="Последний отчёт" Style="{StaticResource ToolBtn}" Margin="0,0,0,0"/>
                            </WrapPanel>
                        </StackPanel>
                    </Border>

                    <Border CornerRadius="11" Background="#121725" BorderBrush="#232C42" BorderThickness="1" Padding="14,9">
                        <StackPanel>
                            <TextBlock Text="КЭШ И УТИЛИТЫ" FontFamily="Segoe UI Semibold" FontSize="10.5" Foreground="#00D9B5" Margin="0,0,0,7"/>
                            <WrapPanel Orientation="Horizontal">
                                <Button x:Name="btnWarm" Content="Прогреть кэш" Style="{StaticResource ToolBtn}" Margin="0,0,8,6"/>
                                <Button x:Name="btnWarmBoth" Content="Прогреть оба (No-RT + RT)" Style="{StaticResource ToolBtn}" Margin="0,0,8,6"/>
                                <Button x:Name="btnHvci" Content="HVCI / VBS" Style="{StaticResource ToolBtn}" Margin="0,0,8,6"/>
                                <Button x:Name="btnRxTweaks" Content="Твики травы/теней" Style="{StaticResource ToolBtn}" Margin="0,0,8,6"/>
                                <Button x:Name="btnApollo" Content="Добавить в Apollo" Style="{StaticResource ToolBtn}" Margin="0,0,8,6"/>
                                <Button x:Name="btnLog" Content="Последний лог" Style="{StaticResource ToolBtn}" Margin="0,0,8,6"/>
                                <Button x:Name="btnOpenLogs" Content="Папка логов" Style="{StaticResource ToolBtn}" Margin="0,0,8,6"/>
                                <Button x:Name="btnShortcut" Content="Ярлык на рабочий стол" Style="{StaticResource ToolBtn}" Margin="0,0,0,6"/>
                            </WrapPanel>
                        </StackPanel>
                    </Border>
                </StackPanel>
            </Grid>
            </ScrollViewer>

            <Border Grid.Row="3" CornerRadius="0,0,13,13" Background="#101420" BorderBrush="#1F273B" BorderThickness="0,1,0,0" Padding="22,12">
                <Grid>
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="Auto"/>
                        <ColumnDefinition Width="Auto"/>
                    </Grid.ColumnDefinitions>

                    <StackPanel Grid.Column="0" VerticalAlignment="Center" Margin="0,0,14,0">
                        <TextBlock x:Name="lblStatus" Text="Готов к запуску" FontFamily="Segoe UI Semibold" FontSize="12" Foreground="#94A1BE" TextTrimming="CharacterEllipsis"/>
                        <ProgressBar x:Name="progress" IsIndeterminate="False" Height="4" Margin="0,6,0,0" Foreground="#00E5C0" Background="#1D2436" BorderThickness="0" Visibility="Collapsed"/>
                    </StackPanel>

                    <Button x:Name="btnPlayTv" Grid.Column="1" Content="ТВ (Apollo 4K)" Height="44" Padding="16,0" Margin="0,0,10,0"
                            Foreground="#00F0C8" FontFamily="Segoe UI Semibold" FontSize="12.5" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border x:Name="bd" CornerRadius="10" Background="#102629" BorderBrush="#00C4A7" BorderThickness="1.2" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                                <ControlTemplate.Triggers>
                                    <Trigger Property="IsMouseOver" Value="True">
                                        <Setter TargetName="bd" Property="Background" Value="#17383C"/>
                                    </Trigger>
                                    <Trigger Property="IsEnabled" Value="False">
                                        <Setter Property="Opacity" Value="0.45"/>
                                    </Trigger>
                                </ControlTemplate.Triggers>
                            </ControlTemplate>
                        </Button.Template>
                    </Button>

                    <Button x:Name="btnPlay" Grid.Column="2" Height="44" MinWidth="195" Padding="20,0"
                            Foreground="#FFFFFF" FontFamily="Segoe UI Bold" FontSize="14.5" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border x:Name="bd" CornerRadius="10" BorderBrush="#FF7AA8" BorderThickness="1" Padding="{TemplateBinding Padding}">
                                    <Border.Background>
                                        <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                                            <GradientStop Color="#FF2A85" Offset="0.0"/>
                                            <GradientStop Color="#FF6D4F" Offset="1.0"/>
                                        </LinearGradientBrush>
                                    </Border.Background>
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                                <ControlTemplate.Triggers>
                                    <Trigger Property="IsMouseOver" Value="True">
                                        <Setter TargetName="bd" Property="Opacity" Value="0.92"/>
                                    </Trigger>
                                    <Trigger Property="IsEnabled" Value="False">
                                        <Setter Property="Opacity" Value="0.42"/>
                                    </Trigger>
                                </ControlTemplate.Triggers>
                            </ControlTemplate>
                        </Button.Template>
                        <TextBlock x:Name="txtPlayBtn" Text="▶  ИГРАТЬ" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                    </Button>
                </Grid>
            </Border>
        </Grid>
    </Border>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$win = [Windows.Markup.XamlReader]::Load($reader)

$icoPath = Find-IconPath
if ($icoPath -and $icoPath.EndsWith('.ico')) {
    try { $win.Icon = [System.Windows.Media.Imaging.BitmapFrame]::Create([Uri]$icoPath) } catch {}
}

$ui = @{}
foreach ($name in @(
    'DragHeader','btnMin','btnClose','imgHeroBg','imgLogo','txtLogoFallback','lblHw',
    'pillCache','dotCache','txtCache','pillHvci','dotHvci','txtHvci','pillBgVram','dotBgVram','txtBgVram','btnBgVramToggle',
    'tabHome','tabGraphics','tabSystem','txtLiveSummary',
    'pageHome','pageGraphics','pageSystem',
    'btnPresetFps','btnPresetRt','btnPresetUltra',
    'btnProfUltrawide','btnProfTv4k','btnProf2k','btnProf1080p',
    'chkHwRt','chkFg','chkHdr','chkDirectMouse','chkSkipIntro',
    'cmbUpscaler','cmbScale','cmbLod','cmbMipDrop',
    'chkAsyncFg','chkBorderless','chkLowVol','chkCpuTurbo','chkCas','chkMipBias','chkNightLift','chkCompactHud','chkReverbBypass','chkSplitUi1440','chkSmoothSteering',
    'txtGameExe','btnBrowse','btnWarm','btnWarmBoth','btnHvci','btnRxTweaks','btnApollo','btnLog','btnOpenLogs','btnShortcut',
    'btnBenchCurrent','btnBenchRtAb','btnBenchScaleAb','btnBenchLast',
    'lblStatus','progress','btnPlay','txtPlayBtn','btnPlayTv'
)) { $ui[$name] = $win.FindName($name) }

# Optional custom background/logo from assets/ (clean neon fallback by default)
$bgImg = Load-BitmapImage (Find-AssetFile 'background.jpg')
if ($bgImg) { $ui.imgHeroBg.Source = $bgImg }
$logoImg = Load-BitmapImage (Find-AssetFile 'logo.png')
if ($logoImg) {
    $ui.imgLogo.Source = $logoImg
    $ui.txtLogoFallback.Visibility = 'Collapsed'
} else {
    $ui.imgLogo.Visibility = 'Collapsed'
    $ui.txtLogoFallback.Visibility = 'Visible'
}

$ui.lblHw.Text = "{0} ({1} пот.)  ·  {2} ГБ RAM  ·  {3} ({4} ГБ VRAM)  ·  {5}×{6}" -f $hw.CpuName, $hw.LogicalCores, $hw.RamGb, $hw.GpuName, $hw.VramGb, $hw.ScreenWidth, $hw.ScreenHeight

$ui.DragHeader.Add_MouseLeftButtonDown({ if ($_.ButtonState -eq 'Pressed') { $win.DragMove() } })
$ui.btnMin.Add_Click({ $win.WindowState = 'Minimized' })
$ui.btnClose.Add_Click({ $win.Close() })

$script:loadingUi = $false
$script:hvciState = $null
$script:activeTab = 'home'

function Set-Status([string]$text, [string]$hex = '#98A5C2') {
    $ui.lblStatus.Text = $text
    $ui.lblStatus.Foreground = BrushHex $hex
    [System.Windows.Threading.Dispatcher]::CurrentDispatcher.Invoke([Action]{}, [System.Windows.Threading.DispatcherPriority]::Background)
}

function Set-Busy([bool]$busy, [string]$text) {
    $ui.btnPlay.IsEnabled = (-not $busy)
    $ui.btnPlayTv.IsEnabled = (-not $busy)
    $ui.btnWarm.IsEnabled = (-not $busy)
    $ui.btnWarmBoth.IsEnabled = (-not $busy)
    $ui.btnBenchCurrent.IsEnabled = (-not $busy)
    $ui.btnBenchRtAb.IsEnabled = (-not $busy)
    $ui.btnBenchScaleAb.IsEnabled = (-not $busy)
    $ui.btnBgVramToggle.IsEnabled = (-not $busy)
    $ui.progress.IsIndeterminate = $busy
    $ui.progress.Visibility = $(if ($busy) { 'Visible' } else { 'Collapsed' })
    Set-Status $text $(if ($busy) { '#FFB347' } else { '#98A5C2' })
}

function Set-ActiveTab([string]$tab) {
    $script:activeTab = $tab
    $ui.pageHome.Visibility     = $(if ($tab -eq 'home')     { 'Visible' } else { 'Collapsed' })
    $ui.pageGraphics.Visibility = $(if ($tab -eq 'graphics') { 'Visible' } else { 'Collapsed' })
    $ui.pageSystem.Visibility   = $(if ($tab -eq 'system')   { 'Visible' } else { 'Collapsed' })

    foreach ($pair in @(@($ui.tabHome, 'home'), @($ui.tabGraphics, 'graphics'), @($ui.tabSystem, 'system'))) {
        $btn = $pair[0]; $isOn = ($pair[1] -eq $tab)
        if ($isOn) {
            $btn.Background = BrushHex '#26142D'
            $btn.Foreground = BrushHex '#FFFFFF'
        } else {
            $btn.Background = [System.Windows.Media.Brushes]::Transparent
            $btn.Foreground = BrushHex '#8F9CBA'
        }
    }
}

function Style-ProfileBtn($btn, [bool]$active) {
    if ($active) {
        $btn.Background = BrushHex '#2E132A'
        $btn.BorderBrush = BrushHex '#FF3E8D'
        $btn.BorderThickness = New-Object System.Windows.Thickness(1.8)
        $btn.Foreground = BrushHex '#FFFFFF'
    } else {
        $btn.Background = BrushHex '#131826'
        $btn.BorderBrush = BrushHex '#252E45'
        $btn.BorderThickness = New-Object System.Windows.Thickness(1.1)
        $btn.Foreground = BrushHex '#BAC4DC'
    }
}

function Style-PresetCard($btn, [bool]$active, [string]$accentHex) {
    if ($active) {
        $btn.Background = BrushHex '#1C162B'
        $btn.BorderBrush = BrushHex $accentHex
        $btn.BorderThickness = New-Object System.Windows.Thickness(1.8)
    } else {
        $btn.Background = BrushHex '#131826'
        $btn.BorderBrush = BrushHex '#252E45'
        $btn.BorderThickness = New-Object System.Windows.Thickness(1.2)
    }
}

function Update-LiveSummary {
    $res = switch ($cfg.DisplayProfile) {
        'ultrawide' { '3440×1440 (21:9)' }
        'tv4k'      { '3840×2160 (ТВ 4K)' }
        '2k'        { '2560×1440 (2K)' }
        default     { '1920×1080 (+4K UI)' }
    }
    $up = switch ($cfg.Upscaler) {
        'dlss'   { if ($hw.IsNvidia) { "DLSS 4 K ($($cfg.Scale))" } else { "FSR 3.1.6 ($($cfg.Scale))" } }
        'fsr3'   { "FSR 3.1.6 ($($cfg.Scale))" }
        'native' { 'Натив 1080p' }
        default  { if ($hw.IsNvidia) { "FSR 3.1.6 ($($cfg.Scale))" } else { "FSR 4.1.2 ($($cfg.Scale))" } }
    }
    $fg = if ($cfg.FrameGen) {
        if ($cfg.Upscaler -eq 'dlss' -and $hw.IsNvidia40Plus) { 'DLSS FG ×2' }
        elseif ($cfg.AsyncFrameGen -and -not $hw.IsNvidia) { 'Async FG ×2' }
        else { 'FSR FG ×2' }
    } else { 'FG Выкл' }
    $rt = if ($cfg.HwRt) { 'DXR 1.1 RT' } else { 'No-RT' }
    $hdr = if ($cfg.Hdr -and $cfg.DisplayProfile -ne 'tv4k') { ' · HDR10' } else { '' }
    $ui.txtLiveSummary.Text = "$res · $up · $fg · $rt$hdr"
    $ui.txtPlayBtn.Text = $(if ($cfg.HwRt) { '▶  ИГРАТЬ · DXR RT' } else { '▶  ИГРАТЬ' })

    Style-PresetCard $ui.btnPresetFps   ((-not $cfg.HwRt) -and ($cfg.LodPreset -ne 'ultra')) '#00E5C0'
    Style-PresetCard $ui.btnPresetRt    ([bool]$cfg.HwRt)                                   '#FF3E8D'
    Style-PresetCard $ui.btnPresetUltra ((-not $cfg.HwRt) -and ($cfg.LodPreset -eq 'ultra')) '#FFB347'
}

function Refresh-CachePillOnly {
    if (-not $victoryExe) {
        $ui.txtCache.Text = 'victory.exe не найден'
        $ui.txtCache.Foreground = BrushHex '#FF6B6B'
        $ui.dotCache.Fill = BrushHex '#FF6B6B'
        return
    }
    $tag = if ($cfg.HwRt) { 'Кэш RT' } else { 'Кэш No-RT' }
    $envMap = Build-EnvMap $cfg $hw (Is-BgVramRunning)
    $ci = Check-Cache $victoryExe $envMap
    if ($ci.Checked) {
        if ($ci.ShadersFresh -and $ci.ShadersCount -gt 0 -and $ci.UsedMissing -eq 0 -and -not $ci.LibraryStale) {
            $ui.txtCache.Text = "$tag`: Готов ✓ ($($ci.ShadersCount))"
            $ui.txtCache.Foreground = BrushHex '#00F0C8'
            $ui.dotCache.Fill = BrushHex '#00E5C0'
            $ui.pillCache.BorderBrush = BrushHex '#1E4A45'
        } elseif (-not $ci.ShadersFresh -or $ci.ShadersCount -eq 0) {
            $ui.txtCache.Text = "$tag`: Перевод + прогрев v26"
            $ui.txtCache.Foreground = BrushHex '#FFB347'
            $ui.dotCache.Fill = BrushHex '#FFB347'
            $ui.pillCache.BorderBrush = BrushHex '#6B4E24'
        } elseif ($ci.LibraryStale) {
            $ui.txtCache.Text = "$tag`: Автопрогрев при старте (~30с)"
            $ui.txtCache.Foreground = BrushHex '#FFB347'
            $ui.dotCache.Fill = BrushHex '#FFB347'
            $ui.pillCache.BorderBrush = BrushHex '#6B4E24'
        } else {
            $ui.txtCache.Text = "$tag`: Догрев $($ci.UsedMissing) (~20с)"
            $ui.txtCache.Foreground = BrushHex '#FFB347'
            $ui.dotCache.Fill = BrushHex '#FFB347'
            $ui.pillCache.BorderBrush = BrushHex '#6B4E24'
        }
    } else {
        $ui.txtCache.Text = "$tag`: $($ci.Error)"
        $ui.txtCache.Foreground = BrushHex '#98A5C2'
        $ui.dotCache.Fill = BrushHex '#98A5C2'
    }
}

function Sync-ConfigToUI {
    $script:loadingUi = $true
    Style-ProfileBtn $ui.btnProfUltrawide ($cfg.DisplayProfile -eq 'ultrawide')
    Style-ProfileBtn $ui.btnProfTv4k      ($cfg.DisplayProfile -eq 'tv4k')
    Style-ProfileBtn $ui.btnProf2k        ($cfg.DisplayProfile -eq '2k')
    Style-ProfileBtn $ui.btnProf1080p     ($cfg.DisplayProfile -eq '1080p')

    $ui.cmbUpscaler.SelectedIndex = $(if ($cfg.Upscaler -eq 'fsr3') { 1 } elseif ($cfg.Upscaler -eq 'dlss') { 2 } elseif ($cfg.Upscaler -eq 'native') { 3 } else { 0 })
    $ui.cmbScale.SelectedIndex    = $(if ($cfg.Scale -eq '0.67') { 1 } elseif ($cfg.Scale -eq '0.85') { 2 } elseif ($cfg.Scale -eq '1.0') { 3 } else { 0 })
    $ui.cmbLod.SelectedIndex      = $(if ($cfg.LodPreset -eq 'ultra') { 0 } elseif ($cfg.LodPreset -eq 'mild') { 2 } elseif ($cfg.LodPreset -eq 'city') { 3 } elseif ($cfg.LodPreset -eq 'hydra') { 4 } elseif ($cfg.LodPreset -eq 'low') { 5 } elseif ($cfg.LodPreset -eq 'ps5pro') { 6 } else { 1 })
    $ui.cmbMipDrop.SelectedIndex  = $(if ($cfg.MipDropMode -eq 'off') { 1 } elseif ($cfg.MipDropMode -eq 'on') { 2 } else { 0 })

    $ui.chkFg.IsChecked          = [bool]$cfg.FrameGen
    $ui.chkAsyncFg.IsChecked     = [bool]$cfg.AsyncFrameGen
    $ui.chkHdr.IsChecked         = [bool]$cfg.Hdr
    $ui.chkSkipIntro.IsChecked   = [bool]$cfg.SkipIntro
    $ui.chkBorderless.IsChecked  = [bool]$cfg.Borderless
    $ui.chkLowVol.IsChecked      = [bool]$cfg.LowVolumetrics
    $ui.chkCpuTurbo.IsChecked    = [bool]$cfg.CpuTurbo
    $ui.chkDirectMouse.IsChecked = [bool]$cfg.DirectMouse
    $ui.chkHwRt.IsChecked        = [bool]$cfg.HwRt
    $ui.chkCas.IsChecked          = [bool]$cfg.CasSharpen
    $ui.chkMipBias.IsChecked      = [bool]$cfg.MipBias
    $ui.chkNightLift.IsChecked    = [bool]$cfg.NightShadowLift
    $ui.chkCompactHud.IsChecked   = [bool]$cfg.CompactHud
    $ui.chkReverbBypass.IsChecked = [bool]$cfg.ReverbBypass
    $ui.chkSplitUi1440.IsChecked  = [bool]$cfg.SplitUi1440p
    $ui.chkSmoothSteering.IsChecked = [bool]$cfg.SmoothSteering
        $ui.txtGameExe.Text          = $(if ($cfg.GameExe) { $cfg.GameExe } else { '(не выбран — нажми «Выбрать...»)' })
    $script:loadingUi = $false
    Update-LiveSummary
}

function Sync-UIToConfig([bool]$recheckCache = $false) {
    if ($script:loadingUi) { return }
    $cfg.Upscaler       = @('fsr4','fsr3','dlss','native')[$ui.cmbUpscaler.SelectedIndex]
    $cfg.Scale          = @('0.75','0.67','0.85','1.0')[$ui.cmbScale.SelectedIndex]
    $cfg.LodPreset      = @('ultra','off','mild','city','hydra','low','ps5pro')[$ui.cmbLod.SelectedIndex]
    $cfg.MipDropMode    = @('auto','off','on')[$ui.cmbMipDrop.SelectedIndex]
    $cfg.FrameGen       = ($ui.chkFg.IsChecked -eq $true)
    $cfg.AsyncFrameGen  = ($ui.chkAsyncFg.IsChecked -eq $true)
    $cfg.Hdr            = ($ui.chkHdr.IsChecked -eq $true)
    $cfg.SkipIntro      = ($ui.chkSkipIntro.IsChecked -eq $true)
    $cfg.Borderless     = ($ui.chkBorderless.IsChecked -eq $true)
    $cfg.LowVolumetrics = ($ui.chkLowVol.IsChecked -eq $true)
    $cfg.CpuTurbo       = ($ui.chkCpuTurbo.IsChecked -eq $true)
    $cfg.DirectMouse    = ($ui.chkDirectMouse.IsChecked -eq $true)
    $cfg.HwRt            = ($ui.chkHwRt.IsChecked -eq $true)
    $cfg.CasSharpen      = ($ui.chkCas.IsChecked -eq $true)
    $cfg.MipBias         = ($ui.chkMipBias.IsChecked -eq $true)
    $cfg.NightShadowLift = ($ui.chkNightLift.IsChecked -eq $true)
    $cfg.CompactHud      = ($ui.chkCompactHud.IsChecked -eq $true)
    $cfg.ReverbBypass    = ($ui.chkReverbBypass.IsChecked -eq $true)
    $cfg.SplitUi1440p    = ($ui.chkSplitUi1440.IsChecked -eq $true)
    $cfg.SmoothSteering  = ($ui.chkSmoothSteering.IsChecked -eq $true)
    Save-Config $cfg
    Update-LiveSummary
    if ($recheckCache) { Refresh-CachePillOnly }
}

function Refresh-Badges {
    $hasApollo = Is-ApolloInstalled
    $ui.btnApollo.Visibility = $(if ($hasApollo) { 'Visible' } else { 'Collapsed' })
    $ui.btnPlayTv.Visibility = $(if ($hasApollo -or $hw.IsUltrawide) { 'Visible' } else { 'Collapsed' })
    if ($hasApollo) {
        $inAp = Is-VictoryInApollo
        $ui.btnApollo.Content = $(if ($inAp) { 'Apollo: Добавлена ✓' } else { 'Добавить в Apollo' })
        $ui.btnApollo.Foreground = BrushHex $(if ($inAp) { '#00E5C0' } else { '#FFB347' })
    }

    $rxOn = Are-RxTweaksApplied
    $ui.btnRxTweaks.Content = $(if ($rxOn) { 'Твики травы: ВКЛ ✓' } else { 'Твики травы/теней' })
    $ui.btnRxTweaks.Foreground = BrushHex $(if ($rxOn) { '#00E5C0' } else { '#E7ECF8' })

    if (Is-BgVramInstalled) {
        $spOn = Is-BgVramRunning
        $ui.btnBgVramToggle.Visibility = 'Visible'
        if ($spOn) {
            $ui.txtBgVram.Text = 'VRAM занято'
            $ui.txtBgVram.Foreground = BrushHex '#FFB347'
            $ui.dotBgVram.Fill = BrushHex '#FFB347'
            $ui.btnBgVramToggle.Content = 'Вырубить'
            $ui.btnBgVramToggle.Foreground = BrushHex '#FF6B6B'
        } else {
            $ui.txtBgVram.Text = 'VRAM свободна ✓'
            $ui.txtBgVram.Foreground = BrushHex '#00F0C8'
            $ui.dotBgVram.Fill = BrushHex '#00E5C0'
            $ui.btnBgVramToggle.Content = 'Включить'
            $ui.btnBgVramToggle.Foreground = BrushHex '#00E5C0'
        }
    } else {
        $ui.btnBgVramToggle.Visibility = 'Collapsed'
        $ui.txtBgVram.Text = "DXR 1.1 RT Ready ✓ · $($hw.VramGb) ГБ"
        $ui.txtBgVram.Foreground = BrushHex '#00F0C8'
        $ui.dotBgVram.Fill = BrushHex '#00E5C0'
    }

    $hv = Get-HvciInfo
    $script:hvciState = $hv
    if ($hv.HvciLive) {
        $ui.txtHvci.Text = '⚠ HVCI + VBS ВКЛ (-20%)'
        $ui.txtHvci.Foreground = BrushHex '#FF6B6B'
        $ui.dotHvci.Fill = BrushHex '#FF6B6B'
        $ui.pillHvci.BorderBrush = BrushHex '#7A2B36'
        $ui.btnHvci.Content = 'Вырубить HVCI/VBS'
        $ui.btnHvci.Foreground = BrushHex '#FF6B6B'
    } elseif ($hv.VbsLive) {
        $ui.txtHvci.Text = 'HVCI выкл · VBS активен'
        $ui.txtHvci.Foreground = BrushHex '#FFB347'
        $ui.dotHvci.Fill = BrushHex '#FFB347'
        $ui.pillHvci.BorderBrush = BrushHex '#6B5125'
        $ui.btnHvci.Content = 'Вырубить VBS'
        $ui.btnHvci.Foreground = BrushHex '#FFB347'
    } else {
        $ui.txtHvci.Text = 'HVCI / VBS: Выкл ✓'
        $ui.txtHvci.Foreground = BrushHex '#00F0C8'
        $ui.dotHvci.Fill = BrushHex '#00E5C0'
        $ui.pillHvci.BorderBrush = BrushHex '#1E4A45'
        $ui.btnHvci.Content = 'HVCI / VBS ✓'
        $ui.btnHvci.Foreground = BrushHex '#00E5C0'
    }

    Refresh-CachePillOnly
}

function Show-HvciDialog {
    $hv = Get-HvciInfo
    $hl = if ($hv.HvciLive) { 'ВКЛ' } else { 'Выкл' }
    $vl = if ($hv.VbsLive)  { 'ВКЛ (активен гипервизор)' } else { 'Выкл' }
    $msg = "Сейчас в Windows:`n  • HVCI (Целостность памяти): $hl`n  • VBS (Виртуализация ядра):  $vl`n`nНажми «Да» — чтобы ВЫКЛЮЧИТЬ HVCI + VBS (реестр + bcdedit, макс FPS для ReVIctory).`nНажми «Нет» — чтобы ВКЛЮЧИТЬ HVCI + VBS обратно (FACEIT / Valorant / Docker).`nНажми «Отмена» — ничего не менять."
    $ans = [System.Windows.MessageBox]::Show($msg, 'Изоляция ядра (HVCI / VBS)', 'YesNoCancel', 'Question')
    if ($ans -eq 'Cancel') { return }
    $en = if ($ans -eq 'No') { 1 } else { 0 }
    try {
        $p = Start-Process -FilePath 'powershell.exe' -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ScriptPath`" -SetHvci -HvciEnable $en" -Verb RunAs -PassThru
        $p.WaitForExit()
        if ($p.ExitCode -eq 0) {
            $rb = [System.Windows.MessageBox]::Show("Настройки HVCI / VBS применены (реестр + bcdedit).`nПерезагрузить ПК прямо сейчас?", 'Готово', 'YesNo', 'Question')
            if ($rb -eq 'Yes') {
                Start-Process 'shutdown.exe' -ArgumentList '/r /t 3 /c "Применение настроек HVCI/VBS"' -WindowStyle Hidden
            }
            Refresh-Badges
        }
    } catch { Set-Status 'Отменено пользователем.' '#FFB347' }
}

function Pick-GameExe {
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Title = 'Выберите game_scarlett_master.exe из папки игры (Game)'
    $dlg.Filter = 'Title Executable (game_scarlett_master.exe)|game_scarlett_master.exe|All files (*.*)|*.*'
    if ($dlg.ShowDialog($win) -eq $true) {
        $cfg.GameExe = $dlg.FileName
        $ui.txtGameExe.Text = $cfg.GameExe
        Save-Config $cfg
        Set-Status 'Путь к игре сохранён.' '#00E5C0'
    }
}

function Do-Warm([bool]$BothModes = $false) {
    if (-not $victoryExe) { [System.Windows.MessageBox]::Show('Не найден victory.exe.', 'Ошибка', 'OK', 'Error') | Out-Null; return }
    if (-not $cfg.GameExe -or -not (Test-Path $cfg.GameExe)) { Pick-GameExe; if (-not $cfg.GameExe) { return } }
    if (Get-Process -Name 'victory' -ErrorAction SilentlyContinue) { [System.Windows.MessageBox]::Show('Закрой игру перед прогревом кэша.', 'Прогрев', 'OK', 'Warning') | Out-Null; return }

    $sp = Is-BgVramRunning
    if ($BothModes) {
        $cNoRt = $cfg.PSObject.Copy(); $cNoRt.HwRt = $false
        $cRt   = $cfg.PSObject.Copy(); $cRt.HwRt = $true
        $eNoRt = Build-EnvMap $cNoRt $hw $sp
        $eRt   = Build-EnvMap $cRt   $hw $sp

        $ciNoRt = Check-Cache $victoryExe $eNoRt
        if (-not $ciNoRt.Checked -or -not $ciNoRt.ShadersFresh -or $ciNoRt.ShadersCount -eq 0) {
            Set-Busy $true 'Шаг 1/4: Перевод шейдеров No-RT (v26, ~1.5 мин)...'
            Run-VictorySync $victoryExe 'shaders' $eNoRt | Out-Null
        }
        Set-Busy $true 'Шаг 2/4: Прогрев пайплайнов No-RT (~1 мин)...'
        Invoke-WarmUsed $victoryExe $eNoRt | Out-Null

        $ciRt = Check-Cache $victoryExe $eRt
        if (-not $ciRt.Checked -or -not $ciRt.ShadersFresh -or $ciRt.ShadersCount -eq 0) {
            Set-Busy $true 'Шаг 3/4: Перевод шейдеров DXR 1.1 RT (v26, ~1.5 мин)...'
            Run-VictorySync $victoryExe 'shaders' $eRt | Out-Null
        }
        Set-Busy $true 'Шаг 4/4: Прогрев пайплайнов DXR 1.1 RT (~45 сек)...'
        Invoke-WarmUsed $victoryExe $eRt | Out-Null

        Set-Busy $false 'Оба кэша (No-RT и DXR 1.1 RT, v26) полностью готовы!'
    } else {
        $lbl = if ($cfg.HwRt) { 'DXR 1.1 RT' } else { 'No-RT' }
        $envCur = Build-EnvMap $cfg $hw $sp
        $ci = Check-Cache $victoryExe $envCur
        if (-not $ci.Checked -or -not $ci.ShadersFresh -or $ci.ShadersCount -eq 0) {
            Set-Busy $true "Шаг 1/2: Перевод шейдеров $lbl (v26, ~1.5 мин)..."
            Run-VictorySync $victoryExe 'shaders' $envCur | Out-Null
        }
        Set-Busy $true "Шаг 2/2: Прогрев пайплайнов ($lbl)..."
        Invoke-WarmUsed $victoryExe $envCur | Out-Null
        Set-Busy $false "Кэш ($lbl, v26) полностью готов!"
    }
    Refresh-Badges
}

function Do-Launch([bool]$ForceTv4k) {
    Sync-UIToConfig $false
    if (-not $victoryExe) { [System.Windows.MessageBox]::Show('Не найден victory.exe.', 'Ошибка', 'OK', 'Error') | Out-Null; return }
    if (-not $cfg.GameExe -or -not (Test-Path $cfg.GameExe)) { Pick-GameExe; if (-not $cfg.GameExe) { return } }

    $runCfg = [pscustomobject]@{
        GameExe        = $cfg.GameExe
        DisplayProfile = $(if ($ForceTv4k) { 'tv4k' } else { $cfg.DisplayProfile })
        Upscaler       = $(if ($ForceTv4k) { $(if ($hw.IsNvidia40Plus) { 'dlss' } elseif ($hw.IsRdna4) { 'fsr4' } else { 'fsr3' }) } else { $cfg.Upscaler })
        Scale          = $(if ($ForceTv4k) { '0.67' } else { $cfg.Scale })
        LodPreset      = $cfg.LodPreset
        MipDropMode    = $cfg.MipDropMode
        FrameGen       = $(if ($ForceTv4k) { $true } else { [bool]$cfg.FrameGen })
        AsyncFrameGen  = $(if ($ForceTv4k) { [bool]$hw.IsRdna4 } else { [bool]$cfg.AsyncFrameGen })
        Borderless     = $(if ($ForceTv4k) { $true } else { [bool]$cfg.Borderless })
        SkipIntro      = [bool]$cfg.SkipIntro
        LowVolumetrics = [bool]$cfg.LowVolumetrics
        Hdr            = $(if ($ForceTv4k) { $false } else { [bool]$cfg.Hdr })
        CpuTurbo       = [bool]$cfg.CpuTurbo
        DirectMouse    = [bool]$cfg.DirectMouse
        HwRt            = $(if ($ForceTv4k) { $false } else { [bool]$cfg.HwRt })
        Vrs             = $(if ($ForceTv4k) { $false } else { [bool]$cfg.Vrs })
        CasSharpen      = [bool]$cfg.CasSharpen
        MipBias         = [bool]$cfg.MipBias
        NightShadowLift = [bool]$cfg.NightShadowLift
        CompactHud      = $(if ($ForceTv4k) { $false } else { [bool]$cfg.CompactHud })
        ReverbBypass    = [bool]$cfg.ReverbBypass
        SplitUi1440p    = $(if ($ForceTv4k) { $false } else { [bool]$cfg.SplitUi1440p })
        SmoothSteering  = [bool]$cfg.SmoothSteering
    }

    $spNow = Is-BgVramRunning
    $envMap = Build-EnvMap $runCfg $hw $spNow
    $modeLabel = if ($runCfg.HwRt) { 'DXR 1.1 RT' } else { 'No-RT' }
    Set-Busy $true "Проверка кэша ($modeLabel) и запуск ReVIctory..."
    $ci = Check-Cache $victoryExe $envMap
    if ($ci.Checked -and (-not $ci.ShadersFresh -or $ci.ShadersCount -eq 0)) {
        Set-Busy $true "Первый запуск v65 ($modeLabel): перевод шейдеров (~1.5 мин)..."
        Run-VictorySync $victoryExe 'shaders' $envMap | Out-Null
        Set-Busy $true "Прогрев пайплайнов ($modeLabel, ~1 мин)..."
        Invoke-WarmUsed $victoryExe $envMap -Again | Out-Null
    } elseif ($ci.Checked -and $ci.LibraryStale) {
        Set-Busy $true "Автопрогрев библиотеки пайплайнов ($modeLabel, ~30–60 сек)..."
        Invoke-WarmUsed $victoryExe $envMap -Again | Out-Null
    } elseif ($ci.Checked -and $ci.UsedMissing -gt 0) {
        Set-Busy $true "Автодогрев $($ci.UsedMissing) пайплайнов ($modeLabel, ~20–40 сек)..."
        Invoke-WarmUsed $victoryExe $envMap | Out-Null
    }

    $mipNote = if ($envMap.ContainsKey('VICTORY_TEXTURE_MIP_DROP')) { ' · MIP_DROP=1' } else { '' }
    $ui.progress.IsIndeterminate = $false
    $ui.progress.Visibility = 'Collapsed'
    Set-Status ("Игра запущена ({0} · {1}{2})..." -f $runCfg.DisplayProfile.ToUpperInvariant(), $modeLabel, $mipNote) '#00E5C0'
    $win.WindowState = 'Minimized'
    Sync-Ps5ProSettingsXml ($runCfg.LodPreset -eq 'ps5pro')
    $res = Launch-GameAndWait $victoryExe $runCfg.GameExe $envMap $runCfg.DisplayProfile
    $win.WindowState = 'Normal'
    if ($res.ExitCode -eq 0 -or $res.ExitCode -eq -1073741510) {
        Set-Busy $false ("Игра закрыта · Лог: " + (Split-Path -Leaf $res.LogFile))
    } else {
        Set-Busy $false ("Игра завершилась с кодом 0x{0:X8} — открой «Последний лог»." -f $res.ExitCode)
    }
    Refresh-Badges
}

function Do-AutoBench([string]$mode) {
    Sync-UIToConfig $false
    if (-not $victoryExe) { [System.Windows.MessageBox]::Show('Не найден victory.exe.', 'Автобенч', 'OK', 'Error') | Out-Null; return }
    if (-not $cfg.GameExe -or -not (Test-Path $cfg.GameExe)) { Pick-GameExe; if (-not $cfg.GameExe) { return } }
    if (Get-Process -Name 'victory' -ErrorAction SilentlyContinue) { [System.Windows.MessageBox]::Show('Закрой игру перед запуском автобенча.', 'Автобенч', 'OK', 'Warning') | Out-Null; return }

    $benchToml = Ensure-BenchToml
    $sp = Is-BgVramRunning
    $cases = @()
    $title = ''

    if ($mode -eq 'current') {
        $mLbl = if ($cfg.HwRt) { 'DXR_RT' } else { 'No-RT' }
        $title = "Текущий конфиг ($mLbl · $($cfg.Upscaler.ToUpperInvariant()) $($cfg.Scale))"
        $cases += [pscustomobject]@{ Tag = "cur_$mLbl"; Label = "$mLbl / $($cfg.Upscaler.ToUpperInvariant()) $($cfg.Scale)"; Cfg = $cfg.PSObject.Copy() }
    } elseif ($mode -eq 'rt_ab') {
        $title = "A/B: No-RT vs DXR 1.1 RT ($($cfg.Upscaler.ToUpperInvariant()) $($cfg.Scale))"
        $c1 = $cfg.PSObject.Copy(); $c1.HwRt = $false
        $c2 = $cfg.PSObject.Copy(); $c2.HwRt = $true
        $cases += [pscustomobject]@{ Tag = 'ab_nort'; Label = "A: No-RT ($($c1.Upscaler.ToUpperInvariant()) $($c1.Scale))"; Cfg = $c1 }
        $cases += [pscustomobject]@{ Tag = 'ab_rt';   Label = "B: DXR RT ($($c2.Upscaler.ToUpperInvariant()) $($c2.Scale))"; Cfg = $c2 }
    } elseif ($mode -eq 'scale_ab') {
        $mLbl = if ($cfg.HwRt) { 'DXR_RT' } else { 'No-RT' }
        if ($hw.VramGb -gt 18 -and $cfg.DisplayProfile -ne 'tv4k') {
            $sA = '0.85'; $sB = '1.00'
        } elseif ($cfg.DisplayProfile -eq 'tv4k' -or $hw.VramGb -le 13) {
            $sA = '0.67'; $sB = '0.75'
        } else {
            $sA = '0.75'; $sB = '0.85'
        }
        $title = "A/B: Scale $sA vs $sB ($mLbl · $($cfg.Upscaler.ToUpperInvariant()))"
        $c1 = $cfg.PSObject.Copy(); $c1.Scale = $sA
        $c2 = $cfg.PSObject.Copy(); $c2.Scale = $sB
        $cases += [pscustomobject]@{ Tag = "ab_s$($sA -replace '\.','')"; Label = "A: $mLbl Scale $sA"; Cfg = $c1 }
        $cases += [pscustomobject]@{ Tag = "ab_s$($sB -replace '\.','')"; Label = "B: $mLbl Scale $sB"; Cfg = $c2 }
    }

    $results = @()
    $total = $cases.Count
    $idx = 0
    foreach ($cs in $cases) {
        $idx++
        $envMap = Build-EnvMap $cs.Cfg $hw $sp
        $mLbl = if ($cs.Cfg.HwRt) { 'DXR 1.1 RT' } else { 'No-RT' }
        Set-Busy $true ("Автобенч [$idx/$total]: проверка кэша ($mLbl)...")
        $ci = Check-Cache $victoryExe $envMap
        if ($ci.Checked -and (-not $ci.ShadersFresh -or $ci.ShadersCount -eq 0)) {
            Set-Busy $true ("Автобенч [$idx/$total]: перевод шейдеров $mLbl (~1.5 мин)...")
            Run-VictorySync $victoryExe 'shaders' $envMap | Out-Null
            Set-Busy $true ("Автобенч [$idx/$total]: прогрев пайплайнов $mLbl (~1 мин)...")
            Invoke-WarmUsed $victoryExe $envMap -Again | Out-Null
        } elseif ($ci.Checked -and $ci.LibraryStale) {
            Set-Busy $true ("Автобенч [$idx/$total]: прогрев библиотеки пайплайнов ($mLbl)...")
            Invoke-WarmUsed $victoryExe $envMap -Again | Out-Null
        } elseif ($ci.Checked -and $ci.UsedMissing -gt 0) {
            Set-Busy $true ("Автобенч [$idx/$total]: догрев $($ci.UsedMissing) пайплайнов ($mLbl)...")
            Invoke-WarmUsed $victoryExe $envMap | Out-Null
        }
        Set-Busy $true ("Автобенч [$idx/$total]: идёт прогон «$($cs.Label)» (~1.5 мин, звук выкл)...")
        $ui.progress.IsIndeterminate = $false
        $ui.progress.Visibility = 'Collapsed'
        $win.WindowState = 'Minimized'
        Sync-Ps5ProSettingsXml ($cs.Cfg.LodPreset -eq 'ps5pro')
        $res = Run-BenchCase $victoryExe $cfg.GameExe $envMap $cs.Tag $cs.Label $benchToml
        $results += $res
        Start-Sleep -Seconds 2
    }

    $win.WindowState = 'Normal'
    $win.Activate() | Out-Null
    $reportText = Format-BenchReport $results $hw $cfg $title
    $logDir = Get-LogDir
    New-Item -ItemType Directory -Force $logDir | Out-Null
    $reportPath = Join-Path $logDir ("bench-report-{0}.txt" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
    [IO.File]::WriteAllText($reportPath, $reportText, [Text.UTF8Encoding]::new($false))
    $logPaths = @($results | ForEach-Object { $_.LogFile })

    Set-Busy $false ("Автобенч завершён · Отчёт: " + (Split-Path -Leaf $reportPath))
    Refresh-Badges
    Show-BenchReportDialog $reportText $reportPath $logPaths
}

# ─── Wire Navigation & Events ──────────────────────────────────────────────────
$ui.tabHome.Add_Click({ Set-ActiveTab 'home' })
$ui.tabGraphics.Add_Click({ Set-ActiveTab 'graphics' })
$ui.tabSystem.Add_Click({ Set-ActiveTab 'system' })

# 1-Click Presets
$ui.btnPresetFps.Add_Click({
    $cfg.HwRt = $false
    $cfg.FrameGen = $true
    $cfg.AsyncFrameGen = [bool]$hw.IsRdna4
    $cfg.Upscaler = $(if ($hw.IsNvidia40Plus) { 'dlss' } elseif ($hw.IsRdna4) { 'fsr4' } else { 'fsr3' })
    $cfg.Scale = $(if ($hw.VramGb -le 13) { '0.67' } elseif ($cfg.DisplayProfile -eq 'tv4k') { if ($hw.VramGb -gt 18) { '0.75' } else { '0.67' } } elseif ($hw.VramGb -gt 18 -and $cfg.DisplayProfile -eq '2k') { '1.0' } elseif ($hw.VramGb -gt 18 -and $cfg.DisplayProfile -eq 'ultrawide') { '0.85' } else { '0.75' })
    $cfg.LodPreset = $(if ($hw.VramGb -gt 18 -and $hw.LogicalCores -ge 16) { 'ultra' } else { 'off' })
    $cfg.LowVolumetrics = (-not ($hw.IsRdna4 -or $hw.VramGb -gt 18))
    $cfg.MipDropMode = $(if ($hw.VramGb -le 13) { 'on' } else { 'off' })
    $cfg.CasSharpen = $true
    $cfg.MipBias = ($hw.VramGb -gt 18)
    $cfg.Vrs = $false
    Sync-ConfigToUI; Save-Config $cfg; Refresh-CachePillOnly
    Set-Status 'Применён пресет «Макс FPS (No-RT)».' '#00E5C0'
})

$ui.btnPresetRt.Add_Click({
    $cfg.HwRt = $true
    $cfg.FrameGen = $true
    $cfg.AsyncFrameGen = [bool]$hw.IsRdna4
    $cfg.Upscaler = $(if ($hw.IsNvidia40Plus) { 'dlss' } elseif ($hw.IsRdna4) { 'fsr4' } else { 'fsr3' })
    $cfg.CasSharpen = $true
    $cfg.MipBias = ($hw.VramGb -gt 18)
    if ($hw.VramGb -le 13) {
        $cfg.Scale = '0.67'
        $cfg.MipDropMode = 'on'
    } elseif ($cfg.DisplayProfile -eq 'tv4k') {
        $cfg.Scale = $(if ($hw.VramGb -gt 18) { '0.75' } else { '0.67' })
    } elseif ($hw.VramGb -gt 18) {
        $cfg.Scale = $(if ($cfg.DisplayProfile -eq '2k') { '0.85' } else { '0.75' })
        $cfg.LodPreset = 'ultra'
        $cfg.LowVolumetrics = $false
    } elseif ($hw.IsRdna3) {
        $cfg.Scale = '0.75'
        $cfg.LodPreset = 'mild'
        $cfg.LowVolumetrics = $true
    } else {
        $cfg.Scale = '0.75'
    }
    $cfg.Vrs = $false
    Sync-ConfigToUI; Save-Config $cfg; Refresh-CachePillOnly
    Set-Status 'Включён «Ray Tracing (DXR 1.1)» — чёткая листва + FSR RCAS (VRS OFF + Stock RT на 16+ ГБ).' '#FF7EB3'
})

$ui.btnPresetUltra.Add_Click({
    $cfg.HwRt = $false
    $cfg.Vrs = $false
    $cfg.LodPreset = 'ultra'
    $cfg.LowVolumetrics = $false
    $cfg.CasSharpen = $true
    $cfg.MipBias = $true
    $cfg.Scale = $(if ($cfg.DisplayProfile -eq 'tv4k' -and $hw.VramGb -le 18) { '0.67' } elseif ($hw.VramGb -gt 18 -and $cfg.DisplayProfile -eq '2k') { '1.0' } elseif ($hw.VramGb -ge 15) { '0.85' } else { '0.75' })
    $cfg.MipDropMode = $(if ($hw.VramGb -gt 18) { 'off' } elseif ($hw.VramGb -le 13) { 'on' } else { 'auto' })
    Sync-ConfigToUI; Save-Config $cfg; Refresh-CachePillOnly
    Set-Status 'Применён пресет «Ультра-чёткость (LOD 1.0 + Тени 2K + FSR RCAS + MIP)».' '#FFB347'
})

# Display profiles
$ui.btnProfUltrawide.Add_Click({ $cfg.DisplayProfile = 'ultrawide'; if ($cfg.Scale -eq '0.67' -and $hw.VramGb -ge 15) { $cfg.Scale = '0.75' }; Sync-ConfigToUI; Save-Config $cfg })
$ui.btnProfTv4k.Add_Click({ $cfg.DisplayProfile = 'tv4k'; $cfg.Scale = $(if ($hw.VramGb -gt 18) { '0.75' } else { '0.67' }); Sync-ConfigToUI; Save-Config $cfg })
$ui.btnProf2k.Add_Click({ $cfg.DisplayProfile = '2k'; if ($hw.VramGb -gt 18 -and -not $cfg.HwRt) { $cfg.Scale = '1.0' } elseif ($cfg.Scale -eq '0.67' -and $hw.VramGb -ge 15) { $cfg.Scale = '0.75' }; Sync-ConfigToUI; Save-Config $cfg })
$ui.btnProf1080p.Add_Click({ $cfg.DisplayProfile = '1080p'; if ($cfg.Scale -eq '0.67' -and $hw.VramGb -ge 15) { $cfg.Scale = '0.75' }; Sync-ConfigToUI; Save-Config $cfg })

foreach ($cb in @($ui.cmbUpscaler,$ui.cmbScale,$ui.cmbLod,$ui.cmbMipDrop)) { $cb.Add_SelectionChanged({ Sync-UIToConfig $false }) }
foreach ($ck in @($ui.chkFg,$ui.chkAsyncFg,$ui.chkHdr,$ui.chkSkipIntro,$ui.chkBorderless,$ui.chkLowVol,$ui.chkCpuTurbo,$ui.chkDirectMouse,$ui.chkCas,$ui.chkMipBias,$ui.chkNightLift,$ui.chkCompactHud,$ui.chkReverbBypass,$ui.chkSplitUi1440,$ui.chkSmoothSteering)) { $ck.Add_Click({ Sync-UIToConfig $false }) }
$ui.chkHwRt.Add_Click({ Sync-UIToConfig $true })

$ui.btnBrowse.Add_Click({ Pick-GameExe })
$ui.btnWarm.Add_Click({ Do-Warm $false })
$ui.btnWarmBoth.Add_Click({ Do-Warm $true })
$ui.pillCache.Add_MouseLeftButtonUp({ Do-Warm $false })
$ui.btnHvci.Add_Click({ Show-HvciDialog })
$ui.pillHvci.Add_MouseLeftButtonUp({ Show-HvciDialog })
$ui.btnBgVramToggle.Add_Click({
    if (Is-BgVramRunning) {
        Set-Busy $true 'Освобождение VRAM...'
        Stop-BgVram
        Set-Busy $false 'Видеопамять свободна!'
    } else {
        Set-Busy $true 'Обновление статуса...'
        Start-BgVram
        Start-Sleep -Seconds 2
        Set-Busy $false 'Готово.'
    }
    Refresh-Badges
})
$ui.btnRxTweaks.Add_Click({
    $msg = Toggle-RxTweaks (-not (Are-RxTweaksApplied))
    Set-Status $msg '#00E5C0'
    Refresh-Badges
})
$ui.btnApollo.Add_Click({
    $cover = ''
    if ($cfg.GameExe) {
        $cand = Join-Path (Split-Path -Parent $cfg.GameExe) 'cover.png'
        if (Test-Path $cand) { $cover = $cand }
    }
    try {
        $p = Start-Process -FilePath 'powershell.exe' -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ScriptPath`" -InstallApollo -ApolloScriptPath `"$ScriptPath`" -ApolloCoverPath `"$cover`"" -Verb RunAs -PassThru
        $p.WaitForExit()
        if ($p.ExitCode -eq 0) {
            Set-Status 'ReVIctory (TV 4K) добавлен в Apollo и сервис перезапущен!' '#00E5C0'
            Refresh-Badges
        }
    } catch { Set-Status 'Установка в Apollo отменена.' '#FFB347' }
})
$ui.btnLog.Add_Click({
    $l = Find-LatestLog
    if ($l) { Start-Process notepad.exe "`"$l`"" } else { Set-Status 'Логов запуска пока нет.' '#FFB347' }
})
$ui.btnOpenLogs.Add_Click({
    $d = Get-LogDir
    New-Item -ItemType Directory -Force $d | Out-Null
    Start-Process explorer.exe "`"$d`""
})
$ui.btnShortcut.Add_Click({
    Create-DesktopShortcut 'ReVIctory RU' ''
    Set-Status 'Ярлык «ReVIctory RU» создан на рабочем столе.' '#00E5C0'
})
$ui.btnBenchCurrent.Add_Click({ Do-AutoBench 'current' })
$ui.btnBenchRtAb.Add_Click({ Do-AutoBench 'rt_ab' })
$ui.btnBenchScaleAb.Add_Click({ Do-AutoBench 'scale_ab' })
$ui.btnBenchLast.Add_Click({
    $d = Get-LogDir
    $latest = if (Test-Path $d) { Get-ChildItem $d -Filter 'bench-report-*.txt' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1 } else { $null }
    if ($latest) {
        $txt = [IO.File]::ReadAllText($latest.FullName, [Text.Encoding]::UTF8)
        Show-BenchReportDialog $txt $latest.FullName @()
    } else {
        Set-Status 'Отчётов автобенча пока нет — нажми «▶ Бенч».' '#FFB347'
    }
})
$ui.btnPlay.Add_Click({ Do-Launch $false })
$ui.btnPlayTv.Add_Click({ Do-Launch $true })

Sync-ConfigToUI
Set-ActiveTab $(if ($InitialTab -in @('home','graphics','system')) { $InitialTab } else { 'home' })
$win.Add_ContentRendered({
    # Defer slow WMI / warm --check until after the first WPF frame is painted so the window never opens as a black box
    $ui.txtCache.Text = 'Проверка кэша...'
    $script:initTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:initTimer.Interval = [TimeSpan]::FromMilliseconds(120)
    $script:initTimer.Add_Tick({
        param($s, $e)
        if ($s) { $s.Stop() }
        Refresh-Badges
        if ($RenderScreenshot) {
            try {
                $win.UpdateLayout()
                $w = [int][math]::Ceiling($win.ActualWidth)
                $h = [int][math]::Ceiling($win.ActualHeight)
                $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap($w, $h, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
                $rtb.Render($win)
                $enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
                $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($rtb))
                $fs = [IO.File]::Open($RenderScreenshot, [IO.FileMode]::Create)
                $enc.Save($fs)
                $fs.Close()
            } catch {}
            $win.Close()
        }
    })
    $script:initTimer.Start()
})
$win.Add_Closed({ try { [Environment]::Exit(0) } catch {} })
[void]$win.ShowDialog()
