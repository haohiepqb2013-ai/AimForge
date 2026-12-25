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
