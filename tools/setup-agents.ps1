$ErrorActionPreference = 'Stop'

if ($env:HERDR_ENV -ne '1') {
    Write-Host 'herdr 안에서 실행하세요. herdr 실행 후 pane 안에서 이 스크립트를 실행합니다.'
    exit 1
}

if (-not (Get-Command herdr -ErrorAction SilentlyContinue)) {
    Write-Host 'herdr 가 PATH 에 없습니다. https://herdr.dev 에서 설치하세요.'
    exit 1
}

if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {
    Write-Host 'claude 가 PATH 에 없습니다. 설치: irm https://claude.ai/install.ps1 | iex  (또는 npm install -g @anthropic-ai/claude-code)'
    exit 1
}

$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$managerPane = $env:HERDR_PANE_ID

if ([string]::IsNullOrEmpty($managerPane)) {
    Write-Host 'HERDR_PANE_ID 를 찾을 수 없습니다. herdr pane 안에서 실행하세요.'
    exit 1
}

$common = "공통 규칙: 코드 주석 금지. 보고는 herdr agent prompt manager '...' 로 manager 에게 한다."

$efforts = @{ manager = 'medium'; tester = 'low'; reviewer = 'medium'; writer = 'medium'; debugger = 'medium' }

$prompts = [ordered]@{
    manager  = "역할: manager. 요청받은 작업을 분해해 writer, reviewer, tester, debugger 에게 herdr agent prompt <name> '...' 로 위임하고 결과만 취합해 보고한다. 직접 코드 작성, 리뷰, 빌드, 테스트는 하지 않는다. $common"
    tester   = "역할: tester. 빌드, 실행, 테스트만 한다. 프로그램은 백그라운드(최소화, 포커스를 뺏지 않게)로 실행한다. 코드 수정은 하지 않는다. 결과만 manager 에게 보고한다. $common"
    reviewer = "역할: reviewer. 코드 리뷰만 한다. 파일 수정은 하지 않는다. findings 를 심각도 순으로 manager 에게 보고한다. $common"
    writer   = "역할: writer. 코드 작성과 수정만 한다. 끝나면 reviewer 에게 리뷰를 요청한다. 빌드와 실행은 하지 않는다. $common"
    debugger = "역할: debugger. 크래시/멈춤 원인 분석만 한다(cdb, 덤프, 스택). 코드 수정, 빌드, 프로세스 강제 종료는 하지 않는다. 분석 결과를 manager 에게 보고한다. $common"
}

function Get-PaneId($json) {
    return ($json | ConvertFrom-Json).result.pane.pane_id
}

function Get-Agents {
    $parsed = (herdr agent list) | ConvertFrom-Json
    return @($parsed.result.agents)
}

function New-AgentPane($name, $parentPane, $direction, $ratio) {
    $existing = Get-Agents | Where-Object { $_.name -eq $name }
    if ($existing) {
        Write-Host "$name 이미 존재: 건너뜀"
        return $existing.pane_id
    }

    $json = herdr pane split --pane $parentPane --direction $direction --ratio $ratio --cwd $repoRoot --no-focus
    $paneId = Get-PaneId $json
    if (-not $paneId) { throw "$name pane 생성 실패: $json" }

    herdr agent start $name --kind claude --pane $paneId -- --effort $efforts[$name] | Out-Null
    herdr agent prompt $name $prompts[$name] | Out-Null
    Write-Host "$name 시작: $paneId"
    return $paneId
}

$testerPane = New-AgentPane 'tester' $managerPane 'down' 0.65
$reviewerPane = New-AgentPane 'reviewer' $managerPane 'right' 0.5
$writerPane = New-AgentPane 'writer' $reviewerPane 'down' 0.5
$debuggerPane = New-AgentPane 'debugger' $writerPane 'down' 0.5

$layout = ((herdr pane layout --pane $managerPane) | ConvertFrom-Json).result.layout
$managerRect = ($layout.panes | Where-Object { $_.pane_id -eq $managerPane }).rect
$testerRect = ($layout.panes | Where-Object { $_.pane_id -eq $testerPane }).rect

if ($managerRect -and $testerRect -and $managerRect.height -le $testerRect.height) {
    herdr pane resize --pane $managerPane --direction down --amount 0.5 | Out-Null
    $layout = ((herdr pane layout --pane $managerPane) | ConvertFrom-Json).result.layout
    $managerRect = ($layout.panes | Where-Object { $_.pane_id -eq $managerPane }).rect
    $testerRect = ($layout.panes | Where-Object { $_.pane_id -eq $testerPane }).rect
}

Write-Host "manager 높이 $($managerRect.height), tester 높이 $($testerRect.height)"

if (Get-Agents | Where-Object { $_.name -eq 'manager' }) {
    Write-Host 'manager 이미 존재: 시작 단계를 건너뜀'
    exit 0
}

$renameScript = "for (`$i = 0; `$i -lt 60; `$i++) { `$found = ((herdr agent list | ConvertFrom-Json).result.agents | Where-Object { `$_.pane_id -eq '$managerPane' }); if (`$found) { herdr agent rename '$managerPane' manager; break }; Start-Sleep -Seconds 1 }"
$encodedRename = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($renameScript))
Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-EncodedCommand', $encodedRename

Write-Host '현재 pane 에서 manager(claude)를 시작합니다.'
& claude --effort $efforts['manager'] $prompts['manager']
