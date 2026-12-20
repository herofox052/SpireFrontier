extends RefCounted

# Use only authenticated roster entries for the count. Pending invitations are
# shown separately so a Steam chat notification cannot look like membership.
var v
var net:
	get:return v.net
func _init(view):v=view

func status_of(m):
	if m.get("stale",false) or (net.guest and m.slot==0 and net.peers.get(0,{}).get("stale",false)):return "连接不稳"
	if net.running:
		if not m.get("arrived",true):return "同步地图中"
		return {"battle":"战斗中","assist":"增援中","loot":"搜刮中","camp":"已回营","report":"结算中","event":"事件中","map":"探索中","rescue":"交谈中"}.get(m.stage,"探索中")
	if m.slot==0:return "队长"
	if m.slot==net.me and net.preparing:return "确认中"
	return "已准备" if m.prepared else "未准备"

func player_name(m):
	var who=m.name
	if m.slot==net.me:
		if net.account!="":who=net.account
		who+="（你）"
	return str(m.slot+1)+"P   "+who

func account_line():
	return "Steam 在线   ·   "+net.account if net.online else "Steam 未连接"

func pending_text(c):
	if c.connected:return "正在校验版本"
	return "正在连接" if net.guest or c.connecting else "待入队"

func ribbon():
	var active=net.hosting or net.guest
	if not active and not net.failure and not v.embedded and not net.online:return
	var count=net.roster.size() if net.live else 0
	var waiting=net.peers.values().filter(func(c):return not c.live)
	var x=895 if active else 937
	var width=338 if active else 296
	var y=76
	var height=43+30*(count+waiting.size())
	var error=net.failure!=""
	var border="b6705b" if error else "5f9287" if net.live else "917a52"
	v.panel(x,y,width,height,"0c1c29eb",border,10).name="PartyStatus"
	v.panel(x+14,y+16,10,10,"63e0b5" if net.online else "ce8b6c",border,5)
	v.tx(account_line(),x+32,y+4,width-124,34,15,v.IVORY)
	var tag="需确认" if error else "%d / 4 人"%count if net.live else "邀请中" if net.hosting else "连接中" if net.guest else "单人"
	v.tx(tag,x+width-95,y+4,80,34,16,v.RED if error else v.GOLD,2)
	y+=37
	if net.live:
		for m in net.roster:
			var status=status_of(m)
			v.tx(player_name(m),x+16,y,width-128,29,15,v.GOLD if m.slot==0 else v.IVORY)
			v.tx(status,x+width-115,y,100,29,15,v.TEAL if status!="未准备" else v.GOLD,2)
			y+=30
	for c in waiting:
		v.tx(c.name,x+16,y,width-128,29,15,v.IVORY)
		v.tx(pending_text(c),x+width-115,y,100,29,15,v.GOLD,2)
		y+=30

func launch_button(x,y,w,h):
	var text="进入"+v.g.region().title
	var blocked=net.running
	if net.running:text="等候同伴撤离"
	elif net.failure:
		if v.tab=="net":
			var recover=v.button("按当前队伍继续" if net.hosting else "返回单人模式",x,y,w,h,ack_failure,2,17)
			recover.name="AcknowledgeDisconnect"
			return
		v.button("查看队伍状态",x,y,w,h,v.go.bind("net"),2,18).name="ReviewParty"
		return
	elif net.guest:
		blocked=not net.live or net.preparing or net.peers.get(0,{}).get("stale",false)
		text="连接中…" if not net.live else "确认中…" if net.preparing else "取消准备" if net.ready else "准备就绪"
	elif net.hosting:
		blocked=not net.can_start()
		text="队长进入"+v.g.region().title if not blocked else "等待队友入队" if net.peers.values().any(func(c):return not c.live) else "等待队友准备"
	var missing=v.g.deck_shortfall()
	if missing>0 and not net.running and (not net.guest or (net.live and not net.ready and not net.preparing)):
		text="牌组还缺 %d 张"%missing
		blocked=true
	var b=v.button(text,x,y,w,h,v.act.bind("launch"),3 if net.guest and net.ready else 1,19)
	b.name="PartyLaunch"
	b.disabled=blocked

func ack_failure():
	net.failure=""
	v.go("net" if net.hosting else "")

func cancel_invitation(slot):
	net.disconnect_peer("邀请已取消",slot,true)
	v.render()

func copy_invite(slot):
	var result=net.steam("copy","",PackedByteArray(),slot)
	net.note=""
	v.notice=result.get("error","已复制临时邀请，仅发给这位好友，让对方点「粘贴邀请」。")
	v.render()

func network():
	v.title("多人远征",account_line()+"     /     v0.33.4")
	if net.guest or net.running:
		guest_panel()
		return
	if v.s.stage!="camp":
		v.tx("请先回到营地，再邀请或加入好友。",163,346,1110,66,26,v.GOLD,1)
		return
	friend_list()
	v.panel(865,201,503,486,"10232ff2","987c54",14)
	if net.hosting:
		host_panel()
		return
	v.tx("加入队伍",898,220,428,46,24,v.GOLD)
	v.ornament(1115,299,299)
	if net.failure:
		v.tx(net.failure,898,311,437,108,19,v.RED,1,true)
		launch_button(972,436,285,46)
	elif v.invitation!="":
		v.tx(v.invitation,890,315,454,49,23,v.TEAL,1)
		v.tx("邀请你加入多人远征",890,365,454,42,20,v.IVORY,1)
		v.button("加入远征",972,436,285,48,v.connect_friend.bind(""),1,20)
	else:
		v.tx("在 Steam 聊天中接受邀请后，\n回到营地即可自动入队。",888,325,454,113,21,v.IVORY,1,true)
	v.tx("没收到邀请？请队长复制邀请并私发给你。",883,505,467,45,17,v.DIM,1)
	v.button("粘贴邀请",972,566,285,48,v.connect_friend.bind("",true),0,18).name="PasteInvite"
	v.tx("队伍最多 4 人。所有人需安装相同版本的模组和卡牌表。",150,698,1150,42,17,v.DIM,1)

func guest_panel():
	v.panel(317,192,806,486,"10232ff2","987c54",15)
	v.tx("远征队    %d / 4"%net.roster.size() if net.live else "正在连接队长",365,215,710,50,28,v.GOLD,1)
	for j in net.roster.size():
		var m=net.roster[j]
		var state=status_of(m)
		if net.running and m.pos>=0:state=v.g.ally_place(m.pos)+"  ·  "+state
		v.tx(player_name(m),380,283+j*53,332,46,20,v.TEAL if m.slot==net.me else v.IVORY)
		v.tx(state,720,283+j*53,334,46,19,v.GOLD,2)
	var hint="等待队长带队出发" if net.ready else "准备后将锁定配装，取消准备即可修改"
	if not net.live:hint="正在建立 Steam 连接并检查双方版本…"
	if net.running:hint="已出发的队员可以各自探索，回营后可再次组队。"
	v.tx(hint,358,501,726,46,18,v.TEAL,1)
	if net.guest and not net.running:launch_button(733,578,295,51)
	v.button("离开队伍" if net.live else "取消连接",572 if net.running else 412,578,295,51,v.disconnect_friend,2,19)

func host_panel():
	v.tx("远征队    %d / 4"%net.roster.size(),895,217,253,47,23,v.GOLD)
	v.tx("你是队长",1150,217,181,47,17,v.TEAL,2)
	var row=0
	for i in net.peers:
		var c=net.peers[i]
		var y=278+row*80
		var state="连接不稳" if c.stale else "已入队   ·   已准备" if c.ready else "已入队   ·   未准备" if c.live else pending_text(c)
		v.tx("%dP   "%(i+1)+c.name,900,y,416 if c.live else 228,34,20,v.IVORY)
		v.tx(state,900,y+34,290,29,16,v.TEAL if c.ready and not c.stale else v.GOLD)
		if not c.live:
			v.button("复制邀请",1136,y+11,117,41,copy_invite.bind(i),0,16).disabled=c.connected or c.connecting
			v.button("取消",1257,y+11,81,41,cancel_invitation.bind(i),0,16)
		row+=1
	var hint="所有队友已准备，可以出发。" if net.can_start() else "所有队友入队并准备后，队长统一出发。"
	v.tx(net.failure if net.failure else hint,887,520,457,52,17,v.RED if net.failure else v.DIM,1,true)
	v.button("关闭房间",892,594,164,50,v.disconnect_friend,2,18)
	launch_button(1065,594,275,50)
	v.tx("好友接受后仍未入队时，可复制邀请，私发给对应好友。邀请 5 分钟内有效。",126,700,1188,38,17,v.DIM,1)

func friend_list():
	var result=net.steam("friends")
	var friends=result.get("friends",[])
	friends.sort_custom(func(a,b):return a.playing if a.playing!=b.playing else a.name.naturalnocasecmp_to(b.name)<0)
	v.panel(72,201,767,486,"10232ff2","537176",14)
	v.tx("在线好友    %d"%friends.size(),106,216,416,53,24,v.TEAL)
	v.button("刷新",680,225,123,37,v.render,0,16)
	if friends.is_empty():
		v.tx(result.get("error","暂无在线好友"),120,343,661,144,20,v.IVORY,1,true)
	else:
		var previous=v.begin_scroll("friends",98,284,721,375,friends.size()*76)
		for i in friends.size():
			var f=friends[i]
			var y=76*i
			v.panel(3,y+1,688,67,"183644" if f.playing else "132b38","486462",9)
			v.tx(f.name,22,y+4,479,33,19,v.IVORY)
			v.tx("正在玩杀戮尖塔 2" if f.playing else "在线",23,y+34,477,26,15,v.TEAL if f.playing else v.DIM)
			var invite_button=v.button("邀请",532,y+12,136,45,v.connect_friend.bind(f.id),1,18)
			invite_button.mouse_filter=Control.MOUSE_FILTER_PASS
			invite_button.disabled=net.invited(f.id) or net.peers.size()>=3
			if net.invited(f.id):invite_button.text="已入队" if net.peers.values().any(func(c):return c.id==f.id and c.live) else "已邀请"
		v.book=previous
