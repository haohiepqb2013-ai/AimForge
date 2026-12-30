# Kế hoạch phát triển AimForge Classic sau thử co-op

Đọc [góp ý và kết quả đo trước đây](GOP_Y_COOP.md) cùng [TRANSFER.md](TRANSFER.md). Đây là kế hoạch để duyệt và theo dõi. Ô trống là việc còn mở. Thứ tự dưới đây là đề xuất của đệ. Chốt một bước bằng báo cáo và để đại ka thử trước khi mở rộng.

## Quy trình bắt buộc trước từng bước, kể cả các lần sửa lại

1. Đọc HEAD nhánh handoff/native-rig-20261225, đối chiếu với ổ E, ghi mã phiên bản, Godot, renderer, máy, độ phân giải và cấu hình. Xác định tệp dùng chung offline, host và client. Sao lưu bản đang chạy và hồ sơ thử riêng.
2. Tìm tài liệu quốc tế đúng chủ đề, ưu tiên hướng dẫn chính thức cùng phiên bản và một ca thực tế trên diễn đàn. Lưu URL, ngôn ngữ, ngày đọc, đoạn áp dụng, giả định, hạn chế và cách kiểm. Với tối ưu map lớn lập đủ bốn cột EN, 中文, RU, VI. Ghi rõ nguồn nào là bản dịch. Đọc lại tài liệu gốc trước khi áp dụng.
3. Tái hiện trên bản gốc, lưu video hoặc log và số đo. Nêu giả thuyết có thể bác bỏ, chọn tiêu chí đạt trước khi viết mã. Thử một thay đổi trong cảnh nhỏ, có cách tắt hoặc quay lại bản trước.
4. Chạy lại cùng đầu vào. So cả ca tốt và ca xấu. Nếu chưa đạt, chỉ ra đoạn lệch, chỉnh một biến rồi đo lại. Giữ phương án có kết quả lặp lại được. Nếu thiếu dữ liệu ghi “chưa rõ”.
5. Kiểm offline và co-op, quyền chủ phòng, công bằng, âm thanh, cấu hình cũ và map khác. Ghi tệp sửa, ảnh, số liệu, lỗi còn mở, hướng dẫn thử và hoàn tác vào TRANSFER.md. Đánh dấu ô hoàn tất khi đạt.

Mẫu ghi từng vòng: bước / phiên bản / nguồn đã đọc / giả thuyết / cách tái hiện / thay đổi / kết quả cũ và mới / điểm đánh đổi / quyết định giữ hoặc sửa / phần cần đại ka thử.

## Thứ tự thực hiện sau góp ý mới

**Giai đoạn 9 dừng tại mốc hiệu năng, xem SCALE9.md. Giai đoạn 1 còn chờ Radmin hai máy.** Giai đoạn 0 đã có phép đo cục bộ. Để riêng phần Radmin hai máy đến khi bạn online. Khi có hai máy, đo ngay và chuyển sang 7 nếu không đạt. Số thứ tự là thứ tự mặc định, phần mạng có thể được ưu tiên sớm.

- 0 đo nền → 1 Nhóm → 2 Cài đặt → 3 Tạm dừng → 4 Bộ đàm → 5 Chat → 6 HUD → 7 Kết nối → 8 Hướng dẫn → 9 Map lớn → 10 Vật lý → 11 Blender → 12 Bàn giao.
- So với bản trước, tách ba giai đoạn mới là 3, 4, 5. Chuyển kiểm tra mất ngữ cảnh và lỗi chữ sang 2, kiểm tra thanh nhấp nháy sang 6. Giữ lại số liệu và các bài thử cũ.
- Mỗi giai đoạn phải ghi nguồn, ảnh hoặc log, kết quả offline/chủ/khách, lỗi còn mở và cách kiểm lại vào TRANSFER.md. Không đánh dấu đạt hai máy bằng kết quả cùng máy. Cập nhật Hướng dẫn ngay khi thay đổi thao tác, giai đoạn 8 kiểm lại toàn bộ.

## 0. Dựng bài đo và xác nhận lỗi mạng — A1, A7

- [ ] 0.1 Đọc room.gd, net_match.gd, net_pawn.gd, net_motion.gd và coop.gd. Vẽ luồng từ nhập phím, gửi lệnh, host mô phỏng, phát trạng thái, khách nhận, dựng vị trí, tư thế và camera. Đánh dấu mọi chỗ ghi đè FPS, nhịp gửi và nguồn đồng hồ.
- [ ] 0.2 Bổ sung đo riêng tại hai đầu. Ghi số thứ tự, thời gian đơn điệu gửi/nhận, RTT, dao động, gói đến trễ/đảo thứ tự, số mẫu đệm, mức hiệu chỉnh, thời gian host xử lý và client dựng. Chỉ báo mất gói khi đã loại trừ gói gộp, bỏ qua và đọc trễ. Giữ trong RAM, ghi sau trận. Tránh ghi giọng nói, mật khẩu và dữ liệu cá nhân.
- [ ] 0.3 Dùng hai máy thật, thay nhau làm chủ, cùng phiên bản, Rừng Đêm 5 bot, seed 915220 khi hỗ trợ. Tách ca chạy thẳng, dừng, đổi hướng, lean, ngồi/đứng, nằm, nhảy, leo, trượt, bắn và nhiều bot gần trại. Đo cùng tick và cùng pha. Che, chết, hồi sinh và dịch chuyển do đổi map phải tách riêng.
- [ ] 0.4 Khóa 30 FPS cho A/B sau khi nạp hồ sơ. Kiểm FPS thực và khung bị trễ. Chạy lại 60 FPS. Mỗi ca tối thiểu ba lượt, lấy trung vị. Chạy thêm phát lại cùng luồng gói để loại sai khác đường truyền. Đối chiếu hai cửa sổ với một máy khách chạy riêng để phát hiện tranh chấp CPU.
- [ ] 0.5 Ghi p50/p95/p99 khoảng nhận, frame time, khung >100 ms, vận tốc, sai số so với vị trí host cùng thời điểm hiển thị, thời gian từ nhấn phím tới chuyển động, cú kéo lùi và số khung đứng khi người thật đang chạy. Độ dịch mỗi khung còn phụ thuộc vận tốc. Chỉ so p95 khi đã ghép cùng tốc độ và nhịp khung.
- [ ] 0.6 Nghiệm thu khi có bảng host/khách cả hai chiều và log khớp thời gian. Nếu bạn không vào được, ghi rõ dừng ở bắt tay, xác thực, sảnh hay tải map. Dành riêng một ca cho máy bạn vào phòng đại ka.

## 1. Phòng nhóm ngay trên menu — A2, A8, B1

Bản thử ổ E dùng giao thức 40. Các mục đã lập trình nhưng chưa đủ xác minh bằng mắt hoặc mạng thật vẫn để mở.

- [x] Thử tự động hai đầu cục bộ chọn Tạo/Tham gia, đổi bốn bài, kiểm khách nhận lựa chọn, khởi động Flick 360°, về menu nhóm rồi vào Rừng Đêm bằng nút của chủ.
- [x] Thử sức chứa 5 người và 5 khán giả bằng ENet cục bộ, kiểm lượt chơi lại, vào xem muộn và rời nhóm.
- [ ] Thử bằng mắt trên hai máy cùng bản. Kiểm xổ xuống, IP đúng card mạng, tên dài, đổi map, tải chậm, ngắt rồi vào lại, chỉnh trang bị và quay về nhóm.
- [ ] Hoàn tất một lộ trình Huấn luyện viên và đo độ nhạy trên cả hai máy. Các bài này chạy theo từng máy, kết quả riêng. Kiểm khác biệt khi mỗi người kết thúc ở thời điểm khác nhau.

- [ ] 1.1 Bỏ nút Chơi Online / Phòng ở hàng dưới và màn gộp cũ. Thay vị trí LAB V2 / DAO bằng nút Nhóm có số người. Kiểm đường vào các chức năng luyện tập cũ. Tách điều khiển kết nối khỏi bố cục giao diện để có thể thay phương thức mạng.
- [ ] 1.2 Khi ngoài phòng hiện Nhóm 0/5. Bấm xổ ngay dưới nút hai lựa chọn Tạo phòng và Tham gia phòng. Tạo thành công hiện 1/5. Khi đang trong phòng, bấm mở danh sách và hành động sao chép thông tin, rời hoặc đóng phòng đúng quyền.
- [ ] 1.3 Màn tạo gồm tên, ID, mật khẩu tùy chọn, cổng UDP mặc định 27711 và quyền khán giả. Sau khi tạo, hiện IPv4 theo card mạng, đánh dấu Radmin khi nhận diện được. Sao chép IP, cổng, ID, phiên bản. Mật khẩu chia sẻ riêng.
- [ ] 1.4 Màn tham gia gồm tên, IPv4 chủ phòng, cổng, ID, mật khẩu và vai trò. Kiểm dữ liệu thiếu, IP tự trỏ, sai mật khẩu, trùng tên, đầy phòng, phiên bản lệch, hết giờ. Báo đúng bước lỗi, cho sửa và thử lại mà vẫn giữ trường vừa nhập.
- [ ] 1.5 Vẽ tối đa 5 hình tròn phía trên nhãn nút. Trưởng phòng đứng đầu có huy hiệu vương miện và nhãn chữ. Còn lại sắp theo thứ tự tham gia. Dùng chữ cái đầu hoặc ảnh nhân vật, có tên đầy đủ khi rê chuột. Khán giả đếm riêng. Kiểm người rời, vào lại, mất gói, không nhân đôi.
- [ ] 1.6 Đưa nhóm trở về menu chơi sau khi kết nối. Chủ chọn bài tập, Duel đối kháng, Vượt ải hoặc Nhiệm vụ, map, độ khó, luật và quân số. Máy khách thấy lựa chọn hiện tại và ai đang chọn. Mỗi lần thay đổi gửi số phiên bản lựa chọn, loại bỏ lựa chọn cũ đến muộn. Chỉ chủ có quyền đổi luật và bắt đầu.
- [ ] 1.7 Bấm chơi gửi cùng cấu hình cho cả nhóm. Tự kiểm dữ liệu map, phiên bản, tải xong và báo lỗi rõ người nào đang chờ. Cùng đếm ngược khi mọi máy sẵn sàng. Giữ trang bị cá nhân theo luật. Các mục cá nhân như cài đặt, trợ giúp và thống kê mở riêng. Lập danh sách nội dung chưa hỗ trợ nhóm để bổ sung, tránh âm thầm đưa chủ vào solo.
- [ ] 1.8 Kiểm hai và năm người, người xem, máy tải chậm, đổi map liên tục, vào muộn, ngắt giữa trận, chủ thoát, kết quả và chơi lại. Nếu chưa có chuyển chủ, đóng phòng có thông báo rõ. Đạt khi mọi máy khớp danh sách, bản đồ, chế độ, đợt bot và kết quả, không bị tách phòng sau một lượt.
- [ ] 1.9 Trong room.gd và main.gd, tách vòng đời kết nối khỏi việc dựng lại menu. Hai biểu mẫu mở phủ lên menu. Bấm ngoài hoặc Esc đóng lớp trên cùng. Có người vào/rời chỉ cập nhật danh sách, giữ map, cuộn, lựa chọn và nội dung đang nhập.
- [ ] 1.10 Khách ở menu Chơi với dòng “Đang chờ trưởng phòng”, thấy lựa chọn của chủ, không tự khởi chạy. Đồng bộ cả lúc chủ mở mục chơi, đổi mục, quay lại, bắt đầu, chơi lại và kết thúc. Không sao chép click chuột hay cấu hình cá nhân.
- [ ] 1.11 Lập bảng thử Trường bắn, Đấu súng 360°, Flick, Tracking, Peek, Duel, Nhiệm vụ, Vượt ải, Huấn luyện viên, bài đo độ nhạy và chơi thử map tùy chỉnh. Với mỗi mục ghi cách vào, dữ liệu dùng chung, kết quả cá nhân và đường về menu. Khi soạn map, giữ bản nháp riêng và chia sẻ phiên bản đã chọn để chơi.
- [ ] 1.12 Đạt khi từ Nhóm 0/5 tới 5/5 không chuyển sảnh riêng, khách không phải chọn lại hoặc bấm bắt đầu lần hai, nhóm về đúng menu sau trận. Thử hủy tải, gói chọn cũ và chủ rời trong lúc khách tải.

## 2. Một hệ Cài đặt đầy đủ ở mọi màn — A9, B2, B3

- [x] So sánh 8 trang thuộc 7 nhóm trên menu, trình sửa map và trận tập. Đã thử 10 lượt mở và hủy mỗi ngữ cảnh, tìm không dấu, reset số bot, nhập DPI, đổi phím nói, lỗi ghi và nạp lại cấu hình thử.
- [x] Hai đầu ENet cục bộ vào Rừng Đêm, gọi đúng nút Cài đặt trong menu trận và tiếp tục nhận mạng.
- [ ] Thử thêm bằng tay các thiết bị âm thanh, DPI Windows khác nhau, mất mạng khi đang gõ và thay đổi fullscreen. Cơ chế dừng chung và chat thuộc các giai đoạn sau.

- [ ] 2.1 Kiểm kê từng khóa cấu hình, giá trị mặc định, giới hạn, nơi đang đọc/ghi, phím trùng và từ khóa tương đương. Giữ khóa đã lưu khi đổi nhãn. Dùng một danh mục cho menu, sửa map và trong trận.
- [ ] 2.2 Chia “Chuột và ngắm” (độ nhạy, DPI, ADS, ống), “Phím và tư thế” (di chuyển, thao tác, giữ/bật tắt), “Vũ khí” (trang bị, phụ kiện), “Trận và bot” (bài, độ khó, quân số, luật).
- [ ] 2.3 Chia “Hình ảnh” (chất lượng, cửa sổ, giới hạn FPS), “Giao diện và HUD” (phong cách, tâm, bảng FPS), “Âm thanh và liên lạc” (nhạc, hiệu ứng, mic, phím nói, chat). Tìm theo từ đồng nghĩa như mic/micro/bộ đàm, sen/độ nhạy. Liên kết tới cùng một mục khi có nhiều đường truy cập.
- [ ] 2.4 Dùng chung trang đầy đủ thay cho bảng nhanh ba mục. Giữ tab, vị trí cuộn và tiêu điểm khi trở lại. Ghi rõ mục áp dụng ngay, từ lượt sau hoặc chỉ chủ có quyền đổi. Không đổi luật giữa trận ngoài ý muốn.
- [ ] 2.5 Mở Cài đặt dưới dạng lớp phủ có ngữ cảnh quay lại. Giữ map đang sửa, lịch sử hoàn tác, camera, lựa chọn, nội dung nhập, tab, thanh cuộn và vị trí trỏ. Trong trận giữ HP, thời gian, súng và đạn. Chặn thao tác bắn khi đang chỉnh, trả lại bắt chuột sau đóng. Co-op tiếp tục nhận mạng. Xử lý trường hợp trận kết thúc hoặc mất kết nối khi đang mở.
- [ ] 2.6 Xong và lưu ghi cấu hình rồi quay về màn trước. Esc hủy phần chưa lưu. Kiểm mở lại game, tệp thiếu/hỏng, đặt lại từng mục, đổi phím, cài âm thanh và fullscreen. Thử vào/ra 10 lần từ mỗi màn.
- [ ] 2.7 Lập danh mục lỗi chữ bằng ảnh. Kiểm font có dấu, mã hóa, ký tự thay thế, cỡ nút, khoảng dòng, cuộn và vùng cắt. Chạy 1280×720, 1366×768, 1920×1080, cửa sổ hẹp, nhiều mức DPI, mọi phong cách và tên dài. Lưu ảnh trước/sau từng lỗi.
- [ ] 2.8 Đạt khi tìm được cùng tùy chọn ở mọi nơi, lưu rồi mở lại đúng, hủy không ghi, người vào phòng giữa lúc chỉnh không làm mất bản nháp. So sánh danh mục tự động và kiểm bằng mắt ở 720p, 1080p, màn rộng.

## 3. Esc và quyền tạm dừng — A10

Bản thử giao thức 41 trên ổ E. Đã chạy pause_test.gd với một chủ, hai khách và khán giả vào muộn trên cùng máy, gồm 30 giây tạm dừng. Chi tiết ở TRANSFER.md. Còn kiểm thực tế mọi chế độ, mic và Radmin. Chat sẽ kiểm khi tích hợp.

- [ ] 3.1 Rà mọi đường Esc gồm Lab, bài tập, Duel, ải, nhiệm vụ, theo dõi, phụ kiện và nhập chat. Esc đóng lớp đang thao tác trước, sau đó mới mở menu trận. Hiện đúng bốn mục “Tiếp tục game”, “Cài đặt”, “Reset”, “Thoát trận”.
- [ ] 3.2 Offline dừng đồng hồ, AI, đạn, hồi máu, hoạt ảnh và tính điểm. Khi tiếp tục xóa phím kẹt, không bù thời gian đã dừng. Reset xác nhận và dựng lại đúng map, luật, trang bị. Thoát về màn xuất phát.
- [x] 3.3 Co-op chủ nhấn Esc chốt mốc dừng chung. Khách nhấn Esc khi đang chạy chỉ mở đề nghị “Yêu cầu tạm dừng game”. Khi dừng, khách thấy “Yêu cầu tiếp tục game”. Hiện tên người đề nghị cho chủ, cho phép đồng ý hoặc từ chối, gộp yêu cầu trùng. Khách được chỉnh cá nhân và rời trận, không tự reset cả nhóm.
- [ ] 3.4 Chủ phát trạng thái kèm mã trận, số thứ tự và mốc mô phỏng. Giữ mạng, chat, voice và menu hoạt động khi tạm dừng. Thử gói tới trễ, người vào muộn, chủ rời, hai khách đề nghị cùng lúc và chủ tiếp tục khi khách còn chỉnh phím.
- [ ] 3.5 Đạt khi sau 30 giây dừng, HP, đạn, vị trí và thời gian trận không tự đổi, hai phía cùng tiếp tục, không chạy nhanh bù hoặc mất kết nối. Kiểm riêng cả bốn nút ở mọi chế độ.

## 4. Sửa truyền giọng và lưu phím — A11

Bản thử ổ E. F9 mặc định nói, Ctrl + F9 đo mạng co-op. Đã kiểm sảnh lệch mã trận, hai chiều và chuyển tiếp, tạm dừng, mất tiêu điểm, đổi phím chuột, hủy, nạp hồ sơ thử. Xem TRANSFER.md. Chờ mic thật, đổi vai hai máy qua Radmin và kiểm rút thiết bị, mất gói.

- [ ] 4.1 Tái hiện hai chiều với chủ và khách đổi vai. Kiểm quyền mic, thiết bị mặc định/chọn riêng, mức đầu vào, nhấn giữ và bật/tắt. Tách âm thanh bộ đàm khỏi chia sẻ nhạc.
- [ ] 4.2 Đo số mẫu thu, mẫu bị bỏ, gói gửi, chủ chuyển tiếp, gói nhận, hàng đợi phát và mức đầu ra. Tìm điểm đầu tiên mất tín hiệu. Dùng tín hiệu thử cục bộ, chỉ ghi bộ đếm chẩn đoán, không lưu lời nói.
- [ ] 4.3 Theo phím từ màn gán tới cấu hình, Xong và lưu, nạp lại, thao tác trong trận. Thử phím chuột, phím trùng, hủy, đổi mic, mất tiêu điểm và rút thiết bị. Phím cũ ngừng kích hoạt sau khi lưu.
- [ ] 4.4 Công bố trạng thái tắt mic, bật nhưng im, đang nói và mức âm lượng cho HUD. Hết gói hoặc rời phòng thì xóa trạng thái nói. Thử nói đồng thời, mất gói và chuyển menu → trận → tạm dừng.
- [ ] 4.5 Đạt khi khởi động lại vẫn đúng phím và kiểu nhấn, hai máy nghe rõ hai chiều, không tự vọng, không truyền sau khi tắt mic. Chỉ chốt sau khi thử mic thật.

## 5. Chat người chơi và gọi AI — A12

Bản thử ổ E đã qua CHAT5_OK với 5 phiên ENet cùng máy. Enter mở/gửi, Esc hủy, @An hoặc @An#1. Còn kiểm bàn phím tiếng Việt thực, giao diện HUD giai đoạn 6 và Radmin khi bạn online.

- [x] 5.1 Dùng chung lịch sử của phiên nhóm từ menu tới trong trận và khi dừng. Đề xuất Enter mở/gửi, Esc hủy nhập. Cho gõ tiếng Việt có dấu, ngăn phím đang gõ kích hoạt súng, di chuyển hoặc reset.
- [x] 5.2 Tin thường gửi người trong nhóm. Đề xuất cú pháp @TênBot nội dung, gợi ý tên và mã khi trùng. Thử @An giữ góc trái. Báo rõ nếu chưa có bot, sai tên hoặc bot đã bị hạ.
- [x] 5.3 Chủ xác nhận người gửi, giới hạn độ dài và tần suất, chống lặp tin, hiển thị văn bản thuần. Chỉ một nơi tạo câu trả lời bot, dựa trên điều bot biết. Không tiết lộ vị trí bị che, không tự thực thi lệnh quản trị. Áp dụng lọc lời tục.
- [ ] 5.4 Đạt khi năm người nhận mỗi tin đúng một lần, đúng tên và thứ tự, bot được gọi mới trả lời. Thử offline với bot, phòng chưa vào trận, tạm dừng, rời nhóm và chuyển nhóm không lẫn lịch sử.

## 6. HUD trong suốt theo phong cách — A13–A15, B3–B5

Bản thử ổ E đã có HUD chung, cấu hình FPS, vòng mic và mục tiêu. Đã thử HUD6_OK và PgDn/PgUp hai đầu cục bộ. Các ô còn mở cần kiểm thêm theo TRANSFER.md, đặc biệt Radmin hai máy.

- [x] 6.1 Gỡ cả khung miễn sát thương, số lần bot bắn trúng, súng và phím cũ ở ảnh 4. Gỡ thanh Duel, thời gian, hits, chính xác, phản ứng, khoảng cách, trạng thái bot, tỷ số, số địch và ô độ ồn ở ảnh 5. Vẫn thu số liệu cho kết quả cuối trận. Kiểm không còn mã ghi đè thanh cũ.
- [x] 6.2 Phải dưới phóng to SWAT, giữ từng vùng thương tích. Dùng duy nhất thanh đỏ dưới chân cho máu, không in HP hoặc %. Kiểm đầy, gần hết, hồi máu và bị hạ.
- [ ] 6.3 Cạnh SWAT đặt danh sách dọc súng trước, súng đang cầm nổi bật với đạn lớn, súng sau. Khớp hai chiều cuộn, bỏ ô trống, kiểm dao, song lục, nạp, hết đạn và rơi súng. Trên SWAT hiện gợi ý theo tình huống, đọc phím Soi súng và Lắp phụ kiện từ cấu hình sau mỗi lần đổi.
- [ ] 6.4 Trái trên dành cho FPS. Cho bật/tắt, chọn thông số, nền, độ trong, phông và cỡ chữ. Trái dưới dành cho chat, bên dưới là năm vòng lớn có tên, trạng thái mic và dao động theo âm lượng. Phân biệt trạng thái bằng cả biểu tượng, thử tên dài và năm người cùng nói.
- [ ] 6.5 Phải trên chỉ dành cho Nhiệm vụ. Hiện tóm tắt tiến độ, PgDn mở danh sách mục tiêu và phần đã hoàn thành, PgUp thu về tóm tắt. Đồng bộ khi nhặt hồ sơ, vào muộn và reset. Không hiện ở Duel hoặc Vượt ải.
- [ ] 6.6 Dùng màu và chữ của phong cách hiện hành, nền trong suốt. Giữ trống tâm ngắm, vùng sơ cứu và phụ đề. Kiểm ảnh sáng/tối, mọi phong cách, 720p/1080p/màn rộng, ADS, camera chết và quan sát. Chơi 5 phút mỗi chế độ offline và cả hai vai co-op. Đạt khi không chồng chữ, nhấp nháy hay lộ thống kê trước kết quả.

## 7. Giảm giật và chọn cách kết nối — A1

[Đo cục bộ và thử A/B](NETWORK_STAGE7.md). B chưa đạt 7.5, chỉ bật với --net7. Giữ kết nối cũ. Chờ Radmin hai máy.

- [ ] 7.1 Tách thử LAN trực tiếp, Radmin hiện dùng và một mạng riêng thay thế như Tailscale hoặc ZeroTier. Với mỗi đường ghi khả năng kết nối trực tiếp/chuyển tiếp nếu biết, độ ổn định, cài đặt, chi phí, giới hạn, quyền riêng tư và yêu cầu tường lửa. Đo riêng lúc 2 và 5 người, khi bật/tắt bộ đàm và nhạc. Chỉ chọn sau khi có kết quả thực tế.
- [ ] 7.2 Nếu host chậm, đo thời gian tạo gói bot, kích thước và nhịp phát, thử chia lịch, giảm dữ liệu lặp và tách sự kiện cần đảm bảo khỏi vị trí thay đổi nhanh. Kiểm gói muộn không hồi sinh nhân vật hoặc lặp phát bắn.
- [ ] 7.3 Nếu client bị giật khi tự chạy, thử dự đoán đầu vào và đối chiếu lệnh đã xử lý. Giới hạn hiệu chỉnh sát tường, cầu thang, thang đứng và nhân vật. Host xác nhận va chạm, đạn, sát thương, hồi máu, vật phẩm.
- [ ] 7.4 Với đồng đội và bot, dựng thân, đầu, hướng, nhịp bước và tư thế theo cùng mốc. Thử đệm thích ứng, hạn chế đoán vượt góc khuất, đo mức trễ tăng thêm. Đặt lại lịch sử khi hồi sinh, đổi map và thay người cùng ô.
- [ ] 7.5 Giữ phương án khi p95 sai số và giật giảm ở cả hai nhóm, thời gian phản hồi và độ trễ quan sát trong ngưỡng đã duyệt, không xuyên tường, không mất tiếng hoặc bắn sai. Lưu cách quay lại mạng cũ và ma trận phiên bản tương thích.
- [ ] 7.6 Kích hoạt sớm khi nhiều lượt đổi chủ vẫn tái hiện giật, mất kết nối hoặc không vào được qua VPN. Đối chiếu LAN, thời gian CPU và thời điểm gửi/nhận để xác định phần cần sửa. Không chờ hoàn tất 1–6 mới tra cứu.
- [ ] 7.7 Tìm chuyên sâu trên Godot Forum, GitHub Discussions và diễn đàn mạng game quốc tế. Tra ENet jitter, NAT traversal, UDP relay, dedicated server, CGNAT. Lưu liên kết ca tương tự, phiên bản, cách họ thử, kết quả và giới hạn. Phân biệt lỗi kết nối ban đầu với giật sau khi đã vào trận.
- [ ] 7.8 Làm mẫu kết nối trực tiếp, qua máy chuyển tiếp hoặc máy chủ riêng theo bằng chứng. So p95, mất gói, chi phí, độ khó tham gia, quyền riêng tư và voice. Giữ nguyên giao diện Nhóm. Chỉ chuyển mặc định sau thử hai máy và có đường quay lại.

## 8. Menu, cài đặt và hướng dẫn — A3, B1–B3

- [ ] 8.1 Lập sơ đồ đường đi từ menu đến từng chức năng. Nhóm Chơi gồm Bài tập, Vượt ải, Nhiệm vụ, Đối kháng. Đưa Tạo và quản lý map, Thống kê, Cài đặt, Hướng dẫn vào vị trí dễ tìm. Khi đã chọn chế độ chỉ hiện thông tin cần quyết định, map, luật, số người và nút chơi.
- [ ] 8.2 Tổ chức cài đặt theo nhóm chuột và ngắm, di chuyển, chiến đấu, hình ảnh và HUD, âm thanh và bộ đàm, luật luyện tập. Dùng hàng có chiều cao tối thiểu, nhãn tự xuống dòng, danh sách cuộn riêng và thanh hành động cố định. Hiện phím trùng, nhấn một lần hoặc giữ, cách trở về mặc định.
- [x] 8.3 Đặt Hướng dẫn ở menu chính. Có mục bắt đầu nhanh và mục lục theo tác vụ. Nội dung đọc phím thực tế từ hồ sơ. Mỗi bài có việc cần làm, các bước, hình minh họa đúng phiên bản, cách nhận biết đã thành công và lỗi thường gặp.
- [x] 8.4 Soạn bài đầu tiên cho người mới gồm vào tập, chỉnh độ nhạy, chọn súng, lắp phụ kiện, ngắm và nạp. Các bài tiếp gồm tư thế, leo, sơ cứu, chia sẻ ống tiêm, nhặt súng, màn hình thương tích, tạo map, chế độ và mục tiêu từng map.
- [x] 8.5 Soạn hướng dẫn chơi cùng bạn qua hai vai. Chủ tạo, gửi IP/ID/cổng, khách nhập và vào. Giải thích Radmin, LAN, cùng phiên bản, 127.0.0.1, ID mạng khác ID phòng, bộ đàm, cam đồng đội và nghe nhạc. Thêm cách xử lý hết giờ, mất kết nối, lag và cách lấy báo cáo.
- [ ] 8.6 Mời người mới thử tự vào bài tập, đổi phím, tạo phòng, vào phòng, đọc thanh máu, nạp đạn rồi quay lại bản đồ đang sửa. Ghi thời gian, thao tác sai và nơi cần hỏi. Sửa điểm vướng rồi cho thử lại khi chưa được hướng dẫn miệng.

**Bản thử 8 • 27/12/2026** — Hình minh họa là sơ đồ phím và đường dẫn dựng từ hồ sơ. 8.1 và 8.2 đã có luồng chính, còn rà nhãn dài và mức dễ tìm với người mới.
- Chơi → Trường bắn / 360° → bài → bối cảnh → Bắt đầu. Chơi → Nhiệm vụ / Vượt ải → chọn map và cấp AI. Nhóm → Tạo phòng → Đối kháng PvP. Khách → Nhóm → Tham gia → chờ chủ.
- Thanh trên → Thống kê / Cài đặt. Hàng dưới → Huấn luyện viên / Hướng dẫn / Tạo & quản lý map. Cài đặt → Phím và tư thế → di chuyển hoặc chiến đấu. Trận và bot chứa luật tập.
- 8.6 thử độc lập từng tác vụ trên, ghi mỗi lượt theo mẫu “tác vụ | giây | thao tác sai | cần trợ giúp ở đâu | kết quả lần hai”. Chưa có người mới tham gia.

## 9. Map lớn, nhiều tầng và đông bot — A4

- [ ] 9.1 Đọc nguồn Anh, Trung, Nga và Việt ở danh mục dưới. Đánh dấu đề xuất chỉ hợp một renderer. Xác minh lại trong Compatibility của dự án. Ghi ngân sách CPU, GPU, RAM, VRAM và thời gian tải trên máy thật.
- [ ] 9.2 Dựng bản thử khối đơn giản gồm sân, ba tầng, hai cầu thang, một thang đứng, phòng kín, cửa, cửa sổ và hành lang. Cố định đường nhìn từ sân lên cửa sổ, phòng sang phòng, đầu thang, nhìn xuyên nhiều tầng và giao tranh. Đây là bài thử kỹ thuật trước khi làm tài sản đẹp.
- [ ] 9.3 Chạy riêng 5, 10, 15 bot rồi tăng dần đến ngưỡng máy chịu được. Mỗi mức đồ họa chạy cùng đường camera, seed, vị trí, số lần bắn và thời lượng. Đo bản xuất Windows, ghi 1% low, CPU, physics, GPU nếu có, draw calls, tam giác, VRAM, thời gian vào và khung >100 ms.
- [ ] 9.4 Lần lượt thử chia ô theo tầng, MultiMesh theo ô và vật liệu, LOD gần/xa, HLOD công trình, cắt tầm hiển thị, giảm số bóng và độ phủ trong suốt. Thử che khuất bằng tường, sàn kín và khối lớn. Đo bật/tắt từng kỹ thuật ở nhiều góc. Loại phương án làm chậm hoặc khiến vật cản biến mất sai lúc.
- [ ] 9.5 Đo tải nền, tái sử dụng tài nguyên, vẽ trước vật liệu sau màn tải và chi phí đi qua cửa. Giữ va chạm, hitbox, âm thanh, AI và luật công bằng khi ẩn hình ảnh. Kiểm bot không thấy qua sàn và không nghe chính xác tuyệt đối chỉ vì khác tầng.
- [ ] 9.6 Dựng đường đi theo tầng và lối nối, lưu đồ thị cho map cố định, đánh dấu dữ liệu cần xây lại khi đổi cửa hoặc hình học. Đo tìm đường, tầm nhìn, nghe, hoạt ảnh và gói mạng theo số bot. Giãn việc ít quan trọng theo nhóm, duy trì nhịp đạn và xác nhận hit.
- [ ] 9.7 Mốc đề xuất theo mục tiêu trước đây là 60 FPS, trung bình dưới 16,7 ms và không có khung giao tranh trên 100 ms. Ghi p95 và 1% low riêng. Nếu thất bại, báo số bot tối đa ở từng cấu hình và ba phần tốn nhất, dừng mở rộng để xử lý.

Đã đo 9.3 với 5/10/15 và thử một phần 9.1–9.6. 9.7 chưa đạt, chưa mở rộng.

## 10. Xây lại vật lý theo từng hệ — A5

Theo dõi ở [PHYSICS10.md](PHYSICS10.md). Đợt 10B đã đo dừng sát tường, thang bị chắn, camera hồi sinh, bốn nhãn bề mặt, vỏ, mảnh và khớp AFM. Bước cố định vẫn trong cảnh riêng. Còn kiểm trực quan, tải thực, âm thanh và Radmin hai máy.
- [x] 10.2a Tường 2 cm, sai số dừng dưới 1 mm ở 30/60/120 Hz.
- [x] 10.4a Thang đứng có người chắn trước hoặc trong lúc leo, kiểm quay lại và leo khi lối trống.
- [x] 10.5a Kiểm logic dấu đạn, giới hạn vỏ và mảnh, góc khớp và trạng thái ngủ.
- [x] 10.4b Hai đầu thang bị chặn, kiểm thoát khi một lối mở và tách dọc nếu đã chồng người.
- [x] 10.5b Kiểm ảnh camera quan sát, tín hiệu Master WASAPI và tải dựng hình thực 5 bot. Xem PHYSICS10.md mục 10C.
- [x] 10.6b Bãi Tiếp Vận Đông, Cân đối, ba lượt mỗi mức 10/15 bot. 5.394 khoảng khung đều dưới 16,67 ms. Xem PHYSICS10.md mục 10D.
- [ ] 10.6c Chưa truy được khung cũ 468,714 ms. Gói giới hạn CPU 55% chưa đạt 60 FPS với 15 bot. Chờ đối chiếu Radmin hai máy.

- [x] 10.1 Đọc mã di chuyển, terrain, va chạm, mô phỏng đạn, AFM và đồng bộ. Vẽ rõ chỗ nào dùng phép tính riêng, chỗ nào đi qua hệ vật lý Godot. Ghi đơn vị, thứ tự cập nhật, điểm phát âm, tần số và bên quyết định. Đọc tài liệu engine cùng thảo luận nước ngoài về rung camera, bước vật lý và khớp.
- [ ] 10.2 Lập cảnh đo có sàn phẳng, dốc, bậc, cạnh thấp, tường mỏng, trần thấp, cầu thang, thang đứng, vật thể chuyển động. Phát lại cùng chuỗi điều khiển tại 30/60/120 FPS. So quãng đường, chiều cao nhảy, thời gian tiếp đất, xuyên vật, tốc độ và trạng thái cuối.
- [ ] 10.3 Thử tách mô phỏng bước cố định và cập nhật hình ảnh. Kiểm nội suy hai lần, camera, đổi map và hồi sinh. So giải pháp hiện tại với mẫu Godot Physics hoặc Jolt ở cảnh độc lập. Ghi sai khác về khớp, tiếp xúc, CPU và khả năng giữ hành vi cũ trước khi quyết định.
- [ ] 10.4 Làm từng phần theo thứ tự đi/chạy, va chạm người, ngồi/nằm/lean, trượt, nhảy, leo, tiếp đất và ngã vào tường. Dùng cùng luật cho người và AI. Kiểm offline, host, khách, leo hụt, va chạm trần và khe hẹp.
- [ ] 10.5 Kiểm quỹ đạo, tốc độ, rơi, gió, tia quét giữa hai bước và vật chắn theo từng vật liệu. So điểm chạm, dấu đạn, âm thanh và thời điểm trúng ở hai máy. Sau đó thử vật rơi, vỏ đạn, khớp, ragdoll, giới hạn số đối tượng hoạt động và trạng thái ngủ.
- [ ] 10.6 Mỗi phần có cờ thử và đường hoàn tác. Bất kỳ thay đổi nào làm sai va chạm, bắn qua vật đặc, mất âm thanh, lệch hitbox giữa các máy hay tăng chi phí quá ngân sách đều phải tái hiện và sửa trước khi chuyển phần.

## 11. Học dựng hình và khớp trong Blender, cải thiện hình ảnh sau — A4, A6

- [x] 11A [Mẫu thùng có nắp](HINGE11.md), ba LOD, kiểm trục 1 m, chuyển đổi AFM, giới hạn bản lề, thử tia và thanh chắn. Đại ka đã duyệt mẫu thùng.

- [x] 11B [Mẫu khớp người AFM](RIG11B.md) chạy riêng, đã duyệt.

- [x] 11C [Cột sống, xoắn, tay đòn và tiếp đất](RIG11C.md) mẫu riêng, đã duyệt.

- [x] 11D [Đá, dốc ngang và cơ khí chịu tải](RIG11D.md) mẫu riêng, đã duyệt.

- [x] 11E [Ma sát và va chạm ngoài](RIG11E.md) mẫu riêng, đã duyệt.

- [x] 11F [Trượt độc lập, ngã và vật cản động](RIG11F.md) mẫu riêng, đã duyệt.

- [x] 11G [Bước cứu, ngã ngang, ragdoll và va đập](RIG11G.md) mẫu riêng, đã duyệt.
- [x] 11H [Ragdoll trong trận](RIG11H.md) người chơi và bot, đo 10 và 15 bot ngã đồng thời.
- [ ] Kiểm riêng khựng khi nguồn thay đổi, giao tranh dài và Radmin hai máy khi bạn online. Các mục dưới vẫn còn phần chưa kiểm.

- [x] 11.1 [Kiểm chuẩn AFM 11I](AFM11I.md). Blender 5.3.1, loader, trục, tỷ lệ, normal mặt, pivot mẫu 1 m và điểm neo hai bên. Godot headless đạt 12 mesh và 288 khung. Giữ Classic và sáu súng gốc. Hoãn Ultra và Radmin hai máy.
- [x] 11.2 [Mẫu thùng y tế](DETAIL112.md) dựng khối, silhouette, topology quanh khớp, UV, vật liệu, normal từ độ cao và 3 LOD. Có ảnh trước, bên, sau và góc trong game, kích thước, tam giác và số đo Cân bằng. Chờ duyệt mẫu. Normal chỉ dùng ở Blender.
- [x] 11.3 [Sơ đồ 9 nhóm](ANATOMY113.md), 18 tư liệu có giấy phép, trục thân, điểm tỳ, hướng gập, biên độ và phân bố khối lượng giả định. Đã chạy 432 pha ở Cân bằng. Mẫu 11.2 đã được duyệt. Chờ duyệt sơ đồ trước 11.4.
- [x] 11.4 [Chín rig mẫu 3D](RIG114.md). Mẫu 11.3 đã duyệt. IK ghi thành FK, hướng gập, xoắn, trọng số và giới hạn. 936 tư thế, kiểm trượt, lấn thân gần đúng và biến dạng trong biên độ mẫu. Chờ duyệt trước 11.5.
- [x] 11.5 [Năm mẫu cơ cấu](MECH115.md). 11.4 đã duyệt. Kiểm chặn, đảo chiều, khóa, âm thanh qua trạng thái phát, chủ xác nhận trên ENet nội bộ. Chưa tích hợp phòng chơi thật. Chờ duyệt trước 11.6.
- [x] 11.6 [Mẫu người Blender → AFM](RIG116.md). 11.5 đã duyệt. Giữ AFM cũ, tư thế riêng v1. Đối chiếu 129.024 vị trí đỉnh. Chờ duyệt mẫu trước khi nhân rộng. Không đưa động vật vào game.

## 12. Kiểm cuối và bàn giao

- [x] Đại ka duyệt 11.6. [Nghiệm thu cục bộ 12](REVIEW12.md) đạt 15 ca chức năng, gồm đổi chủ bằng tạo phòng lại. Hoãn Radmin hai máy và Ultra.
- [ ] Khép mục tiêu 60 FPS, kiểm lại p95 gửi gói và mic trên đường truyền thật khi có hai máy.

- [ ] Kiểm toàn tuyến từ menu, hướng dẫn, hồ sơ cũ, tạo/join, đổi map, tải, chơi, xem, kết quả và trở về nhóm. Kiểm ít nhất một map phẳng, một map có độ cao và Rừng Đêm. Thử hai máy thật, đổi host, phòng đầy và khách vào muộn.
- [x] Đã lưu so sánh hiệu năng, mạng và kết quả ca âm thanh, HUD, công bằng cùng hạn chế và hướng dẫn thử trong REVIEW12.md và TRANSFER.md.
- [ ] Chờ đại ka duyệt phạm vi phát hành. Khi có yêu cầu, đóng patch tích lũy từ Gói 1, kiểm cài mới, cài đè và hồ sơ. Ghi rõ thay đổi giao thức nếu có. Loại hồ sơ, cache, nhạc riêng và tài nguyên tải về khỏi commit.

## Danh mục nguồn khởi đầu

Đây là các nguồn đã tìm để bắt đầu đọc. Mỗi bước cần tiếp tục tra cứu và kiểm chứng trên phiên bản dự án. Ưu tiên số đo của AimForge khi quyết định.

| Chủ đề | Tài liệu và việc cần đối chiếu |
|---|---|
| 0–1, EN | [Snapshot Interpolation](https://new.gafferongames.com/post/snapshot_interpolation/) để thiết kế phát lại, so độ trễ với độ mượt. [Radmin VPN Help](https://www.radmin-vpn.com/help/) để kiểm mạng chung, kết nối trực tiếp và relay. |
| 2–5, EN | [Godot Using Containers](https://docs.godotengine.org/en/latest/tutorials/ui/gui_containers.html) để thử co giãn, cuộn và chia vùng. Đối chiếu API bản 4.8. |
| 6, EN | [Godot Optimizing 3D performance](https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html) để chọn thử nghiệm phân ô, vật liệu và vật che. |
| 6, 中文 | [优化 3D 性能](https://docs.godotengine.org/zh-cn/4.x/tutorials/performance/optimizing_3d_performance.html) là bản tiếng Trung của hướng dẫn Godot. Tra thêm bài thực nghiệm với từ khóa Godot 多层建筑 遮挡剔除 性能测试. |
| 6, RU | [Habr — Введение в оптимизацию](https://habr.com/ru/articles/878784/) để đánh giá gộp mesh theo vật liệu và ảnh hưởng đến việc loại bỏ vật khuất. |
| 6, VI | [Mức độ chi tiết của lưới](https://docs.300baicodethieunhi.com/godot/v4.7/tutorials/3d/mesh_lod.html) và [phạm vi hiển thị HLOD](https://docs.300baicodethieunhi.com/godot/v4.7/tutorials/3d/visibility_ranges.html) là tài liệu dịch 4.7. Cần đối chiếu loader AFM và bản 4.8. |
| 7, EN | [Godot Forum — Jitter Free Camera](https://forum.godotengine.org/t/jitter-free-camera-3d-guide/148067) để lập ca thử camera. [Using Jolt Physics](https://github.com/godotengine/godot-docs/blob/master/tutorials/physics/using_jolt_physics.rst) để rà khác biệt khớp và giới hạn. |
| 8, Blender | [Rigify](https://docs.blender.org/manual/en/2.81/addons/rigging/rigify.html) là nền tảng cũ cần kiểm lại. [Rig chó bốn chân](https://www.youtube.com/watch?v=bH0xkGflJ0k) và [Hinge Constraint](https://docs.blender.org/manual/en/latest/physics/rigid_body/constraints/types/hinge.html) dùng làm điểm xuất phát cho bài thực hành. |

- Đọc thêm trước giai đoạn 3–4: [Godot Pausing games](https://docs.godotengine.org/en/stable/tutorials/scripting/pausing_games.html), [AudioEffectCapture](https://docs.godotengine.org/en/stable/classes/class_audioeffectcapture.html). Kiểm lại trên Godot 4.8 của dự án.

**Cập nhật 9.7** Xem SCALE9_CPU.md. 5 bot đạt trung bình trong lượt cuối, p95 và 10–15 bot chưa đạt. Giữ giai đoạn 9 mở đến khi có trace thời gian chờ hệ thống.

## Giai đoạn 9 • Đo CPU và khung chờ Windows trên Kho 09

- Xem [SCALE9_WINDOWS.md](SCALE9_WINDOWS.md) cho 5 bảng, mỗi bảng 12 ca seed 915220. Mức Đẹp trước → sau trên cùng engine, 10 bot 26,85 → 22,72 ms, 15 bot 34,38 → 29,18 ms. Mẫu Release riêng lần lượt 18,94 và 23,86 ms. **Chưa đạt 60 FPS ổn định**.
- Tối ưu mã dùng chung terrain.gd, duel.gd, main.gd, combat.gd, bot_psyche.gd. Bổ sung tools/check9.gd và tools/windows9.ps1, tools/windows9.py. Kiểm tra hình học, flight_test, stage2_test, depot_test qua. ai_test.gd dòng 164 vẫn lỗi trượt cả trước và sau. Chưa đo Radmin hai máy.
- Lượt WCT cuối, q1 15 bot có 3 khung trên 100 ms. Mẫu 163 dài 1514,003 ms với 1425,797 ms trước cập nhật, 21,022 ms game. Có mẫu Wait/Unknown, chưa tìm ra tác nhân. Chưa xác nhận khắc phục khựng 1,76 giây. Cần phiên Windows cho phép WPR CPU/GPU để đối chiếu lịch luồng với Present, sau đó mới sửa và đo lặp. Giữ giai đoạn 9.7 mở, chưa tăng số bot mặc định.

## Giai đoạn 9.7 • Đối chứng điện nguồn và WPR

- [SCALE9_POWER.md](SCALE9_POWER.md) gồm 3 cặp đo và 3 lượt WPR CPU, Kho 09 seed 915220. Trung vị Cân đối 10 / 15 bot đạt 13,28 / 12,38 ms, p95 21,533 / 22,5 ms. Tiết kiệm 35,17 / 56,82 ms. Đã khôi phục gói fdb839b6-1392-4f59-a990-624076837b62. Không tự đổi nguồn khi chơi.
- duel.gd tránh quét va chạm hai lần nếu tọa độ trùng chính xác. tools/scale9.gd và tools/windows9.ps1 thêm --pair, đánh dấu SPIKE9 từ 500 ms, lưu PID/TID và giữ handle tiến trình. tools/trace9.ps1 đọc lịch chuyển luồng Windows x64. Chỉ dùng TID trong khoảng sống thực tế của game do Windows tái sử dụng mã luồng.
- check9, stage2_test và depot_test đều mã 0, gồm co-op nội bộ. Chưa thử Radmin hai máy. Hai khung 1493 và 1988 ms ngoài ETL. Phiên CPU thứ hai bắt được khung 285 ms chủ yếu tại draw, chưa đủ quy lỗi cho driver. Chưa đạt 60 FPS ổn định. Còn mở việc thu đúng khoảng khựng dài cùng ETW, khoanh vùng chi phí vẽ và AI. Không phát hành.

## Giai đoạn 9 • Kho 09 trên Cân đối, kiểm tra đổi nguồn

- [Bảng 38 ca](SCALE9_BALANCED.md). terrain.gd lọc ứng viên theo ô 1 m trên bản đồ phẳng tĩnh, giữ kiểm tra chính xác và thứ tự, quay về cách cũ khi vùng dò rộng. Dùng chung offline và co-op. tools/check9.gd 16.000 tia và điểm kiểm tra không lệch, stage2_test và depot_test qua kể cả co-op nội bộ. Chưa đo hai máy.
- 5 cặp trước / 8 cặp sau. Với 15 bot, trung vị AI 2,88 → 2,56 ms, p95 khung 11,409 → 10,18 ms. 3 cặp cuối không WPR, trung vị 6,76 / 7,86 ms với 10 / 15 bot, max 33,636 / 53,615 ms. Không có khung hơn 100 ms trong 11 cặp bản cuối. Vẫn có lượt p95 vượt 16,7 ms, chưa chốt ổn định.
- tools/trace9.ps1 thêm -RunDir lọc theo TID và thời gian lấy mẫu. tools/windows9.ps1 và tools/windows9.py đọc Kernel-Power 105 sau trận. Hai khung 1,307 và 1,263 giây ngay sau đổi AC chủ yếu chờ trước vẽ. Chưa xác nhận nguyên nhân 1,988 giây cũ, chưa sửa driver hay cấu hình nguồn. Đã trả gói nguồn cũ. Giữ giai đoạn 9 mở.

## Giai đoạn 9 • WPR dài và chuyển màn hình

- [Báo cáo WPR dài](SCALE9_WPR_LONG.md). tools/scale9.gd, tools/windows9.ps1 thêm -Soak, 3 cặp 3.600 bước, đánh dấu từ 500 ms. tools/report9.py và tools/windows9.py hỗ trợ ca dài. tools/trace9.ps1 đọc sự kiện DxgKrnl, PID và thời gian chờ. Không đổi gameplay, driver hay tài nguyên. ETL nằm ngoài repo.
- Khung dài 17:46:54 có WrResource 500,445 và 761,847 ms, SetDisplayMode về 60,02 Hz sau chuyển nguồn. Tắt MSI Center → Features → General Settings → Display Power Saver theo xác nhận, giữ cài đặt đó. Máy dùng pin có thể hao hơn. Đã khôi phục gói nguồn tiết kiệm ban đầu sau đo Cân đối.
- 10/15 bot, Kho 09 Đẹp, engine dự án, audio Dummy. Sau khi loại cặp có hai cửa sổ, 4/14.396 khung vượt 16,67 ms, max 21,407 ms, 1% low thấp nhất 70,6 FPS. Đạt mục tiêu trên bài này khi nguồn ổn định. Chưa kiểm chứng khi lại đổi nguồn, chưa xác định hết các lần khựng cũ, chưa thử bản xuất hoặc Radmin hai máy. Không phát hành.







## GĐ 12 — CPU, AI và mạng, kiểm tra tiếp trên Cân bằng
- tactics.gd và squad.gd tính bán kính gốc một lần mỗi âm thanh, vẫn tính riêng ảnh hưởng loa và ù tai. Chỉ thử tia cản khi có thể đổi quyết định nghe hoặc ù tai. Chọn đối thủ thụ động sau mỗi 50 ms hoặc khi đối thủ bị hạ. Khi bóp cò vẫn chọn ngay.
- combat.gd loại capsule nằm hoàn toàn ngoài mặt phẳng đứng của phép ngắm trước không gió, chừa biên 2 mm. Không đổi đạn bay có gió. tools/check_arc12.py tạo check_arc.gd trong bản sao review12 (truyền đường dẫn game). Godot 4.8 headless seed 915220, 6 súng, 24.000 ca tổng hợp không vật cản, trùng toàn bộ vùng và độ sâu, 5.305 trúng. HUD6_OK.
- coop.gd ghi cổng cùng vòng duyệt bot, đọc góc súng một lần, chỉ nối dữ liệu leo khi có. NET7_OK 2 và 5 người nội bộ, 5 bot, gói 860 byte, khách 2 khớp 60/60 mỗi ca. P95 khoảng cách gói bot 111,82 → 65,41 ms và 196,35 → 191,29 ms, p95 đóng gói mới 369/440 µs. Một lượt mỗi ca, chạy chung tiến trình ở gói tiết kiệm, không suy ra độ trễ Internet.
- Kho 09 theo REVIEW12.md, RTX 4050, 1280×720, seed 915220, q1, 3 lượt × 359 khoảng, 15 phát mỗi lượt. Nguồn Cân đối, đã trả gói cũ. Trung vị TB / p95 trước → sau, ms. 10 bot 19,39 / 28,897 → 18,81 / 28,596. 15 bot 21,61 / 39,553 → 25,27 / 35,258. Max mới 49,18 / 61,453, không khung >100 ms. 15 bot TB từng lượt 9,36 / 25,28 / 25,27. Trung vị process 18,44 ms, AI 9,85 ms, pose 4,02 ms. Chưa đạt 60 FPS. Cần đo xen kẽ A/B kèm xung CPU và tách chi phí di chuyển, tư thế trước khi quyết định phát hành. Chưa đo mạng 10–15 bot. Hoãn Ultra và Radmin hai máy. Dữ liệu reports/opt12. Chưa đóng gói.

## GĐ 12 — tối ưu CPU và bot, xem CPU12.md, reports/cpu12
- duel.gd, terrain.gd, map_geometry.gd giảm tính lại tư thế và truy vấn địa hình. Đã sửa lỗi trần thêm sau lập chỉ mục, chạy lại terrain đạt. AI 5 bot 3000 tick đạt. tools/launcher_soak12.gd dùng riêng bản sao.
- A/B 15 bot Cân đối 25,31 → 25,72 ms. Chỉ khi chọn nhóm lõi hiệu năng mới giảm rõ, trung vị ba lần 7,89 ms. launcher.cs và AimForge.exe đã cài tại E cho i5-12450H, --windows-cpu để bỏ chọn lõi, giữ AimForge-Original.exe.
- Bài dài q1 Kho 09 qua launcher, Cân đối, 10/15 bot 5,38/6,00 ms TB, 0/1 trong 3599 khoảng vượt 16,67 ms, max 13,915/20,725 ms. Tiết kiệm 15 bot ca ngắn 27,71 ms, chưa đạt. Đã trả gói nguồn ban đầu. Chờ thử trận thật, hoãn Ultra và Radmin hai máy, chưa phát hành.

## GĐ 12 — Rừng Đêm, nguồn Tiết kiệm
- Giữ nguồn Tiết kiệm theo yêu cầu mới. tools/prepare_forest12.py nhận thư mục game riêng từ review12, đặt FOREST12_COUNT bằng 5, 10 hoặc 15 rồi chạy AimForge.exe bản sao. tools/forest12.gd đo 20 giây gần trại, seed 915220, q1, RTX 4050, 1920×1001. Chỉ bản sao lặp cổng và vũ khí để tăng quân, giới hạn sát thương, giữ nhân vật sống. Không đổi nhiệm vụ gốc.
- reports/forest12 có CSV, log và trạng thái sạc. Một lượt hợp lệ mỗi mức. 5/10/15 bot TB 83,6/68,9/51,9 FPS, p95 18,86/22,84/40,97 ms, max 61,59/49,32/76 ms. Màn 144 Hz ở 5 bot và 60 Hz ở 10/15. Loại thời gian tải. Có bắn trả nhưng mức giao tranh khác nhau. Chưa đạt 60 ổn định. Lượt đầu trước yêu cầu giữ Tiết kiệm có mất nguồn sạc và khung 1,31 s, chưa đủ chứng minh quan hệ nhân quả. Hoãn Ultra và Radmin hai máy.

## 12.1 — Rừng Đêm, nguồn Tiết kiệm, Trung bình
- Giữ gói Tiết kiệm. heightfield.gd đọc trực tiếp ba đỉnh ô đã chặn biên. terrain.gd chia hộp tĩnh theo ô 4 m, lọc vật cản xoay theo ô 1 m, chỉ rút gọn bước trên đất trống khi thỏa độ cao bước. coop.gd phân pha 24 Hz khi rừng >5 bot, không tích dồn lịch sau khung chậm, loại ứng viên không thể thắng mục tiêu hiện tại, dùng chung bán kính gốc của âm thanh. forest_ops.gd dùng lại ánh sáng và bụi cây đúng điểm trong một khung. Tia nhìn từ bot và đạn vẫn xét riêng. 5 bot mặc định không đổi quân số.
- [Bảng chi tiết](reports/forest121/metrics.md). Bản sao launcher, 1920×1001, RTX 4050, seed 915220, 20 giây gần trại sau tải, F9 ghi sau vẽ. Một lượt gốc, các lượt trung gian và 3 lượt cuối mỗi mức. Trung vị FPS 10 bot 84,99 và 15 bot 68,22. p95 tương ứng 15,55 và 20,91 ms. 1% low 46,63 và 33,24 FPS. Max toàn bộ lượt cuối 46,15 ms. Chưa đạt 60 ổn định. Không tính màn tải. Lượt gốc 70,13 và 40,62 FPS, không kết luận mức tăng riêng của mã vì diễn biến khác nhau. Lượt trung gian 15 bot có 105 viên, 471 kiểm tra vật cản trong một khung 107 ms. Ba lượt cuối 15 bot ghi 26/4/4 viên bot, cần ép lại giao tranh nặng với lịch cố định.
- Chỉ bản sao thử tăng số bot, lặp súng/cổng và giới hạn sát thương. Chạy tools/review12.py trong thư mục riêng rồi tools/prepare_forest12.py với thư mục game của nó, đặt FOREST12_COUNT=10 hoặc 15 trước khi mở launcher. Lưu trace và log từng lượt. tools/report_forest121.py tổng hợp, tools/check_forest121.gd so 5000 mẫu chiều cao và di chuyển với quét đầy đủ, đạt. terrain_test và forest_test nội bộ đạt. heightfield_test vẫn lỗi dòng 114 (điểm dừng đạn) và 132 (độ cao khi chạy), tái hiện cùng hai dòng khi phục hồi bốn file cũ trong bản sao. Chưa xử lý hai lỗi đó. Chưa đo Ultra hay Radmin hai máy, chưa phát hành.
- Tham khảo [Godot CPU optimization](https://docs.godotengine.org/en/stable/tutorials/performance/cpu_optimization.html).

### 12.1 — Giao tranh chia phe, còn mở
- [Bảng đo và CSV](reports/split121/metrics.md). Bản thử riêng tools/prepare_forest12.py, FOREST12_COUNT=15 và FORCE_SPLIT12=1, tools/forest12.gd chia 8/7 theo slot, lặp cổng và súng, giảm sát thương trong bản đo. Rừng Đêm solo gần trại 20 s sau tải, 915220, Trung bình, Tiết kiệm, Godot 4.8 Compatibility RTX 4050. Tổng hợp tools/report_forest121.py với thư mục đo và --split. Dùng frame_us F9, không trộn với đồng hồ vòng lặp CAMP.
- coop.gd xét đối thủ cũ trước, giữ ưu tiên thứ tự khi bằng điểm, bỏ tính chiều dài chùm đạn chỉ phục vụ truyền mạng trong solo. duel.gd và solid_ray_grid.gd lọc hộp theo ô trước khi chọn mặt va chạm. forest_ops.gd bỏ truy vấn tán cây nếu kết quả không ảnh hưởng tầm nhìn. heightfield.gd lưu đỉnh cao nhất từng cụm 4×4 ô sau chỉnh cổng. Không giảm nhịp đạn. tools/check_split121.gd khớp 10.000 tia với quét hộp đầy đủ và địa hình tắt lọc, 2.654 giao địa hình, loại sớm 3.661.
- heightfield_test.gd qua toàn bộ headless. Hai lỗi ở kỳ vọng kiểm thử. Tách tia thẳng 7,24897 m và dây cung đạn 7,25295 m. Kiểm chân sát đất và camera theo pha chạy trước cập nhật, giữ dung sai 1 mm. Dời bot của phép đo đạn khỏi đường chạy trong test. Không đổi đạn đạo hoặc chiều cao nhân vật.
- Gốc 38,11 FPS (285 viên bot). Ba lượt cuối 60,31 / 61,52 / 42,51 FPS (172 / 153 / 264 viên). Trung vị p95 28,65 ms, 1% low 23,89 FPS. 1.585/3.286 khung vượt 16,67 ms, không khung vượt 100 ms, max 51,83 ms. Diễn biến khác nhau nên chưa cô lập mức tăng do mã. Lượt C trung bình AI 5,05 ms, pose 2,00 ms, đạn 2,75 ms, CPU viewport 4,67 ms, physics 1,41 ms. Không cộng các bộ đếm lồng nhau.
- Chưa đạt 60 ổn định. Tiếp theo cần phát lại cùng lịch bắn dày để tách chi phí cảm nhận, đạn và xương. Hoãn Ultra và Radmin hai máy. Chưa phát hành. Tham khảo [Godot CPU optimization](https://docs.godotengine.org/en/stable/tutorials/performance/cpu_optimization.html).

### 12.1 — Lịch bắn cố định, chưa đạt 60 FPS
- [Dữ liệu F9](reports/fixed121/metrics.md). Bản sao Trung bình 1920×1001 RTX 4050, Tiết kiệm, seed 915220. Dùng tools/prepare_forest12.py trong fixture như mục trước, đặt FOREST12_COUNT=15, FORCE_SPLIT12=1 và FIXED12=1 trước khi mở. tools/forest12.gd phát 18 loạt cách 1,08 s trong 20 s sau tải, mỗi loạt 15 bot và 2 phát người chơi, 1 shotgun và 16 carbine. Chặn khai hỏa tự do trong bản đo, bù trực tiếp vào hệ đạn nếu lệnh bị từ chối. Chỉ dùng kiểm tải. Vị trí, phân tán đạn và diễn biến không cố định. Đếm cột shot đủ 306 từng lượt. tools/report_forest121.py <thư mục đo> --fixed.
- duel.gd tính hướng nhìn một lần cho hai điểm, gộp cập nhật tư thế thân trước khi áp góc xoay, forest_ops.gd tra bụi cây theo ô, projectiles.gd lọc hộp trước truy cập trạng thái, định kiểu phép tính và dùng gió chung cho chùm đạn. Không giảm nhịp AI hay đạn.
- Một lượt gốc 38,97 FPS p95 44,55 ms. Sau 39,76 / 42,87 / 46,33 FPS, p95 trung vị 35,21 ms, 1% low 23,64 FPS, max 50,20 ms, 0 khung trên 100 ms. Trung vị AI 5,70 ms, pose 2,13 ms, đạn 1,52 ms, CPU viewport 4,89 ms. Không quy toàn bộ chênh lệch cho mã. Cần đo tách chi phí quyết định AI, di chuyển và gửi lệnh vẽ, còn thiếu 6,66 ms trung bình.
- Godot 4.8 headless flight_test, heightfield_test và forest_test nội bộ hai người Trung bình đạt, chưa kiểm hình ảnh thủ công. Hoãn Ultra, Radmin hai máy. Chưa phát hành. Tham khảo [Godot CPU optimization](https://docs.godotengine.org/en/stable/tutorials/performance/cpu_optimization.html).

### 12.1 — Đo sâu CPU, chưa đạt 60 FPS
- [Bảng đo, CSV và log](reports/deep121/metrics.md). Như lịch FIXED12 ở trên, tools/prepare_forest12.py chèn bộ đếm vào bản thử riêng. tools/report_forest121.py <thư mục đo> --deep. 306 phát mỗi lượt, 15 bot chia 8/7, Tiết kiệm, Trung bình, 20 s, seed 915220. Mốc deepBase 44,51 FPS, p95 32,70 ms, 218 lần trúng. deepHide chỉ dùng HIDE_RIG12=1 để loại hình nhân vật khi vẽ, draw calls 450 xuống 350, CPU viewport 4,80 xuống 4,49 ms, 43,36 FPS. Không ẩn bot trong game.
- terrain.gd dùng ô trống trên đồi, main.gd lọc người ở xa trước kiểm va chạm, coop.gd và duel.gd dùng lại góc nhìn, hướng nhìn và kết quả thấy mục tiêu trong cùng lượt suy nghĩ, giảm ghi transform. projectiles.gd loại đoạn không cắt hộp chuyển động trước khi xét từng chi. Nhịp mô phỏng giữ nguyên. deepA/B/C là lần sửa đầu. fastA/B/C là bản cuối 43,52 / 42,55 / 43,71 FPS, 297 / 314 / 320 lần trúng. Trung vị 22,98 ms, p95 34,62 ms, 1% low 24,58 FPS. Max 49,72 ms. Chưa chứng minh tăng FPS so với mốc đầu. Số trúng và diễn biến khác nhau.
- 190/2595 khung trên 33 ms. So với 404 khung đạt 60 FPS, trung bình AI 8,45 so với 1,35 ms, đạn 5,39 so với 0,83 ms, CPU viewport 5,01 so với 3,87 ms. Các nhóm đo lồng nhau. Cần phát lại cùng vị trí, hướng và va chạm, đo riêng truy vấn trước bắn, xử lý trúng và cập nhật hitbox. Không chuyển giai đoạn.
- Kiểm tra headless đạt tools/check_forest121.gd 5000 mẫu, flight_test, heightfield_test, forest_test nội bộ 2 người và tools/regression10.gd 20000 mẫu, 782 trúng, loại sớm 17197 không mất phát trúng. Chưa kiểm trực quan, Ultra và Radmin hai máy hoãn. [Godot tối ưu 3D](https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html).

### 12.1 — AI và đạn trong giao tranh dày, còn mở
- [Bảng và dữ liệu F9](reports/dense121/metrics.md). Cùng FIXED12, FORCE_SPLIT12 và FOREST12_COUNT=15 như trên, tools/prepare_forest12.py đo trong bản sao, tools/report_forest121.py <thư mục đo> --dense. Trại Rừng Đêm, seed 915220, 1920×1001, Tiết kiệm, Trung bình, RTX 4050, mỗi lượt 20 s sau tải, 306 phát. Một mốc gốc 43,41 FPS, p95 34,46 ms, 225 trúng. Ba lượt cuối 42,61 / 45,67 / 45,11 FPS với 299 / 283 / 267 trúng. Không coi khác biệt là tác động thuần của mã vì vị trí bot và số phát trúng còn thay đổi.
- duel.gd dùng lại kết quả kiểm đường bắn ngay trong cùng lần ngắm, giữ kiểm tra khi gọi độc lập. terrain.gd kiểm vùng trống trên toàn bước chạy trước khi lấy mẫu độ cao từng trục. ballistic_visuals.gd ngừng dò mặt va chạm khi tia đã dừng. projectiles.gd bỏ phép giao capsule ngoài khoảng cao của đoạn đạn trong hệ quy chiếu chuyển động. Giữ nhịp mô phỏng.
- Trung vị 45,11 FPS, 22,17 ms, p95 33,10 ms, 1% low 23,11 FPS, max toàn bộ 50,56 ms. 485/2667 khung đạt 16,67 ms, 178 trên 33 ms, không có khung trên 100 ms. Trong 178 khung này AI 9,43 ms (đi theo đường 3,18), đạn 4,71 ms (xử lý trúng 1,97 và dựng vùng trúng 0,73), CPU viewport 5,22 ms. Bộ đếm lồng nhau. Còn thiếu 5,50 ms trung bình, chưa đạt. Tiếp theo cần phát lại vị trí và các lần trúng giống nhau, đo riêng phản ứng sau trúng và chi phí mỗi lần cập nhật bot.
- Godot 4.8 headless đạt flight_test, heightfield_test, forest_test nội bộ hai người, tools/check_forest121.gd 5000 mẫu, tools/regression10.gd đối chiếu trực tiếp 20000 trường hợp với phép giao capsule, 782 trúng. Chưa kiểm trực quan, hoãn Ultra và Radmin hai máy. [Godot CPU optimization](https://docs.godotengine.org/en/stable/tutorials/performance/cpu_optimization.html).

### 12.2 — Đồng bộ co-op, đã chạy mô phỏng, còn mở
- Tạm gác 12.1 theo yêu cầu, chưa đạt 60 FPS. Giữ Tiết kiệm. Hoãn Ultra và Radmin hai máy.
- net_match.gd bật bù phần lẻ của chu kỳ gửi cho co-op, tối đa một lần gửi mỗi khung. net_motion.gd lọc 6 mẫu theo số thứ tự, giảm dự báo khi thiếu gói và xóa lịch sử khi dịch chuyển xa. net_pawn.gd giữ dữ liệu thô cho dự đoán máy khách cục bộ. Bật nội suy tư thế từ xa sẵn có cho người và bot, giữ nguyên cấu trúc gói và xử lý sát thương trên chủ phòng. replay7.gd giữ đối chứng cũ.
- [Kết quả replay122.gd](reports/net122/replay122.log). Mỗi dòng SIM gồm FPS chủ, loại nhân vật, bản 0 cũ / 1 thử net7 / 2 mới, rồi [số lượt gửi trong 30 s, p95 lệch vị trí hiện tại cm, p95 độ lớn sai phân bậc hai vị trí cm/khung²]. Trung vị 3 seed 915220–915222. Khách 60 FPS, bot mẫu 24 Hz, trễ một chiều 25–60 ms, cộng 90 ms mỗi gói thứ 37, mất ngẫu nhiên 3%. Đường chạy hình sin có đổi hướng. Độ giật tính cả gia tốc chủ động. Thay đổi nhịp gửi cũng thay đổi thời điểm gói bị mất.
- 47 FPS chủ gửi 705 lên 900 lượt, tăng khoảng 28% số lượt, chưa đo băng thông thực. Đồng đội giật 0,407 xuống 0,227, bot 0,914 xuống 0,522. Lệch tăng 38,11 lên 43,30 cm và 55,64 lên 66,67 cm. 60 FPS chủ, lệch giảm 116,75 xuống 42,57 cm và 155,85 xuống 67,11 cm. Bot giật 0,999 xuống 0,507, đồng đội tăng nhẹ 0,149 lên 0,169. Không kết luận hết giật.
- Godot 4.8 headless, [phòng nội bộ 2 và 5](reports/net122/local.txt) và [Rừng Đêm nội bộ](reports/net122/forest_test.log) đạt với Quality và Enemy quality 1 trong bản sao. Kiểm tra bộ đệm khi mất gói, gói cũ, tắt dự báo khi đi lên theo trục Y, qua góc ±179°, dịch chuyển và reset. Chưa kiểm trực quan, chưa đo cảm giác điều khiển cục bộ, ping hay băng thông hai máy. Tiếp theo đo pha dừng/đổi hướng sát tường và so sai lệch theo đồng hồ chủ. Tham khảo [Snapshot Interpolation](https://gafferongames.com/post/snapshot_interpolation/).

### 12.2 — Dừng gấp và rẽ góc, còn mở
- net_motion.gd bỏ mẫu trước khúc rẽ gắt, điều chỉnh dự báo ngang theo tốc độ và giới hạn vị trí hiển thị theo tường. net_pawn.gd và coop.gd truyền chiều cao, mặt đất cho đồng đội và bot từ xa. Không thay xử lý đạn, nhân vật cục bộ hoặc giao thức.
- [Bảng trước/sau và phương pháp](reports/corner122/metrics.md), [kiểm tra nội bộ](reports/corner122/local.txt). replay_corner122.gd chạy 30 lượt tường phẳng và hai lượt qua terrain, không phát hiện lấn tường ở bản cuối. Chủ 47 FPS, p95 lệch quay đầu đồng đội 72,92 → 43,02 cm, bot 77,76 → 62,19 cm. Độ giật p95 trên đường góc 1,452 → 0,961 và 1,475 → 1,157 cm/khung². Đường cong cải thiện ít hơn.
- Godot 4.8 headless, replay122, phòng nội bộ 2/5 và Rừng Đêm hai người Trung bình đạt. Chưa kiểm trực quan hoặc góc ghép phức tạp. Tiết kiệm giữ nguyên, 12.1 tạm gác, Ultra và Radmin hai máy hoãn. [Tham khảo đồng bộ trạng thái](https://gafferongames.com/post/state_synchronization/).

### 12.2 — Đường cong, góc ghép và leo
- net_motion.gd nhận biết độ cong từ hai đoạn ngang, chỉ tăng dự báo tối đa 12 ms khi bẻ hướng. coop.gd và net_pawn.gd truyền cờ leo sẵn có để tăng đáp ứng khi leo, bỏ đà ngược. Chỉ đổi hình ảnh từ xa. Tham khảo [Snapshot Interpolation](https://gafferongames.com/post/snapshot_interpolation/).
- Godot 4.8 headless, Tiết kiệm, cấu hình Trung bình. Chủ 47 FPS, trung vị p95 cm đồng đội / bot trên đường cong 41,919 → 40,903 / 66,406 → 60,938. Đoạn leo 47,214 → 39,680 / 50,024 → 41,758. Đổi chiều 43,020 → 43,021 / 62,188 → 62,188. Độ giật p95 trên cả tuyến ghép tăng 0,650 → 0,751 / 0,784 → 0,881 cm/khung², còn cần giảm.
- replay_complex122.gd ba vách, lên xuống, chủ 30/47/60/75/120 FPS × hai vai × seed 915220–22 và hai lượt terrain 47 FPS. Không lấn tường ở khung lấy mẫu, terrain dùng clear_body theo bán kính tròn. [Trước](reports/complex122/before.log), [sau](reports/complex122/after.log) theo thứ tự p95 sai số, giật, sai số đoạn leo, đoạn góc, vượt cao độ tối đa, số khung lấn. [Đường cong bản 2](reports/complex122/curve.log), [góc đơn](reports/complex122/corner.log), [depot_test đạt leo solo và co-op nội bộ](reports/complex122/depot.log).
- Chưa kiểm trực quan, chưa đo FPS dựng hình. Hoãn Ultra, Radmin hai máy và 12.1.

### 12.2 — Làm mượt chiều cao khi leo
- net_motion.gd giảm đáp ứng từ 33 xuống 18 khi leo từ xa, bù theo tốc độ dọc trong lịch sử gói, giảm bù sau 60 ms và ngắt ở 120 ms. Giới hạn giữa độ cao vừa hiển thị và độ cao mới nhất từ chủ. Không đổi giao thức, vật lý hoặc điều khiển cục bộ. Tham khảo [Snapshot Interpolation](https://gafferongames.com/post/snapshot_interpolation/).
- replay_complex122.gd thêm hai cột trước số khung lấn tường, lần lượt là p95 giật 3D và dọc riêng đoạn leo (cm/khung²). [Trước](reports/complex122/climb_before.log) và [sau](reports/complex122/climb_after.log), 30 lượt seed 915220–22 và 2 terrain mỗi bản, không ghi nhận lấn tường. Chủ 47 FPS, đồng đội và bot lần lượt giảm sai lệch leo p95 từ 39,680 xuống 37,683 cm và 41,758 xuống 39,814 cm. Giật dọc 0,508 → 0,468 và 0,702 → 0,469. Riêng 75 FPS đồng đội giật 3D đoạn leo tăng 0,661 → 0,689.
- [depot_test](reports/complex122/climb_depot.log) đạt thang và trèo solo, co-op nội bộ Godot 4.8 headless, Trung bình, Tiết kiệm. Chưa kiểm trực quan, FPS dựng hình hay Radmin hai máy. Ultra, 12.1 vẫn hoãn.

### 12.2 — Kiểm tra leo ở 75 FPS và ảnh từ máy khách
- net_motion.gd giới hạn thay đổi vận tốc nhỏ khi leo, giữ khả năng sửa sai lớn. net_pawn.gd ghép nền và độ nâng chân trước khi nội suy tư thế leo đồng đội từ xa, tránh bù hai lần ở mép sàn. Không thay giao thức. [Tham khảo](https://gafferongames.com/post/snapshot_interpolation/).
- replay_complex122.gd thêm ba cột p95 giật đầu leo, qua mép và xuống trước số khung lấn. [Trước](reports/complex122/split_before.log) và [sau](reports/complex122/split_after.log), mỗi bản 32 lượt, chủ 30/47/60/75/120 FPS, hiển thị mô phỏng 60 Hz. Chủ 75 FPS, p95 giật 3D đoạn leo đồng đội 0,689 → 0,556 và bot 0,678 → 0,556 cm/khung². Lệch p95 37,353 → 36,492 và 40,991 → 40,125 cm. Riêng dọc tăng 0,443 → 0,493 và 0,457 → 0,482. Không lấn tường ở khung lấy mẫu.
- tools/view122.gd chụp 10 ảnh từ máy khách Bãi Tiếp Vận Đông qua phòng nội bộ, RTX 4050 Trung bình, giới hạn render 60, Tiết kiệm. [Đồng đội](reports/complex122/ally120.png), [bot](reports/complex122/bot120.png), [tọa độ](reports/complex122/view122.log). Đồng đội mốc 90/120/150 từ 3,59/3,41/4,24 thành 3,71/4,06/4,24 m. Bot hạ thấp sau khi lên sàn, chưa tách tư thế AI sau leo. Ảnh rời không xác nhận độ mượt liên tục. [depot_test đạt](reports/complex122/depot_test.log). Hoãn Ultra, Radmin hai máy và 12.1.

### 12.2 — Dọc thang và tư thế trên sàn
- net_motion.gd giới hạn thay đổi vận tốc dọc hiển thị 15 m/s² khi đang leo và sai khác nhỏ, không ghìm khi đảo chiều. [Tham khảo](https://gafferongames.com/post/snapshot_interpolation/). 32 lượt replay_complex122, [trước](reports/complex122/split_after.log), [sau](reports/complex122/vertical_trial.log). Chủ 75 FPS, mô phỏng hiển thị 60 Hz, p95 dọc đồng đội 0,493 → 0,417 và bot 0,482 → 0,417 cm/khung². Tổng 3D giữ 0,556. Sai lệch leo đồng đội 36,492 → 37,222 cm, bot giữ 40,125. Không ghi nhận lấn tường.
- tools/view122.gd ghi RAM mỗi bước rồi xuất CSV, thêm --shots nếu cần ảnh. [Trước](reports/complex122/vertical_before.csv) và [sau](reports/complex122/vertical_after.csv), mỗi bản một trận nội bộ dựng hình RTX 4050 Trung bình, 195 khung mỗi vai. P95 lấy phần tử floor(0,95 × (n−1)) sau sắp xếp trị tuyệt đối sai phân bậc hai Y nhân 100. Khung 20–109 đồng đội 0,342 → 0,332, bot 0,634 → 0,600. Khung 110–130 bot giữ 0,776. Khung 131–194 bot 1,506 → 1,482 nhưng lệch Y p95 36,41 → 37,73 cm. Khung 150 sàn hai phía 2,59 m, bot chủ ngồi 100%, khách 81,5%, trọng số leo đều 0.
- [depot_test đạt](reports/complex122/vertical_depot.log). Bài dựng hình chạy cả chủ và khách với tick 20 ms và nghỉ 9 ms, không dùng để kết luận FPS chơi thật. Chưa xác nhận độ lặp lại ngoài mạng mô phỏng. Tiết kiệm giữ nguyên. Hoãn Ultra, Radmin hai máy và 12.1.

### 12.2 — Ngồi và đứng sau thang
- net_motion.gd giới hạn tốc độ và gia tốc đổi tư thế. coop.gd bù một phần độ gập chân vào thân bot trên nền ổn định. net_pawn.gd cập nhật độ cao mắt và chân đồng đội theo cùng nhịp. Chỉ hiển thị từ xa, giữ giao thức. [Tham khảo](https://gafferongames.com/post/snapshot_interpolation/).
- tools/view122.gd cho đồng đội ngồi ở bước 141 và đứng ở 161. Chạy python tools/seat122.py. So [gốc](reports/complex122/seat_before.csv) với [bản giữ lại](reports/complex122/seat_check.csv), mỗi bản 390 mẫu có dựng hình RTX 4050 Trung bình. Các CSV seat_trial, seat_spring, seat_final, seat_after là vòng thử trung gian. Đo bước 131–194, p95 lệch Y bot 35,291 → 29,472 cm, đồng đội 33,360 → 31,895. Độ trễ qua ngưỡng Y 3,85 m của bot khi ngồi 4 → 3 bước, đứng 4 → 4. Đồng đội ngưỡng 3,93 m giữ 3 bước cả hai chiều. Bước mô phỏng 20 ms. P95 giật dọc bot tăng 1,458 → 1,934 cm/khung², đồng đội 1,706 → 1,686. Bot tự chọn thời điểm nên chưa thể khẳng định cải thiện ổn định.
- [Leo và góc ghép](reports/complex122/seat_replay.log) 32 lượt, [depot_test](reports/complex122/seat_depot.log) đạt. Còn tối ưu giật khi đổi tư thế bot. Giữ Tiết kiệm, hoãn Ultra và Radmin hai máy.

### 12.2 — Hãm khi đổi tư thế sau leo
- net_motion.gd giới hạn vận tốc theo khoảng còn lại, thêm vận tốc đầu khi chênh tư thế trên 10%. coop.gd dịch cả tâm lò xo lẫn đích theo độ gập chân để không cộng hai lần. Đồng đội dùng chung seat_step qua net_pawn.gd. Chỉ hiển thị từ xa, giữ giao thức. [Tham khảo](https://gafferongames.com/post/snapshot_interpolation/).
- tools/seat_replay.gd đọc seat_check.csv, phát lại Y và độ gập chân máy chủ từ bước 130 ở 30 Hz, cập nhật hiển thị mỗi 20 ms. Mô hình rút gọn trên sàn phẳng, không có truyền mạng thật. So [cũ](reports/complex122/replay0.csv) / [mới](reports/complex122/replay1.csv) bằng python tools/seat122.py. Bot p95 lệch Y 23,306 → 22,128 cm, giật 2,133 → 1,893 cm/bước², ngồi 40 → 40 ms, đứng 60 → 40 ms. Đồng đội 37,076 → 34,337 cm, giật 1,686 → 1,662, cả hai chiều 80 → 60 ms.
- Phòng nội bộ có dựng hình RTX 4050, Trung bình, Tiết kiệm. [Gốc](reports/complex122/seat_check.csv) / [giữ lại](reports/complex122/seat_tuned.csv) 390 mẫu mỗi bản. Đo bước 131–194. P95 lệch Y bot 29,472 → 27,799 cm, đồng đội 31,895 → 28,013. Giật dọc p95 bot 1,934 → 1,752, đồng đội 1,686 → 1,662. Đỉnh tăng 2,389 → 2,906 và 1,687 → 3,001. Bot ngồi 60 → 40 ms, đứng giữ 80 ms. Đồng đội cả hai chiều 60 → 40 ms. Đo thời gian mô phỏng qua mốc Y, không phải ping. Bot tự chọn thời điểm khác nhau, chưa kết luận cả hai chiều đều nhanh hơn. Các lượt brake/residual/fast/onset là thử nghiệm, onset thiếu lần ngồi của bot.
- Còn giảm đỉnh giật, kiểm tra thêm nhiều lượt và mạng thật khi được phép. Hoãn Ultra và Radmin hai máy.
- Kiểm tra lại [32 lượt góc ghép](reports/complex122/tuned_corner.log) và [leo solo/co-op nội bộ](reports/complex122/tuned_depot.log) đạt.

### 12.2 — Giảm đỉnh giật khi ngồi, đứng
- net_motion.gd bỏ vận tốc cộng ngay bước đầu, giới hạn gia tốc theo tốc độ, tăng lực lúc đang đứng dậy rồi hãm. Chỉ hiển thị từ xa. [Tham khảo](https://gafferongames.com/post/snapshot_interpolation/).
- tools/seat_replay.gd phát cùng seat_check.csv qua 5 pha gửi 30 Hz, bước mô phỏng 20 ms. Dùng tools/seat122.py với peak0_0 đến peak4_1 (đuôi 0 cũ, 1 mới). [Bảng](reports/complex122/peaks.txt). Trung vị đỉnh giật Y bot 3,069 → 3,095 cm/bước², đỉnh xấu nhất 3,759 → 3,314; đồng đội 3,001 → 2,492. Bot đứng 80 → 60 ms ở 3 pha, 2 pha còn lại giữ 40 và 60 ms. Ngồi và độ trễ đồng đội giữ nguyên. P95 giật đồng đội 1,662 → 2,023, cần cải thiện.
- Trận nội bộ RTX 4050 Trung bình [cũ](reports/complex122/seat_tuned.csv) / [mới](reports/complex122/seat_peak2.csv), 390 mẫu/bản. Đỉnh bot 2,906 → 2,601, đồng đội 3,001 → 2,493. Bot đứng 80 → 40 ms, lệch p95 27,799 → 25,921 cm. Bot tự chọn thời điểm, không dùng riêng lượt này kết luận. seat_peak.csv thiếu đổi tư thế bot nên loại. [32 lượt góc](reports/complex122/peak_corner.log) và [depot](reports/complex122/peak_depot.log) đạt. Giữ Tiết kiệm, hoãn Ultra và Radmin hai máy.

### 12.2 — Tách thân, chân và nhịp gói
- net_motion.gd và coop.gd tách lọc độ cao thân bot theo nền khỏi độ gập chân. tools/seat_replay.gd và tools/seat122.py đối chiếu 5 pha, ghi từng phần. [Báo cáo và việc tiếp theo](reports/complex122/pose.md).
- Đỉnh giật trung vị bot 3,095 → 2,659 cm/bước². Trễ đứng trung vị vẫn 60 ms. Trận nội bộ RTX 4050 Trung bình, đỉnh giảm nhưng p95 và sai lệch tăng, chưa nghiệm thu. [32 lượt góc](reports/complex122/pose_corner.log) và [leo solo/co-op](reports/complex122/pose_depot.log) đạt. Giữ Tiết kiệm, hoãn Ultra và Radmin hai máy.

### 12.2 — Đo từ quyết định tới khung hình
- tools/probe122.py chỉ cắm đo vào bản sao reg121/game. Godot 4.8, RTX 4050, Trung bình, Tiết kiệm, phòng nội bộ cùng tiến trình. Gán mục tiêu ngồi/đứng theo lịch sau leo ở điểm quyết định low, 5 chu kỳ mỗi bản. Không đo suy nghĩ chiến thuật trước đó. Lưu sự kiện trong RAM. tools/stages122.py phân tích [4 lượt](reports/complex122/stages.txt). [Tham khảo bộ đệm](https://gafferongames.com/post/snapshot_interpolation/).
- stage_before → stage_height → stage_speed → stage_rise giữ lại. net_motion.gd và coop.gd dùng 0,47 m theo độ gập thân duel.gd thay cho 0,62 m của chiều cao va chạm. Chỉ thay hiển thị bot từ xa. Sau đó chỉnh riêng gia tốc ngồi, đứng và hãm. P95 sai lệch Y 25,78 → 22,03 → 23,92 → 18,69 cm. Đỉnh giật 3,817 → 1,617 → 2,594 → 2,369 cm/bước². P95 giật 2,223 → 2,369 giữa hai đầu.
- Trung vị đứng, bước 20 ms. Chờ lịch AI 1 bước, quyết định tới gửi 0, gửi tới nhận 0, nhận tới áp dụng đầu 0. Tới 50% trên chủ 2 bước, khách 5 → 4 bước, 95% khách 10 → 8. Gửi tới nhận đồng hồ thật 1,43 ms sau sửa (bao gồm xếp hàng), áp dụng mốc 50% đến frame_post_draw 18,17 ms gồm cả chờ của bài thử, không đo màn hình vật lý. Không cộng thời gian thực vào thời gian mô phỏng.
- [Góc ghép](reports/complex122/stage_corner.log), [depot](reports/complex122/stage_depot.log) đạt. tools/seat_replay.gd cập nhật bù chiều cao, pose?_1.csv là lượt mới. [Phát lại 5 pha](reports/complex122/stage_replay.txt) còn đỉnh 3,311, p95 giật tăng, cần giảm tiếp và thử gói dồn/mất. Hoãn Ultra, Radmin hai máy.

## Giai đoạn 13 — Máy chủ riêng Classic, thử nghiệm cục bộ

- Nhóm → Tạo máy chủ riêng khởi chạy Godot headless cùng thư mục. Trưởng phòng vào qua 127.0.0.1, khách dùng Tham gia phòng với IPv4 LAN/Radmin của trưởng phòng, cùng UDP, ID và mật khẩu. Nhóm → Tạo phòng Radmin cũ giữ chế độ vừa chơi vừa làm chủ. Không cần mở cả hai.
- dedicated.gd chạy vòng mô phỏng mục tiêu 60 Hz, tối đa bốn bước bù mỗi lượt, chờ sẵn sàng trước khi kết nối. Quyền điều khiển gắn với khách cục bộ xác thực bằng khóa phiên. Đóng phòng dừng máy chủ. room.gd, main.gd, map_library.gd, net_match.gd, pause_controller.gd, room_music.gd tách quyền trưởng nhóm khỏi thẩm quyền mô phỏng, dùng lại AI, đạn, thoại và chat Classic.
- Kiểm tra Godot 4.8 headless trên bản sao cô lập, Trung bình, giữ chế độ nguồn. dedicated_test.gd với --test và --test --legacy đều qua tạo phòng, khách vào, đổi nhận nhạc, chọn sân, Duel, nhận trạng thái, yêu cầu dừng, tiếp tục và đóng. group_ui_test bản đo Trung bình qua bài cá nhân, về nhóm, HUD nhiệm vụ và trace chế độ cũ.
- Một lượt mỗi kiểu, 3 bot cấu hình, seed phía thử 915220, 120 lần room.tick của trưởng phòng. Trung vị / p95 / max (ms) máy chủ riêng 8,215 / 15,395 / 24,357 và cũ 8,098 / 11,559 / 27,911. Thời gian mô phỏng tương ứng 2,43 và 2,00 giây. Đây là thời gian xử lý phía trưởng phòng, không đo FPS dựng hình hay ping. p95 cao hơn, chưa có bằng chứng mượt hơn.
- Còn mở: đo nhiều lượt cùng thời gian thực, tải và nhịp server 10–15 bot, kiểm tra trực quan, 5 người, reset, map tự tạo, mission trên server mới, chat và mic thật, phát nhạc, rớt kết nối. Hoãn Ultra và Radmin hai máy. Chưa phát hành.
- Tham khảo [Godot dedicated server](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_dedicated_servers.html) và [OS.create_process](https://docs.godotengine.org/en/stable/classes/class_os.html).

## 13B — Kết quả máy chủ riêng và phòng cũ
- Xem [SERVER13.md](SERVER13.md). Server nền ở ải kho 10 / 15 bot đo xấp xỉ 60 Hz sau chỉnh sửa, mỗi ca một lượt ngắn. Với 15 bot, khoảng cập nhật lớn nhất phía khách vẫn 100,25 ms.
- Cả hai kiểu phòng đều qua chat và gói PCM tổng hợp hai chiều ở sảnh, trong trận và khi dừng, tiếp tục, reset và đóng. Lượt 3 bot, p95 xử lý phòng tại chủ 8,585 ms riêng và 6,519 ms cũ. Chưa chứng minh máy chủ riêng mượt hơn phòng cũ.
- Còn mở kiểm tra dài, đo từng máy khách độc lập và kiểm tra cứu đồng đội. Chưa đo FPS dựng hình, mic/nhạc thật, Ultra hoặc Radmin hai máy.

## 13C — Ba tiến trình độc lập, localhost
- 10 bot, 40,51 s, 60,01 Hz. 1.214 khoảng cập nhật khách, p95 50,25 ms, max 70,40 ms, không có khoảng ≥100 ms.
- 15 bot, 40,70 s, 59,95 Hz. 1.219 khoảng, p95 49,70 ms, max 83,97 ms, không có khoảng ≥100 ms.
- Một lượt mỗi tải. Bài cũ chạy nối tiếp hai khách vẫn vượt 100 ms với 10 bot. Chưa kết luận cho FPS dựng hình, Radmin, các map khác hay đường truyền thật. Cần kiểm tra phản ứng và khớp bot sau chia nhóm 30 Hz, có thể thêm 16,7 ms. Vẫn giữ Tiết kiệm, Trung bình. Hoãn Ultra và hai máy.
- Mã sửa room.gd, main.gd, projectiles.gd, net_match.gd, coop.gd, dedicated.gd, dedicated_test.gd. Thêm split13.gd, trace13.py. Chi tiết trong SERVER13.md.

## 13.5 — Đã kiểm tra chức năng cục bộ, còn nghiệm thu âm thanh thực tế

- Sửa main.gd, room_voice.gd, room_music.gd, room.gd. Thêm chỉnh khuếch đại mic, truyền thoại tin cậy kênh 3, tăng bộ đệm, gộp dữ liệu nhạc trùng và dọn yêu cầu dừng của khách đã rời.
- comms13.gd, voice_test.gd. Thử 5 người cả hai kiểu phòng, 4 đầu nhận đều đạt 320/320 gói thoại mẫu đồng thời nhận WAV, hàng đợi không loại gói. Chat, tag bot, quyền chủ, thoại lúc tạm dừng, phím và lưu gain đã qua thử. Xem [SERVER13.md](SERVER13.md).
- Mic thật trước sửa có tín hiệu Intel yếu, 297/319 gói. Chưa kiểm chứng độ rõ bằng tai sau sửa. Còn thử nhạc dài, độ trễ khi mất gói và Radmin hai máy. Giữ Tiết kiệm, Trung bình và hoãn Ultra.

## Sau Huấn luyện viên 1–7 — bốn giai đoạn dự kiến, chưa triển khai
Số 8–11 bên dưới thuộc lộ trình huấn luyện, tách khỏi các đợt tối ưu cũ.
- [ ] 8. Học viện thực chiến. Đưa AI Duel, đường đạn và vật cản vào các bài ló góc trên nhiều địa hình. Đối chiếu tầm nhìn và sát thương với Duel, kiểm tra cả hai phía góc.
- [ ] 9. Phát lại 3D. Ghi pha giao tranh, tua chậm, xem hướng tâm và các mốc thấy địch, rê, ngắm, bắn. Kiểm sai lệch vị trí và giới hạn bộ nhớ.
- [ ] 10. Phân tích phong cách cá nhân. Phân loại sai lầm theo ngữ cảnh, nêu số mẫu và độ bất định, đề xuất bài tập rồi đối chiếu bằng kèo tuần.
- [ ] 11. Hiệu năng, đồng bộ co-op và phát hành ổn định. Đo 10–15 bot, kiểm chuyển động chủ và khách, thoại, tạm dừng, kiểm tra hai máy khi có lịch. Đóng gói và thử nâng cấp, hoàn tác.
Trước mỗi giai đoạn, tra cứu tài liệu, thử nghiệm, so sánh, sửa và báo cáo riêng. Bản thử Co-op 41 chưa chứa các tính năng dự kiến này.
