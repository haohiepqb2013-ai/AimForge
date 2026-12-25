# AimForge — TRANSFER.md

## Hướng phát triển hiện tại

**Đại ka đã chốt chỉ phát triển bản cổ điển.** Dùng nhân vật AFM và sáu súng P9, V12, ARC, L40, S7, SG8. Không khôi phục NativeRig, skin Sketchfab, model súng thay thế, texture BC7 của chúng hoặc khu Kiểm tra dành cho các rig GLB. Tên nhánh bàn giao mang tính lịch sử và không đổi hướng phát triển này.

- Repo: `haohiepqb2013-ai/AimForge`. Nhánh tiếp nhận: `handoff/native-rig-20261225`. Kiểm tra HEAD trên GitHub trước khi bắt đầu.
- Giao tiếp bằng tiếng Việt, xưng đệ và gọi người dùng là đại ka.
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
