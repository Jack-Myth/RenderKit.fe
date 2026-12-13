"""Run with Blender in background factory mode to regenerate Punctual.gltf."""
from pathlib import Path
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
for index, kind in enumerate(("SUN", "SPOT", "POINT")):
    data = bpy.data.lights.new(name=kind, type=kind)
    data.color = (1.0, 0.5, 0.25)
    data.energy = 2.0
    if kind == "SPOT":
        data.spot_size = 1.2
        data.spot_blend = 0.25
    lamp = bpy.data.objects.new(kind, data)
    lamp.location = (index, -2, 3)
    bpy.context.scene.collection.objects.link(lamp)

bpy.ops.export_scene.gltf(filepath=str(Path(__file__).resolve().parents[2] / "tests" / "Punctual.gltf"),
                          export_format="GLTF_SEPARATE", export_lights=True,
                          export_import_convert_lighting_mode="SPEC")
