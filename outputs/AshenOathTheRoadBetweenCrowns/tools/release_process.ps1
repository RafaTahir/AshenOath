# The Windows embedded interpreter ignores both PYTHONPATH and the script
# directory. Add the sibling tools just for this command, without editing ._pth.
function Get-AshenCompilerArguments([string]$Executable, [string[]]$Arguments) {
    if ($Executable -match '[/\\]3\.12\.10-embedded[/\\]python\.exe$' -and $Arguments[0] -like '*.py') {
        $Bootstrap = "import os,runpy,sys;sys.argv.pop(0);sys.path.insert(0,os.path.dirname(sys.argv[0]));runpy.run_path(sys.argv[0],run_name='__main__')"
        return @('-B','-X','utf8','-c',$Bootstrap) + $Arguments
    }
    return $Arguments
}

function Start-AshenCompilerProcess([hashtable]$Options, [string]$BuildRoot) {
    if ([System.Environment]::OSVersion.Platform -ne [System.PlatformID]::Win32NT) {
        return Start-Process @Options
    }
    $Options.WindowStyle = 'Hidden'
    # Isolate editor state, temporary files and Godot's user data from the
    # signed-in player's profile. Restore process variables even on launch failure.
    $Previous = @{}
    try {
        foreach ($Variable in @('APPDATA','LOCALAPPDATA','TEMP','TMP','DOTNET_CLI_HOME','PYTHONPYCACHEPREFIX')) {
            $Directory = Join-Path $BuildRoot ('compiler-profile/' + $Variable)
            New-Item -ItemType Directory -Force -Path $Directory | Out-Null
            $Previous[$Variable] = [Environment]::GetEnvironmentVariable($Variable, 'Process')
            [Environment]::SetEnvironmentVariable($Variable, $Directory, 'Process')
        }
        return Start-Process @Options
    } finally {
        foreach ($Variable in $Previous.Keys) {
            [Environment]::SetEnvironmentVariable($Variable, $Previous[$Variable], 'Process')
        }
    }
}
