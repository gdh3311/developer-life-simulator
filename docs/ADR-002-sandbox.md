# ADR-002 플레이어 코드 실행 격리

상태: 채택(M9 프로토타입) · 2026-12-16 · 관련: [ADR-001](ADR-001-engine.md), [M9~M15 로드맵](ROADMAP_M9_M15.md#m9-실행-환경-gitnode-동봉과-격리)

## 맥락

플레이어가 쓴 TypeScript는 실제 Node 프로세스로 실행된다(공개 테스트, 숨은 CI, 실험 도구, 아케이드·페이지 빌드 등 9곳). M9 전에는 `node --test`가 사용자 권한 그대로 돌았다. 같은 플래그로 측정한 결과(Node 22.12):

| 시도 | M9 전 |
|---|---|
| 작업 폴더 밖 파일 읽기·쓰기 | 허용 |
| 다른 프로그램 실행 | 허용 |
| 네트워크 접속 | 허용 |
| 사용자 이름·사용자 폴더 경로(환경 변수) | 노출 |
| 무한 반복 | 25초 타임아웃으로 종료 |
| 거대한 출력 | 메모리에 전부 쌓임 |

외부 사람에게 빌드를 주려면 플레이어 코드(실수든 의도든)가 게임 폴더 밖에 손대지 못해야 한다.

## 검토한 선택지

1. **Node 권한 모드만**(`--experimental-permission`, 22.13·23.5부터 `--permission`). 파일 읽기·쓰기와 하위 프로세스는 막지만 Node 22에는 네트워크 권한이 없다. Node 문서는 이 기능이 **악성 코드 앞에서 보안을 보장하지 않는다**고 적는다. 단독으로는 부족하다.
2. **Windows AppContainer + 작업 개체(Job Object).** 운영체제가 강제한다. 능력을 하나도 주지 않은 AppContainer는 네트워크(외부·루프백 모두)가 없고, ACL로 허락한 폴더만 접근한다. 작업 개체는 프로세스 수·메모리를 제한하고, 도우미가 죽으면 자식까지 함께 끝낸다. 관리자 권한이 필요 없다.
3. **가상 머신·컨테이너(WSL, Windows Sandbox, Docker).** 격리는 가장 강하지만 플레이어 PC에 설치·활성화를 요구한다. 게임에는 과하다.
4. **방화벽 규칙으로 동봉 Node의 네트워크 차단.** 설치 시 관리자 권한이 필요하고 파일 접근은 못 막는다. 2의 보조로도 필요 없다.

## 결정

**2를 주 격리로, 1을 두 번째 층으로 쓴다.**

- `runtime/sandbox_run.exe`(소스 `tools/sandbox/sandbox_run.cs`, 빌드 `tools/sandbox/build.ps1`). Windows에 기본 포함된 .NET Framework 4.x의 `csc`로 빌드하므로 내려받을 것이 없다.
  - AppContainer 프로필 `DeveloperLifeSimulator.Sandbox`(능력 없음).
  - 저장 슬롯의 작업 폴더는 **읽기만**, 그 안의 `.sandbox_tmp`만 **읽기·쓰기**. 원격 저장소·동료 봇 저장소도 고칠 수 없다. 권한은 폴더에 직접 부여된 ACE가 없을 때만 `icacls`로 한 번 부여한다(작업 폴더 준비 때 미리 실행).
  - 작업 개체: 프로세스 4개, 메모리 1024MB, 시간 제한, 도우미 종료 시 전부 종료.
  - 환경 변수는 최소한만: `SystemRoot`, `SystemDrive`, `PATH`(런타임 폴더), `TEMP`·`TMP`·`USERPROFILE`·`APPDATA`·`LOCALAPPDATA`(모두 격리 임시 폴더). AppContainer 생성 시 Windows가 사용자 데이터 폴더 계열 변수를 찾으므로(없으면 오류 203) 격리 폴더를 가리키게 둔다.
- `scripts/services/runtime.gd`가 Git·Node 위치와 격리 실행 명령을 정한다. `Workspace.run("node", …)`은 모두 여기를 거친다. Node 옵션을 덧붙인다.
  - `--experimental-permission --allow-fs-read=<작업 폴더> --allow-fs-write=<.sandbox_tmp>`(호출 쪽이 더 좁게 지정했으면 그대로).
  - `--preserve-symlinks --preserve-symlinks-main`: ES 모듈 로더가 `C:\`부터 상위 폴더를 확인하는데 AppContainer는 그 폴더들을 읽을 수 없다.
  - `--test`에는 `--experimental-test-isolation=none`: 테스트 파일마다 하위 프로세스를 띄우지 않는다(하위 프로세스는 권한 모드에서 막힌다).
  - 테스트 파일은 체크아웃 기준 상대 경로로 넘긴다. 절대 경로는 검색 패턴으로 취급되어 `C:\`부터 훑는다.
- `ProcJob`은 출력 스트림마다 4MB까지만 보관하고 나머지는 읽어서 버린다.
- `DLS_SANDBOX=0`이면 격리를 끈다(디버깅, 그리고 `sandbox` 스위트의 대조 실행).

## 검증

`-Suite sandbox`(26개 검사)가 게임의 실제 테스트 경로(`Workspace.run_tests`)로 위험한 테스트 파일을 실행한다.

| 시도 | 격리 끔(대조) | 격리 켬 |
|---|---|---|
| 작업 폴더 밖 파일 읽기 | 새어 나감 | 차단 |
| 작업 폴더 밖 파일 쓰기 | 새어 나감 | 차단 |
| 원격 저장소에 파일 심기 | 새어 나감 | 차단 |
| 다른 프로그램 실행 | 새어 나감 | 차단 |
| `C:\Users` 목록 | 새어 나감 | 차단 |
| 이 PC 안 서버에 접속 | 새어 나감 | 차단 |
| 사용자 이름 환경 변수 | 새어 나감 | 없음 |

무한 반복은 시간 제한으로 끝나고, 약 24MB 출력은 4MB에서 잘리며 잘렸다고 표시되고, 메모리 폭주는 실패로 끝난다. 그 뒤 정상 테스트는 그대로 통과한다.

## 한계와 남은 일

- **Git은 아직 격리하지 않는다.** 게임이 만든 명령만 실행되고(`check_git_args`), 훅 경로·전역 설정은 이미 게임 폴더로 고정돼 있다. 플레이어가 Git에 임의 실행 경로를 넘길 수 없게 막는 목록(`GIT_BLOCKED_OPTS`)이 있다. 출시 전 Git 하위 프로세스(자격 증명 도우미, 편집기)가 호출되지 않는지 다시 확인한다.
- **작업 폴더 경로 자체에는 사용자 이름이 들어 있다**(`C:\Users\<이름>\AppData\…`). 플레이어 코드는 `process.cwd()`로 이를 볼 수 있다. 화면에 보이는 출력은 이미 가상 경로로 바꾼다(`Workspace.virtualize`).
- **런타임 동봉은 아직이다.** `runtime.gd`는 `runtime/node/node.exe`, `runtime/git/cmd/git.exe`가 있으면 그것을 쓰고, 없으면 개발 중에만 시스템 설치본을 쓴다. 동봉할 Node·Git 배포본을 내려받아 넣는 일(버전, 라이선스 고지, 크기)은 다음 단계다. 동봉 Node가 23.5 이상이면 플래그 이름이 `--permission`, `--test-isolation=none`으로 바뀌므로 `runtime.gd`에서 버전을 보고 고른다. Node 25 이상의 `--allow-net`이 있으면 네트워크도 두 층으로 막을 수 있다.
- **Windows 전용.** 다른 플랫폼은 출시 범위가 아니다(`sandbox_exe()`가 빈 값이면 격리 없이 실행).
- **출시용 도우미.** 지금은 .NET Framework로 빌드한다(Windows 10 1903 이상·11에 기본 포함). 서명된 실행 파일로 바꿀지는 M10에서 정한다.
