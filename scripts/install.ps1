<#
.SYNOPSIS
    origin-mcp 一键安装脚本
.DESCRIPTION
    自动检测 Python 环境，安装 origin-mcp，配置 MCP 客户端，构建并安装 Origin Bridge App。
    PowerShell 7+ 或 Windows PowerShell 5.1 均可运行。
.PARAMETER MCPClient
    生成配置文件的 MCP 客户端类型: "claude" (Claude Desktop), "codex" (OpenCode/Codex), "all", 或 "none"
.PARAMETER SkipOriginApp
    跳过构建 Origin Bridge App 步骤
.PARAMETER PythonPath
    指定 Python 解释器路径（默认自动检测）
.PARAMETER CheckoutPath
    origin-mcp 源码目录（默认脚本所在目录的父目录）
.EXAMPLE
    .\install.ps1
    默认: 安装 core + 构建 App + Claude 配置
.EXAMPLE
    .\install.ps1 -MCPClient all
    安装并生成 Claude Desktop 和 Codex 配置
.EXAMPLE
    .\install.ps1 -MCPClient none -SkipOriginApp
    最小安装: 仅 pip install
#>

[CmdletBinding()]
param(
    [ValidateSet("claude", "codex", "all", "none")]
    [string]$MCPClient = "claude",

    [switch]$SkipOriginApp,

    [string]$PythonPath = "",

    [string]$CheckoutPath = ""
)

$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $CheckoutPath) { $CheckoutPath = Resolve-Path "$ScriptDir\.." }

Write-Host @"
================================================
  origin-mcp 一键安装脚本
  https://github.com/Ge-Shun/origin-mcp
================================================
"@ -ForegroundColor Cyan

# ── 1. 检测 Python ──────────────────────────────────────────────
Write-Host "`n[1/5] 检测 Python 环境..." -ForegroundColor Yellow

$PythonExe = $PythonPath
if (-not $PythonExe) {
    # 优先查找 python3 / python
    foreach ($candidate in @("python3", "python")) {
        try {
            $result = & (Get-Command $candidate -ErrorAction Stop).Source --version 2>&1
            $PythonExe = (Get-Command $candidate).Source
            break
        } catch { }
    }
}

if (-not $PythonExe) {
    Write-Host "  [ERROR] 未找到 Python。请安装 Python 3.10+ 并确保其在 PATH 中。" -ForegroundColor Red
    Write-Host "  下载地址: https://www.python.org/downloads/"
    exit 1
}

$pyVersion = & $PythonExe --version 2>&1
Write-Host "  Python: $pyVersion"
Write-Host "  路径:   $PythonExe"

# 检查 Python 版本
$versionLine = & $PythonExe -c "import sys; print(sys.version_info.major, sys.version_info.minor)"
$parts = $versionLine -split ' '
$major = [int]$parts[0]; $minor = [int]$parts[1]
if ($major -ne 3 -or $minor -lt 10) {
    Write-Host "  [WARNING] origin-mcp 需要 Python 3.10+，当前为 $major.$minor。" -ForegroundColor DarkYellow
    Write-Host "  请使用 Python 3.10+ 解释器重新运行: -PythonPath <path>"
    if ($major -ne 3 -or $minor -lt 10) {
        $continue = Read-Host "  是否继续? (y/N)"
        if ($continue -ne 'y' -and $continue -ne 'Y') { exit 1 }
    }
}

# ── 2. 检测 Origin ───────────────────────────────────────────────
Write-Host "`n[2/5] 检测 Origin 安装..." -ForegroundColor Yellow

$originFound = $false
$originPaths = @(
    "${env:ProgramFiles}\OriginLab\Origin2026\Origin2026.exe",
    "${env:ProgramFiles}\OriginLab\Origin2025\Origin2025.exe",
    "${env:ProgramFiles}\OriginLab\Origin2024\Origin2024.exe",
    "${env:ProgramFiles(x86)}\OriginLab\Origin2026\Origin2026.exe",
    "${env:ProgramFiles(x86)}\OriginLab\Origin2025\Origin2025.exe",
    "${env:ProgramFiles(x86)}\OriginLab\Origin2024\Origin2024.exe"
)

foreach ($op in $originPaths) {
    if (Test-Path $op) {
        Write-Host "  找到: $op" -ForegroundColor Green
        $originFound = $true
        break
    }
}

if (-not $originFound) {
    Write-Host "  [WARNING] 未在默认路径找到 Origin。" -ForegroundColor DarkYellow
    Write-Host "  请确保 Origin/OriginPro 2024+ 已正确安装。"
    $continue = Read-Host "  是否继续安装? (Y/n)"
    if ($continue -eq 'n' -or $continue -eq 'N') { exit 1 }
}

# ── 3. 安装 origin-mcp ───────────────────────────────────────────
Write-Host "`n[3/5] 安装 origin-mcp..." -ForegroundColor Yellow

$installArgs = @(
    "-m", "pip", "install", "-e", $CheckoutPath,
    "--quiet", "--disable-pip-version-check"
)
$installResult = & $PythonExe @installArgs 2>&1
if ($LASTEXITCODE -ne 0) {
    # 尝试从 PyPI 安装
    Write-Host "  本地安装失败 (可能是开发环境不支持)，尝试从 PyPI 安装..." -ForegroundColor DarkYellow
    $pypiResult = & $PythonExe -m pip install origin-mcp --quiet 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "  [ERROR] pip install 失败: $pypiResult" -ForegroundColor Red
        exit 1
    }
    Write-Host "  已从 PyPI 安装 origin-mcp。" -ForegroundColor Green
} else {
    Write-Host "  已安装 origin-mcp (开发模式)。" -ForegroundColor Green
}

# 验证安装
$verifyResult = & $PythonExe -c "import origin_mcp; print('origin-mcp', origin_mcp.__version__ if hasattr(origin_mcp, '__version__') else '(dev)')" 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-Host "  验证通过: $verifyResult" -ForegroundColor Green
} else {
    Write-Host "  [WARNING] 导入验证失败，但安装可能仍有效" -ForegroundColor DarkYellow
}

# ── 4. 构建 Origin Bridge App ────────────────────────────────────
if (-not $SkipOriginApp) {
    Write-Host "`n[4/5] 构建 Origin Bridge App..." -ForegroundColor Yellow

    $buildAppScript = Join-Path $CheckoutPath "scripts\build_origin_app.py"
    if (Test-Path $buildAppScript) {
        $buildResult = & $PythonExe $buildAppScript --force --install 2>&1
        if ($LASTEXITCODE -eq 0) {
            Write-Host "  Origin Bridge App 已构建并安装到 Origin Apps 目录。" -ForegroundColor Green
            Write-Host "  重启 Origin 后，在 Apps Gallery 中点击 'Origin MCP Bridge Start' 启动桥接。" -ForegroundColor Green
        } else {
            Write-Host "  [WARNING] App 构建可能失败（如果 Origin 未安装在标准路径）。" -ForegroundColor DarkYellow
            Write-Host "  你可以稍后手动构建: python scripts\build_origin_app.py --force --install"
            Write-Host "  或通过 Python Console 启动: 见 docs/origin-ui-buttons.md"
        }
    } else {
        Write-Host "  [WARNING] 未找到 build_origin_app.py，跳过 App 构建。" -ForegroundColor DarkYellow
    }
} else {
    Write-Host "`n[4/5] 跳过 Origin Bridge App 构建 (--SkipOriginApp)。" -ForegroundColor DarkGray
}

# ── 5. 生成 MCP 配置 ─────────────────────────────────────────────
Write-Host "`n[5/5] 生成 MCP 客户端配置..." -ForegroundColor Yellow

function Write-MCPConfig {
    param([string]$ClientName, [string]$ConfigPath, [string]$PythonCmd)

    if (-not $ConfigPath) { return $false }

    $configDir = Split-Path $ConfigPath -Parent
    if (-not (Test-Path $configDir)) {
        New-Item -ItemType Directory -Force -Path $configDir | Out-Null
    }

    $existing = @{}
    if (Test-Path $ConfigPath) {
        try {
            $content = Get-Content $ConfigPath -Raw -Encoding UTF8
            $existing = $content | ConvertFrom-Json -AsHashtable
        } catch {
            Write-Host "  [WARNING] 无法解析已有配置文件，将创建新文件。" -ForegroundColor DarkYellow
        }
    }

    if (-not $existing.ContainsKey("mcpServers")) {
        $existing["mcpServers"] = @{}
    }

    $existing["mcpServers"]["origin"] = @{
        command = $PythonCmd
        args    = @("-m", "origin_mcp")
    }

    # 保留已有配置的 JSON 格式
    $json = ConvertTo-Json -InputObject $existing -Depth 10
    # 修复 PowerShell 转换时的 Unicode 转义
    $json = $json -replace '\\u003c', '<' -replace '\\u003e', '>'
    $json | Set-Content $ConfigPath -Encoding UTF8

    Write-Host "  配置已写入: $ConfigPath" -ForegroundColor Green
    return $true
}

switch ($MCPClient) {
    "claude" {
        $claudeConfig = Join-Path $env:APPDATA "Claude\claude_desktop_config.json"
        Write-MCPConfig -ClientName "Claude Desktop" -ConfigPath $claudeConfig -PythonCmd $PythonExe
    }
    "codex" {
        $codexConfig = Join-Path $env:USERPROFILE ".codex\config.json"
        Write-MCPConfig -ClientName "Codex" -ConfigPath $codexConfig -PythonCmd $PythonExe
    }
    "all" {
        $claudeConfig = Join-Path $env:APPDATA "Claude\claude_desktop_config.json"
        $codexConfig = Join-Path $env:USERPROFILE ".codex\config.json"
        Write-MCPConfig -ClientName "Claude Desktop" -ConfigPath $claudeConfig -PythonCmd $PythonExe
        Write-MCPConfig -ClientName "Codex" -ConfigPath $codexConfig -PythonCmd $PythonExe
    }
    default { Write-Host "  跳过 MCP 客户端配置。" -ForegroundColor DarkGray }
}

# ── 安装完成 ────────────────────────────────────────────────────

$envVarsHint = @"
如果要使用完整工具集 (full profile)，设置环境变量:
  `$env:ORIGIN_MCP_TOOL_PROFILE = "full"

启用调试日志:
  `$env:ORIGIN_MCP_DEBUG = "1"
  `$env:ORIGIN_MCP_LOG_LEVEL = "DEBUG"
"@

Write-Host @"

================================================
  安装完成!
================================================

  下一步:
  1. 打开 Origin/OriginPro
  2. 点击 Apps Gallery 中的 "Origin MCP Bridge Start"
     (如果没有 App，可在 Origin Python Console 中手动运行:
      run -pyf "$CheckoutPath\addon.py")
  3. 重启你的 MCP 客户端 (Claude Desktop / Codex)
  4. 在 MCP 客户端中调用 origin_ping 测试连接

$envVarsHint
  详细文档: $CheckoutPath\docs\
================================================
"@ -ForegroundColor Cyan