# herdr로 Claude 여러 개를 역할 분담시켜 쓰기

이 문서는 처음 PowerShell을 여는 사람도 따라 할 수 있도록 Claude Code 설치부터, herdr 한 화면에 Claude 에이전트를 역할별로 띄우는 것까지 순서대로 설명합니다.

최종 모습은 아래와 같습니다. 사용자는 manager 한 명에게만 말하고, manager가 나머지 에이전트에게 일을 나눠줍니다.


```
┌──────────────┬──────────────┐
│              │ reviewer     │
│ manager      │ (코드 리뷰)  │
│ (대화 창)    ├──────────────┤
│              │ writer       │
├──────────────┤ (코드 작성)  │
│ tester       ├──────────────┤
│ (빌드/실행)  │ debugger     │
│              │ (원인 분석)  │
└──────────────┴──────────────┘
```

## 0. 준비물

- Windows 10/11
- PowerShell (시작 메뉴에서 "PowerShell" 검색)
- Claude 계정 (Claude Pro/Max 구독 또는 API 키)
- 선택: [Git for Windows](https://git-scm.com/downloads/win). 설치하면 Claude Code가 Bash 도구를 쓸 수 있습니다. 없어도 동작합니다.

PowerShell 프롬프트는 `PS C:\Users\이름>` 처럼 `PS`로 시작합니다. `PS`가 없으면 CMD이므로 PowerShell을 다시 여세요.


## 1. Claude Code 설치

PowerShell에 아래 한 줄을 붙여넣고 Enter를 누릅니다. 관리자 권한은 필요 없습니다.

```powershell
irm https://claude.ai/install.ps1 | iex
```

설치가 끝나면 PowerShell을 닫았다가 다시 열고 확인합니다.

```powershell
claude --version
```

버전이 출력되면 성공입니다. WinGet을 쓰는 경우에는 `winget install Anthropic.ClaudeCode`로도 설치할 수 있습니다. 이 방식은 자동 업데이트가 되지 않으므로 가끔 `winget upgrade Anthropic.ClaudeCode`를 실행해야 합니다.

처음 한 번은 로그인이 필요합니다. 작업할 폴더에서 `claude`를 실행하면 브라우저가 열리고 로그인 안내가 나옵니다.


## 2. herdr 설치

herdr는 터미널 안에서 여러 창(pane)을 나누고, 그 안에서 돌아가는 AI 에이전트의 상태를 한눈에 보여주는 도구입니다. 창을 닫아도 안에서 돌던 에이전트는 계속 실행됩니다.

PowerShell에 아래 명령을 실행합니다.

```powershell
powershell -ExecutionPolicy Bypass -c "irm https://herdr.dev/install.ps1 | iex"
```

회사 보안 프로그램이 이 명령을 막으면 CMD에서 아래 명령을 대신 실행합니다.

```cmd
curl.exe -fsSLo install.cmd https://herdr.dev/install.cmd && install.cmd && del install.cmd
```

설치 후 PowerShell을 다시 열고 확인합니다.

```powershell
herdr --version
```

## 3. PowerShell에서 herdr 열고 Claude 실행

작업할 프로젝트 폴더로 이동해서 `herdr`를 실행합니다.

```powershell
cd <프로젝트 폴더>
herdr
```

처음 실행하면 안내 화면이 나오고, 끝나면 터미널 한 개가 있는 작업 화면이 열립니다. 이 화면이 manager 자리가 됩니다.


herdr 안의 첫 번째 창에서 Claude가 잘 실행되는지 확인합니다.

```powershell
claude
```

왼쪽 사이드바에 `claude` 에이전트가 나타나고 상태(working, idle 등)가 표시됩니다. 확인이 끝나면 `/exit`로 Claude를 종료해서 이 창을 다시 PowerShell 상태로 돌려놓습니다. 다음 장의 스크립트는 이 창이 PowerShell 프롬프트일 때 실행해야 합니다.


herdr 기본 조작은 마우스만으로 됩니다. 창을 클릭해서 이동하고, 경계선을 끌어서 크기를 바꾸고, 우클릭 메뉴로 창을 나눕니다. 키보드로 하고 싶으면 `Ctrl+B`를 누른 뒤 키 하나를 누릅니다. `Ctrl+B` 다음 `?`를 누르면 전체 단축키가 나옵니다. 분리해서 닫고 싶으면 `Ctrl+B` 다음 `q`입니다. 창을 닫아도 에이전트는 계속 돌고, 다시 `herdr`를 실행하면 돌아옵니다. 완전히 끝내려면 `herdr server stop`입니다.

## 4. 에이전트를 여러 개 띄워 역할 나누기

### 역할

| 이름 | 위치 | 하는 일 | 하지 않는 일 |
| --- | --- | --- | --- |
| manager | 왼쪽 크게 | 사용자와 대화, 작업 분해, 다른 에이전트에게 지시, 결과 취합 | 직접 코드 작성, 리뷰, 빌드, 테스트 |
| tester | 왼쪽 아래 작게 | 빌드, 실행, 테스트, 결과 보고 | 코드 수정 |
| reviewer | 오른쪽 위 | 코드 리뷰, 문제점을 심각도 순으로 보고 | 파일 수정 |
| writer | 오른쪽 아래 | 코드 작성과 수정 | 빌드, 실행 |
| debugger | writer 아래 | 크래시와 멈춤의 원인 분석 | 코드 수정, 빌드, 프로세스 강제 종료 |

작업 흐름은 이렇습니다. 사용자가 manager에게 요청하면, writer가 구현하고, reviewer가 리뷰하고, tester가 빌드와 테스트를 하고, 문제가 있으면 debugger가 원인을 찾고, manager가 결과를 사용자에게 보고합니다. writer가 코드를 쓰면 항상 reviewer 리뷰를 거치게 하는 것이 핵심 규칙입니다.

### 방법 A. 스크립트로 한 번에 만들기

먼저 이 저장소를 받습니다. 받는 위치는 어디든 상관없습니다.

```powershell
git clone https://github.com/chaehanbyul/herdr-claude-multi-agent
```

작업할 프로젝트 폴더에서 `herdr`를 실행하고, herdr 안의 첫 번째 창(PowerShell 프롬프트 상태)에서 스크립트를 실행합니다. 에이전트들은 이 창의 폴더(프로젝트 폴더)에서 시작합니다. herdr 밖의 일반 PowerShell에서는 동작하지 않습니다.

```powershell
<저장소를 받은 경로>\herdr-claude-multi-agent\tools\setup-agents.ps1
```

스크립트가 하는 일은 다음과 같습니다.

1. herdr 안에서 실행 중인지, `herdr`와 `claude`가 설치되어 있는지 확인합니다.
2. 창을 나눠서 tester, reviewer, writer, debugger 자리를 만들고 각 창에서 Claude를 실행합니다.
3. 각 Claude에게 역할 지시문을 전달합니다.
4. 이미 같은 이름의 에이전트가 있으면 건너뜁니다.
5. 마지막으로 현재 창에서 Claude를 manager 역할로 실행합니다. 이 창이 사용자와 대화하는 창입니다. Claude가 감지되면 별도의 숨김 PowerShell이 이 창의 에이전트 이름을 `manager`로 바꿔줍니다(최대 60초 대기). 이름이 안 붙으면 다른 에이전트가 `herdr agent prompt manager`로 보고할 수 없으니 `herdr agent rename <창 id> manager`를 직접 실행하세요.


### 방법 B. 직접 하나씩 만들기

스크립트 없이 원리를 이해하고 싶을 때 쓰는 방법입니다. 모두 herdr 안의 PowerShell에서 실행합니다.

```powershell
herdr pane split --current --direction right --no-focus
```

새 창의 id가 JSON으로 출력됩니다(`result.pane.pane_id`, 예: `w1:p3`). 그 창에서 에이전트를 시작합니다.

```powershell
herdr agent start reviewer --kind claude --pane w1:p3
```

역할 지시문을 보냅니다.

```powershell
herdr agent prompt reviewer "역할: 코드 리뷰어. 코드를 직접 수정하지 않고 findings만 심각도 순으로 보고한다."
```

나머지 에이전트도 같은 방식으로 만듭니다. 창 위치는 `herdr pane split <창 id> --direction down`으로 나누고, 크기는 `herdr pane resize --pane <창 id> --direction down --amount 0.5`로 조절합니다. `herdr agent list`로 현재 에이전트와 창 id를 확인할 수 있습니다.

### 다른 에이전트에게 일 시키기

manager가 다른 에이전트에게 지시할 때 쓰는 명령은 아래와 같습니다. 사용자는 이 명령을 직접 칠 필요 없이 manager에게 "tester한테 빌드 시켜"라고 말하면 됩니다.

```powershell
herdr agent prompt tester "빌드하고 결과만 보고해줘"
herdr agent get tester
herdr pane read w1:p7
```

에이전트 이름으로 지시하고, 상태는 `get`, 화면 내용은 `pane read`로 확인합니다.

## 5. 쓰는 방법

1. 사용자는 manager 창에만 요청을 씁니다. 예: "로그인 기능을 추가하고, 리뷰한 다음 빌드해서 테스트까지 해줘."
2. manager가 writer, tester 등에게 일을 나눠줍니다. 각 창에서 진행 상황이 보입니다.
3. 결과는 manager가 요약해서 보고합니다.
4. 다른 창에도 직접 말을 걸 수 있지만, 역할이 섞이지 않게 manager를 거치는 것을 권장합니다.

## 6. 있으면 편한 설정 (선택)

`tools/` 폴더에 템플릿이 들어 있습니다.

### 다크 테마와 Claude 오렌지 색

herdr 설정 파일은 `%APPDATA%\herdr\config.toml`입니다. `tools/config.toml`의 내용을 복사해 넣고 적용합니다.

```powershell
herdr config check
herdr server reload-config
```

### 컨텍스트 사용량 막대

입력창 아래 줄에 컨텍스트 사용량을 `ctx ████░░░░░░ 40%`로 보여줍니다. `tools/statusline_context.py`를 `%USERPROFILE%\.claude\`에 복사하고, `%USERPROFILE%\.claude\settings.json`에 아래를 추가합니다. Python이 PATH에 있어야 합니다.

```json
"statusLine": {
  "type": "command",
  "command": "python -I C:/Users/<사용자이름>/.claude/statusline_context.py"
}
```

`<사용자이름>`은 본인 Windows 사용자 이름으로 바꿉니다. 새로 시작하는 Claude 세션부터 적용됩니다.

모델명과 노력치(effort)도 막대 옆에 같이 보고 싶으면 Python 대신 `tools/statusline.ps1`을 씁니다. `██░░░░ 12%  Sonnet 5.5 medium`처럼 나옵니다. `%USERPROFILE%\.claude\`에 복사하고 `command`를 아래로 바꿉니다.

```json
"statusLine": {
  "type": "command",
  "command": "powershell -NoProfile -ExecutionPolicy Bypass -File \"C:/Users/<사용자이름>/.claude/statusline.ps1\"",
  "refreshInterval": 5
}
```

### 에이전트별 노력치

`tools/setup-agents.ps1`이 에이전트를 시작할 때 `--effort`를 지정합니다. 기본값은 tester만 `low`, 나머지는 `medium`입니다. tester는 빌드와 테스트 실행만 해서 깊은 추론이 필요 없습니다. reviewer, writer, debugger를 낮추면 재작업이 늘어 오히려 비용이 늘 수 있습니다. 바꾸려면 스크립트 위쪽 `$efforts`를 고칩니다.

실행 중인 세션에서 `/effort low`를 입력하면 그 모델의 기본값이 `settings.json`에 저장되어 이후 새 세션도 low로 시작합니다. 에이전트별로 다르게 쓰려면 `/effort` 대신 `--effort`를 쓰세요.

### 토큰 사용량 그래프 탭

에이전트별, 일별 비용을 그래프로 보여주는 탭입니다. herdr 안에서 새 탭을 만들고 실행합니다.

```powershell
herdr tab create --label usage
python -I tools\usage_graph.py
```

`npx`(Node.js)가 필요하고, [ccusage](https://github.com/ryoppippi/ccusage)가 `~/.claude` 로그를 읽어서 계산합니다. 30초마다 자동 갱신됩니다.


## 7. 규칙을 팀과 공유하기

이 구조에서 에이전트에게 주는 규칙은 두 군데에 있습니다.

- `setup-agents.ps1`의 역할 지시문: 에이전트를 만들 때 한 번 전달됩니다.
- 프로젝트 루트의 `CLAUDE.md`: Claude가 세션을 시작할 때마다 읽는 파일입니다. "writer가 끝나면 reviewer 리뷰를 거친다", "프로그램은 백그라운드로 실행한다" 같은 규칙을 여기에 적어두면 팀원이나 집 PC에서도 같은 규칙이 적용됩니다.

개인 PC에만 저장되는 Claude 메모리(`%USERPROFILE%\.claude\projects\...\memory`)에 쌓인 규칙은 git으로 공유되지 않으므로, 공유하고 싶은 규칙은 `CLAUDE.md`로 옮기세요.

## 8. 문제 해결

| 증상 | 원인과 해결 |
| --- | --- |
| `herdr`를 herdr 안에서 또 실행하면 막힘 | 의도된 동작입니다. herdr 안에서는 중첩 실행이 차단됩니다. |
| 화면이 흑백으로 나옴 | 환경변수 `NO_COLOR=1`이 걸려 있습니다. `Remove-Item Env:NO_COLOR`를 한 뒤 Claude를 다시 실행하세요. herdr 서버를 `NO_COLOR`가 설정된 셸에서 처음 띄우면 서버가 그 값을 이어받습니다. 이때는 `herdr server stop` 후 깨끗한 셸에서 다시 시작하세요. |
| `herdr agent start`가 실패함 | 대상 창이 셸 프롬프트 상태여야 합니다. 이미 다른 프로그램이 실행 중이면 안 됩니다. |
| Git Bash에서 `/effort` 같은 슬래시 명령을 보내면 `C:/Program Files/Git/effort`로 바뀜 | Git Bash가 슬래시로 시작하는 문자열을 경로로 바꿉니다. PowerShell에서 보내거나 `MSYS_NO_PATHCONV=1`을 붙이세요. |
| 에이전트 상태가 이상하게 보임 | `herdr agent list`, `herdr agent explain <이름> --json`으로 확인합니다. |
| 로그 확인 | `%APPDATA%\herdr\` 폴더와 `herdr status` |

## 참고 링크

- herdr 문서: https://herdr.dev/tui/docs/
- Claude Code 설치: https://code.claude.com/docs/en/setup
