$ErrorActionPreference='Stop'
$dir=$PSScriptRoot
$installed=Join-Path $env:LOCALAPPDATA 'HPU-Portal'
if($dir -ne $installed -and !(Test-Path -LiteralPath "$dir\account.dat")){
 if(!(Test-Path -LiteralPath "$installed\remove.ps1")){Write-Host '未找到安装记录。';return}
 $dir=$installed
}
Write-Host "卸载目录 $dir"
Write-Host '将删除本工具的启动项、凭据、程序和专用 Edge 浏览数据。请先关闭校园网专用 Edge 窗口。'
if((Read-Host '输入 Y 确认卸载，其他键取消') -ne 'Y'){return}
$startup=Join-Path ([Environment]::GetFolderPath('Startup')) 'HPU-Portal.lnk'
$profileDir=Join-Path $env:LOCALAPPDATA 'HPU-Portal-Edge'
$owned=$true
if(Test-Path -LiteralPath $startup){
 $link=(New-Object -ComObject WScript.Shell).CreateShortcut($startup)
 $owned=$link.TargetPath -eq "$dir\node.exe" -and $link.Arguments -eq ('"'+$dir+'\portal.cjs"')
 if($owned){Remove-Item -LiteralPath $startup}
}
foreach($f in 'account.dat','status.txt','校园网登录.lnk','DisableStartup.cmd','portal.cjs','node.exe'){
 $p=Join-Path $dir $f
 if(Test-Path -LiteralPath $p){Remove-Item -LiteralPath $p -Force}
}
if($owned -and (Test-Path -LiteralPath $profileDir)){
 $item=Get-Item -LiteralPath $profileDir -Force
 if($item.FullName -ne $profileDir -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw '专用目录路径异常，已停止。'}
 Remove-Item -LiteralPath $profileDir -Recurse -Force
}
if($dir -eq $installed){
 foreach($f in 'LICENSE','NODE-LICENSE.txt','README.md'){
 $p=Join-Path $dir $f
 if(Test-Path -LiteralPath $p){Remove-Item -LiteralPath $p}
 }
}
Remove-Item -LiteralPath "$dir\卸载软件.cmd","$dir\remove.ps1"
Write-Host '卸载完成。若目录已空，可以手动删除空文件夹。'
