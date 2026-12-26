AimForge • Stage 2 / 19c348e • Blender 5.3.1
Gói mẫu độc lập. Không giải nén đè game. Không cần cài thêm plugin.
Mở Blender ở Object Mode, Unit Scale 1. Scripting > Open > blender_rebuild_props.py > Run Script.
AUTO_EXPORT = True xuất GLB. WRITE_AFM = True xuất thêm AFM. OUTPUT mặc định là AimForge_Props trong thư mục người dùng.
Mỗi lần chạy tạo collection mới, ghi đè file cùng tên khi bật xuất. Nên chạy trong scene trống.
CLI từ thư mục giải nén (thay blender bằng đường dẫn blender.exe nếu cần)
blender -b --factory-startup --python-exit-code 1 -P blender_rebuild_props.py -- --export --afm --out ./out

Kích thước thực và số tam giác xem test.log. Blender Z lên, game Y lên. Tất cả mesh đứng trên y=0, xoay yaw theo map sau khi đặt.
GLB giữ UV Smart Project, vật liệu Principled. AFM ghi màu đỉnh tuyến tính, thứ tự tam giác cho Godot, không có UV, texture hay normal.
Dùng GLB trong dự án Godot bằng cách import rồi gọi load("res://...glb").instantiate() hoặc dùng GLTFDocument lúc chạy.
AFM dùng main.art(parent,"af_jersey") sau khi chép vào art/ và đóng gói lại. Không nhân kích thước lần nữa.
Cần nối loader vào game và tắt phần DRAW cũ tương ứng. Giữ WALK, SHOT, dữ liệu leo và các khối xử lý va chạm.
props.gd dùng frame ở đáy. Nếu dùng Transform3D ở tâm cargo.gd phải trừ nửa chiều cao theo trục đứng cục bộ.
crate_stack thay cả cụm một lần. crate_yaw20 không bake góc. steel_box và steel_box_135 là hai obstacles xám, không thêm kind mới.
carport và fence_b40 dùng số đo map. carport_default và wire dùng mặc định. Trụ hàng rào theo map_geometry.rail,
gốc ở giữa hai trục cột biên, kích thước WALK sâu 0,09 m. SHOT là từng thanh, có phần nhô ra ngoài.
Jersey vát và khoét lỗ chỉ là ngoại hình. Đạn vẫn gặp ba hộp SHOT bậc cũ. Cần sửa riêng nếu muốn xuyên hốc.
Kiểm tra trước khi đưa vào trận: chồng collider, bắn qua mắt lưới, thử leo từ hai phía, đi dưới mái, so FPS 5+5.
Chưa đo GPU hoặc thử vật thể trong trận. Không bao gồm texture ảnh. Gợi ý Poly Haven CC0 1K, dùng chung material và texture giữa các instance.
