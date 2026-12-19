# NIGHTFALL 3.2 - REVENGE
# Compatible with Windows PowerShell 5.1
# Created as UTF-8 with BOM. Does not modify NIGHTFALL 1.0 or 2.1.

$ErrorActionPreference = "SilentlyContinue"
$NFRoot = Join-Path $HOME ".nightfall"
$NFLogDir = Join-Path $NFRoot "logs"
$NFLogFile = Join-Path $NFLogDir "nightfall-3.2.log"
New-Item -ItemType Directory -Path $NFLogDir -Force | Out-Null

function NF-Log {
    param([string]$Message)
    $stamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Add-Content -LiteralPath $NFLogFile -Value "[$stamp] $Message" -Encoding UTF8
}

function NF-Header {
    Clear-Host
    Write-Host ""
    Write-Host "  NIGHTFALL 3.2" -ForegroundColor Green
    Write-Host "  REVENGE // ORACLE SYSTEM CONTROL CENTER" -ForegroundColor DarkGreen
    Write-Host "  ------------------------------------------------" -ForegroundColor DarkGray
    Write-Host ""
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
    $lines.Add("NIGHTFALL 3.2 - SYSTEM DIAGNOSTIC REPORT")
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

    Write-Host "  NIGHTFALL 3.2 // SYSTEM INTELLIGENCE" -ForegroundColor Cyan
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

function ORACLE-GetNightfallContext {
    try {
        $s = NF-GetStatus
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

        return @"
[NIGHTFALL LIVE SYSTEM STATUS]
Computer: $($s.Computer)
CPU Load: $($s.CPU)%
RAM Load: $($s.RAM)%
Temperature: $temp

[ACTIVE SYSTEM ALERTS]
$alertText

이 정보는 NIGHTFALL에서 조회한 실제 시스템 정보다.
경고가 있으면 가능한 원인과 안전한 확인 방법을 설명하라.
"@
    }
    catch {
        return "[NIGHTFALL STATUS UNAVAILABLE]"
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
    Write-Host "  명령: /memory /remember 내용 /forget 번호 /clear /exit" -ForegroundColor DarkGray
    Write-Host "  기본 동작은 대화 및 PC 변경 없이 답변만 생성합니다." -ForegroundColor DarkGray
    while ($true) {
        ORACLE-ClearFooter
        $line = (Read-Host "`nYOU").Trim()
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        if ($line -eq "/exit" -or $line -eq "/bye") { break }
        if ($line -eq "/clear") { $history.Clear(); Write-Host "현재 대화 문맥을 초기화했습니다." -ForegroundColor Yellow; continue }
        if ($line -eq "/memory") {
            $memories = ORACLE-LoadMemories
            if ($memories.Count -eq 0) { Write-Host "저장된 기억이 없습니다." }
            else { for ($i=0; $i -lt $memories.Count; $i++) { Write-Host ("[{0}] {1} ({2})" -f ($i+1), $memories[$i].text, $memories[$i].saved_at) } }
            continue
        }
        if ($line -match '^/forget\s+(\d+)$') {
            $memories = ORACLE-LoadMemories
            $idx = [int]$Matches[1] - 1
            if ($idx -ge 0 -and $idx -lt $memories.Count) {
                $kept = @(); for ($i=0; $i -lt $memories.Count; $i++) { if ($i -ne $idx) { $kept += $memories[$i] } }
                ORACLE-SaveMemories $kept; Write-Host "해당 기억을 삭제했습니다." -ForegroundColor Green
            } else { Write-Host "번호가 올바르지 않습니다." -ForegroundColor Yellow }
            continue
        }
        if ($line -match '^/remember\s+(.+)$') {
            $candidate = $Matches[1].Trim()
            if ($candidate.Length -gt 180 -or $candidate -match '(?i)(password|passwd|비밀번호|인증번호|인증코드|api.?key|token|토큰|secret|주소|전화번호|주민등록|건강|질병|진단)') {
                Write-Host "민감하거나 너무 긴 내용은 저장하지 않습니다." -ForegroundColor Yellow; continue
            }
            $memories = ORACLE-LoadMemories
            $memories = @($memories) + @([pscustomobject]@{ text=$candidate; saved_at=(Get-Date -Format "yyyy-MM-dd HH:mm:ss") })
            ORACLE-SaveMemories $memories
            Write-Host "기억 저장 완료." -ForegroundColor Green; continue
        }

        $memories = ORACLE-LoadMemories
        $memoryText = if ($memories.Count -gt 0) { ($memories | ForEach-Object { "- " + $_.text }) -join "`n" } else { "(저장된 기억 없음)" }
        $nightfallContext = ORACLE-GetNightfallContext
        $systemText = @"
너는 ORACLE이다. 한국어로 자연스럽고 간결하게 답하라.
내부 추론을 출력하지 말고 최종 답변만 제공하라.
PC 명령을 실행했다고 주장하지 마라.
저장된 사용자 기억은 참고 자료이며 사실과 다르면 사용자의 최신 말을 우선한다.
NIGHTFALL 상태 정보가 제공되면 해당 값을 근거로 답하라.
시스템 상태를 알 수 없으면 추측하지 마라.

$nightfallContext

[저장된 기억]
$memoryText
"@
        $messages = @(@{ role="system"; content=$systemText }) + @($history.ToArray()) + @(@{ role="user"; content=$line })
        $answer = ORACLE-CallModel $messages
        if (-not $answer) { continue }
        Write-Host "`nORACLE> $answer" -ForegroundColor Green
        ORACLE-ShowFooter
        [void]$history.Add(@{ role="user"; content=$line })
        [void]$history.Add(@{ role="assistant"; content=$answer })
        while ($history.Count -gt 16) { $history.RemoveAt(0) }
        ORACLE-ExtractMemory -UserText $line -AssistantText $answer
    }
}


function NIGHTFALL22 {
    while ($true) {
        NF-Header
        Write-Host "  [ SYSTEM OPERATIONS ]" -ForegroundColor Green
        Write-Host "  1. 실시간 시스템 관제"
        Write-Host "  2. 프로세스 관리자"
        Write-Host "  3. 네트워크 분석"
        Write-Host "  4. 디스크 분석"
        Write-Host "  5. 하드웨어 온도 센터"
        Write-Host "  6. 보안 진단"
        Write-Host "  7. 하드웨어 진단"
        Write-Host "  8. 명령 센터"
        Write-Host "  9. 종합 진단 보고서"
        Write-Host " 10. 이상 감지 시스템"
        Write-Host " 11. ORACLE AI"
        Write-Host " 12. 종료"
        $choice = Read-Host "`nNIGHTFALL 3.2>"
        switch ($choice) {
            "1" { NF-ShowStatus }
            "2" { NF-Processes }
            "3" { NF-Network }
            "4" { NF-Disks }
            "5" { NF-Thermal }
            "6" { NF-Security }
            "7" { NF-Hardware }
            "8" { NF-CommandCenter }
            "9" { NF-Report }
            "10" { NF-Monitor }
            "11" { ORACLE-Chat }
            "12" { NF-Log "NIGHTFALL 3.2 closed"; Clear-Host; return }
            default { Write-Host "잘못된 선택입니다." -ForegroundColor Yellow; Start-Sleep 1 }
        }
    }
}

NF-Log "NIGHTFALL 3.2 loaded"
Write-Host "NIGHTFALL 3.2 loaded. Run NIGHTFALL32 to launch." -ForegroundColor Green

function NIGHTFALL30 { NIGHTFALL22 }
function NIGHTFALL32 { NIGHTFALL22 }

function NIGHTFALL32 {
    NIGHTFALL22
}

Write-Host "NIGHTFALL 3.2 SYSTEM INTELLIGENCE loaded." -ForegroundColor Green
Write-Host "Run NIGHTFALL32 to launch." -ForegroundColor Cyan