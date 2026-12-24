AIM FORGE 0.11   •   LAB V2   •   Windows x64   •   Godot 4.8   •   Ngoại tuyến + Phòng Online

CÁCH CÀI
Chọn một gói duy nhất. Thoát game trước khi giải nén.
• Đang dùng 0.11 — Giải nén AimForge-Lab-v2-Patch.zip bên cạnh AimForge.exe, chép đè
  lab.gd, main.gd, README.txt và HANDOFF.md. Giữ nguyên profile.cfg, maps và kho nhạc.
• Cài mới — Giải nén AimForge-Lab-v2-Win64.zip vào thư mục có quyền ghi rồi mở AimForge.exe.
Mở Tìm độ nhạy & góc nhìn. Bản Lab v2 có 3 bước, nút Ưu tiên và nút khóa FOV. Không chạy trực tiếp trong trình xem ZIP.
Khi chia sẻ, gửi gói Win64 gốc để tránh kèm hồ sơ cá nhân. Người nhận không cần cài Godot hay Blender.

PHÒNG ONLINE   /   2–5 NGƯỜI CHƠI + TỐI ĐA 5 KHÁN GIẢ
1. Cả nhóm dùng bản 0.11 và cùng mạng LAN hoặc cùng một mạng ảo như Radmin VPN hay ZeroTier.
   Nếu dùng map riêng, chủ phòng vào Chơi → Tạo & quản lý map, nhập JSON, kiểm tra và lưu trước.
   Đặt số giây mỗi trận tại Cài đặt → Bài tập trước khi tạo phòng.
2. Chủ phòng vào Chơi → Chơi Online / Phòng. Điền tên, ID, mật khẩu tùy chọn và cổng UDP
   (mặc định 27711). Chọn có cho khán giả vào hay không, rồi bấm Tạo phòng.
3. Gửi riêng cho bạn bè IPv4 của máy chủ trên mạng chung, cổng, ID và mật khẩu. Nếu sảnh hiện
   nhiều IP, chọn IP của LAN hoặc mạng ảo mà cả nhóm đang dùng. 127.0.0.1 chỉ dành cho cùng máy.
4. Bạn bè vào cùng mục, nhập tên riêng, ID, mật khẩu, cổng và IPv4 của chủ phòng. Muốn xem thì
   tích vai trò khán giả. Bấm Vào phòng. Mỗi người chơi ngoài chủ phòng bấm Sẵn sàng.
5. Chủ phòng chọn trong 5 sân, mẫu JSON Cảng Lam hoặc map đã lưu. Đổi map cần sẵn sàng lại.
   Khi có ít nhất 2 người chơi, tất cả đã sẵn sàng, chủ phòng bấm Bắt đầu. Khán giả không cần
   sẵn sàng và có thể vào giữa trận. Máy khách tự nhận và kiểm tra JSON, chỉ dùng tạm cho phòng.

LUẬT VÀ QUAN SÁT
• Đấu tự do, tối đa 5 người tính cả chủ phòng. Tất cả bắt đầu với ARC, 100 HP, 3 ống hồi.
  Người cuối cùng còn sống thắng. Hết giờ mà còn nhiều người thì hòa. Sau 4 giây trở lại sảnh.
  Online luôn bật sát thương. R nạp, H băng bó theo phím mặc định. Đợi nạp xong để đổi súng.
• Người bị hạ tự chuyển sang xem đến hết trận. Q / E lần lượt theo dõi người sống trước / sau
  từ vị trí mắt. V chuyển giữa theo dõi và bay tự do xuyên vật cản. Khi bay, dùng chuột xoay,
  WASD di chuyển, Space lên, C xuống, giữ Shift tăng tốc. Khán giả không thể gây sát thương.
• Esc mở menu tiếp tục hoặc rời trận. Thời gian vẫn chạy. Chủ phòng thoát sẽ đóng phòng.
  Ở sảnh, chuyển sang trang khác sẽ ngắt kết nối. Người chơi mới cần chờ trận kế tiếp.
• AI đối thủ chỉ có ở Cài đặt → Duel. Bot ms tại Bài tập vẫn chỉnh riêng thời gian phản ứng.

KẾT NỐI VÀ GIỚI HẠN
• Kết nối trực tiếp tới IPv4 của chủ phòng qua UDP. ID không tự tìm IP. Nếu không vào được,
  kiểm tra phiên bản, IP, cổng và quyền UDP đến của Godot trên mạng riêng ở máy chủ.
  Không cần mở cổng router khi các máy đã liên lạc trực tiếp được qua LAN hoặc VPN.
• Dành cho nhóm bạn tin cậy. Mật khẩu không được lưu vào hồ sơ. Lưu lượng trận đấu không mã hóa.
  Chưa có máy chủ trung gian, chuyển chủ, kết nối lại giữ mạng sống, chia đội hay bù trễ.
  Ping cao có thể khiến bước đi và kết quả bắn hiển thị chậm. Chế độ tập cũ vẫn chơi ngoại tuyến.

TỆP CẬP NHẬT PHÒNG ONLINE 0.11
main.gd, duel.gd, gear.gd, combat.gd, room.gd, net_match.gd, net_pawn.gd, online_test.gd,
HANDOFF.md và README.txt. Xem HANDOFF.md để kiểm tra từng phần.

HƯỚNG DẪN NGOẠI TUYẾN TỪ 0.10
• Cài đặt → Hiển thị → Đồ họa kẻ địch. Thấp dùng mẫu cũ. Vừa dùng Sentinel gọn nhẹ.
  Cao thêm vật liệu cho Sentinel. Ultra dùng giáp chi tiết. Theo môi trường tự khớp mức đồ họa chung.
• Trong Duel bật Nhận sát thương, giữ Shift sẽ thoát ngắm ngay. Thả Shift để ngắm lại.
  Khi chạy, cả người chơi và bot đều bắn kém ổn định. Đi bộ để giữ tâm tốt hơn.
• Khi bật sát thương, HUD ẩn hướng và khoảng cách của địch khuất tầm nhìn. Bot chỉ xác định vị trí
  chính xác khi nhìn thấy bạn. Tiếng chạy, bước đi gần, nạp đạn và bắn súng gợi ý khu vực tìm kiếm.
  Chiến thuật 1v1 và chia cánh khi nhiều bot vẫn hoạt động khi tắt nhận sát thương.
• Chơi → Tạo & quản lý map. Dùng Mẫu mới, Nhập JSON hoặc dán trực tiếp. Kiểm tra rồi Chọn cho Duel.
  Lưu bản mới tạo một bản riêng. Gỡ khỏi danh sách giữ nguyên tệp. Xuất JSON để gửi cho bạn bè.
  Ngoại tuyến, map tùy chỉnh dành cho Duel 360°. Bấm một bối cảnh có sẵn để trở về map gốc.
  Xem MAP_PROMPT.md và examples/harbor.json. Sao lưu cả profile.cfg, maps và music khi chuyển máy.

DUEL
• Chơi → Cài đặt → Duel. Chọn 1–5 bot. Tắt Tăng dần để duy trì quân số đã chọn.
  Nếu bật, mỗi lần hạ đủ số địch hiện tại sẽ tăng một bot, đếm lại từ đầu, tối đa 5.
• Giữ Shift khi dùng WASD để chạy. Đổi phím ở Điều khiển. Tiếng bước chân và thay đạn có hướng.
• Ác mộng giảm Bot ms còn 72% (tối thiểu 80 ms). HUD và CSV hiển thị giá trị thực tế.
• Bot vừa di chuyển vừa bắn, đổi súng theo khoảng cách và có thể nghiêng, cúi hoặc rút lui.
• Hạ cụm chắn kính V12 1,45×. Ultra có mũ, kính, túi đạn, áo giáp mới và dáng khập khiễng theo bên chân đau.

CÁC BÀI TẬP
• Chọn Tracking và Đấu súng 360°. Bạn đứng ở tâm sân, chỉ xoay góc nhìn và bám đầu bot hoặc bia cầu.
  Mục tiêu đổi độ cao, tốc độ, bán kính và hướng. Đứng cố định chỉ áp dụng trong Tracking 360°.
• Ở Peek và Tracking tự do, bot có thể khựng, nhử, đổi hướng hoặc rút sau chắn. Tốc độ trong
  Cài đặt → Bài tập thay đổi nhịp luyện tập. Trong bài đo sens, mọi mức thử vẫn được so trên cùng đường bia.
• Sân đo được giữ giữa các lượt. Đổi súng laser và đưa góc nhìn về giữa trong giây nghỉ giữa hai bài.
• Trong Duel, tay chân chuyển động theo bước chạy, quán tính và mức thương tật.

DUEL VÀ MÁU
• Cài đặt → Duel → Người chơi nhận sát thương. Mặc định bật, cũng đổi được trên màn Chơi.
  Tắt để tập miễn sát thương, bot vẫn có máu và hồi phục. Phát trúng của bot sẽ báo Bạn quá chậm.
• Hai bên bắt đầu với 100 HP, 3 ống. Đi 2,75 m/s hoặc chạy tối đa 5,6 m/s.
  Súng cùng loại dùng chung thông số băng, tốc độ bắn và thời gian nạp. Mỗi bot chọn súng độc lập.
• Trúng đầu hạ ngay. Mỗi phát trúng thân của P9, V12, ARC, L40 và S7 lần lượt gây 32, 22, 34, 48 và 72 HP.
  Tay nhận khoảng 57% sát thương thân, chân khoảng 68%. Mục Chỉ tính đầu dành cho các bài ngoài Duel.
• Trúng tay có 22% khả năng rơi súng, hoặc rơi khi sát thương trên một tay lần đầu đạt 32 HP.
  Sau 1,13 giây, người bị thương tự rút P9 bằng tay trái và bị khóa đổi súng. Băng bó xong tự cầm lại súng cũ bên phải. Chấn thương chân làm chậm và có thể gây khập khiễng.
• Nhấn H để hồi tối đa 45 HP và băng bó trong 2,35 giây. Trúng đạn sẽ ngắt thao tác. Chỉ trừ ống khi hoàn tất.
  Đổi phím ở Cài đặt → Điều khiển. Khi bị thương nặng bot tìm chỗ nấp để hồi phục nếu còn ống.
• Hết máu thì đối phương được một điểm. Khi đấu nhiều bot, bot bị hạ trở lại sau 1,68 giây, bạn giữ máu và đạn.
  Nếu bạn bị hạ hoặc đấu cố định 1 bot, cả hai bên trở lại với đủ máu, đạn và ống.
  Đồng hồ buổi tập vẫn chạy. Tỉ lệ chính xác được tính riêng bằng số phát trúng chia số phát bắn.

KHO NHẠC
• Mở Chơi → Kho nhạc hoặc Cài đặt → Âm thanh. Chọn Afterlight để nghe ngay, hoặc thêm nhạc của bạn.
• Dùng + Tệp trên máy hoặc dán URL HTTPS trực tiếp tới MP3, WAV hay Ogg Vorbis, tối đa 256 MB mỗi bài.
  Chỉ dùng tệp bạn có quyền sử dụng. Tệp trực tiếp được tải xong trước khi giải mã.
• Dán link HTTPS YouTube hoặc youtu.be. Trình duyệt mở trình phát YouTube, giữ tab mở và bấm Phát nếu cần.
  Phát tối đa 120 phút đầu, stereo qua trình duyệt. Link YouTube chỉ lưu ID. Loa 3D và giảm nhạc khi bắn dành cho tệp.
  Nếu video chặn nhúng hoặc yêu cầu đăng nhập, chọn video khác hoặc đăng nhập trong trình duyệt.
• Tệp nhạc đã thêm được sao chép vào thư mục music. Danh sách lưu trong profile.cfg. Nút Gỡ chỉ gỡ khỏi danh sách.
  Để chuyển sang máy khác, chép cả profile.cfg và music. Không chia sẻ chúng cùng bản phát hành công khai.
• Có nút lặp, chuyển bài, tua, chọn Stereo hoặc Loa 3D. Trong sân, âm thanh loa có hướng và đổi theo khoảng cách.
  F7 phát hoặc tạm dừng, F8 chuyển bài khi ở trong sân. Phím đã gán trong Điều khiển được ưu tiên.
• Kéo riêng thanh Hiệu ứng và Nhạc. Game tự giảm nhạc khi có tiếng súng, nạp đạn hoặc tín hiệu trúng.
  Phát nhạc khi muốn. Chỉ thao tác thêm URL cần mạng.

ĐỒ HỌA VÀ ỐNG NGẮM
• Chọn Cài đặt → Hiển thị → Đồ họa → Ultra • Chân thực để bật mức cao nhất.
  Cả 5 sân có bóng đổ theo hướng sáng, sương xa, cây, cỏ, hàng rào và vật liệu mới.
  Ultra ưu tiên hình ảnh với MSAA 8×. Lần đầu vào sân có thể mất thêm thời gian và FPS có thể giảm.
  Game giữ mức đồ họa cũ khi nâng cấp. Cài mới mặc định dùng Cân bằng.
• Vào Cài đặt → Vũ khí, chọn Loại súng rồi đổi Ống của súng. Mỗi khẩu nhớ một lựa chọn riêng.
  Có 6 kiểu từ thước ngắm cơ khí 1× đến ống chính xác 6×. Mục Ống laser dành riêng cho Tracking.
  Nạp đạn bằng R để xem tay rút băng, tiếp băng mới, đóng khóa và đưa súng về lại tư thế ngắm.
• Trong Duel, bot tính góc che theo vị trí đã thấy của bạn, giấu chân và hông rồi nghiêng phần thân trên.
  Khi bạn đổi vị trí, bot sẽ thu người nếu góc nấp bị hở. Lúc chạy đổi chỗ bot có thể lộ toàn thân.
• Mô hình, vật liệu và hoạt ảnh của bản này được dựng riêng cho AIM FORGE. Chơi được khi mất mạng.

LỊCH SỬ VÀ ĐỀ XUẤT
Vào Chơi → Tìm độ nhạy & góc nhìn → Lịch sử & đề xuất hoặc Thống kê → Lịch sử sens & FOV.
Game lưu 80 kết quả đối chứng gần nhất trong profile.cfg, gồm cấu hình gốc và mức thử, điểm và thời gian.
Chọn Xem tất cả để xem phiên khác game hoặc DPI. Chọn Chi tiết để xem điểm ở từng phần.
Đề xuất dùng kết quả gần nhất đủ dữ liệu và khớp thiết lập hiện tại. Phần chênh lệch cho biết nên
tăng hoặc giảm bao nhiêu sens và bao nhiêu độ FOV ngang. Với Minecraft, chênh lệch sens tính theo điểm %.
Nếu đã đổi sens hay FOV, chọn So lại với hiện tại để chạy riêng bước đối chứng với cấu hình đã lưu.
Mức cũ chỉ dùng để so lại khi khớp game, DPI và hệ số yaw tùy chỉnh. Muốn đổi, nhấn Áp dụng.
Bản 0.6 chỉ lưu kết quả cuối. Bạn vẫn xem được kết quả đó khi khớp game và DPI trước lần đối chứng mới.
Lịch sử chi tiết bắt đầu khi hoàn tất đối chứng trên 0.7.

TÌM ĐỘ NHẠY & GÓC NHÌN
1. Chọn Cài đặt → Chuột, kiểm tra đúng game, DPI của chuột và độ nhạy đang dùng.
   Minecraft Java dùng thang 0–200%. FOV là góc nhìn ngang theo độ. Không thay DPI giữa bài.
2. Vào Chơi → Tìm độ nhạy & góc nhìn. Có thể làm nóng trước khi đo, không lưu điểm làm nóng.
   Chọn Chiến thuật để ưu tiên vẩy gần và vừa, hoặc Tracking để ưu tiên hai bài bám.
   Valorant và hồ sơ chung CS2 / Apex mặc định giữ FOV hiện tại. Bấm FOV để mở khóa nếu chơi Apex.
3. Nhanh, Cân bằng, Chuyên sâu lần lượt đo 4, 8, 12 bia mỗi lượt hoặc 3, 6, 10 đoạn bám 2 giây.
   Trước phần tính điểm có 1, 2, 3 bia làm quen tương ứng hoặc một đoạn bám làm quen.
   Bắn từng bia, dùng mũi tên để tìm bia ngoài tầm nhìn. Ở bài bám, giữ nút bắn và rê laser theo bia.
4. Tìm sens dùng vẩy gần, vẩy vừa và xoay rộng. Game điều chỉnh khoảng thử theo hướng vẩy
   thừa hoặc thiếu, tối đa 3, 5, 6 vòng tương ứng với độ dài đã chọn.
   Nếu mở khóa, bước góc nhìn so FOV gốc với 90°, 100°, 110° và 120° theo hai thứ tự đảo nhau.
   Bia ngoại vi chỉ hiện 0,35 giây, xen kẽ bia gần. Bài bia nhỏ dùng biến thể của vẩy gần.
5. Đối chứng ẩn cấu hình. Mỗi cặp dùng chung chuỗi mục tiêu. Vòng sau đảo thứ tự hai cấu hình.
   Ngoài ba bài vẩy còn có bám mượt, bám đổi hướng và ngoại vi nếu FOV thay đổi.
   Esc hoặc chuyển cửa sổ sẽ tạm dừng. Tiếp tục để làm lại lượt đang dở.
   Lượt không thao tác trong phần tính điểm cần đo lại, kèm lượt ghép cặp khi đối chứng.
6. Xem Theo bài tập tại kết quả hoặc chi tiết lịch sử. Tập thích nghi vẫn có ba lượt tăng tốc.
   Chỉ khi nhấn Áp dụng, cấu hình mới được ghi. Có thể hoàn tác tại màn đo với cùng hồ sơ và DPI.

CÁCH ĐỌC ĐIỂM LAB V2
Bắn trúng được 40 điểm, thêm 30 nếu trúng ngay phát đầu, thêm tối đa 30 theo tốc độ.
Bắn trượt hết lượt được 0. Điểm bám là phần trăm thời gian giữ laser trúng bia.
Gợi ý đổi cần tăng ít nhất 2 điểm trên thang 100 và cận dưới khoảng bootstrap ghép cặp 95%
lớn hơn 0 sau 2.000 lần lấy mẫu. Nếu chưa đạt cả hai điều kiện, game khuyên giữ cấu hình gốc.
Khoảng này phản ánh dữ liệu của phiên. Nên đo lại hôm khác. Lịch sử cũ giữ cách tính của bản cũ.
Quy đổi cm/360° tại cùng DPI áp dụng cho thao tác xoay ngang khi chưa ngắm.

ĐẤU PHẢN XẠ
Chơi → Duel. Chọn Trường bắn để giữ vạch chắn hoặc Đấu súng 360° để di chuyển khắp sân.
Mỗi sân Duel có sẵn có 20 chỗ nấp và 5 cửa mỗi đầu. Bot chọn đường theo A*, ghi nhớ vị trí cuối cùng đã thấy,
nghiêng trái hoặc phải, chờ ở góc và thay đổi cự ly. AI theo luật chạy ngay trên máy, không cần dịch vụ mạng.
Cài đặt → Duel → AI đối thủ thay đổi độ lệch và nhịp cập nhật điểm ngắm. Dễ, Cân bằng, Khó hoặc Ác mộng.
Bot ms từ 100 đến 2000 quyết định thời gian phản ứng sau khi bot kê súng và có đường ngắm.
Bạn có thể đổi hướng để tránh đạn hoặc nấp kín để ngắt ngắm. Bot vẫn quan sát khi bạn quay lưng.
Mỗi phát được kiểm tra theo đường đạn và vật chắn. Thời gian Bot ms tính tới phát đầu của loạt bắn.
Thời gian phản xạ tính từ khi nhìn thấy mục tiêu đến phát trúng. Trượt vẫn tính vào số phát để đo độ chính xác.
Lịch sử cũ giữ nguyên. Xuất CSV để xem bot_shots, late (số phát bot bắn trúng), reaction_samples, best_lock_seconds,
horizontal_fov, game, dpi, bot_ms và reaction_rule. Các lượt Duel cũ mang nhãn legacy hoặc hit_only.
Phiên Duel ngoại tuyến từ 0.10 dùng health hoặc invulnerable. Có thêm player_rounds, bot_rounds, dealt và received.

LASER VÀ VŨ KHÍ
Tracking tự trang bị laser. Giữ nút bắn và bám đầu bot hoặc bia cầu. Tia xanh và LOCK báo bám đúng.
Rời bia sẽ ngắt chuỗi. Thống kê lưu tổng số giây bám và chuỗi liên tục dài nhất.
Ở Flick, Peek, Duel, dùng phím ` để mở bảng súng, sau đó chọn bằng chuột hoặc số 1–5.
Con lăn chuyển trực tiếp. Esc đóng bảng. Đồng hồ lượt tập vẫn chạy khi bảng mở.
P9 có 15 viên, V12 có 32, ARC có 30, L40 có 12, S7 có 5. Mỗi súng giữ số đạn riêng trong lượt.
R nạp băng. Số băng dự phòng không giới hạn. Đổi súng trong lúc nạp sẽ hủy nạp.
Cài đặt → Điều khiển cho phép gán lại phím chọn súng và nạp đạn. Cài đặt → Vũ khí có Tự nạp đạn.
Nếu hồ sơ cũ đã dùng R hoặc ` cho thao tác khác, xem phím thay thế trong Điều khiển.

ĐIỀU KHIỂN VÀ HIỂN THỊ
WASD đi bộ, giữ Shift để chạy, C ngồi, Space nhảy, Ctrl + WASD nghiêng tự do, chuột 5 trái, chuột 4 phải.
Chuột phải ngắm, chuột trái bắn. SMG và Carbine bắn liên tục. Esc về menu trong bài tập thông thường.
Hiển thị → Đồ họa có Tốc độ (80%, tắt MSAA), Cân bằng (100%, MSAA 2×), Đẹp (100%, MSAA 4×)
và Ultra • Chân thực (100%, MSAA 8×).
Mặc định giới hạn 240 FPS. Đặt 0 để bỏ giới hạn. Có thể tắt hạt môi trường và chớp đầu nòng.
Chạy .\AimForge.exe --test rồi tìm AIMFORGE_TEST_OK trong forge.log để kiểm tra cài đặt.
