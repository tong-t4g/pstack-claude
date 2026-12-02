#requires -Version 7.0
$ErrorActionPreference = 'Stop'

$skills = @(
    'create-verification-skill', 'maintain-verification-skill'
    'create-formal-verification-skill', 'maintain-formal-verification-skill'
    'statechart'
)

$installRoot = $env:CODEX_HOME
if ([string]::IsNullOrWhiteSpace($installRoot)) {
    $installRoot = Join-Path $HOME '.codex'
}
$destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath((Join-Path $installRoot 'skills'))
$separator = [IO.Path]::DirectorySeparatorChar
if ($destination -eq $PSScriptRoot -or
    $destination.StartsWith("$PSScriptRoot$separator", [StringComparison]::OrdinalIgnoreCase) -or
    (Test-Path -LiteralPath (Join-Path $destination $MyInvocation.MyCommand.Name))) {
    throw "安装目录与脚本源目录重叠：$destination"
}

foreach ($name in $skills) {
    if (!(Test-Path -LiteralPath (Join-Path $PSScriptRoot "$name/SKILL.md") -PathType Leaf)) {
        throw "源技能缺少 SKILL.md：$name"
    }
}

# 先备齐新副本，再逐个替换目录；复制失败时原技能仍可使用。
$stage = Join-Path $destination ('.pstack-' + [guid]::NewGuid())
$null = [IO.Directory]::CreateDirectory($stage)
try {
    $reference = 'poteto-mode/references/codex-tools.md'
    $stagedReference = Join-Path $stage 'codex-tools.md'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $reference) -Destination $stagedReference
    foreach ($name in $skills) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination $stage -Recurse -Force
    }
    $targetReference = Join-Path $destination $reference
    $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($targetReference))
    [IO.File]::Move($stagedReference, $targetReference, $true)
    foreach ($name in $skills) {
        $target = Join-Path $destination $name
        $backup = Join-Path $stage "old-$name"
        if (Test-Path -LiteralPath $target) {
            [IO.Directory]::Move($target, $backup)
        }
        try {
            [IO.Directory]::Move((Join-Path $stage $name), $target)
        } catch {
            if ([IO.Directory]::Exists($backup)) {
                [IO.Directory]::Move($backup, $target)
            }
            throw
        }
    }
} catch {
    throw "安装中断。临时副本和已替换的旧目录位于 $stage。错误：$_"
}
Remove-Item -LiteralPath $stage -Recurse -Force
Write-Output "已将 $($skills.Count) 个技能和 $reference 安装到 $destination"
