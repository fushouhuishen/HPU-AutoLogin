$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'installer-ui.ps1')
$dir=$null
try{
if(!(Test-Path "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe")){throw '需要先安装 Microsoft Edge。'}
$programFiles=@('portal.cjs','node.exe','NODE-LICENSE.txt','LICENSE','卸载软件.vbs','remove.ps1','installer-ui.ps1','README.md')
foreach($f in $programFiles){
 $sourceName=if($f -eq '卸载软件.vbs'){'uninstall.vbs.txt'}else{$f}
 if(!(Test-Path -LiteralPath (Join-Path $PSScriptRoot $sourceName) -PathType Leaf)){
  throw "安装包不完整，缺少 $f。请完整解压发布安装包。"
 }
}

$key='HKCU:\Software\HPU-AutoLogin'
$defaultParent=$env:LOCALAPPDATA
$defaultDir=Join-Path $defaultParent 'HPU-Portal'
$dir=(Get-ItemProperty -LiteralPath $key -Name InstallDir -ErrorAction SilentlyContinue).InstallDir
if(!$dir -and (Test-Path -LiteralPath (Join-Path $defaultDir 'portal.cjs') -PathType Leaf)){
 $dir=$defaultDir
}

if($dir){
 $answer=[System.Windows.Forms.MessageBox]::Show(
  "已有安装：`n$dir`n`n选择「确定」更新原位置；如需换位置，请先卸载，再重新安装。",
  'HPU-AutoLogin', 'OKCancel', 'Information')
 if($answer -ne [System.Windows.Forms.DialogResult]::OK){return}
}
else{
 $picker=New-Object System.Windows.Forms.FolderBrowserDialog
 $picker.Description='选择安装位置。安装器将在所选文件夹中创建 HPU-Portal 子文件夹。'
 $picker.SelectedPath=$defaultParent
 $picker.ShowNewFolderButton=$true
 try{
  if($picker.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK){return}
  $dir=Join-Path $picker.SelectedPath 'HPU-Portal'
 }finally{$picker.Dispose()}
 if(Test-Path -LiteralPath $dir){throw '所选位置已有 HPU-Portal 文件夹。请选择其他位置，避免覆盖现有文件。'}
}

$dir=[IO.Path]::GetFullPath($dir)
if([IO.Path]::GetFileName($dir) -ne 'HPU-Portal'){throw '安装目录路径异常。'}
if($dir -eq [IO.Path]::GetFullPath($PSScriptRoot)){throw '请选择解压目录以外的安装位置。'}
$root=[IO.Path]::GetPathRoot($dir)
if([IO.DriveInfo]::new($root).DriveType -ne [IO.DriveType]::Fixed){
 throw '请选择本机固定磁盘上的文件夹。'
}
for($p=$dir; $p; $p=[IO.Path]::GetDirectoryName($p)){
 if((Test-Path -LiteralPath $p) -and ((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)){
  throw '安装路径不能经过符号链接或目录联接。'
 }
}
foreach($name in ($programFiles + 'account.dat' + '校园网登录.lnk')){
 $target=Join-Path $dir $name
 if(Test-Path -LiteralPath $target){
  $existing=Get-Item -LiteralPath $target -Force
  if($existing.PSIsContainer -or ($existing.Attributes -band [IO.FileAttributes]::ReparsePoint)){
   throw "目标文件路径异常：$name。安装已停止。"
  }
 }
}
$w=New-Object -ComObject WScript.Shell
$startup=[Environment]::GetFolderPath('Startup')
$startupLink=Join-Path $startup 'HPU-Portal.lnk'
if(Test-Path -LiteralPath $startupLink){
 $old=$w.CreateShortcut($startupLink)
 if($old.TargetPath -ne (Join-Path $dir 'node.exe') -or $old.Arguments -ne ('"'+$dir+'\portal.cjs"')){
  throw '启动目录中已有指向其他位置的 HPU-Portal 快捷方式，请先卸载旧版本。'
 }
}

$form=New-Object Windows.Forms.Form
try{
 $form.Text='HPU-AutoLogin 安装'
 $form.StartPosition='CenterScreen'
 $form.FormBorderStyle='FixedDialog'
 $form.MaximizeBox=$false
 $form.MinimizeBox=$false
 $form.AutoScaleMode='Dpi'
 $form.ClientSize=[Drawing.Size]::new(496,249)

 $warning=New-Object Windows.Forms.Label
 $warning.SetBounds(20,15,456,64)
 $warning.Text="校园网仅支持 HTTP，账密在认证时可能被窃听或篡改。"+[Environment]::NewLine+"请仅在可信校园网上使用。账密加密保存在本机。"
 $warning.ForeColor=[Drawing.Color]::DarkRed
 $form.Controls.Add($warning)

 $idLabel=New-Object Windows.Forms.Label
 $idLabel.Text='学号'
 $idLabel.SetBounds(20,88,82,23)
 $form.Controls.Add($idLabel)
 $idBox=New-Object Windows.Forms.TextBox
 $idBox.SetBounds(114,86,360,25)
 $idBox.TabIndex=0
 $form.Controls.Add($idBox)

 $passLabel=New-Object Windows.Forms.Label
 $passLabel.Text='密码'
 $passLabel.SetBounds(20,129,82,23)
 $form.Controls.Add($passLabel)
 $passBox=New-Object Windows.Forms.TextBox
 $passBox.SetBounds(114,127,315,25)
 $passBox.TabIndex=1
 $passBox.UseSystemPasswordChar=$true
 $form.Controls.Add($passBox)

 $eye=New-Object Windows.Forms.CheckBox
 $eye.Appearance=[Windows.Forms.Appearance]::Button
 $eye.AutoSize=$false
 $eye.SetBounds(435,125,39,29)
 $eye.TabIndex=2
 $eye.Checked=$false
 $eye.AccessibleName='显示密码'
 $eyeTip=New-Object Windows.Forms.ToolTip
 $eyeTip.SetToolTip($eye,'显示密码')
 $eye.Add_CheckedChanged({
  $passBox.UseSystemPasswordChar=-not $eye.Checked
  $eye.AccessibleName=if($eye.Checked){'隐藏密码'}else{'显示密码'}
  $eyeTip.SetToolTip($eye,$eye.AccessibleName)
  $eye.Invalidate()
 })
 $eye.Add_Paint({
  param($sender,$e)
  $g=$e.Graphics
  $oldSmoothing=$g.SmoothingMode
  try{
   $g.SmoothingMode=[Drawing.Drawing2D.SmoothingMode]::AntiAlias
   $x=[single]($sender.ClientSize.Width / 2)
   $y=[single]($sender.ClientSize.Height / 2)
   $pen=[Drawing.SystemPens]::ControlText
   $g.DrawBezier($pen,($x-8),$y,($x-4),($y-7),($x+4),($y-7),($x+8),$y)
   $g.DrawBezier($pen,($x-8),$y,($x-4),($y+7),($x+4),($y+7),($x+8),$y)
   $g.FillEllipse([Drawing.SystemBrushes]::ControlText,($x-2),($y-2),4,4)
   if($sender.Checked){$g.DrawLine($pen,($x-8),($y+6),($x+8),($y-6))}
  }finally{$g.SmoothingMode=$oldSmoothing}
 })
 $form.Controls.Add($eye)
 $form.Add_Deactivate({$eye.Checked=$false})

 $hint=New-Object Windows.Forms.Label
 $hint.SetBounds(114,161,360,23)
 $hint.ForeColor=[Drawing.Color]::DarkRed
 $form.Controls.Add($hint)

 $ok=New-Object Windows.Forms.Button
 $ok.Text='安装'
 $ok.SetBounds(296,201,82,30)
 $ok.TabIndex=3
 $ok.Add_Click({
  if($idBox.Text.Trim() -notmatch '^[0-9]+$'){
   $hint.Text='请输入数字学号。'
   $idBox.Focus() | Out-Null
   return
  }
  if(!$passBox.TextLength){
   $hint.Text='请输入密码。'
   $passBox.Focus() | Out-Null
   return
  }
  $form.DialogResult=[Windows.Forms.DialogResult]::OK
 })
 $form.Controls.Add($ok)
 $form.AcceptButton=$ok

 $cancel=New-Object Windows.Forms.Button
 $cancel.Text='取消'
 $cancel.SetBounds(391,201,82,30)
 $cancel.TabIndex=4
 $cancel.DialogResult=[Windows.Forms.DialogResult]::Cancel
 $form.Controls.Add($cancel)
 $form.CancelButton=$cancel

 if($form.ShowDialog() -ne [Windows.Forms.DialogResult]::OK){return}
 $id=$idBox.Text.Trim()
 $pass=ConvertTo-SecureString $passBox.Text -AsPlainText -Force
}finally{
 if($passBox){$passBox.Clear()}
 $form.Dispose()
 if($eyeTip){$eyeTip.Dispose()}
}

try{
 $json=ConvertTo-Json -InputObject @($id,([Net.NetworkCredential]::new('', $pass).Password)) -Compress
 $encrypted=ConvertFrom-SecureString (ConvertTo-SecureString $json -AsPlainText -Force)
}catch{
 throw '无法加密本机凭据，安装未继续。'
}finally{
 $pass.Dispose()
 Remove-Variable json,pass,id -ErrorAction SilentlyContinue
}
if(!(Test-Path -LiteralPath $dir)){
 # The saved credential and the program that reads it belong to the current user.
 [IO.Directory]::CreateDirectory($dir) | Out-Null
 try{
  $acl=Get-Acl -LiteralPath $dir
  $acl.SetAccessRuleProtection($true,$false)
  $user=[Security.Principal.WindowsIdentity]::GetCurrent().User
  foreach($sid in @($user,[Security.Principal.SecurityIdentifier]::new('S-1-5-18'),[Security.Principal.SecurityIdentifier]::new('S-1-5-32-544'))){
   $rule=[Security.AccessControl.FileSystemAccessRule]::new($sid,'FullControl','ContainerInherit,ObjectInherit','None','Allow')
   $acl.SetAccessRule($rule)
  }
  Set-Acl -LiteralPath $dir -AclObject $acl
 }catch{
  [IO.Directory]::Delete($dir)
  throw
 }
}
foreach($f in $programFiles){
 $sourceName=if($f -eq '卸载软件.vbs'){'uninstall.vbs.txt'}else{$f}
 Copy-Item -LiteralPath (Join-Path $PSScriptRoot $sourceName) -Destination (Join-Path $dir $f) -Force
}
Set-Content -LiteralPath "$dir\account.dat" -Value $encrypted -Encoding ASCII
New-Item -Path $key -Force | Out-Null
Set-ItemProperty -LiteralPath $key -Name InstallDir -Value $dir
foreach($name in $startupLink,(Join-Path $dir '校园网登录.lnk')){
 $l=$w.CreateShortcut($name)
 $l.TargetPath="$dir\node.exe"
 $l.Arguments='"'+$dir+'\portal.cjs"'
 $l.WorkingDirectory=$dir
 $l.WindowStyle=7
 $l.Save()
}
$message='安装成功。安装位置如下。需要卸载时，双击该目录里的「卸载软件.vbs」。'
try{
 $start=[Diagnostics.ProcessStartInfo]::new()
 $start.FileName=(Join-Path $dir 'node.exe')
 $start.Arguments='portal.cjs'
 $start.WorkingDirectory=$dir
 $start.UseShellExecute=$false
 $start.CreateNoWindow=$true
 $process=[Diagnostics.Process]::Start($start)
 $process.Dispose()
}catch{
 $message='安装成功，但未能立即启动。可以在安装目录手动打开「校园网登录」快捷方式。'
}
Show-HpuResult -Title 'HPU-AutoLogin 安装成功' -Message $message -Location $dir -Seconds 5
}catch{
 Show-HpuResult -Title 'HPU-AutoLogin 安装未完成' -Message $_.Exception.Message -Location $dir -Seconds 0
}
