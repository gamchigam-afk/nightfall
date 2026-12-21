# NIGHTFALL 4.0 - BLACK EDITION
# Compatible with Windows PowerShell 5.1
# Created as UTF-8 with BOM. Does not modify NIGHTFALL 1.0 or 2.1.

$ErrorActionPreference = "SilentlyContinue"
$NFRoot = Join-Path $HOME ".nightfall"
$NFLogDir = Join-Path $NFRoot "logs"
$NFLogFile = Join-Path $NFLogDir "nightfall-4.0.log"
New-Item -ItemType Directory -Path $NFLogDir -Force | Out-Null

function NF-Log {
    param([string]$Message)
    $stamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Add-Content -LiteralPath $NFLogFile -Value "[$stamp] $Message" -Encoding UTF8
}

function NF-DisplayWidth {
    param([string]$Text)
    if ($null -eq $Text) { return 0 }

    $width = 0
    for ($i = 0; $i -lt $Text.Length; $i++) {
        $ch = $Text[$i]
        $code = [int]$ch

        if ([char]::IsHighSurrogate($ch) -and ($i + 1) -lt $Text.Length -and [char]::IsLowSurrogate($Text[$i + 1])) {
            $code = [char]::ConvertToUtf32($ch, $Text[$i + 1])
            $i++
        }

        if ($code -ge 0x3000 -or
            ($code -ge 0x1100 -and $code -le 0x11FF) -or
            ($code -ge 0x2E80 -and $code -le 0xA4CF) -or
            ($code -ge 0xAC00 -and $code -le 0xD7AF) -or
            ($code -ge 0xF900 -and $code -le 0xFAFF) -or
            ($code -ge 0xFE10 -and $code -le 0xFE6F) -or
            ($code -ge 0xFF01 -and $code -le 0xFF60) -or
            ($code -ge 0x1F000 -and $code -le 0x1FAFF)) {
            $width += 2
        } else {
            $width += 1
        }
    }
    return $width
}

function NF-WriteBoxRow {
    param(
        [string]$Text = "",
        [ConsoleColor]$Color = [ConsoleColor]::Gray
    )

    $width = 62
    if ($null -eq $Text) { $Text = "" }

    $builder = New-Object System.Text.StringBuilder
    $used = 0
    $enumerator = [System.Globalization.StringInfo]::GetTextElementEnumerator($Text)

    while ($enumerator.MoveNext()) {
        $element = [string]$enumerator.GetTextElement()
        $elementWidth = NF-DisplayWidth $element
        if (($used + $elementWidth) -gt $width) { break }
        [void]$builder.Append($element)
        $used += $elementWidth
    }

    if ($used -lt $width) {
        [void]$builder.Append((" " * ($width - $used)))
    }

    Write-Host ("║{0}║" -f $builder.ToString()) -ForegroundColor $Color
}

function NF-Header {
    Clear-Host

    $cpuText = "N/A"
    $ramText = "N/A"
    $tempText = "N/A"
    $storageText = "UNKNOWN"
    $networkText = "UNKNOWN"
    $bootText = "UNKNOWN"

    try {
        $cpuItems = @(Get-CimInstance Win32_Processor -ErrorAction Stop)
        if ($cpuItems.Count -gt 0) {
            $cpuAverage = ($cpuItems | Measure-Object -Property LoadPercentage -Average).Average
            if ($null -ne $cpuAverage) {
                $cpuText = "{0}%" -f [math]::Round([double]$cpuAverage)
            }
        }
    } catch {}

    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $totalMemory = [double]$os.TotalVisibleMemorySize
        $freeMemory = [double]$os.FreePhysicalMemory
        if ($totalMemory -gt 0) {
            $ramText = "{0}%" -f [math]::Round((($totalMemory - $freeMemory) / $totalMemory) * 100)
        }

        $lastBoot = [datetime]$os.LastBootUpTime
        $uptime = (Get-Date) - $lastBoot
        $bootText = "{0}D {1}H" -f [int][math]::Floor($uptime.TotalDays), $uptime.Hours
    } catch {}

    try {
        $temperature = NF-GetTemperature
        if ($null -ne $temperature -and $null -ne $temperature.C) {
            $tempText = "{0} C" -f [math]::Round([double]$temperature.C, 1)
        }
    } catch {}

    try {
        $fixedDisks = @(Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" -ErrorAction Stop |
            Where-Object { [double]$_.Size -gt 0 })

        if ($fixedDisks.Count -gt 0) {
            $freeValues = @($fixedDisks | ForEach-Object {
                ([double]$_.FreeSpace / [double]$_.Size) * 100
            })
            $minimumFree = ($freeValues | Measure-Object -Minimum).Minimum

            if ($minimumFree -lt 10) {
                $storageText = "CRITICAL"
            } elseif ($minimumFree -lt 20) {
                $storageText = "WARNING"
            } else {
                $storageText = "NORMAL"
            }
        }
    } catch {}

    try {
        $activeAdapters = @(Get-NetAdapter -ErrorAction Stop |
            Where-Object { $_.Status -eq "Up" })
        if ($activeAdapters.Count -gt 0) {
            $networkText = "CONNECTED"
        } else {
            $networkText = "OFFLINE"
        }
    } catch {}

    $border = "╔" + ("═" * 62) + "╗"
    $divider = "╠" + ("═" * 62) + "╣"
    $blank = "║" + (" " * 62) + "║"

    Write-Host ""
    Write-Host $border -ForegroundColor DarkCyan
    Write-Host $blank -ForegroundColor DarkCyan

    # NIGHTFALL wordmark: each letter is explicitly drawn in a 5x5 block font.
    $logo = @(
        "█   █ █████  ███  █   █ █████ █████  ███  █     █    "
        "██  █   █   █   █ █   █   █   █     █   █ █     █    "
        "█ █ █   █   █     █████   █   ████  █████ █     █    "
        "█  ██   █   █  ██ █   █   █   █     █   █ █     █    "
        "█   █ █████  ████ █   █   █   █     █   █ █████ █████"
    )

    foreach ($logoLine in $logo) {
        NF-WriteBoxRow -Text $logoLine -Color Cyan
    }

    Write-Host $blank -ForegroundColor DarkCyan
    NF-WriteBoxRow -Text "                    SYSTEM CONTROL CENTER" -Color Green
    Write-Host $divider -ForegroundColor DarkCyan

    NF-WriteBoxRow -Text "  [ SYSTEM STATUS ]           [ HARDWARE MONITOR ]" -Color Green
    NF-WriteBoxRow -Text ("  CPU       : {0,-8}  CPU TEMP  : {1,-12}" -f $cpuText, $tempText)
    NF-WriteBoxRow -Text ("  MEMORY    : {0,-8}  STORAGE   : {1,-12}" -f $ramText, $storageText)
    NF-WriteBoxRow -Text ("  NETWORK   : {0,-12}  BOOT      : {1,-12}" -f $networkText, $bootText)

    Write-Host $divider -ForegroundColor DarkCyan
}


function NF-GetTemperature {
    try {
        $data = Invoke-RestMethod `
            -Uri "http://127.0.0.1:8085/data.json" `
            -TimeoutSec 2

        $values = @()

        function NF-WalkSensor($node, [ref]$list) {
            if ($null -eq $node) { return }

            if ($node -is [array]) {
                foreach ($child in $node) {
                    NF-WalkSensor $child $list
                }
                return
            }

            if ($node -is [pscustomobject]) {
                if ($node.Type -eq "Temperature" -and
                    $node.SensorId -match '^/intelcpu/0/temperature/' -and
                    [string]$node.Text -eq "Core Max") {

                    $number = 0.0
                    $raw = [string]$node.Value -replace '[^0-9\.\-]', ''

                    if ([double]::TryParse(
                        $raw,
                        [Globalization.NumberStyles]::Any,
                        [Globalization.CultureInfo]::InvariantCulture,
                        [ref]$number
                    )) {
                        $list.Value += [pscustomobject]@{
                            Name = "CPU Core Max"
                            C = $number
                            SensorId = [string]$node.SensorId
                        }
                    }
                }

                foreach ($p in $node.PSObject.Properties) {
                    if ($p.Name -in @("Children", "Sensors", "Hardware")) {
                        NF-WalkSensor $p.Value $list
                    }
                }
            }
        }

        NF-WalkSensor $data ([ref]$values)

        if ($values.Count -gt 0) {
            return ($values | Select-Object -First 1)
        }
    }
    catch {}

    return $null
}


function NF-GetStatus {
    $cpu = 0
    $ram = 0
    try {
        $cpuSamples = Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average
        if ($cpuSamples.Average -ne $null) { $cpu = [math]::Round($cpuSamples.Average, 0) }
        $os = Get-CimInstance Win32_OperatingSystem
        $total = [double]$os.TotalVisibleMemorySize
        $free = [double]$os.FreePhysicalMemory
        if ($total -gt 0) { $ram = [math]::Round((($total - $free) / $total) * 100, 0) }
    } catch {}
    $temp = NF-GetTemperature
    [pscustomobject]@{
        CPU = [int]$cpu
        RAM = [int]$ram
        Temperature = $temp
        Computer = $env:COMPUTERNAME
        User = $env:USERNAME
        Time = Get-Date
    }
}

function NF-ShowStatus {
    NF-Header
    $s = NF-GetStatus
    Write-Host ("  PC          : {0}" -f $s.Computer)
    Write-Host ("  USER        : {0}" -f $s.User)
    Write-Host ("  CPU LOAD    : {0}%" -f $s.CPU)
    Write-Host ("  RAM LOAD    : {0}%" -f $s.RAM)
    if ($s.Temperature) {
        Write-Host ("  MAX TEMP    : {0} C ({1})" -f $s.Temperature.C, $s.Temperature.Name)
    } else {
        Write-Host "  MAX TEMP    : unavailable (LibreHardwareMonitor /data.json 확인)" -ForegroundColor Yellow
    }
    Write-Host ("  TIME        : {0}" -f $s.Time)
    NF-Log "Status checked"
    Read-Host "`nEnter를 누르면 돌아갑니다"
}

function NF-Processes {
    NF-Header
    Write-Host "  TOP 15 PROCESSES BY MEMORY" -ForegroundColor Cyan
    Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 15 `
        @{Name="PROCESS";Expression={$_.ProcessName}},
        @{Name="PID";Expression={$_.Id}},
        @{Name="MEMORY(MB)";Expression={[math]::Round($_.WorkingSet64 / 1MB, 1)}} |
        Format-Table -AutoSize
    NF-Log "Process list viewed"
    Read-Host "Enter를 누르면 돌아갑니다"
}

function NF-Network {
    NF-Header
    Write-Host "  NETWORK ADAPTERS" -ForegroundColor Cyan
    Get-NetAdapter | Select-Object Name, Status, LinkSpeed, MacAddress | Format-Table -AutoSize
    Write-Host "`n  IP CONFIGURATION" -ForegroundColor Cyan
    Get-NetIPConfiguration | Format-List InterfaceAlias, IPv4Address, IPv4DefaultGateway, DNSServer
    NF-Log "Network information viewed"
    Read-Host "Enter를 누르면 돌아갑니다"
}

function NF-Disks {
    NF-Header
    Write-Host "  DISK SPACE" -ForegroundColor Cyan
    Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" |
        Select-Object DeviceID, VolumeName,
        @{Name="SIZE(GB)";Expression={[math]::Round($_.Size / 1GB, 1)}},
        @{Name="FREE(GB)";Expression={[math]::Round($_.FreeSpace / 1GB, 1)}},
        @{Name="FREE(%)";Expression={if ($_.Size) {[math]::Round(($_.FreeSpace / $_.Size) * 100, 1)} else {0}}} |
        Format-Table -AutoSize
    NF-Log "Disk information viewed"
    Read-Host "Enter를 누르면 돌아갑니다"
}

function NF-Thermal {
    NF-Header
    Write-Host "  HARDWARE TEMPERATURE" -ForegroundColor Cyan
    $t = NF-GetTemperature
    if ($t) {
        Write-Host ("  {0}: {1} C" -f $t.Name, $t.C) -ForegroundColor Green
        Write-Host "  LibreHardwareMonitor source: 127.0.0.1:8085/data.json"
    } else {
        Write-Host "  온도 데이터를 가져오지 못했습니다." -ForegroundColor Yellow
        Write-Host "  LibreHardwareMonitor를 실행하고 Remote Web Server를 켜 주세요."
    }
    NF-Log "Temperature checked"
    Read-Host "Enter를 누르면 돌아갑니다"
}

function NF-Security {
    NF-Header
    Write-Host "  SECURITY OVERVIEW" -ForegroundColor Cyan
    try {
        $mp = Get-MpComputerStatus
        Write-Host ("  Defender enabled : {0}" -f $mp.AntivirusEnabled)
        Write-Host ("  Real-time protect: {0}" -f $mp.RealTimeProtectionEnabled)
        Write-Host ("  Signatures       : {0}" -f $mp.AntivirusSignatureLastUpdated)
    } catch {
        Write-Host "  Defender status unavailable." -ForegroundColor Yellow
    }
    try {
        $fw = Get-NetFirewallProfile
        $fw | Select-Object Name, Enabled | Format-Table -AutoSize
    } catch {
        Write-Host "  Firewall status unavailable." -ForegroundColor Yellow
    }
    NF-Log "Security overview checked"
    Read-Host "Enter를 누르면 돌아갑니다"
}

function NF-Hardware {
    NF-Header
    Write-Host "  HARDWARE SUMMARY" -ForegroundColor Cyan
    Get-CimInstance Win32_ComputerSystem | Select-Object Manufacturer, Model,
        @{Name="RAM(GB)";Expression={[math]::Round($_.TotalPhysicalMemory / 1GB, 1)}} | Format-List
    Get-CimInstance Win32_Processor | Select-Object Name, NumberOfCores, NumberOfLogicalProcessors, MaxClockSpeed | Format-List
    Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion | Format-Table -AutoSize
    Get-CimInstance Win32_DiskDrive | Select-Object Model, MediaType, Size | Format-Table -AutoSize
    NF-Log "Hardware summary viewed"
    Read-Host "Enter를 누르면 돌아갑니다"
}

function NF-Report {
    NF-Header
    $s = NF-GetStatus
    $file = Join-Path $NFLogDir ("diagnostic_{0}.txt" -f (Get-Date -Format "yyyyMMdd_HHmmss"))
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add("NIGHTFALL 4.0 - SYSTEM DIAGNOSTIC REPORT")
    $lines.Add(("Generated: {0}" -f (Get-Date)))
    $lines.Add(("Computer: {0}" -f $env:COMPUTERNAME))
    $lines.Add(("User: {0}" -f $env:USERNAME))
    $lines.Add("")
    $lines.Add("[SYSTEM STATUS]")
    $lines.Add(("CPU Load: {0}%" -f $s.CPU))
    $lines.Add(("RAM Load: {0}%" -f $s.RAM))
    if ($s.Temperature) { $lines.Add(("Max Temperature: {0} C ({1})" -f $s.Temperature.C, $s.Temperature.Name)) }
    else { $lines.Add("Max Temperature: unavailable") }
    $lines.Add("")
    $lines.Add("[OPERATING SYSTEM]")
    Get-CimInstance Win32_OperatingSystem | Format-List Caption, Version, BuildNumber, OSArchitecture, LastBootUpTime | Out-String | ForEach-Object { $lines.Add($_) }
    $lines.Add("[PROCESSORS]")
    Get-CimInstance Win32_Processor | Format-List Name, NumberOfCores, NumberOfLogicalProcessors, LoadPercentage | Out-String | ForEach-Object { $lines.Add($_) }
    $lines.Add("[MEMORY]")
    Get-CimInstance Win32_PhysicalMemory | Format-Table BankLabel, Capacity, Speed -AutoSize | Out-String | ForEach-Object { $lines.Add($_) }
    $lines.Add("[DISKS]")
    Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | Format-Table DeviceID, Size, FreeSpace -AutoSize | Out-String | ForEach-Object { $lines.Add($_) }
    $lines.Add("[NETWORK]")
    Get-NetAdapter | Format-Table Name, Status, LinkSpeed -AutoSize | Out-String | ForEach-Object { $lines.Add($_) }
    $lines.Add("[SECURITY]")
    try { Get-MpComputerStatus | Format-List AntivirusEnabled, RealTimeProtectionEnabled, AntivirusSignatureLastUpdated | Out-String | ForEach-Object { $lines.Add($_) } } catch {}
    [System.IO.File]::WriteAllLines($file, $lines, (New-Object System.Text.UTF8Encoding($true)))
    NF-Log "Diagnostic report created: $file"
    Write-Host "  보고서 저장 완료:" -ForegroundColor Green
    Write-Host "  $file" -ForegroundColor White
    Read-Host "`nEnter를 누르면 돌아갑니다"
}

function NF-GetAlerts {
    param([object]$Status)

    $alerts = @()

    if ($Status.CPU -ge 85) {
        $alerts += [pscustomobject]@{
            Key = "CPU"
            Message = "CPU 사용률 높음: $($Status.CPU)%"
        }
    }

    if ($Status.RAM -ge 90) {
        $alerts += [pscustomobject]@{
            Key = "RAM"
            Message = "RAM 사용률 높음: $($Status.RAM)%"
        }
    }

    if ($Status.Temperature -and $Status.Temperature.C -ge 85) {
        $alerts += [pscustomobject]@{
            Key = "TEMP"
            Message = "CPU 온도 높음: $($Status.Temperature.C) C"
        }
    }

    return $alerts
}

function NF-Monitor {
    NF-Header

    Write-Host "  NIGHTFALL 4.0 // SYSTEM INTELLIGENCE" -ForegroundColor Cyan
    Write-Host "  CPU 85% / RAM 90% / CPU TEMP 85 C"
    Write-Host "  3초 간격 실시간 검사"
    Write-Host "  중지: Ctrl+C" -ForegroundColor Yellow

    $active = @{}
    NF-Log "SYSTEM INTELLIGENCE monitor started"

    try {
        while ($true) {
            $s = NF-GetStatus
            $alerts = @(NF-GetAlerts $s)
            $current = @{}

            foreach ($alert in $alerts) {
                $current[$alert.Key] = $alert.Message

                if (!$active.ContainsKey($alert.Key)) {
                    Write-Host "`n[NEW ALERT] $($alert.Message)" -ForegroundColor Red
                    NF-Log "ALERT START: $($alert.Message)"
                }
            }

            foreach ($key in @($active.Keys)) {
                if (!$current.ContainsKey($key)) {
                    Write-Host "`n[RECOVERED] $key 정상 복귀" -ForegroundColor Green
                    NF-Log "ALERT RECOVERED: $key"
                }
            }

            $active = $current

            $now = Get-Date -Format "HH:mm:ss"
            $tempText = if ($s.Temperature) {
                "$($s.Temperature.C) C"
            } else {
                "N/A"
            }

            Write-Host ("[{0}] CPU {1}% | RAM {2}% | CPU TEMP {3}" -f `
                $now, $s.CPU, $s.RAM, $tempText)

            if ($active.Count -eq 0) {
                Write-Host "  [SYSTEM NORMAL] 모든 기준 정상" -ForegroundColor Green
            } else {
                foreach ($message in $active.Values) {
                    Write-Host "  [ACTIVE] $message" -ForegroundColor Red
                }
            }

            Start-Sleep -Seconds 3
        }
    }
    finally {
        NF-Log "SYSTEM INTELLIGENCE monitor stopped"
    }
}


function NF-CommandCenter {
    while ($true) {
        NF-Header
        Write-Host "  COMMAND CENTER" -ForegroundColor Cyan
        Write-Host "  도움말 | 상태 | 온도 | 네트워크 | 프로세스 | 디스크 | 진단 | 기록 | 종료"
        $cmd = (Read-Host "`nNIGHTFALL>").Trim()
        switch -Regex ($cmd) {
            '^(도움말|help)$' {
                Write-Host "`n도움말 : 명령 목록 표시"
                Write-Host "상태   : CPU/RAM/온도 상태"
                Write-Host "온도   : 온도 센터"
                Write-Host "네트워크: 네트워크 정보"
                Write-Host "프로세스: 메모리 사용량 상위 프로세스"
                Write-Host "디스크 : 저장 공간"
                Write-Host "진단   : 종합 진단 보고서 생성"
                Write-Host "기록   : 로그 파일 열기"
                Write-Host "종료   : 명령 센터 종료"
                Read-Host "`nEnter를 누르면 계속"
            }
            '^(상태|status)$' { NF-ShowStatus }
            '^(온도|temp)$' { NF-Thermal }
            '^(네트워크|network)$' { NF-Network }
            '^(프로세스|process)$' { NF-Processes }
            '^(디스크|disk)$' { NF-Disks }
            '^(진단|report)$' { NF-Report }
            '^(기록|log)$' { if (Test-Path $NFLogFile) { notepad.exe $NFLogFile } else { Write-Host "아직 로그가 없습니다." ; Start-Sleep 1 } }
            '^(종료|exit|quit)$' { return }
            default { Write-Host "알 수 없는 명령입니다. '도움말'을 입력하세요." -ForegroundColor Yellow; Start-Sleep 1 }
        }
    }
}


# ---------------- ORACLE AI MODULE ----------------
$OracleRoot = Join-Path $HOME ".nightfall\oracle"
$OracleMemoryDir = Join-Path $OracleRoot "memory"
$OracleMemoryFile = Join-Path $OracleMemoryDir "memory.json"
$OracleProfileFile = Join-Path $OracleMemoryDir "profile.json"
$OracleModel = "gemma3:4b"
$OracleApi = "http://127.0.0.1:11434/api/chat"

function ORACLE-EnsureMemory {
    New-Item -ItemType Directory -Path $OracleMemoryDir -Force | Out-Null
    if (-not (Test-Path -LiteralPath $OracleMemoryFile)) {
        '{"memories":[]}' | Set-Content -LiteralPath $OracleMemoryFile -Encoding UTF8
    }
    if (-not (Test-Path -LiteralPath $OracleProfileFile)) {
        '{"assistant_name":"ORACLE","user_preferences":[],"projects":[],"important_facts":[]}' | Set-Content -LiteralPath $OracleProfileFile -Encoding UTF8
    }
}

function ORACLE-LoadMemories {
    ORACLE-EnsureMemory
    try {
        $obj = Get-Content -LiteralPath $OracleMemoryFile -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($obj.memories) { return @($obj.memories) }
    } catch {}
    return @()
}

function ORACLE-SaveMemories {
    param([object[]]$Items)
    $payload = [pscustomobject]@{ memories = @($Items) } | ConvertTo-Json -Depth 8
    Set-Content -LiteralPath $OracleMemoryFile -Value $payload -Encoding UTF8
}

function ORACLE-CallModel {
    param([object[]]$Messages)
    $bodyObject = @{ model = $OracleModel; messages = @($Messages); stream = $false }
    $json = $bodyObject | ConvertTo-Json -Depth 12
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
    try {
        $result = Invoke-RestMethod -Uri $OracleApi -Method Post -ContentType "application/json; charset=utf-8" -Body $bytes -TimeoutSec 180
        if ($result.message -and $result.message.content) { return [string]$result.message.content }
        return $null
    } catch {
        Write-Host "ORACLE 연결 실패: Ollama가 실행 중인지, gemma3:4b가 설치되어 있는지 확인하세요." -ForegroundColor Yellow
        Write-Host "세부 정보: $($_.Exception.Message)" -ForegroundColor DarkGray
        return $null
    }
}

function ORACLE-ExtractMemory {
    param([string]$UserText, [string]$AssistantText)
    # Model proposes a single durable fact; user must approve before disk write.
    $prompt = @"
다음 대화에서 장기간 유용할 수 있는 사용자 정보가 있는지 판단하라.
비밀번호, 인증코드, API 키, 토큰, 주소, 연락처, 건강정보 등 민감정보는 절대 추출하지 마라.
일시적인 말, 농담, 질문, 추측은 저장하지 마라.
저장할 가치가 없으면 정확히 {"remember":""} 만 출력하라.
가치가 있으면 {"remember":"짧고 사실적인 한국어 한 문장"} 형식의 JSON만 출력하라.
사용자 발화: $UserText
ORACLE 답변: $AssistantText
"@
    $raw = ORACLE-CallModel @(
        @{ role = "system"; content = "너는 기억 후보 분류기다. JSON 외에는 출력하지 마라." },
        @{ role = "user"; content = $prompt }
    )
    if (-not $raw) { return }
    try {
        $match = [regex]::Match($raw, '\{.*\}', [System.Text.RegularExpressions.RegexOptions]::Singleline)
        if (-not $match.Success) { return }
        $candidate = ($match.Value | ConvertFrom-Json).remember
        if ([string]::IsNullOrWhiteSpace([string]$candidate)) { return }
        $candidate = ([string]$candidate).Trim()
        if ($candidate.Length -gt 180) { return }
        if ($candidate -match '(?i)(password|passwd|비밀번호|인증번호|인증코드|api.?key|token|토큰|secret|주소|전화번호|주민등록|건강|질병|진단)') { return }
        $existing = ORACLE-LoadMemories
        if (@($existing | Where-Object { $_.text -eq $candidate }).Count -gt 0) { return }
        Write-Host "`n[ORACLE 기억 후보] $candidate" -ForegroundColor Cyan
        $approve = Read-Host "이 내용을 기억할까요? (Y/N)"
        if ($approve -match '^(y|yes|ㅛ)$') {
            $newItem = [pscustomobject]@{ text = $candidate; saved_at = (Get-Date -Format "yyyy-MM-dd HH:mm:ss") }
            ORACLE-SaveMemories (@($existing) + @($newItem))
            Write-Host "기억 저장 완료." -ForegroundColor Green
        }
    } catch {}
}

function ORACLE-LoadProfile {
    ORACLE-EnsureMemory

    try {
        $profile = Get-Content -LiteralPath $OracleProfileFile -Raw -Encoding UTF8 |
            ConvertFrom-Json

        if ($null -ne $profile) { return $profile }
    } catch {}

    return [pscustomobject]@{
        assistant_name = "ORACLE"
        user_preferences = @()
        projects = @()
        important_facts = @()
    }
}

function ORACLE-GetProcessContext {
    try {
        $items = @(Get-Process -ErrorAction Stop |
            Sort-Object WorkingSet64 -Descending |
            Select-Object -First 8)

        if ($items.Count -eq 0) { return "프로세스 정보 없음" }

        return (($items | ForEach-Object {
            "{0} | PID {1} | RAM {2} MB" -f `
                $_.ProcessName,
                $_.Id,
                [math]::Round($_.WorkingSet64 / 1MB, 1)
        }) -join "`n")
    } catch {
        return "프로세스 정보 조회 실패"
    }
}

function ORACLE-GetNetworkContext {
    try {
        $items = @(Get-NetAdapter -ErrorAction Stop)

        if ($items.Count -eq 0) { return "네트워크 어댑터 없음" }

        return (($items | ForEach-Object {
            "{0} | 상태 {1} | 속도 {2}" -f `
                $_.Name, $_.Status, $_.LinkSpeed
        }) -join "`n")
    } catch {
        return "네트워크 정보 조회 실패"
    }
}

function ORACLE-GetDiskContext {
    try {
        $items = @(Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3")

        if ($items.Count -eq 0) { return "디스크 정보 없음" }

        return (($items | ForEach-Object {
            $free = if ($_.Size -gt 0) {
                [math]::Round(($_.FreeSpace / $_.Size) * 100, 1)
            } else { 0 }

            "{0} | 전체 {1} GB | 여유 {2} GB | 여유율 {3}%" -f `
                $_.DeviceID,
                [math]::Round($_.Size / 1GB, 1),
                [math]::Round($_.FreeSpace / 1GB, 1),
                $free
        }) -join "`n")
    } catch {
        return "디스크 정보 조회 실패"
    }
}

function ORACLE-GetSecurityContext {
    $result = New-Object System.Collections.Generic.List[string]

    try {
        $mp = Get-MpComputerStatus -ErrorAction Stop
        $result.Add("Defender: $($mp.AntivirusEnabled)")
        $result.Add("실시간 보호: $($mp.RealTimeProtectionEnabled)")
        $result.Add("백신 업데이트: $($mp.AntivirusSignatureLastUpdated)")
    } catch {
        $result.Add("Defender 상태 조회 불가")
    }

    try {
        $fw = @(Get-NetFirewallProfile -ErrorAction Stop)
        foreach ($item in $fw) {
            $result.Add("방화벽 $($item.Name): $($item.Enabled)")
        }
    } catch {
        $result.Add("방화벽 상태 조회 불가")
    }

    return ($result -join "`n")
}

function ORACLE-GetHardwareContext {
    $result = New-Object System.Collections.Generic.List[string]

    try {
        $pc = Get-CimInstance Win32_ComputerSystem
        $result.Add("제조사: $($pc.Manufacturer)")
        $result.Add("모델: $($pc.Model)")
        $result.Add("RAM: $([math]::Round($pc.TotalPhysicalMemory / 1GB, 1)) GB")
    } catch {}

    try {
        $cpu = @(Get-CimInstance Win32_Processor)
        foreach ($item in $cpu) {
            $result.Add("CPU: $($item.Name)")
            $result.Add("코어: $($item.NumberOfCores)")
            $result.Add("논리 프로세서: $($item.NumberOfLogicalProcessors)")
        }
    } catch {}

    try {
        $gpu = @(Get-CimInstance Win32_VideoController)
        foreach ($item in $gpu) {
            $result.Add("GPU: $($item.Name)")
        }
    } catch {}

    return ($result -join "`n")
}

function ORACLE-GetRecentEvents {
    try {
        if (!(Test-Path $NFLogFile)) {
            return "기록된 이벤트 없음"
        }

        return ((Get-Content -LiteralPath $NFLogFile -Tail 10 -ErrorAction Stop) -join "`n")
    } catch {
        return "최근 로그 조회 실패"
    }
}

function ORACLE-GetNightfallContext {
    try {
        $s = NF-GetStatus
        $profile = ORACLE-LoadProfile

        $temp = "측정 불가"
        if ($s.Temperature) {
            $temp = "{0} C ({1})" -f $s.Temperature.C, $s.Temperature.Name
        }

        $alerts = @(NF-GetAlerts $s)

        if ($alerts.Count -gt 0) {
            $alertText = ($alerts | ForEach-Object {
                "- " + $_.Message
            }) -join "`n"
        } else {
            $alertText = "현재 활성 경고 없음"
        }

        $preferences = if ($profile.user_preferences) {
            ($profile.user_preferences | ForEach-Object { "- $_" }) -join "`n"
        } else { "등록된 선호 정보 없음" }

        $projects = if ($profile.projects) {
            ($profile.projects | ForEach-Object { "- $_" }) -join "`n"
        } else { "등록된 프로젝트 없음" }

        $facts = if ($profile.important_facts) {
            ($profile.important_facts | ForEach-Object { "- $_" }) -join "`n"
        } else { "등록된 중요 정보 없음" }

        return @"
========== NIGHTFALL SYSTEM INTELLIGENCE ==========

[실시간 시스템]
컴퓨터: $($s.Computer)
사용자: $($s.User)
CPU: $($s.CPU)%
RAM: $($s.RAM)%
CPU 온도: $temp
측정 시각: $($s.Time)

[활성 경고]
$alertText

[상위 메모리 사용 프로세스]
$(ORACLE-GetProcessContext)

[네트워크 어댑터]
$(ORACLE-GetNetworkContext)

[디스크 상태]
$(ORACLE-GetDiskContext)

[보안 상태]
$(ORACLE-GetSecurityContext)

[하드웨어]
$(ORACLE-GetHardwareContext)

[최근 NIGHTFALL 로그]
$(ORACLE-GetRecentEvents)

========== ORACLE PROFILE ==========

[사용자 선호]
$preferences

[프로젝트]
$projects

[중요 정보]
$facts

==================================================
"@
    }
    catch {
        return "[NIGHTFALL STATUS UNAVAILABLE] $($_.Exception.Message)"
    }
}




# 2. ORACLE 푸터 관리
$script:OracleFooterRows = @()

function ORACLE-ClearFooter {
    try {
        $oldX = [Console]::CursorLeft
        $oldY = [Console]::CursorTop
        foreach ($row in $script:OracleFooterRows) {
            if ($row -ge 0 -and $row -lt [Console]::BufferHeight) {
                [Console]::SetCursorPosition(0, $row)
                [Console]::Write((" " * [Console]::WindowWidth))
            }
        }
        [Console]::SetCursorPosition(
            [Math]::Min($oldX, [Console]::WindowWidth - 1),
            [Math]::Min($oldY, [Console]::BufferHeight - 1)
        )
    } catch {}
    $script:OracleFooterRows = @()
}

function ORACLE-ShowFooter {
    try {
        $line1 = "sereviced by NIGHTFALL"
        $line2 = "from Anway. stuio"
        $width = [Console]::WindowWidth
        $script:OracleFooterRows = @(
            [Console]::CursorTop,
            [Console]::CursorTop + 1
        )
        [Console]::WriteLine((" " * [Math]::Max(0, $width - $line1.Length) + $line1))
        [Console]::WriteLine((" " * [Math]::Max(0, $width - $line2.Length) + $line2))
    } catch {
        Write-Host "sereviced by NIGHTFALL" -ForegroundColor DarkGray
        Write-Host "from Anway. stuio" -ForegroundColor DarkGray
    }
}

function ORACLE-Chat {
    ORACLE-EnsureMemory

    $history = New-Object System.Collections.ArrayList
    $memories = ORACLE-LoadMemories

    Write-Host ""
    Write-Host "  ORACLE AI // GEMMA 3 4B" -ForegroundColor Cyan
    Write-Host "  NIGHTFALL FULL SYSTEM INTEGRATION" -ForegroundColor Green
    Write-Host ""
    Write-Host "  /memory       기억 목록"
    Write-Host "  /remember     기억 저장"
    Write-Host "  /forget 번호  기억 삭제"
    Write-Host "  /profile      ORACLE 프로필 확인"
    Write-Host "  /system       실시간 시스템 상태"
    Write-Host "  /processes    프로세스 정보"
    Write-Host "  /network      네트워크 정보"
    Write-Host "  /disks        디스크 정보"
    Write-Host "  /security     보안 정보"
    Write-Host "  /hardware     하드웨어 정보"
    Write-Host "  /events       최근 NIGHTFALL 기록"
    Write-Host "  /clear        대화 문맥 초기화"
    Write-Host "  /exit         ORACLE 종료"
    Write-Host ""

    while ($true) {
        ORACLE-ClearFooter
        $line = (Read-Host "`nYOU").Trim()

        if ([string]::IsNullOrWhiteSpace($line)) { continue }

        if ($line -in @("/exit", "/bye")) { break }

        if ($line -eq "/clear") {
            $history.Clear()
            Write-Host "현재 대화 문맥을 초기화했습니다." -ForegroundColor Yellow
            continue
        }

        if ($line -eq "/memory") {
            $memories = ORACLE-LoadMemories

            if ($memories.Count -eq 0) {
                Write-Host "저장된 기억이 없습니다."
            } else {
                for ($i = 0; $i -lt $memories.Count; $i++) {
                    Write-Host ("[{0}] {1} ({2})" -f `
                        ($i + 1), $memories[$i].text, $memories[$i].saved_at)
                }
            }
            continue
        }

        if ($line -eq "/profile") {
            $profile = ORACLE-LoadProfile
            $profile | ConvertTo-Json -Depth 8 | Write-Host
            continue
        }

        if ($line -eq "/system") {
            $s = NF-GetStatus
            $s | Format-List | Out-Host
            continue
        }

        if ($line -eq "/processes") {
            ORACLE-GetProcessContext | Write-Host
            continue
        }

        if ($line -eq "/network") {
            ORACLE-GetNetworkContext | Write-Host
            continue
        }

        if ($line -eq "/disks") {
            ORACLE-GetDiskContext | Write-Host
            continue
        }

        if ($line -eq "/security") {
            ORACLE-GetSecurityContext | Write-Host
            continue
        }

        if ($line -eq "/hardware") {
            ORACLE-GetHardwareContext | Write-Host
            continue
        }

        if ($line -eq "/events") {
            ORACLE-GetRecentEvents | Write-Host
            continue
        }

        if ($line -match '^/forget\s+(\d+)$') {
            $memories = ORACLE-LoadMemories
            $idx = [int]$Matches[1] - 1

            if ($idx -ge 0 -and $idx -lt $memories.Count) {
                $kept = @()

                for ($i = 0; $i -lt $memories.Count; $i++) {
                    if ($i -ne $idx) { $kept += $memories[$i] }
                }

                ORACLE-SaveMemories $kept
                Write-Host "해당 기억을 삭제했습니다." -ForegroundColor Green
            } else {
                Write-Host "번호가 올바르지 않습니다." -ForegroundColor Yellow
            }
            continue
        }

        if ($line -match '^/remember\s+(.+)$') {
            $candidate = $Matches[1].Trim()

            if ($candidate.Length -gt 180 -or
                $candidate -match '(?i)(password|passwd|비밀번호|인증번호|인증코드|api.?key|token|토큰|secret|주소|전화번호|주민등록|건강|질병|진단)') {
                Write-Host "민감하거나 너무 긴 내용은 저장하지 않습니다." -ForegroundColor Yellow
                continue
            }

            $memories = ORACLE-LoadMemories
            $memories = @($memories) + @(
                [pscustomobject]@{
                    text = $candidate
                    saved_at = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
                }
            )

            ORACLE-SaveMemories $memories
            Write-Host "기억 저장 완료." -ForegroundColor Green
            continue
        }

        $memories = ORACLE-LoadMemories
        $memoryText = if ($memories.Count -gt 0) {
            ($memories | ForEach-Object { "- " + $_.text }) -join "`n"
        } else {
            "(저장된 기억 없음)"
        }

        $nightfallContext = ORACLE-GetNightfallContext
        $profile = ORACLE-LoadProfile
        $profileText = $profile | ConvertTo-Json -Depth 8 -Compress

        $systemText = @"
너는 NIGHTFALL에 통합된 AI 시스템 ORACLE이다.
한국어로 자연스럽고 정확하게 답하라.
내부 추론을 출력하지 말고 최종 답변만 제공하라.

[중요한 권한 제한]
- PC 명령을 실행하거나 설정을 변경했다고 주장하지 마라.
- 시스템 정보는 제공된 NIGHTFALL 조회 결과만 근거로 사용하라.
- 실제 조회되지 않은 정보는 추측하지 마라.
- 프로세스 종료, 파일 삭제, 네트워크 변경 등 위험한 행동을 지시하거나 실행하지 마라.
- 분석과 안전한 진단 안내만 수행하라.

[시스템 분석]
NIGHTFALL에서 제공하는 CPU, RAM, 온도, 프로세스, 네트워크, 디스크, 보안, 하드웨어, 로그 정보를 종합적으로 분석하라.
이상 징후가 있으면 관측값과 가능한 원인을 구분해서 설명하라.
경고가 없더라도 시스템 상태를 과장해서 정상이라고 단정하지 마라.

[NIGHTFALL 데이터]
$nightfallContext

[장기 기억]
$memoryText

[ORACLE PROFILE]
$profileText

사용자의 최신 발언을 가장 우선하라.
"@

        $messages = @(
            @{ role = "system"; content = $systemText }
        ) + @($history.ToArray()) + @(
            @{ role = "user"; content = $line }
        )

        $answer = ORACLE-CallModel $messages

        if (-not $answer) { continue }

        ORACLE-ClearFooter
        Write-Host "`nORACLE> $answer" -ForegroundColor Green
        ORACLE-ShowFooter

        [void]$history.Add(@{
            role = "user"
            content = $line
        })

        [void]$history.Add(@{
            role = "assistant"
            content = $answer
        })

        while ($history.Count -gt 16) {
            $history.RemoveAt(0)
        }

        ORACLE-ExtractMemory -UserText $line -AssistantText $answer
    }
}





# =========================================================
# NIGHTFALL 4.0 MODULES
# PC HEALTH SCORE / BOOT ANALYZER / STORAGE INTELLIGENCE
# =========================================================

function NF-GetStorageData {
    $result = @()

    try {
        $disks = @(Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3")

        foreach ($disk in $disks) {
            if ([double]$disk.Size -le 0) { continue }

            $size = [double]$disk.Size
            $free = [double]$disk.FreeSpace
            $used = $size - $free

            $result += [pscustomobject]@{
                Drive = $disk.DeviceID
                SizeGB = [math]::Round($size / 1GB, 1)
                UsedGB = [math]::Round($used / 1GB, 1)
                FreeGB = [math]::Round($free / 1GB, 1)
                FreePercent = [math]::Round(($free / $size) * 100, 1)
            }
        }
    } catch {
        NF-Log "Storage query failed: $($_.Exception.Message)"
    }

    return $result
}

function NF-HealthScore {
    NF-Header
    Write-Host "  PC HEALTH SCORE // 3.7" -ForegroundColor Cyan
    Write-Host "  ----------------------------------------"

    $s = NF-GetStatus
    $storage = @(NF-GetStorageData)

    $points = 0
    $maximum = 0
    $measured = 0

    # CPU
    if ($null -ne $s.CPU) {
        $maximum += 25
        $measured++

        if ($s.CPU -le 50) { $points += 25 }
        elseif ($s.CPU -le 70) { $points += 20 }
        elseif ($s.CPU -le 85) { $points += 12 }
        else { $points += 5 }

        Write-Host ("  CPU LOAD       : {0}%" -f $s.CPU)
    }

    # RAM
    if ($null -ne $s.RAM) {
        $maximum += 25
        $measured++

        if ($s.RAM -le 50) { $points += 25 }
        elseif ($s.RAM -le 70) { $points += 20 }
        elseif ($s.RAM -le 85) { $points += 12 }
        else { $points += 5 }

        Write-Host ("  RAM LOAD       : {0}%" -f $s.RAM)
    }

    # CPU Temperature
    if ($null -ne $s.Temperature) {
        $maximum += 25
        $measured++
        $t = [double]$s.Temperature.C

        if ($t -le 65) { $points += 25 }
        elseif ($t -le 75) { $points += 20 }
        elseif ($t -le 85) { $points += 12 }
        else { $points += 3 }

        Write-Host ("  CPU TEMPERATURE: {0} C" -f $t)
    } else {
        Write-Host "  CPU TEMPERATURE: N/A" -ForegroundColor Yellow
    }

    # Storage: lowest free-space percentage
    if ($storage.Count -gt 0) {
        $maximum += 25
        $measured++
        $minFree = ($storage | Measure-Object FreePercent -Minimum).Minimum

        if ($minFree -ge 25) { $points += 25 }
        elseif ($minFree -ge 15) { $points += 18 }
        elseif ($minFree -ge 10) { $points += 10 }
        else { $points += 3 }

        Write-Host ("  LOWEST DISK FREE: {0}%" -f $minFree)
    } else {
        Write-Host "  STORAGE        : N/A" -ForegroundColor Yellow
    }

    Write-Host ""
    Write-Host "  ----------------------------------------"

    if ($maximum -gt 0) {
        $score = [math]::Round(($points / $maximum) * 100)
        Write-Host ("  HEALTH SCORE   : {0}/100" -f $score) -ForegroundColor Green
        Write-Host ("  COVERAGE       : {0}/4 categories" -f $measured)
        Write-Host ("  RAW POINTS     : {0}/{1}" -f $points, $maximum)
    } else {
        Write-Host "  HEALTH SCORE   : UNAVAILABLE" -ForegroundColor Yellow
    }

    Write-Host ""
    Write-Host "  참고: 현재 측정값 기반 참고 점수이며 공식 하드웨어 진단 등급은 아닙니다." -ForegroundColor DarkGray

    NF-Log "PC Health Score viewed"
    Read-Host "`nEnter를 누르면 돌아갑니다"
}

function NF-BootAnalyzer {
    NF-Header
    Write-Host "  BOOT ANALYZER // 4.0" -ForegroundColor Cyan
    Write-Host "  ----------------------------------------"

    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $boot = [datetime]$os.LastBootUpTime
        $uptime = (Get-Date) - $boot

        Write-Host ("  LAST BOOT : {0}" -f $boot)
        Write-Host ("  UPTIME    : {0}일 {1}시간 {2}분" -f `
            [math]::Floor($uptime.TotalDays),
            $uptime.Hours,
            $uptime.Minutes)

        Write-Host ""

        # Windows 진단 이벤트가 있을 때만 부팅 시간 표시
        try {
            $event = Get-WinEvent `
                -FilterHashtable @{
                    LogName = "Microsoft-Windows-Diagnostics-Performance/Operational"
                    Id = 100
                } `
                -MaxEvents 1 `
                -ErrorAction Stop

            [xml]$xml = $event.ToXml()
            $durationNode = $xml.Event.EventData.Data |
                Where-Object { $_.Name -eq "BootDuration" } |
                Select-Object -First 1

            if ($null -ne $durationNode -and
                [double]$durationNode.'#text' -gt 0) {

                $seconds = [math]::Round(
                    ([double]$durationNode.'#text' / 1000), 1
                )

                Write-Host ("  RECORDED BOOT DURATION: {0} seconds" -f $seconds)
            } else {
                Write-Host "  BOOT DURATION: 기록 없음" -ForegroundColor Yellow
            }
        } catch {
            Write-Host "  BOOT DURATION: 이벤트 기록 조회 불가" -ForegroundColor Yellow
        }

        NF-Log "Boot analysis completed"
    } catch {
        Write-Host "부팅 정보를 가져올 수 없습니다." -ForegroundColor Red
        NF-Log "Boot analysis failed"
    }

    Write-Host ""
    Read-Host "Enter를 누르면 돌아갑니다"
}

function NF-StorageIntelligence {
    NF-Header
    Write-Host "  STORAGE INTELLIGENCE // 4.0" -ForegroundColor Cyan
    Write-Host "  ----------------------------------------"

    $storage = @(NF-GetStorageData)

    if ($storage.Count -eq 0) {
        Write-Host "저장 장치 정보를 조회할 수 없습니다." -ForegroundColor Yellow
    } else {
        $storage | ForEach-Object {
            Write-Host ""
            Write-Host ("  DRIVE       : {0}" -f $_.Drive)
            Write-Host ("  TOTAL       : {0} GB" -f $_.SizeGB)
            Write-Host ("  USED        : {0} GB" -f $_.UsedGB)
            Write-Host ("  FREE        : {0} GB" -f $_.FreeGB)
            Write-Host ("  FREE SPACE  : {0}%" -f $_.FreePercent)

            if ($_.FreePercent -lt 10) {
                Write-Host "  [CRITICAL] 저장 공간이 매우 부족합니다." -ForegroundColor Red
            } elseif ($_.FreePercent -lt 20) {
                Write-Host "  [WARNING] 저장 공간을 확인하세요." -ForegroundColor Yellow
            } else {
                Write-Host "  [NORMAL] 여유 공간 기준 충족" -ForegroundColor Green
            }
        }
    }

    NF-Log "Storage Intelligence viewed"
    Write-Host ""
    Read-Host "Enter를 누르면 돌아갑니다"
}


function NF-ShowStatus {
    NF-Header
    $s = NF-GetStatus
    Write-Host ("  PC             : {0}" -f $s.Computer)
    Write-Host ("  사용자         : {0}" -f $s.User)
    if ($s.CPUAvailable) { Write-Host ("  CPU 사용률     : {0}%" -f $s.CPU) }
    else { Write-Host "  CPU 사용률     : 측정 불가" -ForegroundColor Yellow }
    if ($s.RAMAvailable) { Write-Host ("  메모리 사용률  : {0}%" -f $s.RAM) }
    else { Write-Host "  메모리 사용률  : 측정 불가" -ForegroundColor Yellow }
    if ($s.TemperatureAvailable) {
        Write-Host ("  CPU 최고 온도  : {0} C ({1})" -f $s.Temperature.C, $s.Temperature.Name)
    } else {
        Write-Host "  CPU 최고 온도  : 측정 불가 (LibreHardwareMonitor 확인)" -ForegroundColor Yellow
    }
    Write-Host ("  측정 시각      : {0}" -f $s.Time)
    NF-Log "Status checked"
    Read-Host "`nEnter를 누르면 돌아갑니다"
}

function NF-Thermal {
    NF-Header
    Write-Host "  하드웨어 온도 센터" -ForegroundColor Cyan
    $d = NF-CollectData
    if ($d.TemperatureAvailable) {
        Write-Host ("  {0}: {1} C" -f $d.Temperature.Name, $d.Temperature.C) -ForegroundColor Green
        Write-Host "  데이터 출처: LibreHardwareMonitor"
    } else {
        Write-Host "  온도 데이터를 가져오지 못했습니다." -ForegroundColor Yellow
        Write-Host "  LibreHardwareMonitor와 Remote Web Server(8085)를 확인하세요."
        Write-Host ("  사유: {0}" -f $d.TemperatureError) -ForegroundColor DarkGray
    }
    NF-Log "Temperature checked"
    Read-Host "Enter를 누르면 돌아갑니다"
}

function NF-Network {
    NF-Header
    Write-Host "  네트워크 어댑터" -ForegroundColor Cyan
    $d = NF-CollectData
    if ($d.NetworkAvailable -and @($d.Adapters).Count -gt 0) {
        $d.Adapters | Select-Object Name, Status, LinkSpeed, MacAddress | Format-Table -AutoSize
    } else {
        Write-Host "  네트워크 어댑터 정보를 조회할 수 없습니다." -ForegroundColor Yellow
        Write-Host ("  사유: {0}" -f $d.NetworkError) -ForegroundColor DarkGray
    }
    Write-Host "`n  IP 구성" -ForegroundColor Cyan
    try {
        Get-NetIPConfiguration -ErrorAction Stop |
            Format-List InterfaceAlias, IPv4Address, IPv4DefaultGateway, DNSServer
    } catch {
        Write-Host ("  IP 구성 조회 실패: {0}" -f $_.Exception.Message) -ForegroundColor Yellow
    }
    NF-Log "Network information viewed"
    Read-Host "Enter를 누르면 돌아갑니다"
}

function NF-Disks {
    NF-Header
    Write-Host "  저장장치 공간 분석" -ForegroundColor Cyan
    $storage = @(NF-GetStorageData)
    if ($storage.Count -gt 0) {
        $storage | Select-Object Drive, VolumeName, SizeGB, FreeGB, FreePercent |
            Format-Table -AutoSize
    } else {
        $d = NF-CollectData
        Write-Host "  저장장치 정보를 조회할 수 없습니다." -ForegroundColor Yellow
        Write-Host ("  사유: {0}" -f $d.DiskError) -ForegroundColor DarkGray
    }
    NF-Log "Disk information viewed"
    Read-Host "Enter를 누르면 돌아갑니다"
}

function NF-Report {
    NF-Header
    $d = NF-CollectData
    $s = NF-GetStatus
    $file = Join-Path $NFLogDir ("diagnostic_4.0_{0}.txt" -f (Get-Date -Format "yyyyMMdd_HHmmss"))
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add("NIGHTFALL 4.0 - SYSTEM DIAGNOSTIC REPORT")
    $lines.Add(("Generated: {0}" -f (Get-Date)))
    $lines.Add(("Computer: {0}" -f $env:COMPUTERNAME))
    $lines.Add(("User: {0}" -f $env:USERNAME))
    $lines.Add("")
    $lines.Add("[SYSTEM STATUS]")
    $lines.Add(("CPU Load: {0}" -f $(if ($s.CPUAvailable) { "$($s.CPU)%" } else { "unavailable" })))
    $lines.Add(("RAM Load: {0}" -f $(if ($s.RAMAvailable) { "$($s.RAM)%" } else { "unavailable" })))
    if ($s.TemperatureAvailable) {
        $lines.Add(("Max Temperature: {0} C ({1})" -f $s.Temperature.C, $s.Temperature.Name))
    } else {
        $lines.Add(("Max Temperature: unavailable ({0})" -f $d.TemperatureError))
    }
    $lines.Add(("Data collected: {0}" -f $d.CollectedAt))
    $lines.Add("")
    $lines.Add("[OPERATING SYSTEM]")
    if ($d.OSAvailable) {
        $d.OS | Format-List Caption, Version, BuildNumber, OSArchitecture, LastBootUpTime |
            Out-String | ForEach-Object { $lines.Add($_) }
    } else {
        $lines.Add(("OS query failed: {0}" -f $d.OSError))
    }
    $lines.Add("[PROCESSORS]")
    try {
        Get-CimInstance Win32_Processor -ErrorAction Stop |
            Format-List Name, NumberOfCores, NumberOfLogicalProcessors, LoadPercentage |
            Out-String | ForEach-Object { $lines.Add($_) }
    } catch { $lines.Add(("Processor query failed: {0}" -f $_.Exception.Message)) }
    $lines.Add("[MEMORY]")
    try {
        Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop |
            Format-Table BankLabel, Capacity, Speed -AutoSize |
            Out-String | ForEach-Object { $lines.Add($_) }
    } catch { $lines.Add(("Memory module query failed: {0}" -f $_.Exception.Message)) }
    $lines.Add("[DISKS]")
    if ($d.DisksAvailable) {
        $d.Disks | Format-Table Drive, SizeGB, FreeGB, FreePercent -AutoSize |
            Out-String | ForEach-Object { $lines.Add($_) }
    } else { $lines.Add(("Disk query failed: {0}" -f $d.DiskError)) }
    $lines.Add("[NETWORK]")
    if ($d.NetworkAvailable) {
        $d.Adapters | Format-Table Name, Status, LinkSpeed -AutoSize |
            Out-String | ForEach-Object { $lines.Add($_) }
    } else { $lines.Add(("Network query failed: {0}" -f $d.NetworkError)) }
    $lines.Add("[SECURITY]")
    try {
        Get-MpComputerStatus -ErrorAction Stop |
            Format-List AntivirusEnabled, RealTimeProtectionEnabled, AntivirusSignatureLastUpdated |
            Out-String | ForEach-Object { $lines.Add($_) }
    } catch { $lines.Add(("Defender query unavailable: {0}" -f $_.Exception.Message)) }
    [System.IO.File]::WriteAllLines($file, $lines, (New-Object System.Text.UTF8Encoding($true)))
    NF-Log "Diagnostic report created: $file"
    Write-Host "  진단 보고서 저장 완료:" -ForegroundColor Green
    Write-Host "  $file" -ForegroundColor White
    Read-Host "`nEnter를 누르면 돌아갑니다"
}


function NIGHTFALL22 {
    while ($true) {
        NF-Header

        $divider = "╠" + ("═" * 62) + "╣"
        Write-Host $divider -ForegroundColor DarkCyan
        NF-WriteBoxRow -Text "  [ NIGHTFALL MODULES ]" -Color Green

        NF-WriteBoxRow -Text "  01 SYSTEM MONITOR       02 PROCESS MANAGER"
        NF-WriteBoxRow -Text "  03 NETWORK ANALYSIS     04 DISK ANALYSIS"
        NF-WriteBoxRow -Text "  05 THERMAL CENTER       06 SECURITY DIAGNOSIS"
        NF-WriteBoxRow -Text "  07 HARDWARE DIAGNOSIS   08 COMMAND CENTER"
        NF-WriteBoxRow -Text "  09 SYSTEM REPORT        10 ANOMALY DETECTION"
        NF-WriteBoxRow -Text "  11 ORACLE AI            12 EXIT"
        NF-WriteBoxRow -Text "  13 PC HEALTH SCORE      14 BOOT ANALYZER" -Color Cyan
        NF-WriteBoxRow -Text "  15 STORAGE INTELLIGENCE" -Color Cyan

        Write-Host $divider -ForegroundColor DarkCyan
        NF-WriteBoxRow -Text "  NIGHTFALL 4.0                         ANYWAY STUDIO" -Color Green
        Write-Host ("╚" + ("═" * 62) + "╝") -ForegroundColor DarkCyan

        $choice = Read-Host "`nNIGHTFALL 4.0 >"

        switch ($choice) {
            "1"  { NF-ShowStatus }
            "2"  { NF-Processes }
            "3"  { NF-Network }
            "4"  { NF-Disks }
            "5"  { NF-Thermal }
            "6"  { NF-Security }
            "7"  { NF-Hardware }
            "8"  { NF-CommandCenter }
            "9"  { NF-Report }
            "10" { NF-Monitor }
            "11" { ORACLE-Chat }
            "12" {
                NF-Log "NIGHTFALL 4.0 closed"
                Clear-Host
                return
            }
            "13" { NF-HealthScore }
            "14" { NF-BootAnalyzer }
            "15" { NF-StorageIntelligence }
            default {
                Write-Host "잘못된 선택입니다." -ForegroundColor Yellow
                Start-Sleep -Seconds 1
            }
        }
    }
}



# =========================================================
# NIGHTFALL 4.0 CORE
# 통합 데이터 수집 / 캐시 / 오류 및 측정 신뢰성 개선
# 기존 3.7 기능과 함수 이름은 호환성을 위해 유지
# =========================================================

$NFLogFile = Join-Path $NFLogDir "nightfall-4.0.log"
$script:NFVersion = "4.0"
$script:NFDataCache = $null
$script:NFDataCacheTime = [datetime]::MinValue
$script:NFDataCacheSeconds = 2

function NF-CollectData {
    param(
        [switch]$ForceRefresh
    )

    $now = Get-Date
    if (-not $ForceRefresh -and
        $null -ne $script:NFDataCache -and
        (($now - $script:NFDataCacheTime).TotalSeconds -lt $script:NFDataCacheSeconds)) {
        return $script:NFDataCache
    }

    $data = [ordered]@{
        CollectedAt = $now
        Computer = $env:COMPUTERNAME
        User = $env:USERNAME
        CPU = $null
        CPUAvailable = $false
        CPUError = $null
        RAM = $null
        RAMAvailable = $false
        RAMTotalGB = $null
        RAMFreeGB = $null
        RAMError = $null
        Temperature = $null
        TemperatureAvailable = $false
        TemperatureError = $null
        OS = $null
        Uptime = $null
        LastBoot = $null
        OSAvailable = $false
        OSError = $null
        Disks = @()
        DisksAvailable = $false
        DiskError = $null
        Adapters = @()
        NetworkAvailable = $false
        NetworkError = $null
    }

    try {
        $cpuItems = @(Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop)
        $cpuValues = @($cpuItems | Where-Object { $null -ne $_.LoadPercentage } |
            ForEach-Object { [double]$_.LoadPercentage })
        if ($cpuValues.Count -gt 0) {
            $data.CPU = [math]::Round((($cpuValues | Measure-Object -Average).Average), 0)
            $data.CPUAvailable = $true
        } else {
            $data.CPUError = "CPU 사용률 값이 제공되지 않았습니다."
        }
    } catch {
        $data.CPUError = $_.Exception.Message
    }

    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        $total = [double]$os.TotalVisibleMemorySize
        $free = [double]$os.FreePhysicalMemory
        if ($total -gt 0 -and $free -ge 0 -and $free -le $total) {
            $data.RAM = [math]::Round((($total - $free) / $total) * 100, 0)
            $data.RAMTotalGB = [math]::Round(($total * 1KB) / 1GB, 2)
            $data.RAMFreeGB = [math]::Round(($free * 1KB) / 1GB, 2)
            $data.RAMAvailable = $true
        } else {
            $data.RAMError = "메모리 총량 또는 여유량이 유효하지 않습니다."
        }
        $data.OS = $os
        $data.LastBoot = [datetime]$os.LastBootUpTime
        $data.Uptime = (Get-Date) - $data.LastBoot
        $data.OSAvailable = $true
    } catch {
        $data.RAMError = $_.Exception.Message
        $data.OSError = $_.Exception.Message
    }

    try {
        $temperature = NF-GetTemperature
        if ($null -ne $temperature -and $null -ne $temperature.C) {
            $data.Temperature = $temperature
            $data.TemperatureAvailable = $true
        } else {
            $data.TemperatureError = "온도 센서 데이터를 사용할 수 없습니다."
        }
    } catch {
        $data.TemperatureError = $_.Exception.Message
    }

    try {
        $diskItems = @(Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DriveType=3" -ErrorAction Stop |
            Where-Object { [double]$_.Size -gt 0 -and [double]$_.FreeSpace -ge 0 })
        $diskData = @()
        foreach ($disk in $diskItems) {
            $size = [double]$disk.Size
            $free = [double]$disk.FreeSpace
            if ($size -le 0 -or $free -gt $size) { continue }
            $diskData += [pscustomobject]@{
                Drive = [string]$disk.DeviceID
                VolumeName = [string]$disk.VolumeName
                SizeBytes = $size
                FreeBytes = $free
                UsedBytes = ($size - $free)
                SizeGB = [math]::Round($size / 1GB, 1)
                UsedGB = [math]::Round(($size - $free) / 1GB, 1)
                FreeGB = [math]::Round($free / 1GB, 1)
                FreePercent = [math]::Round(($free / $size) * 100, 1)
            }
        }
        $data.Disks = @($diskData)
        $data.DisksAvailable = ($diskData.Count -gt 0)
        if (-not $data.DisksAvailable) { $data.DiskError = "고정 디스크를 찾지 못했습니다." }
    } catch {
        $data.DiskError = $_.Exception.Message
    }

    try {
        $adapterItems = @(Get-NetAdapter -ErrorAction Stop)
        $data.Adapters = @($adapterItems)
        $data.NetworkAvailable = $true
    } catch {
        $data.NetworkError = $_.Exception.Message
    }

    $script:NFDataCache = [pscustomobject]$data
    $script:NFDataCacheTime = Get-Date
    return $script:NFDataCache
}

function NF-GetStatus {
    $d = NF-CollectData
    [pscustomobject]@{
        CPU = $d.CPU
        CPUAvailable = $d.CPUAvailable
        CPUError = $d.CPUError
        RAM = $d.RAM
        RAMAvailable = $d.RAMAvailable
        RAMError = $d.RAMError
        Temperature = $d.Temperature
        TemperatureAvailable = $d.TemperatureAvailable
        TemperatureError = $d.TemperatureError
        Computer = $d.Computer
        User = $d.User
        Time = $d.CollectedAt
        CollectedAt = $d.CollectedAt
        OS = $d.OS
        LastBoot = $d.LastBoot
        Uptime = $d.Uptime
        DataCoverage = @(
            [bool]$d.CPUAvailable,
            [bool]$d.RAMAvailable,
            [bool]$d.TemperatureAvailable,
            [bool]$d.DisksAvailable,
            [bool]$d.NetworkAvailable
        )
    }
}

function NF-GetStorageData {
    $d = NF-CollectData
    return @($d.Disks)
}

function NF-Header {
    Clear-Host
    $d = NF-CollectData
    $cpuText = if ($d.CPUAvailable) { "{0}%" -f $d.CPU } else { "N/A" }
    $ramText = if ($d.RAMAvailable) { "{0}%" -f $d.RAM } else { "N/A" }
    $tempText = if ($d.TemperatureAvailable) { "{0} C" -f [math]::Round([double]$d.Temperature.C, 1) } else { "N/A" }

    $storageText = "UNKNOWN"
    if ($d.DisksAvailable) {
        $minimumFree = ($d.Disks | Measure-Object -Property FreePercent -Minimum).Minimum
        if ($minimumFree -lt 10) { $storageText = "CRITICAL" }
        elseif ($minimumFree -lt 20) { $storageText = "WARNING" }
        else { $storageText = "NORMAL" }
    }

    $networkText = "UNKNOWN"
    if ($d.NetworkAvailable) {
        if (@($d.Adapters | Where-Object { $_.Status -eq "Up" }).Count -gt 0) {
            $networkText = "CONNECTED"
        } else {
            $networkText = "OFFLINE"
        }
    }

    $bootText = "UNKNOWN"
    if ($null -ne $d.Uptime) {
        $bootText = "{0}D {1}H" -f [int][math]::Floor($d.Uptime.TotalDays), $d.Uptime.Hours
    }

    $border = "╔" + ("═" * 62) + "╗"
    $divider = "╠" + ("═" * 62) + "╣"
    $blank = "║" + (" " * 62) + "║"
    Write-Host ""
    Write-Host $border -ForegroundColor DarkCyan
    Write-Host $blank -ForegroundColor DarkCyan

    $logo = @(
        "█   █ █████  ███  █   █ █████ █████  ███  █     █    "
        "██  █   █   █   █ █   █   █   █     █   █ █     █    "
        "█ █ █   █   █     █████   █   ████  █████ █     █    "
        "█  ██   █   █  ██ █   █   █   █     █   █ █     █    "
        "█   █ █████  ████ █   █   █   █     █   █ █████ █████"
    )
    foreach ($logoLine in $logo) { NF-WriteBoxRow -Text $logoLine -Color Cyan }

    Write-Host $blank -ForegroundColor DarkCyan
    NF-WriteBoxRow -Text "                    SYSTEM CONTROL CENTER" -Color Green
    NF-WriteBoxRow -Text "                         NIGHTFALL 4.0" -Color Cyan
    Write-Host $divider -ForegroundColor DarkCyan
    NF-WriteBoxRow -Text "  [ 시스템 상태 ]              [ 하드웨어 모니터 ]" -Color Green
    NF-WriteBoxRow -Text ("  CPU       : {0,-8}  CPU 온도 : {1,-12}" -f $cpuText, $tempText)
    NF-WriteBoxRow -Text ("  메모리    : {0,-8}  저장장치 : {1,-12}" -f $ramText, $storageText)
    NF-WriteBoxRow -Text ("  네트워크  : {0,-12}  부팅      : {1,-12}" -f $networkText, $bootText)
    Write-Host $divider -ForegroundColor DarkCyan
}

function NF-GetAlerts {
    param([object]$Status)
    $alerts = @()
    if ($null -eq $Status) { return @() }

    if ($Status.CPUAvailable -and $null -ne $Status.CPU -and $Status.CPU -ge 85) {
        $alerts += [pscustomobject]@{ Key = "CPU"; Message = "CPU 사용률 높음: $($Status.CPU)%" }
    }
    if ($Status.RAMAvailable -and $null -ne $Status.RAM -and $Status.RAM -ge 90) {
        $alerts += [pscustomobject]@{ Key = "RAM"; Message = "RAM 사용률 높음: $($Status.RAM)%" }
    }
    if ($Status.TemperatureAvailable -and $Status.Temperature -and $Status.Temperature.C -ge 85) {
        $alerts += [pscustomobject]@{ Key = "TEMP"; Message = "CPU 온도 높음: $($Status.Temperature.C) C" }
    }
    return @($alerts)
}

function NF-HealthScore {
    NF-Header
    Write-Host "  PC HEALTH SCORE // 4.0" -ForegroundColor Cyan
    Write-Host "  ----------------------------------------"
    $s = NF-GetStatus
    $storage = @(NF-GetStorageData)
    $points = 0
    $maximum = 0
    $measured = 0

    if ($s.CPUAvailable -and $null -ne $s.CPU) {
        $maximum += 25; $measured++
        if ($s.CPU -le 50) { $points += 25 }
        elseif ($s.CPU -le 70) { $points += 20 }
        elseif ($s.CPU -le 85) { $points += 12 }
        else { $points += 5 }
        Write-Host ("  CPU 사용률       : {0}%" -f $s.CPU)
    } else { Write-Host "  CPU 사용률       : 측정 불가" -ForegroundColor Yellow }

    if ($s.RAMAvailable -and $null -ne $s.RAM) {
        $maximum += 25; $measured++
        if ($s.RAM -le 50) { $points += 25 }
        elseif ($s.RAM -le 70) { $points += 20 }
        elseif ($s.RAM -le 85) { $points += 12 }
        else { $points += 5 }
        Write-Host ("  메모리 사용률    : {0}%" -f $s.RAM)
    } else { Write-Host "  메모리 사용률    : 측정 불가" -ForegroundColor Yellow }

    if ($s.TemperatureAvailable -and $null -ne $s.Temperature) {
        $maximum += 25; $measured++
        $t = [double]$s.Temperature.C
        if ($t -le 65) { $points += 25 }
        elseif ($t -le 75) { $points += 20 }
        elseif ($t -le 85) { $points += 12 }
        else { $points += 3 }
        Write-Host ("  CPU 온도         : {0} C" -f $t)
    } else { Write-Host "  CPU 온도         : 측정 불가" -ForegroundColor Yellow }

    if ($storage.Count -gt 0) {
        $maximum += 25; $measured++
        $minFree = ($storage | Measure-Object -Property FreePercent -Minimum).Minimum
        if ($minFree -ge 25) { $points += 25 }
        elseif ($minFree -ge 15) { $points += 18 }
        elseif ($minFree -ge 10) { $points += 10 }
        else { $points += 3 }
        Write-Host ("  최소 디스크 여유 : {0}%" -f $minFree)
    } else { Write-Host "  저장장치         : 측정 불가" -ForegroundColor Yellow }

    Write-Host ""
    Write-Host "  ----------------------------------------"
    if ($maximum -gt 0) {
        $score = [math]::Round(($points / $maximum) * 100)
        Write-Host ("  HEALTH SCORE   : {0}/100" -f $score) -ForegroundColor Green
        Write-Host ("  COVERAGE       : {0}/4 항목" -f $measured)
        Write-Host ("  RAW POINTS     : {0}/{1}" -f $points, $maximum)
    } else {
        Write-Host "  HEALTH SCORE   : 측정 불가" -ForegroundColor Yellow
    }
    Write-Host ""
    Write-Host "  참고: 측정 가능한 항목만으로 계산한 참고 점수입니다." -ForegroundColor DarkGray
    NF-Log "PC Health Score viewed"
    Read-Host "`nEnter를 누르면 돌아갑니다"
}

function ORACLE-GetDiskContext {
    $items = @(NF-GetStorageData)
    if ($items.Count -eq 0) { return "디스크 정보 조회 불가" }
    return (($items | ForEach-Object {
        "{0} | 전체 {1} GB | 여유 {2} GB | 여유율 {3}%" -f $_.Drive, $_.SizeGB, $_.FreeGB, $_.FreePercent
    }) -join "`n")
}

function ORACLE-GetNetworkContext {
    $d = NF-CollectData
    if (-not $d.NetworkAvailable) { return "네트워크 정보 조회 실패: $($d.NetworkError)" }
    if (@($d.Adapters).Count -eq 0) { return "네트워크 어댑터 없음" }
    return (($d.Adapters | ForEach-Object {
        "{0} | 상태 {1} | 속도 {2}" -f $_.Name, $_.Status, $_.LinkSpeed
    }) -join "`n")
}

function NIGHTFALL22 {
    while ($true) {
        NF-Header
        $divider = "╠" + ("═" * 62) + "╣"
        Write-Host $divider -ForegroundColor DarkCyan
        NF-WriteBoxRow -Text "  [ NIGHTFALL 4.0 모듈 ]" -Color Green
        NF-WriteBoxRow -Text "  01 시스템 관제          02 프로세스 관리자"
        NF-WriteBoxRow -Text "  03 네트워크 분석        04 디스크 분석"
        NF-WriteBoxRow -Text "  05 온도 센터            06 보안 진단"
        NF-WriteBoxRow -Text "  07 하드웨어 진단        08 명령 센터"
        NF-WriteBoxRow -Text "  09 종합 진단 보고서     10 이상 감지 시스템"
        NF-WriteBoxRow -Text "  11 ORACLE AI            12 종료"
        NF-WriteBoxRow -Text "  13 PC 건강 점수         14 부팅 분석기" -Color Cyan
        NF-WriteBoxRow -Text "  15 저장장치 인텔리전스" -Color Cyan
        Write-Host $divider -ForegroundColor DarkCyan
        NF-WriteBoxRow -Text "  NIGHTFALL 4.0                         ANYWAY STUDIO" -Color Green
        Write-Host ("╚" + ("═" * 62) + "╝") -ForegroundColor DarkCyan

        $choice = Read-Host "`nNIGHTFALL 4.0 >"
        switch ($choice) {
            "1"  { NF-ShowStatus }
            "2"  { NF-Processes }
            "3"  { NF-Network }
            "4"  { NF-Disks }
            "5"  { NF-Thermal }
            "6"  { NF-Security }
            "7"  { NF-Hardware }
            "8"  { NF-CommandCenter }
            "9"  { NF-Report }
            "10" { NF-Monitor }
            "11" { ORACLE-Chat }
            "12" { NF-Log "NIGHTFALL 4.0 closed"; Clear-Host; return }
            "13" { NF-HealthScore }
            "14" { NF-BootAnalyzer }
            "15" { NF-StorageIntelligence }
            default { Write-Host "잘못된 선택입니다." -ForegroundColor Yellow; Start-Sleep -Seconds 1 }
        }
    }
}

function NIGHTFALL30 { NIGHTFALL22 }
function NIGHTFALL4 { NIGHTFALL22 }


NF-Log "NIGHTFALL 4.0 loaded"
Write-Host "NIGHTFALL 4.0 로드 완료. NIGHTFALL4 명령으로 실행하세요." -ForegroundColor Green
Write-Host "통합 데이터 수집 엔진 및 3.7 호환 모듈 준비 완료." -ForegroundColor Cyan
