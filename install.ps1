$ErrorActionPreference='Stop'
$dir=Join-Path $env:LOCALAPPDATA 'HPU-Portal'
if(!(Test-Path "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe")){throw '需要先安装 Microsoft Edge。'}
Write-Host '河南理工大学校园网自动登录 | 请只在可信校园网络使用 HTTP 认证。'
Write-Host '安装后每次登录 Windows 时运行。重新安装可更新账号。关闭窗口取消。'
do {$id=(Read-Host '学号').Trim()} until($id -match '^[0-9]+$')
do {$pass=Read-Host '密码（输入时隐藏）' -AsSecureString} until($pass.Length)
$json=ConvertTo-Json -InputObject @($id,([Net.NetworkCredential]::new('', $pass).Password)) -Compress
$encrypted=ConvertFrom-SecureString (ConvertTo-SecureString $json -AsPlainText -Force)
New-Item -ItemType Directory -Force -Path $dir | Out-Null
foreach($f in 'portal.cjs','node.exe','NODE-LICENSE.txt','LICENSE','卸载软件.cmd','remove.ps1','README.md'){
 Copy-Item -LiteralPath (Join-Path $PSScriptRoot $f) -Destination $dir -Force
}
Set-Content -LiteralPath "$dir\account.dat" -Value $encrypted -Encoding ASCII
$w=New-Object -ComObject WScript.Shell
$startup=[Environment]::GetFolderPath('Startup')
foreach($name in "$startup\HPU-Portal.lnk","$dir\校园网登录.lnk"){
 $l=$w.CreateShortcut($name)
 $l.TargetPath="$dir\node.exe"
 $l.Arguments='"'+$dir+'\portal.cjs"'
 $l.WorkingDirectory=$dir
 $l.WindowStyle=7
 $l.Save()
}
Write-Host "安装完成。卸载入口在 $dir"
Start-Process -WindowStyle Hidden -FilePath "$dir\node.exe" -ArgumentList 'portal.cjs' -WorkingDirectory $dir
