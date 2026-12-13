const fs=require('fs'),path=require('path'),cp=require('child_process')
const sleep=ms=>new Promise(r=>setTimeout(r,ms))
const origin='http://10.53.1.3'
const gatewayId=''
function classify(rows,expected=gatewayId){
 if(!rows.length)return 'wait'
 if(rows.length!==1)return 'skip'
 const {wifi,name,ip,gw,mac}=rows[0]
 if(wifi && !name)return 'wait'
 if(wifi && name!=='HPU_WiFi')return 'skip'
 if(!ip||!gw||ip.startsWith('169.254.'))return 'wait'
 if(!ip.startsWith('10.'))return 'skip'
 if(!wifi){
 if(gw!=='10.46.0.1'||!ip.startsWith('10.46.'))return 'skip'
 if(expected&&(!mac||mac==='00-00-00-00-00-00'))return 'wait'
 if(expected&&mac!==expected)return 'skip'
 }
 return origin+'/gportal/web/login?wlanacname=HLG%2dSN&wlanuserip='+ip
}
function networkSnapshot(allowJoin=false,budget=9000){
 const script=String.raw`
 $ErrorActionPreference='Stop'
 [Console]::OutputEncoding=[Text.Encoding]::UTF8
 function Is-Wifi($adapter){return ([string]$adapter.PhysicalMediaType -match '802[.]11|Wireless')}
 function Is-Offline{
  if(@(Get-NetAdapter -Physical | Where-Object Status -eq Up).Count){return $false}
  if(@(Get-NetConnectionProfile).Count){return $false}
  if(@(Get-NetRoute -PolicyStore ActiveStore | Where-Object {$_.DestinationPrefix -in @('0.0.0.0/0','::/0') -and $_.State -ne 'Dead'}).Count){return $false}
  return $true
 }
 $rows=@(foreach($a in Get-NetAdapter -Physical | Where-Object Status -eq Up){
  $i=$a.ifIndex
  $p=Get-NetConnectionProfile -InterfaceIndex $i -ErrorAction SilentlyContinue | Select-Object -First 1
  $ip=Get-NetIPAddress -AddressFamily IPv4 -InterfaceIndex $i -ErrorAction SilentlyContinue | Where-Object AddressState -eq Preferred | Select-Object -First 1
  $gw=Get-NetRoute -InterfaceIndex $i -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1
  $mac=''
  if($gw){$mac=(Get-NetNeighbor -InterfaceIndex $i -IPAddress $gw.NextHop -ErrorAction SilentlyContinue | Select-Object -First 1).LinkLayerAddress}
  [pscustomobject]@{wifi=(Is-Wifi $a);name=$p.Name;ip=$ip.IPAddress;gw=$gw.NextHop;mac=$mac}
 })
 $failure=''
 $wifiState=''
 if(__ALLOW_JOIN__ -and !$rows.Count){
  if(!(Is-Offline)){$wifiState='other'}
  else{
   $wifi=@(Get-NetAdapter -Physical | Where-Object {(Is-Wifi $_) -and $_.Status -eq 'Disconnected'})
   if($wifi.Count -eq 1){
    $iface=[string]$wifi[0].Name
    $netsh=Join-Path $env:SystemRoot 'System32\netsh.exe'
    # Ask Windows to connect to the already-saved profile; it checks radio availability.
    # Avoid enumerating nearby networks and never create or modify a Wi-Fi profile.
    if(!(Is-Offline)){$wifiState='other'}
    else{
     $reply=& $netsh wlan connect 'name=HPU_WiFi' 'ssid=HPU_WiFi' "interface=$iface" 2>&1
     if($LASTEXITCODE -eq 0){$wifiState='requested'}else{
      $wifiState='connectFailed'
      $failure="netsh ($LASTEXITCODE) " + ($reply -join ' ')
     }
    }
   }else{$wifiState='noAdapter'}
  }
 }
 ConvertTo-Json -InputObject ([pscustomobject]@{rows=$rows;wifiState=$wifiState;failure=$failure}) -Compress`.replace('__ALLOW_JOIN__',allowJoin?'$true':'$false')
 try{
  const snapshot=JSON.parse(cp.execFileSync('powershell.exe',['-NoProfile','-NonInteractive','-Command',script],{windowsHide:true,timeout:Math.max(1,Math.min(9000,Math.floor(budget))),encoding:'utf8'}))
  return Array.isArray(snapshot.rows)?snapshot:null
 }catch{return null}
}
function network(){
 const snapshot=networkSnapshot()
 return snapshot?classify(snapshot.rows):'wait'
}
async function waitForPortal(probe=networkSnapshot,{clock=Date.now,pause=sleep,timeout=90000,poll=2000,retry=8000}={}){
 const deadline=clock()+timeout
 let nextAttempt=-Infinity,wifiState='',campusLinked=false,failure=''
 do{
  const snapshot=probe(false,deadline-clock())
  if(snapshot){
   campusLinked=snapshot.rows.some(row=>row.wifi&&row.name==='HPU_WiFi')
   const result=classify(snapshot.rows)
   if(result!=='wait')return {result,wifiState}
   if(!snapshot.rows.length&&clock()>=nextAttempt&&clock()<deadline){
    const attempt=probe(true,deadline-clock())
    nextAttempt=clock()+retry
    if(attempt){
     const current=classify(attempt.rows)
     if(attempt.wifiState==='other')return {result:'skip',wifiState:'other'}
     if(attempt.wifiState){
      wifiState=attempt.wifiState
      failure=attempt.failure||''
     }
     if(current!=='wait')return {result:current,wifiState}
    }else if(!wifiState)wifiState='probeUnavailable'
   }
  }
  const remaining=deadline-clock()
  if(remaining<=0)break
  await pause(Math.min(poll,remaining))
 }while(clock()<deadline)
 return {result:'wait',failure,wifiState:campusLinked?'linked':wifiState}
}
function check(data){
 if(location.origin!=='http://10.53.1.3')return 'unknown'
 const t=document.body?.innerText.replace(/\s/g,'')||''
 if(location.pathname==='/gportal/web/logout'&&t.includes('在线时长')&&t.includes('下线'))return 'online'
 if(location.pathname!=='/gportal/web/login')return 'unknown'
 if(t.includes('已在线')||t.includes('跳转到下线'))return 'waiting'
 if(document.readyState!=='complete')return 'unknown'
 const visible=e=>e.offsetWidth&&e.offsetHeight&&!e.disabled&&getComputedStyle(e).visibility==='visible'
 const inputs=[...document.querySelectorAll('input')].filter(visible)
 const u=inputs.find(e=>e.placeholder.includes('学号')),p=inputs.find(e=>e.type==='password')
 const b=[...document.querySelectorAll('button,input,a,div,span,label')].reverse().find(e=>visible(e)&&(e.innerText||e.value||'').replace(/\s/g,'')==='登录')
 if(!u||!p||!b||[u,p,b].some(e=>e.form&&new URL(e.form.action).origin!==location.origin))return 'unknown'
 if(!data)return 'ready'
 for(const [e,v] of [[u,data[0]],[p,data[1]]]){
 e.value=v
 for(const name of ['input','change'])e.dispatchEvent(new Event(name,{bubbles:true}))
 }
 b.click()
 return 'submitted'
}
async function main(){
 const {result:login,wifiState,failure}=await waitForPortal()
 if(login==='skip')return '已跳过：其他网络或多条物理连接'
 if(login==='wait')return ({
  linked:'已连上 HPU_WiFi，但没检测到可用 IPv4 和网关',
  requested:'已请求 Windows 连接 HPU_WiFi，但未检测到已连上',
  connectFailed:('HPU_WiFi 连接失败 '+failure).slice(0,320),
  probeUnavailable:'Windows 网络检查未完成，未能确认连接请求',
  noAdapter:'未找到可用的断开状态无线网卡，未主动连接'
 })[wifiState]||'未能确认校园网，已跳过认证'

 const dir=path.join(process.env.LOCALAPPDATA,'HPU-Portal-Edge','AutoLogin')
 const portFile=path.join(dir,'DevToolsActivePort')
 fs.mkdirSync(dir,{recursive:true})
 const stub=path.join(dir,'portal-start.html')
 fs.writeFileSync(stub,'<!doctype html><meta charset=utf-8><title>校园网认证</title>正在打开校园网…')
 const key=require('node:url').pathToFileURL(stub).href+'#hpu-'+require('node:crypto').randomUUID()
 const edge=cp.spawn(process.env['ProgramFiles(x86)']+'\\Microsoft\\Edge\\Application\\msedge.exe',['--user-data-dir='+dir,'--remote-debugging-port=0','--no-first-run','--no-default-browser-check','--disable-sync','--new-window',key],{detached:true,stdio:'ignore'})
 edge.unref()
 let ws
 for(let i=0;i<60&&!ws;i++){
 await sleep(300)
 try{
 const port=Number(fs.readFileSync(portFile,'utf8').split('\n')[0])
 const tabs=await (await fetch('http://127.0.0.1:'+port+'/json/list')).json()
 const tab=tabs.find(x=>x.type==='page' && x.url===key)
 if(tab)ws=new WebSocket(tab.webSocketDebuggerUrl)
 }catch{}
 }
 if(!ws)throw Error()
 await new Promise((ok,no)=>{ws.onopen=ok;ws.onerror=no})
 let id=0
 function call(method,params){return new Promise((ok,no)=>{
 const n=++id
 ws.onmessage=e=>{const m=JSON.parse(e.data);if(m.id===n)m.error?no():ok(m.result)}
 ws.send(JSON.stringify({id:n,method,params}))
 })}
 async function state(data=null){
 const r=await call('Runtime.evaluate',{expression:'('+check+')('+JSON.stringify(data)+')',returnByValue:true})
 return r.result.value
 }
 let locked=false,stable=0,submitted=false
 for(let i=0;i<180;i++){
 if(!locked&&i%30===0){
 if(i&&network()!==login)return '网络已改变，停止认证'
 await call('Page.navigate',{url:login})
 }
 await sleep(500)
 let s=await state().catch(()=>null)
 if(s==='online'){
 locked=true
 await sleep(800)
 if(await state().catch(()=>null)!=='online')continue
 const closed=new Promise(resolve=>ws.addEventListener('close',()=>resolve(true),{once:true}))
 call('Page.close',{}).catch(()=>{})
 return await Promise.race([closed,sleep(4000)])?'已在线，认证标签页已关闭':'已在线，请手动关闭认证页'
 }
 if(s==='waiting')locked=true
 stable=s==='ready'?stable+1:0
 if(!locked&&stable>=10){
 if(network()!==login)return '网络已改变，停止认证'
 const raw=cp.execFileSync('powershell.exe',['-NoProfile','-Command',"$s=Get-Content -LiteralPath ./account.dat | ConvertTo-SecureString; [Console]::Write([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes([Net.NetworkCredential]::new('', $s).Password)))"],{cwd:__dirname,windowsHide:true,encoding:'ascii'})
 const data=JSON.parse(Buffer.from(raw,'base64').toString())
 if(!Array.isArray(data)||data.length!==2||!data[0]||!data[1])throw Error()
 locked=true
 submitted=await state(data).catch(()=>null)==='submitted'
 }
 }
 return submitted?'已提交，未确认在线，请检查页面':'未确认在线，请检查校园网和页面'
}
if(require.main===module){
 const finish=s=>{fs.writeFileSync(path.join(__dirname,'status.txt'),new Date().toLocaleString()+' '+s);process.exit()}
 setTimeout(()=>finish('操作超时'),240000)
 main().then(finish,()=>finish('运行中断，请检查 Edge 或凭据'))
}
module.exports=check
module.exports.classify=classify
module.exports.waitForPortal=waitForPortal
module.exports.network=network


