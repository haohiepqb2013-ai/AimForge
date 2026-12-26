# AimForge Lab v2 • Dao và Trượt · Prompt tạo map Duel 360°

Sao chép toàn bộ phần từ **Yêu cầu cho AI** đến cuối tài liệu. Thay dòng ý tưởng bằng bối cảnh mong muốn. Trong game chọn **Chơi → Tạo & quản lý map**. Dán JSON vào khung bên phải bằng Ctrl+A, Ctrl+V hoặc chọn **Nhập JSON**. Bấm **Kiểm tra**, sau đó **Chọn cho Duel**. Nếu có lỗi, gửi nguyên thông báo cùng JSON cho AI để sửa.

## Yêu cầu cho AI

Hãy thiết kế một bản đồ nguyên bản cho AimForge Lab v2 • Dao và Trượt, chế độ Duel 360°, theo định dạng JSON phiên bản 1 dưới đây.

**Ý tưởng của tôi** — Một sân ga lúc hoàng hôn với hai cánh đi vòng, hành lang giữa có vật chắn thấp và một lối đổi cánh giữa sân. Tạo 5 cửa cho 1–5 bot. Ưu tiên tầm nhìn rõ và hiệu năng tốt.

Chỉ trả về một đối tượng JSON UTF-8 hoàn chỉnh. Bắt đầu bằng `{` và kết thúc bằng `}`. Không dùng khung Markdown, lời giải thích, chú thích, dấu phẩy cuối, khóa trùng, mã thực thi, liên kết hay tệp ngoài. Nếu nhận được thông báo lỗi, trả lại toàn bộ JSON đã sửa. Giữ nguyên các trường hợp lệ khác.

### Quy ước hình học

- Đơn vị mét. Sàn phẳng ở Y = 0, chiều cao tăng theo +Y. Bố cục nhìn từ trên xuống dùng X sang phải, Z xuống dưới. Tọa độ có thể âm. Ưu tiên số nguyên hoặc bội 0,5 m vì bot tìm đường trên lưới 0,5 m.
- Các vật cản là hộp thẳng trục đặt trên sàn. Tạo hình chữ L bằng hai hộp. Không dùng góc xoay cho vật cản, sàn nhiều tầng, dốc, mô hình ngoài hoặc cầu vượt.
- Tất cả giá trị số phải hữu hạn. Thành phần trong các mảng số có trị tuyệt đối tối đa 10.000. Màu dùng chuỗi `"#RRGGBB"`. Chỉ dùng các khóa trong hai bảng sau.

### Các trường bắt buộc

| Khóa | Kiểu và ý nghĩa |
|---|---|
| `version` | Số 1. |
| `name` | Chuỗi có nội dung, 1–34 ký tự, một dòng. |
| `bounds` | `[xMin,zMin,xMax,zMax]`. Mỗi chiều ít nhất 6 m. Tự chọn hình chữ nhật, có thể lệch khỏi gốc. |
| `player` | `[x,z,yaw]`. Góc tính bằng độ. 0 nhìn về −Z, 90 về −X, −90 về +X, 180 về +Z. Chọn điểm trống trong sân. |
| `speaker` | `[x,y,z]` theo thứ tự 3D. Chọn vị trí trong sân, cao khoảng 3–5 m, tránh tường. |
| `gates` | Mảng ít nhất một cửa. Mỗi cửa là `[x,z,yaw]`. Cửa dùng hướng +Z cục bộ, theo bảng bên dưới. Duel chỉ dùng một biên đối diện theo hướng nhìn player, tối đa 5 bot và mỗi bot một cửa. Đặt player ở nửa sân gần và các điểm vào (sâu 1,5 m) cách player theo hướng nhìn ít nhất 30% chiều sâu sân, ngưỡng giới hạn từ 6 đến 12 m. |
| `obstacles` | Mảng các hộp `[x,z,rộngX,caoY,sâuZ]` hoặc `[x,z,rộngX,caoY,sâuZ,"#RRGGBB"]`. X, Z là **tâm** đáy. Mỗi kích thước ≥ 0,1 m. Toàn bộ đáy phải nằm trong bounds. Có thể để mảng rỗng. |

| Biên đặt cửa | yaw | Hướng đi vào |
|---|---|---|
| zMin | 0 | +Z |
| zMax | 180 | −Z |
| xMin | 90 | +X |
| xMax | −90 | −X |

Đặt tâm cửa chính xác trên biên, cách hai góc ít nhất 2 m, cách mọi cửa khác ít nhất 3,6 m. Chừa dải trống rộng 3,6 m và sâu ít nhất 3 m phía trong từng cửa. Điểm kiểm tra lối vào nằm cách tâm cửa 1,5 m theo hướng đi vào.

### Các trường tùy chọn

| Khóa | Kiểu và ý nghĩa |
|---|---|
| `theme` | Số nguyên 0–4. 0 băng nguyên, 1 hẻm đá, 2 bến cảng, 3 phố đêm, 4 nhà kính. Dùng bảng màu trời và bề mặt của bối cảnh. Mặc định 0. |
| `weather` | `"clear"`, `"snow"`, `"dust"`, `"rain"` hoặc `"embers"`. Mặc định clear. Hạt chỉ hiện khi bật Hiệu ứng môi trường và mức đồ họa từ Cân bằng. |
| `sun` | Đối tượng chỉ có các khóa tùy chọn `angles` = [pitch,yaw] theo độ, `color` = mã màu, `energy` và `ambient` từ 0 đến 6, `fog` từ 0 đến 0,08. Mặc định lần lượt [-40,120], "#ffffff", 1,2, 0,65 và 0. Dùng pitch âm cho ánh sáng từ trên xuống. |
| `ground` | Màu sàn, mặc định "#687781". |
| `backdrop` | Boolean, mặc định true. Vẽ các tòa nhà trang trí ngoài sân. |
| `cover` | Mảng `[[x,z],...]` gồm điểm trống để bot tìm chỗ nấp hoặc tuần tra. Ưu tiên điểm sau một hộp cao ít nhất 1,8 m, cách mặt hộp 1–1,5 m. Điểm nấp không tự tạo tường. |
| `surfaces` | Tùy chọn cho bản Dao và Trượt. Tối đa 64 vùng âm thanh dạng `[xMin,zMin,rộngX,sâuZ,"grass"]` hoặc `"stone"`. Kích thước dương. Vùng đầu tiên chứa vị trí được ưu tiên. Bỏ khóa này khi chia sẻ với bản cũ. |
| `meta` | Ghi chú tùy ý, game bỏ qua. |

### Tự kiểm tra trước khi xuất

1. Mọi hộp nằm trong biên sau khi cộng và trừ nửa kích thước. Chừa khoảng trống ít nhất 1 m từ người chơi và các điểm nấp đến tường hoặc biên. Đặt cửa tránh đường ngắm trực diện ngay lúc xuất hiện.
2. Người chơi đi đến được mọi điểm nấp và lối vào cửa. Khi kiểm tra đường đi, mở rộng mỗi hộp ra 0,54 m mỗi bên trên mặt phẳng XZ, thu biên sân vào 0,6 m và dùng ô 0,5 m. Không cắt chéo góc bị chặn. Nên chừa lối đi thực tế rộng 2,5 m trở lên.
3. Tạo ít nhất hai đường vòng nối nhau. Xen kẽ hộp thấp 0,8–1,2 m với hộp cao 2–3 m. Chừa các cạnh để nghiêng người. Không nhồi quá nhiều vật thể nhỏ. Để chạy nhẹ, có thể bắt đầu với sân 40 × 60 m, 12–30 hộp và 4–10 điểm nấp.
4. Giới hạn kỹ thuật gồm JSON tối đa 2 MiB, lưới tối đa 400.000 ô. Game còn kiểm tra tổng chi phí theo diện tích ô, số cặp cửa và điểm nấp với vật cản, số hộp và tổng diện tích các hộp trên lưới. Nếu vượt, gộp hộp liền nhau và bỏ chi tiết thừa. Không có giới hạn 4 vật cản như trình cũ.
5. Kiểm tra đúng cú pháp JSON và tên các trường. Mẫu bên dưới đã được kiểm tra trong game. Tạo bố cục mới phù hợp ý tưởng người dùng.

### JSON tham khảo

```json
{
  "version": 1,
  "name": "Cảng Lam",
  "bounds": [-26, -44, 26, 10],
  "player": [0, 6, 0],
  "theme": 2,
  "weather": "rain",
  "sun": {
    "angles": [-38, 142],
    "color": "#ffe2bb",
    "energy": 1.5,
    "ambient": 0.65,
    "fog": 0.005
  },
  "ground": "#45596a",
  "speaker": [-24, 4, -12],
  "gates": [
    [-18, -44, 0],
    [0, -44, 0],
    [18, -44, 0],
    [-9, -44, 0],
    [9, -44, 0]
  ],
  "cover": [
    [-15, -19],
    [15, -19],
    [-6, -28],
    [6, -28],
    [0, -8]
  ],
  "obstacles": [
    [-15, -16, 6, 2.6, 2, "#477687"],
    [15, -16, 6, 2.6, 2, "#477687"],
    [-6, -25, 4, 2.4, 2, "#bd6741"],
    [6, -25, 4, 2.4, 2, "#bd6741"],
    [0, -5, 4, 1.2, 2],
    [-9, -6, 2, 2.1, 6],
    [9, -6, 2, 2.1, 6],
    [-18, -32, 4, 1.6, 3],
    [18, -32, 4, 1.6, 3],
    [-21, 1, 3, 2.6, 5],
    [21, 1, 3, 2.6, 5],
    [0, -35, 8, 2.7, 2],
    [-3, -16, 1.5, 2.3, 4],
    [3, -16, 1.5, 2.3, 4]
  ]
}
```

## Dùng dữ liệu cao độ khảo sát

Cắt một ô địa hình nhỏ trong GIS. Chọn hệ tọa độ phẳng theo mét, đơn vị độ cao cũng là mét. Xuất ESRI ASCII Grid với 6 dòng tiêu đề gồm ncols, nrows, xllcorner hoặc xllcenter, yllcorner hoặc yllcenter, cellsize và NODATA_value. Điền các ô thiếu trước khi xuất. Bước lưới 0,5–8 m, ít nhất 18 m mỗi chiều, tối đa 15.000 m² và 40.000 điểm. Dùng dấu chấm thập phân.

Chạy `python dem_to_map.py khu_vuc.asc ban_do.json` trong thư mục dự án rồi mở Tạo & quản lý map → Nhập JSON → Kiểm tra. Công cụ giữ chênh cao theo mét, lấy cao độ thấp nhất làm mốc 0. Hàng đầu ở phía bắc (−Z), cột tăng về đông (+X). Xóa meta.source_grid trước khi chia sẻ nếu cần giữ riêng tọa độ khảo sát. Các phần tử terrain.samples là lưới số theo hàng. Có thể thêm terrain.ops để tạo bãi, rãnh hoặc nền trại. Game san lối vào cổng và kiểm tra đường đi. Nếu vách quá dốc hãy bố trí lại cổng, thêm đường vòng, cầu thang hoặc dốc. Hai bản đồ rừng dựng theo địa hình thiết kế, không gắn tọa độ khảo sát thật.
