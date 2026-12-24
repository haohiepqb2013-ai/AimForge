# AimForge — TRANSFER.md

Bàn giao ngày 25/12/2026. Đọc tài liệu này trước khi tiếp tục dự án.

## 1. Mốc mã nguồn để tiếp tục

- Repository: `haohiepqb2013-ai/AimForge`.
- Nhánh dành cho bàn giao: `handoff/native-rig-20261225`.
- Tích hợp NativeRig tại commit `6471e14fc777956d5375b384781975aa846d17e2` trên `aimforge-native-rig-runtime`.
- PR #22 đã merge vào main tại `fb79ae297a02b4e33dbaceaa4413b060f960d546`. Nhánh bàn giao được fast-forward đến mốc hợp nhất này trước khi tạo tài liệu.
- Kiểm tra HEAD và diff thực tế mỗi lần tiếp nhận. Nếu có commit mới hơn, ưu tiên đọc những thay đổi đó. Không ghi đè bản cục bộ đã được người dùng chỉnh sửa.
- Đọc tiếp `NATIVE_SETUP.md`, `HANDOFF.md`, `README.txt`, `MAP_PROMPT.md` (nếu tồn tại), cùng các tệp được nêu bên dưới. HANDOFF.md chứa lịch sử các chặng trước; tài liệu này cập nhật trạng thái NativeRig mới hơn.

## 2. Mã nguồn đã tích hợp

AimForge là game luyện aim/FPS nguyên bản trên Godot. Phiên bản dùng để thử NativeRig là Godot 4.8, renderer OpenGL Compatibility.

- Các mốc bản đồ: PR #20 và commit `19c348e`, sau đó nhánh `aimforge-character-rigs` tại `5000a1b`. Giữ bản đồ JSON, terrain, vault, physics, AI, chế độ Duel/mission, các bài luyện aim và chế độ online đã triển khai. HANDOFF.md và các test tương ứng mô tả chúng.
- Visual Runtime Fix: xử lý cache GLB cũ, giữ tài nguyên trong bộ nhớ, bỏ lớp lens AFM/glass trùng trên ba vũ khí GLB, căn ADS theo model, nạp trước PackedScene và dùng lại instance. Làm nóng render ở startup và khi vào màn chơi. Hỗ trợ 19 texture BPTC (BC7) có mipmap.
- NativeRig: nhân vật SWAT 78 khớp, giữ mesh và trọng số từ skin nguồn, chuẩn hóa trục bind và tên bone, scale đều. Có xương vai, cẳng tay, cổ tay và các ngón. Viewmodel dùng mesh tay trích từ SWAT. Tư thế tay và ngón có IK, có điều chỉnh độ xoắn cẳng tay; Bot dùng rig và IK tương ứng.
- Các clip tactical cũ được chuyển sang rig mới và điều chỉnh chuyển động hông, nhịp bước và blend. Chưa thay bằng mocap mới.
- Các tệp chính: `main.gd`, `gear.gd`, `weapon_rig.gd`, `weapon_mount.gd`, `character_rig.gd`, `character_weapon_ik.gd`, `view_arms.gd`, `native_grip.gd`, `support_hand_ik.gd`, `visual_assets.gd`, `combat.gd`.
- Công cụ: `blender_prepare_assets.py`, `verify_asset_contract.gd`, `import_visuals.py`, `visual_assets.sha256.json`. Các test bổ sung: `visual_fix_test.gd`, `native_test.gd`.

## 3. Tài nguyên cục bộ và cách khôi phục

Kho công khai chỉ có mã nguồn tích hợp và các tài nguyên được phép phân phối. Các GLB mẫu nguyên gốc đã có trên GitHub. 24 tệp model/texture của gói thay thế chưa được đưa lên GitHub vì cần xác minh quyền phân phối tài sản nguồn.

Để chạy đúng hình ảnh của bản đã thử, cần ba gói ZIP do người dùng lưu trên máy hoặc trong Library tài khoản cũ:

1. AimForge-Staged-Models.zip
2. AimForge-Visual-Runtime-Fix.zip
3. AimForge-NativeRig.zip

Tài khoản mới không nên giả định có quyền đọc Library của tài khoản cũ. Nếu thiếu gói, xin người dùng cung cấp lại hoặc dùng tài nguyên hiện có trong thư mục game của họ. Không cần cài lại nếu các hash đã khớp.

Đối chiếu `visual_assets.sha256.json` với các tệp cài sẵn. Khi dựng bản sao từ GitHub, đọc `NATIVE_SETUP.md` rồi chạy `python import_visuals.py "ZIP_DIRECTORY"` từ thư mục gốc dự án, trỏ tới thư mục chứa ba ZIP. Công cụ xác minh hash và sao lưu trước khi ghi. Không chạy các installer ZIP cũ chồng lên mã nguồn mới.

Tài nguyên phải giữ đồng bộ:
- `art/weapons/0.glb`, `1.glb`, `2.glb`: ba model thay thế đã căn ADS.
- `art/characters/operator.glb`: nguồn vật liệu của SWAT.
- `art/characters/native.glb`: rig 78 khớp, dùng cùng vật liệu ở operator.glb.
- `art/visual_bc7/`: bộ 19 texture nén.
- `art/animations/tactical.glb`: thư viện clip chuyển động hiện tại.

## 4. Kiểm thử và giới hạn đã biết

Đã có lần kiểm thử trên bản sao Windows với Godot 4.8 và RTX 4050:
- Với đủ tài nguyên, `native_test.gd` nhận BONES 78, SWAP_OK 0/1/2, BC7_ACTIVE 19, VISUAL_FIX_OK.
- Kiểm tra các motion walk, run, crouch, low, idle. Sai số cổ tay tới điểm neo đã chọn nhỏ hơn 2 mm ở tư thế nghỉ; điều này chưa chứng minh các ngón không xuyên mesh trong lúc chuyển động.
- Ảnh render đã được kiểm tra hip/ADS của 3 model và bot. Người dùng xác nhận ADS và lỗi lens cũ đã được giải quyết ở phiên bản trước NativeRig. Chưa có xác nhận chơi thực tế sau NativeRig.
- Chưa kiểm chứng toàn bộ reload, đổi tay, animation chuyển tiếp, chạy/ngồi/nghiêng, co-op/net đồng bộ hoặc FPS trong mọi trận. Cần kiểm tra lại trên commit GitHub hiện tại. Bản tích hợp GitHub có thêm kiểm tra thiếu bone ngón.
- Mũ vẫn chung mesh đầu, mesh thân skinned. Hiệu ứng mũ/chi rời là giới hạn của model hiện tại. Không ẩn cả đầu để mô phỏng văng mũ.
- Chưa có khóa chân theo địa hình và chưa xác minh độ tự nhiên của từng chuyển động. Không tuyên bố đạt AA hay hết stutter tuyệt đối.

Chạy từ thư mục gốc dự án trên bản sao có tài nguyên tương ứng:

```sh
godot --path . --script res://native_test.gd -- --test
```

Chạy các bài test khác như trong HANDOFF.md; đọc log và rà lỗi, sau đó kiểm tra trực tiếp hình ảnh, hiệu năng và multiplayer. `visual_test.gd` cũ có giả định về mesh mũ/chi rời, cần đánh giá lại nếu test không phù hợp model mới.

## 5. Yêu cầu khi tiếp tục

- Giao tiếp bằng tiếng Việt, xưng đệ và gọi người dùng là đại ka.
- Bước đầu chỉ tiếp nhận: đọc mã, báo mốc GitHub, xác minh có đủ tài nguyên và hỏi nhiệm vụ tiếp theo nếu chưa được giao.
- Giữ ADS, camera/FOV, raycast/hitbox, xử lý gameplay, âm thanh và các tính năng đang hoạt động. Tách sửa đổi ngoại hình khỏi cơ chế gameplay. Giữ radio.gd và youtube.gd.
- Ưu tiên sửa dựa trên phản hồi mới và ảnh thực tế; kiểm tra độ biến dạng cổ tay/ngón, reload, pose bot và trượt chân trên dốc trước khi thay rig lần nữa.
- Sao lưu, kiểm tra diff và thử trên bản sao. Chỉ merge hoặc phát hành theo yêu cầu. Không công khai profile người dùng, dữ liệu cá nhân, cache hay tài sản chưa có quyền phân phối.
