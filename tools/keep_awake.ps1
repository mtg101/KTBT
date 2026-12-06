# Keeps the PC from sleeping while it runs (tools/overnight.sh starts it, and stops it at the end):
# Windows' SetThreadExecutionState, held until this is stopped. -Display keeps the screen on too
# (the stills block: the picture's needed). Nothing's changed in the PC's power settings.
param([switch]$Display)

Add-Type -Namespace KtbtAwake -Name Power -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint flags);'
$continuous = [uint32]2147483648  # ES_CONTINUOUS
$system = [uint32]1  # ES_SYSTEM_REQUIRED
$screen = [uint32]2  # ES_DISPLAY_REQUIRED
$flags = $continuous -bor $system
if ($Display) { $flags = $flags -bor $screen }
[void][KtbtAwake.Power]::SetThreadExecutionState($flags)
while ($true) { Start-Sleep -Seconds 60 }
