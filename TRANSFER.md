# AimForge — TRANSFER.md

## Bản mở đầu • Gói 1 • pack1

- Windows x64, Godot 4.8 OpenGL, giao thức 27. [Tải bản chơi](https://github.com/haohiepqb2013-ai/AimForge/releases/tag/pack1). Xem PLAY.md. Bản làm việc ở E:/đại ka test/AimForge, bản giải nén sạch ở E:/đại ka test/AimForge-Pack1/AimForge. Mở AimForge.exe.
- ZIP AimForge-Pack1-Win64.zip gồm 333 tệp, 89268268 byte. SHA-256 f67677214270e3e4129f7a6e6a0a0a5d8e179822df8c566bb0fdb87717ecc190. Giữ ZIP gốc bất biến. Kiểm tra ZIP và chạy headless bản giải nén đạt AIMFORGE_TEST_OK. Hai cửa sổ qua IP Radmin trên cùng máy vào Rừng Đêm 2 người 5 bot trước đóng gói. Chưa thử trên hai máy vật lý.
- Phát hành tiếp theo đặt VERSION.txt thành pack1-patch1, pack1-patch2... Dựng ZIP đầy đủ bằng python package_classic.py latest.zip từ bản triển khai có launcher và engine. Dùng python pack_patch.py pack1 1 AimForge-Pack1-Win64.zip latest.zip cho patch đầu. Với patch thứ hai dùng python pack_patch.py pack1 2 AimForge-Pack1-Win64.zip latest.zip AimForge-pack1-patch1-Win64.zip. Truyền mọi patch trước theo thứ tự lúc dựng. Người chơi chỉ tải patch mới nhất. Đã thử dữ liệu mẫu cho cả hai đường nâng cấp, kể cả hoàn tác. Nếu cần xóa tệp thì tạo Gói 2 đầy đủ với VERSION.txt là pack2, bắt đầu lại từ pack2-patch1. Cập nhật PLAY.md, README và TRANSFER trước khi phát hành.

## Hướng phát triển hiện tại

**Đại ka đã chốt chỉ phát triển bản cổ điển.** Dùng nhân vật AFM và sáu súng P9, V12, ARC, L40, S7, SG8. Không khôi phục NativeRig, skin Sketchfab, model súng thay thế, texture BC7 của chúng hoặc khu Kiểm tra dành cho các rig GLB. Tên nhánh bàn giao mang tính lịch sử và không đổi hướng phát triển này.

- Repo: `haohiepqb2013-ai/AimForge`. Nhánh tiếp nhận: `handoff/native-rig-20261225`. Kiểm tra HEAD trên GitHub trước khi bắt đầu.
- Giao tiếp bằng tiếng Việt, xưng đệ và gọi người dùng là đại ka.
- Giao thức phòng hiện hành là 27. Bộ đàm đồng đội và thoại bot tự phát xem mục Thoại bot tự phát. Xem mục Thoại bot tự phát ở cuối tài liệu.
- Engine: Godot 4.8, renderer OpenGL Compatibility. Ở Windows, bản đang chơi nằm tại `E:/đại ka test/AimForge`. `AimForge.exe` ở đó đọc project cùng thư mục. Thư mục triển khai không có `.git`; tiếp tục công việc Git trong checkout riêng. Kiểm tra diff trước khi chép mã vào bản đang chơi.

## Cách chạy

1. Lấy checkout sạch ở HEAD nhánh bàn giao rồi mở `project.godot` trong Godot 4.8, hoặc mở launcher sẵn có ở bản triển khai.
2. Dùng tài nguyên bản đồ, đạo cụ sân, AFM và âm thanh đã có. Bản cổ điển không cần tải thêm GLB nhân vật hoặc súng, không cần chạy bộ cài `import_visuals.py` hay các công cụ tái tạo rig và skin. GLB đạo cụ sân là một phần của bản đồ hiện có.
3. `visual_options.gd` buộc chế độ nhân vật và vũ khí về cổ điển kể cả với profile cũ từng bật GLB. `main.gd` dùng lại tên sáu khẩu cổ điển và đã bỏ đường vào khu Kiểm tra GLB.

## Phần cần giữ khi sửa

- Giữ phát triển nhân vật và súng trên đường AFM/cổ điển. Giữ gameplay hiện có, bản đồ, đạo cụ, ADS/FOV, âm thanh, co-op và dữ liệu người dùng khi sửa phần hiển thị.
- Các hồ sơ rig, script kiểm tra GLB và tài liệu trước mốc chuyển hướng chỉ có giá trị lịch sử. Không dùng chúng làm điều kiện để dựng hoặc xác nhận bản cổ điển. Muốn đối chiếu lịch sử, xem Git trước mốc chuyển hướng.
- Không commit profile, cache, nhạc cá nhân, hoặc tệp tài sản tải về. Cập nhật tài liệu này cùng mã mỗi lần đưa tiến trình mới lên GitHub.

## Kiểm tra hồi quy bản cổ điển

- Godot 4.8 chạy trên bản sao của bản triển khai ở ổ E, với dữ liệu thử đặt riêng. Chạy được cả headless và OpenGL Compatibility.
- **25/25 lượt kiểm tra** trên năm bản đồ Băng nguyên, Hẻm đá đỏ, Bến cảng, Phố đêm và Nhà kính. Mỗi bản đồ vào được Flick, Tracking, Peek, Sensitivity Lab và Duel, qua đếm ngược và bắt đầu lượt.
- **11/11 bản đồ JSON** đọc được và vào được Duel có bot, gồm bốn bản đồ mẫu và bảy bản đồ có sẵn ở máy. Bài kiểm tra tổng còn xác nhận lưu bản đồ mẫu, xuất, nhập lại và khôi phục lựa chọn sau khi tải lại thư viện.
- **6/6 khẩu** P9, V12, ARC, L40, S7 và SG8 dùng hình AFM, đổi được, vào ADS, bắn trừ đạn và nạp lại đầy. Bản sao chỉ giữ AFM và GLB đạo cụ sân cũng chạy qua cùng ma trận khi cấu hình thử bật lại các tùy chọn GLB cũ.
- Bài kiểm tra tổng có `AIMFORGE_TEST_OK` và không báo lỗi. `mission_test.gd`, `terrain_test.gd`, `coach_test.gd` và `online_test.gd` đều trả mã thoát 0. Online đã thử kết nối loopback và co-op trong cùng máy. Chưa kiểm tra kết nối giữa hai máy.
- Lần chạy đầu vướng quyền ghi `user://map_tests` khi lưu bản đồ thử. Chạy lại với `APPDATA` trỏ vào thư mục ghi được thì bước lưu, xuất và nhập đều qua. Không phát hiện lỗi gameplay cần sửa trong phạm vi kiểm tra này.

## Kiểm tra co-op hai cửa sổ

- Mở hai tiến trình Godot 4.8 trên cùng máy Windows, với hai cửa sổ OpenGL Compatibility và hai bộ dữ liệu thử riêng. Phiên khách vào phòng qua IPv4 của adapter Radmin VPN, cổng UDP mặc định `27711`.
- Chủ phòng chọn **Nhà xe 07, Lv 1** sau khi khách vào. Máy khách nhận đúng bản đồ và cấp độ, báo sẵn sàng. Hai phiên vào cùng lượt với hai người chơi và bốn bot.
- Với ARC, hai phiên đều ghi nhận từng người bắn một phát, đạn từ **30 xuống 29**, thấy trạng thái **đang nạp**, rồi về **30** khi nạp xong. Cả hai log có `COOP_TWO_PROCESSES_OK`.
- Phiên khách từ môi trường chạy lệnh ban đầu không vào được qua địa chỉ Radmin. Hai tiến trình mở trực tiếp trên desktop kết nối được. Không cần sửa mã game. Khả năng kết nối Radmin hoặc LAN giữa hai máy vật lý vẫn chưa được kiểm tra.

## Nhận diện đồng đội trong co-op

- Người chơi có băng tay và dấu lưng xanh lam, cùng bảng tên lấy từ biệt danh trong phòng, gắn ở ngực. Bảng tên quay theo thân nhân vật và bị vật cản che. Boss và bot dùng ngoại hình AFM hiện có.
- Đã kiểm tra tên và dấu hiệu trên máy chủ, máy khách và góc khán giả. Đã xem ảnh dựng bằng OpenGL Compatibility để căn bảng tên cao hơn phần tay cầm súng.
- Bộ kiểm tra Online và co-op chạy lại sau khi căn bảng tên đã qua kiểm tra đồng bộ SG8. Một lượt thử trước đó có viên đạn ghém đồng bộ đúng hướng nhưng mục tiêu còn 3 HP, nên bài khẳng định hạ gục trượt ở lượt đó.

## Nhận diện phe bằng băng tay

- Co-op dùng băng xanh lam ở bắp tay trái cho người chơi và băng đỏ cùng vị trí cho boss, bot địch. Phương án này thay bảng tên trước ngực và dấu lưng cũ.
- Duel Online 1 đấu 1 dùng băng xanh cho chủ phòng và đỏ cho khách. Màu của mỗi người giống nhau trên hai máy và ở góc khán giả.
- Godot 4.8 xác nhận đúng màu, đúng tay và không còn bảng tên trong cả hai chế độ. Bài thử có `DUEL_OPPOSITE_ARMBANDS_OK` và `COOP_LEFT_ARMBANDS_OK`.
- Băng xanh có một vạch sáng, băng đỏ có hai vạch sáng chạy quanh băng. Bài thử co-op và Duel 1 đấu 1 xác nhận số vạch trên máy chủ, máy khách và góc khán giả.
- Trong co-op, phím mặc định `T` mở camera mũ của đồng đội ở góc trên bên phải. Nhấn tiếp để đổi đồng đội hoặc tắt.

## Trèo vật cản và trang phục bot

- Bot AI từ Lv 1 đến Lv 5 có thể vượt tường thấp khi di chuyển. Bản đồ có địa hình dùng cùng kiểm tra khoảng hở, chiều cao và điểm đáp như người chơi. Bot không bắn trong lúc trèo, rồi tìm lại đường sau khi đáp.
- Có bốn phối màu bot mới trên mẫu AFM cổ điển gồm xanh đá, cát sa mạc, ô liu và xám than. Chế độ theo ải và ngẫu nhiên dùng bốn phối màu này. Co-op áp dụng phối màu qua dữ liệu bot hiện có.
- Godot 4.8 qua kiểm tra trèo của cả năm cấp AI, từ chối tường cao và điểm đáp thiếu khoảng trống. Bài thử Nhà xe 07 xác nhận bốn phối màu trên máy chủ, máy khách và góc khán giả. Bài thử Duel bản đồ mặc định có `MVP_VAULT_OK`.

## Chất liệu tay góc nhìn thứ nhất

- Hai tay và găng AFM dùng chất liệu riêng theo mục Đồ họa. Tốc độ giữ màu phẳng, Cân bằng thêm độ sáng theo mặt, Đẹp thêm hạt và vân vải, Ultra tăng chi tiết sợi và độ bắt sáng ở phần cứng của găng. Hiệu ứng ánh sáng đầu nòng vẫn đi cùng hai tay.
- Godot 4.8 OpenGL Compatibility đã kiểm tra cả hai tay của sáu khẩu trên cả bốn mức, gồm vật liệu được chọn và ánh chớp khi bắn. Đã đối chiếu ảnh trong game ở mức Đẹp và Ultra.

## Mẫu SG8 và phân cấp đồ họa

- SG8 trước đây lấy thân, bộ phận chuyển động và băng đạn của ARC rồi gắn thêm ống cùng gân bơm. Nay SG8 có thân thép, ốp màu đồng, nòng, bơm và hộp đạn riêng ở cả góc nhìn người chơi và góc nhìn thấy bot hoặc đồng đội. Mẫu tay AFM vẫn dùng điểm cầm hiện có.
- Tốc độ dùng màu phẳng. Cân bằng thêm sáng tối theo mặt. Đẹp có vân vải rõ hơn và bề mặt kim loại có hạt, vết xước mịn và phản sáng. Ultra có thêm chi tiết hình học trên thân và báng SG8, cùng chất liệu tay và kim loại chi tiết hơn.
- Godot 4.8 OpenGL Compatibility đã mở đủ sáu khẩu ở cả bốn mức, xác nhận SG8 có mẫu riêng, bắn trừ đạn và nạp lại từ 7 lên 8. Bài kiểm tra Duel xác nhận SG8 của cả người chơi và AI hoạt động, và bài thử Online đạt bước đồng bộ đạn SG8.
- Đợt chỉnh ngoại hình SG8 tiếp theo vát cạnh thân, báng và hộp đạn. Báng cùng ốp bơm dùng tông gỗ sẫm, thân là thép xám và chỉ giữ các điểm nhấn đồng nhỏ. Đã xem ảnh Ultra trong trận và kiểm tra lại cả bốn mức, mẫu góc nhìn thứ ba, bắn và nạp SG8.

## Cấu hình cơ bản và soi súng

- P9, V12, ARC, L40, S7 và SG8 có thân, báng hoặc tay cầm vát và dáng riêng theo từng khẩu. Người chơi, đồng đội và bot dùng cùng mẫu cơ bản với thước ngắm cơ khí 1×. Gỡ các phụ kiện gắn sẵn, ẩn chọn ống ngắm cho sáu súng và bỏ chấm đỏ khi ADS. Lưu lựa chọn ống ngắm cũ trong hồ sơ để dùng khi cần. Chớp đầu nòng khi bắn và ống ngắm của súng laser Tracking vẫn hoạt động.
- Phím mặc định `I` soi súng trong trận, đổi được ở Cài đặt → Điều khiển. Ngắm, bắn, đổi hoặc nạp đạn ngắt thao tác soi.
- Tốc độ dựng 3D ở 70% thay cho 80%. Cân bằng giữ nguyên phần dựng cảnh và khử răng cưa 2×. Đẹp dùng 4× và thêm hạt, vết xước lên bề mặt gần. Ultra giữ bóng động, chất liệu và chi tiết hình học riêng. Chưa đo mức tăng FPS.
- Godot 4.8 OpenGL Compatibility qua 24 lượt kiểm tra kết hợp sáu khẩu với bốn mức, gồm soi, ADS 1×, bắn và nạp lại. Qua kiểm tra mẫu cả sáu khẩu ở góc nhìn thứ ba, smoke tổng và hồi quy Online trên cùng máy.
- Cả sáu súng dùng thước ngắm sau thấp, có đế liền và khe chữ U. Đẹp thêm ốp và gờ mảnh trên thân, Ultra giữ các chi tiết đó và thêm chốt, rãnh gia công. Tốc độ và Cân bằng dùng thân cơ bản.
- Đã chạy 24 tổ hợp súng và mức đồ họa trên OpenGL Compatibility, kiểm tra đúng lớp hình học, soi súng, ADS, bắn và nạp. Đã xem ảnh ADS của ARC sau khi hạ thước ngắm.

## ADS và phụ kiện offline

- Góc ADS cơ khí của P9, V12, ARC, L40, S7 và SG8 đẩy súng xa camera hơn, hạ thân và căn lại đầu ruồi. Giữ thước chữ U, FOV, điểm bắn và hướng ray. Giá trị ADS của súng laser và bài đo Sensitivity giữ như trước.
- Cài đặt → Vũ khí → Phụ kiện vũ khí lưu cấu hình riêng theo từng khẩu. Có thước chữ U, red dot 1×, ống ngắm 2× và 4×, đèn gắn bên hông và năm lựa chọn nòng tính cả nòng tiêu chuẩn. Ống 2× và 4× dựng cảnh trong kính trên mô hình súng qua camera phụ. FOV chính giữ nguyên. Phím mặc định `L` bật tắt đèn và đổi được ở mục Điều khiển.
- Năm lựa chọn nòng thay đổi thời gian ADS, độ giật, độ tán đạn ghém của SG8 hoặc độ sáng chớp đầu nòng. Mục phụ kiện hiện hệ số so với nòng tiêu chuẩn trước khi vào trận.
- Bật Tự chọn theo vai trò ở mục Bot tập luyện và Vượt ải để bot nhận bộ phụ kiện theo khẩu, vị trí trong đội và ải. Tính năng phụ kiện hiện áp dụng offline. Duel Online và Co-op dùng cấu hình súng cơ bản, đồng thời nhận phần căn lại ADS.
- Godot 4.8 OpenGL Compatibility xác nhận ADS 1× giữ FOV trên cả sáu khẩu, red dot, ống 2× và 4×, đèn, nạp đạn và cấu hình bot trong Duel tập luyện và Vượt ải Nhà xe 07. Smoke tổng đạt.

## Phong cách súng và kiểu ngắm

- Red dot 1× dùng khung kính vát và đế của mẫu AFM cổ điển. Bổ sung kính bán trong phản sáng nhẹ, núm chỉnh bên hông có vạch chỉ và khía ở Ultra. Giữ chấm đỏ nhỏ giữa kính khi ADS.
- P9, V12, ARC, L40 và S7 dùng thân, thoi và băng đạn AFM chi tiết với ốp và dải màu riêng ở Đẹp, chốt và đường khía ở Ultra. SG8 giữ mẫu riêng và thêm ốp báng, gân nóc cùng dải khía.
- ADS cơ khí giữ khe chữ U. Red dot căn qua cửa kính, ống 2× và 4× dùng khung phóng đại riêng. Vật liệu thân súng góc nhìn thứ nhất loại phần báng sát camera khi ADS với các súng dài, giữ thân súng đầy đủ khi thoát ADS hoặc ở góc nhìn thứ ba. FOV và hướng bắn giữ nguyên.
- Kiểm tra 24 tổ hợp sáu súng với bốn mức đồ họa, gồm red dot, chớp đầu nòng, bắn và nạp đạn. Kiểm tra riêng thước cơ khí, red dot và hai ống phóng đại trên OpenGL Compatibility, đồng thời đối chiếu ảnh ARC trước và trong ADS.

## Tư thế ADS và khung nhìn trong ống ngắm

- Cả sáu khẩu kéo sát về camera khi nâng súng. Thước chữ U và red dot có vị trí riêng. Báng súng dài nằm ngoài vùng ngắm ở góc nhìn thứ nhất khi ADS.
- Ống 2× và 4× có thân, đế và viền cao su. Khi nâng súng, vùng sáng trong kính mở dần theo độ căn mắt. Camera phụ dựng góc nhìn phóng đại qua kính, loại lớp tay và súng góc nhìn thứ nhất khỏi ảnh trong ống. Tâm 2× đơn giản, tâm 4× có vạch chia. Camera phụ ngừng dựng khi hạ súng hoặc về menu.
- FOV camera chính và hướng bắn giữ nguyên. Phụ kiện vẫn áp dụng offline theo phạm vi hiện có.
- Kiểm tra cả sáu khẩu với bốn kiểu ngắm trên Godot 4.8 OpenGL Compatibility. Xác nhận chuyển động nâng súng, FOV chính, hình hai mức phóng đại trong kính và tắt camera phụ khi thoát ngắm hoặc về menu. Đã xem ảnh 2× và 4× trong game.
- Sửa lỗi nhìn xuyên thân V12, ARC và SG8 khi ADS. Thêm mặt kín theo lát cắt của mô hình khi phần báng sát camera được ẩn. Mặt kín chỉ xuất hiện ở góc nhìn thứ nhất và nằm dưới thước ngắm. Giữ góc ADS và FOV đã chốt.
- Kiểm tra 24 tổ hợp gồm ba khẩu, thước chữ U hoặc red dot và bốn mức đồ họa. Xem ảnh trên bản đồ Nhà kính ở mức Đẹp, kiểm tra phần thân kín khi ngắm và mặt che biến mất khi hạ súng.

## Bộ phận AFM, nhạc phòng, độ nhạy ống ngắm và báng ADS

- Đòn mạnh đủ điều kiện dùng chính mesh đầu, tay hoặc chân AFM làm phần văng. Phần tương ứng được ẩn trên nhân vật và khôi phục khi xuất hiện lại. Bỏ vật thể giả hình khối cho mũ trên mẫu AFM liền mũ. Mục Tách bộ phận mặc định dùng Toàn bộ với hồ sơ chưa chọn mức.
- Chủ phòng nhập bài từ thư viện cục bộ rồi bật Chia sẻ bài đang phát trong sảnh. Khách bật Nghe nhạc của chủ phòng để nghe qua loa bản đồ dù chưa có tệp. Giới hạn 24 MiB mỗi bài, truyền theo khối trên kênh ENet riêng, giữ bài trong bộ nhớ khách và đồng bộ phát, dừng, vị trí nghe. Giao thức phòng lên bản 16, các máy cần chạy cùng bản.
- Cài đặt → Chuột → Độ nhạy ống ngắm 2× / 4× cho chỉnh hai giá trị riêng theo game đã chọn. Nút Quy đổi từ độ nhạy gốc giữ tỉ lệ theo độ phóng đại bằng tốc độ quay trên mỗi count. Giá trị gốc không đổi.
- Mặt kín ADS của V12, ARC và SG8 lấy dáng và màu ngay từ các mặt thân cắt qua, giữ vị trí thước ngắm, hướng bắn và FOV.
- Qua kiểm tra tách đủ đầu, hai tay, hai chân và khôi phục bot, quy đổi Valorant và Minecraft, cùng 24 tổ hợp đóng thân ADS. Audio thử ở localhost trên máy chủ, khách và khán giả vào muộn, gồm tạm dừng, phát tiếp và tắt nhận. Bài thử dùng hiệu ứng WAV có sẵn trong dự án. Smoke tổng và hồi quy Online đã qua. Chưa thử nhạc phòng giữa hai máy vật lý.

## Báng gốc trong ADS của V12, ARC và SG8

- Bỏ nắp phẳng tại lát cắt cũ. Góc nhìn thứ nhất giữ lưới, cạnh vát và màu báng riêng của từng khẩu, rồi hạ phần báng ra khỏi đường nhìn khi vào ADS. Các phần ốp đi cùng thân súng. SG8 có thêm ba gờ ngang nhỏ nối thân với báng. Hạ súng trả lại vị trí gốc.
- Godot 4.8 OpenGL Compatibility qua 48 tổ hợp của ba khẩu, bốn kiểu ngắm và bốn mức đồ họa. Kiểm tra FOV, vị trí thước ngắm và khôi phục tư thế thường. Bài kiểm tra tổng có AIMFORGE_TEST_OK.

## Nằm trườn, thương tích và tự cứu thương

- Người chơi đang ngồi giữ Ctrl + S để nằm. Trong Cài đặt → Điều khiển, bật **Ctrl + S khi ngồi • Bật/tắt nằm** để nhấn một lần nằm và nhấn lần nữa để thôi nằm. Shift hủy nằm và chạy sau khi đứng dậy. Tốc độ trườn khoảng 0,77 m/s. Bot dùng cùng thời gian chuyển tư thế và có thể nằm khi bị thương hoặc đang tự sơ cứu ngoài tầm thấy đối thủ.
- Bỏ hiệu ứng cúi thấp thêm khi nghiêng lúc ngồi. Camera góc nhìn thứ nhất có nhịp chạy và độ nhún khi đáp đất. Tư thế AFM của bot có nhịp co chân khi nhảy và giữ chân sát sàn khi trườn.
- Cài đặt → Hiển thị có mục **Rung và nhòe khi giao tranh**. Người chơi chỉ thấy rung và nhòe khi thực sự mất máu. Tiếng súng sát bên làm nhịp rung mạnh hơn nếu xảy ra cùng lúc. Vị trí đạn trúng có máu và vết thương đổ bóng theo bề mặt.
- Mỗi tay tích lũy 32 sát thương mới mất khả năng giữ súng. Tay phải làm rơi vũ khí xuống sàn và đổi sang P9 tay trái nếu tay trái còn dùng được. Khi cả hai tay vượt ngưỡng, người chơi và bot đều phải chờ chữa trị mới cầm súng tiếp. Chân đi khập khiễng từ 34 sát thương một chân hoặc 52 cộng hai chân.
- Bản giao thức 17 có sơ cứu tự động. Giao thức hiện tại dùng H cho người chơi và bot tự chọn lúc sơ cứu theo phần bên dưới.
- Giao thức Online lên 17. Host và khách cần dùng cùng bản. Kiểm tra Godot 4.8 gồm tư thế và thương tích với OpenGL Compatibility, smoke toàn dự án, hồi quy địa hình và Online, cùng ca co-op localhost về nằm, rơi súng, chuyển tay và sơ cứu. Chưa thử trên hai máy vật lý.

## Chữa trị chủ động, liệt chân và cứu đồng đội

- Chỉnh mục Điều khiển để bảng phím, công tắc nằm và các nút cuối trang có hàng riêng. Phím chữa trị hiện theo phím đã gán, mặc định H.
- Bấm rồi nhả H để dùng một trong 3 ống tiêm, hồi tối đa 45 HP sau khoảng 0,66 giây. Tiêm không phục hồi chức năng tay chân. Giữ H khoảng 0,38 giây để bắt đầu xử lý vùng bị thương nặng nhất, tiếp tục giữ khoảng 5,4 giây để hoàn tất. Đạo cụ chuyển từ kẹp mô phỏng lấy dị vật sang băng; sơ cứu hồi tối đa 16 HP, chữa vùng đó và không dùng ống tiêm. Nhả sớm hoặc trúng đạn thì hủy.
- Chân nhận 48 sát thương ở một bên hoặc bị tách sẽ buộc nằm và chỉ bò. Vẫn bắn được nếu còn tay cầm súng. Giữ cơ chế tách bộ phận AFM khi xác nhận lực đủ mạnh và phần đã tách không mọc lại khi chữa. Hạ camera, thân và tay chống để tư thế bò gần sàn hơn.
- Bot dùng cùng ngưỡng thương tích, số ống tiêm và thời gian xử lý. Khi mất khả năng cầm súng, bot ưu tiên khuất tầm nhìn để sơ cứu. Nếu có bot cùng đội gần, bot khỏe sẽ tiếp cận, hỗ trợ rút lui và bắn yểm trợ khi có đường bắn. Trong co-op, người chơi có thể giữ phím chữa trị và đi lùi sát đồng đội bị liệt chân hoặc mất khả năng cầm súng để kéo họ.
- Giao thức phòng lên 18. Đã mở bản ổ E qua scene chính trên Godot 4.8 OpenGL Compatibility. Cách chạy smoke là `godot --path . -- --test`; `main.gd` là script của scene. Smoke tổng và hồi quy Online qua. Co-op localhost đã thử tiêm, giữ và nhả H, đồng bộ vùng chữa, kéo đồng đội, tư thế liệt chân vẫn bắn, tách chi và kiểm tra bố cục Điều khiển trên OpenGL Compatibility. Chưa thử trên hai máy vật lý.

## Sơ cứu góc nhìn thứ nhất và nhận biết mục tiêu của bot

- Khi giữ phím chữa trị đủ lâu, súng hạ xuống rồi rời khung hình. Cảnh sơ cứu dùng lớp hiển thị riêng trước camera ở góc nhìn thứ nhất. Cánh tay, chân bên bị thương hoặc phần thân lần lượt vào khung; kẹp đưa dị vật ra rồi cuộn băng quấn quanh vùng đó. Đang nạp đạn hoặc đổi súng sẽ dừng để sơ cứu. Nhả phím hoặc bị bắn sẽ tắt cảnh, giữ luật hồi máu của mục trước. Nhịp tiêm nhanh vẫn riêng.
- Bot chỉ cập nhật mục tiêu nhìn thấy khi điểm đầu hoặc thân nằm trong góc quan sát của chính bot và đường nhìn tới điểm đó thông thoáng. Bên co-op, host chỉ chấm điểm những người thực sự lọt tầm nhìn. Người chơi đi im lặng sau vật cản không cập nhật vị trí cho bot; nếu đã bị nhìn thấy, bot chỉ giữ điểm cũ để tìm, và tiếng động nghe được vẫn tạo vị trí ước lượng.
- Đã kiểm tra Godot 4.8 OpenGL Compatibility trên vùng thân, hai tay và hai chân, gồm giấu súng, gắp, quấn và hủy. Qua thử AI mất tầm nhìn, không bám mục tiêu di chuyển im lặng sau tường và chỉ nhận vị trí ước lượng khi nghe tiếng súng. Đã thử scene sơ cứu và phát hiện mục tiêu trên co-op localhost. Giao thức giữ bản 18.

## Góc cúi, tư thế ngồi và đồ họa sơ cứu

- Giữ phím chữa trị sẽ hạ súng rồi cúi đầu đến vùng đang xử lý. Góc trình bày khoảng 29° cho tay, 48° cho bụng và 66° cho chân. Góc nhìn hạ và trở lại bằng camera trình bày riêng, giữ nguyên hướng ngắm dùng cho điều khiển và máy chủ.
- Với vết thương chân, phím chữa trị chỉ bắt đầu sau khi người chơi đã ngồi và chạm đất. Người bị liệt chân có thể bấm phím ngồi để chuyển từ bò sang ngồi thấp tại chỗ để sơ cứu. Đứng lên hoặc nhả H sẽ hủy, mất tiến độ đang làm. Máy chủ kiểm tra cùng điều kiện trong co-op. Bot cũng hạ tư thế ngồi trước khi xử lý chân.
- Làm lại đầu đạn có áo đồng và phần lõi sẫm, kẹp, vết rách vải, miếng gạc, cuộn băng có lõi rỗng và dải băng quấn theo chân hoặc tay. Tốc độ dùng lưới đơn giản; Cân bằng có vân vải; Đẹp thêm chi tiết kẹp, giày và mép băng; Ultra tăng độ mịn, độ rõ vân dệt và thêm đường may.
- Kiểm tra Godot 4.8 OpenGL Compatibility cho bốn mức đồ họa, năm vùng sơ cứu, các pha gắp và băng, phục hồi camera và chuyển từ bò sang ngồi khi liệt chân. Co-op localhost xác nhận host từ chối băng chân khi đứng và đồng bộ khi đã ngồi. Giao thức giữ bản 18.

## Quan sát đồng đội sơ cứu trong co-op

- Người đứng cạnh nhìn thấy nhân vật đang sơ cứu cất súng, cúi về vùng bị thương, dùng kẹp rồi kéo dải băng. Cảnh hiện theo tiến độ máy chủ đã đồng bộ, gồm tay, thân và chân. Khi dừng sơ cứu, đạo cụ biến mất và nhân vật trở lại tư thế cầm súng nếu còn cầm được.
- Camera mũ đồng đội (T) cũng cúi theo vùng đang chữa và hiện cảnh sơ cứu từ góc nhìn người được theo dõi. Camera mũ trở về góc thường khi người đó dừng.
- Qua kiểm tra Godot 4.8 OpenGL Compatibility trên co-op localhost theo cả hai chiều host và khách, gồm gắp, quấn băng và hủy. Smoke tổng và hồi quy Online cũng qua. Chưa thử giữa hai máy vật lý. Giao thức giữ bản 18.

## Phong cách giao diện và HUD gọn

- Cài đặt → Hiển thị → Phong cách thay mục Màu nhấn. Có Cổ điển, Noel, Năm mới, Mùa đông, Mùa hạ, Mùa xuân, Mùa thu và TNT. Hồ sơ cũ được ánh xạ sang chủ đề gần với lựa chọn màu trước đó.
- Mỗi phong cách có bảng màu, viền, bo góc và kiểu chữ. Phông hệ thống có dự phòng cho chữ tiếng Việt. Chủ đề có hiệu ứng chuyển trang ngắn như tuyết, pháo hoa hoặc sọc cảnh báo. Khi vào trận, chỉ giữ kiểu trình bày HUD.
- Các bảng thời gian, phản ứng, tiếng động, máu, đạn và trạng thái Online gọn hơn. Tâm ngắm vẫn ở giữa và vị trí nút chính trong menu giữ theo bố cục hiện có.
- Đã kiểm tra tám phong cách trong menu và HUD, dựng ảnh bằng Godot 4.8 OpenGL Compatibility, kiểm tra bảy hiệu ứng kết thúc đúng và chạy qua smoke tổng, Online cùng co-op localhost.

## Âm giao diện theo phong cách

- Mỗi phong cách có hai hiệu ứng ngắn riêng, một cho tiếng bấm và một cho chuyển trang hoặc đổi phong cách. Khi chuyển trang, âm chuyển cảnh thay tiếng bấm để tránh chồng. Nút, mục thả xuống và thanh trượt ở menu có phản hồi âm thanh.
- Âm menu đi theo thanh Hiệu ứng trong Cài đặt → Âm thanh. Đặt thanh này về 0 sẽ tắt cả tiếng bấm và chuyển trang. Âm menu phát cục bộ ở kênh 2D, ngoài hệ thống âm thanh trong trận.
- WAV của bản thu mới từ Sound không lưu được. Bản trên ổ E dùng hiệu ứng có sẵn của AimForge đã được cắt, chỉnh tông, mức và đuôi thành 16 đoạn PCM mono ngắn.
- Godot xác nhận 16 mẫu khác nhau đọc được, chạy âm nút và âm chuyển trang, tắt ở 0% và không phát click trong trận. Smoke tổng qua với AIMFORGE_TEST_OK.

## Tiêm đồng đội, bò ngắm và nhặt súng đã rơi

- Trong co-op, hướng tâm về đồng đội còn sống và thiếu máu ở gần rồi bấm nhả H. Máy chủ kiểm tra khoảng cách, hướng nhìn và vật cản, trừ một ống của người tiêm và hồi tối đa 45 HP cho người nhận. Khi không nhắm được đồng đội đủ điều kiện, bấm H vẫn là tiêm cho bản thân. Bot có thể chủ động tiêm cho bot cùng đội yếu máu ở gần nếu đang có cơ hội tiếp cận.
- Bò có gia tốc đầu nhịp, súng nằm ngang thấp với hai tay đang sử dụng ôm súng. Giữ ngắm khi nằm sẽ dừng bò để tì tay ngắm, nhả ngắm mới bò tiếp. Khi giữ H và đã nằm, nhân vật lật ngửa để băng bó. Người đang đứng vẫn phải chuyển xuống tư thế phù hợp để băng chân.
- Súng bị đánh rơi là vật trên sàn có chủ sở hữu và số đạn còn trong băng. Sau chữa trị, chủ cũ quay lại gần rồi bấm E để nhặt; có thể đổi phím Nhặt súng trong Điều khiển. Bot nhặt khi có cơ hội, và có thể quay lại tìm súng chính gần đó nếu nơi rơi nằm khuất và bot đủ khỏe. Các phiên Online đồng bộ vị trí rơi và xác nhận nhặt từ máy chủ.
- Giao thức Online lên 19, các máy cần chạy cùng bản. Đã qua smoke tổng và hồi quy Online. Đã kiểm tra OpenGL Compatibility với co-op localhost, gồm chia ống, bot tiêm và nhặt, dừng bò khi ADS, nằm ngửa sơ cứu, nhặt bằng phím E và giữ đúng số đạn. Chưa thử giữa hai máy vật lý.

## Tiếng phản ứng, thở nặng và ù tai

- Bộ âm chiến đấu của bản ổ E có 52 đoạn rên, hét và giật mình, 13 nhịp thở nặng và một hiệu ứng ù tai 0,9 giây. Tiếng phản ứng chọn theo mức trúng đạn và tránh lặp ngay cùng mẫu cho một nhân vật. Sát thương theo nhiều viên trong một loạt có thời gian chặn tiếng chồng.
- Tiếng của nhân vật mình phát cục bộ. Tiếng của bot và người chơi khác phát 3D tại nhân vật, nhỏ đi khi bị vật cản che. Tiếng thở bắt đầu sau khi trúng, xuất hiện thưa dần khi bị thương nhẹ và ngừng khi đã chết. Âm lượng dùng thanh Hiệu ứng.
- Tiếng ù tai ngắn và mờ âm chiến đấu khi có phát súng hoặc đường đạn sát bên trong chế độ bật nhận sát thương. Tùy chọn Rung và nhòe khi giao tranh cũng tắt ù tai của người chơi. Bot gần tiếng súng hoặc đường đạn giảm tạm bán kính nghe, không được cấp vị trí người chơi.
- Âm trên ổ E là bản cắt, chỉnh âm lượng và thêm fade từ bản ghi CC0 công khai. Nguồn tiếng phản ứng gồm [unfa – Short Male Pain Grunts](https://freesound.org/people/unfa/sounds/610991/), [unfa – Short Male Pain Sounds](https://freesound.org/people/unfa/sounds/588557/), [Kodack – Male Grunts](https://freesound.org/people/Kodack/sounds/256603/) và sáu mẫu trong [MrFossy – Voice, Male Grunts and Screams](https://freesound.org/people/MrFossy/packs/30826/). Tiếng thở từ [Amekiano](https://freesound.org/people/Amekiano/sounds/516696/), [drewsimko](https://freesound.org/people/drewsimko/sounds/682879/) và [simone_ds](https://freesound.org/people/simone_ds/sounds/366077/). Tiếng ù lấy từ [david_werecat – Ear Ring](https://freesound.org/people/david_werecat/sounds/231655/). Bản thu Sound không lưu về máy được, nên không dùng trong game.
- Đã kiểm tra định dạng, thời lượng và đỉnh tín hiệu của 66 WAV. Smoke tổng, hồi quy Online và ca co-op localhost OpenGL Compatibility đã kiểm tra phát đúng giọng cục bộ/3D, thở sau khi trúng, chống lặp ngay, ù tai có thể tắt và ảnh hưởng ngắn lên thính giác bot. Giao thức giữ bản 19.

## Ổn định tư thế nằm, AI khi sơ cứu và âm thanh thể lực

- Góc lật ngửa dùng một trục riêng, vào và ra có nội suy. Hướng thân dùng cho di chuyển, tầm nhìn và đồng bộ được giữ riêng. Camera sơ cứu giữ hướng lúc bắt đầu, cúi theo vùng băng bó, nội suy về góc thường khi kết thúc hoặc hủy.
- Bot cất súng cả khi tiêm lẫn khi quấn băng, đứng dậy sau khi đủ khả năng và giữ nằm nếu chân vẫn liệt. Khi còn cầm được súng và thấy đối thủ, bot đang nằm tì súng, ngừng bò để ngắm và bắn trả. Năm cấp có thời gian vào tư thế ngắm, phản ứng nằm bắn và ngắt chữa khi lộ vị trí khác nhau; bot cấp cao có thể chủ động nằm ngắn khi bị áp lực.
- Chạy nhanh khoảng 4–5 giây làm người chơi và bot thở gấp, kể cả khi còn đủ máu. Hơi thở dịu khi nghỉ. Máu từ 22 HP trở xuống có nhóm tiếng kêu mạnh hơn, bị hạ có tiếng riêng với chặn phát trùng. Cả hai dùng lại các bản ghi CC0 của mục trên.
- Bỏ hiệu ứng xác nhận trúng, trúng đầu, hạ và tiếng bật mũ đối với bot trong chiến đấu. Giữ phản ứng của nhân vật, thông báo trực quan, tiếng đạn chạm cảnh vật và phản hồi PvP.
- Giao thức Online lên 20 vì ảnh chụp trạng thái gửi góc thân chưa lật. Đã kiểm tra Godot 4.8 OpenGL Compatibility ở đủ năm cấp AI cho ca nằm bắn, cất súng, đứng dậy sau chữa và góc camera. Co-op localhost đã kiểm tra bản sao bot không xoay tích lũy, âm thở sau chạy, tiếng nguy kịch và tiếng bị hạ. Smoke tổng và hồi quy Online đã qua. Lần chạy Online đầu dừng ở kiểm tra trượt sau khi chạy; chạy lại cùng bản đã qua.

## Trêu gẹo và phụ đề của bot

- Bot có 18 câu trêu tiếng Việt cho sáu tình huống gồm bắn hụt liên tiếp, bị bắn trúng nhưng còn sống, thấy đối thủ yếu máu, phía người chơi chỉ còn một đồng đội, hạ đối thủ hoặc nghe tiếng nạp đạn. Loạt hụt tính riêng theo người bắn. Phụ đề và tiếng cười phát theo khoảng cách, có thời gian nghỉ để tránh lặp.
- Bot có xác suất ló nhẹ và giơ ngón giữa khi còn thấy hoặc nhớ đối thủ sau phát trúng. Lúc phát câu đối đầu hoặc yếu máu vẫn kiểm tra tầm nhìn. Co-op đồng bộ sự kiện từ máy chủ. Giao thức phòng lên 21.
- Cài đặt → Duel có Tắt toàn bộ trêu gẹo và Cho phép lời tục của bot. Lời tục mặc định tắt, ba câu phản ứng có biến thể riêng. Tệp thoại WAV được nhận theo tên tình huống trong sound/taunts, ví dụ miss_01.wav hoặc anger_strong_01.wav, và nên dùng PCM. Nhánh lời tục của từng người nghe được áp dụng cục bộ.
- Có sáu đoạn cười CC0, cắt và cân âm lượng từ [Eneasz](https://freesound.org/people/Eneasz/sounds/119459/), [fattirewhitey](https://freesound.org/people/fattirewhitey/sounds/259514/), [sqeeeek](https://freesound.org/people/sqeeeek/sounds/380101/) và [jodybruchon](https://freesound.org/people/jodybruchon/sounds/459455/). Sound đã lưu giọng hư cấu với sự đồng ý của đại ka nhưng chặn lượt thu lời thoại. Đợt đó có phụ đề và tiếng cười. WAV tiếng Việt đã được bổ sung ở mục Giọng nam tiếng Việt bên dưới. Không đưa clip của streamer vào vì chưa xác minh quyền tái sử dụng.
- Đã qua kiểm tra tổng và bài thử co-op localhost trên Godot 4.8 OpenGL Compatibility, gồm loạt bốn phát hụt, tiếng cười 3D, hai máy nhận cùng câu trêu, cử chỉ, che khuất, lọc lời tục và tắt toàn bộ trêu gẹo.
- Bộ đàm thoại qua Radmin sẽ xử lý sau khi đại ka mô tả riêng.

## Lịch sử kênh đối đáp đã gỡ

Các mục sau ghi lại các đợt thử nghiệm đến giao thức 23. Từ giao thức 24, game dùng bộ đàm đồng đội và thoại tự phát theo mục hiện hành ở cuối tài liệu.

### Bộ đàm giữ phím và bot đối đáp

- Giao thức phòng 22. Mặc định giữ F9 để phát mic cho đội trong sảnh và trong trận Vượt ải co-op, nhả để ngừng. Sảnh dùng kênh chung của người chơi trong phòng. Trong trận co-op chỉ người chơi còn sống gửi và nhận. Kênh đội dùng ENet riêng với giới hạn gói, không phát lại tiếng mình. Mất tiêu điểm cửa sổ sẽ nhả mic.
- Mặc định giữ F10 nói riêng với bot tối đa tám giây trong Duel offline, Vượt ải offline và Vượt ải co-op. Đoạn nói được nhận dạng tiếng Việt trên chính máy bằng Vosk, bộ luật chọn phản hồi theo ý của câu nói, Piper đọc câu đáp và game hiện phụ đề. Bot không nhận tọa độ người chơi từ bộ đàm. Mic kênh bot không gửi tới đồng đội, máy chủ hoặc dịch vụ Internet. Tệp tạm được dọn sau khi xử lý. Game chờ tối đa 45 giây để Vosk và Piper khởi động, nhận dạng và phát câu đáp.
- Cài đặt → Điều khiển → Bộ đàm và micro cho phép đổi phím riêng cho kênh đội và kênh bot. Cả hai mặc định giữ để nói. Tích Bấm để bật / tắt để bấm một lần bắt đầu và bấm lần nữa kết thúc.
- Bộ chọn micro liệt kê thiết bị do hệ điều hành cung cấp, lưu theo hồ sơ máy và dùng chung cho hai kênh. Có lựa chọn mặc định của hệ thống và nút Làm mới sau khi cắm mic. Nếu thiết bị đã lưu vắng mặt, game dùng mặc định và giữ lựa chọn đã lưu để dùng lại khi thiết bị xuất hiện.
- Mục Cài đặt → Duel → Cho phép lời tục của bot chọn tập phản hồi nhẹ hoặc có lời tục. Công tắc chỉ áp dụng cho bot. Câu trả lời hiện dùng nhận dạng ý định và biến thể có sẵn, không phải hội thoại mở bằng mô hình ngôn ngữ.
- Bộ tiếng Việt đã cài ở ổ E. Bản chuyển sang máy Windows khác dùng `setup_voice.ps1` để cài tùy chọn kênh bot, cần Python; riêng kênh đội không cần bộ tiếng Việt. Không commit `voice_models/` hoặc thư mục đệm `voice_*`. Mô hình nhận dạng [Vosk tiếng Việt](https://alphacephei.com/vosk/models) dùng Apache 2.0. Piper dùng giọng nam Duy Oryx theo mục bên dưới.
- Godot 4.8 qua smoke tổng và hồi quy Online. Đã truyền gói âm thử hai chiều trong sảnh và trong trận bằng localhost và qua địa chỉ adapter Radmin trên cùng một máy. Kiểm tra tích hợp nhả F10 bằng câu tiếng Việt mẫu, Vosk nhận dạng, Piper tạo WAV và Godot phát tiếng kèm phụ đề. Chưa thử mic thật giữa hai máy vật lý.
- Bản mở rộng đã qua smoke tổng Godot 4.8. Đã thử Duel offline với phím đổi và chế độ bấm bật/tắt, dùng một câu tiếng Việt mẫu để kiểm tra tiếng bot và phụ đề. Đã thử giữ/nhả trong Vượt ải offline, dọn bộ đệm khi rời trận, và xác nhận WASAPI liệt kê mic Intel cùng WO Mic Device và chuyển sang mic Intel khi mở kênh. Đã thử đổi phím và bật/tắt kênh đội, truyền gói âm hai chiều và nhận tiếng bot qua hai phiên trên cùng máy dùng adapter Radmin. Bài thử Radmin qua các xác nhận chức năng, Godot cảnh báo sáu đối tượng còn sống lúc thoát bài thử.

## Giọng nam tiếng Việt cho bộ đàm và thoại trong trận

- Bot dùng giọng nam Duy Oryx khi đối đáp qua kênh riêng và khi tự nói trong trận. Piper tổng hợp câu đáp kênh riêng trên máy. Sáu tình huống trong trận dùng 21 WAV tạo sẵn, gồm 18 câu thường và 3 câu có lời tục tùy cài đặt. Hai luồng vẫn có phụ đề.
- Thoại trong trận phát âm thanh 3D ở vị trí bot, áp dụng cự ly, vật cản, âm lượng hiệu ứng và cài đặt tắt trêu gẹo. Co-op dùng cùng sự kiện thoại hiện có, từng máy tự chọn bản thường hay lời tục và phát WAV cục bộ.
- Nguồn giọng nam là [Duy Oryx cho Piper, bản f5d9aef](https://huggingface.co/congchualong/piper-voices/tree/f5d9aeffc0742fb7cc2f656620f25a3fc4efce24), kho mô hình khai báo Apache 2.0. Chạy setup_voice.ps1 để cài mô hình và dựng các WAV. Có thể dựng lại riêng bằng voice_models/venv/Scripts/python.exe voice_bot.py --render-taunts voice_models. Nội dung câu lấy từ bot_taunts.gd, tệp đầu ra ở sound/taunts.
- Godot 4.8 qua smoke tổng. Bài thử riêng đã nạp và phát đủ 21 WAV, thử sự kiện bắn hụt ở hai phiên co-op và kiểm tra tiếng khớp phụ đề khi bật/tắt lời tục. Duel offline đã nhận câu mẫu qua Vosk và phát câu đáp qua Piper giọng mới. Hai bài thử thoại có cảnh báo ObjectDB khi thoát.

## Đối đáp rảnh tay với bot

- Cài đặt → Điều khiển → Bộ đàm và micro → Đối đáp rảnh tay với bot. Mục này mặc định tắt. Khi bật, bấm phím kênh bot (F10 mặc định) một lần để mở mic và bấm lại để tắt. Dùng được trong Duel, Vượt ải offline và Vượt ải co-op. Mic tự tắt khi rời trận, chết hoặc mất tiêu điểm.
- Game gom tiếng nói thành từng câu dựa trên mức âm thanh và khoảng lặng khoảng 0,46 giây. Vosk và Piper chạy cục bộ, nạp và làm nóng một lần cho mỗi phiên rảnh tay rồi dùng lại cho các lượt sau. Bot tạm ngừng nhận mic trong lúc xử lý và phát câu đáp để tránh nghe lại tiếng của chính nó. Kênh đội vẫn dùng phím riêng và được ưu tiên khi phát.
- Giữ giọng Duy Oryx, nâng cao độ khoảng 12% cho câu trả lời và nâng nhẹ giọng trêu trong trận. Thêm các câu đối đáp bông đùa. Cơ chế rảnh tay ban đầu dùng câu theo cụm từ. Bản hiện tại ưu tiên sinh câu mới theo mục Tính cách bot và hồi phục tay người chơi bên dưới.
- Godot 4.8 qua smoke tổng và thử kênh đội cùng PTT bot qua Radmin trên hai phiên cùng máy. Bài thử rảnh tay đưa hai câu mẫu qua AudioEffectCapture, tự chốt câu, dùng cùng một tiến trình Vosk/Piper và phát hai câu đáp khác nhau. Sau khi chốt câu, lần đo cuối là 4,9 giây ở lượt đầu và 1,5 giây ở lượt tiếp theo. Đã kiểm tra tắt bằng phím và mất tiêu điểm. Bài thử có cảnh báo hai đối tượng ObjectDB khi thoát.

## Thoại theo từng bot và tiêm hồi phục tay

- Khi người chơi gọi qua kênh bot, game chọn bot còn sống trong tầm đối đáp, ưu tiên bot vừa trò chuyện nếu vẫn trong tầm. Tiếng trả lời 3D đi theo nhân vật và phụ đề hiện số bot. Piper nhận câu nói đã được Vosk nhận dạng cùng trạng thái của bot, gồm vết thương, tay/chân, ống tiêm, đang chữa hoặc nạp đạn, và mức hoảng loạn.
- Dữ kiện về người chơi được giữ theo từng bot và từng người chơi. Bot chỉ dùng lần thấy gần nhất, tư thế quan sát được, hoặc tiếng nạp đạn mà chính nó nghe thấy. Trạng thái hết hạn. Không gửi HP, vị trí, hướng ngắm hay đồ mang theo của người chơi vào phần đối đáp. Mở mic không cập nhật vị trí cho AI. Bot vẫn chọn câu đáp theo cụm từ và ngữ cảnh cục bộ.
- Giao thức phòng lên 23. Máy chủ xác định bot và trả ngữ cảnh suy giảm theo tầm nhìn/âm thanh của riêng từng người gọi. Mic, bản chép lời và WAV đáp chạy trên máy của người gọi. Hai máy cần cùng bản.
- Bot còn ống tiêm có thể ưu tiên tiêm khi không giữ được súng. Tiêm xong hồi HP và phục hồi tay bị liệt nếu tay còn nguyên. Tay vừa hồi sẽ mất khả năng cầm súng với ít sát thương hơn ở các lần sau. Bot chỉ lấy lại súng bị rơi khi nhặt được khẩu thật trên sàn và giữ số đạn còn lại. Quy tắc tiêm của người chơi vẫn như cũ.
- Bot nguy kịch, liệt chân và mất khả năng cầm súng có thể cầu xin. Ba WAV giọng Duy Oryx phát từ vị trí bot, dùng cùng sự kiện co-op và có động tác tay nhẹ theo tình trạng tay. Bot bị loại hoàn toàn không phát câu đáp mới.
- Godot 4.8 qua smoke tổng. Bài thử bot xác nhận lọc dữ kiện theo tầm nhìn và tiếng nạp đạn, tiêm khi mất cả hai tay, nhặt đúng khẩu và giữ đạn, tái chấn thương nhanh hơn, tay đã tách không phục hồi và phát lời cầu xin. Bài thử hai phiên trên một máy qua adapter Radmin xác nhận host gửi ngữ cảnh theo người gọi, kênh đội vẫn hoạt động và tiếng đối đáp phát từ đúng bot.
- Bài thử rảnh tay offline phát hai lượt liên tiếp từ cùng Bot 01, giữ giọng bị thương, bám vị trí nhân vật, rồi dừng đúng khi tắt kênh hoặc mất tiêu điểm.

## Tính cách bot và hồi phục tay người chơi

- bot_personas.json định nghĩa năm tính cách theo số bot gồm Cà Khịa, Đá Lạnh, Bốc Lửa, Tếu Táo và Thận Trọng. Prompt mô tả cách xưng hô, cách đùa và phản ứng khi đau hoặc hoảng. Bot sinh câu mới bằng Qwen3-1.7B Q4_K_M, còn Vosk và Piper tiếp tục đảm trách nhận dạng giọng nói và đọc câu đáp. Mỗi bot dùng ngữ cảnh riêng, với hai lượt hội thoại gần nhất trong chế độ rảnh tay và hai câu đáp gần nhất khi bấm nói. Có câu dự phòng theo tình huống khi thiếu mô hình hoặc câu sinh ra không đạt kiểm tra nội dung.
- Hội thoại dùng llama.cpp bản b13710, chạy trên loopback với khóa phiên. Mô hình đã cài ở ổ E. Cài ở máy Windows khác bằng setup_voice.ps1 -Dialogue. Mô hình [Qwen3-1.7B Q4_K_M](https://huggingface.co/unsloth/Qwen3-1.7B-GGUF/blob/main/Qwen3-1.7B-Q4_K_M.gguf) có giấy phép Apache 2.0, tệp khoảng 1,11 GB. Không đưa model, runtime hay dữ liệu mic vào commit.
- Người chơi offline và online cũng phục hồi lực cầm sau khi tiêm thành công nếu tay còn nguyên. Khẩu đã rơi vẫn nằm ở chỗ cũ và giữ nguyên số đạn; có thể đổi sang khẩu khác trước rồi dùng phím Nhặt súng để lấy lại. Người chơi giữ ngưỡng mất lực tay hiện có, còn cơ chế tái chấn thương nhanh của bot vẫn hoạt động. Giao thức giữ bản 23.
- Bài thử tiêm dùng luồng H thật trong Duel offline và hai phiên Vượt ải co-op localhost. Sau khi tay phải hồi phục, cả hai bài đều đổi được súng, nhặt đúng khẩu trên sàn và giữ số đạn trước khi rơi. Smoke tổng Godot 4.8 đã cập nhật kiểm tra tay hồi phục ngay khi tiêm xong.
- Đã chạy hai lượt rảnh tay thực qua Vosk/Piper và đổi từ Cà Khịa sang Đá Lạnh bằng cách đổi bot trong tầm. Một lượt dùng câu dự phòng và một lượt sinh câu bằng Qwen3, mỗi lượt phát đúng từ bot tương ứng. Lượt sinh trong bài đo mất khoảng 11 giây sau khi chốt câu. Đã kiểm tra bộ lọc loại lời chỉ dẫn lẫn vào lời thoại và lời đoán vị trí người chơi.

## Bộ đàm tiếng Anh và giọng giả của bot

- Phím bot mặc định F10 hoạt động theo hai lần bấm. Lần đầu mở mic và chuẩn bị bộ nhận dạng, lần sau đóng mic và gửi đoạn đã thu. Nhả phím hoặc ngắt câu không gửi. Đủ tám giây thì dừng thu thêm và vẫn chờ bấm gửi. Kênh đội và lựa chọn micro vẫn dùng như trước.
- Đầu vào dùng Vosk English US nhỏ, cài ở ổ E. setup_voice.ps1 cài bộ nhận dạng cho máy khác; thêm -Dialogue nếu cần Qwen xử lý câu ngoài các ý thông dụng. Các câu hỏi quen được xử lý cục bộ theo tình huống để trả lời nhanh. Lượt tự do có thời hạn sinh câu rồi chuyển sang câu dự phòng nếu mô hình chưa trả được.
- Kênh riêng và thoại tự phát dùng chung phụ đề kẻ thù: … dạng chữ trắng có viền, không bảng nền và không tên bot. Âm thanh là giọng giả tổng hợp theo nhịp câu, có cao độ riêng theo bot và cảm xúc, phát từ vị trí nhân vật. Không còn dựng WAV nói tiếng Việt hoặc tiếng Anh khi đối đáp. Các clip cũ chỉ là tài nguyên của đợt trước.
- Có 15 mốc thoại tự phát. Tám mốc mới gồm thấy mục tiêu, mất dấu, nghe tiếng chân, tìm chỗ nấp, tự nạp đạn, rơi súng, hồi phục và lẩm bẩm khi yên. Bot dùng dữ kiện quan sát thật và có thời gian nghỉ giữa các câu. Co-op vẫn truyền mã tình huống để từng máy dựng phụ đề và tiếng giả tại chỗ. Giao thức giữ bản 23.
- Godot 4.8 qua smoke tổng. Bài thử tiếng Anh nhận đúng “Hello, can you hear me?” và “Will you give up?”. Offline xác nhận không gửi khi nhả phím hoặc giữ mic tới giới hạn tám giây; câu quen hiện sau khoảng hai giây từ lúc bấm gửi. Hai phiên localhost xác nhận phụ đề tiếng Việt không khung, âm giọng giả tại bot và kênh đội vẫn hoạt động.

## Thoại bot tự phát và bộ đàm đồng đội

- Giao thức phòng 24. Phím F9 mặc định vẫn dùng bộ đàm đồng đội trong sảnh và Vượt ải co-op. Cài đặt → Điều khiển → Bộ đàm và micro vẫn cho đổi phím, chọn giữ hoặc bật/tắt và chọn thiết bị. Đã gỡ F10, giao diện kênh bot, gói ngữ cảnh đối đáp và luồng chạy nhận dạng/mô hình cục bộ. Bản hiện tại không cần Python hay bộ mô hình thoại.
- Kho lời bot_banter_lines.gd có 28 tình huống, mỗi tình huống 10 câu thường. Có thêm 10 biến thể nói tục dùng riêng cho phản ứng bị bắn và chỉ phát theo cài đặt của người nghe.
- Bot phân biệt vừa thấy, thấy lại, mất dấu, rà điểm cũ, nghe tiếng chân và nghe tiếng súng mà chưa nhìn thấy người bắn. Các mốc hành động gồm nấp, giữ góc, nạp xong, nhặt súng, tiêm/băng bó, giúp đồng đội và tiếp đất sau trèo. Các câu về đối phương dựa trên dữ kiện bot đã quan sát hoặc nghe, không dùng HP hay vị trí khuất của người chơi.
- Hệ thống xác nhận lại điều kiện khi đến lượt phát, ưu tiên tình huống khẩn, bỏ câu chờ nếu bot đã sang lượt khác và dùng hết biến thể trong một túi xáo trước khi mở túi mới. Câu thủ thỉ có tầm nghe ngắn hơn. Phụ đề dạng kẻ thù: … không có khung và tiếng giả 3D vẫn phát từ vị trí bot.
- Đã kiểm tra đủ 280 câu thường khác nhau trong từng nhóm, túi đảo không lặp, điều kiện thấy/mất dấu và đang tiêm. Hai phiên trên cùng máy qua adapter Radmin đã kiểm tra bộ đàm đội hai chiều, F10 không mở mic, và khách nhận đúng câu thứ 10 cùng âm giọng giả. Smoke tổng Godot 4.8 đã qua.
- Hồi quy ai_test.gd qua cả năm cấp AI và mô phỏng 3.000 tick với năm bot. mvp_test.gd qua phần tắt thoại và chuỗi bắn hụt. Chỉ hủy câu trêu đang chờ khi đúng người vừa bắn hụt chuyển sang bắn trúng. Mục Cài đặt → Duel hiển thị Tắt thoại tự phát của bot.
- HUD Duel: đưa bảng phân tích giao tranh lên trên và dành một hàng riêng ở giữa bên dưới cho phụ đề kẻ thù. Giới hạn chiều rộng phụ đề để tránh bảng HP bên trái và giữ phụ đề không khung. Godot 4.8 xác nhận hai phần cùng hiện mà không giao nhau, chữ phân tích nằm trong bảng ở bốn phong cách và phụ đề vẫn tự hết hạn riêng.

## Sơ cứu góc nhìn thứ nhất và nhạc co-op

- Sơ cứu dùng thân, tay, chân và giày từ mesh AFM cổ điển theo skin người đang băng bó. Khi cúi nhìn xuống, camera nhích nhẹ về trước qua mép áo giáp để thấy bụng và vùng thao tác. Tay và chân cùng hướng với thân theo hướng nhân vật. Camera trở về ngang tầm mắt khi kết thúc. Camera mũ đồng đội dùng skin và trạng thái chi của người đang được xem.
- Chia sẻ nhạc hoạt động từ sảnh tới trận, kể cả bài có sẵn và khi khách tắt loa 3D. Tệp trên 24 MiB dùng luồng PCM mono 16 kHz. Chủ phòng cần bật chia sẻ và khách bật nhận. Cả hai phải mở cùng bản giao thức phòng 25.
- Kiểm tra hai phiên trên một máy qua adapter Radmin. Bài MP3 khoảng 197 MB phát ở phía khách trong sảnh và trong trận. Tạm dừng, phát tiếp, tắt nhận và đăng ký nhận lại đều qua kiểm tra. Bài có sẵn cũng đã được thử qua Radmin.
- Godot 4.8 Compatibility đã kiểm tra sơ cứu cả năm vùng, các pha gắp và quấn, camera nhích trước rồi trả về vị trí ban đầu và khung ngắm vết thương khi nằm ngửa. Smoke tổng báo `AIMFORGE_TEST_OK`.
- Băng gạc sơ cứu ôm theo lưới AFM của cẳng tay, áo giáp và chân. Miếng ép và vòng gạc xuất hiện theo tiến độ băng. Vết ngực chiếu từ điểm đạn trúng lên đúng mặt áo giáp và giữ vị trí tương đối khi vào sơ cứu. Đợt sửa này tận dụng gói va chạm sẵn có của giao thức 25.

## Tập chung co-op và va chạm nhân vật

- Chơi Online → Tập chung có Flick, Tracking, Peek và Duel cho 2–5 người. Flick đổi vị trí bia, Tracking tính thời gian giữ cò trên bia chuyển động, Peek mở bia theo nhịp và Duel dùng bot theo số người và số cửa bản đồ. Chủ phòng điều khiển bia, điểm và thời gian. Người chơi có thể giao đấu với nhau và hồi sinh sau khoảng 3 giây nếu điểm xuất phát trống.
- Đạn và đòn cận chiến có thể trúng đồng đội trong Tập chung và Vượt ải Co-op. Chủ phòng xử lý vật cản và mục tiêu gần nhất. Hạ nhầm người chơi trong Vượt ải không cộng điểm hạ bot.
- Người chơi và bot chặn đường nhau khi di chuyển trong trận offline lẫn online. Khoảng cách ngang giữa hai tâm thân khoảng 0,68 m khi cùng độ cao. Kiểm tra va chạm cũng áp dụng khi chạy, trượt, kéo đồng đội hoặc thực hiện đường leo. Nhân vật ở tầng khác không chặn nhau.
- Hai bên phải mở cùng bản giao thức 26. Godot 4.8 qua smoke tổng, hồi quy Online, Flick/Tracking/Peek hai người, Duel năm người, bắn nhầm cả trong Vượt ải, hồi sinh và chặn thân offline/online. Chưa thử trên hai máy vật lý. Bài vault qua các ca người chơi và bot vượt vật cản, còn lỗi nhảy lặp dưới trần ở `check_ceiling`, tái hiện cả khi vô hiệu hóa va chạm nhân vật.

## Sơ cứu, mất chi và HUD
- dressing_view.gd dùng vai theo thân AFM, tính khuỷu theo cổ tay và chuyển động đổi kẹp sang gạc. Đã thử 4 mức và render OpenGL hai tay mức 0/3.
- combat.gd, main.gd, net_match.gd dùng chung hồi tay khi tiêm hoặc được tiêm. Tay liệt còn nguyên được phục hồi. Mất tay khóa nhặt súng đến khi hồi sinh, không tái tạo chi. gore_fx.gd bổ sung rơi mảnh AFM cho người chơi offline theo cài đặt Parts. body_status.gd vẽ 6 vùng, xanh bình thường, vàng bị thương, đỏ nặng, X đã mất.
- Godot 4.8 qua ARM_REHAB_VS_LOSS_OK, AIMFORGE_TEST_OK và online_test loopback trước chỉnh ẩn tay phụ và xử lý rơi khi lực cao. Chưa thử hai máy vật lý. Probe rời tạo được 5 mảnh, có cảnh báo ObjectDB khi thoát. WASAPI Master có tín hiệu đổi súng, băng bó, bắn. Nếu mất hiệu ứng kiểm tra Volume trong profile cá nhân, không đưa profile lên repo.

## Sơ cứu qua lớp giáp và HUD SWAT
- dressing_view.gd chiếu vị trí sơ cứu lên lớp ngoài nhìn từ camera, kể cả vết sau lưng được biểu diễn ở mặt trước khi thao tác. Kẹp tiếp cận theo bên tay, có đầu đạn, gạc và động tác rút tay. Kiểm tra OpenGL 4 mức × thân và 4 chi × 2 pha. Xem ảnh đại diện, chưa bao phủ mọi tư thế.
- body_status.gd, combat.gd, net_match.gd, net_pawn.gd lưu tối đa 24 điểm va chạm theo vùng và đoạn chi, chiếu lên hình SWAT nhìn từ sau, xóa khi băng. Dùng gói visual_hit hiện có. Khi nhiều viên ghép thành một sự kiện chỉ hiển thị điểm sự kiện.
- Godot 4.8 AIMFORGE_TEST_OK, online_test.gd loopback COOP_FIVE_PLAYERS_LATE_WATCH_RETURN_OK và probe đồ họa DRESSING_WEAPON_STOW_ALL_ZONES_EXTRACTION_WRAP_CANCEL_OK. Không chạy hai máy vật lý.

## Đêm trong rừng • 0.1 RC2
- Chỉ co-op Vượt ải, nối thêm Rừng Đêm 38×112 m và Đèo Thông Đen 38×128 m sau Nhà xe. Danh sách mission.trials riêng với stages offline. Hai bên cần giao thức 27. Không thay thế map cũ.
- Host quyết định tiến độ, phe, đạn và nhận biết. Thu hai tập hồ sơ ở hai lều bằng cách tới gần trong 1,35 m, hạ hết 5 địch, còn ít nhất một người sống. 10 m đầu đi bộ hoặc ngồi không phát tiếng bước. Chạy, nổ súng vẫn có tiếng. Tầm nhìn bot phụ thuộc khoảng cách, tầm mắt, vật cản, bụi và vùng đèn. Tính theo đèn và bán kính, không đọc pixel GPU. Đá dùng va chạm gần đúng.
- bot_psyche.gd có 6 tính cách, mức áp lực, tự tin, thời gian trấn tĩnh, quyết định thủ hoặc áp sát. forest_ops.gd chỉ cho phép tranh cãi trên hai ải trên, 10 câu mỗi bên, lọc lời tục, có thể tách một nhóm vàng khỏi nhóm đỏ. Gửi phe trong cờ bot. HUẤN LUYỆN có kịch bản riêng. Bot có đường vòng khi bị chắn trên địa hình.
- FOREST.md mô tả 4 mức đồ họa lúc nạp trận. Địa hình dùng hàm dốc, đồi và rãnh cố định. MAP_PROMPT.md hướng dẫn dem_to_map.py nhập lưới cao độ ASCII theo mét. Đã kiểm tra mẫu tổng hợp 39×45, chưa khảo sát địa danh thật.
- Godot 4.8 OpenGL. Chạy godot --headless --path . --script res://forest_test.gd -- --test và thêm --pass cho đèo. Hai phiên ENet trên một máy qua cả hai map với hai mức đồ họa khác nhau. Test tạo tình huống tranh cãi, ngắm phe cũ, gây sát thương, kiểm đường tới tài liệu rồi đặt hai người tại lều để xác minh thắng. ai_test, terrain_test, mission_test và online_test đã qua khi phát triển. Chưa đo FPS trên máy yếu hay kiểm tra Radmin hai máy vật lý.
- Tạo gói bằng python package_classic.py ten-moi.zip, không kèm profile, nhạc cá nhân, cache hoặc GLB cũ. RC2 là bản thử trước Gói 1.
- Gói AimForge-Classic-0.1-rc2.zip đã giải nén sạch và chạy qua AIMFORGE_TEST_OK. Bài verify_ten giới hạn tình huống chạy nhanh cho bot nóng tính để không xung đột với kiểu di chuyển chậm.

## Gói 1 • thay đổi cục bộ chờ Patch 1
- gear.gd, main.gd, ultra.gd bỏ cắt mặt sau bằng rear_limit cho L40 và S7, dùng độ dịch riêng như V12, ARC và SG8. P9 giữ nguyên. Co-op dùng ống ngắm cá nhân góc thứ nhất, giữ nòng chuẩn, không đèn và chưa đồng bộ hình phụ kiện cho người khác. Duel Online giữ súng cơ bản.
- coop_ads_test.gd chạy --headless --script res://coop_ads_test.gd -- --test đạt 24 cấu hình mỗi phía, online_test.gd qua tới COOP_FIVE_PLAYERS_LATE_WATCH_RETURN_OK. Kiểm ảnh ARC red dot trên Rừng Đêm hai phía. Chưa tái hiện chính xác ảnh lỗi ARC trước sửa. Chưa phát hành patch.

## Gói 1 • tiếp nối Patch 1 cục bộ, giao thức 28
- Chưa phát hành. Tất cả máy co-op phải cùng bản mới. Nhiệm vụ riêng cho Rừng Đêm và Đèo Thông Đen. Offline chạy cùng mô phỏng host với một người và không mở socket. Kỷ lục tách riêng.
- Nhiệm vụ và Vượt ải co-op có Trang bị. Chọn P9 hoặc R6, hai ô còn lại chọn súng dài khác nhau hoặc ghép thêm một lục cùng mẫu để cầm đôi. Đạn gộp 30/12 cho song lục. R6 là biến thể dùng chung chỉ số sát thương P9, có ổ 6 viên và nhịp bắn riêng. Phím 1–3 đổi súng, V thay dao nếu phím dao cũ là 3. Z đổi trong Điều khiển. L bật đèn sau lắp. Ống 8×, nhiệt 4×, mini, laser và nòng. Host kiểm tra cấu hình, đồng bộ phụ kiện và biến thể. Laser hiện là tia trang trí tầm ngắn. Nhiệt mô phỏng bằng lớp mesh riêng, chưa kiểm tra mọi góc che khuất. Không thay đổi ZIP Gói 1 gốc.
- flight.gd tính độ rơi theo trọng lực 9.80665, xấp xỉ thời gian bay có cản, cự ly chỉnh tâm riêng, va chạm thể tích nhân vật và kiểm tra vật cản từng đoạn tối đa 8 m. Áp dụng giao chiến với nhân vật trong Duel, co-op, ải và nhiệm vụ. Đã bổ sung thời gian bay và gió ở mục kế tiếp.
- Kiểm thử Godot 4.8 với --headless --path . --script res://TEN.gd -- --test. flight_test kiểm tra tâm 7 loại, S7 ở 200 m thấp hơn 0,148 m và bị chặn bởi tường. armory_test, forest_test và online_test đã qua trên một máy. coop_ads_test đạt 42 trường hợp mỗi phía với sáu mã súng gốc. Chưa thử hai máy vật lý.


## Patch 1 cục bộ • thời gian bay và gió
- projectiles.gd quản lý đạn theo từng trận. Mỗi lần cập nhật dùng hàm nghịch đảo thời gian bay trong flight.gd, chia cung bay thành đoạn tối đa 8 m, so với các vùng va chạm đang di chuyển rồi kiểm tra vật cản. Tính sát thương tại va chạm, giữ loại súng khi khai hỏa. Không làm chậm dao. Chủ phòng mô phỏng đạn, khách nhận kết quả. Không dùng chung hàng đợi giữa các trận.
- Gió ngang thay đổi theo đồng hồ trận, lấy mẫu lúc rời nòng. Độ dạt phụ thuộc phần thời gian tăng do lực cản. Chỉ báo gió ngang khi ADS L40/S7. Đây là mô phỏng game, chưa có vùng khuất gió hoặc khí tượng thực. Áp dụng khi giao chiến với nhân vật, không thay cơ chế tính thời gian bám bia laser.
- duel.gd ước lượng vận tốc ngang từ mẫu nhìn thấy gần đây, bù hướng theo cấp bot. Khi chơi trên map tùy chỉnh, bot bước vào sân lúc cửa mở để tránh dừng ngoài biên. Kiểm tra kỷ lục theo khung hình viên cuối chạm đích.
- flight_test.gd kiểm tra mục tiêu chạy ngang 4 m/s ở 200 m, bắn thẳng trượt, đón trước trúng, đổi hướng giữa đường trượt, ở 30/60/144 Hz. S7 mất khoảng 0,240 s, gió ngang 5 m/s làm dạt 0,057 m. Đã qua smoke, mission_test, ai_test và forest_test trên máy phát triển. Chưa phát hành ZIP hoặc patch mới.

## Patch 1 • hiệu năng Giai đoạn 1
- room.gd, map_library.gd và main.gd chuẩn bị các ải JSON qua WorkerThreadPool khi mở mục Nhiệm vụ hoặc chủ phòng đổi map. Giữ cache trong phiên. Màn tải hiển thị trước dựng cảnh. Lượt render đầu chạy dưới màn tải. Khách co-op vẫn có đường kiểm tra đồng bộ khi nhận map chưa có sẵn.
- Ba ô vũ khí lưu bằng ConfigFile ở user://mission_loadout.cfg sau khi xác nhận trang bị. Kiểm tra dạng dữ liệu và dùng P9 / ARC / SG8 nếu tệp thiếu hoặc hỏng.
- Đo Cao và Ultra 1080p. Phản hồi đầu khi mở Rừng Đêm lần đầu giảm từ 1633/2087 ms còn 13/11 ms. Bắt đầu đến điều khiển được là 4,80/5,33 giây, trước đó 4,43/5,15 giây. FPS giao tranh 28,85/19,04 trong lượt đo sau. Bước dựng cảnh vẫn đồng bộ và FPS là phần việc Giai đoạn 2. armory_test và forest_test qua, đã kiểm lưu/mở lại trên các tiến trình riêng. Bản cục bộ chờ đại ka nghiệm thu Giai đoạn 1.

## Patch 1 • hiệu năng Giai đoạn 2
- forest_ops.gd gom cây cỏ theo ô 12 m, cây xa có LOD nhẹ, Cao và Ultra giảm tầm bóng, đèn trại bỏ đổ bóng. Giữ hình học va chạm và đường đi AI. Occlusion culling thử ở trại kém hơn nên để tắt. AFM thực vật dùng màu đỉnh và vật liệu đục.
- Rừng Đêm 1080p gần trại. Cao giảm primitive/frame từ 2,91 triệu xuống 152 nghìn và FPS từ 28,85 lên 31,33. Ultra từ 11,42 triệu xuống 441–451 nghìn và FPS từ 19,04 lên 24,37–30,59. Ultra có ngoại lệ tới 3,77 giây khi xuất phát, cần đo tiếp để tìm nguyên nhân. Đạt hai bài forest_test, gồm Rừng Đêm và Đèo Thông Đen, qua hai phiên trên một máy.
- performance_hud.gd, main.gd và net_match.gd thêm Bảng hiệu năng trong Hiển thị và menu Esc của Nhiệm vụ/co-op. Sáu chỉ số bật tắt độc lập và lưu vào profile. Đã chạy bài kiểm tra HUD bằng Godot headless. Chờ nghiệm thu trên ổ E.

## Patch 1 • Giai đoạn 3.1 • cây thông
- forest_trees.gd và forest_ops.gd dựng ba mẫu thông theo thủ tục. LOD gần 6.106 tam giác, trung 528, xa billboard alpha cutout 2. Shader lấy cùng gió với đạn. Tán và cành nhỏ xuyên đạn, thân dùng collider cũ. AI giảm tầm nhận biết khi nhìn xuyên vùng tán. Pool tối đa 72 mảnh.
- projectiles.gd, coop.gd và room.gd đồng bộ gãy cành trang trí từ host, gồm trạng thái khi khách vào. Giao thức 29. Đã kiểm cả hai map co-op trên cùng máy, có bài xác minh đạn tới cành, thân chắn, khách nhận trạng thái và pool tự ẩn mảnh.
- Giao tranh 1080p Rừng Đêm đạt 32,52 FPS Cao và 29,18 FPS Ultra trong lượt đo. Ultra lần vào đầu 10,23 giây, lần vào lại 4,06 giây. Cao có khung ngoại lệ 3,59 giây lúc xuất phát. Chờ nghiệm thu cây trước khi chuyển sang cỏ.

## Patch 1 • Giai đoạn 3.2 • cỏ rừng
- forest_grass.gd, forest_ops.gd và coop.gd. Cỏ thấp rẽ và dựng lại, cỏ cao rung theo tốc độ. Mẫu chuyển động lấy vị trí chân người chơi/bot trên mỗi máy, không thêm gói mạng. MultiMesh ô 12 m. Cụm cỏ cao nhất quán giữa các mức đồ họa, giảm tầm nhận biết của AI khi điểm ngắm nằm trong vùng cỏ. Đạn vẫn bay qua.
- Godot 4.8 qua fixture 10 nguồn chuyển động đồng thời và hồi quy forest_test cả hai map trên cùng máy. Đã render Cao và Ultra. Đo gần trại 1080p, Cao 12,19 FPS lượt có khung 7,41 giây và 32,34 FPS lượt lặp. Ultra 31,38 FPS. Chưa đạt 60 FPS ổn định. Chờ nghiệm thu cỏ trước khi làm đá.

## Patch 1 • đo lặp và tối ưu giao tranh rừng
- coop.gd giãn bot rừng khoảng 24 Hz theo pha, quét ứng viên mỗi 120 ms và cập nhật điều phối/HUD khoảng 10 Hz. Trước sửa, ba phần tốn nhất là AI, tia nhìn và hoạt ảnh bot. Tắt riêng từng phần trên bản đo để đối chứng.
- main.gd và room.gd làm nóng cảnh theo bốn hướng, vũ khí gốc, ống ngắm và các hiệu ứng chung dưới màn tải. Ghi khung kéo dài kèm giai đoạn trận, process, physics, draw call và số đạn. Chưa phủ mọi biến thể VFX tạo động.
- Dựng sẵn examples/forest_night.afnav và examples/pine_pass.afnav bằng tools/bake_forest_nav.gd. terrain.gd/map_data.gd/map_library.gd nạp đồ thị khi nguồn khớp. package_classic.py đưa cache vào gói. CACHE_PARITY_OK cho từng nút và cạnh, có kiểm tra fallback. forest_test qua cả hai map trên cùng máy.
- Bài cố định 1080p Cao, 5 bot, 20 phát ARC, 240 khung. Trung vị 3 lượt sạch từ trước 26,279 ms/khung và 18,470 ms process xuống 16,600 ms và 9,039 ms. Physics trung vị 1,401 → 1,455 ms. Không có khung giao tranh trên 100 ms sau sửa. Lượt qua loading thật vẫn 17,102 ms/khung và có 5 khung loading trên 100 ms. Dừng tại đây, mục tiêu ổn định chưa đạt trên mọi lượt, chưa làm model mới.

## Patch 1 • sửa sơ cứu và HUD offline
- main.gd, dressing_view.gd và room.gd tạo/nạp sẵn bộ gắp và băng ở nhánh offline, làm nóng trong loading rừng. Cả hai băng chân gắn theo mesh chân, camera không bị phủ kín trong ảnh thử. Nhả H hủy đúng. Co-op và camera đồng đội giữ trình bày mặc định.
- net_match.gd và coop.gd sửa HUD rừng một người. room.solo bỏ ghi ONLINE ở lớp cha. Bài mô phỏng 300,2 giây không có khung đọc được chữ ONLINE. Chưa test co-op qua mạng và chưa chơi tay đủ 5 phút.
- Render mức Cao. Khung mở sơ cứu 76,42 xuống 18,37 ms lần đầu, khung vào quấn 2.637,81 xuống 21,26 ms. Giao tranh có bot bắn trả vẫn có khung dài. Bài seed 915220 trung vị 17,387 ms. Bài giao tranh thật 21,152 ms TB, 366,709 ms max và 3 khung vượt 100 ms. Dừng chờ nghiệm thu hai lỗi trước khi làm các tối ưu còn lại.


## Patch 1 • điều tra khựng bằng F9 offline
- frame_recorder.gd giữ tối đa 24.000 khung trong RAM và lưu CSV cùng metadata khi dừng. F9 chỉ bắt trong trận offline. Các điểm đo chung ghi thời gian AI, tia, pose, đạn, hiệu ứng, âm thanh, HUD, bộ đếm render và sự kiện. Công tắc B/D chỉ có trong kịch bản. Không sửa gameplay hoặc model. Chưa chạy hồi quy co-op.
- Đã chạy PCK ngoài Editor trên Godot 4.8 Compatibility. Máy dùng nguồn AC và RTX 4050 Laptop. Bài Rừng Đêm Cao cùng seed 915220, 5 bot, mỗi ca 3 lượt, có đạn bắn trả. Trung vị ms/khung A 22,343, B 13,277, C 21,960, D 21,338. Số khung trên 50 ms tương ứng 12/3/12/5. Trong 32 khung dài, 6 khung có main._process chiếm ít nhất 65%, 26 khung chưa rõ.
- AI là phần tải lớn nhất đã đối chứng. Tia heightfield và quét solids là điểm nóng trong script. Tắt dựng hiệu ứng giảm khung dài, chưa xác nhận chi phí biên dịch shader. GPU viewport có mẫu, PresentMon bị từ chối quyền ETW. F9 đã thử ngoài Editor và lưu được CSV 7 khung cùng metadata. Báo cáo và dữ liệu lưu riêng ngoài dự án. Chờ duyệt trước khi sửa hiệu năng.



## Patch 1 • bước 1 • làm nóng hiệu ứng hit đầu offline
- classic_surface.gd, gore_fx.gd, main.gd và room.gd. Dựng TriangleMesh của thân bot, 12 emitter, vết máu và vết thương trong màn tải. Vẽ instance thật qua ba khung rồi giữ lại để dùng trong trận. Dọn hiệu ứng theo vòng đời arena. Chỉ bổ sung làm nóng và giữ pool cho offline. Bài co-op headless Rừng Đêm qua TWO_PLAYERS_INTEL_WIN_OK.
- PCK ngoài Editor, RTX 4050 Laptop, cùng bài seed 915220 và 12 lượt. Lượt mới đi qua màn tải thật, lượt cũ bypass. A trung vị giao tranh 22,343 → 19,429 ms. Hit đầu trung vị 106,709 → 35,458 ms, riêng CPU hiệu ứng 17,303 → 0,325 ms. Hai trận A liên tiếp có hit đầu 175,781 và 42,749 ms. D có lượt hit đầu 60,906 ms dù tắt dựng hiệu ứng. Chưa đạt dưới 33 ms ổn định. Nguyên nhân phần khung dài còn lại chưa rõ.
- Chờ đại ka chơi thử bước 1. Chưa sửa tia, vật cản hay lịch AI.



## Patch 1 • bước 2 • tia địa hình và vật cản offline
- heightfield.gd, terrain.gd, solid_ray_grid.gd, duel.gd, coop.gd và gore_fx.gd. Offline duyệt giao điểm hàng/cột/đường chéo theo thứ tự, giữ nội suy cũ. AABB tĩnh chia ô 8 m cho truy vấn có vật chắn, dùng lại lưới giữa bot. Map thưa và tia dài giữ quét tuyến tính. Co-op qua mạng dùng đường tia cũ. Chưa thay lịch AI hoặc đạn.
- Trên sáu map, khớp 42.952 truy vấn AABB, 24.624 tia heightfield và 1.233 kết quả mặt va chạm đầy đủ. PCK ngoài Editor RTX 4050 Laptop, đo đủ 12 lượt Rừng Đêm seed 915220. Ca A toàn khung 19,429 → 23,577 ms, AABB 314,56 → 19,00 lần/khung. Đối chứng xen kẽ cùng tiến trình, blocked 2,605 → 2,185 ms, heightfield 1,895 → 1,585 ms, toàn khung 21,084 → 20,608 ms. Chưa xác nhận tăng FPS ổn định, chưa đạt 16,7 ms.
- flight_test và forest_test Rừng Đêm qua. heightfield_test còn assertion dòng 114 và 132, tái hiện trên PCK bước 1. Chưa chơi tay. Dừng ở bước 2.



## Patch 1 • bước 3 • giãn lịch AI offline
- duel.gd, coop.gd và squad.gd. Quyết định chiến thuật 10 Hz, nhìn khoảng 12 Hz khi tìm và 20 Hz khi đang theo dõi, lệch pha theo slot. Tìm mục tiêu Nhiệm vụ offline khoảng 125 ms, kiểm tra góc bắn thật trước khi khai hỏa. Giữ nhịp cập nhật chuyển động, đạn và co-op qua mạng.
- Đã chạy PCK ngoài Editor trên RTX 4050 Laptop. Bài cũ Rừng Đêm seed 915220, 12 lượt. Ca A trung vị 23,577 → 20,848 ms/khung. CPU AI 5,271 → 4,833 ms và tia nhìn 1,887 → 1,248 ms. Hai khung trên 100 ms, max 179,090 ms. Chưa đạt 16,7 ms.
- Bài phản ứng 15 lượt ở 5 m, cùng thiết lập 200 ms. Trung vị lộ mục tiêu đến khóa 33,201 → 25,496 ms, đến bắn 242,447 → 234,910 ms, riêng khóa đến bắn 209,026 → 208,481 ms. Cả hai bản bắn đủ 15/15. Qua 5 lượt kiểm không dùng tiếp mẫu nhìn cũ để bắn, ai_test, flight_test và forest_test Rừng Đêm.
- Ca A physics monitor 2,957 ms và CPU viewport 5,166 ms. Đối chứng PhysicsServer3D bật/tắt hai lượt mỗi bên không giảm monitor nhất quán. Có 0 đối tượng động hoạt động và 0 cặp va chạm trong bài bổ sung. Scale 3D 0,5 cho CPU viewport 5,141 ms, gần ca A. Chưa xác định nguồn phần monitor physics còn lại. Chưa chơi tay, dừng sau bước 3.



## Patch 1 • CPU dựng hình và đo lại monitor physics offline
- forest_ops.gd gom chi tiết tĩnh của trại theo vật liệu và ô 12 m, giữ vật thể nhiệm vụ và va chạm. Cao chuyển cây sang LOD trung bình ở 20 m thay cho 25 m, riêng offline. frame_recorder.gd giữ cột cũ và ghi rõ semantics monitor vào metadata. Chưa đổi cấu hình physics, âm thanh hay co-op.
- Đo PCK ngoài Editor RTX 4050 Laptop. Ca ẩn cây giảm CPU viewport 5,126 → 4,318 ms, ca ẩn BoxMesh trực tiếp giảm còn 4,401 ms. Sau sửa, ca A ba lượt CPU viewport 5,126 → 4,571 ms, draw call 343,43 → 300,02 và 20,764 → 19,038 ms/khung. Còn một khung trên 100 ms, max 187,376 ms.
- Monitor physics là cực đại một bước trong cửa sổ khoảng 1 giây. Profiler theo khung đo trung bình 0,949/0,882 ms khi PhysicsServer3D bật và 0,880/0,953 ms khi tạm ngưng, 0 cặp va chạm. Chưa quy được nguồn đỉnh physics riêng lẻ.
- Bài dài 1.200 khung có bot bắn trả đạt 20,483 ms/khung, 1% low 20,44 FPS, P99 41,013 ms, max 62,874 ms. Chưa đạt 60 FPS ổn định. Ba khung dài nhất có 23,61–29,56 ms ở đường gọi âm thanh. Chưa tách tiếp phần đó. forest_test Rừng Đêm qua trên một máy. Báo cáo tổng hợp và CSV lưu ngoài dự án.


## Patch 1 • văng bộ phận và quấn băng thân offline
- gore_fx.gd chuẩn bị mesh đầu AFM đã tách trong màn tải, vẽ mẫu đầu và tạo sẵn vật thể cùng các nút hiển thị mảnh. Tái sử dụng mảnh theo giới hạn hiệu ứng sẵn có. Ghi chi phí chuẩn bị nguồn mảnh vào F9. Không đổi sát thương, điều kiện tách hoặc nhịp đạn.
- main.gd giữ tọa độ vết thân trong không gian model nếu phép chiếu trượt. dressing_view.gd cho vết thương, thao tác và dải băng dùng cùng lát ngang của thân ở tọa độ trúng. combat.gd cho dải băng và thao tác nhìn từ ngoài bám cùng điểm trong offline.
- PCK ngoài Editor, RTX 4050 Laptop, bài gọi trực tiếp hiệu ứng trên Rừng Đêm. Văng đầu đầu tiên 47,883 → 0,349 ms CPU; từ lúc gọi đến frame_post_draw kế tiếp 60,563 → 6,368 ms. Đã tạo 10 mảnh đầu, tay và chân. Bài vị trí băng ngực/bụng qua ở bốn preset. Phép thử không đo cả khung giao tranh và chưa kiểm chơi tay.
- forest_test Rừng Đêm qua hai client trên cùng máy với TWO_PLAYERS_INTEL_WIN_OK.


## Patch 1 • một container 20 ft ở Rừng Đêm offline
- Snapshot bản ổ E nằm ở b809d61 trên work/forest-container20. Snapshot bỏ thư mục local cùng shader cache đã có trong cây Git cũ. Không đưa profile, cache đầu máy hoặc nhạc cá nhân vào commit mới.
- Container đóng kín do script tools/blender/container20.py tạo bằng Blender 5.3.1, gốc ở tâm đáy, một surface AFM, một LOD và 1.104 tam giác. Loader AFM không đọc hay tạo normal. Shader AFM mặc định dùng vertex color unshaded. Bevel, gân và màu mặt giữ hình cạnh, tách đỉnh chỉ cần cho màu khác mặt hoặc cho normal riêng nếu sau này có pipeline lit.
- Tâm X/Z (-14,-34), đáy Y=5, yaw 90 độ. Dài 6,06 m, rộng 2,44 m, cao 2,59 m, khớp container20 trong props.gd. Lối tây trống 3,78 m theo biên hình học, 3,18 m nếu tính mép lưới điều hướng lùi 0,60 m. Một hộp WALK|SHOT riêng phủ thân. Map_library ghép một prop vào bản offline, tải đồ thị forest_night_offline.afnav. Map mạng giữ nguồn và cache cũ.
- Godot 4.8 Compatibility trên RTX 4050 Laptop. Đo A/B xen kẽ cùng PCK, seed 915220, 5 bot, 179 khung/lượt, 3 lượt mỗi cấu hình. Trước → sau trung vị TB 18,618 → 18,914 ms, P99 33,562 → 36,953 ms, 1% low 28,945 → 26,321 FPS, trung vị draw call 296,49 → 297,88. Max trên ba lượt 197,739 → 77,662 ms, biến động giữa lượt. Chưa đạt 60 FPS ổn định.
- Đối chiếu tia mesh và hộp trên 4 mặt với sai lệch dưới 6 cm, đường đạn và sight test bị chặn. Bot dùng plan/follow từ 5 cổng đến đích thử, qua bài chạy đường riêng và bài kiểm trong scene. Forest_test co-op nguyên bản qua TWO_PLAYERS_INTEL_WIN_OK trên một máy. Đã chụp ảnh game ở khoảng cách mặt thân 3 m và 20 m. Chưa chơi tay toàn nhiệm vụ, chưa kiểm mạng hai máy thật. Dừng để đại ka thử vật mẫu.

## Patch 1 • trại và cây cỏ Rừng Đêm offline chờ nghiệm thu
- Một dãy bao cát AFM 704 tam giác ở X/Z (10,-27,5), kích thước 3,20 × 0,56 × 0,96 m, lối giữa bao và thân cạnh nó rộng 3,165 m. Một chòi AFM 1.368 tam giác ở (14,-45), kích thước 4 × 4 × 7 m, lối phía đông 3,0 m. Chòi có vách, cột, giằng và ô quan sát, chưa có lối leo. Dựng bằng tools/blender/forest_camp_props.py với Blender 5.3.1. Dựng lại forest_night_offline.afnav.
- forest_trees.gd, forest_grass.gd và forest_ops.gd dựng lại gốc và thân thông, tách cành, tạo lá kim có khe, tạo cỏ lá cong và bụi có lá. map_data.gd bỏ phần vẽ hộp thân cũ trong biến thể offline, vẫn dùng các hộp đó cho va chạm. Vùng tán/cỏ dùng cho AI, gió và quy tắc xuyên đạn của lá giữ theo map cũ.
- Đo tách địa hình trên PCK trước sửa, cùng seed 915220, ba lượt/ca mức Cao RTX 4050 Laptop. Gốc 26,185 ms/khung. Chỉ làm phẳng mesh hiển thị 28,127 ms. Làm phẳng cả mô phỏng và dựng lại đồ thị trong bài đo 24,240 ms, thời gian truy vấn heightfield 1,596 → 0,008 ms/khung. Ca mô phỏng phẳng thay bố cục tầm nhìn và đường đi. Khung 888,783 ms của lần đầu ca gốc chưa quy được cho độ nhấp nhô. Không thay địa hình trong bản chơi.
- PCK mới ngoài Editor ba lượt seed 915220, trung vị 20,006 ms/khung, P99 40,096 ms, 1% low 20,94 FPS. Còn một khung trên 100 ms, max 186,954 ms. Các lượt đo chạy tách tiến trình, không quy toàn bộ chênh lệch cho model. Bài kiểm offline qua đủ 5 cổng, tia qua phía trên bao cát và ô quan sát, bị chặn bởi bao, cột và vách. Đã chụp bốn ảnh game. Chờ chơi thử tay, đồng bộ co-op và phát hành Patch 1 sau nghiệm thu.


## Patch 1 • đồng bộ Rừng Đêm và giao diện Noel
- Offline, host và khách dùng cùng examples/forest_night.json và forest_night.afnav. Container, bao cát, chòi gác, cây/cỏ đã dựng lại và va chạm dùng chung. Lưới đã dựng lại với 14.884 điểm và 32.043 cạnh. Giao thức phòng lên 30, cả hai máy cần chạy cùng bản. Giữ dữ liệu map Đèo Thông Đen.
- Co-op và offline cùng dùng lịch AI chia pha, truy vấn tia qua lưới, pool hiệu ứng và sơ cứu bám vị trí vết thương. Host vẫn xử lý mô phỏng co-op. F9 vẫn dành cho offline.
- Tán Rừng Đêm dày hơn nhờ cành lá rộng và mặt cắt lá kín hơn. Số nhánh, số mặt mesh, va chạm và vùng che tầm nhìn AI giữ nguyên. Trang Hiển thị tách nút Bảng hiệu năng khỏi Đồ họa kẻ địch. Trang Điều khiển chia hai nhóm, giữ phím và tùy chọn nhấn/giữ. Chọn phong cách Noel sẽ có tuyết và dây đèn động ở menu Chơi.
- Godot 4.8 Compatibility chạy PCK ngoài Editor trên RTX 4050 Laptop. Đã chụp menu Noel, Hiển thị, Điều khiển, cây cỏ và khu trại. Bài offline kiểm đường đi từ 5 cổng, lối bao cát 3,165 m và lối chòi 3,0 m, kiểm tia qua khe và thân vật cản.
- Bài co-op ENet trên cùng máy xác nhận host/khách và offline có cùng bản đồ, dùng lưới dựng sẵn và kiểu sơ cứu đã căn. Rừng Đêm và Đèo Thông Đen qua TWO_PLAYERS_INTEL_WIN_OK. Bài online qua ONLINE_LOOPBACK_OK và COOP_HELMET_TOGGLE_VIEW_AUDIO_OK. Bài AI qua AI_5_BOTS_3000_TICKS_OK. Chưa chơi tay hoặc thử hai máy qua Radmin.
- Bài giao tranh offline seed 915220 ở mức Cao, 5 bot có bắn trả, ba lượt. Trung vị frame TB 23,841 ms so với báo cáo trước 20,006 ms. P99 46,987 ms, 1% low 20,777 FPS. Lượt đầu chạy cùng bài kiểm khác, thời gian tải 41,108 giây và có 7 khung trên 100 ms (max 1.078,136 ms). Hai lượt sau tải 1,779–1,882 giây, max 48,425–51,018 ms. Chưa cô lập nguyên nhân chênh lệch, chưa đạt 60 FPS ổn định. Giữ bản thử để chơi kiểm tra trước khi công bố bản tải Patch 1.


## Phát hành Gói 1 • Patch 1
- Bản ổ E đã cài pack1-patch1 qua cùng trình cài Windows. radio.gd và yt_download.gd khớp SHA-256 với hai tệp đại ka gửi. Kho nhạc, bản đồ và hồ sơ cá nhân nằm ngoài payload, profile.cfg ở ổ E giữ nguyên hash.
- Bản tải [Patch 1](https://github.com/haohiepqb2013-ai/AimForge/releases/tag/pack1-patch1) dùng game [Gói 1](https://github.com/haohiepqb2013-ai/AimForge/releases/tag/pack1) làm nền. Thoát game, chạy Setup và chọn AimForge.exe. Dữ liệu game cập nhật theo lô, hoàn tác nếu lỗi. Trình cài từ chối Gói 2 và bản có số patch mới hơn. Giao thức co-op 30, các máy cần cùng bản.
- Dựng ZIP đầy đủ và payload theo package_classic.py và pack_patch.py như quy trình đầu. Biên dịch tools/PatchInstaller.cs bằng csc Windows, target winexe, tham chiếu System.Windows.Forms.dll, System.IO.Compression.dll và System.IO.Compression.FileSystem.dll, nhúng ZIP patch với tên resource PatchPayload. Trình cài lấy version đích từ payload, dùng tiếp cho các patch tích lũy thuộc Gói 1. Nguồn game và mã trình cài ở nhánh bàn giao. SHA-256 Setup: 7508db7523ba95c2fd6302d6bbe65bff731ec5538a43550987540fd3a542472a.
- Đã cài trên bản giải nén Gói 1 đúng SHA-256, cài lại cùng bản, so nội dung từng tệp trong payload và kiểm tra giữ nguyên dữ liệu mẫu local, maps, music, profile.cfg. Đã thử lỗi ghi để xác nhận hoàn tác, từ chối Gói 2 và bản mới hơn.
- Bản đã cài qua AIMFORGE_TEST_OK, RADIO_LOCAL_ID_3D_OK, TWO_PLAYERS_INTEL_WIN_OK, ONLINE_LOOPBACK_OK và COOP_WIN_SCORE_RECORD_OK bằng Godot 4.8. Bài YouTube dùng tiến trình giả, xác nhận xử lý lỗi nền. Chưa kiểm tra tải YouTube thật hoặc LAN trên hai máy. Công cụ yt-dlp, ffmpeg/ffprobe và Deno do người chơi cài riêng nếu dùng URL YouTube.


## Sửa sơ cứu bụng, phụ kiện sảnh và song lục sau Patch 1
- Nhiệm vụ offline và co-op chiếu vết trên mặt trước áo AFM tại độ cao điểm va chạm, dùng tọa độ thân do host xác nhận. Băng bám vào mặt bụng, góc máy và cổ tay lùi khỏi áo. Tay cầm cuộn đi về một bên để thấy vùng băng. Đã dựng thử ba vị trí thân qua cả 4 mức đồ họa Compatibility, gồm bụng dưới hai bên và vết trên ngực.
- Trang bị trong sảnh cho chọn phụ kiện theo từng mẫu súng gồm ống ngắm, nòng, đèn và laser. Hồ sơ loadout cũ vẫn đọc được, lấy cấu hình phụ kiện trước đây làm mặc định. Cấu hình đã chọn vào trận cùng bộ súng và có thể đổi qua xưởng trong trận. Hai khẩu lục ghép cặp cùng mẫu dùng cùng bộ phụ kiện.
- Song P9 có 15 viên mỗi bên, song R6 có 6 viên mỗi bên. Phím bắn ngắm mặc định chuột trái/phải lần lượt bắn tay trái/phải, không dùng ADS khi cầm cặp. Cả hai khẩu vẫn cầm khi nạp. Bên đầy không nạp, nếu thiếu cả hai thì nạp phải rồi trái. P9 tách băng cũ và gài băng mới, R6 mở ổ quay. Host xác thực số viên và đồng bộ trạng thái nạp từng tay.
- Godot 4.8 đã qua kiểm tra song lục offline, LAN loopback, trang bị gửi lên host, tọa độ bụng chủ/khách, Nhiệm vụ Rừng Đêm hai người, và 42 cấu hình ADS súng đơn trên host/khách. Đã render băng bụng và nạp từng tay. Chưa chơi tay giữa hai máy thật.
- Bản sửa địa phương dùng giao thức 31. Bản tải Patch 1 trên GitHub vẫn dùng giao thức 30. Hai người cần cùng bản để vào phòng. Chưa công bố bản tải mới.
- Hồi quy Online chạy riêng qua COOP_FIVE_PLAYERS_LATE_WATCH_RETURN_OK. Lượt chạy song song trước đó trượt kiểm tra ngồi của máy khách; lần chạy riêng không tái hiện.


## Nhiệm vụ Bãi Tiếp Vận Đông
- Bản đồ mới dùng nền phẳng 48 × 50 m, phong cách sân kho ngoài trời với container, hàng rào, cây ven sân và bê tông. Sàn bốc dỡ cao 2,59 m có hai cầu thang 2,7 m từ hai phía. Thang đứng ở mặt nam, áp sát nhìn vào thang rồi nhấn phím Nhảy để leo. Trên sàn, áp sát miệng thang và nhìn ra ngoài để xuống. Bot dùng hai cầu thang.
- Dời hộp ở chân cầu thang nam tới X/Z (-8,8; 2,8). Mép hộp còn cách cầu thang 2,7 m, đủ để tách lối ngang khỏi dòng đi cầu thang. Đồ thị từ examples/depot_east.json nướng lại thành depot_east.afnav có 7.723 điểm và 21.560 cạnh.
- Gộp cây cỏ theo ô 16 m, giảm mật độ cỏ ở mức Tốc độ, cắt tầm vẽ cỏ theo cấp đồ họa và giới hạn bóng ở 43 m (Cao), 55 m (Ultra). Tách pha AI theo lịch có sẵn, dùng nạp nền và làm nóng vật liệu cho bản đồ này ở cả offline/co-op. Nguồn map hiện có giữ nguyên.
- Godot 4.8 qua kiểm tra khoảng hở hộp, đi cả hai cầu thang và tìm đường từ đủ 5 cổng lên sàn, leo xuống/lên trực tiếp và đồng bộ leo co-op trên một máy. Rừng Đêm vẫn qua TWO_PLAYERS_INTEL_WIN_OK. Ca cũ check_ceiling của vault_test vẫn trượt ở dòng 78, tái hiện trên ổ E trước khi chép map mới. Các ca trèo khác chạy tiếp và qua.
- Đã triển khai vào bản chơi ổ E. Vào Chơi → Nhiệm vụ → Bãi Tiếp Vận Đông. Với co-op, chủ phòng chọn Nhiệm vụ rồi chọn cùng map. Chưa phát hành bản tải mới và chưa thử qua hai máy vật lý.
- Bản sau dời hộp render ở 1440×900 mức Cao, RTX 4050 Laptop, Godot 4.8 Compatibility. Mẫu 150 khung sau làm nóng đạt trung bình 13,81 ms, trung vị 12,75 ms, P99 19,52 ms, max 109,25 ms. Có một khung trên 100 ms, lượt đo chạy cùng bài kiểm tra headless. Chưa kết luận 60 FPS ổn định.


## Thang đứng và leo mép cao ở Bãi Tiếp Vận Đông
- Thang bắt được người đứng lệch tối đa gần 1 m, từ sát chân lên tới khoảng 1,82 m. Nhìn về thang rồi nhấn Nhảy. Trên sàn, nhìn ra miệng thang và nhấn Nhảy để xuống. Vẫn kiểm tra từ vị trí thật đến cả hai mặt sàn. Đã thử tiếp cận lệch và đứng sát.
- Leo bệ từ khoảng 0,90 m bằng hai tay. Mép trên 1,78 m tới 2,08 m cần chạy tới trước khi nhấn Nhảy. Lấy đà đo vận tốc dịch chuyển thực, tối thiểu 2,8 m/s về phía mép. Dạng cao có pha bật lên, bám mép, chân đạp thân vật cản, kéo và chống người qua mép. Chỉ nhận bệ đứng được, có chỗ cho hai tay và khoảng không cho cơ thể. Khoá bắn trong lúc trèo.
- Người chơi và bot dùng chung dò mép và kiểm tra va chạm. Bot có thể chọn thang khi đổi tầng, chạy lấy đà lên bệ cao và hiện hai tay bám. Co-op truyền tư thế leo của người và bot khi đang leo. Giao thức 32, chưa phát hành bản tải mới.
- Giữ mục tiêu của Bãi Tiếp Vận Đông. Thêm hộp cao 1,97 m tại X/Z (12,8; 12,6) để thử, bệ 1,02 m đã có để thử đứng kéo. Nướng lại depot_east.afnav với 7.667 điểm và 21.366 cạnh.
- Godot 4.8 xác nhận leo thang lên/xuống offline và co-op, leo dưới mức đầu và chạy leo hộp cao, chọn đường thang và leo hộp của bot, đồng bộ tư thế người chơi khi chạy leo. Đã dựng ảnh hai tay bám và bot đạp vách. Bài Rừng Đêm và trang bị co-op qua. Test trèo cũ vẫn còn lỗi check_ceiling dòng 78 như bản trước, các ca trèo hộp qua với thời lượng mới. Chưa kiểm co-op qua hai máy thực.
- Chạy lại từ thư mục ổ E. Qua DEPOT_SOLO_LADDER_UP_DOWN_OK, BOT_LADDER_AND_RUNNING_MANTLE_OK, DEPOT_COOP_LADDER_OK, COOP_SPRINT_SPACE_MANTLE_POSE_OK và COOP_BOT_CLIMB_POSE_OK. Hồ sơ cá nhân giữ nguyên SHA-256 sau khi chép.


## Sửa hụt leo khi bấm phím sớm
- Tái hiện ở bản ổ E bằng đường InputEventKey. Khi chạy về hộp 1,97 m và nhấn Space từ khoảng 2,1 m, bản trước nhảy thường rồi dừng ở chân hộp. Tiếp cận lệch hướng khoảng 29 độ cũng hụt, dù bám được khi đứng thẳng ở đúng tầm.
- Chỉ khi đang giữ chạy tiến về một mép cao có thể leo, giữ lệnh nhảy tối đa 0,42 giây và thử bám lại trong lúc tiến. Nhảy trên nền trống vẫn phản hồi ngay. Bám khi có đà dùng tầm rộng hơn và thử sửa hướng nhẹ, vẫn kiểm tra hai bên mép, toàn bộ quỹ đạo, chỗ đứng và giới hạn cao. Dùng chung quy tắc bám với bot. Thêm biển Bục tập leo trên hộp 1,97 m của Bãi Tiếp Vận Đông.
- Cập nhật bản ở ổ E. AimForge.exe trỏ Godot vào thư mục game hiện hành. Giao thức vẫn là 32 vì định dạng gói mạng giữ nguyên.
- Kiểm lại trực tiếp từ ổ E qua DEPOT_EARLY_SPACE_AND_OBLIQUE_APPROACH_OK, COOP_SPRINT_SPACE_MANTLE_POSE_OK và COOP_BOT_CLIMB_POSE_OK. Bài nhảy dưới trần cũ check_ceiling vẫn báo lỗi dòng 78.

## Điều khiển tư thế, HUD và hiệu ứng giao tranh

- Nhấn nhanh phím Ngồi (C mặc định) vẫn dùng tùy chọn phím hiện tại. Giữ khoảng 0,36 giây để nằm. Nhả phím trở về tư thế trước khi nằm nếu chân cho phép. Khi ngồi, giữ Ctrl + W để nhô đầu, Ctrl + S để cúi. Các tổ hợp này không làm nhân vật tiến lùi lúc nhô/cúi. Bot chọn chiều nhô/cúi theo trạng thái nấp hoặc ngắm. Khi bám mép hay lên thang, đặt lại tư thế để tay và thân theo hoạt ảnh leo.
- Cài đặt có vùng cuộn dưới hàng tab và trên các nút cuối trang. Thanh trận và bảng hiệu năng gọn hơn. Nhận xét huấn luyện khi bị hạ thu gọn trong chế độ tập, ẩn ở Nhiệm vụ và Vượt ải. Phụ đề bot vẫn dùng vị trí riêng.
- Khi bị hạ trong giao tranh, camera thử góc ngang, cao hoặc gần trục người bắn–người ngã. Chỉ dùng góc thấy được cả hai vị trí theo kiểm tra vật cản và nằm trong khung hình. Nếu không có góc phù hợp, giữ camera thường. Pha ngã thay đổi theo hướng, lực trúng và vật cản sau lưng. Co-op giữ cảnh hạ gục khoảng 2 giây trước khi hiện kết quả thua.
- Quỹ đạo hiển thị dùng dữ liệu tốc độ, độ rơi và gió của Flight. Vệt và đầu đạn, vỏ đạn và dấu bề mặt đều tái sử dụng đối tượng. Dấu kim loại có mặt tối hoặc đầu đạn kẹt trên bề mặt. Vết lỗ là hiệu ứng hình ảnh, giữ nguyên luật chặn đạn. Tracking vẫn dùng tia bám, chấm điểm Flick và Peek theo luật bài tập.
- Giao thức phòng hiện hành là 34. Co-op đồng bộ phím giữ, tư thế và sự kiện hiệu ứng do host quyết định. Cả hai máy cần bản cùng giao thức. Chưa phát hành gói tải mới.
- Đã chạy Godot 4.8: smoke AIMFORGE_TEST_OK, flight LEAD_WIND_OK và FLIGHT_OK, bài tư thế offline/bot/co-op loopback, bài Bãi Tiếp Vận Đông với thang và trèo có đà offline/co-op. Đã mở renderer Compatibility ở 1280×720 trên RTX 4050 để kiểm cuộn Cài đặt, đầu đạn đi theo Flight, vỏ đạn, dấu kim loại và góc thấy hai điểm của camera.
- Smoke chạy trực tiếp tại E:/đại ka test/AimForge đạt AIMFORGE_TEST_OK. Bài online_test đạt hồi quy loopback, gồm phòng, giao tranh, ngắm cam đồng đội, chờ cảnh hạ gục trước khi kết thúc và bắn nhầm đồng đội.
- Bài vault_test còn lỗi assertion tại check_ceiling khi thử nhảy liên tiếp dưới trần thấp, các ca khác trong bài đó có marker thành công. Chưa nghiệm thu camera, vết đạn và kiểu ngã trên tất cả map, chưa thử qua hai máy vật lý.

## Giữ tư thế nằm, camera hạ gục và vết đạn

- Giữ phím Ngồi khoảng 0,36 giây để bật tư thế nằm, thả phím vẫn nằm. Giữ lần nữa để thoát nằm, hoặc dùng Chạy nhanh để đứng dậy nếu chân còn hoạt động. Nhấn nhanh vẫn theo cấu hình Ngồi. Ctrl + W/S khi ngồi vẫn nhô/cúi đầu.
- Camera hạ gục chọn một góc cố định, ưu tiên thử phía sau người bắn rồi đến các góc ngang hoặc cao. Offline và nhiệm vụ chơi một mình giữ cảnh tới Space để xem kết quả. Mô phỏng tiếp tục trong lúc chờ. Co-op giữ góc tới khi người xem điều khiển bằng chuột hoặc phím quan sát, hồi sinh hay hết trận. Space trong co-op vẫn là phím bay lên khi quan sát tự do.
- Vết đạn nhỏ hơn, mép mẻ và vành tối tùy bề mặt. Các phát sát nhau trên cùng vật liệu, cùng mặt phẳng và hướng pháp tuyến dùng lại dấu cũ. Hai mặt đối diện vẫn có dấu riêng. Giao thức phòng lên 35 do thay đổi hành vi phím giữ.
- Bài Godot 4.8 kiểm nhóm tám phát sát nhau, phát xa và mặt đối diện. Đã kiểm Duel offline và nhiệm vụ solo giữ góc trên ba giây mà mô phỏng vẫn chạy, Space mở kết quả. Hai cửa sổ logic ENet trên cùng máy kiểm khách co-op giữ góc rồi dùng chuột và Space để bay quan sát. Bài tư thế qua offline, bot và co-op. OpenGL Compatibility trên RTX 4050 hiển thị dấu kim loại và góc camera có cả hai điểm. Smoke tại ổ E đạt AIMFORGE_TEST_OK. Chưa kiểm tra trên hai máy vật lý.

## Active ragdoll AFM, camera hạ gục và bot rà khu vực

- Camera thử góc sau người bắn, góc chéo và góc cao. Kiểm tra khoảng trống quanh máy, vật cản tính cả mảnh bản đồ chỉ có phần hiển thị, và nhiều điểm trên hai nhân vật. Rừng dùng thêm kiểm tra lá, cỏ. Nếu chỉ thấy người bị hạ thì ưu tiên góc đó. Nếu bị chắn hết thì dùng bảng thông báo. Offline Space xem kết quả. Co-op có thể tiếp quản camera như trước.
- afm_ragdoll.gd dùng lò xo xoay PD cho các mảnh AFM đang hiển thị, xung lực ngắn ở vùng trúng và giải phóng lực giữ khi bị hạ. Tư thế hoạt ảnh và hitbox gốc không nhận lực từ mô phỏng hình ảnh. Dùng thông tin điểm, vùng và hướng trúng đã được host xác nhận. Pool tối đa bốn nhân vật, dùng lại hình thân, mũ, tay, chân và băng tay từ bản cổ điển. Khi pool kín vẫn dùng động tác ngã cũ. Mẫu mesh được vẽ trong màn tải để giảm lỗi biên dịch vật liệu khi trúng lần đầu.
- Bot dừng ngắm và hủy phần loạt bắn chưa phát khi mục tiêu gục, kiểm tra điểm cuối và các góc xung quanh. Chỉ rút về hướng cửa khi đã kiểm được khu vực. Bot chuyển sang người còn sống theo tầm nhìn, hoặc dời điểm rà theo tiếng nghe được. Trong co-op, host chịu trách nhiệm các quyết định này. Nếu cả đội gục, màn kết quả chờ xác nhận khu vực trong giới hạn thời gian.
- Năm cấp AI dùng cùng va chạm và giới hạn nhân vật. Chiều cao tối đa bot chọn để trèo lần lượt là 0,94 / 1,30 / 1,66 / 2,08 / 2,08 m. Cấp 4–5 phải có đà thật để lên mép cao, cân nhắc thang với chi phí khác nhau và tránh nhảy chỗ trần thấp. Giao thức mạng 36, hai máy dùng cùng bản.
- Godot 4.8 đã chạy bài camera ở Bãi Tiếp Vận Đông, ca bị che kín và ca vật thể chỉ có phần hiển thị. Qua bài AFM xung lực đúng vùng, hitbox giữ nguyên, rơi sàn, ngã vào tường và thu hồi pool. Qua bài xác nhận khu vực offline và co-op, ca người còn sống đứng khuất rồi đi vào tầm nhìn, bài leo đủ năm cấp và bài leo offline và co-op ở Bãi Tiếp Vận Đông. Bài Online/Co-op ENet trên cùng máy qua màn sảnh, bắn, nạp, leo, quan sát đồng đội và kết quả. Chạy lại từ thư mục ổ E đạt AIMFORGE_TEST_OK, bài camera, ragdoll và đủ năm cấp leo.
- Đo kiểm trên RTX 4050, Godot 4.8 Compatibility ở cửa sổ 1280×720, ba lần trúng đầu tổng hợp sau làm nóng. Khoảng khung đến lần vẽ tiếp theo là 6,19 / 8,70 / 52,56 ms. Bốn nhân vật đổ đồng thời trong 24 khoảng khung có trung vị 5,96 ms, max 9,58 ms. Bài headless đo riêng bước mô phỏng với bốn nhân vật có trung vị 2,24 ms, max 5,33 ms. Đây là ca ngắn tại bãi tập. Còn khung trúng đầu trên 33 ms. Chưa đo lại FPS toàn trận Rừng Đêm, chưa kiểm mọi góc camera trên mọi map hoặc thử qua hai máy vật lý.

## Gói 1 • Patch 2

- Cài đặt → Điều khiển có phím Nằm / bò (mặc định X), Nhô đầu khi ngồi (Ctrl + W cho đến khi gán phím riêng) và Chữa trị (H mặc định, nhấn để tiêm và giữ để băng). Nằm có tùy chọn Nhấn 1 lần, bỏ chọn thì giữ phím để nằm. C dành cho Ngồi. Bỏ thao tác cúi đầu Ctrl + S và cúi tự động tương ứng của bot. Cài đặt ghi hồ sơ bằng Xong và lưu. Thoát bằng Esc bỏ bản chỉnh chưa lưu.
- Điều chỉnh nhịp bước khi đi thấp, ngả thân và vị trí hai chân khi trượt. Bot cấp cao chỉ trượt khi có lý do chiến thuật. Giới hạn góc xoay hông và gối khi ngã. Giữ xác AFM theo thứ tự bị hạ, tối đa 10 trong bài tập hoặc 15 trong vượt ải và nhiệm vụ. Giảm chi phí sau khi xác nằm yên. Bài tập Duel hỗ trợ 10 bot, nhiệm vụ hỗ trợ cấu hình tới 15. Bot dùng chung cửa ra sẽ vào lần lượt. Kịch bản nhiệm vụ có sẵn giữ quân số do bản đồ đặt.
- Giao thức 37. Đã chạy Godot 4.8 với bài tự lưu/cancel, X và bỏ nhô xuống trong offline/ENet, leo thang ở Bãi Tiếp Vận Đông, hồi quy tổng, phòng online, 10 bot và 10 xác ở máy khách, giới hạn 10/15 xác và xóa xác cũ nhất ở offline. Chưa đo FPS ở trận 15 bot hoặc thử qua hai máy vật lý.
- Patch 2 tích lũy cho Gói 1, cài được trực tiếp từ Gói 1 hoặc Patch 1. Thoát game, chạy AimForge-Pack1-Patch2-Setup.exe và chọn AimForge.exe. Đã thử hai đường cài với hồ sơ thử nghiệm giữ nguyên. SHA-256 Setup a7b563e01a436f4ed07ae33f0e4fbadf55d49007b70d64f75d04b892ddfe4352, ZIP a9883032bce8d189c9ab1c20311bb5f009dccd37e078cebf9b75fd04abac3c7a.

## Sửa Patch 2 đang chờ nghiệm thu ở ổ E

- Thay ô Số bot ban đầu bằng danh sách 1–10. Đã kiểm chọn 7, bấm Xong và lưu, đọc lại hồ sơ và vào Duel có đúng bảy bot.
- Khôi phục Ctrl + S để cúi đầu tại chỗ khi đứng. Khi đang ngồi, Ctrl + S không đổi độ cao đầu. Đã kiểm ca đứng và ngồi trong nhiệm vụ solo và ENet loopback.
- Tăng dần / n + 1 áp dụng cho Duel offline và phòng bài tập Duel. Host truyền tùy chọn, quân số và cửa ra cho khách. Hạ đủ ba bot thì cả host và khách tăng lên bốn. Vượt ải và nhiệm vụ vẫn dùng quân số của kịch bản.
- Bản thử ở ổ E dùng giao thức 38 do đổi cấu hình phòng và gói trạng thái bot. Giữ nguyên bản GitHub Patch 2 công khai, chờ đại ka thử thêm trước khi phát hành bản sửa.

### Bot trúng đạn và trượt

- Bỏ phản xạ tự nằm do báo trúng đạn hay có đạn gần ở mức máu thấp. Bot nằm khi chân mất khả năng chống đỡ hoặc đang được kéo. Khi đủ điều kiện băng chân, bot dùng tư thế sơ cứu.
- Bot cấp 4–5 chỉ trượt nếu bước vừa rồi có vận tốc đủ lớn và hướng chạy khớp đường đi. Kiểm khoảng trống trước khi trượt, dùng vận tốc thật, giảm tốc theo thời gian và dừng khi vướng vật cản. Thân hạ theo tiến độ, một chân duỗi trước, một chân co sau. Host mô phỏng vị trí, máy khách dựng tư thế từ trạng thái nhận được.
- Godot 4.8 đạt smoke tổng, ca bot máu thấp bị báo trúng nhiều lần, nằm khi liệt chân, thử vận tốc giảm dần và tường trước mặt. Co-op loopback xác nhận host di chuyển và khách hiển thị, thoát tư thế trượt. Chờ đại ka chơi thử hình ảnh trong trận thật. Giữ nguyên bản công khai.

### Thoại Gen Z và vật lý trượt dùng chung

- Từ bộ câu tiếng Việt đại ka gửi, thêm 71 câu thường cho 20 tình huống đang có và 6 biến thể lời gắt dành riêng cho tùy chọn lời tục. Mỗi câu đi theo điều kiện nhận biết sẵn có, gồm nghe tiếng chân, thấy hoặc mất dấu, bắn hụt, cất người vào chỗ nấp, thay đạn và sơ cứu. Dùng phụ đề và tiếng mô phỏng lời nói 3D hiện có. Không đưa tệp nguồn đính kèm vào repo.
- Bot có thể cúi đầu khi nấp hoặc đang kê góc mà có đạn tới, và nhô đầu khi quan sát. Trúng đạn thông thường vẫn không tự chuyển bot sang nằm. Khi cầu thang hoặc vật cản hạn chế khoảng trống, độ dịch đầu đi qua kiểm tra va chạm hiện có.
- Người chơi offline, người chơi trên host và bot dùng cùng bộ tính quãng trượt. Chỉ bắt đầu từ vận tốc ngang đo được, khóa hướng khi vào trượt, giảm tốc trong bước vật lý và dừng khi bị chặn. AI cấp cao chủ động chọn lúc trượt. Co-op hiển thị tư thế từ trạng thái của host.
- Godot 4.8 qua smoke, chạy rồi bấm C kiểm quãng đi qua 18 bước liên tiếp, hồi quy Online/Co-op loopback, cúi/nhô và leo, bài bot bị bắn nhiều lần, giảm tốc và tường, kiểm túi chọn câu và lọc lời tục. Chưa đo frame time hoặc nghe thử mọi câu trong trận thật. Bản thử ở ổ E dùng giao thức 39. Giữ nguyên Patch 2 công khai.

### Bot ló góc trái/phải

- Khi đã vào vị trí nép tường, phát hiện mục tiêu không còn chuyển ngay sang đi ngang. Bot nghiêng ra ở mép có góc nhìn, kiểm tra tầm nhìn và đường súng theo hình học hiện có. Gặp đạn gần hoặc kết thúc loạt bắn thì thu người về, chờ một nhịp rồi có thể ló lại. Giới hạn số lần ló theo cấp AI và đổi vị trí nếu góc cũ mất tác dụng.
- Đã kiểm hai phía của vật cản trong Godot 4.8: ló ra có hướng bắn, thu người thì bị tường che, ló lại được và dừng khi đã đủ số lần. Bản thử ở ổ E dùng giao thức 39. Giữ nguyên Patch 2 công khai để đại ka chơi thử thêm.

### Sửa bot thấy người chơi khi di chuyển nhưng không bắn

- Khôi phục kiểm tra khai hỏa khi bot chạy, áp sát, đi ngang hoặc tiến tới mép nấp. Tư thế nép tường chỉ giữ bot lại ở mép che thực sự. Bot kiểm tra lại đường từ mắt và nòng súng trước khi khai hỏa, và chuyển qua nhịp thu người kể cả khi súng còn hồi sau phát bắn.
- Godot 4.8 xác nhận bot còn đang bước tới mép ở đúng nhịp tạo đạn, và cũng tạo đạn khi ló từ mép. Bài tổng và hai phía ló góc đã qua. Bản sửa nằm ở ổ E, giao thức 39. Giữ nguyên Patch 2 công khai.

### Patch 2 cập nhật: phản ứng trúng đạn, tìm chỗ hồi máu và dọn vệt nòng

- Bỏ phản xạ nhảy khi trúng đạn. Bot chỉ nhảy qua vật cản khi có khoảng trống và không đang chịu áp lực giao tranh. Khi còn trên không, hoạt ảnh không chuyển sang dáng ngồi.
- Bot bị thương ưu tiên rút vào chỗ che thân khỏi hướng địch đã xác định. Bot phải đứng yên và được che liên tục 0,42 giây mới bắt đầu hồi máu. Nếu tiếp tục bị lộ, bot ngắt hồi máu để rút. Khi còn khỏe, bot vẫn có thể bắn lúc di chuyển và ló trái/phải ở mép nấp.
- Tắt chớp nòng và các vệt ngắm cũ khi bot chuyển sang rà sau hạ gục. Đạn đã bay vẫn tiếp tục theo quỹ đạo. Host co-op chạy cùng logic với offline và máy khách xóa hiệu ứng khi nhận trạng thái đã tắt.
- Godot 4.8 qua smoke AIMFORGE_TEST_OK, ca trúng đạn không nhảy, kiểm hồi máu chỗ trống và sau vật cản, hết vệt khi rà, bot tạo đạn khi di chuyển và ló góc hai phía. Bài ENet loopback qua sảnh, vũ khí, tư thế, leo, giao tranh, nhiệm vụ và hồi quy dọn hiệu ứng ở máy khách. Chưa thử hai máy vật lý qua Radmin.
- Giao thức 39. Hai người dùng cùng bản cập nhật. Bộ cài tích lũy áp dụng trực tiếp lên Gói 1, Gói 1 có Patch 1 hoặc Patch 2 cũ. Chọn AimForge.exe trong bộ cài AimForge-Pack1-Patch2-Update-Setup.exe.
- SHA-256 Setup 2a36314bb4c9ba32a3b4ab429dd9215bf0f8d02a931512580fd716e18b51cfb5. ZIP 22a3d053a43cdb042aaad84b505b2c782fe4041e8b3b43b96ee501b232d8149b.

- Đã chạy bộ cài trên cả ba bản xuất Windows và đối chiếu đủ 360 tệp với bản đầy đủ. Tệp hồ sơ thử nghiệm được giữ nguyên.

## Classic Co-op 41 — coop41-test1
- Nhánh release/coop41 dựa trên pack1-patch2. Bản Windows độc lập AimForge-Coop41-Win64.zip, 403 tệp, 89 886 930 byte. SHA-256 6c84e07d0dacb8ca984e4427cd49270e98cb5deae8ac3fd52602660025a6a81c.
- Cập nhật phòng nhóm, máy chủ riêng và kiểu phòng cũ, chat, thoại, tạm dừng, đồng bộ chuyển động, HUD, vật lý, hoạt ảnh, bản đồ và AI. Hai máy phải dùng cùng giao thức 41.
- Huấn luyện 1–7 gồm quy đổi theo hồ sơ, dò vùng độ nhạy, so FOV, đối chứng nhiều ngày, học viện Peek, lịch cá nhân và biểu đồ tám kỹ năng. Bốn giai đoạn tương lai nằm cuối KE_HOACH_AIMFORGE.md, chưa triển khai.
- Trên ZIP đã giải nén, AimForge.exe --test đạt AIMFORGE_TEST_OK. dedicated_test.gd với cả máy chủ riêng và --legacy đạt tạo nhóm, vào trận, chat và âm thanh mẫu trong sảnh/trận/khi dừng, tiếp tục, reset, đóng. Thử nội bộ, chưa xác minh đường truyền Radmin hai máy, mic thực hay Ultra. Không kèm hồ sơ cá nhân, nhạc người chơi hay cache.
