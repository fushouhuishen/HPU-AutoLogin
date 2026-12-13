Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

function Show-HpuResult {
 param(
  [Parameter(Mandatory=$true)][string]$Title,
  [Parameter(Mandatory=$true)][string]$Message,
  [string]$Location,
  [ValidateRange(0,60)][int]$Seconds=0
 )
 $form=New-Object Windows.Forms.Form
 $timer=$null
 try{
  $form.Text=$Title
  $form.StartPosition='CenterScreen'
  $form.FormBorderStyle='FixedDialog'
  $form.MaximizeBox=$false
  $form.MinimizeBox=$false
  $form.AutoScaleMode='Dpi'
  $form.ClientSize=[Drawing.Size]::new(510,220)
  $form.TopMost=$true

  $messageBox=New-Object Windows.Forms.TextBox
  $messageBox.SetBounds(20,16,470,82)
  $messageBox.Multiline=$true
  $messageBox.ReadOnly=$true
  $messageBox.ScrollBars='Vertical'
  $messageBox.BorderStyle='None'
  $messageBox.BackColor=[Drawing.SystemColors]::Control
  $messageBox.TabStop=$false
  $messageBox.Text=$Message
  $form.Controls.Add($messageBox)
  if($Location){
   $locationBox=New-Object Windows.Forms.TextBox
   $locationBox.SetBounds(20,102,470,55)
   $locationBox.Multiline=$true
   $locationBox.ReadOnly=$true
   $locationBox.WordWrap=$true
   $locationBox.ScrollBars='Vertical'
   $locationBox.Text=$Location
   $form.Controls.Add($locationBox)
  }

  $hint=New-Object Windows.Forms.Label
  $hint.SetBounds(20,172,365,25)
  $form.Controls.Add($hint)
  $close=New-Object Windows.Forms.Button
  $close.Text='关闭'
  $close.SetBounds(397,167,93,32)
  $close.DialogResult=[Windows.Forms.DialogResult]::OK
  $form.Controls.Add($close)
  $form.AcceptButton=$close
  $form.CancelButton=$close
  $form.ActiveControl=$close
  if($Seconds -gt 0){
   $hint.Text="将在 $Seconds 秒后自动关闭。"
   $timer=New-Object Windows.Forms.Timer
   $timer.Interval=200
   $watch=[Diagnostics.Stopwatch]::new()
   $timer.Add_Tick({
    $remaining=[Math]::Ceiling($Seconds-$watch.Elapsed.TotalSeconds)
    if($remaining -le 0){
     $timer.Stop()
     $form.Close()
    }else{
     $hint.Text="将在 $remaining 秒后自动关闭。"
    }
   })
   $form.Add_Shown({$watch.Start();$timer.Start()})
  }
  [void]$form.ShowDialog()
 }finally{
  if($timer){$timer.Stop();$timer.Dispose()}
  $form.Dispose()
 }
}
