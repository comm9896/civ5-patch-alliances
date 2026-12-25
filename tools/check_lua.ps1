# Lua 5.1 syntax checker for Civ V mod files.
# Uses the game's own lua51_Win32.dll (32-bit), so this script must run
# under 32-bit PowerShell: C:\Windows\SysWOW64\WindowsPowerShell\v1.0\powershell.exe
param(
    [Parameter(Mandatory=$true)][string]$Files,
    [string]$LuaDll = "",
    [switch]$NoExit
)

$FileList = $Files -split ','
. (Join-Path $PSScriptRoot 'common_paths.ps1')
if (-not $LuaDll) { $LuaDll = $Civ5LuaDll }
if (-not (Test-Path -LiteralPath $LuaDll)) { throw "Lua DLL not found: $LuaDll" }
if ([IntPtr]::Size -ne 4) { throw "Run this script with 32-bit PowerShell (SysWOW64)." }

# DllImport resolves lua51_Win32.dll from the current directory, so run from the game root.
Push-Location -LiteralPath (Split-Path -Parent $LuaDll)

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class Lua51Check
{
    [DllImport("lua51_Win32.dll", CallingConvention = CallingConvention.Cdecl, CharSet = CharSet.Ansi)]
    public static extern IntPtr luaL_newstate();
    [DllImport("lua51_Win32.dll", CallingConvention = CallingConvention.Cdecl, CharSet = CharSet.Ansi)]
    public static extern int luaL_loadfile(IntPtr L, string filename);
    [DllImport("lua51_Win32.dll", CallingConvention = CallingConvention.Cdecl, CharSet = CharSet.Ansi)]
    public static extern IntPtr lua_tolstring(IntPtr L, int index, out UIntPtr len);
    [DllImport("lua51_Win32.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern void lua_close(IntPtr L);
}
'@ -ErrorAction Stop

$failed = 0
foreach ($f in $FileList) {
    if (-not (Test-Path -LiteralPath $f)) { Write-Output "MISSING $f"; $failed++; continue }
    $L = [Lua51Check]::luaL_newstate()
    try {
        $rc = [Lua51Check]::luaL_loadfile($L, $f)
        if ($rc -eq 0) {
            Write-Output "OK $f"
        } else {
            $len = [UIntPtr]::Zero
            $p = [Lua51Check]::lua_tolstring($L, -1, [ref]$len)
            $msg = if ($p -eq [IntPtr]::Zero) { "unknown syntax error" } else { [Runtime.InteropServices.Marshal]::PtrToStringAnsi($p) }
            Write-Output "FAIL $f : $msg"
            $failed++
        }
    } finally {
        [Lua51Check]::lua_close($L)
    }
}
Pop-Location
$global:LuaCheckFailed = ($failed -gt 0)
if ($global:LuaCheckFailed -and -not $NoExit) { exit 1 }
