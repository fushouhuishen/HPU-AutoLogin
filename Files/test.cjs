const check=require('./portal.cjs'),assert=require('assert')
global.location=new URL('http://10.53.1.3/gportal/web/login')
global.getComputedStyle=()=>({visibility:'visible'})
let count=0
const el={placeholder:'',offsetWidth:1,offsetHeight:1,dispatchEvent(){}}
const u={...el,placeholder:'请使用学号登录'},p={...el,type:'password'},b={...el,innerText:'登 录',click(){count++}}
global.document={readyState:'complete',body:{innerText:'设备已在线，页面稍后跳转到下线页面'},querySelectorAll:q=>q==='input'?[u,p]:[u,p,b]}
const data=['test','dummy']
assert.equal(check(data),'waiting')
location.pathname='/gportal/web/logout'
document.body.innerText='页面加载失败'
assert.equal(check(),'unknown')
document.body.innerText='在线时长 00:00:15 下线'
assert.equal(check(data),'online')
location.pathname='/gportal/web/login'
document.body.innerText=''
assert.equal(check(),'ready')
assert.equal(count,0)
assert.equal(check(data),'submitted')
assert.equal(p.value,'dummy')
location.hostname='example.org'
assert.equal(check(data),'unknown')
assert.equal(count,1)
console.log('PASS')


const {classify}=check
const wired={ip:'10.46.1.20',gw:'10.46.0.1',mac:'test'}
const wifi={wifi:true,name:'HPU_WiFi',ip:'10.23.2.3',gw:'10.23.2.1'}
assert.equal(classify([]),'wait')
assert.equal(classify([wired,wifi]),'skip')
assert.equal(classify([wired],'other'),'skip')
assert.equal(classify([{...wired,gw:'10.46.0.2'}]),'skip')
assert.equal(classify([{...wifi,name:'home'}]),'skip')
assert.equal(classify([{...wired,ip:'192.168.1.1'}]),'skip')
assert(classify([wired],'test').endsWith(wired.ip))
assert(classify([wifi]).endsWith(wifi.ip))
console.log('Network PASS')
