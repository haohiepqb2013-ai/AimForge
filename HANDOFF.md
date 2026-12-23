# AIM FORGE 0.10 · Bản thử

Nhánh `aimforge-0.10` bắt đầu từ `d2458fc26fa456b6635fb6e63ae81857b8832799`. Cây tệp gốc trùng với bản 0.9 tại `4155ca8`. Dùng Godot 4.8, GDScript và Compatibility. Đóng game trước khi cập nhật. Giữ các tệp cũ trong art, sound và engine khi chép Patch vào thư mục 0.9.

## Thay đổi theo tệp

| Tệp | Phần đã triển khai |
|---|---|
| `main.gd` | Tách đồ họa địch, chọn map từ màn Chơi, khởi tạo sàn, thời tiết, giới hạn đi lại và vị trí xuất phát theo map. Thêm luật Shift, ADS, độ lắc, hướng đạn và kiểm tra tự động. |
| `art/sentinel.afm`, `ultra.gd` | Mẫu thân Sentinel mới dựng trong Blender. Dùng vật liệu chi tiết cho địch ngay cả khi hạ mức môi trường. |
| `combat.gd` | Độ lắc và sai số khi chạy dùng chung giữa hai phía, hồi sinh theo map, ưu tiên đường rút về điểm nấp, che thông tin khi mất tầm nhìn. |
| `duel.gd` | Trí nhớ thị giác, tuần tra, ngắm và bắn từ hông khi chạy, chọn vị trí chiến thuật. Tái sử dụng lưới A* và vật cản của map, cửa bốn hướng. |
| `squad.gd`, `tactics.gd` | Phân nhiệm theo danh sách ID hai phía. Chọn cánh và vị trí bắn khác nhau, hạn chế trùng đích. Phân phối tiếng động, dùng một tia đạn thống nhất để chọn bot và xét trúng. |
| `radio.gd` | Tiếng bước chân, chạy, thay đạn và tiếng súng có phạm vi nghe. Tọa độ loa lấy từ map. |
| `map_data.gd` | Đọc và kiểm tra schema v1, dựng hình theo cụm, kiểm tra lối đi từ cửa và điểm nấp, ánh sáng và bối cảnh. |
| `map_library.gd` | Soạn JSON, nhập, xuất, kiểm tra, lưu bản sao, phân trang, gỡ và chọn map cho Duel. |
| [MAP_PROMPT.md](MAP_PROMPT.md), [examples/harbor.json](examples/harbor.json) | Prompt tiếng Việt có quy ước trục, hướng cửa, đơn vị, kiểm tra trước khi xuất và mẫu Cảng Lam. |
| `.gitignore`, `README.txt`, `HANDOFF.md` | Bỏ qua thư mục map cá nhân, hướng dẫn cài và kiểm thử. |

## Đồ họa và cơ chế Duel

Trong **Cài đặt → Hiển thị → Đồ họa kẻ địch**, chọn **Thấp** để dùng mẫu gốc, **Vừa** để dùng Sentinel với màu giáp đơn giản, **Cao** để thêm vật liệu chi tiết cho Sentinel hoặc **Ultra** để dùng operator. Mặc định **Theo môi trường** lần lượt khớp bốn mức đồ họa chung. Ánh sáng và bóng động vẫn theo môi trường. Tùy chọn áp dụng cho hình người. Bia cầu giữ nguyên.

Riêng phần thân Sentinel có 1.864 tam giác, so với 10.812 của operator và 1.300 của bot1. Các số này chưa gồm tay, chân hoặc vũ khí. Chưa đo FPS đối chứng trên máy người chơi.

Khi **Duel → Nhận sát thương** bật, Shift hủy ngắm ngay. Di chuyển nhanh tạo lắc và độ tản thực trên tia đạn. Bot chạy hạ súng, mất lợi thế zoom, vẫn có thể bắn từ hông. Khi tắt sát thương, game giữ hỗ trợ hướng và cách ngắm cũ. Các bài đo độ nhạy và Tracking không dùng luật chạy mới.

Bot chỉ lấy vị trí chính xác khi nhìn thấy. Sau khi mất dấu, bot nhớ điểm cuối và chuyển sang tìm kiếm. Tầm nghe danh định theo mét là 6 khi đi, 22 khi chạy, 52 khi bắn, lần lượt 12, 10 và 13 cho ba nhịp nạp. Vật cản giảm tầm nghe còn 55%. Bot nhận một khu vực ước lượng và vẫn phải có tầm nhìn trước khi bắn. Tắt âm lượng máy không vô hiệu hóa thính giác AI. Khi bật sát thương, HUD ẩn hướng, khoảng cách, máu và băng đạn của địch khuất tầm nhìn.

Phân nhiệm luôn hoạt động. 1v1 tăng thời gian giữ góc và đổi vị trí. Khi có đồng đội, bot chia cánh, giảm ưu tiên chỗ nấp và đường kết thúc trùng nhau. `tactics.gd` nhận ID từ hai danh sách để có thể gắn bộ quản lý đội sau này. Hiện vẫn chỉ có một người chơi cục bộ. Chưa có kết nối mạng, máy chủ hay đồng bộ trạng thái NvN.

## Tạo và sử dụng map

1. Mở **Chơi → Tạo & quản lý map**. Nhấn **Mẫu mới** để bắt đầu từ Cảng Lam hoặc **Nhập JSON** để chọn tệp. Có thể dán thẳng JSON vào ô mã. Đưa phần prompt trong [MAP_PROMPT.md](MAP_PROMPT.md) cho AI khác để sinh bố cục.
2. Nhấn **Kiểm tra**. Sửa lỗi được báo. **Lưu bản mới** giữ phiên bản cũ và chọn bản vừa lưu. **Chọn cho Duel** tự lưu nếu cần, quay lại màn Chơi để xem trước. Nhấn **Bắt đầu**.
3. Chọn map từ danh sách bên trái để dùng lại hoặc chỉnh sửa. **Xuất JSON** ghi ra tệp. **Gỡ khỏi danh sách** giữ bản sao trên đĩa. Chọn một trong 5 sân gốc để thoát chế độ map tùy chỉnh.
4. Bản sao nằm trong `maps/`, danh sách và lựa chọn nằm trong `profile.cfg`. Sao lưu cả hai. Không đăng hồ sơ, map riêng hoặc nhạc cá nhân lên GitHub.

Schema v1 dành cho Duel 360° trên sàn phẳng với hộp thẳng trục. Map chỉ chứa dữ liệu. Kích thước sân, số cửa và số vật cản thay đổi theo JSON. Một bot mỗi cửa, tối đa 5 bot cùng lúc. Trình nạp kiểm tra ngân sách hình học, kích thước 2 MiB và lưới 400.000 ô. Vật cản nên có khoảng trống đi lại ít nhất 2,5 m. Điểm nấp là gợi ý, cần bố trí vật chắn thật. Bóng và hạt phụ thuộc thiết lập hiển thị.

## Kiểm thử

Chạy một trong hai lệnh từ thư mục game.

```powershell
.\AimForge.exe --test
godot --headless --path . --log-file verify.log --quit-after 75 -- --test
```

Mở `forge.log` hoặc `verify.log`. Cần đủ `CUSTOM_NAV_AND_PERCEPTION_OK`, `TEN_ADS_MOVEMENT_MAP_IO_ROLES_OK`, `AIMFORGE_TEST_OK` và không có ERROR hoặc assertion. Đã kiểm tra đọc và xuất JSON, tải lại danh sách, loại map bị chắn, một cửa quay ngang, nghe qua tường, khóa ADS, phân vai và hồi quy 0.9. Mô phỏng thêm 24 tổ hợp trên 5 sân cũ và Cảng Lam, 4 mức khó, có tiếng súng thử định kỳ. Tất cả đều có giao tranh.

Kiểm tra thủ công với tai nghe và chuột thật. Thử đi, chạy, nạp đạn sau tường rồi ló ra. Chuyển giữa 1 và 5 bot khi bật và tắt sát thương. So sánh Sentinel và Ultra ở cùng độ phân giải. Xác nhận map vừa lưu vẫn có sau khi đóng mở lại game.
