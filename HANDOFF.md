# AIM FORGE 0.9 · Bản thử Windows x64

Nhánh thử `aimforge-0.9` dựa trên commit `a167841335f5b7a7f0b7317ff3747c612981cde3` đã gộp 0.8. Cây mã nguồn gốc trùng với `aimforge-0.8` tại `35f267b`. Dùng Godot 4.8 và Compatibility. Không cần cài Blender để chơi.

## Thay đổi đã ghép

| Tệp | Nội dung |
|---|---|
| `main.gd` | Tab Duel, tùy chọn lưu trong hồ sơ, Shift có thể gán lại, tốc độ đi và chạy, tâm kính 1,45×, HUD, tổng điểm, CSV và kiểm tra tự động. |
| `art/lens4.afm` | Dựng lại cụm đế và hai trụ phía trước trong Blender, nâng trục quang lên 0,157 trong hệ tọa độ mô hình. Kính 1,45× dùng chung giữa các súng. |
| `art/operator.afm`, `ultra.gd` | Dựng lại thân, mũ, tai nghe, kính, giáp, dây và túi đạn. Tách độ nhám, ánh kim và chi tiết vải, tăng bóng tiếp xúc trong Ultra. |
| `duel.gd` | AI di chuyển vẫn kiểm tra tầm nhìn, độ trễ, đường đạn và đồng đội. Thêm sai số khi chạy, cúi và nghiêng tránh đạn, ưu tiên tiếp cận khi đối thủ yếu và bắn khi rút lui. Chọn súng theo tầm, dùng độ phóng đại cho vùng quan sát và sai số. Chân đau chịu lực ngắn hơn, hông và thân chuyển sang chân lành. |
| `squad.gd` | Quản lý 1–5 bot, chia cửa, dùng chung bản đồ đường đi, giữ trạng thái từng bot và chỉ cập nhật người chơi một lần mỗi khung hình. Chọn mục tiêu gần nhất trên tia bắn. Điều phối hồi sinh, điểm và tăng n + 1. |
| `combat.gd`, `gear.gd` | Bán kính đầu 0,158 m và thân 0,194 m, khớp tay nhỏ hơn. Súng và băng độc lập. Khóa P9 tay trái sau rơi súng, trả súng chính khi băng bó xong. Phát đủ ba nhịp nạp đạn cho cả hai bên. |
| `radio.gd`, `sound/step.wav`, `sound/sprint.wav`, `sound/out.wav` | Âm bước chân và rút băng mới. Nguồn âm 3D gắn theo nhân vật. Giữ nguyên 5 tiếng súng, seat và rack. Tải tệp qua HTTPS từng khối 256 KiB xuống đĩa, giải mã tệp nhập trên luồng phụ. |
| `youtube.gd` | Nhận link YouTube, mở trình phát IFrame trên trình duyệt mặc định. Kênh điều khiển HTTP chỉ lắng nghe 127.0.0.1 trên cổng tự chọn, đường dẫn ngẫu nhiên theo phiên. Đồng bộ thời gian, trạng thái tải, phát, dừng, tua, âm lượng và chuyển bài. |
| `README.txt`, `HANDOFF.md` | Cài đặt, hướng dẫn sử dụng, kết quả kiểm tra và giới hạn. |

## Kiểm tra nhanh

1. Dùng gói Win64 giải nén riêng hoặc chép đè gói Patch lên một **bản sao 0.8**. Giữ nguyên các tệp khác trong `art` và `sound`. Mở AimForge.exe và kiểm tra nhãn V0.9.
2. Chọn Ultra, V12, kính 1,45×. Giữ chuột phải, nhìn qua nửa dưới kính. Đối chiếu điểm đỏ, vòng tâm và điểm trúng. Thử thêm kính 1,25×.
3. Chọn Cài đặt → Duel → 2 bot và bật Tăng dần. Thử 120 giây và miễn sát thương. Hạ 2 bot để tăng lên 3, hạ thêm 3 để lên 4, rồi thêm 4 để lên 5. Tắt Tăng dần, thử 3 bot và kiểm tra số lượng sau khi hồi sinh.
4. Thử Ác mộng với Bot ms 500, HUD hiển thị 360 ms. Quan sát bot đang di chuyển, né và đổi súng khi thay đổi khoảng cách. Chắn tầm nhìn phải ngắt ngắm. Đi WASD rồi giữ Shift, quay camera để nghe các hướng, bấm R sau khi bắn. Kiểm tra nhịp rút, lắp băng và kéo khóa.
5. Bật nhận sát thương. Thử trúng sát mép đầu, chân và hai tay. Khi rơi súng, thử đổi bằng con lăn và bảng chọn. Chỉ dùng P9 cho tới khi H hoàn tất. Trúng đạn khi băng bó phải hủy hồi. Sau hồi phục phải cầm lại súng cũ tay phải.
6. Trong Âm thanh, thêm tệp MP3, OGG hoặc WAV lớn hơn 32 MB. Thử thêm `https://youtu.be/of9sUvtd2vk?si=WhoUNV8hjmJVeJIw`. Giữ trang mở và bấm Phát trên video nếu trình duyệt chặn tự phát. Thử tua, F7, F8, đóng tab rồi kết nối lại.

### Tự kiểm tra

Chạy từ thư mục game với Godot 4.8 hoặc dùng launcher của gói Windows.

```powershell
godot --headless --path . --log-file verify.log --quit-after 70 -- --test
.\AimForge.exe --test
```

Kiểm tra `verify.log` hoặc `forge.log` tương ứng. Cần có cả `PREVIEW09_SQUAD_SPRINT_MOVING_FIRE_HANDOVER_MEDIA_OK` và `AIMFORGE_TEST_OK`, đồng thời không có ERROR, kể cả lỗi assert.

Đã chạy bộ kiểm tra Godot, kiểm tra bằng ảnh render V12 và bot Ultra. Mô phỏng bổ sung 20 tổ hợp bản đồ × độ khó với 5 bot, miễn sát thương, ghi nhận cả 5 loại súng và 886/1.492 phát khi di chuyển. Đã phát tệp WAV 37.044.044 byte qua máy chủ thử nội bộ, đổi sang MP3 và quay lại. HTTP điều khiển nội bộ trả 200. Đã mô phỏng thao tác trình duyệt, chặn tự phát, lỗi và mốc 7.200 giây.

## Giới hạn cần lưu ý

- Mỗi phía có 5 cửa. Giới hạn 5 bot để mỗi bot có một cửa riêng. Bot dùng AI theo luật, có thể chọn đường giao nhau. Khi chơi nhiều bot, hạ một địch chỉ hồi sinh địch đó. Nếu người chơi bị hạ, các bên cùng hồi sinh, giữ điểm và tiến độ tăng dần đến hết giờ.
- Ác mộng dùng 72% Bot ms, tối thiểu 80 ms. Ba mức cũ giữ Bot ms đã nhập. Cùng một loại súng có chung thông số đạn, thời gian nạp và nhịp bắn.
- Tệp âm thanh trực tiếp tối đa 256 MiB, cần đủ đĩa và RAM. Tải xong mới phát. YouTube phát trực tuyến tối đa 120 phút đầu qua trình duyệt ở stereo. Tệp nhạc trong game hỗ trợ loa 3D. Video có thể chặn nhúng, cần đăng nhập hoặc yêu cầu bấm Phát. Máy kiểm thử không phân giải được tên miền YouTube nên chưa nghe trực tiếp link mẫu hoặc chạy thử đủ hai giờ.
- Cần người chơi kiểm tra độ tự nhiên của dáng đi, hướng nghe trên tai nghe và FPS trên máy đích. Số liệu mô phỏng không phải phép đo FPS.
