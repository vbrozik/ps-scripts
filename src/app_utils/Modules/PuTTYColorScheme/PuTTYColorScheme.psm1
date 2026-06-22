# PuTTYColorScheme.psm1

# Usage:
# The file is a part of a PowerShell module. Install it by copying its whole directory
# to one of the paths listed in $env:PSModulePath, which is typically something like:
# C:\Users\<YourUserName>\Documents\WindowsPowerShell\Modules\
# Then import the module with:
# Import-Module PuTTYColorScheme
# or by restarting the PowerShell session and using the cmdlet directly.

<#
.SYNOPSIS
Applies a Windows Terminal theme JSON file to one or more PuTTY sessions.

.DESCRIPTION
Reads a Windows Terminal theme JSON file, converts its color values to PuTTY's registry format,
then writes the palette to the PuTTY session profiles stored under HKCU:\Software\SimonTatham\PuTTY\Sessions.

.PARAMETER JsonPath
Path to the Windows Terminal theme JSON file to load.

.PARAMETER TargetSession
Wildcard pattern used to select PuTTY session names. Defaults to all sessions.

.PARAMETER ListSessions
When specified, lists the available PuTTY session names and stops.

.EXAMPLE
Set-PuTTYColorScheme -ListSessions

.EXAMPLE
Set-PuTTYColorScheme -JsonPath .\themes\Dracula.json -TargetSession "*"

.EXAMPLE
Set-PuTTYColorScheme -JsonPath .\themes\Dracula.json -TargetSession "Default"
#>
function Set-PuTTYColorScheme {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $false)]
        [string]$JsonPath,

        [Parameter(Mandatory = $false)]
        [string]$TargetSession = "*", # Defaults to all sessions. Use a specific name to target one.

        [Parameter(Mandatory = $false)]
        [switch]$ListSessions
    )

    # 1. Helper function to convert Hex (#RRGGBB) to PuTTY Decimal RGB (R,G,B)
    function Convert-HexToPuTTYRgb ([string]$hex) {
        if ($hex -match '^#?([A-Fa-f0-9]{2})([A-Fa-f0-9]{2})([A-Fa-f0-9]{2})$') {
            $r = [Convert]::ToInt32($Matches[1], 16)
            $g = [Convert]::ToInt32($Matches[2], 16)
            $b = [Convert]::ToInt32($Matches[3], 16)
            return "$r,$g,$b"
        }
        return $null
    }

    # 2. Locate target registry sessions
    $baseRegistryPath = "HKCU:\Software\SimonTatham\PuTTY\Sessions"

    if (-not (Test-Path $baseRegistryPath)) {
        Write-Error "PuTTY registry hive path not found. Do you have PuTTY installed?"
        return
    }

    $sessions = Get-ChildItem -Path $baseRegistryPath | Where-Object {
        $_.PSChildName -like $TargetSession
    }

    if ($ListSessions) {
        $sessions | Select-Object -ExpandProperty PSChildName
        return
    }

    if (-not $JsonPath) {
        Write-Error "Specify -JsonPath when not using -ListSessions."
        return
    }

    # 3. Load and parse the JSON schema
    if (-not (Test-Path $JsonPath)) {
        Write-Error "JSON file not found at $JsonPath"
        return
    }

    function Convert-ThemeJsonToObject {
        param([Parameter(Mandatory = $true)][string]$Path)

        $rawJson = Get-Content -Raw -Path $Path
        $normalizedJson = $rawJson
        $normalizedJson = $normalizedJson -replace '(?m)^\s*//.*$', ''
        $normalizedJson = $normalizedJson -replace '(?ms)/\*.*?\*/', ''
        $normalizedJson = $normalizedJson -replace ',(?=\s*[}\]])', ''

        return $normalizedJson | ConvertFrom-Json
    }
    
    try {
        $theme = Convert-ThemeJsonToObject -Path $JsonPath
    } catch {
        Write-Error "Failed to parse JSON. Ensure it is well-formed."
        return
    }

    Write-Host "Loaded theme: $($theme.name)"

    # 3. Build the PuTTY registry property map
    $puttyPalette = @{
        "Colour0"  = Convert-HexToPuTTYRgb $theme.foreground    # PuTTY default Foreground
        "Colour1"  = Convert-HexToPuTTYRgb $theme.brightWhite   # PuTTY default Foreground Bold
        "Colour2"  = Convert-HexToPuTTYRgb $theme.background    # PuTTY default Background
        "Colour3"  = Convert-HexToPuTTYRgb $theme.background    # PuTTY default Background Bold
        "Colour4"  = Convert-HexToPuTTYRgb $theme.background    # Cursor Text
        "Colour5"  = Convert-HexToPuTTYRgb $theme.cursorColor   # Cursor Color
        # ANSI Normal Colors
        "Colour6"  = Convert-HexToPuTTYRgb $theme.black
        "Colour8"  = Convert-HexToPuTTYRgb $theme.red
        "Colour10"  = Convert-HexToPuTTYRgb $theme.green
        "Colour12"  = Convert-HexToPuTTYRgb $theme.yellow
        "Colour14" = Convert-HexToPuTTYRgb $theme.blue
        "Colour16" = Convert-HexToPuTTYRgb $theme.purple
        "Colour18" = Convert-HexToPuTTYRgb $theme.cyan
        "Colour20" = Convert-HexToPuTTYRgb $theme.white
        # ANSI Bright Colors
        "Colour7" = Convert-HexToPuTTYRgb $theme.brightBlack
        "Colour9" = Convert-HexToPuTTYRgb $theme.brightRed
        "Colour11" = Convert-HexToPuTTYRgb $theme.brightGreen
        "Colour13" = Convert-HexToPuTTYRgb $theme.brightYellow
        "Colour15" = Convert-HexToPuTTYRgb $theme.brightBlue
        "Colour17" = Convert-HexToPuTTYRgb $theme.brightPurple
        "Colour19" = Convert-HexToPuTTYRgb $theme.brightCyan
        "Colour21" = Convert-HexToPuTTYRgb $theme.brightWhite
    }

    # Remove any null entries just in case a property was missing in JSON
    $keysToRemove = $puttyPalette.Keys | Where-Object { $null -eq $puttyPalette[$_] }
    foreach ($key in $keysToRemove) { $puttyPalette.Remove($key) }

    if ($sessions.Count -eq 0) {
        Write-Warning "No matching PuTTY profiles found for criteria: '$TargetSession'"
        return
    }

    # 4. Apply properties loop
    foreach ($session in $sessions) {
        Write-Host "Applying color palette to session: $($session.PSChildName)..."
        
        foreach ($colorKey in $puttyPalette.Keys) {
            Set-ItemProperty -Path $session.PSPath -Name $colorKey -Value $puttyPalette[$colorKey] -Force
        }
    }
    
    Write-Host "Done! Successfully updated $($sessions.Count) session(s)."
}

Register-ArgumentCompleter -CommandName Set-PuTTYColorScheme -ParameterName TargetSession -ScriptBlock {
    param($commandName, $parameterName, $wordToComplete, $commandAst, $fakeBoundParameters)

    $baseRegistryPath = 'HKCU:\Software\SimonTatham\PuTTY\Sessions'
    if (-not (Test-Path $baseRegistryPath)) {
        return @()
    }

    Get-ChildItem -Path $baseRegistryPath |
        Where-Object { $_.PSChildName -like "*$wordToComplete*" } |
        ForEach-Object {
            [System.Management.Automation.CompletionResult]::new(
                $_.PSChildName,
                $_.PSChildName,
                'ParameterValue',
                $_.PSChildName
            )
        }
}

Register-ArgumentCompleter -CommandName Set-PuTTYColorScheme -ParameterName JsonPath -ScriptBlock {
    param($commandName, $parameterName, $wordToComplete, $commandAst, $fakeBoundParameters)

    $moduleDirectory = $PSScriptRoot
    $searchRoot = if ([string]::IsNullOrWhiteSpace($wordToComplete)) {
        $moduleDirectory
    }
    elseif ($wordToComplete -match '[\\/]') {
        Split-Path -Path $wordToComplete -Parent
    }
    else {
        $moduleDirectory
    }

    if (-not $searchRoot -or -not (Test-Path $searchRoot)) {
        return @()
    }

    Get-ChildItem -Path $searchRoot -Filter '*.json' -File -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -like "*$wordToComplete*" } |
        ForEach-Object {
            $completionText = if ($_.FullName -match '\s') {
                "'" + $_.FullName.Replace("'", "''") + "'"
            }
            else {
                $_.FullName
            }

            [System.Management.Automation.CompletionResult]::new(
                $completionText,
                $_.BaseName,
                'ParameterValue',
                $_.FullName
            )
        }
}

Export-ModuleMember -Function Set-PuTTYColorScheme
