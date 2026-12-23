extends RefCounted
# A loopback-only control channel for a visible browser player. Media goes to the
# official iframe, never into the game cache. No filesystem or proxy endpoints.
const LIMIT=7200
const HOSTS=["youtube.com","www.youtube.com","m.youtube.com","music.youtube.com","youtu.be","www.youtu.be","www.youtube-nocookie.com"]
var server=TCPServer.new()
var clients=[]
var token=""
var origin=""
var video=""
var command=""
var seq=0
var state=-1
var position=0.
var duration=0.
var silence=0.
var status=""
var volume=.4
var done=false

static func valid(id):
	if id.length()!=11:return false
	for ch in id:
		if not "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-".contains(ch):return false
	return true

static func parse(link):
	var parts=link.split("/")
	if parts.size()<3 or not parts[2].to_lower() in HOSTS:return ""
	if parts.size()<4:return "invalid"
	var id=""
	var path=parts[3].split("#")[0].split("?")[0]
	if parts[2].to_lower().ends_with("youtu.be"):id=path
	elif path=="watch":
		for param in link.split("#")[0].get_slice("?",1).split("&"):
			if param.begins_with("v="):id=param.substr(2)
	elif path in ["shorts","live","embed"] and parts.size()>4:
		id=parts[4].split("#")[0].split("?")[0]
	return id if valid(id) else "invalid"

func send(action):
	command=action
	seq+=1

func start(id,launch=true):
	if not valid(id):return false
	if not server.is_listening():
		if server.listen(0,"127.0.0.1")!=OK:
			status="Không mở được trình phát nội bộ."
			return false
		origin="http://127.0.0.1:"+str(server.get_local_port())
		token="/"+Crypto.new().generate_random_bytes(18).hex_encode()+"/"
		if launch and OS.shell_open(origin+token)!=OK:
			stop()
			status="Không mở được trình duyệt."
			return false
	video=id
	position=0.
	duration=0.
	state=-1
	done=false
	send("load")
	silence=0.
	status="Kết nối YouTube… Nếu cần, bấm Phát trong trình duyệt."
	return true

func stop():
	for item in clients:item.peer.disconnect_from_host()
	clients.clear()
	server.stop()
	video=""
	done=false

func report(path):
	var p=path.split("/")
	if p.size()!=6:return
	if p[1]!=video or p[2].to_int()!=seq:return
	state=p[3].to_int()
	position=clampf(p[4].to_float(),0.,LIMIT)
	duration=clampf(p[5].to_float(),0.,LIMIT)
	silence=0.
	match state:
		-3:status="Lỗi YouTube. Kiểm tra kết nối hoặc trình chặn nội dung."
		-2:status="Bấm Phát trên trình duyệt để bắt đầu YouTube."
		-1,5:status="Đang kết nối YouTube…"
		0:done=true
		1:status="Đang phát YouTube   •   "+video+"   /   Stereo"
		2:status="Tạm dừng YouTube"
		3:status="Đang tải đệm YouTube…"
		_:status="YouTube lỗi %d. Kiểm tra quyền nhúng hoặc đăng nhập."%(state-1000 if state>=1000 else state)

func respond(request):
	var lines=request.split("\r\n")
	if not lines[0].begins_with("GET ") or not ("host: "+origin.substr(7)) in request.to_lower().split("\r\n"):return ""
	var route=lines[0].get_slice(" ",1)
	if not route.begins_with(token):return ""
	var path=route.substr(token.length())
	var body=""
	var mime="text/html"
	if path.is_empty():
		body=PAGE.replace("@CHANNEL@",token)
	elif path.begins_with("sync/"):
		report(path)
		mime="application/json"
		body=JSON.stringify([video,seq,command,roundi(100*volume)])
	else:return ""
	return "HTTP/1.1 200 OK\r\nContent-Type: "+mime+"; charset=utf-8\r\nContent-Length: "+str(body.to_utf8_buffer().size())+"\r\nCache-Control: no-store\r\nReferrer-Policy: strict-origin-when-cross-origin\r\nX-Frame-Options: DENY\r\nConnection: close\r\n\r\n"+body

func tick(dt):
	if video=="":return
	silence+=dt
	if silence>12.:status="Mất kết nối với trình duyệt. Nhấn Phát để mở lại."
	if server.is_connection_available() and clients.size()<8:
		clients.append({"peer":server.take_connection(),"data":"","ttl":2.})
	for i in range(clients.size()-1,-1,-1):
		var item=clients[i]
		var peer=item.peer
		peer.poll()
		item.ttl-=dt
		var n=peer.get_available_bytes()
		if n>0:item.data+=peer.get_utf8_string(mini(n,8192))
		if item.data.contains("\r\n\r\n"):
			var response=respond(item.data)
			if response!="":peer.put_data(response.to_utf8_buffer())
		elif item.ttl>0 and item.data.length()<8192 and peer.get_status()==StreamPeerTCP.STATUS_CONNECTED:continue
		peer.disconnect_from_host()
		clients.remove_at(i)

const PAGE="""<!doctype html><html lang="vi"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>AIM FORGE • YouTube</title><style>
body{margin:7vh auto;width:min(94vw,960px);background:#0b1017;color:#eaf3fb;font:16px system-ui}
h2{color:#47efd0;letter-spacing:.1em}iframe,#player{width:100%;aspect-ratio:16/9;height:auto;min-height:220px;border:0}
p{color:#a4b5c9;line-height:1.6}</style>
<h2>AIM FORGE &nbsp; / &nbsp; RADIO</h2><div id="player"></div>
<p id="note">Đang kết nối… Nếu trình duyệt chặn tự phát, hãy bấm Phát trên video.</p>
<p>Giữ trang này mở khi nghe. Giới hạn 120 phút mỗi bài. Điều khiển trong game bằng F7 và F8.</p>
<script>
let player,ready=false,id='none',seq=-1,state=-1,t=0,len=0,vol=-1,fail=0,started=false;
const note=document.getElementById('note');
function onYouTubeIframeAPIReady(){
 player=new YT.Player('player',{playerVars:{playsinline:1,origin:location.origin},events:{
 onReady:()=>{ready=true;seq=-1;note.textContent='Đã kết nối. Bấm Phát nếu video chưa chạy.'},
 onStateChange:e=>{state=e.data;if(state===1){started=true;note.textContent='Đang phát YouTube'}},
 onAutoplayBlocked:()=>{state=-2;note.textContent='Hãy bấm Phát trên video.'},
 onError:e=>{state=1000+e.data;note.textContent='YouTube lỗi '+e.data+'. Kiểm tra quyền nhúng video.'}
 }});
}
setTimeout(()=>{if(!ready){state=-3;note.textContent='Không kết nối được YouTube. Hãy kiểm tra mạng.'}},12000);
async function sync(){
 try{
  if(ready){t=player.getCurrentTime()||0;len=player.getDuration()||0;
    if(t>=7200 && started){player.pauseVideo();state=0;started=false;}}
  let r=await fetch('@CHANNEL@sync/'+[id,seq,state,t,len].join('/'),{cache:'no-store'});
  if(!r.ok)throw Error();
  let [next,n,action,v]=await r.json();fail=0;
  if(ready){
    if(id!==next || seq!==n){
      if(id!==next || action==='load'){state=-1;started=false;t=len=0;player.loadVideoById({videoId:next,endSeconds:7200});}
      else if(action==='pause')player.pauseVideo();
      else if(action==='play')player.playVideo();
      else if(action.startsWith('seek:'))player.seekTo(+action.slice(5),true);
    }id=next;seq=n;
    if(vol!==v){player.setVolume(v);vol=v;}
  }else if(state===-3){id=next;seq=n;}
 }catch(e){if(++fail>=6){if(ready)player.stopVideo();note.textContent='Đã ngắt kết nối với game. Có thể đóng trang.';return;}}
 setTimeout(sync,400);
}
sync();
</script><script src="https://www.youtube.com/iframe_api"></script></html>"""
