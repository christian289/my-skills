<#
.SYNOPSIS
  Read-only RDP / Tailscale login diagnostic for Windows.
  Makes NO changes. Safe to run anytime. Some sections (Security log)
  require an elevated shell; they will note when unavailable.

.NOTES
  Companion to the 'windows-rdp-login-troubleshooting' skill.
#>

$ErrorActionPreference = 'Continue'
function Section($t) { Write-Host "`n==== $t ====" -ForegroundColor Cyan }

Section "Current user / computer"
whoami
Write-Host "Admin (elevated this shell)? " -NoNewline
Write-Host ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

Section "Windows edition (must be Pro/Enterprise/Education to HOST RDP)"
(Get-CimInstance Win32_OperatingSystem).Caption

Section "RDP enabled?  fDenyTSConnections (0 = enabled)"
try { (Get-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Terminal Server' -Name fDenyTSConnections -EA Stop).fDenyTSConnections } catch { "n/a: $_" }

Section "NLA  UserAuthentication (1 = NLA required)"
try { (Get-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' -Name UserAuthentication -EA Stop).UserAuthentication } catch { "n/a: $_" }

Section "TermService"
Get-Service TermService | Select-Object Status, StartType | Format-Table -AutoSize

Section "Port 3389 listening? (expect 0.0.0.0 and ::)"
Get-NetTCPConnection -LocalPort 3389 -State Listen -EA SilentlyContinue | Select-Object LocalAddress, LocalPort, State | Format-Table -AutoSize

Section "Inbound firewall rules for port 3389 (LANGUAGE-INDEPENDENT)"
try {
  Get-NetFirewallPortFilter -EA Stop | Where-Object { $_.LocalPort -eq 3389 } |
    Get-NetFirewallRule -EA Stop | Where-Object { $_.Direction -eq 'Inbound' } |
    Select-Object DisplayName, Enabled, Profile, Action | Format-Table -AutoSize
} catch { "PortFilter needs elevation; falling back to rule scan: $($_.Exception.Message)" }

Section "Firewall profiles (which adapter is Public/Private matters)"
Get-NetFirewallProfile | Select-Object Name, Enabled, DefaultInboundAction | Format-Table -AutoSize
Get-NetConnectionProfile | Select-Object InterfaceAlias, NetworkCategory, IPv4Connectivity | Format-Table -AutoSize

Section "Microsoft-account 'Windows Hello sign-in ONLY' toggle"
Write-Host "DevicePasswordLessBuildVersion: 2 = ON (blocks password/RDP, needs reboot after turning OFF) | 0 = OFF (password allowed)"
try { (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\PasswordLess\Device' -Name DevicePasswordLessBuildVersion -EA Stop).DevicePasswordLessBuildVersion } catch { "key missing: $_" }

Section "Local users (note MicrosoftAccount vs Local)"
Get-LocalUser | Select-Object Name, Enabled, PrincipalSource | Format-Table -AutoSize

Section "Remote Desktop Users group members (admins are allowed even if empty)"
try { Get-LocalGroupMember -Group "Remote Desktop Users" -EA Stop } catch { "none / $_" }

Section "Account lockout policy (repeated failures can lock a correct password!)"
$na = (net accounts) 2>&1
$na | Select-String 'lockout|Lockout|threshold|duration|window|기간|잠금'

Section "Tailscale status (this node + client must be online)"
$ts = "C:\Program Files\Tailscale\tailscale.exe"
if (Test-Path $ts) { & $ts status; Write-Host "-- this node IPv4 --"; & $ts ip -4 } else { "tailscale.exe not at default path; check PATH or install" }

Section "RDP listener: connection-received events (261 = client reached this PC)"
try { Get-WinEvent -LogName 'Microsoft-Windows-TerminalServices-RemoteConnectionManager/Operational' -MaxEvents 8 -EA Stop |
        Select-Object TimeCreated, Id, @{n='Msg';e={($_.Message -split "`n")[0]}} | Format-Table -AutoSize -Wrap } catch { "log error: $_" }

Section "Session logon success (LocalSessionManager 21/25 = a session actually started)"
try { Get-WinEvent -LogName 'Microsoft-Windows-TerminalServices-LocalSessionManager/Operational' -MaxEvents 8 -EA Stop |
        Where-Object { $_.Id -in 21,22,23,24,25,39,40 } |
        Select-Object TimeCreated, Id, @{n='Msg';e={($_.Message -split "`n")[0]}} | Format-Table -AutoSize -Wrap } catch { "log error: $_" }

Section "RdpCoreTS: disconnect/transport reasons (error 64 / 0x80070040 = socket dropped)"
try { Get-WinEvent -LogName 'Microsoft-Windows-RemoteDesktopServices-RdpCoreTS/Operational' -MaxEvents 12 -EA Stop |
        Select-Object TimeCreated, Id, @{n='Msg';e={($_.Message -split "`n")[0]}} | Format-Table -AutoSize -Wrap } catch { "log error: $_" }

Section "Security log: credential validation (NEEDS ELEVATION)"
Write-Host "Codes: 0x0=ok 0xC000006A=bad password 0xC0000234=locked 0xC0000064=no user 0xC000006D=generic"
try {
  Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4776,4625,4740; StartTime=(Get-Date).AddHours(-2)} -EA Stop |
    Select-Object TimeCreated, Id, @{n='Detail';e={ ($_.Message -split "`n" |
      Select-String 'Error Code|오류 코드|Status|상태|Account Name|계정 이름|Logon Type|로그온 유형') -join ' | ' }} |
    Format-Table -AutoSize -Wrap
} catch { "Security log unreadable (run elevated): $($_.Exception.Message)" }

Write-Host "`n==== Done. Map results against the SKILL.md checklist (Branch A=connect, Branch B=credentials). ====" -ForegroundColor Green
