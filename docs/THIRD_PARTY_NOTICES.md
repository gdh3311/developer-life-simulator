# 제3자 구성 요소 고지

게임과 함께 배포하는 외부 프로그램. 버전과 체크섬은 `tools/runtime/fetch.ps1`에 고정돼 있다.

| 구성 요소 | 버전 | 위치 | 라이선스 | 출처 |
|---|---|---|---|---|
| Node.js | 26.15.0 (LTS) | `runtime/node/node.exe` | MIT 및 포함된 의존성 라이선스. 전문은 `runtime/node/LICENSE` | https://nodejs.org/dist/v26.15.0/ |
| MinGit (Git for Windows) | 2.56.1.windows.2 | `runtime/git/` | GPL v2 및 포함된 구성 요소 라이선스. 전문은 `runtime/git/LICENSE.txt` | https://github.com/git-for-windows/git/releases/tag/v2.56.1.windows.2 |
| Godot Engine | 4.7.2 | 게임 실행 파일 | MIT | https://godotengine.org/license |

## 배포 시 확인할 것

- **GPL v2(MinGit).** 바이너리를 배포하려면 해당 버전의 소스를 받을 수 있게 해야 한다. 수정하지 않은 공식 빌드를 그대로 넣으므로, 위 릴리스 페이지(소스 태그 포함) 링크와 라이선스 전문을 게임과 함께 둔다. 게임 자체는 Git을 별도 프로그램으로 실행할 뿐 링크하지 않는다.
- 출시 빌드에는 `runtime/node/LICENSE`, `runtime/git/LICENSE.txt`, 이 문서를 그대로 포함한다(M10 내보내기 단계).
- 버전을 올리면 `fetch.ps1`의 체크섬, `scripts/services/runtime.gd`의 `NODE_VERSION`·`GIT_VERSION`, 이 표를 함께 바꾼다.
