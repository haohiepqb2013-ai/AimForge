extends RefCounted

const ITEMS={
	"Models":["Nhân vật",1,"AFM cổ điển","GLB tiêu chuẩn","GLB cao"],
	"Skin":["Trang phục",0,"Đặc nhiệm","Dân quân","Thiết giáp","Băng đảng"],
	"GLB skin":["Trang phục GLB",0,"Black Division","Shturman","Umbrella","Velikan","Polish Soldier","SWAT Operator","SWAT Remastered","SWAT 4K Remaster"],
	"Bot skins":["Trang phục bot",0,"Theo ải","Ngẫu nhiên"],
	"Weapons":["Vũ khí",1,"Cổ điển","GLB"],
	"Animation":["Hoạt ảnh",1,"Đơn giản","Đầy đủ"],
	"Blood":["Máu",2,"Tắt","Thấp","Vừa","Cao"],
	"Decals":["Vết bắn",1,"Tắt","Bật"],
	"Marks":["Giới hạn vết",1,"20","50","100"],
	"Helmets":["Văng mũ",1,"Tắt","Bật"],
	"Parts":["Tách bộ phận",0,"Tắt","Chỉ đòn kết liễu","Toàn bộ"],
	"Debris":["Thời gian vật lý",1,"Ngắn","Vừa","Dài"]
}

static func read(g,key):
	var item=ITEMS[key]
	return clampi(int(g.cfg.get_value("visuals",key,item[1])),0,item.size()-3)

static func show(g):
	g.shell(5,"")
	g.label("Đồ họa   /   Nhân vật & chiến đấu",80,100,30)
	var i=0
	for key in ITEMS:
		var row=ITEMS[key]
		var x=80+568*(i%2)
		var y=182+65*floori(i/2.)
		g.label(row[0],x,y+9,17)
		var value=read(g,key)
		g.btn(row[2+value],x+232,y,280,cycle.bind(g,key),value>0)
		i+=1
	g.label("Áp dụng khi vào trận mới. Các hiệu ứng chỉ thay đổi hình ảnh trên máy này.",80,587,16,g.DIM)
	g.btn("←  Cài đặt",80,625,202,g.settings,true)

static func cycle(g,key):
	g.cfg.set_value("visuals",key,(read(g,key)+1)%(ITEMS[key].size()-2))
	g.save()
	show(g)
