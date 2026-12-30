extends RefCounted

static func lessons(g):
	var k=[]
	for i in g.BINDS.size():
		k.append(g.key_label(g.key(i)))
	var peek=k[8]+" + "+k[0] if g.key(g.PEEK_KEY)==0 else k[g.PEEK_KEY]
	var pages=[
		["Bắt đầu nhanh","Bắn trúng bia đầu tiên",["Chơi","Trường bắn","Flick","Bắt đầu"],"Chọn bối cảnh ở hàng dưới. Vào Flick, đưa tâm lên bia rồi bấm %s. Nếu hay rê quá đích, giảm độ nhạy trong Cài đặt → Chuột và ngắm. Chọn Xong và lưu rồi thử lại."%k[9],"Bia mới xuất hiện ở vị trí khác.","Nếu chỉ thấy tia laser, quay lại chọn Flick thay cho Tracking."],
		["Súng và phụ kiện","Lắp kính rồi thử bắn", [k[11],k[22],k[10],k[12]],"Trong Duel, dùng %s chọn súng, %s mở phụ kiện. Chọn kính phù hợp rồi đóng bảng. %s để ngắm, %s để bắn và %s để nạp."%[k[11],k[22],g.radio_key_hint(10),k[9],k[12]],"Số đạn giảm khi bắn và tăng sau khi nạp.","Băng đầy sẽ không nạp. Hãy thử với một khẩu trường."],
		["Tư thế và leo","Qua vật chắn và lên thang",[k[5],k[23],peek,k[4]],"%s để ngồi, %s để nằm. Khi ngồi, dùng %s để nhô đầu. Nghiêng bằng %s hoặc %s. Đứng dậy, chạy tới mép thấp rồi nhấn %s. Với thang, nhìn thẳng vào bậc và nhấn cùng phím."%[g.radio_key_hint(5),g.radio_key_hint(23),peek,k[6],k[7],k[4]],"Hai tay bám mép và bạn lên được mặt sàn.","Đứng sát, xoay mặt về thang và kiểm tra khoảng trống trên đỉnh."],
		["Thương tích","Đọc hình SWAT và cứu đồng đội",["SWAT",k[13],"Giữ "+k[13],k[20]],"Xem vùng đổi màu trên hình SWAT và thanh máu đỏ dưới chân. Bấm %s để tiêm nhanh hoặc giữ để xử lý vết thương. Muốn chia sẻ, đến gần, ngắm vào đồng đội bị thương rồi bấm khi thấy lời nhắc. Dùng %s cạnh súng rơi để nhặt."%[k[13],k[20]],"Thanh máu dài hơn sau khi hồi phục.","Kiểm tra số ống còn lại. Tiêm không mọc lại chi đã mất."],
		["Chọn chế độ","Tập đúng kỹ năng",["Flick","Tracking","Peek","Duel"],"Flick luyện chuyển tâm. Tracking giữ tia trên bia. Peek chờ mục tiêu ló ra. Duel đấu bot. Đổi bối cảnh ở hàng dưới, luật bài tập giữ nguyên. Để đấu với bạn, trưởng nhóm chọn Đối kháng PvP.","Tên bối cảnh và bài sáng lên theo lựa chọn.","Khách chờ chủ chọn và bắt đầu. Muốn tự chọn, hãy rời nhóm."],
		["Tạo map","Lưu một sân tập riêng",["Chơi","Quản lý map","Lưu","Duel"],"Mở Tạo & quản lý map. Đặt tên, bố trí vật chắn và chừa lối đi giữa các điểm xuất phát. Lưu map rồi chọn lại cho Duel 360°. Dùng Cài đặt nếu cần đổi phím trong lúc sửa.","Tên map của bạn hiện ở khu tập.","Nếu không lưu được, xem cảnh báo về kích thước và điểm xuất phát."],
		["Chủ phòng","Mời bạn cùng chơi",["Nhóm","Tạo phòng","Gửi IPv4","Bắt đầu"],"Dùng cùng bản game và cùng LAN hoặc cùng mạng Radmin VPN. Tạo phòng rồi gửi IPv4 của máy chủ trên mạng đó, ID phòng, cổng UDP và mật khẩu nếu có. Chờ bạn vào rồi chọn bài và bắt đầu.","Số thành viên trên nút Nhóm tăng lên.","ID mạng Radmin và ID phòng game là hai thông tin riêng."],
		["Khách vào phòng","Vào đúng nhóm",["Nhóm","Tham gia","IPv4 chủ","Vào phòng"],"Nhập IPv4 của chủ cùng ID, cổng và mật khẩu chủ gửi. Tắt chế độ khán giả nếu muốn chơi. Chờ chủ mở trận. Trong trận dùng %s để xem cam đồng đội khi có thể."%k[17],"Bạn thấy tên mình trong nhóm và trạng thái chờ chủ.","127.0.0.1 chỉ nối hai cửa sổ trên cùng máy. Hết giờ thì kiểm tra chủ còn mở phòng và cả hai đang trực tuyến."],
		["Bộ đàm và chat","Thử âm thanh cùng bạn",["Chọn mic",k[21],"Enter","@Tên"],"Trong Cài đặt → Âm thanh và liên lạc, chọn mic và lưu. %s để nói. Enter mở và gửi chat, gõ @ để gọi bot. Muốn nghe nhạc chung, chủ bật chia sẻ và khách bật nhận nhạc."%g.radio_key_hint(21),"Vòng mic dao động và bạn cùng phòng nghe được giọng.","Nếu vòng không động, kiểm tra mic mặc định và quyền thu âm của Windows."],
		["Mất mạng và lag","Ghi lại một lần bị giật",["Co-op","Ctrl + F9","Di chuyển","Ctrl + F9"],"Nếu mất kết nối, kiểm tra mạng ảo và cổng UDP rồi vào lại. Khi bị giật, cả hai bật ghi bằng Ctrl + F9, chạy ngang và đổi hướng rồi bấm lại để dừng. Mở thư mục dữ liệu người dùng của game bằng nút dưới.","Mỗi máy có tệp network_…csv. Gửi cả hai kèm giờ bị giật và vai chủ hoặc khách.","Ở offline, F9 ghi hiệu năng riêng. Cần vào trận co-op để ghi mạng."]]
	for stage in g.mission.FIELD_TRIALS + g.mission.stages:
		var field=stage in g.mission.FIELD_TRIALS
		var intel=stage.objective.type=="intel"
		pages.append([stage.name,"Thu hai hồ sơ và hạ hết địch" if intel else "Hạ hết đối thủ",["Nhiệm vụ" if field else "Vượt ải",str(stage.enemies.count)+" địch","PgDn" if field else "Một mạng"],stage.get("description","")+" Chọn cấp AI và chuẩn bị trang bị trước khi xuất phát. "+("PgDn mở mục tiêu, PgUp thu gọn." if field else "Dùng vật chắn để tách từng đối thủ."),"Hoàn tất khi đủ mục tiêu và còn sống.","Kiểm tra cả hai lều dù đã hết địch." if intel else "Kiểm tra các góc khuất nếu vẫn còn địch."])
	return pages

static func show_page(g,index):
	var pages=lessons(g)
	var p=pages[index]
	g.shell(7,"")
	g.label("Hướng dẫn",60,97,29)
	g.label("%02d   /   %02d"%[index+1,pages.size()],1070,108,16,g.DIM)
	var scroll=ScrollContainer.new()
	scroll.position=Vector2(60,155)
	scroll.size=Vector2(310,423)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	g.ui.add_child(scroll)
	var list=VBoxContainer.new()
	scroll.add_child(list)
	for i in pages.size():
		var b=g.btn(pages[i][0],0,0,287,g.quick_guide.bind(i),index==i,42)
		b.custom_minimum_size=Vector2(287,42)
		b.clip_text=true
		b.tooltip_text=b.text
		b.reparent(list,false)
	scroll.set_deferred("scroll_vertical",maxi(0,index*46-190))
	g.panel(390,155,825,423)
	g.label(p[1],418,174,24)
	var step=756.0/p[2].size()
	for i in p[2].size():
		var x=418+i*step
		g.panel(x,228,step-22,46,g.interface_style.bg)
		var cap=g.label(p[2][i],x,239,16,g.accent)
		cap.size.x=step-22
		cap.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		if i+1<p[2].size():g.label("→",x+step-20,239,15,g.DIM)
	for i in 3:
		var y=[301,425,492][i]
		g.label(["THAO TÁC","KẾT QUẢ","NẾU VƯỚNG"][i],418,y+2,14,g.accent)
		var body=g.label("",549,y,16)
		body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		body.size.x=633
		body.text=p[i+3]
		body.name="LessonText"+str(i)
	g.btn("Về Chơi",60,601,210,g.home)
	if index==9:g.btn("Mở thư mục báo cáo",391,601,236,func():OS.shell_open(OS.get_user_data_dir()))
	g.btn("Mở nhóm",745,601,208,g.room.choose)
	g.btn("Bài tiếp theo   →" if index+1<pages.size() else "Bắt đầu nhanh",969,601,246,g.quick_guide.bind((index+1)%pages.size()),true)
