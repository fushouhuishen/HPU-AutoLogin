$ErrorActionPreference='Stop'

function Show-RemoveResult($Title,$Message,$Location,[int]$Seconds){
 if(Get-Command Show-HpuResult -CommandType Function -ErrorAction SilentlyContinue){
  try{
   Show-HpuResult -Title $Title -Message $Message -Location $Location -Seconds $Seconds
   return
  }catch{}
 }
 # Compatibility fallback for a missing helper, with the same timer semantics.
 $body=$Message
 if($Location){$body+=[Environment]::NewLine+[Environment]::NewLine+"安装位置：$Location"}
 $shell=New-Object -ComObject WScript.Shell
 [void]$shell.Popup($body,$Seconds,$Title,0x40)
}

function Get-PlainFileIfPresent([string]$Path){
 # -Force detects hidden or system files. Only a missing file is allowed.
 $item=Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue -ErrorVariable lookupError
 if(!$item){
  if($lookupError -and $lookupError[0].CategoryInfo.Category -ne 'ObjectNotFound'){throw $lookupError[0]}
  return
 }
 if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){
  throw "不是本工具可移除的普通文件：$Path"
 }
 return $item
}

$dir=''
try{
 $key='HKCU:\Software\HPU-AutoLogin'
 $default=Join-Path $env:LOCALAPPDATA 'HPU-Portal'
 $registered=$false
 $dir=$default
 if(Test-Path -LiteralPath $key){
  $record=Get-ItemProperty -LiteralPath $key
  if($record.PSObject.Properties['InstallDir']){
   $registered=$true
   if($record.InstallDir -isnot [string] -or [string]::IsNullOrWhiteSpace($record.InstallDir)){
    throw '安装记录无效，未删除任何文件。'
   }
   $dir=$record.InstallDir
  }
 }
 if($dir -notmatch '^[A-Za-z]:\\'){throw '安装位置不是本机绝对路径，未删除任何文件。'}
 $dir=[IO.Path]::GetFullPath($dir)
 $root=[IO.Path]::GetPathRoot($dir)
 if([IO.Path]::GetFileName($dir) -ne 'HPU-Portal' -or
    [IO.DriveInfo]::new($root).DriveType -ne [IO.DriveType]::Fixed){
  throw '安装位置异常，未删除任何文件。'
 }
 if(!(Test-Path -LiteralPath $dir -PathType Container)){
  if($registered){throw '登记的安装目录不存在，未删除任何文件。'}
  Show-RemoveResult '未找到安装' '没有找到 HPU-AutoLogin 的安装记录。' $dir 0
  return
 }
 if([IO.Path]::GetFullPath($PSScriptRoot) -ne $dir){
  throw '当前卸载脚本不在实际安装目录。请从下方目录打开「卸载软件」。'
 }
 for($p=$dir; $p; $p=[IO.Path]::GetDirectoryName($p)){
  if((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){
   throw '安装路径包含符号链接或目录联接，未删除任何文件。'
  }
 }

 $ui=Join-Path $dir 'installer-ui.ps1'
 if(Get-PlainFileIfPresent $ui){. $ui}
 $startupDir=[Environment]::GetFolderPath('Startup')
 if(!$startupDir){throw '找不到当前用户的启动目录，未删除任何文件。'}
 $startup=Join-Path $startupDir 'HPU-Portal.lnk'
 $hasStartup=[bool](Get-PlainFileIfPresent $startup)
 if($hasStartup){
  $link=(New-Object -ComObject WScript.Shell).CreateShortcut($startup)
  if($link.TargetPath -ne (Join-Path $dir 'node.exe') -or
     $link.Arguments -ne ('"'+$dir+'\portal.cjs"')){
   throw '启动快捷方式指向其他程序或安装位置，未删除任何文件。'
  }
 }
 # Resolve and validate every known artifact before deleting anything.
 $appNames=@('account.dat','status.txt','校园网登录.lnk','DisableStartup.cmd','portal.cjs','node.exe',
  'LICENSE','NODE-LICENSE.txt','README.md','卸载软件.cmd','卸载软件 (GUI).vbs','卸载软件.vbs','installer-ui.ps1','remove.ps1')
 $files=@(foreach($name in $appNames){
  Get-PlainFileIfPresent (Join-Path $dir $name)
 })
 if(!($files.Name -contains 'remove.ps1')){throw '安装目录内找不到卸载脚本，未删除任何文件。'}

 # Leave the working directory before attempting optional empty-directory cleanup.
 Set-Location -LiteralPath $env:LOCALAPPDATA
 [Environment]::CurrentDirectory=$env:LOCALAPPDATA
 foreach($item in $files | Where-Object {$_.Name -notin @('卸载软件.cmd','卸载软件 (GUI).vbs','卸载软件.vbs','installer-ui.ps1','remove.ps1')}){
  Remove-Item -LiteralPath $item.FullName -Force
 }
 if($hasStartup){Remove-Item -LiteralPath $startup -Force}
 foreach($item in $files | Where-Object {$_.Name -in @('卸载软件.cmd','卸载软件 (GUI).vbs','卸载软件.vbs','installer-ui.ps1','remove.ps1')}){
  Remove-Item -LiteralPath $item.FullName -Force
 }
 if($registered){Remove-ItemProperty -LiteralPath $key -Name InstallDir}

 $message='已移除本工具、凭据和启动项。专用 Edge 浏览数据和安装目录内的其他文件已保留。'
 if(-not (Get-ChildItem -LiteralPath $dir -Force | Select-Object -First 1)){
  try{[IO.Directory]::Delete($dir,$false)}catch{
   $message+=[Environment]::NewLine+'空的安装目录暂未移除，可以稍后手动删除。'
  }
 }
 Show-RemoveResult '卸载完成' $message $dir 5
}catch{
 Show-RemoveResult '卸载未完成' ("未能完成卸载。"+[Environment]::NewLine+$_.Exception.Message) $dir 0
}
