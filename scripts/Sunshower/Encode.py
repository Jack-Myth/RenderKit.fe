"""Encode frames made by Main.fe sequence. Run under Blender in background mode."""
import bpy
from pathlib import Path
import sys

args = sys.argv[sys.argv.index("--")+1:]
folder = Path(args[0]).resolve()
output = Path(args[1]).resolve()
count = 60*24
frames = [folder / f"port{10000+i}.png" for i in range(count)]
if not all(p.is_file() for p in frames):
    raise ValueError("Expected the full set of RenderKit frames")

scene = bpy.context.scene
scene.view_settings.view_transform = 'Standard'
scene.display_settings.display_device = 'sRGB'
render = scene.render
render.resolution_x, render.resolution_y = 960,600
render.resolution_percentage = 100
render.fps = 24
render.fps_base = 1
render.use_sequencer = True
render.use_file_extension = False
render.filepath = str(output)
render.image_settings.media_type = 'VIDEO'
render.image_settings.file_format = 'FFMPEG'
render.ffmpeg.format = 'MPEG4'
render.ffmpeg.codec = 'H264'
render.ffmpeg.constant_rate_factor = 'HIGH'
render.ffmpeg.ffmpeg_preset = 'GOOD'
strip = scene.sequence_editor_create().strips.new_image("Sunshower",str(frames[0]),1,1)
for p in frames[1:]:
    strip.elements.append(p.name)
strip.frame_final_duration = count
scene.frame_start = 1
scene.frame_end = count
bpy.ops.render.render(animation=True)
print(output, output.stat().st_size)
