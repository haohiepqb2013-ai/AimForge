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

## Kiểm tra đã làm

- Godot 4.8 chạy được Duel với bot AFM và đổi đủ sáu súng cổ điển, kể cả khi profile thử còn chọn GLB. Cùng kiểm tra đó đã qua trên bản sao không có các thư mục nhân vật, vũ khí, hoạt ảnh và BC7 của gói thay thế.
- Chưa chạy lại toàn bộ chế độ, màn chơi hoặc phiên co-op sau khi chuyển hướng.
