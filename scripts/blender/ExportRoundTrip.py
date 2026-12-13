"""Export the checked-in Koi scene without saving changes to its .blend."""
import json
from pathlib import Path

import bpy

out = Path(__file__).resolve().parents[2] / ".work" / "roundtrip"
out.mkdir(parents=True, exist_ok=True)
scene = bpy.context.scene
fish, = (o for o in scene.objects if o.type == "MESH" and o.data.shape_keys)
rig = fish.find_armature()
assert rig is not None and len(fish.data.shape_keys.key_blocks) == 3
image = next(n.image for m in fish.data.materials for n in m.node_tree.nodes if n.type == "TEX_IMAGE")
fps = scene.render.fps / scene.render.fps_base
scene.frame_start = 0
scene.frame_end = round(fps * 4)
samples = []
for frame in (0, 7, 19, 31, 48, scene.frame_end):
    scene.frame_set(frame)
    bones = []
    for i in range(4):
        name = f"Spine {i}"
        head = rig.matrix_world @ rig.pose.bones[name].head
        bones.append(dict(name=name, position=[head.x, head.z, -head.y]))
    weights = [key.value for key in list(fish.data.shape_keys.key_blocks)[1:]]
    samples.append(dict(seconds=frame / fps, bones=bones, weights=weights))

scene.frame_set(0)
for obj in scene.objects:
    obj.select_set(obj in (fish, rig))
result = bpy.ops.export_scene.gltf(
    filepath=str(out / "Koi.glb"), export_format="GLB", use_selection=True,
    export_animation_mode="SCENE", export_animations=True, export_skins=True,
    export_morph=True, export_frame_range=True, export_force_sampling=True,
)
assert "FINISHED" in result
reference = dict(width=image.size[0], height=image.size[1], samples=samples)
(out / "reference.json").write_text(json.dumps(reference, indent=2), encoding="utf-8")
print("Koi reference", fps, image.size[:], [sample["weights"] for sample in samples])
