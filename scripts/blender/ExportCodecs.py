"""Run in Blender 5.3 with --background --factory-startup --python."""
from pathlib import Path
import bpy
import ctypes

out = Path(__file__).resolve().parents[2] / "tests"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.mesh.primitive_cube_add()
bpy.ops.export_scene.gltf(filepath=str(out / "Cube.glb"), export_format="GLB",
                          export_draco_mesh_compression_enable=True)
for name, compressed in (("Raw", False), ("Meshopt", True)):
    bpy.ops.export_scene.gltf(filepath=str(out / (name + ".glb")), export_format="GLB",
                              export_meshopt_compression_enable=compressed)

lib = ctypes.CDLL(str(Path(bpy.app.binary_path).parent / "blender.shared/bf_intern_ktx_bridge.dll"))
pixels = bytes([180, 90, 45, 255]) * 64
for mode, name in enumerate(("ETC1S", "UASTC")):
    result = lib.encodeToFile(str(out / (name + ".ktx2")).encode(), pixels, 8, 8, 4, 90, 0, mode, mode)
    assert result == 0, result

# KTX2 with four explicitly colored levels for testing subresource order.
ktx = ctypes.CDLL(str(Path(bpy.app.binary_path).parent / "blender.shared/ktx.dll"))
class Info(ctypes.Structure):
    _fields_ = [("gl", ctypes.c_uint), ("vk", ctypes.c_uint), ("dfd", ctypes.c_void_p)] + [
        (name, ctypes.c_uint) for name in ("w", "h", "depth", "dims", "levels", "layers", "faces", "array", "generate")]

info = Info(0, 43, None, 8, 8, 1, 2, 4, 1, 1, 0, 0)
texture = ctypes.c_void_p()
assert ktx.ktxTexture2_Create(ctypes.byref(info), 1, ctypes.byref(texture)) == 0
ktx.ktxTexture_GetData.restype = ctypes.c_void_p
base = ktx.ktxTexture_GetData(texture)
for level in range(4):
    offset = ctypes.c_size_t()
    assert ktx.ktxTexture2_GetImageOffset(texture, level, 0, 0, ctypes.byref(offset)) == 0
    data = bytes([200 - level * 60, 30 + level * 60, 0, 255]) * (8 >> level)**2
    ctypes.memmove(base + offset.value, data, len(data))
assert ktx.ktxTexture2_CompressBasis(texture, 200) == 0
assert ktx.ktxTexture2_WriteToNamedFile(texture, str(out / "Mips.ktx2").encode()) == 0
ktx.ktxTexture2_Destroy(texture)
