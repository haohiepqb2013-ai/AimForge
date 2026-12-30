## Giai đoạn 13B — Đo máy chủ riêng với 10 và 15 bot

Đột kích kho hàng, hai máy khách headless cùng một tiến trình, server riêng trên localhost. Godot 4.8, Tiết kiệm, Trung bình. Mỗi cấu hình một lượt trước và một lượt sau. Đo 180 bước server và 300 vòng xử lý hai khách. Không suy ra FPS đồ họa, độ trễ một chiều hoặc chất lượng Internet từ các số này.

| Bot | Phiên bản | Hz xấp xỉ | Server trung vị / p95 / max (ms) | Chủ xử lý p95 (ms) | Khoảng cập nhật bot tại khách p95 / max (ms) |
|---|---|---:|---|---:|---|
|10|Trước|54,6|13,94 / 23,12 / 59,58|14,30|56,44 / 124,83|
|10|Sau|60,0|8,50 / 15,55 / 20,39|10,11|45,25 / 63,95|
|15|Trước|49,5|18,03 / 26,56 / 74,39|16,71|61,62 / 154,58|
|15|Sau|60,2|9,42 / 13,66 / 35,42|10,74|51,51 / 100,25|

Hz dùng 180 chia cho thời gian từ đầu bước đầu tiên đến cuối bước cuối cùng, có sai số biên. Mục tiêu vẫn là 60 Hz. Khoảng cập nhật gồm cả thời gian hai khách chạy tuần tự, có thể gộp nhiều gói. Chưa xác định nguyên nhân riêng cho khoảng 100 ms. Không kết luận 15 bot nhanh hơn 10 bot.

- duel.gd giữ chuyển động khớp dùng tính trúng đạn, bỏ cập nhật rig hiển thị và shader sàn trên server riêng.
- coop.gd giảm tần suất phân vai và tìm đồng đội cần cứu xuống khoảng 10 Hz trên server riêng, bỏ xử lý giao diện, hoạt cảnh môi trường và vỏ đạn tại đó. Giữ bước mô phỏng đạn. Cần kiểm tra độ trễ phản ứng cứu đồng đội trong trận dài.
- room_voice.gd chuyển tiếp thoại tới các khách, tránh phát lại trên server nền.
- dedicated.gd, dedicated_test.gd và load13.gd thêm phép đo. Đặt AF_LOAD13 bằng 10 hoặc 15 cho riêng tiến trình kiểm thử, chạy Godot --headless --path . --script res://dedicated_test.gd -- --test trên bản sao. Dữ liệu ải nhân bản trong RAM, ARC ở 5 cổng, seed 915220 trước thiết lập. Không sửa missions.json. Để trống biến cho ca 3 bot kiểm tra chat, thoại giả lập và reset, thêm --legacy sau --test cho phòng cũ.

## 13B — Kết quả máy chủ riêng và phòng cũ
- Xem [SERVER13.md](SERVER13.md). Server nền ở ải kho 10 / 15 bot đo xấp xỉ 60 Hz sau chỉnh sửa, mỗi ca một lượt ngắn. Với 15 bot, khoảng cập nhật lớn nhất phía khách vẫn 100,25 ms.
- Cả hai kiểu phòng đều qua chat và gói PCM tổng hợp hai chiều ở sảnh, trong trận và khi dừng, tiếp tục, reset và đóng. Lượt 3 bot, p95 xử lý phòng tại chủ 8,585 ms riêng và 6,519 ms cũ. Chưa chứng minh máy chủ riêng mượt hơn phòng cũ.
- Còn mở kiểm tra dài, đo từng máy khách độc lập và kiểm tra cứu đồng đội. Chưa đo FPS dựng hình, mic/nhạc thật, Ultra hoặc Radmin hai máy.

## Giai đoạn 13C — Khoảng cập nhật bot trên máy khách

Đo trên bản sao cô lập, nguồn Tiết kiệm, cấu hình Trung bình, máy chủ headless và hai khách headless cùng máy. Giữ ải kho, seed khởi tạo 915220, ARC, chia đều 5 cổng. Chỉ trong bài đo tải, giữ người chơi thử sống để tránh kết thúc lượt. Các khách đứng yên, bot có bắn. Đây là phép đo nhận và áp dụng trạng thái, không đo thời điểm màn hình xuất ảnh hay ping WAN.

- Ở bài cũ tăng từ 300 lên 1.200 vòng, tái hiện 102,04 ms với 15 bot. Gói 447 → 448 đã cách nhau 96 ms tại cuối vòng server. Ở lượt có đo từng phần, 401 → 402 mất 108,91 ms phía server, 123,56 ms phía khách. Hai bước giao tranh liên quan mất 25,67 và 32,36 ms riêng phần xử lý combat. Chưa tách được thời gian Windows ngừng cấp CPU bên trong các bước đó. Lần trúng đầu cũng tốn 22,68–25,40 ms ở khâu đạn, không giải thích hết các đợt chậm muộn.
- Chuẩn bị bề mặt trúng đạn của người và bot khi nạp trận. Server riêng bỏ dựng hiệu ứng đạn, âm thanh trúng và vết thương cục bộ, giữ điểm va chạm và gói gửi khách. Chỉ làm nóng vẫn có lượt 15 bot chậm 174,2 ms.
- Server riêng từ 10 bot ở sân thường chia hai nhóm xen kẽ 30 Hz, cộng dồn thời gian. Điều khiển người chơi và mô phỏng viên đạn đã bắn giữ 60 Hz. Quyết định bắn, chuyển động và khớp bot có thể chậm thêm một bước 16,7 ms. Không thay lịch riêng ở rừng và bãi tiếp vận. Máy khách co-op từ 10 bot giãn khớp xa từ 12 m, vẫn cập nhật vị trí mỗi khung. Ưu tiên tư thế đầy đủ khi ngắm, leo, chớp nòng hoặc khung dài.
- Bài cũ xử lý hai khách nối tiếp, sau thay đổi 15 bot tối đa 81,47 ms, 10 bot vẫn có 3 khoảng từ 100 ms, đỉnh 135,88 ms. Không dùng thành tích của bài tách tiến trình để tuyên bố đã hết khựng mọi trường hợp.
- Tái lập trên bản sao với Godot 4.8 debug. Đặt AF_LOAD13 thành 10 hoặc 15, AF_FRAMES13 thành 2400 trong môi trường của lệnh. Chạy Godot --headless --path . --script res://split13.gd -- --test. Kết thúc mới ghi mảng đo. Dùng python trace13.py server_49738.log guest13.log trong thư mục nhật ký user:// với đường dẫn đầy đủ tới script. Ghép theo số thứ tự, chỉ trừ đồng hồ trong từng tiến trình. Thời điểm server là cuối bước đã flush, không phải timestamp trên card mạng.

## 13C — Ba tiến trình độc lập, localhost
- 10 bot, 40,51 s, 60,01 Hz. 1.214 khoảng cập nhật khách, p95 50,25 ms, max 70,40 ms, không có khoảng ≥100 ms.
- 15 bot, 40,70 s, 59,95 Hz. 1.219 khoảng, p95 49,70 ms, max 83,97 ms, không có khoảng ≥100 ms.
- Một lượt mỗi tải. Bài cũ chạy nối tiếp hai khách vẫn vượt 100 ms với 10 bot. Chưa kết luận cho FPS dựng hình, Radmin, các map khác hay đường truyền thật. Cần kiểm tra phản ứng và khớp bot sau chia nhóm 30 Hz, có thể thêm 16,7 ms. Vẫn giữ Tiết kiệm, Trung bình. Hoãn Ultra và hai máy.
- Mã sửa room.gd, main.gd, projectiles.gd, net_match.gd, coop.gd, dedicated.gd, dedicated_test.gd. Thêm split13.gd, trace13.py. Chi tiết trong SERVER13.md.

## 13.5 — Bộ đàm, nhạc, chat và quyền nhóm

Đã kiểm tra bằng Godot 4.8 trên bản sao cô lập, Trung bình, Tiết kiệm. Năm trạm logic trong cùng một tiến trình cục bộ. Với máy chủ riêng có thêm tiến trình headless. Các trạm dùng loopback. Không đo qua Internet hoặc Radmin hai máy.

- Với 4 người nhận, lúc bắt đầu chuyển WAV, lần lượt nhận 306, 300, 287 và 286 trong 320 gói thoại giả lập. Chuyển kênh ENet 3 sang truyền tin cậy giữ đủ 320 mỗi trạm nhưng một trạm loại 10 gói khi đưa vào hàng đợi. Tăng dung lượng AudioStreamGenerator từ 0,14 lên 0,26 s, vẫn nạp trước 40 ms. Trong lượt sau, cả phòng cũ và server riêng đạt 320/320 mỗi trạm, số gói bị loại 0. Đây là kiểm tra gói và hàng đợi. Khi mạng mất gói, chờ truyền lại có thể làm chậm tiếng, cần kiểm tra ở 13.7.
- Gộp người nhận cùng vị trí tệp vào một gói từ trưởng phòng đến tiến trình server. Server kiểm tra đăng ký trước khi chuyển tiếp. Kiểm tra WAV tạo bằng tín hiệu đơn, byte sau giải mã, phát, hủy nghe, đăng ký lại, ngừng chia sẻ, đường truyền trực tiếp ép bằng tín hiệu mẫu và dừng/tiếp tục. Chưa thử tệp thật trên 24 MiB hay nghe loa trực tiếp.
- Chat và thoại mẫu ở sảnh, trận và lúc dừng, đồng bộ tin trả lời khi tag bot. Kiểm tra chặn khách tự đổi map hoặc dừng trận, từ chối rồi chấp nhận yêu cầu dừng, chủ tiếp tục, dọn yêu cầu khi khách rời, đóng phòng. voice_test và lần mở lại kiểm tra phím, chế độ bấm và gain.
- Mic thật đã thử riêng bằng WASAPI trong phòng kín cục bộ, tắt đầu ra trên bus của tiến trình, không lưu âm thanh. Trước khi sửa, mặc định ghi nhận 384/384 gói toàn số 0. Lượt Intel hoàn chỉnh 7,752 s ghi nhận 297/319 gói, 95.040 mẫu vào hàng đợi, đỉnh hai bên 0,000824. Không xác định được độ rõ lời. Lượt đầu mặc định mất kết nối khi chờ, lượt đầu Intel ngừng sớm do giới hạn khung. Chưa thử lại thiết bị thật sau khi sửa. Không đổi profile hay mặc định Windows.
- Mở Cài đặt → Điều khiển → Bộ đàm và micro. Chọn mic, chỉnh khuếch đại từ −12 đến +30 dB rồi Xong và lưu. Mặc định 0 dB. Tín hiệu mẫu 0,000824 ở +24 dB đã qua ngưỡng chỉ báo. Nên bắt đầu thấp, giảm nếu có tiếng rè hay tạp âm.
- Tái lập trên bản sao Godot debug với --headless --path . --script res://comms13.gd -- --test và thêm --legacy cho kiểu phòng cũ. Tạo WAV thử trong music rồi dọn khi kiểm tra xong. Không dùng mic thật trong bài tự động. Chạy voice_test.gd với --test rồi --test --reload-voice trên cùng APPDATA thử.
