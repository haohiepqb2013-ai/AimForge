# AimForge Classic • Co-op 41

[Tải ZIP Windows x64](https://github.com/haohiepqb2013-ai/AimForge/releases/download/coop41-test1/AimForge-Coop41-Win64.zip) · [Hướng dẫn chơi](PLAY.md) · [Kế hoạch](KE_HOACH_AIMFORGE.md)

Đây là bản thử độc lập. Hai máy cùng giải nén vào thư mục mới rồi chạy AimForge.exe. Giữ nguyên thư mục game cũ.

---

# AimForge — Bộ công cụ đồ họa độc lập

Không phải patch tự động. Không ghi vào E:\đại ka test\AimForge hoặc Git. Giữ bản gốc làm tham chiếu.

## 1. Blender 5.3 — chuẩn hóa mesh và PBR

1. Giải nén, tạo thư mục input/, đưa GLB mới vào đó.
2. Sửa weapon_example.json hoặc character_example.json: reference = GLB gốc, replacement = GLB mới, output = staging/ (không ghi đè), overwrite = false. Đường dẫn tương đối tính từ JSON.
3. Trong Blender Scripting, mở blender_prepare_assets.py, sửa CONFIG thành đường dẫn tuyệt đối tới JSON rồi Run Script trong phiên Blender mới. Hoặc PowerShell:

```powershell
& 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe' -b --factory-startup --python-exit-code 1 -P .\blender_prepare_assets.py -- --config .\weapon_example.json
```

Điều chỉnh đường dẫn blender.exe theo máy. Thành công in AF_EXPORT_OK. Script tạo scene staging riêng và GLB mới, không ghi đè đầu vào. Nếu còn file .staging.glb sau lỗi, kiểm tra rồi xóa riêng file tạm.

### Hình học và socket

1 đơn vị = 1 m. Blender Z-up, GLB/Godot Y-up. Súng gốc hướng +Y Blender, -Z Godot; không xoay thêm 90° nếu importer đã chuyển trục. alignment.scale = 1 nếu đã là mét, 0.01 nếu thật sự là cm; rotation_deg và translation_m dùng tọa độ Blender. Căn hình mới đúng reference trước. Bake transform vào mesh; giữ nguyên rig/rest pose, socket Muzzle, EjectPort, LeftHandIK, Magazine và Slide/Bolt/Trigger từ reference. Có hỗ trợ RightGrip, LeftGrip, ADS, LeftElbowPole bổ sung từ model mới. Cần căn wrist marker đúng vị trí khớp cổ tay, không phải giữa ngón tay. Nếu model mới khác kích thước quá mức, script cảnh báo; strict_dimensions=true chặn sai khác bounding box lớn hơn 5cm (súng). Không tự suy được vị trí ngắm/độ dài nòng của mesh bất kỳ.

Tách part động (slide/bolt, magazine, trigger) và đặt tên trước. Chèn khóa bindings và materials vào JSON mẫu, ví dụ:

```json
{
  "bindings": {
    "P9_Slide": "Slide",
    "P9_Mag": "Magazine",
    "P9_Trigger": "Trigger"
  },
  "materials": {
    "mat_metal": {
      "base_color": "textures/metal_color.png",
      "orm": "textures/metal_orm.png",
      "normal": "textures/metal_normal_gl.png",
      "normal_format": "OpenGL",
      "normal_strength": 1.0
    },
    "mat_rubber": {
      "base_color": [0.025, 0.025, 0.025, 1.0],
      "metallic": 0.0,
      "roughness": 0.8
    }
  }
}
```

Tên material và mesh bên trái phải khớp GLB mới. Mesh không khai báo binding gắn WeaponRoot; mesh đúng tên part động tự gắn pivot cũ. Không bỏ các trường mode, reference, replacement, output.

| Kênh | Color space | Node |
|---|---|---|
| BaseColor | sRGB | Principled Base Color |
| Metallic | Non-Color | Principled Metallic |
| Roughness | Non-Color | Principled Roughness |
| Normal | Non-Color | Normal Map tangent OpenGL +Y |
| ORM | Non-Color | R AO, G Roughness, B Metallic |

Dùng ORM hoặc metallic/roughness riêng (ảnh grayscale hoặc giá trị), không cả hai. Không dùng glossiness trực tiếp thay roughness. Script kiểm tra UV và node graph phù hợp glTF; không tự unwrap/bake shader tùy ý. Xuất normals/tangents, texture nhúng, tối đa 4 bone weights. Gợi ý vải 0 metallic, roughness .55–.85; kim loại trần 1 metallic, roughness .25–.55; sơn/polymer 0 metallic. 1K–2K phổ biến, 2K viewmodel; ưu tiên ORM và hạn chế material slot.

### Nhân vật

Giữ 17 bone operator, hierarchy và rest pose không đổi. Mesh da mới phải đã weight-paint theo rig chuẩn. Script không tự rig/retarget skeleton khác; Mixamo/Quaternius khác rig cần retarget và chuyển trọng số trước. Rigid mesh có thể cấu hình bindings, ví dụ "HelmetMesh":"Head"; vẫn cần ít nhất một mesh skin hợp lệ. Giữ node Helmet/modular limb names theo character_rig.gd hiện tại nếu muốn giữ logic hiển thị. Không ghi animation vào model mới; tactical.glb là kho animation riêng.

### Kiểm tra trước khi thay

Copy verify_asset_contract.gd vào Godot project thử riêng có project.godot; dùng Godot console executable và đường dẫn GLB tuyệt đối:

```powershell
godot --headless --script verify_asset_contract.gd -- weapon 'E:/đại ka test/AimForge/art/weapons/0.glb' '<toolkit>/staging/weapons/0.glb'
godot --headless --script verify_asset_contract.gd -- character 'E:/đại ka test/AimForge/art/characters/operator.glb' '<toolkit>/staging/characters/operator.glb'
```

Thay <toolkit> bằng đường dẫn thật, godot bằng executable. ASSET_CONTRACT_OK yêu cầu độ lệch socket <= 1mm, rotation trùng, 17 bone giữ tên/hierarchy/rest/global frame. Sau đó xem hình trực quan marker, ADS, reload, chân tay; chỉ chép model đạt yêu cầu sau khi sao lưu file gốc.

## 2. Cấu trúc Godot

```text
AimForge/
  art/
    *.afm                       # tạm giữ nguyên đường dẫn hiện tại
    characters/operator.glb     # thêm các skin đã rig
    animations/tactical.glb
    weapons/0.glb ... 5.glb
    props/
    textures/characters/
    textures/weapons/
    textures/props/
    materials/                  # .tres dùng chung
  scenes/
    characters/                 # wrapper .tscn / AnimationTree
    weapons/                    # wrapper / hiệu chỉnh theo từng ID
    lighting/
  tools/asset_pipeline/
  main.gd
  tactical_environment.gd
  weapon_mount.gd
  support_hand_ik.gd
```

main.gd: art() hiện đọc res://art/<key>.afm, không di chuyển/xóa AFM ngay. Sau khi cập nhật loader và audit path mới chuyển sang art/legacy/afm/; giữ fallback. Giữ ID GLB hiện có và tactical.glb. Lưu file .blend/raw source ngoài Godot; wrapper/inherited .tscn thay vì sửa scene import tự sinh. Giữ giấy phép của asset.

## 3. Environment Forward+

Bản trên ổ E vẫn dùng gl_compatibility. Tạo bản thử riêng, chọn Forward+ trong Editor (góc trên phải), restart và kiểm tra Vulkan. Copy tactical_environment.gd vào root. Camera3D.environment có ưu tiên hơn WorldEnvironment; hiện main.gd gán cam.environment và ultra.configure() cấu hình lại fog, nên gọi sau khi map/weather đã cấu hình:

```gdscript
const TacticalEnv = preload("res://tactical_environment.gd")
# Sau ultra.configure(), khi tạo hoặc đổi map:
TacticalEnv.apply(cam, null, TacticalEnv.Quality.HIGH, false)
# Truyền node WorldEnvironment thay null nếu có; indoor = true cho map trong nhà.
```

| Thông số | HIGH | BALANCED |
|---|---|---|
| ACES | exposure .98 trong/.90 ngoài; white 1.4 | như HIGH |
| SDFGI | cascade 4, cell .35m, energy .85, occlusion on | off |
| SSAO | radius .85, intensity 1.6, power 1.35 | on |
| SSR | 48 steps, tolerance .20 | off |
| Volumetric Fog | density .007 trong/.003 ngoài, length 42/58m, reprojection .85 | off |
| Glow | intensity .17, strength .80, HDR threshold 1.2 | on |
| Color | contrast 1.06, saturation .87 | như HIGH |

LIGHT tắt hiệu ứng đắt, script kiểm tra renderer. SDFGI cần mesh/light/material hợp lệ; GI mode Static cho kiến trúc, Dynamic/Disabled tùy đối tượng di chuyển. Dùng HDRI CC0, reflection probe nội thất, ánh sáng/bóng đổ hợp lý; shader unshaded không hưởng ánh sáng PBR. Không dùng fog tối tới mức phá khả năng nhìn. SDFGI+SSR+fog là preset thử chất lượng, không bảo đảm FPS. Benchmark BALANCED trước trên RTX 4050, 1080p, 5 người + 5 bot và PiP, bật từng hiệu ứng, đo GPU/1% low. Không thay đổi luật stealth hoặc LOS.

## 4. Weapon mounting và IK

Copy weapon_mount.gd và support_hand_ik.gd vào root (preload hiện trỏ res://support_hand_ik.gd). Đây là prototype độc lập, không cài thêm song song với character_rig.gd/weapon_rig.gd; tích hợp một rig duy nhất.

```gdscript
const Mount = preload("res://weapon_mount.gd")
var attached

func equip_visual(sk: Skeleton3D, weapon_id: int, calibrated: Transform3D):
    if is_instance_valid(attached):
        attached.unmount()
    attached = Mount.attach(sk, "res://art/weapons/%d.glb" % weapon_id,
        null, calibrated)
    if attached != null:
        attached.set_pose_state(false, false, true)
```

BoneAttachment3D tìm RightHand; RightGrip nếu có được inverse để khớp wrist, nếu không có phải đưa transform hand-to-weapon đã căn riêng từng ID (identity chỉ là placeholder). IK chạy sau animation bằng SkeletonModifier3D, giữ chiều dài hai xương tay, clamp điểm vượt tầm, không stretch. Cần chính xác 6 bone RightUpperArm/RightLowerArm/RightHand và LeftUpperArm/LeftLowerArm/LeftHand. LeftHandIK chỉ điều khiển tay hỗ trợ.

### AimForge: neo theo pose thật

duel.articulate()/combat.pose_bot() đã xử lý rifle pose, recoil, reload, hot-swap, vault; fight.gun_holder nằm dưới rifle, rotation.y=PI và scale=.9. Thay nhánh GLB gun trong character_rig.gd, không tạo model thứ hai. Dùng gun_holder làm neo để súng không đổi theo IK:

```gdscript
# c = Duel, sk = skeleton thật của visual rig
attached = Mount.attach(sk, "res://art/weapons/%d.glb" % c.fight.active_id,
    c.fight.gun_holder)
if attached != null:
    # Chỉ ẩn model legacy con, KHÔNG ẩn holder.
    for child in c.fight.gun_holder.get_children():
        if child is Node3D:
            child.visible = false
```

Gọi khi equip/đổi ID, unmount trước khi holder được tái tạo; giữ legacy nếu attach trả null. Không hide actor/holder, giữ knife/holster/death state và FX. Hệ weapon_rig.gd:pose() hiện có Bolt/Slide/Magazine/Trigger animation: chuyển phần điều khiển part động vào model mới, không spawn lần nữa. Gọi sau cập nhật pose:

```gdscript
var b = c.fight.enemy
var busy: bool = b.drop > 0.0 or b.hp <= 0 or c.blade.active()
busy = busy or c.climb_weight > 0.0 or c.fight.bot_reload > 0.0
if is_instance_valid(attached):
    attached.set_pose_state(b.left, not busy, not busy and not b.left)
    attached.sync_anchor()
```

Đây là guard mẫu, cần bổ sung chính xác trạng thái injury, active_mask, backup, liệt tay trái/phải hiện có từ combat.gd. Tắt IK tương ứng khi mất tay, đang rớt súng/đổi tay/nạp/leo/dao; không kéo tay liệt về grip. Không sửa damage, timer, hitbox, LOS hay packet. Với remote pawn, áp state Host đã xác nhận, tính IK local.

FPS giữ main.gd:pose_weapon(), camera FOV, ADS, shot_direction() (-cam.global_basis.z và sai số gốc). Muzzle/EjectPort chỉ cho visual FX; không dùng làm nguồn đường đạn hoặc thay seed pellet. Giữ rig viewmodel riêng, không thay thẳng bằng third-person skeleton; thêm LeftHandIK cho rig tay FPS khi có skeleton tay. ADS có thể căn marker bằng weapon_transform = desired_sight_transform * local_sight_transform.affine_inverse() trong cùng parent space, hiệu chỉnh từng ID; không xoay camera để khớp mesh.

## 5. Kiểm chứng và giới hạn

- Blender 5.3.1: re-export P9, SG8 và operator thật từ mẫu gốc. Godot 4.8: contract các socket đã kiểm tra lệch 0.0m, rotation trùng; đủ 17 bone, rest và hierarchy.
- PBR fixture có UV + ảnh tổng hợp: GLB chứa baseColorTexture, metallicRoughnessTexture, normalTexture, occlusionTexture.
- Godot 4.8 Forward+ headless: HIGH/LIGHT, cache mount, đổi tay, giữ neo vũ khí và IK. Sai số IK trong tầm ~0.00000009m; điểm ngoài tầm bị clamp, ví dụ khoảng 28.3 cm ở rest pose gốc — phải căn model/pose.
- API đối chiếu Godot 4.4 nhưng chưa chạy runtime 4.4. Chưa tích hợp game, chưa test trực quan hay benchmark FPS/GPU; chưa sửa lỗi súng lục và hoạt ảnh liệt tay. Chưa thử mesh mới ngoài các mẫu đã có.
- Sau khi thay model thật: test 6 ID, ADS/hipfire, shell, reload, sprint, trúng tay và rớt súng, 17 bone+animation, Legacy/GLB, shotgun seed, bot, stealth, Duel/Missions/Lab/Coach, Co-op Host/Client và PiP.

Tài liệu: [Godot 4.4 Environment](https://docs.godotengine.org/en/4.4/classes/class_environment.html), [SkeletonModifier3D](https://docs.godotengine.org/en/4.4/classes/class_skeletonmodifier3d.html), [BoneAttachment3D](https://docs.godotengine.org/en/4.4/classes/class_boneattachment3d.html), [Blender glTF](https://docs.blender.org/manual/en/latest/addons/import_export/scene_gltf2.html).

