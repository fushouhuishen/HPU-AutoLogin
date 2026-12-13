Option Explicit
Dim shell, fs, folder, path, exePath, command, result
Set shell = CreateObject("WScript.Shell")
Set fs = CreateObject("Scripting.FileSystemObject")
folder = fs.BuildPath(fs.GetParentFolderName(WScript.ScriptFullName), "Files")
path = fs.BuildPath(folder, "install.ps1")
exePath = shell.ExpandEnvironmentStrings("%SystemRoot%") & "\System32\WindowsPowerShell\v1.0\powershell.exe"
If Not fs.FileExists(path) Or Not fs.FileExists(fs.BuildPath(folder, "installer-ui.ps1")) Then
    MsgBox "Cannot find the installer files. Extract or copy all test files into the same folder.", 16, "HPU-AutoLogin"
    WScript.Quit 1
End If
command = Chr(34) & exePath & Chr(34) & _
          " -NoLogo -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File " & Chr(34) & path & Chr(34)
On Error Resume Next
shell.CurrentDirectory = shell.ExpandEnvironmentStrings("%LOCALAPPDATA%")
result = shell.Run(command, 0, False)
If Err.Number <> 0 Or result <> 0 Then
    MsgBox "HPU-AutoLogin could not start. Check whether Windows Script Host and Windows PowerShell are available.", 16, "HPU-AutoLogin"
    WScript.Quit 1
End If
