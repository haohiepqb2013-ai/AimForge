# Nhân vật GLB và phản hồi chiến đấu · 25/12/2026

Nhánh `aimforge-character-rigs` dựa trên `aimforge-map-v2-stage2` tại `19c348e`. Cả phòng cần cùng giao thức 15.
Bản ZIP cập nhật dành cho thư mục dự án ở mốc này. Sao lưu thư mục thử, đóng game và giải nén tại nơi có project.godot. Không ghi đè dữ liệu người dùng.

## Thiết lập

Cài đặt → tab đồ họa (tab thứ ba) → Nhân vật & chiến đấu. Lưu ngay trong [visuals] của profile.cfg, có hiệu lực đầy đủ ở trận sau.
Mặc định GLB tiêu chuẩn, trang phục đặc nhiệm, bot theo sân/vị trí, vũ khí GLB, hoạt ảnh đầy đủ,
máu vừa, 50 vết, văng mũ bật, tách bộ phận tắt, thời gian vật lý vừa. Chế độ cao thêm túi, balô, phù hiệu và bóng.
Dùng AFM + vũ khí cổ điển để quay về cách dựng cũ. Ở chế độ AFM, hình khối liền không thể ẩn riêng từng bộ phận như GLB.
Tắt hiệu ứng tương ứng sẽ bỏ qua việc tạo đối tượng đó. Hiệu ứng đang có được dọn khi dựng lại sân.
Không thay đổi giá trị sát thương, tốc độ bị thương, xuyên đạn, âm thanh chiến thuật hay cơ chế lộ vị trí.

## Tài sản và quy trình thay thế

- Chạy `python tools/build_rigs.py` từ thư mục dự án để tái tạo 8 GLB mẫu (ghi đè các file mẫu). Dùng thư viện chuẩn Python.
  Bộ hình và chuyển động mẫu nguyên gốc dành cho AimForge, phát hành theo CC0-1.0. Không đóng gói lại tài sản bên thứ ba.
  Đây là các mẫu chiến thuật đơn giản. Chưa có chuyển động mocap của Mixamo, Cosindra hay Quaternius.
- visual_assets.gd lưu PackedScene và kết quả thiếu file theo đường dẫn, nạp tài nguyên import của Godot hoặc GLTFDocument cho file rời.
  Khởi động lại game sau khi thay file. Nếu không có model cơ sở hoặc thiếu thư viện hoạt ảnh chính, game giữ nhân vật AFM.
- `art/characters/operator.glb` là nhân vật cơ sở. Skin 0–3 lần lượt tìm operator.glb, militia.glb, armored.glb, gang.glb
  trong cùng thư mục. Thiếu file biến thể thì đổi màu và trang bị trên operator. `apply_skin(skin_id,has_helmet)` thay bộ đồ tại runtime.
  Không gắn CollisionShape vào file. Đơn vị mét, gốc giữa bàn chân, Y lên, mặt hướng +Z, đầu ở Y=1,60. Trục tay phải hướng −X khi dang tay.
- Một Skeleton3D có các xương Hips → Spine → Chest → Neck → Head. Hai bên Left/Right nối UpperArm → LowerArm → Hand từ Chest
  và UpperLeg → LowerLeg → Foot từ Hips, ví dụ RightUpperArm, LeftLowerLeg. Không giữ prefix mixamorig sau retarget.
  Mũ là MeshInstance3D tên Helmet riêng gắn Head. Mesh thân Jacket, Vest. Phụ kiện tên bắt đầu bằng Detail.
  Mesh rời theo BoneAttachment3D của từng xương, ví dụ RightUpperArmMesh, RightLowerArmMesh, RightGlove, LeftUpperLegMesh, LeftLowerLegMesh,
  LeftKnee, LeftBoot, Mask, Visor. Khi dùng skin liền, scale xương giúp ẩn phần bị tách, nhưng cần mesh rời để mảnh văng đúng hình.
- Trong Godot, chọn GLB → Import → Advanced → Skeleton3D → Retarget → Bone Map → New BoneMap → Profile → SkeletonProfileHumanoid.
  Auto Map, rà từng xương trái/phải và chỉnh thủ công. Bật đổi tên xương theo profile, khớp rest pose với rig đích, áp dụng và Reimport cả nhân vật lẫn hoạt ảnh.
  Nếu chạy dạng portable với GLB thô thì phải bake tên xương và rest pose trước khi xuất. Có thể lưu thêm BoneMap ở
  `art/animations/quaternius_map.tres`, `mixamo_map.tres`, `cosindra_map.tres` để ánh xạ tên track nguồn chưa đổi.
  Ánh xạ tên lúc chạy không tự sửa khác biệt rest pose hay tỷ lệ. Không ánh xạ lần hai nếu đã đổi tên track.
- `art/animations/tactical.glb` là thư viện chuẩn. Thư viện ghi đè tùy chọn theo thứ tự quaternius.glb, mixamo.glb, cosindra.glb
  trong art/animations. Mỗi file có một AnimationPlayer. Chỉ nhận track xoay xương của clip cùng tên. Dùng In Place, bỏ root motion.
  Tên clip idle, crouch, walk0..7, low0..7 (tiến, chéo phải, phải, lùi phải, lùi, lùi trái, trái, tiến trái), run,
  jump, fall, land, slide, vault (0,44 s), mantle (0,49 s), limp_left, limp_right, down, death, hold, raise, lower,
  reload, swing, grip, kick, hit_l, hit_r, hit_f, hit_b. Các clip phản ứng dùng độ lệch nhỏ quanh tư thế nghỉ.
  Chọn nguồn có quyền phân phối phù hợp. Quaternius UAL Standard CC0 tại https://quaternius.itch.io/universal-animation-library .
  Không đưa file thô của Mixamo hay gói chưa kiểm tra quyền phân phối vào kho công khai.
- `art/weapons/0.glb` đến `5.glb` lần lượt P9, V12, ARC, L40, S7, SG8. Nòng theo −Z. Gốc tại tay cầm.
  Node3D Muzzle, EjectPort, Bolt (hoặc Slide), Magazine bắt buộc. Trigger, LeftHandIK tùy chọn.
  Chiều dài tới miệng nòng 0,295 / 0,53 / 0,76 / 0,86 / 1,06 / 0,84 m. Giữ tên node duy nhất.
  weapon_rig.gd điều khiển khóa nòng, cò, băng, vỏ trang trí và vị trí flash. gear.gd giữ tay, kính, laser, ADS và cơ chế nạp cũ.
  Vỏ trang trí không tham gia bẫy vỏ đạn. Thiếu marker bắt buộc thì dùng mẫu cũ.

## Điểm móc và mạng

- duel.gd gọi drive_rig sau articulate cho bot squad và net_pawn. Các khớp AFM vẫn quyết định volumes trong combat.gd.
  character_rig.gd dùng AnimationTree, StateMachine, BlendSpace2D, BlendSpace1D, Blend2 lọc thân trên và OneShot.
  Chế độ đơn giản dùng AnimationPlayer. Cú ngã theo quỹ đạo pose_fall của game. Đóng băng khi chạm sàn, không thêm ragdoll tác động gameplay.
- combat.gd Fighter.confirm chỉ chạy sau hurt. Ngưỡng LIMP_HP 35, DETACH_FORCE 48. Tách cho S7/SG8 hoặc lực từ 115.
  Tính một lần theo từng vùng trúng của một phát bắn. Với shotgun dùng điểm tiếp xúc của pellet đại diện trong vùng đó.
  gore_fx.gd sử dụng hạt GPU, vết dẹt theo pháp tuyến cho OpenGL Compatibility, pool 12 chùm, 20/50/100 vết, 5/10/16 mảnh sống 2/4/7 giây.
  RigidBody3D chỉ phục vụ hình ảnh, đối chiếu bề mặt toán học của terrain.gd để nảy và dừng, không thêm va chạm vào map.
  Tiếng kim loại dùng lại plate. Chưa kiểm chứng mọi tiếp xúc ở góc tường và gầm thang.
- room.gd nhận chỉ số skin 0–3 khi join. Host chốt skin và sự kiện. net_match.gd / coop.gd gửi tin tin cậy
  [visual_hit, epoch, victim, zone, gun, force, point, direction, normal, flags, bits]. Victim dương là người, âm là bot.
  flags 1 văng mũ, 2 tách bộ phận, 4 tử vong. bits chứa skin, mũ, mặt nạ tách, mặt nạ kết liễu, chân đau, mantle và số lần trúng.
  net_pawn.gd thêm một số vào cuối snapshot (44 trường), bot 37 trường. Client dùng snapshot để phục hồi hình ảnh khi xem muộn.
  Giữ nguyên luồng impact, blast và seed SG8. helmet_cam.gd cập nhật mặt nạ camera khi đổi model.

## Kiểm tra

Dùng Godot debug: `godot --headless --script visual_test.gd -- --test`, tương tự với online_test.gd, mission_test.gd, coach_test.gd,
ai_test.gd, mvp_test.gd, vault_test.gd và fall_test.gd. Chạy `godot --headless -- --test` cho bộ kiểm tra chính gồm Aim Lab.
Kiểm tra dấu OK cuối log và rà SCRIPT ERROR, ERROR, WARNING. Lệnh headless không đo chất lượng render.
Trong hai cửa sổ cùng phiên bản, mở phòng Co-op Nhà xe, chọn hai skin khác nhau, một máy tắt máu và mảnh văng.
Thử T, đổi súng, trượt, leo, bắn chân và mũ, quan sát sau khi chết. So HP, hướng đạn và mũ giữa hai máy.
Đo thời gian khung hình thật khi 5 người và 5 bot cùng bắn trước khi kết luận về RTX 4050.


# Chặng 2 · Kiện hàng và rơi tự do · 24/12/2026

Tiếp nối `6b2a0c1` trên `aimforge-map-v2-stage2`, PR #20. Giữ bản đồ JSON, phím Space, C, Shift + C và cấu hình cũ. Cập nhật đồng bộ Host và Client. Phần dưới lưu lịch sử các bản trước.

## Vì sao chân bị khóa và nắp nhấp nháy

- Hai thùng đáy cũ của `crate_stack` rộng 0,49 W mỗi thùng, cách tâm 0,50 W. Khe 0,01 W làm mất mặt đỡ tại đường ghép. Đai cao bằng thân, cùng tâm Y nên hai mặt trên trùng nhau. Gờ vẽ của hộp thường cũng chỉ nhô 4 mm.
- Lúc tâm chân vừa ra khỏi mép, logic cũ bỏ mặt đỡ trong khi kiểm tra thân vẫn mở rộng hộp 0,38 m. Sau một nhịp rơi, mọi hướng đi có thể bị từ chối. Hộp xoay đã có phép đổi trục đúng trong `Piece.hit`. AABB thế giới chỉ lọc sơ bộ trước phép giao đoạn trong tọa độ hộp.
- `map_data.gd / validate, build` và `terrain.gd / parse, add_feature, markings` giữ một AABB cho hộp thẳng cũ, một khối định hướng cho hộp xoay. Áp dụng ngoại hình mới cho vật chắn đặc v2 cao 0,45–1,55 m, rộng và sâu từ 0,40 m, cũng như crate và crate_stack. Giữ cửa sổ, sàn và móng đồi. `combat.gd / ray` vẫn qua `duel.gd / blocked` và `terrain.gd / surface_hit`.
- `props.gd / put` ghép kín cả tầng dưới thành một khối, tầng trên riêng để giữ bậc đứng bên phải. `map_geometry.gd / cargo, build, render_batch` dùng cùng biến đổi cho khối WALK + SHOT và hình vẽ. `cargo.gd / draw, panel` dựng pallet, nắp, ván, khung, đai bằng hai nhóm MultiMesh. Độ nhám 0,91 và 0,39. Mặt ván lùi 12 mm so với nẹp, không có đai chồng lên nắp. Chi tiết trang trí không tạo va chạm.
- `terrain.gd / inside, landing_y, move_feet, separate, push_out` và `map_geometry.gd / Piece.contains` kiểm tra đĩa chân với cạnh và góc trong hệ tọa độ cục bộ. Chỉ buông mép khi đĩa chân rời hẳn. Tách ngang tối đa 4 vòng, từ chối dịch quá 12 cm. `vault.gd / stable, try_vault, Arc.settle` dò 12 điểm quanh chân, kiểm tra khoảng trống trên đường đi và biên, thử sâu thêm khi vào chéo. Sau leo chỉ nhận hiệu chỉnh nhỏ dưới 2 cm cùng độ cao. Dùng chung tại `main.step_climb`, `duel.vault_step` và `net_pawn.simulate`.

## Hiệu chỉnh rơi

| Hằng số trong fall.gd | Giá trị |
| --- | --- |
| UP_G / DOWN_G | 19 / 24 m/s² |
| TERMINAL / AIR_ACCEL | 28 m/s / 14 m/s² |
| MEDIUM / HIGH | Từ 2,2 m / trên 3,5 m |
| RECOVERY | 0 / 0,20 / 0,38 s |
| PACE | 100 / 78 / 42 % tốc độ |
| DIP | 0 / 10,5 / 22 cm, giữ giới hạn mắt |
| GAIN / PITCH của land | 0,94 / 1,16 / 1,32 và 1 / 0,88 / 0,74 |

- `fall.gd / step` tách bước qua đỉnh và qua vận tốc giới hạn, tính tốc độ ngay tại mặt đỡ trước khi đặt vy về 0. Độ rơi lấy đỉnh thế giới trừ cao độ đáp. `apply` chỉ tính HP trên 3,5 m. Với x = max(0, v²/48 − 3,5), làm tròn 10 + 10x + 1,1x², tối đa 100 HP. Rơi đứng 3,51 / 5 / 7 / 9 m mất 10 / 27 / 58 / 98 HP. Giữ ngồi giảm 15% khi đòn gốc không gây chết. Từ 2,2 m luôn Ồn. Dưới ngưỡng này giữ luật nhảy ngồi im của `stealth.gd / landed`.
- `terrain.advance`, `main.gd / reset_motion, start_climb, terrain_step, move_player, touchdown` và `fall.gd / steer, tick, pace, dip, shake, sound` xử lý rời mép, trần, quán tính, nhún, tiếng land có sẵn. Bám dốc, bậc, bắt đầu leo và hồi sinh xóa đỉnh rơi. Miễn sát thương áp dụng cho người chơi offline và báo HP giả định. Bot và người chơi online vẫn chịu sát thương như quy tắc giao chiến.
- `fieldcraft.gd / handle`, `duel.gd / enter, try_climb, gravity_step, safe_move, follow, animate` dùng cùng trọng lực và kiểm tra độ rơi dự kiến trước khi đi khỏi mép. Bỏ sai số độ cao dưới 0,1 mm khi bám thang. `combat.gd / Fighter, finish_down, fall_death, strike, render`, `squad.gd / down, tick`, `review.gd / fall_death, describe, suggest`, `mission.gd / check_end, result_screen` ghi Rơi từ độ cao, không quy thành phát đạn hay hướng bắn lén.
- `net_pawn.gd / simulate, snapshot, apply` để Host tính HP, dùng bit 15–22 cho mức rơi, thời gian và nguyên nhân chết. `net_match.gd / receive_state, first_person, tick`, `coop.gd / emit_sound, receive_state` đồng bộ phản hồi và âm thanh. Không thêm tệp âm thanh.

## Kiểm thử

Chạy `godot --headless --path . --script res://fall_test.gd -- --test` và thay tên script cho từng bộ. Kiểm tra cả Assertion và SCRIPT ERROR. Godot 4.8 đạt 110 mốc trong 13 bộ gồm game chính, AI, awareness, MVP, coach, mission, heightfield, terrain, stage2, vault, cargo, fall và online loopback. Godot 4.4.1 chạy lại 5 bộ terrain, stage2, vault, cargo và fall. Bài chạy game chính 4.8 còn cảnh báo ObjectDB khi thoát, cũng gặp trên bản gốc.

- `cargo_test.gd` thử 7 yaw × 32 hướng, tia chạm, leo, đi khỏi mép, tách góc và từ chối khe 0,6 m. `vault_test.gd / check_cargo` leo qua lại 32 lượt trên bốn vị trí ở Khu tập kết 02. Xem thêm ba khung hình OpenGL của hộp xám, hộp nâu xoay và cụm thùng. Chưa playtest thủ công trên máy Windows.
- `fall_test.gd` đo 30/60/144 Hz, bước hụt và nhảy khỏi sàn 3,6 m, nhảy ngồi, miễn HP, camera, trượt thang, bot né mép và chết do rơi. `terrain_test.gd / check_jump` đo từ lúc chân rời hẳn mép và yêu cầu Ồn dù giữ C khi đáp từ 3,6 m.
- Thử tay ở examples/stage2_test.json. Đi qua lại hộp xám (-5, -13), hộp nâu (-4,6, 12), hộp xoay (4, 12) và nửa phải cụm thùng (-5, 2,6). Lên cầu thang, đi khỏi cạnh mở gần X=1,8 Z=−7. Thử có và không nhảy, bật tắt Damage, rồi trượt xuống thang bằng Shift + C để đối chiếu.

---

# Map v2 · Chặng 2 · Space, Vault/Mantle và nền đồi · 24/12/2026

Nhánh `aimforge-map-v2-stage2`, PR #20 vào `aimforge-heightfield`. Bản nền `0263e57`, mã gameplay và test `7505a23`. Thoát game, giải nén AimForge-Stage2-Vault-Hills-Patch.zip vào gốc bản **đã cài Chặng 2** (cạnh AimForge.exe). Mọi máy Co-op nên dùng cùng bản. Giữ riêng profile.cfg, maps/ và music/. Không áp trực tiếp lên Chặng 1, bản Duel cũ hay bản chỉ có PCK.

## Sửa nhảy sát vật cản

- Trên Khu tập kết 02, khối jersey ở X=5,2 Z=6 xoay 34°. Trước sửa, 39/80 vị trí của probe có mắt thấp dưới 0,84 m. Ở một khung hình, chân Y=0 và jump_y=0,2025 m nhưng gờ bên cạnh bị coi là trần cách chân 0,2632 m. ground_y xét tâm, ceiling xét bán kính 0,38 m. Phép tăng crouch theo HEIGHT trừ khe hở kéo mắt còn 0,0066 m.
- `props.gd / put` dùng một hộp WALK, giữ ba khối DRAW và SHOT riêng. `terrain.gd / forced_low, landing_y, advance, eye_position` xét tư thế theo mặt đỡ của tầng, chỉ nhận mặt chịu lực và nhả bệ khi tâm bước khỏi mép. Bản nháp từng giữ mép quá lâu gây lỗi Nhà xe tại terrain_test.gd dòng 183. Giữ nguyên assertion. Chỉ giới hạn vận tốc hướng lên khi đụng trần. Mắt tối thiểu 1,03 m trên nền hiện tại, kể cả khi nghiêng. Không kẹp nền âm về 0.
- `main.gd / move_player`, `net_pawn.gd / eye, simulate` và `net_match.gd / first_person` dùng cùng quy tắc, xóa thông báo khi thoát gầm. Vẫn giữ ngưỡng gầm 1,30 m và 2,20 m.

## Vượt khối và leo bệ

- `vault.gd / try_vault, top_at, stable, clear_arc, Arc.point` dò hình học theo hướng tiến, bước 0,025 m. MIN_VAULT_H = 0,45 m, MAX_VAULT_H = 1,55 m, REACH = 1,05 m, THIN = 1 m. VAULT_TIME = 0,44 s qua vật mỏng, MANTLE_TIME = 0,49 s lên bệ rộng. Kiểm tra 81 vị trí dọc quỹ đạo, trần 2,2 m, biên lùi 0,46 m, độ ổn định và dốc đích tối đa 45°. Hình học không hợp lệ thì Space vẫn nhảy bình thường.
- `main.gd / _input, start_climb, step_climb, stop_climb, pose_weapon, unavailable, fire` xử lý góc nhìn, hạ tay súng, khóa tấn công và dọn trạng thái. `squad.gd / trigger`, `duel.gd / trigger, discharge` chặn cả đường bắn trực tiếp. Tận dụng foley swing giảm âm lượng khi bám (Khẽ) và land khi đáp (Ồn), giữ C khi đáp để im với người chơi. Không thêm file âm thanh hoặc sửa radio.gd và youtube.gd.
- `duel.gd / follow, try_climb, vault_step, plan, animate, articulate, footwork, enter, begin_fall` dùng cùng phép thử cho bot Lv 4–5 trên map v2. Chỉ vượt khi tiến gần mục tiêu đường đi, kiểm tra lại sau 0,15 s. Kết thúc tính lại đường. `Vault.drop_from` xử lý bước xuống bệ tách khỏi lưới đi bộ. Giữ cơ chế cũ trên sân phẳng. `combat.gd / tick, strike` tránh tiến hai lần khi rút lui và dọn leo lúc bị hạ.
- `net_pawn.gd / command, simulate, busy, pose, snapshot, apply` để Host quyết định từ lệnh nhảy. `coop.gd / bot_frame, replicate` và `net_match.gd / first_person` đồng bộ động tác bằng bit trống trong flags. Không đổi độ dài gói, không mở thêm map Online.

## Đồi 17, cổng và HUD

Trước đây lưới dừng ở biên, shader bỏ phần ngoài sân, đáy skyline cố định Y=−1. Khung, sọc và cửa lấy cao độ khác nhau. Chữ chỉ hướng bắt đầu tại X=487 trong khung thông số.

- `heightfield.gd / grade_gates` lấy bốn góc chân cổng, san phẳng đỉnh lưới dưới cửa và lối ra, hòa dần với nền. `terrain.gd / parse` làm bước này trước vật cản, mesh, graph và spawn. `map_data.gd / build` dùng cùng item.y với cửa cuốn. Trụ kéo sâu thêm 1 m.
- `heightfield.gd / apron_mesh` và `terrain.gd / build_ground` nối kín vòng đỉnh ngoài cùng, kể cả ô cuối dư và bốn góc. Vành rộng 64 m chỉ để hiển thị. Shader sàn trong `main.gd` giữ phần ngoài, sơn viền trực tiếp trên tam giác cách biên 0,40 m. Không tạo sàn Y=0. `map_data.gd / build_skyline` hạ đáy tới dưới điểm thấp nhất 1 m. `heightfield.gd / footing`, `terrain.gd / parse, add_feature`, `map_geometry.gd / box` dùng giới hạn dưới của các ô phủ đáy sau xoay, chỉ kéo phần tiếp đất. Giữ gầm và khe mở. `main.gd / start` chuyển bearing sang X=554, căn giữa, thêm nét viền.
- Tương thích 4.4.1 bằng phép nhân Basis.from_scale thay Basis.scaled_local trong duel.gd, coop.gd, gear.gd, ultra.gd, terrain.gd và map_geometry.gd.

## Kiểm tra

1. Map tùy chỉnh → Cầu thang → Chọn cho Duel. Bấm Space liên tục dưới chiếu nghỉ và bệ trái, giữ Shift đi ra. Kiểm tra mắt, đứng dậy, hết chữ Trần thấp. Hướng về jersey ở gần, nhấn Space và giữ bắn. Thử lại với bệ rộng, nhìn bot Lv 4–5 từ bên cạnh.
2. Mở Đồi thử, nhìn bốn hướng và các chân cửa. Rãnh (12,0) vẫn ở −1,4 m. Mở lại Cảng Lam và Nhà xe. Bài heightfield_test.gd thêm cổng trên dốc với cell 0,75 m và jersey xoay.
3. Chạy Godot debug với dữ liệu riêng. Dùng `godot --headless --path . --script res://vault_test.gd -- --test`, thay tên tương ứng cho các bộ khác. Bộ chính dùng `godot --headless --path . --quit-after 900 -- --test`. Đọc cả lỗi trong log.

Godot 4.8 Linux đạt 101 mốc trong 11 bộ gồm main, ai, awareness, mvp, coach, mission, online, terrain, heightfield, stage2 và vault. Godot 4.4.1 đạt 34 mốc trong bốn bộ terrain, heightfield, stage2, vault. Cả hai kiểm tra cú pháp 41 script. Bài cũ ép nhảy thường 6.800 khung hình quanh jersey có mắt thấp nhất 1,65 m trên nền. Kiểm tra render OpenGL phần mềm ở bốn hướng, cổng dốc và bot vượt jersey theo khung hình. Còn cảnh báo ObjectDB khi thoát bộ chính. Chưa kiểm chứng Windows, FPS thực, hai máy vật lý hay mọi map do người chơi tạo.

---

# AimForge · Map v2 · Chặng 2 · Công trình và cầu thang

Nhánh `aimforge-map-v2-stage2` bắt đầu tại [v0.1-map-v2-stage1](https://github.com/haohiepqb2013-ai/AimForge/releases/tag/v0.1-map-v2-stage1) (`c1d88fe`). Release đó giữ nguyên Chặng 1. Để thử Chặng 2, mở **Map tùy chỉnh → Cầu thang → Kiểm tra → Chọn cho Duel** rồi chơi **Khu tập kết 02**. Nguồn mẫu là `examples/stage2_test.json`. Luật chọn bản đồ phòng Online vẫn như trước.

## Cách dựng map

Dùng `version: 2`. Đơn vị mét, góc `yaw` tính bằng độ quanh +Y, hướng lên mặc định của thang là −Z, +90° quay sang −X. Ví dụ các trường có thể ghép vào một map có sẵn

```json
{
  "stairs": [
    {"at":[0,2.6],"w":3,"d":7.2,"y_low":0,"y_high":3.6,"steps":20,
     "yaw":0,"landing":1.2,"open_under":true,"railing":"bars","surface":"metal"}
  ],
  "platforms": [
    {"x":0,"z":-4,"w":6,"d":6,"y":3.6,"h":0.25,"railing":"bars","surface":"metal"}
  ],
  "ramps": [
    {"x":9.46091,"z":-4.77138,"w":2.8,"d":4,"y_low":0,"y_high":1.2,"dir":"-z","yaw":-20}
  ],
  "obstacles": [
    {"x":-9,"z":-2,"w":7,"h":2.65,"d":0.35,"yaw":0,"openings":[{"x":0,"y":1.05,"w":2.1,"h":0.78}]}
  ],
  "props": [
    {"kind":"container20","x":11,"z":10,"yaw":-24},
    {"kind":"fence_b40","x":8,"z":1,"w":7,"h":2.1}
  ]
}
```

- `at` là tâm hình chiếu thang, không tính đoạn dẫn vô hình. `landing` là chiều sâu chiếu nghỉ giữa thang, đã tính trong `d`. Bỏ qua hoặc false là 0, true là 1,2 m. Mặt bậc = (d − landing) / steps. Mẫu có bậc 0,18 × 0,30 m. Chừa thêm một mặt bậc phía chân thang. Giới hạn 2–96 bậc, mặt ≥ 0,18 m, cao ≤ 0,32 m, độ dốc ≤ 0,75 và rộng ≥ 1,2 m. `open_under` mặc định false, true để đi dưới tấm nghiêng dày 0,14 m.
- `platforms.y` là mặt trên, `h` là độ dày. Gầm tự mở theo khoảng trống. `ramps.dir` nhận ±x hoặc ±z trong hệ trục cục bộ trước khi xoay. Lan can ở hai cạnh dọc. `none` để trống, `solid` kín, `bars` cản người nhưng chỉ trụ và tay vịn cản tia.
- Vật cản vẫn nhận `[x,z,w,h,d]` và màu tùy chọn. Có thể thêm góc xoay hoặc đối tượng tùy chọn ở cuối. Với `obstacles` hoặc prop `wall`, mỗi lỗ dùng `[x,y,w,h]` hoặc đối tượng như trên. X lệch từ tâm tường, Y đo từ đáy tới mép dưới lỗ. Tối đa 12 lỗ, không chồng nhau hay vượt tường.
- `props.gd` có 37 tên trong `TYPES`, gồm cả các tên thay thế. Giữ thêm bốn loại cũ `pillar/roof/wall/crate`. Tọa độ `x,z` ở tâm, `y` nếu có là mặt trên. Bỏ `y` để đặt chân trên nền tại tâm. Muốn đặt lên tầng cao ngay trên một lối đi, chỉ định `y` rõ ràng. Dùng kích thước mặc định hoặc ghi đè `w,h,d`. Trang trí trong `DECOR` không cản di chuyển hay tia. Các mẫu xe dùng khối va chạm đơn giản quanh thân và cabin. Hàng rào dùng song dựng bằng hình học để mỗi khe có đường bắn thật.
- `surface` nhận concrete, asphalt, dirt, mud, metal, wood, grass, stone. Âm bước chân dùng hai nhóm có sẵn, dirt và mud cùng nhóm grass, còn lại cùng nhóm stone. Cây, cỏ và các chi tiết trang trí không thay đổi tầm nhìn của AI.

## Điểm nối và kiểm tra

- `map_library.gd` mở mẫu và gọi bộ kiểm tra. `map_data.gd:validate` và `terrain.gd:parse/add_feature` kiểm tra trường dữ liệu, giới hạn và biên sau xoay. `incline.gd:local_top/assemble` tách mặt đỡ liên tục khỏi từng bậc thật. `map_geometry.gd:wall/rail/hit/build` dùng các hộp trong hệ trục cục bộ, gom lượt vẽ bằng MultiMesh và lọc tia theo vùng. `props.gd:put` chọn model AFM hoặc dựng hình.
- `terrain.gd:ground_y/headroom/walk_clear/advance/build_graph/surface_hit` dùng chung cho di chuyển, tìm đường và kiểm tra tia. `combat.gd` và `duel.gd:blocked` đã đi qua đường kiểm tra này. `stealth.gd:wants_low/ground`, `main.gd:move_player`, `duel.gd:follow/animate`, `net_pawn.gd`, `net_match.gd:first_person` xử lý tư thế, tốc độ, âm bước và lời nhắc.
- Chạy hoặc trượt từ cổng lên chiếu nghỉ rồi xuống. Kiểm tra bot lên và xuống sàn. Thử đi dưới đoạn cao của thang. Giữ Shift qua bệ bên trái có gầm 1,6 m để thấy **Trần thấp**. Dưới 1,3 m không lọt, từ 1,3 đến dưới 2,2 m tự ngồi, từ 2,2 m đứng được.
- Bắn qua cửa sổ bên trái, thử lại ở mép tường. Bắn qua khe rào bên phải, sau đó nhắm trúng trụ. Thử dốc xoay phía sau rào. Mở lại Cảng Lam, Nhà xe và Đồi thử.
- Test với bản Godot debug từ thư mục chứa `project.godot`. Lệnh `godot --headless --script res://stage2_test.gd -- --test` kiểm tra cả 37 tên, đường bot hai chiều và đối chiếu 240 tia với phép thử từng hộp. Chạy tương tự với `heightfield_test.gd` và `terrain_test.gd` để kiểm tra map cũ. Dùng thư mục dữ liệu người dùng riêng khi chạy test.

---

# AimForge · Map v2 · Chặng 1 · Địa hình lưới độ cao

Nhánh `aimforge-heightfield` tách từ `aimforge-helmet-cam` tại `f30923e` (PR #18). Mở **Map tùy chỉnh → Đồi thử → Chọn cho Duel**. Mẫu gốc ở `examples/hill_test.json`. Mẫu mới vẫn mở Cảng Lam. Chặng này giữ quy tắc chọn map Online hiện có.

## Dữ liệu JSON

Map `version: 2` có thể thêm trường sau. Các thao tác chạy theo thứ tự. Bỏ hẳn trường này để dùng mặt sân phẳng như cũ.

```json
{
  "terrain": {
    "cell": 2, "base": 0,
    "ops": [
      {"op":"plateau","rect":[-16,-8,6,15],"y":2.8,"blend":4},
      {"op":"slope","rect":[-16,7,6,6],"y0":0,"y1":2.8,"toward":"n","blend":2},
      {"op":"hill","at":[0,0],"r":9,"h":3.6},
      {"op":"ditch","path":[[12,-10],[12,10]],"width":3,"depth":2,"blend":4}
    ]
  }
}
```

- `bounds` là [x0,z0,x1,z1]. `rect` là [x nhỏ nhất,z nhỏ nhất,rộng,sâu]. Hướng dốc n/s/e/w tương ứng −Z/+Z/+X/−X. Đơn vị mét. Plateau và slope đặt cao độ, hill cộng, ditch trừ. Cell 0,5–8 m, ít nhất 2×2 đỉnh, tối đa 40.000 đỉnh, 128 thao tác và 6 triệu phép lấy mẫu có tính số đoạn rãnh.
- Player, cửa, ngưỡng và tâm đáy obstacles bám mặt đất. Với terrain, loa [x,z] hoặc [x,0,z] tự đặt tâm cao 4,6 m theo cột loa. [x,y,z] với y khác 0 dùng tọa độ tuyệt đối, kể cả âm nếu ở trên mặt đất. Đặt cửa trên khoảng đất tương đối phẳng, chừa khoảng trống trước cửa. Đặt vật cản lớn trên nền phẳng.
- `surfaces` nhận [x,z,rộng,sâu,tên]. Dirt và mud dùng âm grass. Concrete, asphalt, metal và wood dùng stone. Ghi tên chữ thường trong JSON.

### Công trình hiện có trong terrain.gd

X và Z là **tâm** hình chữ nhật. W, D là rộng và sâu. Y là cao độ tuyệt đối của **mặt trên**, H là bề dày tính xuống dưới. Trường color tùy chọn dùng #RRGGBB cho platforms và props.

```json
{
  "platforms": [{"x":0,"z":0,"w":16,"d":8,"y":3.6,"h":0.36}],
  "ramps": [{"x":-5,"z":8.5,"w":3.6,"d":9,"y_low":0,"y_high":3.6,"dir":"-z"}],
  "props": [{"kind":"pillar","x":-11,"z":0,"w":0.85,"d":0.85,"y":6.64,"h":6.64,"color":"#d28b37"}]
}
```

Ramps dùng hướng lên +x, −x, +z, −z (dấu trừ ASCII), độ dốc tối đa 0,75 và bề ngang tối thiểu 1,2 m. Props nhận pillar, roof, wall, crate. Giữ giới hạn cũ 0 ≤ y_low < y_high ≤ 40 và 0,08 ≤ h ≤ y ≤ 40. Chưa nhận stairs hoặc khối xoay.

## Điểm nối và kiểm thử

- `heightfield.gd` dùng parse, ground_y, ray, build_mesh. `map_data.gd` kiểm tra schema, tính ground_point, cửa và loa. `map_library.gd` thêm nút mẫu. `terrain.gd` kết hợp đất, bệ và dốc qua ground_y, clear_body, move_feet, build_graph, linked và surface_hit.
- `main.gd::build()` dùng mesh 16×16 ô thay PlaneMesh, giữ lại Sky khi chuyển sân. `duel.gd` đặt cao độ cửa, kiểm tra blocked, impact và vệt bắn. `combat.gd::ray()` đã gọi blocked nên dùng chung kết quả. `coop.gd::stop_distance()` bỏ giới hạn sàn 0 khi có lưới. `stealth.gd` cập nhật Entry và Casings.
- Từ cửa chính, chạy thẳng lên đồi giữa, rẽ trái lên cao nguyên hoặc xuống rãnh bên phải. Thử bắn ngang chân đồi, bắn qua đỉnh và bắn xuống đáy rãnh cạnh loa. Thử lại Harbor và Garage, kể cả dưới gầm và trên dốc.
- Chạy `engine\Godot.exe --headless --script res://heightfield_test.gd -- --test` bằng bản debug để thử schema, cửa/loa, di chuyển, bot, giao điểm tia, vỏ đạn và lưới ghép với bệ/dốc. Chạy thêm terrain_test.gd và online_test.gd cùng tham số. Kiểm tra cả SCRIPT ERROR và các mốc _OK.

---

# AimForge · Chạy từ tư thế ngồi và camera đồng đội

Nhánh `aimforge-helmet-cam` tách từ `aimforge-coop` tại `ba1b700` (PR #17). Giao thức 14, UDP 27711. Cập nhật cả Host lẫn Client để dùng cùng luật di chuyển. Không gửi thêm hình ảnh hoặc âm thanh qua mạng.

## Điều khiển và mã nguồn

- **C → Shift** đứng lên mượt, giữ hướng để chạy và phát tiếng **Ồn**. Đứng tại chỗ vẫn Im. Giữ C sẽ ngồi lại khi nhả Shift. Với “Nhấn 1 lần”, Shift xóa trạng thái ngồi, cần bấm C lại. **Đang chạy → C** vẫn trượt theo tốc độ và hồi chiêu cũ. Dưới gầm thấp, nhân vật đi thấp đến khi đủ chỗ đứng. Ctrl mặc định là nghiêng tự do, Shift ưu tiên di chuyển. Có thể đổi phím ngồi sang Ctrl.
- `main.gd` bổ sung phím số 17 trong BINDS/KEYS, xử lý cấu hình cũ ở `_ready()`, tách `raw_held()`, `held()`, `press_action()` và `move_player()`. `motion.gd` vẫn giữ cơ chế khóa tâm bài Tracking. `stealth.gd::wants_low()` kiểm tra trần theo cao độ chân. `step()` nhận trạng thái phím ngồi gốc để tránh tạo lần bấm C giả khi nhả Shift.
- `net_match.gd::input()/controls()` dùng cùng quy tắc khóa phím, gửi bit ngồi gốc. `net_pawn.gd::wants_low()/simulate()/command()` để Host quyết định tư thế, trượt, tốc độ, mức ồn và dẫm vỏ đạn. Bản tin `state` giữ nguyên định dạng.
- `coop.gd::input()/tick()` chỉ bật camera khi người chơi còn sống đã ra khỏi cổng. **T** lần lượt xem đồng đội sống theo ID rồi tắt. Nếu T đã gán, xem **Cam đồng đội** trong cài đặt phím. Khi mất mục tiêu, hiện **MẤT TÍN HIỆU** 1 giây rồi chọn người khác hoặc tắt. Khi mình bị hạ, chuyển thẳng sang Spectate.
- `helmet_cam.gd::setup()/cycle()/tick()/restore_layers()` dùng chung World3D, mắt và góc xoay từ NetPawn, kiểm tra khoảng lệch gần tường. Khung 320×180, tối đa 20 hình/giây, tắt cập nhật khi đóng. Layer 19 dành cho cơ thể người xem trong PiP, 20 cho mô hình đồng đội đang xem và vũ khí góc thứ nhất trên màn chính. Không có listener phụ. Phím đổi camera chỉ xử lý tại máy người xem.

## Thử nhanh

1. Vào Duel hoặc Vượt ải solo. Thử ngồi yên và đi ngồi, giữ Shift + W, nhả Shift, thử lại cả giữ và bật/tắt C. Kiểm tra camera, bước chạy, HUD và sáu vỏ đạn trong một ô. Bấm C khi đã chạy để trượt. T không mở camera ở Solo, Aim Lab, Huấn luyện viên hay Duel Online.
2. Chạy hai cửa sổ Godot từ cùng thư mục dự án. Host tạo phòng Online, chọn Vượt ải Co-op → Nhà xe 07 → Lv 1. Client nhập 127.0.0.1, cổng 27711, cùng mã và mật khẩu, bấm Sẵn sàng. Host bấm Bắt đầu.
3. Sau khi ra cổng, bấm T trên cả hai máy. Một người xoay, ngồi, chạy lên dốc, đổi súng và nhìn lại bạn. Kiểm tra tên, HP, tư thế, địa hình, hình ảnh không vướng mũ và âm thanh vẫn ở người xem. Bấm T lần nữa để tắt. Cho Client bị hạ, Host thấy mất tín hiệu rồi tắt, Client chỉ còn Spectate. Thêm Client thứ hai để thử đổi lần lượt và ngắt kết nối người đang xem.
4. Dùng bản Godot debug trong thư mục test. `engine\Godot.exe --headless --script res://terrain_test.gd -- --test` kiểm tra cả hai kiểu ngồi và trần giả lập 1,4 m trong `check_cancel()`. `engine\Godot.exe --headless --script res://online_test.gd -- --test` kiểm tra `check_helmet()` và `coop_checks()` trong phòng 2–5 người, kể cả trượt, bẫy vỏ đạn, mất tín hiệu, chết và khán giả. Xem cả log lỗi và các mốc `_OK`.

---

# AimForge · Vượt ải Co-op (`aimforge-coop`)

Nền `aimforge-terrain` tại `80e268d` (PR #16). Phòng ENet UDP 27711, giao thức **14** cho cả Duel và Co-op. Mọi máy cần cùng phiên bản và cùng dữ liệu sân. Co-op hỗ trợ cả bốn ải, kể cả Nhà xe 07. Duel Online vẫn chọn sân phẳng như cũ.

- 2–5 người cùng xuất phát một phía, tối đa 5 khán giả nếu cho phép. Một mạng mỗi người, không sát thương đồng đội. Mất kết nối là rời đội, điểm hạ gục đã có vẫn hiện khi tổng kết. Host rời thì đóng phòng.
- Hạ hết địch để thắng. Còn một người vẫn tiếp tục. Bị hạ thì theo dõi người sống bằng Q/E, V đổi góc nhìn. Thời gian tính từ sau lúc ra cổng. Không giới hạn theo thời gian Duel.
- Host chốt kết quả và gửi cùng bảng điểm cho cả phòng. Chỉ người tham chiến lưu thành tích thắng nhanh hơn ở `profile.cfg` → `[coop]` → `best_<mission_id>_lv<level>_ms`. Solo vẫn dùng `[missions]`. Khi cả đội và Host chọn **Chơi lại**, trận mới bắt đầu. **Host đổi ải** trở lại phòng và đặt lại sẵn sàng.

## Luồng đồng bộ

| Gói | Nội dung |
| --- | --- |
| `list`, `ready`, `load`, `loaded` | Cấu hình gồm id ải, map, Lv 1–5 và mã kiểm tra dữ liệu sân. Số phiên bản phòng ngăn xác nhận cũ sau đổi ải. Mỗi lần bắt đầu tăng `epoch`. |
| `control` | Số thứ tự, phím, yaw/pitch, lệnh, vũ khí và ống ngắm. Co-op thêm XYZ chân, cờ ngồi/nhảy/trượt và mức ồn 0–2 để đối chiếu. Host tự mô phỏng chuyển động và tiếng động, bỏ qua vị trí do Client khai khi tính trúng đạn. |
| `state`, `bots` | Hai gói riêng, tối đa 30 lần/giây, bỏ ảnh cũ theo số nhịp. 43 số mỗi người, 36 số mỗi bot. Vị trí gồm cao độ, tư thế, súng, HP, ngã, trạng thái cửa và tiến độ. |
| `cue`, `blast`, `impact`, `floor` | Tiếng động, phát bắn, kết quả trúng/hạ, bẫy hiện có cho khán giả vào muộn. SG8 dùng seed do Host cấp, trục bắn và tầm dừng từng tia. ID dương là người, âm là `-(slot+1)`. |
| `result`, `lobby` | Kết quả gồm thắng/thua, mili giây, số địch hạ và bảng điểm theo ID. Trở về phòng khi Host đổi ải. |

Kênh 0 tin cậy cho lệnh và sự kiện quan trọng. Kênh 1 cho điều khiển liên tục, ảnh trạng thái và bước chân. Host chọn mục tiêu sống theo góc nhìn và `blocked()`, nghe tiếng thật. Client chỉ dựng hình bot. Không gửi kết quả sát thương từ Client.

## File và cách thử

- `room.gd` có `select_trial/choose_level/apply_settings/complete/summary`. `mission.gd → prepare` tách tùy chọn tạm khỏi hồ sơ solo. `net_match.gd` chia sẻ luồng nhận điều khiển, theo dõi và gửi trạng thái.
- `coop.gd` kế thừa trận Online, phụ trách `choose_target/resolve_combat/attack/damage/bot_frame/replicate`. `squad.gd`, `duel.gd`, `fieldcraft.gd`, `combat.gd` dùng mục tiêu của từng bot. `gear.gd → pattern` nhận seed tùy chọn. `main.gd` và `net_pawn.gd` dùng chung `terrain.gd → advance`.
- Hai cửa sổ Godot nên chạy từ hai bản sao để mỗi bên sở hữu một hồ sơ. Mở **Chơi Online / Phòng**. Máy A tạo phòng, chọn **Vượt ải Co-op → 04 Phong tỏa nhà xe → Lv 2**. Máy B dùng cùng ID, mật khẩu và cổng, nhập `127.0.0.1` nếu cùng máy hoặc IPv4 LAN của A. Bấm **Sẵn sàng**. A đổi Lv, xác nhận B phải sẵn sàng lại rồi bấm **Bắt đầu**.
- Cùng chạy lên dốc, thử trượt, bắn SG8 và nạp đạn. Thử bắn xuyên sàn. Cho một người bị hạ, đổi góc theo dõi, sau đó để cả đội bị hạ. Chơi lại, thắng ải, so giờ, điểm và kỷ lục. Đổi ải rồi chuyển về Duel.
- Tự động chạy `godot --headless --path . --script res://online_test.gd -- --test` trong bản sao. Đọc cả stderr. Bài thử dùng ENet loopback với vị trí và sát thương kiểm soát để tái hiện thắng/thua, SG8, dốc, 5 người và người xem vào muộn. Chạy thêm `terrain_test.gd`, `mission_test.gd` và các lệnh hồi quy Coach bên dưới.

---

# AimForge · Địa hình nhiều cao độ (`aimforge-terrain`)

Nền `aimforge-missions` tại `9056088`. Tầng 2 bổ sung địa hình cho Duel ngoại tuyến và Vượt ải. Trong danh sách **Tầng 1**, chọn **Trang sau → 04 Phong tỏa nhà xe**. Map Nhà xe 07 có hai dốc, tầng lửng 3,6 m, gầm cao 3,24 m và bục 0,58 m. Đội hình ARC, SG8, S7, SG8. Chọn Lv 1–5, chuẩn 135 giây, kỷ lục theo id `garage` và Lv. Từ giao thức 14, Co-op dùng được Nhà xe 07. Duel LAN vẫn dùng bản đồ phẳng.

## JSON map

Map `version: 1` giữ đường đọc cũ. Với `version: 2`, giữ các trường bắt buộc cũ và thêm tối đa 128 phần tử cho mỗi mảng tùy chọn dưới đây. Ví dụ rút gọn từ [examples/garage.json](examples/garage.json), cần ghép vào một map đầy đủ.

```json
{
  "version": 2,
  "platforms": [{"x":0,"z":0,"w":16,"d":8,"y":3.6,"h":0.36}],
  "ramps": [{"x":-5,"z":8.5,"w":3.6,"d":9,"y_low":0,"y_high":3.6,"dir":"-z"}],
  "props": [{"kind":"pillar","x":7.35,"z":3.35,"w":0.75,"d":0.75,"y":3.24,"h":3.24}]
}
```

- Đơn vị mét. `x,z` là tâm, `w,d` theo X,Z. Khối hộp chiếm đoạn từ `y-h` tới `y`. Màu `color` tùy chọn dạng `#RRGGBB`. `props.kind` nhận `pillar`, `roof`, `wall`, `crate`.
- `dir` chỉ hướng đi lên (+x, -x, +z, -z). Dốc đặc tới mặt đất, rộng ít nhất 1,2 m, độ dốc tối đa 75%. Nối hai mép ở đúng cao độ, chừa khoảng đứng 1,86 m. Đặt cổng, điểm xuất phát và điểm nấp trên nền 0. Lưới 0,5 m giới hạn 50.000 ô XZ và 70.000 đỉnh, có kiểm tra chi phí theo số khối.
- Thêm map ải bằng tên cố định trong `map_library.gd → MISSION_MAPS`, dùng tên này làm `map` trong `missions.json`. Chỉ số cổng tính theo thứ tự `opposing_gates()`. Đóng gói cả `examples/garage.json` khi xuất bản.

## Điểm móc và kiểm thử

- `map_data.gd`, `map_library.gd`, `terrain.gd` kiểm tra dữ liệu, dựng hình, tính `ground_y/ceiling/move_feet`, tia với mặt dốc và lưới `AStar3D`. `mission.gd` nạp map và vẽ sơ đồ. `room.gd` chặn map v2 trong LAN.
- `main.gd` dùng `terrain_step` cho nhảy, trượt, rơi và tiếp đất. `combat.gd` cập nhật chân và vỏ đạn. `stealth.gd` tách bẫy theo tầng. `duel.gd` dùng `blocked/impact/plan/follow/animate` cho tia 3D, đường đi và dáng ngắm. `squad.gd` phân cổng và bố trí xạ thủ. `tactics.gd` giữ cao độ tiếng động, vẫn làm lệch tọa độ ngang.
- Chạy `godot --headless --path . --script res://terrain_test.gd -- --test` trong bản sao. Bỏ `--headless` để kiểm tra cả vị trí MultiMesh khi có đồ họa. Kiểm tra stderr và chạy lại `mission_test.gd` cùng các lệnh ở phần Coach.
- Thử tay ở ải 04. Từ cổng, chạy lên dốc trái, trượt xuống và thử nhảy lên bục phải. Rơi đứng rồi rơi khi giữ ngồi, so sánh bộ đếm Ồn. Bắn xuyên gầm, bắn vào sàn và mép dốc, quan sát xạ thủ từ dốc đối diện. Thoát rồi thử Duel với `examples/harbor.json`, Aim Lab và Coach.

# AimForge · Vượt ải — Tầng 1 (`aimforge-missions`)

Nền Coach `a600795` (PR #14). Chơi → Vượt ải → chọn ải và Lv 1–5 → Bắt đầu. Một mạng, không hồi sinh, không tăng viện. Đồng hồ chạy sau khi ra cổng. Quá giờ chuẩn vẫn được qua ải. Esc về chọn ải. Không tính vào thống kê Duel, Coach hay Aim Lab.

| Ải | Sân | Địch | Chuẩn |
| --- | --- | --- | --- |
| Đột kích kho hàng | Bến cảng | 2 ARC | 60 s |
| Ổ Shotgun | Phố đêm | 3 SG8 | 90 s |
| Sào huyệt | Hẻm đá đỏ | 2 SG8, ARC, S7 và L40 | 150 s |

## Thêm ải

Sao chép một phần tử trong mảng `missions.json`, đặt `id` mới (ví dụ `depot_2`), `name` và `description` ngắn. Giữ nguyên id cũ để giữ kỷ lục. Danh sách tự phân trang mỗi 3 ải. Không sửa JSON bản đồ.

- `map` là chỉ số trong `main.MAPS` (0 Băng nguyên, 1 Hẻm đá đỏ, 2 Bến cảng, 3 Phố đêm, 4 Nhà kính).
- `enemies.count` từ 1 đến 5. Mỗi bot nhận cùng vị trí trong hai mảng `weapons` (ARC, L40, S7, SG8) và `opposing_gates` (0–4 từ trái sang phải ở đầu sân đối diện, không trùng). Mỗi mảng phải đủ đúng số bot.
- `objective.type` hiện hỗ trợ `eliminate_all`. `par_time` là số giây nguyên từ 1 đến 86400. Bỏ qua cấu hình sai hoặc id trùng. Bản xuất cần đóng gói cả `missions.json`.
- `profile.cfg` → `[missions]` lưu `level` và `best_<id>_lv<level>_ms`. Chỉ ghi thời gian thắng tốt hơn. Ồn tính từng sự kiện lớn của người chơi, kể cả từng phát súng hay nhịp nạp khi tắt SFX, không tính âm của bot.

## Điểm tích hợp và kiểm tra

- `mission.gd` quản lý cấu hình, sơ đồ sân, `launch`, `check_end`, kết quả và kỷ lục. `main.gd` thêm nút, tùy chọn tạm, HUD, đồng hồ, thoát và kết thúc. `squad.gd` dùng `noise/gate/tick` để đếm Ồn, chia cổng và chặn hồi sinh. `duel.gd` dùng `enter/switch_for/tick` để giữ đội hình một mạng và `approach/discharge` cho SG8 áp sát.
- Chạy trong bản sao bằng `godot --headless --path . --script res://mission_test.gd -- --test`. Kiểm tra 4 dòng MISSIONS_*_OK và cả stderr. Các lệnh hồi quy ở mục Coach phía dưới.
- Thử đủ 3 sân, đổi Lv 1 và 5, tắt SFX rồi đi nhẹ, chạy, bắn. Thử chết, chơi lại, thắng quá giờ chuẩn, đi tiếp đến ải cuối. Mở lại game để đối chiếu Lv và từng kỷ lục. Thoát bằng Esc, kiểm tra tùy chọn Duel và map tự tạo được giữ lại, chạy một bài Lab và xem Coach.

# AimForge · Huấn luyện viên (nhánh `aimforge-coach`)

Tích hợp `aimforge-coach.patch` trên main `131c1af` (Duel Elite, PR #13). Hai xung đột ở tài liệu và `duel.gd` được ghép lại. Giữ AI Elite và giao thức LAN 13. Không sửa schema map. Từ Chơi → Huấn luyện viên để chọn bài hoặc xem lại báo cáo. Hết giờ Duel ngoại tuyến cũng mở báo cáo.

## Sơ đồ file và hàm

| Tệp | Thay đổi |
| --- | --- |
| `review.gd` (mới) | `begin / tick / shot / death / finish / suggest / screen / sens_note` |
| `training.gd` (mới) | `start_drill / shot / tick`, `run_duel / save_preset`, `build_plan / run_step / run_lab`, `weekly / chart / screen` |
| `main.gd` | `opt` (ghi đè tạm), `_ready`, `shell`, `home` (nút), `start`, `spawn`, `fire`, `hidden_by_box`, `enter_round`, `_process`, `finish` |
| `duel.gd` | `enter / switch_for` khóa súng khi hồi sinh và đổi cự ly, `trigger` ghi một phát theo bot thực sự trúng |
| `combat.gd` | `strike / volley` phân biệt dao và SG8, `hud` dùng súng kèo |
| `gear.gd` | `choose` giữ SG8 trong Peek, `equip` trả súng khi rời bài |
| `lab.gd` | `run_drill` chạy riêng một khối, không ghi vào lịch sử đo sens |

Dữ liệu mới nằm trong `profile.cfg`, mục `coach`: `reports` (60 trận), `log` (600 dòng), `plan`, `custom`.

## Kiểm tra

```powershell
godot --headless --verbose --path . --script res://coach_test.gd -- --test
godot --headless --verbose --path . -- --test
godot --headless --verbose --path . --script res://ai_test.gd -- --test
godot --headless --verbose --path . --script res://online_test.gd -- --test
godot --headless --verbose --path . --script res://awareness_test.gd -- --test
godot --headless --verbose --path . --script res://mvp_test.gd -- --test
```

Đã chạy bằng Godot 4.8 Win64 headless trong bản sao riêng. Đọc cả stderr vì lỗi assertion ở hàm con có thể không chặn dòng OK cuối. `coach_test.gd` kiểm tra menu khi thiếu mô-đun, ba bài, kèo và hồi sinh, phát trúng, mini-review, SG8, tập lại, tạm dừng Lab, bốn bước và tuần. Test rút ngắn thời gian Lab và kiểm tra lưu/đọc bằng ConfigFile trong bộ nhớ. Chưa đo trọn 10 phút bằng chuột thật.

## Cách thử tay

1. **Báo cáo.** Chơi hết giờ một trận Duel (Esc giữa trận thì không có báo cáo). Đối chiếu số phát, số trúng. Bắn riêng ở dưới 8 m, 8–18 m, trên 18 m. Bắn khi đi và khi đứng. Vẩy cố ý quá đà rồi dừng, xem cột "quá" tăng. Chỉ có một dòng "NÊN TẬP".
2. **Mini-review.** Bật nhận sát thương, để bot bắn từ sau lưng, khi đang chạy, khi đang nạp đạn. Bảng hiện 4 giây, kiểm tra hướng, tư thế, mức ồn.
3. **Dừng rồi bắn.** Đứng yên bắn không được tính. Đi rồi thả phím, bắn ngay thì được tính.
4. **Trượt rồi bắn.** Chỉ phát bắn trong lúc trượt được tính.
5. **Peek Shotgun.** Sau cột không trúng được bia. Ló ra bắn trong 0,8 s được tính. Khi bia mới xuất hiện, phải nấp lại rồi ló ra. Thoát bài phải trả lại súng cũ.
6. **Lộ trình.** Mở Huấn luyện viên → Bắt đầu. Đi đủ 4 bước (3 + 2 + 2 + 3 phút). Bài Lab lặp khối đến đủ thời gian nên có thể dài hơn một ít. Esc → Tiếp tục, rồi Rời bài đo. Lộ trình phải giữ đúng bước.
7. **Biểu đồ.** Sau một lộ trình có ba hàng cột. Tắt mở game, dữ liệu còn nguyên.
8. **Kèo bot.** Chọn kèo Shotgun, bot dùng SG8 ở mọi lượt hồi sinh (trừ khi chấn thương tay buộc rút P9). Về màn Chơi, số bot và cấp AI trong Cài đặt không đổi.
9. **Hồi quy.** Lab v2 đầy đủ, Flick/Tracking/Peek, Duel "Tập lại", phòng Online.

## Giới hạn đã biết

- Game không có quán tính khi đi, nên bài counter-strafe thực chất là "dừng rồi bắn".
- Vẩy quá/thiếu chỉ xét trục ngang, với địch đang nhìn thấy trong 25°. Ngưỡng cần chỉnh bằng chuột thật.
- Mini-review dùng `radio.noise_level` từ HUD. Phát hụt khi không thấy bot vẫn tính tổng, không gán khoảng cách cho địch sau tường.
- Kèo chưa có "bot chỉ nhắm đầu" và chưa ép cự ly. Kèo S7 khóa súng, vị trí do AI và bản đồ quyết định.
- So sánh sens là số liệu quan sát, không thay được đối chứng ABBA của Lab.

---

# AimForge · Duel Elite · 24/12/2026

Nhánh `aimforge-duel-elite-ai` dựa trên `aimforge-mvp1-sound-combat` tại `64527647bc0e8a1c2f191067324ec94e405e6c7d` (PR #11). Chưa merge. Gói Elite Patch chỉ dành cho bản MVP 1 này. Nếu đang ở main #10, dùng Win64 đầy đủ trong thư mục mới. Giữ riêng profile.cfg, maps/ và music/. Giao thức LAN 13 giữ nguyên. Các phần MVP 1 trở xuống là lịch sử của từng bản.

## Thử nhanh

Cài đặt → Duel → Ác mộng, 1 bot, bật sát thương, tắt tăng dần. Bài tập → Bot ms 200. Dùng cùng sân, ARC và chế độ 360° trong 8 hiệp. Ghi số hiệp, tổng HP nhận và thời gian bị bắn lần đầu. Thử lộ lưng, nạp đạn, nhảy đáp đứng và đáp ngồi. Đổi hướng trong im lặng sau tường. Bắn sượt cạnh vai sát thùng, nhìn mép đối diện. So SG8 ở 6 m với súng trường ở 12–20 m.

## Nguyên nhân và thay đổi

- `duel.gd` · `adjusted_ms`, `reaction_ms`, `engage`, `sample_aim`, `moving_fire`, `observe`, `tick`, `animate`. Bản cũ đợi nâng súng rồi mới đếm phản xạ ở AIM. Lv 5 chọn chân bất cứ khi nào tìm được chân hợp lệ, phát đầu cũng chịu nhiễu của cả loạt. Nay Lv 3–5 vừa nâng súng vừa đếm khi có đường bắn. Tách sai số loạt khỏi phát đầu. Lv 5 ưu tiên ngực trên, thử nhắm đầu 35% số loạt ngoài SG8 nếu thấy đầu. Đổi hướng ngang giữ nhịp ngắm. Mất tầm nhìn hủy khóa. `clear_fire`, kiểm tra đồng đội, tốc độ súng, đạn và tia vật lý vẫn bắt buộc.
- `duel.gd` · `tactics`, `switch_for`, `follow` và `fieldcraft.gd` · `duel_step`, `posture`. Đảo trái phải lệch nhịp, ngồi ngắn 140–220 ms khi có đường nhìn thấp. ARC giữ quanh 13 m, súng xa 17–21 m, SG8 áp sát. Tránh đổi súng giữa loạt. Hệ số thời gian đổi súng Lv 3–5 là 0,95 / 0,80 / 0,70, vẫn tôn trọng thời gian chờ phát trước.
- `fieldcraft.gd` · `threat`, `handle`, `repeek` và `combat.gd` · `strike`, `retreat`, `tick`. Trước đây threat thoát ngay khi thấy đối thủ. Nay khi bị trúng hoặc có đạn sượt, ưu tiên chỗ khuất gần trong 5,5 m, thử ló mép đối diện, thiếu chỗ thì đảo hướng. Khi đủ đà mới trượt, vẫn chờ 1,25 s giữa hai cú. Lv 4–5 ló thử, thu người rồi mới ló hết nếu còn khuất. Nếu bị thương nặng, bot có thể băng bó khi an toàn.
- `tactics.gd` · `hear` vẫn xét tầm nghe, loa, vật liệu và tường. Nghe nạp hoặc đáp đứng, nghe súng trong 10 m, thấy lưng hay vừa bắn trúng chân tạo cơ hội đẩy. Tiếng súng gần chỉ là dấu hiệu, bot không đọc thống kê trượt hoặc HP của người chơi. Chỉ dùng vị trí ước lượng khi nghe qua tường. Âm thanh đơn độc không mở khóa bắn.
- `squad.gd` · `cancel_taunt`. Gáy vốn chỉ là âm thanh hẹn giờ. Hủy lượt đang chờ khi phát hiện lại địch hoặc bị đe dọa. HOLD_SILENT đã có hạn chờ, nay thoát ngay khi có nguy hiểm. Khi dò mép vật chắn và không có ký ức mục tiêu, giới hạn chờ Lv 4 / 5 còn 0,72 / 0,48 s. Giữ nghi binh ở gần. `main.gd` cập nhật mô tả và kiểm tra HUD. `mvp_test.gd` kiểm tra mốc 250 ms ở Lv 5 với gốc 500.
- `ai_test.gd` · `check_contact`, `check_cover`, `check_spacing` kiểm tra ngắt chờ, mất tầm nhìn giữa loạt, trượt, ló mép đối diện, đổi súng, lộ lưng và nghe tiếng. `ai_bench.gd` · `prepare`, `run` dùng cùng bài đo cho hai bản.

## Số liệu trước → sau

Godot 4.8 Win64 headless, 50 nhịp/s, Bot ms gốc 200, âm lượng 0. Mốc là thời gian phản xạ cơ bản. Cột đo gồm thời gian nâng súng, làm tròn theo nhịp và các điều kiện khai hỏa. Hệ số σ nhân độ lệch chuẩn ngắm trước phạt chấn thương tay, không phải xác suất trúng. Mốc cơ hội Lv 3–5 nhân thêm 0,92 / 0,78 / 0,68, sàn 80 ms.

| Lv | Mốc ms | Lấy mẫu ms | Hệ số xoay | Hệ số σ | Đo phát đầu ms | Trúng đầu loạt /24 | HP 0,5 s | HP 1,2 s |
|---|---|---|---|---|---|---|---|---|
| 2 | 200 | 157 | 15 | 1 | 320 | 15 | 38,54 | 74,04 |
| 3 | 180 → 160 | 110 → 85 | 15 → 18 | 1 → 0,95 | 300 → 160 | 16 → 15 | 41,08 → 56,08 | 74,46 → 96,46 |
| 4 | 160 → 128 | 82 → 50 | 15 → 23 | 1 → 0,84 | 280 → 140 | 17 → 21 | 40,54 → 68,46 | 77,63 → 100 |
| 5 | 144 → 100 | 68 → 30 | 15 → 29 | 1 → 0,68 | 280 → 120 | 16 → 21 | 20,13 → 88,63 | 77,67 → 100 |

Sân trống, 24 lượt mỗi cấp, mục tiêu 100 HP chạy ngang hình sin ở 6 / 12 / 20 m, ARC lúc bắt đầu. HP là trung bình sát thương thực, tối đa 100. Trúng đầu loạt nghĩa là phát đầu trúng bất kỳ vùng nào. Lv 3 giảm một phát đầu trúng trong mẫu nhỏ.

| Lv | Đảo hướng / 24 s | Trượt / 24 s | Nhịp di chuyển / 1.200 |
|---|---|---|---|
| 2 | 0 | 0 | 811 |
| 3 | 2 → 29 | 5 → 16 | 696 → 1.200 |
| 4 | 3 → 36 | 3 → 16 | 708 → 1.200 |
| 5 | 12 → 45 | 5 → 16 | 971 → 1.200 |

Di chuyển đo riêng 8 × 3 s với bia nhiều HP, ba đường đạn sượt mỗi lượt. Đếm đảo hướng sau 32 cm ngược chiều từ cực trị X, đếm lúc bắt đầu trượt. Thử thêm 8 lượt Lv 5 từ cổng, 4 sân có vật chắn, tối đa 12 s/lượt. Bia đứng yên phát tiếng súng mỗi 1,5 s, không gây sát thương trả lại. Bot phát hiện 7 → 8 lượt, hạ bia 3 → 6 lượt, gây 342 → 600 HP (42,75 → 75 HP/lượt). Hai lượt mới thấy mục tiêu nhưng chưa bắn được trong 12 s. Không đối chiếu trực tiếp với 93 HP trong trận người chơi thật.

Chép riêng ai_bench.gd sang bản nền 6452764 để đo lại. Dùng thư mục thử riêng, kiểm tra cả stderr vì assertion trong hàm con có thể không chặn dòng OK cuối.

```powershell
.\engine\Godot.exe --headless --verbose --script res://ai_bench.gd -- --test
.\engine\Godot.exe --headless --verbose --script res://ai_test.gd -- --test
```

---

# AimForge · MVP 1 + Mở rộng chiến đấu · 24/12/2026

Nhánh `aimforge-mvp1-sound-combat` từ `main` tại `98d3a1566c69623ee89e5bcd1fe52842bfffc49c` (Duel Fix, PR #10). Bản thử cho Windows x64, Godot 4.8. Giữ Lab v2, lịch sử và schema map. Không dùng bản vá này trên nền trước PR #10. Giữ riêng profile.cfg, maps/ và music/. Các mục dưới đường phân cách là ghi chép lịch sử.

## Sáu điểm kiểm tra

| Hạng mục | Hàm và tệp chính | Cách thử |
| --- | --- | --- |
| HUD | tactics.gd LOUD, radio.gd foley / note_noise, combat.gd shell | Tắt SFX. Đứng yên, đáp ngồi → Im. Đi bộ, đi ngồi, vung dao → Khẽ. Chạy, trượt, đáp đứng, nạp, bắn, dẫm vỏ → Ồn. Mức ồn gần nhất lưu ngắn để dễ đọc. |
| Vỏ đạn | stealth.gd Casings, main.gd move_player, duel.gd follow, net_pawn.gd simulate | Bắn 6 lần cùng ô 1,5 m. So đi bộ với chạy và trượt. Mỗi nhân vật chờ 0,6 s giữa hai tiếng. Ô hết hạn 45 s sau phát cuối. Một MultiMesh vẽ tối đa 12 vỏ/ô. Hồi sinh người chơi hoặc đổi trận xóa bẫy. |
| Loa và bot | radio.gd hearing_scale, tactics.gd hear, squad.gd queue_taunt / joke_tick | So tầm nghe khi bật/tạm dừng loa 3D trong 12 m (×0,6). Trượt 3 phát liên tiếp cách nhau tối đa 1,25 s hoặc bị hạ. Một bot phát tiếng tại vị trí thật sau 0,6–1,2 s, nghỉ ít nhất 8 s. Bật Bớt láo để tắt. Dùng confirm khi thiếu taunt.wav. |
| Cổng | stealth.gd Entry, main.gd entry_pose, net_match.gd spawns / tick, net_pawn.gd entry_offset | Thử Duel, hồi sinh, sân JSON, Flick/Peek/Tracking và phòng LAN. Camera đi qua cổng trong đếm ngược, khóa súng và chuột. Ưu tiên cửa có sẵn, dựng cổng tạm theo điểm xuất phát nếu thiếu. Giữ vị trí đo của Lab v2. |
| SG8 | gear.gd pattern / pellet / equip, combat.gd volley, duel.gd trigger / discharge, net_pawn.gd shoot | Chọn 6 trong bảng súng, bắn gần, xa, sau chắn và vào chân. Kiểm tra 8 viên, 9 tia/phát, một vỏ, một lần trừ đạn. Mỗi tia thử mục tiêu gần nhất, xét chắn trước khi cộng sát thương. Dùng khung ARC có thêm cụm nòng và tay bơm, biến đổi cao độ hiệu ứng bắn/nạp sẵn có. |
| AI | duel.gd weapon_for_range / try_vault / vault_step / knife_range, fieldcraft.gd posture | So Lv 1 với Lv 3–5 khi đổi cự ly, ép góc và hết đạn gần mục tiêu. Đặt vật cản thấp và tường cao trên đường. Bot chỉ nhảy khi toàn bộ cung và điểm đáp hợp lệ. Thử khuất sau tường, tiếng chân trên cỏ và nghi binh. |

## Bảo trì và tương thích

- main.gd close_cleanly và radio.gd shutdown dừng và gỡ luồng âm thanh, nhường thời gian cho bộ trộn trước khi thoát. Kiểm tra log verbose, không bỏ qua ObjectDB. Bot ms dùng duel.gd adjusted_ms cho menu, trận và CSV. Thử mức gốc 500 ms, kết quả Lv 1–5 là 675 / 500 / 450 / 400 / 360 ms.
- radio.gd fetch / pick và youtube.gd lookup nhận URL video để tra ID. Nếu chưa khớp, chọn một tệp được phép dùng. Thư viện lưu ID với tệp để lần sau dán URL là phát. Không mở localhost hoặc phát trực tiếp từ YouTube.
- room.gd chuyển sang giao thức 13. net_match.gd và net_pawn.gd đồng bộ 43 số mỗi người, vị trí vỏ theo sự kiện bắn của chủ phòng. Không trộn với giao thức 12. Người xem vào sau chưa có lịch sử vỏ trước khi kết nối.
- Kiểm thử dùng Godot debug với --test trong thư mục tách biệt. Đọc cả stderr, lỗi assertion ở hàm con có thể không ngăn dòng OK cuối.

```powershell
godot --headless --verbose --path . -- --test
godot --headless --verbose --path . --script res://mvp_test.gd -- --test
godot --headless --verbose --path . --script res://ai_test.gd -- --test
godot --headless --verbose --path . --script res://awareness_test.gd -- --test
godot --headless --verbose --path . --script res://online_test.gd -- --test
```

Kiểm thử mục tiêu trên Windows bằng Godot 4.8 headless. Cần kiểm tra hình ảnh, tai nghe, FPS thật và LAN hai máy. Chưa kiểm chứng riêng Godot 4.4.

---

# AimForge · Sửa Duel 360° sau AI 5 cấp · 24/12/2026

Nhánh `aimforge-duel-spawn-awareness` nối tiếp `aimforge-ai-five-levels` tại `b7342ca`. Patch này dành cho bản đã cài AI 5 cấp. Thoát game, giải nén đè vào thư mục có AimForge.exe. Không đổi phím, hồ sơ hay giao thức Online.

## Cửa vào và hồi sinh

- `duel.gd` → `enter()` bỏ đổi cụm theo wave và slot. `squad.gd` → `_init()`, `gate()` chỉ chọn trong cụm đối diện, loại cửa đã có chủ và tránh lặp cửa nếu còn lựa chọn. Sân mặc định giữ điểm đứng của người chơi ở Z=2 nhìn về −Z. Bot chỉ mở cửa ở Z=−38, kể cả khi tăng quân. Bot có thể đi vòng sau khi vào sân.
- `map_data.gd` → `opposing_gates()` dùng spawn và yaw ban đầu. Chọn một biên hướng vào nửa sân của người chơi, ưu tiên hướng đối diện nhất (tích vô hướng ≥ 0,7 với hướng nhìn ra biên). Điểm vào sâu 1,5 m phải ở trước người chơi ít nhất 30% chiều sâu sân, ngưỡng kẹp trong 6–12 m. Không theo dõi camera hiện tại để đổi cửa.
- `main.gd` → `start()`, `map_library.gd` → `play()` báo lỗi trước khi mở Duel nếu không có cửa hợp lệ. Số bot tối đa bằng số cửa dùng được, không quá 5. `examples/harbor.json` và `MAP_PROMPT.md` dời hai cửa bên sang cuối sân. Bản Cảng Lam lưu riêng trước đây còn 3 cửa hợp lệ. Chọn mẫu mới để chơi 5 bot.

## Ngã khi trượt

- `combat.gd` → `strike()` đưa bot hết máu vào DOWN và gọi ngay `duel.gd` → `begin_fall()`. Hủy quán tính, trượt, nhảy, né, tư thế thấp và đường đi. Ẩn vũ khí, lưu tư thế đầu, không áp dụng cho bot thắng khi người chơi chết.
- `animate()` tách nhánh `pose_fall()` khỏi tư thế sống. `footwork()` giữ mắt cá trên sàn. `mesh_bottom()` tính đáy hộp bao thế giới của từng mesh đang hiện, chỉnh gốc để đáy cách Y=0 khoảng 4 mm và cố định sau 0,42 s. Rig dùng hitbox toán học, không có rigid body tự rơi. `combat.gd` → `ray()` đã bỏ qua DOWN. `enter()` hiện lại súng khi hồi sinh.

## Quan sát và sinh tồn

- `duel.gd` → `animate()`, `take_cover()` và `fieldcraft.gd` → `look()`, `resume()` xoay hướng nhìn thật khi dừng nghe hoặc giữ góc. Lv 3–5 kiểm tra mép ló, góc gần rồi hướng xa trong HIDE trước SWING. `observe()` kiểm tra lại tầm nhìn ở nhịp kế tiếp. `tactics.gd` → `hear()` vẫn dùng bán kính, vật liệu, giảm âm qua tường và ưu tiên tín hiệu. `sound()` chỉ nhận điểm ước lượng.
- `duel.gd` → `trigger()`, `impact()` lấy điểm dừng cả khi tắt tia lửa. `squad.gd` → `trigger()`, `check_pass()` kiểm tra đạn sượt trong 1,1 m hoặc va chạm bề mặt trong 1,4 m, giới hạn bởi vật chắn và mục tiêu đầu tiên. Chỉ truyền hướng cục bộ. Không cấp tọa độ người bắn hay quyền bắn xuyên tường.
- `combat.gd` → `strike()`, `retreat()` và `fieldcraft.gd` → `threat()`, `handle()`, `escape()` cho Lv 3–5 đổi đường ở nhịp kế tiếp nếu chưa thấy địch. Ưu tiên chỗ che gần, né ngang nếu thiếu chỗ nấp. Trượt khi đủ đà cùng hướng, nhảy ngồi nếu có thể, tôn trọng thương tật và hồi chiêu. Trong lúc rút bot quét quanh hướng nguy hiểm.
- `fieldcraft.gd` → `seen()`, `sound()`, `predicted()` dùng các lần nhìn liên tiếp hoặc hai tiếng bước gần nhau. `duel.gd` → `flank()`, `approach()`, `close_in()` dùng dự đoán tối đa 2,7 m khi còn trí nhớ và đường dự đoán thông. Giữ phân cánh và phạt trùng chỗ của squad. Không ghi dự đoán vào known, không chia sẻ tọa độ. `can_see()` và `clear_fire()` vẫn kiểm tra hướng nhìn và blocked().

## Kiểm tra nhanh

1. Chọn Duel 360°, 5 bot, hạ nhiều đợt rồi thử Cảng Lam. Cửa sau lưng luôn đóng. Thử JSON chỉ có cửa sau để xem thông báo.
2. Bật Lv 3–5, đứng yên sau vật chắn và quan sát hướng bot. Thay đạn ở gần, bắn sượt, bắn xuống nền sát chân rồi lặp lại sau tường. Bot có thể nghe súng qua tường trong bán kính cho phép, nhưng không né theo đường đạn đã bị chặn và không khóa bắn khi bị che.
3. Hạ bot giữa cú trượt. Kiểm tra chân và thân khi ngã, chờ hồi sinh và kiểm tra súng. Chạy ngang rồi khuất góc, đổi hướng trong im lặng để kiểm tra bot chỉ đón đường theo dấu cũ.

Chạy Godot debug từ thư mục game với `godot --headless --path . --script res://awareness_test.gd -- --test`. Chạy tương tự với `ai_test.gd`, `online_test.gd` và bỏ phần `--script res://…` để chạy bộ kiểm thử chính.

---

# AimForge · AI Duel năm cấp · 24/12/2026

Nhánh `aimforge-ai-five-levels` dựa trên `cf956be` của PR #6 (Lab v2, Dao và Trượt). Commit gameplay `21a6317`. Patch chép đè vào thư mục chứa AimForge.exe của bản Stealth & Melee khi đã thoát game. Giữ nguyên hồ sơ, lịch sử, map và kho nhạc. Không thay đổi giao thức Online 12.

## Cài đặt → Duel → AI đối thủ

| Cấp | Bot ms × | Dừng nghe | Cách nhận biết |
|---|---:|---:|---|
| Lv 1 · Tân binh | 1,35 | Không | Đi thẳng theo đường đi được đến vùng âm thanh, phản xạ chậm. Không đi ngồi, trượt hoặc rút dao. |
| Lv 2 · Cân bằng | 1,00 | Không | Tìm vật chắn, ló ra rồi đổi góc. Đi bộ trong phạm vi 8 m tính từ vị trí đã biết. |
| Lv 3 · Chiến thuật | 0,90 | 0,95 s | Nghe khi mất dấu, đi ngồi gần góc khuất. Có đà thì trượt qua khoảng hở hoặc vào chỗ nấp. Phản ứng nhanh với tiếng tiếp đất và chạy gần. |
| Lv 4 · Tinh nhuệ | 0,80 | 1,55 s | Ưu tiên đường đất/cỏ, nhảy ngồi qua đoạn hở khi phù hợp, đẩy khi nghe thay đạn, đi kín sau lưng và dùng dao ở gần. |
| Lv 5 · Ác mộng | 0,72 | 2,15 s | Nghi binh bằng bước chạy thật, phân công ghìm và đi vòng. Nhắm chân lộ, áp sát khi trúng, đi ngồi rút về vật chắn khi bị thương. |

Tối thiểu 80 ms. Ví dụ đặt 500 ms cho ra 675, 500, 450, 400 và 360 ms. HUD và CSV dùng thời gian sau điều chỉnh. Giữ khóa `options/Bot level` theo chỉ số 0–4. Hồ sơ cũ lưu Ác mộng ở 3 được chuyển một lần sang 4 qua cờ `AI tiers`. Mặc định vẫn là Cân bằng.

## Quy tắc quyết định

- `duel.gd` kiểm tra hướng nhìn, đầu hoặc thân lộ và đường bắn. Đã bỏ suy ra vị trí từ camera khi sinh, đi khuất hoặc bắn trượt trong chế độ miễn sát thương. Bot tuần tra nếu không còn manh mối. Đạn và dao dùng vùng trúng thật và kiểm tra vật chắn.
- `tactics.gd` chỉ nhận sự kiện trong tầm nghe. Ưu tiên ba nhịp nạp, kế đến tiếp đất đứng hoặc chạy trong 10 m, sau đó bắn, trượt, chạy xa và bước nhẹ. Tầm nghe nền cứng khi đi ngồi / đi / chạy là 0,85 / 3 / 32 m. Đất cỏ nhân 0,72 cho bước chân, vật cản nhân 0,55. Tiếng động chỉ cho vùng lệch ngẫu nhiên, không bật khóa bắn. Tiếp đất ngồi không phát sự kiện.
- `fieldcraft.gd` giữ trạng thái theo mạng sống. HOLD_SILENT dừng di chuyển và dừng tính bước, thoát sớm khi thấy mục tiêu hoặc cần điều tra tiếng động. Không rút ngắn Bot ms vì âm thanh. SOUND_FAKE cần đường trống hai phía, chạy đến khi có tiếng bước, đảo chiều đi ngồi rồi vòng từ phía đối diện. Thời gian chờ giữa hai lần thử là 5,5 s.
- `squad.gd` chỉ giao vai trò và hướng vòng. Khi có ít nhất hai bot Lv 5 đủ sức, một bot gây ồn và gây áp lực khi có đường bắn, các bot còn lại đi vòng kín. Đổi vai khi bot bị hạ hoặc rút lui. Không chia sẻ tọa độ người chơi. Lv 5 chỉ chọn chân khi bật sát thương, có tầm nhìn và chân lộ từ mắt lẫn nòng súng. Sau phát trúng chân có 2,4 s ưu tiên áp sát. Đi ngồi rút lui vẫn có tiếng rất gần.
- Lưới A* phụ chỉ dựng một lần cho đội Lv 4–5 nếu sân có nền mềm. Chi phí nền cứng 1,55 và nền mềm 1. Đường vòng quá dài có thể thua lối cứng ngắn hơn. Dùng lưới thường khi cần đẩy gấp hoặc gây ồn. Kiểm tra khoảng hở cách nhau 0,16 s, hạn chế lập lại đường theo từng tiếng bước.

## Kiểm thử Godot 4.8

```powershell
godot --headless --path . --quit-after 90 --script res://ai_test.gd -- --test
godot --headless --path . --quit-after 85 -- --test
godot --headless --path . --quit-after 90 --script res://online_test.gd -- --test
```

Đã đạt các mốc AI_5_TIERS_SOUND_LOS_KNIFE_OK, AI_REAL_FAKE_AND_REVERSE_OK, AI_ROLE_LEG_PUSH_RETREAT_OK, AI_SOFT_PATH_AND_CROUCH_JUMP_OK, AI_5_BOTS_3000_TICKS_OK, AIMFORGE_TEST_OK và ONLINE_LOOPBACK_OK. Kiểm tra cả lỗi assertion trong log. Bộ ngoại tuyến vẫn có cảnh báo ObjectDB lúc thoát.

Phép đo Linux headless trên biến thể Cảng Lam có vùng cỏ, đồ họa Thấp, 5 bot, 600 bước mỗi cấp. Một lần chạy 3.000 bước đo toàn bộ lời gọi `_process(0.02)` có trung vị 0,831 ms, p95 2,011 ms và tối đa 5,058 ms. Chưa đo FPS Windows hoặc map cỡ tối đa.

Thử tay trong Duel 360° với tai nghe và cùng Bot ms. Đứng khuất, so nhảy đứng với giữ C khi đáp. Nạp đạn gần góc, sau đó thử ngoài tầm nghe. Tại Lv 5 thử riêng 1v1 và 1v5, che chân sau thùng thấp, quan sát đổi vai khi hạ bot gây ồn. Cần chơi thực tế để tinh chỉnh thời gian nghe và mức độ khó.

---

# AimForge · Dao và Trượt trên nền 0.11 Lab v2

Ngày 24/12/2026. Nhánh `aimforge-stealth-melee`, gốc `bda9f78` từ PR #5, commit gameplay `5c47a38`. Bản thử mã nguồn. Các ghi chú 0.11 phía dưới mô tả mốc cũ. Giữ thuật toán, nút và lịch sử Lab v2.

## Cơ chế và phạm vi

- `youtube.gd` chỉ phân tích ID và tra trong kho đã nhập. `radio.gd` dùng cùng bản giải mã cho stereo và loa 3D. Đã bỏ máy chủ localhost và trình duyệt. Chưa có phát luồng YouTube. Đặt tên tệp cá nhân theo ID hoặc kết thúc bằng [ID] trước khi nhập.
- `stealth.gd` giữ hướng trượt, giới hạn kích hoạt lại, trạng thái nhảy và tra vật liệu. `map_data.gd` nhận mảng tùy chọn `"surfaces":[[-2,4,4,4,"grass"]]`. Tọa độ bắt đầu ở góc X/Z nhỏ nhất, sau đó là chiều rộng và chiều sâu. Xét từ đầu mảng. Đây là vùng âm thanh. Khi không có vùng khớp, nền hai bên ngoài 4 m tính từ trục X = 0 của chủ đề 1 và 4 dùng đất/cỏ, còn lại dùng đá.
- `tactics.gd` và âm thanh 3D dùng chung tầm nghe. Vật cản giữ lại 55%. Tiếng động chỉ cho AI vùng tìm kiếm. Loại bỏ khả năng nhìn xuyên ra sau khi ở gần. Trượt nghe được trong 22 m, tiếp đất đứng 19 m.
- `blade.gd` dựng dao, hoạt ảnh, tầm và sát thương. `combat.gd` dùng chung vùng trúng, kiểm tra chắn và trạng thái chấn thương. Mỗi đòn dao cách nhau 0,63 giây. Dao không cộng phát bắn vào độ chính xác. Bot rút dao khi thấy mục tiêu gần, có thể chém khi đủ thời gian phản ứng. Bot trượt theo hướng chạy trước khi vào tư thế thấp.
- Mỗi lần trúng chân kích hoạt cùng đường cong khuỵu cho người và bot. Độ hạ tối đa 0,86 m, độ nghiêng 0,16 rad, tốc độ ở đáy còn 9% tốc độ đã tính chấn thương. Tách phục hồi tư thế khỏi băng bó.
- Online dùng giao thức **12**. Chủ phòng xử lý lệnh dao, chuyển động, tiếp đất và sát thương. Cờ bit 4 biểu thị cầm dao, ba số cuối của bản ghi 42 số là thời gian khuỵu, trượt và chém còn lại. Phòng phiên bản cũ bị từ chối để tránh giải mã sai.

## Thử thủ công

THỬ NHANH 7 THAY ĐỔI
1. Kho nhạc • Nhập tệp của bạn có tên theo ID video, rồi dán link tương ứng.
   Bật Loa 3D, vào sân và xoay người. F7 phát hoặc tạm dừng, F8 chuyển bài.
   Shift + F7 / F8 giảm hoặc tăng 5 điểm phần trăm. Thanh Nhạc chỉnh độc lập với Hiệu ứng.
   Không có tệp khớp thì game báo tên cần thêm. Game không mở tab hay tải âm thanh từ YouTube.
2. Vật liệu • Vào Nhà kính hoặc Hẻm đá đỏ. Từ trục giữa đi ngang quá 4 m
   để so tiếng nền cứng với đất/cỏ. Nghe lại khi bot đi qua hai vùng.
3. Tiếng động • Đứng yên, đi, giữ Shift chạy rồi dừng. Đứng yên không có bước chân.
   Đi 2,10 m/s, chạy 5,05 m/s, đi ngồi 1,05 m/s khi khỏe. Tầm nghe lần lượt 3 / 32 / 0,85 m.
4. Tiếp đất • Nhảy Space bình thường, nhảy khi giữ C rồi thả C, cuối cùng nhảy đứng rồi giữ C
   tới lúc chạm đất. Chỉ lượt đầu phát tiếng tiếp đất. Thử C + WASD tiếp cận từ sau.
5. Dao trong Duel và Online • Phím 3 rút hoặc cất dao, chuột trái chém, F chém nhanh một nhát.
   Khi cầm súng, F tự trả lại súng. Trong bảng súng, số 3 vẫn chọn ARC. Có thể đổi phím ở Điều khiển.
   Tầm 1,85 m. Đầu, thân từ sau hoặc thân trong 1,25 m hạ ngay. Thân còn lại mất 55 HP.
   Tay hoặc chân mất 36 HP và chịu chấn thương. Thử lại sau tường và kiểm tra số đạn không đổi.
6. Trượt • Chạy Shift + W lấy đà rồi nhấn C. Thả W để kiểm tra quán tính và thử trước vật chắn.
   Góc nhìn hạ, nghiêng rồi hồi lại. Trượt kéo dài 0,58 giây, mỗi lần cách nhau ít nhất 1,25 giây.
7. Khuỵu chân • Bật nhận sát thương. So cú bắn chân vào bot với khi người chơi trúng chân.
   Cả hai khuỵu khoảng 1,05 giây. Sau đó vẫn có thể khập khiễng tới khi băng bó bằng H.
   Tắt nhận sát thương và thử lại để xác nhận người chơi được miễn.

Âm thanh mới trong sound/ gồm stone.wav (đá), grass.wav (đất/cỏ), land.wav (tiếp đất),
skid.wav (trượt), swing.wav (vung dao) và slash.wav (trúng dao).

## Kiểm chứng

Chạy riêng hai lệnh từ thư mục dự án với Godot 4.8 debug.

```powershell
godot --headless --path . --quit-after 85 -- --test
godot --headless --path . --quit-after 90 --script res://online_test.gd -- --test
```

Đã chạy trên Godot 4.8 stable Linux. Không thấy lỗi script hoặc assertion. Kiểm tra đủ các mốc, vì một assertion trong hàm con có thể không ngăn dòng cuối.

- Ngoại tuyến đạt `LAB_V2_ABBA_BOOTSTRAP_HISTORY_UI_OK`, `LAB_V2_UNCERTAIN_GAIN_REJECTED_OK`, `PAIRED_LAB_OK`, `STEALTH_SURFACES_LANDING_SLIDE_FOLD_MELEE_OK`, `RADIO_LOCAL_ID_3D_OK` và `AIMFORGE_TEST_OK`. Bài radio dùng WAV hiệu ứng tạm.
- ENet đạt `ONLINE_SLIDE_KNIFE_OK`, `ONLINE_MELEE_DAMAGE_OK`, `ONLINE_LOOPBACK_OK`. Khung 5 người đo được 956 byte.
- Khi thoát kiểm thử ngoại tuyến có cảnh báo ObjectDB còn tham chiếu AudioStreamPlaybackWAV. Cần kiểm tra vòng đời âm thanh trong phiên chơi dài trên Windows. Chưa đánh giá bằng tai nghe, chuột thật, độ mượt camera, cân bằng AI hay kết nối hai máy.

---

# AimForge 0.11 · Lab v2

Nhánh `aimforge-lab-v2` dựa trên `aimforge-0.11` tại `b396d65214595ee763c6133a801ad4d9478ed111`. Không thay đổi giao thức Online. Dùng bản đầy đủ hoặc chép Patch vào 0.11. Cách dùng và cách đọc điểm nằm trong `README.txt`.

## Tích hợp

- `lab.gd` giữ lớp RefCounted, HUD tiếng Việt, lịch sử, hoàn tác và bài tập thích nghi. Các tín hiệu block_started, view_changed, aim_changed, target_changed và finished được nối một lần khi khởi tạo. Không tạo vòng xử lý thứ hai.
- `main.gd` chuyển độ dịch chuột, kiểm tra trúng và thao tác bắn trong bài đo tới Lab. Tái sử dụng camera, bia cầu 3D, laser, vũ khí và chuyển cảnh. Các bài ngoại tuyến khác và Online tiếp tục đi theo luồng cũ. Kiểm thử nằm tại verify_lab và verify_blocks.
- Sáu nhóm gồm vẩy gần, vẩy vừa, xoay rộng, ngoại vi, bám mượt, bám đổi hướng. Tên micro_far là biến thể bia nhỏ trong vòng thử FOV. Không dùng bài ngoại vi khi không cần so góc nhìn. Chiến thuật và Tracking có trọng số riêng.
- Chuyên sâu dùng các cỡ mẫu của tệp được cung cấp. Nhanh và Cân bằng rút ngắn vòng tìm sens và số mẫu. Cả ba giữ hai vòng đảo thứ tự, cùng hạt giống trong từng cặp và 2.000 mẫu bootstrap. Tách bộ sinh số cho xếp lịch khỏi bộ sinh mục tiêu. Lượt tạm dừng chạy lại cùng hạt giống và bỏ phần làm dở. Lượt thiếu được ghi lại theo chỉ số gốc trước khi ghép.
- Tìm trên thang log của độ xoay mỗi count từ 0,6 đến 1,6 lần mức gốc, chặn theo giới hạn từng game. Dùng rate và inverse để hỗ trợ Minecraft Java kể cả ở 0%. Giữ thiên lệch mục tiêu −0,2 và ngưỡng thu hẹp 1,1 của bản tham khảo. Góc nhìn mới phải hơn góc gốc trên 2 điểm. Tự khóa FOV theo hồ sơ Valorant và CS2 / Apex, cho phép mở khóa. So lại từ lịch sử dùng trực tiếp hai cấu hình đã chọn.
- `calibration/sessions` giữ 80 bản ghi, bổ sung v2, weight và locked. Kết quả có điểm từng bài, độ vẩy thừa và thiếu, độ rung, thời gian phản ứng nếu đo được, khoảng 95% và lý do. Vẫn đọc được bản ghi thiếu trường v2. Áp dụng và hoàn tác dùng khóa cũ. Khóa FOV giữ giá trị hiện tại trong game, không tự suy ra FOV từ độ phân giải ngoài game.

## Kiểm thử

Chạy `godot --headless --path . --log-file labv2.log --quit-after 85 -- --test` hoặc `.\AimForge.exe --test`. Kiểm tra không có ERROR hoặc assertion, có LAB_V2_ABBA_BOOTSTRAP_HISTORY_UI_OK, LAB_V2_UNCERTAIN_GAIN_REJECTED_OK, PAIRED_LAB_OK và AIMFORGE_TEST_OK. Thử bấm các nút tiếng Việt, đi qua FOV khóa và mở, khôi phục lượt dở, thử lại cặp thiếu, lưu đọc lịch sử, kiểm tra đề xuất và trường hợp tăng điểm nhưng khoảng tin cậy chứa 0.

Đây là kiểm thử bằng dữ liệu mô phỏng. Cần thêm phiên đo bằng chuột thực để đánh giá độ ổn định. Khoảng bootstrap ghép cặp theo lượt trong từng bài không loại bỏ hoàn toàn ảnh hưởng luyện tập, mệt mỏi hay phụ thuộc giữa các đoạn bám liên tiếp.

---

# AIM FORGE 0.11 · Phòng Online

Nhánh `aimforge-0.11` xuất phát từ `main` tại `9a9aa07e9ba0baa668877643f437a0b74f06c839`, cùng cây mã nguồn với 0.10. Dùng Godot 4.8 và GDScript. Giải nén Patch vào bản 0.10 khi đã đóng game hoặc giải nén Win64 vào thư mục mới. Giữ `profile.cfg`, `maps/` và kho nhạc cá nhân ngoài Git.

## Tệp thay đổi

| Tệp | Trách nhiệm |
|---|---|
| `main.gd` | Chỉ đặt AI đối thủ tại Duel. Giữ khóa `options/Bot level`, thêm nút Online, chuyển input và vòng lặp sang trận mạng. Kiểm tra hồi quy menu. |
| `duel.gd` | Tách hoạt ảnh thân, tay, chân để tái sử dụng cho đối thủ thật. Giữ va chạm và ray chung, bù độ cao chân khi nhảy. |
| `gear.gd`, `combat.gd` | Chuyển yêu cầu đổi súng, nạp đạn cho chủ phòng. Gắn đúng ống ngắm theo dữ liệu người chơi. Dùng lại Fighter và hitbox của Duel. |
| `room.gd` | Tạo và tham gia phòng, kiểm tra ID, thử thách HMAC theo kết nối, phân vai, giới hạn chỗ, sảnh, gửi map và đóng kết nối. |
| `net_match.gd` | Chọn điểm xuất phát liên thông, chờ tải, đếm ngược, nhận điều khiển, gửi trạng thái, camera, HUD, kết thúc trận. |
| `net_pawn.gd` | Tốc độ, góc nhìn, tư thế, đạn từng băng, sát thương theo bộ phận, băng bó, hoạt ảnh và âm thanh. |
| `online_test.gd` | Kiểm thử ENet trên loopback, gồm thử giới hạn và trận nhiều người. |
| `README.txt`, `HANDOFF.md` | Hướng dẫn người chơi, giới hạn và quy trình kiểm thử. |

**AI ngoại tuyến** — Chọn **Cài đặt → Duel → AI đối thủ**. Mục Bài tập giữ thời lượng và Bot ms. Đặt lại Bài tập không đổi độ khó. `duel.gd` đọc cùng giá trị 0–3 như trước. `tactics.gd` phân vai và xử lý nhận biết, không lưu độ khó riêng, nên giữ nguyên. Phòng Online không tạo bot.

## Mở phòng và chơi

1. Cả nhóm dùng cùng bản 0.11 và cùng mạng LAN hoặc mạng ảo như Radmin VPN hay ZeroTier. Trong **Cài đặt → Bài tập**, chủ phòng chọn thời gian. Nếu muốn dùng JSON riêng, mở **Chơi → Tạo & quản lý map → Nhập JSON → Kiểm tra → Lưu bản mới**.
2. Vào **Chơi → Chơi Online / Phòng**. Chủ phòng đặt tên, ID và mật khẩu tùy chọn, chọn cổng UDP từ 1024 đến 65535 (mặc định 27711), cho phép hoặc tắt khán giả rồi bấm **Tạo phòng**. Chia sẻ riêng IPv4 của máy chủ trên mạng chung, cổng, ID và mật khẩu cho bạn bè.
3. Mỗi khách nhập tên của mình và thông tin trên. Tích **Tham gia với vai trò khán giả** nếu chỉ xem rồi bấm **Vào phòng**. 127.0.0.1 chỉ hoạt động trên cùng máy. Nếu hết thời gian chờ, kiểm tra địa chỉ của card mạng đang dùng và quyền UDP đến của Godot trên mạng riêng bên chủ phòng.
4. Chủ phòng chọn một trong 5 sân có sẵn, mẫu Cảng Lam hoặc map đã lưu. Sau mỗi lần đổi sân, khách chơi phải bấm lại **Sẵn sàng**. Chủ phòng bấm **Bắt đầu** khi có 2–5 người chơi tính cả chủ phòng. Tối đa 5 khán giả ngoài số này, không cần sẵn sàng. Khán giả có thể vào giữa trận. Người chơi mới chờ sảnh kế tiếp.
5. Đấu tự do với ARC, 100 HP, 3 ống hồi. Online luôn bật sát thương. Giữ Shift để chạy, C ngồi, Space nhảy, chuột phụ nghiêng, Ctrl + WASD đổi hướng nghiêng. Dùng con lăn đổi súng, R nạp và H băng bó theo mặc định. Người sống cuối cùng thắng, hết giờ còn nhiều người thì hòa. Sau 4 giây phòng trở lại sảnh.
6. Khi bị hạ, tự chuyển sang theo dõi người còn sống. Dùng **Q / E** chọn người trước hoặc sau, **V** chuyển giữa góc nhìn từ mắt và bay tự do. Khi bay, dùng **WASD + chuột**, **Space / C** lên xuống, **Shift** tăng tốc. Góc nhìn theo dõi có zoom, không dựng tay súng của người đang xem. **Esc** mở menu rời trận. Thời gian vẫn chạy. Chủ phòng thoát sẽ đóng phòng.

## Giao thức và giới hạn

- ENetConnection trên IPv4/UDP. Kênh 0 truyền tin cậy cho sảnh, JSON, thao tác đơn và phản hồi phát bắn. Kênh 1 truyền trạng thái theo thứ tự, tối đa khoảng 30 lần/giây. Mỗi lượt có mã riêng để loại gói cũ. Một bản cập nhật 5 người đo được 896 byte trước phần đầu mạng.
- Chủ phòng gán danh tính theo kết nối và kiểm tra điều khiển, va chạm, tốc độ, nhịp bắn, lượng đạn, đường đạn và HP. Khách không gửi tọa độ tự chọn hay lượng sát thương. Khán giả chỉ nhận dữ liệu. Người đã bị hạ không thể bắn tiếp.
- Máy khách kiểm tra JSON bằng cùng trình nạp như ngoại tuyến, giữ trong bộ nhớ, không tự ghi vào danh sách riêng. Giới hạn 2 MiB. Chọn map có vùng đi lại liên thông đủ rộng cho cả nhóm. Vật cản vật lý trong schema v1 cố định. Cửa trang trí chuyển động theo đồng hồ trận chung. Chưa có vật cản vật lý di động trong schema này.
- Chỉ dùng trong nhóm tin cậy. Mật khẩu không lưu vào hồ sơ. Phiên chơi không mã hóa, chưa có chống gian lận chuyên dụng. Không có tìm phòng toàn cầu, relay, tự xuyên NAT, di chuyển chủ phòng, khôi phục phiên hay bù trễ. ID không thay thế IP. Độ trễ cao sẽ ảnh hưởng tới di chuyển và hit. Chưa thử trên hai máy vật lý hoặc WAN.
- Trận Online độc lập với lịch sử luyện aim. Thời gian nạp map tối đa khi chờ khách là khoảng 25 giây. Không chuyển nhạc cá nhân qua mạng.

## Kiểm thử nhanh

Dùng PowerShell từ thư mục dự án, với Godot 4.8 có hỗ trợ debug. Lệnh thứ hai chạy riêng, không cần mở cổng ra ngoài. Các bản đóng gói có thể dùng `.\engine\Godot.exe` thay `godot`.

```powershell
godot --headless --path . --log-file verify.log --quit-after 75 -- --test
godot --headless --path . --log-file online.log --quit-after 90 --script res://online_test.gd -- --test
```

- Kiểm tra log có `ROOM_SETTINGS_011_OK`, `AIMFORGE_TEST_OK` cho ngoại tuyến và `ONLINE_LOOPBACK_OK` cho ENet. Kiểm tra cả lỗi và assertion. Bộ kiểm tra mạng dùng UDP 31572–31573 trên 127.0.0.1 và nhiều phiên trong một tiến trình.
- Đã thử từ chối sai mật khẩu, tắt khán giả, chặn chỗ thứ sáu của mỗi vai trò, đổi map làm mất sẵn sàng, đồng bộ tư thế và nạp đạn, bắn trúng, hồi máu, tử trận, đổi camera, trả về sảnh, trận 5 người có khán giả vào sau và ngắt kết nối. Thử thêm hai tiến trình Godot độc lập trên cùng máy với Cảng Lam, cả hai vào trận, di chuyển và trở về sảnh khi hết giờ.
- Kiểm tra thủ công tiếp trên hai máy cùng mạng. Dùng tai nghe để đối chiếu hướng tiếng bước chân và súng. Thử người bị hạ trong trận ba người, xác nhận không thể tác động trận đấu và chủ phòng có thể mở lượt tiếp.

## Thiết lập ngoại tuyến và map kế thừa

Trong **Cài đặt → Hiển thị → Đồ họa kẻ địch**, chọn **Thấp** để dùng mẫu gốc, **Vừa** để dùng Sentinel với màu giáp đơn giản, **Cao** để thêm vật liệu chi tiết cho Sentinel hoặc **Ultra** để dùng operator. Mặc định **Theo môi trường** lần lượt khớp bốn mức đồ họa chung. Ánh sáng và bóng động vẫn theo môi trường. Tùy chọn áp dụng cho hình người. Bia cầu giữ nguyên.

Riêng phần thân Sentinel có 1.864 tam giác, so với 10.812 của operator và 1.300 của bot1. Các số này chưa gồm tay, chân hoặc vũ khí. Chưa đo FPS đối chứng trên máy người chơi.

Khi **Duel → Nhận sát thương** bật, Shift hủy ngắm ngay. Di chuyển nhanh tạo lắc và độ tản thực trên tia đạn. Bot chạy hạ súng, mất lợi thế zoom, vẫn có thể bắn từ hông. Khi tắt sát thương, game giữ hỗ trợ hướng và cách ngắm cũ. Các bài đo độ nhạy và Tracking không dùng luật chạy mới.

Bot chỉ lấy vị trí chính xác khi nhìn thấy. Sau khi mất dấu, bot nhớ điểm cuối và chuyển sang tìm kiếm. Tầm nghe danh định theo mét là 3 khi đi, 0,85 khi đi ngồi, 32 khi chạy, 52 khi bắn, lần lượt 12, 10 và 13 cho ba nhịp nạp. Vật cản giảm tầm nghe còn 55%. Bot nhận một khu vực ước lượng và vẫn phải có tầm nhìn trước khi bắn. Tắt âm lượng máy không vô hiệu hóa thính giác AI. Khi bật sát thương, HUD ẩn hướng, khoảng cách, máu và băng đạn của địch khuất tầm nhìn.

Phân nhiệm luôn hoạt động. 1v1 tăng thời gian giữ góc và đổi vị trí. Khi có đồng đội, bot chia cánh, giảm ưu tiên chỗ nấp và đường kết thúc trùng nhau. `tactics.gd` nhận ID từ hai danh sách để có thể gắn bộ quản lý đội sau này. Online 0.11 dùng đấu tự do giữa người chơi thật, chưa chia đội NvN.

## Tạo và sử dụng map

1. Mở **Chơi → Tạo & quản lý map**. Nhấn **Mẫu mới** để bắt đầu từ Cảng Lam hoặc **Nhập JSON** để chọn tệp. Có thể dán thẳng JSON vào ô mã. Đưa phần prompt trong [MAP_PROMPT.md](MAP_PROMPT.md) cho AI khác để sinh bố cục.
2. Nhấn **Kiểm tra**. Sửa lỗi được báo. **Lưu bản mới** giữ phiên bản cũ và chọn bản vừa lưu. **Chọn cho Duel** tự lưu nếu cần, quay lại màn Chơi để xem trước. Nhấn **Bắt đầu**.
3. Chọn map từ danh sách bên trái để dùng lại hoặc chỉnh sửa. **Xuất JSON** ghi ra tệp. **Gỡ khỏi danh sách** giữ bản sao trên đĩa. Chọn một trong 5 sân gốc để thoát chế độ map tùy chỉnh.
4. Bản sao nằm trong `maps/`, danh sách và lựa chọn nằm trong `profile.cfg`. Sao lưu cả hai. Không đăng hồ sơ, map riêng hoặc nhạc cá nhân lên GitHub.

Schema v1 dùng cho Online và Duel 360° trên sàn phẳng với hộp thẳng trục. Map chỉ chứa dữ liệu. Kích thước sân, số cửa và số vật cản thay đổi theo JSON. Một bot mỗi cửa, tối đa 5 bot cùng lúc. Trình nạp kiểm tra ngân sách hình học, kích thước 2 MiB và lưới 400.000 ô. Vật cản nên có khoảng trống đi lại ít nhất 2,5 m. Điểm nấp là gợi ý, cần bố trí vật chắn thật. Bóng và hạt phụ thuộc thiết lập hiển thị.

