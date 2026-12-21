# NIGHTFALL 4.0 — BLACK EDITION

## 구성
- `NIGHTFALL-4.0.ps1` : 메인 PowerShell 프로그램
- `NIGHTFALL-4.0-START.bat` : 실행 런처

## 설치
1. PowerShell에서 NIGHTFALL 설정 폴더를 엽니다.
   ```powershell
   explorer "$HOME\.nightfall"
   ```
2. `NIGHTFALL-4.0.ps1` 파일을 위 폴더에 복사합니다.
3. 파일 이름을 `nightfall-4.0.ps1`로 변경합니다.
4. `NIGHTFALL-4.0-START.bat`을 실행합니다.

기존 `nightfall-3.7.ps1` 및 다른 버전 파일은 덮어쓰지 않습니다.

## PowerShell에서 직접 실행
```powershell
. "$HOME\.nightfall\nightfall-4.0.ps1"
NIGHTFALL4
```

실행 정책 관련 제한이 발생할 때는 현재 PowerShell 프로세스에만 적용되는 아래 명령을 사용할 수 있습니다.
```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
```

## 주요 기능
- 시스템 관제 및 프로세스 정보
- 네트워크 / 디스크 분석
- 하드웨어 온도 정보(지원 환경)
- 보안 및 하드웨어 진단
- 종합 진단 보고서
- 이상 감지 모니터
- ORACLE AI(선택적 로컬 Ollama 연동)
- PC 건강 점수
- 부팅 분석기
- 저장장치 인텔리전스

## 참고
- 일부 온도 정보는 LibreHardwareMonitor의 로컬 웹 서버 설정이 필요합니다.
- ORACLE AI는 기존 Ollama 로컬 API 및 `gemma3:4b` 구성을 사용합니다.
- Windows 권한, 드라이버 및 서비스 상태에 따라 일부 값은 조회되지 않을 수 있습니다.
- 실행 정책 우회는 현재 PowerShell 프로세스에만 적용하며 시스템 전체 정책을 영구 변경하지 않습니다.
