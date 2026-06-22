# Various PowerShell scripts

This repository contains various PowerShell scripts that I have created for different purposes.
Some of these scripts are for personal use, while others are meant to be shared
with the community.

## Modules

Modules can be installed from clone of this repository by copying the module directory to one
of the directories listed in the `$env:PSModulePath` environment variable. Typically, this
would be `C:\Program Files\WindowsPowerShell\Modules` for system-wide modules or `C:\Users\<YourUsername>\Documents\WindowsPowerShell\Modules` for user-specific modules.

### PuTTYColorScheme

`src\app_utils\Modules\PuTTYColorScheme`

This module contains function Set-PuTTYColorScheme which allows you to set the color scheme
of PuTTY terminal emulator from a color scheme JSON file in the format used by
the Windows Terminal.

Run `Get-Help Set-PuTTYColorScheme` for more information on how to use this function / cmdlet.
