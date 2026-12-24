# AimForge NativeRig
Godot 4.8. Bản mã nguồn kế tiếp 5000a1b. Để dùng mesh SWAT 78 xương, model súng và texture BC7, đặt ba ZIP có quyền sử dụng vào cùng một thư mục ngoài repo.

- AimForge-Staged-Models.zip
- AimForge-Visual-Runtime-Fix.zip
- AimForge-NativeRig.zip

Đóng Godot. Chạy từ thư mục dự án trên bản sao sạch.

    python import_visuals.py "D:/AimForgePacks"
    godot --path . --script res://native_test.gd -- --test

Script chỉ nhập tài nguyên, kiểm tra 24 SHA-256 trước khi ghi và sao lưu các tệp bị thay cạnh dự án. Không chạy lại installer trong ZIP. Kiểm tra BONES 78, SWAP_OK 0/1/2, BC7_ACTIVE 19, VISUAL_FIX_OK. Kiểm tra thêm khi reload, đổi tay, chạy và nghiêng. Các điểm neo IK chưa đảm bảo không xuyên mesh ở mọi tư thế. Mũ vẫn chung mesh đầu.
