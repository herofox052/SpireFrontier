extends ColorRect

const GLOW="res://images/packed/vfx/generic/round_glow.png"
const GREETING={
	"铁甲战士":"火我已经生好了。这一夜，换我来守。",
	"静默猎手":"我沿途抹掉了脚印。坐吧，没人跟来。",
	"亡灵契约师":"奥斯提给你留了个座位。就在他手心里。",
	"储君":"这堆营火亮得很。迷航的船员一定能看见。",
	"愚者":"围着火坐一圈吧。我新编的曲子，正缺个打拍子的人。",
	"故障机器人":"已记录营地坐标。下次，我可以自己找到回家的路。",
	"观者":"这里的风铃，一进山谷就能听见。",
	"达弗":"货车停好了。想看看望远镜里的尖塔吗？",
	"诺奴佩普":"我在池底发现了好东西，等你来一起看看。",
	"瓦库":"我在门口多点了一支蜡烛，留给晚归的人。",
	"欧洛巴斯":"把你常用的牌带来，我看看还能添上哪一笔。",
	"坦克斯":"这块空地够宽敞。明早过来，跟我练两手。",
	"特兹卡塔拉":"炉火正旺，来尝尝沙漠里的手艺吧。",
	"佩尔":"你带回的遗物还有些旧花纹，来和我一起瞧瞧。",
	"铁匠·烬锤":"铁砧搬进工坊了。听着锤声走，准能找到我。",
	"药师·芦苇":"窗边那一排是药苗。浇水的事就交给我吧。",
	"巡林人·萨因":"回营的路都标好了。下回出发前，来听听林子的消息。"
}

var person=""
var v

func present(view,k):
	v=view
	person=k
	name="ArrivalReveal"
	color=Color("040f1aed")
	z_index=65
	mouse_filter=Control.MOUSE_FILTER_STOP
	size=v.V
	v.field.add_child(self)
	var stage=v.Camp.new(v)
	var zone=3 if k in v.Camp.ANCIENTS else 2 if k in v.Camp.HEROES else 0 if k==v.Camp.SMITH else 1
	var page=v.book
	v.book=self
	var glow=v.Motion.sprite(self,v.texture(GLOW),Vector2(720,359),Vector2(1190,1000))
	glow.modulate=Color("eca253a1")
	v.panel(330,42,780,714,"0c1b27fc","a5895a",19)
	v.panel(337,49,766,700,"122631","594e42",15)
	v.tx(v.Camp.ZONES[zone],352,56,736,32,19,v.TEAL,1)
	var title=stage.native.caption(k+" 已抵达营地",352,87,736,55,34,v.GOLD)
	v.ornament(720,148,615)
	v.panel(348,166,744,410,"091720","9e7c50",8)
	var frame=Control.new()
	frame.name="ArrivalPortrait"
	frame.clip_contents=true
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(frame,350,168,740,406)
	frame.pivot_offset=frame.size*.5
	if k in v.Camp.ANCIENTS:
		var backdrop=v.Motion.sprite(frame,v.texture(v.Camp.path(3)),frame.pivot_offset,frame.size)
		backdrop.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		backdrop.modulate=Color("887780")
	stage.portrait_art(frame,k)
	var line=v.tx("「"+GREETING[k]+"」",377,585,686,65,21,v.IVORY,1,true)
	v.ornament(720,655,610)
	v.button("稍后拜访",489,677,216,52,dismiss,0,19)
	v.button("前往交谈",735,677,216,52,dismiss.bind(true),1,19)
	v.book=page
	v.Motion.appear(title,.06,9)
	v.Motion.appear(line,.33,11)
	var t=create_tween().set_parallel().set_ease(Tween.EASE_OUT)
	t.tween_property(self,"modulate:a",1.,.17).from(0.)
	t.tween_property(frame,"scale",Vector2.ONE,.46).from(Vector2.ONE*.78).set_trans(Tween.TRANS_BACK)
	t.tween_property(frame,"modulate",Color.WHITE,.53).from(Color(1.9,1.64,1.12,.22))
	t.tween_property(glow,"modulate:a",.38,.74).from(.98)
	v.sfx("gain")

func dismiss(visit=false):
	if not visible:return
	hide()
	queue_free()
	if person not in v.s.get("arrivals",[]):return
	v.s.arrivals.erase(person)
	if not v.s.arrivals:v.s.erase("arrivals")
	v.checkpoint()
	if visit:v.visit(person)
