# AimForge — TRANSFER.md

Điểm vào cho tài khoản mới: mở `TRANSFER.md` trên nhánh `handoff/native-rig-20261225` của `haohiepqb2013-ai/AimForge`. Đối chiếu HEAD trên GitHub trước khi sửa. Phần dưới mô tả bản đang được đại ka chơi, các mục lịch sử giữ thông tin để khôi phục NativeRig.

## Bản hiện tại

- Đại ka đã duyệt Black Division trước khi áp dụng quy trình cho bảy mẫu còn lại. `art/rig_profiles/` có một hồ sơ JSON cho mỗi GLB, ghi tên xương và xương cha gốc, ánh xạ từng khớp chính, nhóm trọng số mesh và điểm tham chiếu đồ/tay/gót/mũi giày. `tools/audit_soldier_rigs.py` dựng cả bộ hồ sơ từ `Sketchfab/soldier/`. Xương phụ giữ quan hệ cha–con gốc, các khớp chính có ánh xạ duy nhất. Giữ nguyên tệp GLB, mesh, trọng số, độ dài xương và tỉ lệ gốc. Bản hiển thị ẩn một số mesh thay thế chồng nhau và đạo cụ trưng bày riêng theo hồ sơ.
- **F2** trong khu Kiểm tra áp dụng cho cả tám skin: hiện khớp → hiện đồ và điểm tiếp xúc → chỉ hiện rig → tắt. Màu lam là khớp điều khiển, xám là xương phụ, cam là đồ, lục là đế giày, hồng là lòng bàn tay và vàng là mục tiêu cổ tay trên súng. **F4** đổi góc. Khi đứng/ngồi tại chỗ, căn cả hai đế; khi đi ngồi, căn chân thấp hơn và giữ pha nhấc chân. Súng trong khu Kiểm tra được đưa vào tầm với của hai tay dựa trên chiều dài xương của từng mẫu.
- Đã kiểm tra trên Godot 4.8 với bản đủ tài nguyên: cả tám hồ sơ nạp đúng số xương, giữ bone rest và vị trí cục bộ, chuyển qua đủ lớp F2, và kiểm tra điểm đế cùng hai cổ tay khi đứng, ngồi, đi ngồi thẳng với Colt M4A1. Đã xem ảnh render tư thế ngồi. Chưa đối chiếu toàn bộ các hướng đi, mặt dốc, mọi khẩu súng hoặc nạp đạn. Bản đầy đủ vẫn cần các GLB cục bộ theo manifest.

- AimForge chạy bằng Godot 4.8, OpenGL Compatibility. Giao tiếp tiếng Việt, xưng đệ và gọi người dùng là đại ka.
- Máy Windows chạy trực tiếp `E:/đại ka test/AimForge/AimForge.exe`. Launcher đọc project tại thư mục đó, hiện là thư mục triển khai không có `.git`. Bản Git riêng có thể nằm tại `C:/Users/HaoHiep/AimForge-Git` và chứa sửa đổi chưa commit từ thử nghiệm trước. Dùng bản chạy tại ổ E làm nguồn đối chiếu khi đại ka yêu cầu đồng bộ bản đang chơi. Kiểm tra diff, không ghi đè thay đổi cục bộ.
- Từ mốc `caffc06`, nhánh đã có khu **Kiểm tra**. F4 luân phiên qua vai, góc trước và góc nhìn thứ nhất. F6 thêm tối đa năm địch đứng yên, F5 xóa địch, Esc thoát. Tia thử báo vùng trúng. F3 xem ba mẫu súng tối ưu, F4/Esc quay lại khu.
- Bia người và bot Duel offline lấy vị trí vùng nhận đạn từ model GLB đang hiển thị, gồm cẳng chân và bàn chân. Bài tập có tùy chọn chỉ tính đầu. Luồng hitbox online vẫn dùng cơ chế trước đó.
- Ba mẫu súng thay trong trận: ô 1 **9mm Pistol**, ô 3 **Colt M4A1**, ô 6 **Mossberg 590 Mariner**. GLB tối ưu dùng chung cho gameplay và F3; tổng dung lượng khoảng 11,1 MB, texture màu tối đa 1K, các map còn lại tối đa 512 px. Số liệu đạn và cơ chế bắn giữ theo ô cũ. Khi ADS dùng sight trên model và ẩn reticle đỏ cũ. Bản mẫu trên GitHub có thể dùng model dự phòng nếu chưa lắp GLB cục bộ.
- **Cài đặt → Đồ họa → Nhân vật & chiến đấu → Trang phục GLB** có tám mẫu. Mặc định Black Division, tiếp theo là Shturman, Umbrella, Velikan, Polish Soldier, SWAT Operator, SWAT Remastered và SWAT 4K Remaster. Chọn trước khi vào trận mới. Khu Kiểm tra và bot GLB hiển thị mesh, rig và trọng số gốc của từng mẫu. NativeRig 78 xương truyền góc xoay sang rig riêng. `original_skin_pose.gd` giải IK tay cầm súng với chiều dài xương của rig gốc. Chỉ căn hướng, vị trí và scale đều toàn model trong `visual_assets.gd`. Tay góc nhìn thứ nhất dùng bộ tay SWAT riêng. Chế độ cổ điển dùng đường xử lý cũ.
- Khu Kiểm tra đặt camera góc trước gần ngang thân. Dáng ngồi GLB trong khu Kiểm tra và Duel bớt gập gối: `original_skin_pose.gd` làm dịu góc xoay của đùi và cẳng chân, bù độ cao theo chân trụ rồi áp IK cho chân còn lại ở tư thế ngồi tại chỗ. Khi đi ngồi, mức chỉnh nhẹ hơn và giữ pha nhấc chân của clip. Giữ nguyên chiều dài xương, bind pose và tỉ lệ gốc của cả tám GLB. Phần này chỉ chỉnh tư thế hiển thị, giữ quy tắc di chuyển và độ cao camera gameplay.
- Không đổi hoặc xóa `art/characters/native.glb` hoặc bản SWAT gốc `input/s.w.a.t._operator-_remastered.glb`. Không chuyển về rig 17 xương. Giữ `radio.gd`, `youtube.gd` và phần đồng bộ co-op trừ khi đại ka giao việc liên quan.

## Mở bản đầy đủ từ GitHub

1. Checkout nhánh bàn giao vào một bản Git riêng. Đọc `NATIVE_SETUP.md` và các mục lịch sử bên dưới nếu cần khôi phục gói NativeRig.
2. Từ thư mục chạy ổ E của đại ka hoặc bản sao do đại ka cung cấp, lấy đúng đường dẫn của 24 tệp trong `visual_assets.sha256.json` và 12 tệp trong `local_visual_assets.sha256.json` gồm 3 GLB súng, 8 GLB skin giữ rig gốc và `bones.json` để ánh xạ tên xương. So SHA-256 từng tệp trước khi chép. Giữ `art/animations/tactical.glb` cùng bản mã nguồn.
3. Đặt các tệp đúng đường dẫn tương đối rồi mở project bằng Godot 4.8 hoặc launcher cục bộ. GitHub có mã, công cụ và các GLB mẫu đã có từ trước. Các GLB tải từ Sketchfab, bản đã xử lý và tài nguyên NativeRig đầy đủ cần lấy từ tệp của đại ka. Không commit profile, cache, tài liệu cá nhân, nhạc hoặc tài sản chưa xác minh quyền phân phối.
4. Để dựng lại tám skin, chạy `python tools/prepare_original_soldiers.py` với Pillow và NumPy, đọc nguồn trong `Sketchfab/soldier/`. Đầu ra khoảng 81 MB ở `art/characters/original_skins/`, chỉ tối ưu texture. `tools/prepare_soldier_skins.py` giữ lại vì có bảng ánh xạ tên xương, nhưng đầu ra cũ `art/characters/skins/` không còn dùng trong game. Để dựng lại súng, chạy `python tools/prepare_sketchfab_weapons.py` với Pillow và ba nguồn `Sketchfab/9mm_pistol.glb`, `Sketchfab/colt_m4a1_carbine.glb`, `Sketchfab/mossberg_590_mariner.glb`. Ba nguồn súng không còn trong thư mục Sketchfab đang quan sát ở ổ E. Bản tối ưu đã có ở `art/weapons/sketchfab/`. Tệp tạo lại bằng phiên bản thư viện khác có thể có hash khác, khi đó cần xác minh lại hình ảnh và cập nhật manifest.

## Kiểm tra và phần còn mở

- Đã chạy `native_test.gd` ở bản ổ E với tài nguyên đầy đủ sau khi thay súng, thấy `BONES 78`, `SWAP_OK 0/1/2`, `BC7_ACTIVE 19`, `VISUAL_FIX_OK`. Kiểm tra riêng xác nhận ba mẫu mới nạp được và vào ADS. Các mốc trên là kết quả của bản có dữ liệu cục bộ, không suy ra bản GitHub trần có đủ dữ liệu.
- Đã kiểm tra riêng khu Kiểm tra, vòng camera, địch đứng yên, nhận vùng chân và AFM. Với tám GLB rig gốc, dữ liệu ngoài texture được đối chiếu byte-for-byte. Lượt kiểm tra dáng ngồi mới tại chỗ trên sàn phẳng bằng Godot 4.8 xác nhận cả tám rig giữ số xương và chiều dài từng đoạn chân (chênh dưới 1 mm). So với pose ngồi cũ, hông cao thêm khoảng 21–25 cm, gối bớt gập khoảng 42–43° và chênh độ cao hai điểm tiếp đất của rig dưới 1,5 cm. Xem ảnh render Black Division, Polish Soldier và SWAT Remastered để rà dáng. Chưa rà hết chuyển tiếp, reload, phụ kiện, đi ngồi trên dốc, xuyên mesh tay, độ bám chân trong toàn bộ chu kỳ, hoặc co-op. Ống nhòm chưa được tích hợp.
- Sửa đổi đang dở trên nhánh Git cục bộ `work/native-rig-fixes-20261226` không phải nguồn của bản đang chơi ở ổ E. Nếu cần tiếp tục tính năng đi khập khiễng hoặc đổi tay khi bị thương, đọc diff và kiểm tra hiện trạng trước khi chuyển các thay đổi đó.
- Mỗi lần chốt một thay đổi mới, cập nhật mục bản hiện tại, cách khôi phục, kết quả đã kiểm tra và phần còn mở ngay trong `TRANSFER.md` tại cùng commit đưa mã lên GitHub. Giữ nhánh bàn giao làm địa chỉ đọc cố định.

---

## Lịch sử trước khu Kiểm tra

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
