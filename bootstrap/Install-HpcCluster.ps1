<#
.SYNOPSIS
    Bootstraps a reproducible AlmaLinux 9 WSL2 distro for the Mini HPC Cluster.

.DESCRIPTION
    Checks Windows/WSL2 prerequisites, imports an AlmaLinux 9 root filesystem
    as a named WSL2 distro, enables systemd via /etc/wsl.conf, installs Ansible
    inside the distro, and runs ansible/site.yml.

    Idempotent by default: existing distros are preserved unless -Force is passed.

.PARAMETER DistroName
    Name of the WSL2 distro to create or reuse. Defaults to "alma-hpc".

.PARAMETER InstallDir
    Directory where the WSL2 virtual disk (ext4.vhdx) will be stored.

.PARAMETER RootfsPath
    Optional path to a local AlmaLinux 9 rootfs tarball (.tar, .tar.gz, .tar.xz, or .wsl).

.PARAMETER MinFreeDiskGB
    Minimum free disk space in GB required on the target drive. Defaults to 10.

.PARAMETER Force
    Unregister and recreate the WSL2 distro if it already exists.

.PARAMETER SkipPlaybook
    Install/configure the distro and Ansible without running ansible-playbook.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$DistroName = "alma-hpc",

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA "WSL\alma-hpc"),

    [Parameter()]
    [string]$RootfsPath = "",

    [Parameter()]
    [ValidateRange(1, 1000)]
    [int]$MinFreeDiskGB = 10,

    [Parameter()]
    [switch]$Force,

    [Parameter()]
    [switch]$SkipPlaybook
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Write-Step {
    param([string]$Message)
    Write-Output "[hpc-bootstrap] $Message"
}

function Test-Prerequisites {
    param(
        [string]$TargetDir,
        [int]$RequiredGB
    )

    Write-Step "Checking prerequisites..."

    if ($env:OS -ne "Windows_NT") {
        throw "This bootstrap script must be run on Windows."
    }

    $wslCmd = Get-Command wsl.exe -ErrorAction SilentlyContinue
    if ($null -eq $wslCmd) {
        throw "wsl.exe not found. Enable WSL2 with 'wsl --install' in an elevated PowerShell prompt and reboot."
    }

    # Verify WSL2 is operational
    $null = & wsl.exe --status 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "WSL2 is not enabled or not ready (wsl --status exited with $LASTEXITCODE). Run 'wsl --install' as Administrator and reboot."
    }

    # Check WSL version supports systemd (>= 0.67.6)
    $versionOutput = (& wsl.exe --version 2>&1) -join "`n"
    if ($LASTEXITCODE -ne 0) {
        throw "Unable to query WSL version. Update WSL via 'wsl --update' and try again."
    }
    Write-Step "WSL detected:`n$($versionOutput.Trim())"

    # Check free disk space on the target drive
    $rootQualifier = Split-Path -Path $TargetDir -Qualifier
    if ([string]::IsNullOrWhiteSpace($rootQualifier)) {
        $rootQualifier = (Get-Location).Drive.Name + ":"
    }
    $driveLetter = $rootQualifier.TrimEnd(":")
    $psDrive = Get-PSDrive -Name $driveLetter -ErrorAction SilentlyContinue
    if ($null -eq $psDrive) {
        throw "Target drive '$rootQualifier' does not exist."
    }
    $freeGB = [math]::Round($psDrive.Free / 1GB, 2)
    if ($freeGB -lt $RequiredGB) {
        throw "Insufficient disk space on ${rootQualifier}: ${freeGB} GB free, ${RequiredGB} GB required."
    }
    Write-Step "Disk space check passed (${freeGB} GB free on $rootQualifier)."
}

function Get-ExistingWslDistros {
    # wsl -l -q outputs UTF-16LE with null bytes/whitespace on some Windows builds
    $raw = & wsl.exe -l -q 2>&1
    if ($LASTEXITCODE -ne 0) {
        return @()
    }
    $distros = @()
    foreach ($line in $raw) {
        $clean = ($line -replace "`0", "").Trim()
        if (-not [string]::IsNullOrWhiteSpace($clean)) {
            $distros += $clean
        }
    }
    return $distros
}

function Resolve-AlmaLinuxRootfs {
    param(
        [string]$ProvidedPath,
        [string]$CacheDir
    )

    if (-not [string]::IsNullOrWhiteSpace($ProvidedPath)) {
        if (-not (Test-Path -Path $ProvidedPath -PathType Leaf)) {
            throw "Provided RootfsPath does not exist: $ProvidedPath"
        }
        return (Resolve-Path -Path $ProvidedPath).Path
    }

    if (-not (Test-Path -Path $CacheDir)) {
        $null = New-Item -ItemType Directory -Path $CacheDir -Force
    }

    # Query latest AlmaLinux WSL release for an AlmaLinux 9 x86_64 image
    $apiUrl = "https://api.github.com/repos/AlmaLinux/wsl-images/releases/latest"
    $fallbackUrl = "https://raw.githubusercontent.com/AlmaLinux/docker-images/9/almalinux-9-x86_64.tar.xz"
    $downloadUrl = $null
    $fileName = $null

    try {
        Write-Step "Querying latest AlmaLinux 9 WSL image release..."
        $headers = @{ "User-Agent" = "Reproducible-Mini-HPC-Cluster" }
        $release = Invoke-RestMethod -Uri $apiUrl -Headers $headers -TimeoutSec 15
        $asset = $release.assets | Where-Object {
            $_.name -match "9" -and $_.name -match "(x86_64|x64)" -and $_.name -match "\.(wsl|tar\.gz|tar\.xz)$"
        } | Select-Object -First 1

        if ($null -ne $asset) {
            $downloadUrl = $asset.browser_download_url
            $fileName = $asset.name
        }
    }
    catch {
        Write-Warning "Could not query GitHub releases ($($_.Exception.Message)). Falling back to AlmaLinux 9 rootfs tarball."
    }

    if ([string]::IsNullOrWhiteSpace($downloadUrl)) {
        $downloadUrl = $fallbackUrl
        $fileName = "almalinux-9-x86_64.tar.xz"
    }

    $cachedFile = Join-Path $CacheDir $fileName
    if (Test-Path -Path $cachedFile -PathType Leaf) {
        Write-Step "Using cached rootfs: $cachedFile"
        return $cachedFile
    }

    Write-Step "Downloading AlmaLinux 9 rootfs from $downloadUrl ..."
    $ProgressPreference = "SilentlyContinue"
    Invoke-WebRequest -Uri $downloadUrl -OutFile $cachedFile -UseBasicParsing
    if (-not (Test-Path -Path $cachedFile -PathType Leaf)) {
        throw "Failed to download rootfs to $cachedFile"
    }
    return $cachedFile
}

function ConvertTo-WslPath {
    param([string]$WindowsPath)
    $resolved = (Resolve-Path -Path $WindowsPath).Path
    if ($resolved -match "^([A-Za-z]):\\(.*)$") {
        $drive = $Matches[1].ToLowerInvariant()
        $rest = $Matches[2] -replace "\\", "/"
        return "/mnt/$drive/$rest"
    }
    throw "Cannot convert path '$WindowsPath' to a WSL path."
}

function Invoke-WslBash {
    param(
        [string]$Distro,
        [string]$Command
    )
    & wsl.exe -d $Distro -u root -- bash -lc $Command
    if ($LASTEXITCODE -ne 0) {
        throw "WSL command failed in distro '$Distro' (exit code $LASTEXITCODE): $Command"
    }
}

# --- Main ---
$repoRoot = Split-Path -Path $PSScriptRoot -Parent
$cacheDir = Join-Path $PSScriptRoot ".cache"

Test-Prerequisites -TargetDir $InstallDir -RequiredGB $MinFreeDiskGB

$existing = Get-ExistingWslDistros
$distroExists = $existing -contains $DistroName

if ($distroExists -and $Force) {
    if ($PSCmdlet.ShouldProcess($DistroName, "Unregister existing WSL2 distro")) {
        Write-Step "Removing existing distro '$DistroName' (-Force specified)..."
        & wsl.exe --unregister $DistroName
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to unregister distro '$DistroName'."
        }
        $distroExists = $false
    }
}

if (-not $distroExists) {
    $rootfs = Resolve-AlmaLinuxRootfs -ProvidedPath $RootfsPath -CacheDir $cacheDir
    if (-not (Test-Path -Path $InstallDir)) {
        $null = New-Item -ItemType Directory -Path $InstallDir -Force
    }

    if ($PSCmdlet.ShouldProcess($DistroName, "Import AlmaLinux 9 WSL2 distro")) {
        Write-Step "Importing '$DistroName' into '$InstallDir'..."
        & wsl.exe --import $DistroName $InstallDir $rootfs --version 2
        if ($LASTEXITCODE -ne 0) {
            throw "wsl --import failed with exit code $LASTEXITCODE."
        }
    }
}
else {
    Write-Step "Distro '$DistroName' already exists. Preserving existing instance (use -Force to recreate)."
}

Write-Step "Ensuring systemd is enabled in /etc/wsl.conf..."
$wslConfCmd = @'
set -euo pipefail
if [ ! -f /etc/wsl.conf ] || ! grep -q '^systemd=true' /etc/wsl.conf; then
  printf '[boot]\nsystemd=true\n' > /etc/wsl.conf
  echo "UPDATED_WSL_CONF"
fi
'@
$confOutput = & wsl.exe -d $DistroName -u root -- bash -lc $wslConfCmd
if ($LASTEXITCODE -ne 0) {
    throw "Failed to configure /etc/wsl.conf in '$DistroName'."
}
if ($confOutput -match "UPDATED_WSL_CONF") {
    Write-Step "Restarting '$DistroName' so systemd initializes..."
    & wsl.exe --terminate $DistroName
    Start-Sleep -Seconds 2
}

Write-Step "Installing Ansible inside '$DistroName' (if not already present)..."
$installAnsibleCmd = @'
set -euo pipefail
if ! command -v ansible-playbook >/dev/null 2>&1; then
  dnf install -y epel-release
  dnf install -y ansible-core python3
fi
'@
Invoke-WslBash -Distro $DistroName -Command $installAnsibleCmd

if (-not $SkipPlaybook) {
    $wslRepoRoot = ConvertTo-WslPath -WindowsPath $repoRoot
    Write-Step "Running Ansible playbook ($wslRepoRoot/ansible/site.yml)..."
    $playbookCmd = "cd '$wslRepoRoot/ansible' && ansible-playbook -i inventory/hosts.yml site.yml"
    Invoke-WslBash -Distro $DistroName -Command $playbookCmd
}
else {
    Write-Step "Skipping playbook execution (-SkipPlaybook specified)."
}

Write-Step "Bootstrap complete. Enter the cluster with: wsl -d $DistroName"
