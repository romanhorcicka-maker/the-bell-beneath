import bpy
import math
import os


WIDTH = 1280
HEIGHT = 720
FPS = 12


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.lights, bpy.data.materials):
        for datablock in list(datablocks):
            if datablock.users == 0:
                datablocks.remove(datablock)


def make_material(name, color, emission=0.0):
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*color, 1.0)
    material.use_nodes = True
    node = material.node_tree.nodes.get("Principled BSDF")
    node.inputs["Base Color"].default_value = (*color, 1.0)
    node.inputs["Roughness"].default_value = 0.82
    if emission > 0.0:
        node.inputs["Emission Color"].default_value = (*color, 1.0)
        node.inputs["Emission Strength"].default_value = emission
    return material


def make_plane(name, location, size, material):
    bpy.ops.mesh.primitive_plane_add(size=size, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(material)
    return obj


def make_cube(name, location, scale, material):
    bpy.ops.mesh.primitive_cube_add(location=location)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(material)
    return obj


def add_fog(name, location, scale, material):
    fog = make_cube(name, location, scale, material)
    fog.scale.z = 0.015
    return fog


clear_scene()

scene = bpy.context.scene
scene.frame_start = 1
scene.frame_end = 132
scene.render.fps = FPS
scene.render.resolution_x = WIDTH
scene.render.resolution_y = HEIGHT
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.film_transparent = False
scene.view_settings.look = "AgX - Medium High Contrast"

world = bpy.data.worlds.new("StormWorld")
world.color = (0.018, 0.026, 0.038)
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.018, 0.026, 0.038, 1.0)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.16

sky = make_material("Sky", (0.018, 0.026, 0.038))
deep_forest = make_material("DeepForest", (0.018, 0.033, 0.025))
middle_forest = make_material("MiddleForest", (0.030, 0.050, 0.038))
stone = make_material("Stone", (0.075, 0.080, 0.078))
road = make_material("Road", (0.115, 0.100, 0.074))
mist = make_material("Mist", (0.18, 0.22, 0.22), 0.05)
lightning = make_material("Lightning", (0.62, 0.74, 0.78), 3.0)

# Distant valley silhouette.
make_cube("ValleyFloor", (0.0, 4.4, -0.18), (5.8, 1.0, 0.12), middle_forest)

# A clear distant castle silhouette.
make_cube("CastleKeep", (1.25, 3.35, 0.96), (0.82, 0.18, 1.70), stone)
make_cube("CastleLeftTower", (0.66, 3.34, 1.18), (0.38, 0.18, 2.10), stone)
make_cube("CastleRightTower", (1.84, 3.34, 1.16), (0.38, 0.18, 2.06), stone)
make_cube("CastleGate", (1.25, 3.16, 0.10), (0.24, 0.08, 0.22), deep_forest)

make_cube("CastleLeftRoof", (0.66, 3.32, 2.20), (0.50, 0.20, 0.10), stone).rotation_euler.y = math.radians(45)
make_cube("CastleRightRoof", (1.84, 3.32, 2.18), (0.50, 0.20, 0.10), stone).rotation_euler.y = math.radians(45)

# Foreground trees and branches.
for i, x in enumerate([-3.2, -2.75, -2.15, 2.3, 2.85, 3.35]):
    make_cube("ForegroundTrunk", (x, 1.2 + (i % 2) * 0.2, 0.7), (0.12, 0.12, 1.3), deep_forest)
    make_cube("ForegroundBranch", (x, 1.0, 1.35), (0.10, 0.10, 0.75), deep_forest).rotation_euler.x = math.radians(-25.0)

# Fog banks.
for i in range(5):
    add_fog("Fog", (-2.8 + i * 1.25, 3.1 + (i % 2) * 0.08, 0.25), (1.20, 0.36, 0.10), mist)

# Camera.
bpy.ops.object.camera_add(location=(-1.2, -7.2, 2.25))
camera = bpy.context.object
camera.name = "IntroCamera"
camera.data.type = "ORTHO"
camera.data.ortho_scale = 7.6
camera.rotation_euler = (math.radians(84), 0.0, math.radians(-4))
scene.camera = camera

camera.keyframe_insert(data_path="location", frame=1)
camera.location = (-0.75, -6.65, 2.25)
camera.keyframe_insert(data_path="location", frame=48)

camera.location = (0.1, -6.20, 2.15)
camera.keyframe_insert(data_path="location", frame=84)

camera.location = (-0.1, -5.75, 2.05)
camera.keyframe_insert(data_path="location", frame=132)

# Lightning flashes.
for frame in (40, 41, 42, 84, 85, 86):
    light = bpy.data.objects.get("CastleLightning")
    if light is None:
        bpy.ops.object.light_add(type="AREA", location=(1.55, 2.5, 4.2))
        light = bpy.context.object
        light.name = "CastleLightning"
        light.data.energy = 0.0
        light.data.color = (0.60, 0.74, 0.78)
        light.data.shape = "DISK"
        light.data.size = 5.0
    light.data.energy = 1800.0 if frame % 2 else 900.0
    light.data.keyframe_insert(data_path="energy", frame=frame)

area = bpy.data.objects.get("CastleLightning")
if area is not None:
    area.data.energy = 0.0
    area.data.keyframe_insert(data_path="energy", frame=39)
    area.data.keyframe_insert(data_path="energy", frame=43)
    area.data.keyframe_insert(data_path="energy", frame=83)
    area.data.keyframe_insert(data_path="energy", frame=87)

scene.view_settings.exposure = 0.25
scene.view_settings.gamma = 1.05
scene.render.filepath = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "04_render", "frame_"))

bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(os.path.join(os.path.dirname(__file__), "intro_cutscene.blend")))
