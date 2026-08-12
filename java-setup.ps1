#requires -Version 7.0
<#
  Windows Java environment manager (scoop-based).
  Counterpart to java-setup.sh (macOS/WSL).
  Requires JDKs installed via scoop as temurin<version>-jdk.
#>
param(
    [Parameter(Position = 0)] [string] $Command = 'help',
    [Parameter(Position = 1)] [string] $Version
)

$ErrorActionPreference = 'Stop'

function Get-ScoopJdks {
    <# Returns installed temurin JDKs with their current-junction path and default flag. #>
    $appsDir = Join-Path $env:USERPROFILE 'scoop\apps'
    if (-not (Test-Path $appsDir)) { return @() }
    Get-ChildItem $appsDir -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        if ($_.Name -match '^temurin(\d+)-jdk$') {
            $current = Join-Path $_.FullName 'current'
            [pscustomobject]@{
                Version   = [int] $Matches[1]
                Package   = $_.Name
                Path      = $current
                IsDefault = ($null -ne $env:JAVA_HOME -and $env:JAVA_HOME -eq $current)
            }
        }
    } | Sort-Object Version
}

function Write-Section($msg) { Write-Host "`n$msg" -ForegroundColor Yellow }
function Write-Ok($msg)      { Write-Host $msg -ForegroundColor Green }
function Write-Err($msg)     { Write-Host $msg -ForegroundColor Red }

function Show-List {
    Write-Section 'Installed Java versions (scoop):'
    $jdks = Get-ScoopJdks
    if (-not $jdks) {
        Write-Err 'No temurin*-jdk packages found under scoop\apps.'
        return
    }
    $jdks | Format-Table Version, Package, IsDefault, Path -AutoSize
}

function Show-Current {
    Write-Section 'Current Java configuration:'
    Write-Host ("JAVA_HOME       : {0}" -f ($env:JAVA_HOME ?? '<not set>'))
    Write-Host ("GRADLE_USER_HOME: {0}" -f ($env:GRADLE_USER_HOME ?? '<default ~/.gradle>'))
    $java = Get-Command java -ErrorAction SilentlyContinue
    if ($java) {
        Write-Section 'Java version:'
        & $java.Source -version
    }
    else {
        Write-Err 'java command not found on PATH.'
    }
}

function Set-JavaVersion {
    param([string] $Version)
    if (-not $Version) {
        Write-Err 'Error: please specify a Java version (e.g., 21, 17, 11).'
        Show-Help
        exit 1
    }
    if (-not (Get-Command scoop -ErrorAction SilentlyContinue)) {
        Write-Err 'Error: scoop is not available on PATH. Install scoop first: https://scoop.sh'
        exit 1
    }
    $target = Get-ScoopJdks | Where-Object Version -eq ([int] $Version) | Select-Object -First 1
    if (-not $target) {
        Write-Err "Error: Java $Version not found."
        Show-List
        Write-Host "Install it with:  scoop install temurin$Version-jdk"
        exit 1
    }

    Write-Ok "Switching default JDK to Java $Version (scoop reset $($target.Package)) ..."
    scoop reset $target.Package | Out-Null

    # Reflect the change in the current session.
    $env:JAVA_HOME = $target.Path
    if ($env:PATH -notlike "$($target.Path)\bin*") {
        $env:PATH = "$($target.Path)\bin;$env:PATH"
    }

    Write-Ok "Default JDK updated for new shells."
    Show-Current
    Write-Host ''
    Write-Host 'Note: open a new terminal (or restart your editor) so other processes pick up the change.' -ForegroundColor Cyan
}

function Fix-ForProject {
    Write-Section 'Fixing Java environment for eshop-api-java-demo ...'
    Write-Host 'This project requires Java 21 (build.gradle toolchain).'
    if (-not (Get-ScoopJdks | Where-Object Version -eq 21)) {
        Write-Err 'Error: Java 21 is not installed.'
        Write-Host "Install it with:  scoop install temurin21-jdk"
        exit 1
    }
    Set-JavaVersion -Version 21
    Write-Host ''
    Write-Host 'Gradle note: settings.gradle uses the foojay toolchain resolver,' -ForegroundColor Cyan
    Write-Host 'so VS Code / Gradle will auto-provision a Java 21 toolchain on first import.' -ForegroundColor Cyan
    Write-Host 'If the Gradle daemon still runs on Java 8, restart VS Code after the reset.' -ForegroundColor Cyan
}

function Show-Help {
    Write-Host "Usage: .\java-setup.ps1 {list|current|set <version>|fix|help}"
    Write-Host ''
    Write-Host 'Commands:'
    Write-Host '  list            List installed Java versions (scoop)'
    Write-Host '  current         Show current Java version and JAVA_HOME'
    Write-Host '  set <version>   Switch default JDK (e.g., .\java-setup.ps1 set 21)'
    Write-Host '  fix             Configure Java 21 for this project'
    Write-Host '  help            Show this help'
    Write-Host ''
    Write-Host 'Examples:'
    Write-Host '  .\java-setup.ps1 list'
    Write-Host '  .\java-setup.ps1 current'
    Write-Host '  .\java-setup.ps1 set 21'
    Write-Host '  .\java-setup.ps1 fix'
}

switch ($Command) {
    'list'    { Show-List }
    'current' { Show-Current }
    'set'     { Set-JavaVersion -Version $Version }
    'fix'     { Fix-ForProject }
    'help'    { Show-Help }
    default   { Write-Err "Unknown command: $Command"; Show-Help; exit 1 }
}

exit 0
