# AIM FORGE 0.11 · Phòng Online

Nhánh `aimforge-0.11` xuất phát từ `main` tại `9a9aa07e9ba0baa668877643f437a0b74f06c839`, cùng cây mã nguồn với 0.10. Dùng Godot 4.8 và GDScript. Giải nén Patch vào bản 0.10 khi đã đóng game hoặc giải nén Win64 vào thư mục mới. Giữ `profile.cfg`, `maps/` và kho nhạc cá nhân ngoài Git.

## Tệp thay đổi

| Tệp | Trách nhiệm |
|---|---|
| `main.gd` | Chỉ đặt AI đối thủ tại Duel. Giữ khóa `options/Bot level`, thêm nút Online, chuyển input và vòng lặp sang trận mạng. Kiểm tra hồi quy menu. |
| `duel.gd` | Tách hoạt ảnh thân, tay, chân để tái sử dụng cho đối thủ thật. Giữ va chạm và ray chung, bù độ cao chân khi nhảy. |
| `gear.gd`, `combat.gd` | Chuyển yêu cầu đổi súng, nạp đạn cho chủ phòng. Gắn đúng ống ngắm theo dữ liệu người chơi. Dùng lại Fighter và hitbox của Duel. |
| `room.gd` | Tạo và tham gia phòng, kiểm tra ID, thử thách HMAC theo kết nối, phân vai, giới hạn chỗ, sảnh, gửi map và đóng kết nối. |
| `net_match.gd` | Chọn điểm xuất phát liên thông, chờ tải, đếm ngược, nhận điều khiển, gửi trạng thái, camera, HUD, kết thúc trận. |
| `net_pawn.gd` | Tốc độ, góc nhìn, tư thế, đạn từng băng, sát thương theo bộ phận, băng bó, hoạt ảnh và âm thanh. |
| `online_test.gd` | Kiểm thử ENet trên loopback, gồm thử giới hạn và trận nhiều người. |
| `README.txt`, `HANDOFF.md` | Hướng dẫn người chơi, giới hạn và quy trình kiểm thử. |

**AI ngoại tuyến** — Chọn **Cài đặt → Duel → AI đối thủ**. Mục Bài tập giữ thời lượng và Bot ms. Đặt lại Bài tập không đổi độ khó. `duel.gd` đọc cùng giá trị 0–3 như trước. `tactics.gd` phân vai và xử lý nhận biết, không lưu độ khó riêng, nên giữ nguyên. Phòng Online không tạo bot.

## Mở phòng và chơi

1. Cả nhóm dùng cùng bản 0.11 và cùng mạng LAN hoặc mạng ảo như Radmin VPN hay ZeroTier. Trong **Cài đặt → Bài tập**, chủ phòng chọn thời gian. Nếu muốn dùng JSON riêng, mở **Chơi → Tạo & quản lý map → Nhập JSON → Kiểm tra → Lưu bản mới**.
2. Vào **Chơi → Chơi Online / Phòng**. Chủ phòng đặt tên, ID và mật khẩu tùy chọn, chọn cổng UDP từ 1024 đến 65535 (mặc định 27711), cho phép hoặc tắt khán giả rồi bấm **Tạo phòng**. Chia sẻ riêng IPv4 của máy chủ trên mạng chung, cổng, ID và mật khẩu cho bạn bè.
3. Mỗi khách nhập tên của mình và thông tin trên. Tích **Tham gia với vai trò khán giả** nếu chỉ xem rồi bấm **Vào phòng**. 127.0.0.1 chỉ hoạt động trên cùng máy. Nếu hết thời gian chờ, kiểm tra địa chỉ của card mạng đang dùng và quyền UDP đến của Godot trên mạng riêng bên chủ phòng.
4. Chủ phòng chọn một trong 5 sân có sẵn, mẫu Cảng Lam hoặc map đã lưu. Sau mỗi lần đổi sân, khách chơi phải bấm lại **Sẵn sàng**. Chủ phòng bấm **Bắt đầu** khi có 2–5 người chơi tính cả chủ phòng. Tối đa 5 khán giả ngoài số này, không cần sẵn sàng. Khán giả có thể vào giữa trận. Người chơi mới chờ sảnh kế tiếp.
5. Đấu tự do với ARC, 100 HP, 3 ống hồi. Online luôn bật sát thương. Giữ Shift để chạy, C ngồi, Space nhảy, chuột phụ nghiêng, Ctrl + WASD đổi hướng nghiêng. Dùng con lăn đổi súng, R nạp và H băng bó theo mặc định. Người sống cuối cùng thắng, hết giờ còn nhiều người thì hòa. Sau 4 giây phòng trở lại sảnh.
6. Khi bị hạ, tự chuyển sang theo dõi người còn sống. Dùng **Q / E** chọn người trước hoặc sau, **V** chuyển giữa góc nhìn từ mắt và bay tự do. Khi bay, dùng **WASD + chuột**, **Space / C** lên xuống, **Shift** tăng tốc. Góc nhìn theo dõi có zoom, không dựng tay súng của người đang xem. **Esc** mở menu rời trận. Thời gian vẫn chạy. Chủ phòng thoát sẽ đóng phòng.

## Giao thức và giới hạn

- ENetConnection trên IPv4/UDP. Kênh 0 truyền tin cậy cho sảnh, JSON, thao tác đơn và phản hồi phát bắn. Kênh 1 truyền trạng thái theo thứ tự, tối đa khoảng 30 lần/giây. Mỗi lượt có mã riêng để loại gói cũ. Một bản cập nhật 5 người đo được 896 byte trước phần đầu mạng.
- Chủ phòng gán danh tính theo kết nối và kiểm tra điều khiển, va chạm, tốc độ, nhịp bắn, lượng đạn, đường đạn và HP. Khách không gửi tọa độ tự chọn hay lượng sát thương. Khán giả chỉ nhận dữ liệu. Người đã bị hạ không thể bắn tiếp.
- Máy khách kiểm tra JSON bằng cùng trình nạp như ngoại tuyến, giữ trong bộ nhớ, không tự ghi vào danh sách riêng. Giới hạn 2 MiB. Chọn map có vùng đi lại liên thông đủ rộng cho cả nhóm. Vật cản vật lý trong schema v1 cố định. Cửa trang trí chuyển động theo đồng hồ trận chung. Chưa có vật cản vật lý di động trong schema này.
- Chỉ dùng trong nhóm tin cậy. Mật khẩu không lưu vào hồ sơ. Phiên chơi không mã hóa, chưa có chống gian lận chuyên dụng. Không có tìm phòng toàn cầu, relay, tự xuyên NAT, di chuyển chủ phòng, khôi phục phiên hay bù trễ. ID không thay thế IP. Độ trễ cao sẽ ảnh hưởng tới di chuyển và hit. Chưa thử trên hai máy vật lý hoặc WAN.
- Trận Online độc lập với lịch sử luyện aim. Thời gian nạp map tối đa khi chờ khách là khoảng 25 giây. Không chuyển nhạc cá nhân qua mạng.

## Kiểm thử nhanh

Dùng PowerShell từ thư mục dự án, với Godot 4.8 có hỗ trợ debug. Lệnh thứ hai chạy riêng, không cần mở cổng ra ngoài. Các bản đóng gói có thể dùng `.\engine\Godot.exe` thay `godot`.

```powershell
godot --headless --path . --log-file verify.log --quit-after 75 -- --test
godot --headless --path . --log-file online.log --quit-after 90 --script res://online_test.gd -- --test
```

- Kiểm tra log có `ROOM_SETTINGS_011_OK`, `AIMFORGE_TEST_OK` cho ngoại tuyến và `ONLINE_LOOPBACK_OK` cho ENet. Kiểm tra cả lỗi và assertion. Bộ kiểm tra mạng dùng UDP 31572–31573 trên 127.0.0.1 và nhiều phiên trong một tiến trình.
- Đã thử từ chối sai mật khẩu, tắt khán giả, chặn chỗ thứ sáu của mỗi vai trò, đổi map làm mất sẵn sàng, đồng bộ tư thế và nạp đạn, bắn trúng, hồi máu, tử trận, đổi camera, trả về sảnh, trận 5 người có khán giả vào sau và ngắt kết nối. Thử thêm hai tiến trình Godot độc lập trên cùng máy với Cảng Lam, cả hai vào trận, di chuyển và trở về sảnh khi hết giờ.
- Kiểm tra thủ công tiếp trên hai máy cùng mạng. Dùng tai nghe để đối chiếu hướng tiếng bước chân và súng. Thử người bị hạ trong trận ba người, xác nhận không thể tác động trận đấu và chủ phòng có thể mở lượt tiếp.

## Thiết lập ngoại tuyến và map kế thừa

Trong **Cài đặt → Hiển thị → Đồ họa kẻ địch**, chọn **Thấp** để dùng mẫu gốc, **Vừa** để dùng Sentinel với màu giáp đơn giản, **Cao** để thêm vật liệu chi tiết cho Sentinel hoặc **Ultra** để dùng operator. Mặc định **Theo môi trường** lần lượt khớp bốn mức đồ họa chung. Ánh sáng và bóng động vẫn theo môi trường. Tùy chọn áp dụng cho hình người. Bia cầu giữ nguyên.

Riêng phần thân Sentinel có 1.864 tam giác, so với 10.812 của operator và 1.300 của bot1. Các số này chưa gồm tay, chân hoặc vũ khí. Chưa đo FPS đối chứng trên máy người chơi.

Khi **Duel → Nhận sát thương** bật, Shift hủy ngắm ngay. Di chuyển nhanh tạo lắc và độ tản thực trên tia đạn. Bot chạy hạ súng, mất lợi thế zoom, vẫn có thể bắn từ hông. Khi tắt sát thương, game giữ hỗ trợ hướng và cách ngắm cũ. Các bài đo độ nhạy và Tracking không dùng luật chạy mới.

Bot chỉ lấy vị trí chính xác khi nhìn thấy. Sau khi mất dấu, bot nhớ điểm cuối và chuyển sang tìm kiếm. Tầm nghe danh định theo mét là 6 khi đi, 22 khi chạy, 52 khi bắn, lần lượt 12, 10 và 13 cho ba nhịp nạp. Vật cản giảm tầm nghe còn 55%. Bot nhận một khu vực ước lượng và vẫn phải có tầm nhìn trước khi bắn. Tắt âm lượng máy không vô hiệu hóa thính giác AI. Khi bật sát thương, HUD ẩn hướng, khoảng cách, máu và băng đạn của địch khuất tầm nhìn.

Phân nhiệm luôn hoạt động. 1v1 tăng thời gian giữ góc và đổi vị trí. Khi có đồng đội, bot chia cánh, giảm ưu tiên chỗ nấp và đường kết thúc trùng nhau. `tactics.gd` nhận ID từ hai danh sách để có thể gắn bộ quản lý đội sau này. Online 0.11 dùng đấu tự do giữa người chơi thật, chưa chia đội NvN.

## Tạo và sử dụng map

1. Mở **Chơi → Tạo & quản lý map**. Nhấn **Mẫu mới** để bắt đầu từ Cảng Lam hoặc **Nhập JSON** để chọn tệp. Có thể dán thẳng JSON vào ô mã. Đưa phần prompt trong [MAP_PROMPT.md](MAP_PROMPT.md) cho AI khác để sinh bố cục.
2. Nhấn **Kiểm tra**. Sửa lỗi được báo. **Lưu bản mới** giữ phiên bản cũ và chọn bản vừa lưu. **Chọn cho Duel** tự lưu nếu cần, quay lại màn Chơi để xem trước. Nhấn **Bắt đầu**.
3. Chọn map từ danh sách bên trái để dùng lại hoặc chỉnh sửa. **Xuất JSON** ghi ra tệp. **Gỡ khỏi danh sách** giữ bản sao trên đĩa. Chọn một trong 5 sân gốc để thoát chế độ map tùy chỉnh.
4. Bản sao nằm trong `maps/`, danh sách và lựa chọn nằm trong `profile.cfg`. Sao lưu cả hai. Không đăng hồ sơ, map riêng hoặc nhạc cá nhân lên GitHub.

Schema v1 dùng cho Online và Duel 360° trên sàn phẳng với hộp thẳng trục. Map chỉ chứa dữ liệu. Kích thước sân, số cửa và số vật cản thay đổi theo JSON. Một bot mỗi cửa, tối đa 5 bot cùng lúc. Trình nạp kiểm tra ngân sách hình học, kích thước 2 MiB và lưới 400.000 ô. Vật cản nên có khoảng trống đi lại ít nhất 2,5 m. Điểm nấp là gợi ý, cần bố trí vật chắn thật. Bóng và hạt phụ thuộc thiết lập hiển thị.
