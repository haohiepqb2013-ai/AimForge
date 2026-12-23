# AIM FORGE 0.8

Bản xem trước dựa trên commit `8d4339d84c21ccda06805d39239ec268e890da5a` của nhánh `main`. Dự án chạy với Godot 4.8, trình dựng hình Compatibility.

## Các phần đã ghép

| Tệp | Thay đổi |
|---|---|
| `main.gd` | Chọn bài, cài đặt âm thanh và sát thương, phím H, HUD, lưu kết quả, xuất CSV và kiểm tra tự động. |
| `motion.gd` | Tâm sân Tracking 360°, đổi bán kính và độ cao, giảm tốc, đổi hướng và phản ứng sau khi bị bám hoặc bắn trượt. |
| `duel.gd` | Phát bắn theo tầm nhìn, sai số ngắm và nhịp bắn, đường nấp, chuyển trọng tâm, khớp gối và chuyển động tay. |
| `combat.gd` | Vùng trúng, máu, chấn thương, súng phụ, băng bó, điểm và bắt đầu lại từng pha. |
| `gear.gd` | Thao tác nạp, đổi súng, đổi tay, phản hồi laser, giữ các tia laser qua nhiều lượt đo. |
| `lab.gd` | Giữ lại sân và làm mờ màn hình khi đổi bài, đổi lượt và xem kết quả. |
| `radio.gd`, `sound/` | 20 hiệu ứng âm thanh tự tổng hợp, bản nhạc Afterlight, kho nhạc, nhập tệp và URL, loa 3D và cân âm. |
| `.gitignore`, `README.txt` | Bỏ qua nhạc cá nhân và bộ nhớ đệm mới. Hướng dẫn cài đặt, phím và luật điểm. |

Đã đối chiếu `ultra.gd` và dữ liệu sân của bản 0.7. Các thay đổi dùng lại vật liệu và mô hình sẵn có. Không cần sửa shader.

## Cách kiểm tra

Từ thư mục chứa `project.godot`, dùng Godot 4.8 để chạy bộ kiểm tra.

```powershell
godot --headless --path . --log-file verify.log --quit-after 70 -- --test
```

Cần có `AIMFORGE_TEST_OK`, `DUEL_HEALTH_OCCLUSION_MEDIC_AND_AMMO_OK`, `FLIGHT_PEEK_AND_REUSE_OK` và không có dòng ERROR. Gói Windows có thể chạy `.\AimForge.exe --test` rồi xem `forge.log`.

1. Giữ WASD, ngồi, nhảy và nghiêng trong Tracking 360°. Vị trí nhìn phải cố định, chuột vẫn xoay được.
2. Trong Duel, thử tắt nhận sát thương, bắn vào thân bot và kiểm tra cả hai thanh máu. Bật lại và thử băng bó bằng H giữa giao tranh.
3. Bật Loa 3D, xoay camera rồi bắn. Kiểm tra hướng nghe, âm lượng và F7, F8.
4. Trong bài đo, xác nhận cùng trình tự bia khi đối chứng. Xem lại lịch sử sau khi khởi động lại.

## Giới hạn và việc có thể kiểm tra thêm

AI chạy cục bộ theo luật. Thương tật và bước chân dùng hoạt ảnh tính theo khớp khi chạy. URL cần là liên kết HTTPS trực tiếp đến một tệp tối đa 32 MB. Đã kiểm tra HTTPS bằng máy chủ thử nghiệm cục bộ. Cần thử thêm đường truyền và tai nghe thực tế của người chơi. Lần đầu nạp cả sân Ultra vẫn có thể chậm hơn các lượt tiếp theo.

## Prompt tùy chọn cho Gemini hoặc Claude

> Đọc riêng lab.gd cùng các hàm start, build và pose_weapon trong main.gd của AimForge 0.8. Hãy đề xuất một phép đo thời gian khung hình ở các mốc đổi Flick sang Tracking, đổi lượt và mở trang kết quả. Trả về một bản vá GDScript Godot 4.8 nhỏ, có thể tắt, kèm cách kiểm tra. Giữ nguyên thời lượng tính điểm, thứ tự bia và hình thức đối chứng.

