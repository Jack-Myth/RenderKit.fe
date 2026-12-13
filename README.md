# RenderKit.fe

用 Feather 编写的 3D 场景库。包含透视与正交相机、轨道控制器、层级变换、共享网格、glTF 2.0 场景、骨骼蒙皮与形变动画、多光源与实时阴影、自定义 HLSL 材质、金属度与粗糙度 PBR、HDR 环境光照和可排序的后处理链。

[打包演示](#独立项目与打包) · [资源管理](#资源管理) · [后续开发清单与验收条件](TODO.md) · [天空、水面与镜像](#天空水面与镜像) · [程序化建模](#程序化建模) · [后处理](#后处理)

[晴浦港 · 太阳雨中的微缩渔港](examples/Sunshower/README.md) 提供 60 秒运镜、自由观察和隐藏窗口导出。直接运行 [Sunshower.cmd](scripts/launch/Sunshower.cmd)。

![Lagoon 日出、水面反射与薄膜金属](lagoon.png)

[模型查看器](#模型查看器) · [拾取与辅助线](#拾取与辅助线) · [粒子](#点线精灵与粒子) · [HLSL 热重载](#hlsl-热重载)

[车漆、玻璃和环境](#车漆玻璃和环境) · [压缩资源和异步加载](#压缩资源和异步加载)

![Valley 实例绘制](valley.png)

![Night Harbor 渲染结果](night.png)

![Koi 渲染结果](koi.png)

![Harbor 渲染结果](harbor.png)

![Studio 渲染结果](studio.png)

![Orbit 渲染结果](preview.png)

## 目录

| 路径 | 内容 |
| --- | --- |
| [src/RenderKit.fe](src/RenderKit.fe) | 库入口，仓库根目录下使用 `import rk from "./src/RenderKit";` |
| [src/core](src/core) | 场景、几何、包围体、相机、动画、导入与渲染实现 |
| [src/shaders](src/shaders) | 内置 HLSL |
| [examples](examples) | 示例、项目清单、模型和示例专用 HLSL |
| [scripts](scripts) | 运行、测试和基准入口。双击启动器在 [launch](scripts/launch)，资源工具在 [assets](scripts/assets)、[blender](scripts/blender) 和 [Sunshower](scripts/Sunshower) |
| [tests](tests) | 回归测试和测试资源 |
| [benchmarks](benchmarks) | 可重复运行的性能测试 |

## 独立项目与打包

FeatherPack 直接读取每个演示的 `project.json`。从 RenderKit.fe 根目录执行以下命令，无需通过 PowerShell 解析清单。

```powershell
$pack = (Resolve-Path ..\FeatherPack\out\featherpack.exe).Path
& $pack build examples/Sunshower
& $pack examples/Koi/project.json --console --no-icon -o .\dist\Koi-debug.exe
& $pack build examples/Viewer --icon D:\Icons\viewer.ico
```

在含有清单的目录里直接执行 `featherpack build` 也可以。JSON 中的路径相对清单目录解析，命令行路径相对调用目录解析。命令行显式传入的设置优先，未指定的设置继承清单。比如 `--add-asset "patch.png>assets/textures/Plates.png"` 只替换包内的一张贴图，`--clear-assets` 则跳过清单的整份资源列表。

[晴浦港的清单](examples/Sunshower/project.json) 直接声明输出目录、图标和资源映射。以下是 [Koi](examples/Koi/project.json) 的完整配置。

```json
{
  "name": "Koi",
  "entry": "Main.fe",
  "outputDir": "../../dist",
  "gui": true,
  "icon": "../../tools/RenderKit.ico",
  "assets": [
    "../../src/shaders>rk/shaders",
    "assets",
    "../shared/environments/Studio.hdr>shared/environments/Studio.hdr"
  ]
}
```

资源条目使用 `来源>包内路径` 写法。命令行里请给整条映射加双引号，避免终端把 `>` 当作输出重定向。路径中的 `=` 会原样保留。省略目标时使用文件名或目录名。每个演示都带上内置 HLSL，按需声明私有目录和 [共享资源](examples/shared)。.blend、生成脚本、预览图和 README 放在打包目录之外。库图标和晴浦港专属图标均为多尺寸 ICO。

默认生成 `dist/<名称>.exe`。使用与 ProjectFeather 匹配的 FeatherPack。用 `--modules` 指定模块目录，`--verbose` 查看实际依赖，`--console` 启用终端，`--output-dir` 指定输出目录。

[独立运行测试](scripts/TestExecutables.ps1) 只验证已经生成的 EXE。它将每个 EXE 单独复制到仓库外的临时目录，在同一后端隐藏窗口截图，与源码结果比较。省略 `-Name` 时需要先备好全部演示的 EXE。

```powershell
.\scripts\TestExecutables.ps1 -Name Sunshower,Koi
```

## 资源管理

```feather
var assets = app.Assets;
var data = assets.ReadBytes("models/Port.bin");
var info = assets.ReadText("models/Port.json");
var map = assets.LoadTexture("textures/Plates.png");
var paint = assets.LoadShaderMaterial("shaders/Motion.hlsl","shaders/Paint.hlsl");
```

使用内置 jxldec 的 Feather 时，`assets.LoadTexture("textures/Albedo.jxl")` 可以直接加载 JPEG XL 贴图，无需额外 DLL。加载器按文件内容识别裸码流和容器，取首帧并上传为 RGBA8。已有编码字节时可用 `render.Texture.CreateFromImage(app.Device,render.Image.Decode(bytes))`。法线、遮罩等数据贴图建议使用无损 JXL。glTF 加载器也能读取 JXL 图像，但其他 glTF 工具未必支持这类资源。

普通路径从项目的资源目录读取，`shared://environments/Studio.hdr` 可传给 `LoadHdr`，`rk://shaders/Mesh.hlsl` 指向库资源。用 `Resolve` 获得磁盘路径，可传给 glTF 加载器。用户打开的外部文件和保存位置直接传给原有文件接口。

[Run.ps1](scripts/Run.ps1) 临时设置 `RENDERKIT_ROOT` 和 `RENDERKIT_ASSETS`。自行集成时分别指向包含 src 的 RenderKit 目录和项目资源目录。未设置时分别使用工作目录和其中的 assets。共享目录位于库根目录的 examples/shared。打包运行时，资源从 FeatherPack 的 `FEATHER_BUNDLE_DIR` 下的 assets、shared、rk 读取，程序正常退出后临时文件会被清理。

## 运行

开发运行使用 `examples/<名称>/Main.fe` 和同级 `assets`，无需安装 FeatherPack。Windows 上打开 [scripts/launch](scripts/launch)，双击 `Mixer.cmd` 查看分层动作，双击 `Lagoon.cmd` 查看日出与水面，双击 `Viewer.cmd` 启动模型查看器，双击 `Eclipse.cmd` 查看粒子轨道，双击 `Materials.cmd` 对比车漆与玻璃，双击 `Valley.cmd` 查看实例山谷，双击 `Night.cmd` 查看夜港，双击 `Koi.cmd` 查看锦鲤，双击 `Harbor.cmd` 打开灯塔小岛，双击 `Studio.cmd` 启动材质展示，或双击 `Orbit.cmd` 启动 Orbit。左键拖动旋转视角，右键拖动平移，滚轮缩放，Esc 退出。启动器优先用环境变量 `FEATHER_EXE` 指向的可执行文件，其次使用相邻 ProjectFeather 的 `dist/release/feather.exe` 和 `build/release/feather.exe`，最后尝试 PATH 中的 `feather.exe`。

需要支持 `object` 字段和构造调用初始化、包含 `render.Mesh.PackVertices`、`render.GltfDocument.GetAccessor`、`GetImage`、`LoadAsync`、`render.Texture.DecodeKtx2`、`json.GetOrDefault`、`Device.SetTransform`、`window.Create` 的 `Hidden` 选项、`Device.GetCapabilities`、`Device.GetStats`、`Device.DrawInstanced` 及实例语义支持、`Shader.CreateHlsl`、`RenderTarget.ReadImage`、`RenderTarget.CreateDepth`、`Texture.CreateCube`、`RenderTarget.CreateCubeFace`、`Texture.LoadHdr` 和 `Texture.DecodeHdr` 的新版 Feather。请保持 feather.exe、modules 中的原生模块和声明来自同一次构建。以下 PowerShell 命令以 RenderKit.fe 仓库为工作目录。

```powershell
$fe = '..\..\ProjectFeather\dist\release\feather.exe'
.\scripts\launch\Lagoon.cmd capture lagoon.png d3d12
.\scripts\launch\Valley.cmd capture valley.png d3d12
.\scripts\launch\Night.cmd capture night.png d3d12
.\scripts\Run.ps1 Koi
.\scripts\launch\Koi.cmd capture koi.png d3d12
.\scripts\Run.ps1 Harbor
.\scripts\launch\Harbor.cmd capture harbor.png
.\scripts\Run.ps1 Studio
.\scripts\launch\Studio.cmd capture studio.png
.\scripts\Run.ps1 Hello
.\scripts\Run.ps1 Orbit
.\scripts\launch\Orbit.cmd capture preview.png
```

[Hello.fe](examples/Hello/Main.fe) 默认 D3D11，可运行 `.\scripts\Run.ps1 Hello d3d12`。[Orbit.fe](examples/Orbit/Main.fe) 使用 Windows D3D11，运行时编译 [星空](examples/Orbit/assets/shaders/Sky.hlsl)、[云带](examples/Orbit/assets/shaders/Gas.hlsl) 和 [星环](examples/Orbit/assets/shaders/Rings.hlsl)。截图模式会将 2400×1520 离屏画面缩小为 1200×760。

## 天空、水面与镜像

运行 [Lagoon.cmd](scripts/launch/Lagoon.cmd) 查看[完整示例](examples/Lagoon/Main.fe)。按 T 让时间流动或暂停，W 切换水波，F 切换高度雾，P 切换后处理。截图模式使用隐藏窗口和固定时间。

~~~feather
var scene = rk.Scene();
var sun = rk.DirectionalLight();
scene.Add(sun);
scene.Sky = rk.Atmosphere();
scene.Sky.SetTime(7.5,sun);
scene.Fog = rk.Fog();
scene.Fog.Mode = "height";
scene.Fog.Density = 0.02;
scene.Fog.Falloff = 0.3;
scene.Fog.Scattering = 0.04;

var water = rk.WaterMaterial();
var lake = rk.Mesh(rk.PlaneGeometry(80,80),water);
lake.Rotation = math.Vec3.Create(-math.Pi/2,0,0);
scene.Add(lake);
scene.Post.Add(rk.Bloom(0.2,1));
scene.Post.Add(rk.AutoExposure());
scene.Post.Add(rk.ToneMapping());
scene.Post.Add(rk.SMAA());
~~~

- 每帧在渲染前更新 `water.Time += app.DeltaTime;`。WaveStrength 控制波纹法线和反射扭曲，Reflectivity 控制反射强度。换成 `rk.MirrorMaterial()` 得到平滑水平镜面。波纹不改变网格轮廓。
- 反射面保持水平，网格原点应落在反射面上。渲染器对每个不同的世界 Y 高度绘制一次线性 HDR 镜像，复用场景变换、动画与阴影。相同高度共享纹理。镜像排除其他镜面、透射、BLEND 和粒子。内置镜面材质保留 t5 给反射，不能同时使用发光贴图或光学图集。
- 自定义 `ShaderMaterial` 开启 `PlanarReflection` 后可在 t1/s1 用 `s_rkPlanar` 取水平镜像，采样坐标为 `float2(1-uv.x,uv.y)`。开启 `SceneColor` 后在 t2/s2 用 `s_rkSceneColor` 取当前层绘制前的线性颜色快照，使用屏幕 UV。自定义着色器在镜像视图中需要自行执行 `if (u_rkFlags.w!=0) clip((world.y-u_rkAir[5].z)*u_rkFlags.w);`。远景天空网格可将 `Mesh.WriteGeometry` 设为 false，跳过法线深度、运动向量和遮罩通道。示例见 [晴浦港](examples/Sunshower/README.md)。
- `scene.Sky` 优先于 BackgroundMap，使用解析 Rayleigh、Mie 单次散射近似。SetTime 接受本地太阳时（小时），可同步根节点下的方向光。SunDirection 指向太阳，SunRadius 用弧度。Turbidity、Rayleigh、Mie、Intensity 分别控制浑浊度、分子散射、气溶胶散射和亮度。天空不自动替换用于 IBL 的 Environment。
- `scene.Fog` 的 Mode 支持 `linear`（Near 到 Far 平滑过渡）、`exp2`（距离平方指数雾）、`height`（从 Height 高度按 Falloff 指数衰减）。Color 是线性 RGB。Scattering 大于零时，沿视线到内置网格表面的路径做 12 次方向光阴影采样。该近似不覆盖纯背景、粒子或任意自定义着色器。设为零可省去这部分开销。

## 程序化建模

[ModelingTests.fe](tests/ModelingTests.fe) 展示各生成器的输入、边界与顶点数检查。坐标列表使用 `Array<math.Vec3>`。普通生成器沿用 16 位索引上限，每次最多生成 65536 个顶点。

| API | 用法 |
| --- | --- |
| `BezierCurve(points,segments)`、`CatmullRomCurve(points,segments)` | 返回包含两端的采样点数组。前者支持任意阶控制点，后者使用均匀参数。 |
| `TubeGeometry(path,radius,sides)` | 沿折线或曲线采样点平行传输截面，不封端。 |
| `LatheGeometry(profile,sides)` | 将 XY 轮廓绕 Y 轴旋转，X 是非负半径，Y 是高度。 |
| `ShapeGeometry(points)`、`ExtrudeGeometry(points,depth)` | 简单 XY 多边形可为凹形，不重复首点，不支持孔洞或自交。挤出沿 +Z。 |
| `HeightFieldGeometry(width,depth,columns,rows,heights)` | 高度为 Y，样本先沿 +X 排列，再沿 +Z 换行，按差分生成法线。 |
| `TextGeometry(font,text,height,depth,resolution)` | 从 render.Font 光栅化字形生成像素风立体文字。支持 UTF-8、字距和换行。resolution 默认 32，不生成平滑矢量字形。 |
| `MergeGeometry(parts,weld)` | 合并内置布局的静态网格，输出 32 位索引。传 true 时仅焊接所有顶点属性逐字节一致的顶点，保留 UV 缝与硬边。输入顶点应在同一坐标系。 |

## 模型查看器

双击 [Viewer.cmd](scripts/launch/Viewer.cmd) 查看灯塔小岛，或将本地 glTF / GLB 文件拖入窗口。点击右侧按钮可以循环切换当前选项。左键旋转，右键平移，滚轮缩放。单击网格会显示包围盒和命中的三角形编号。

![使用 FeatherWidget 的模型查看器](viewer.png)

查看器、晴浦港和相关测试依赖 [FeatherWidget](https://github.com/Jack-Myth/FeatherWidget)。子模块位于 `vendor/FeatherWidget`。首次克隆时加 `--recurse-submodules`，已有工作区在仓库根目录运行以下命令。

```powershell
git submodule update --init --recursive
.\scripts\launch\Viewer.cmd
.\scripts\launch\Viewer.cmd .\examples\Koi\assets\models\Koi.glb
.\scripts\launch\Viewer.cmd capture viewer.png d3d12
.\scripts\launch\Viewer.cmd capture rig.png d3d11 examples/Koi/assets/models/Koi.glb B
```

| 按键 | 操作 |
| --- | --- |
| O / S | 打开文件 / 切换文件中的场景 |
| C | 透视、正交、文件内置相机 |
| A / P | 下一动画或初始姿势 / 暂停或继续 |
| M | 原始材质、白模、UV 网格 |
| D | 彩色、法线、深度、运动矢量 |
| X / K / B / L | 分别切换坐标轴、相机视锥、骨骼、灯光辅助线 |
| F / R | 聚焦所选网格 / 重新框选整个模型 |

[ViewerUI.fe](examples/Viewer/ViewerUI.fe) 把同一个窗口、设备和 Canvas2D 交给 FeatherWidget 的 UiWindow 与 UiContext。每帧先由 RenderKit 将场景绘制到离屏目标，再由 ImageView 直接采样颜色纹理。摄像机控制和拾取使用控件布局后的实际边界。文件对话框、拖放与控件交互通过 UiWindow.RouteEvent 分发。场景逻辑在 [Inspector.fe](examples/Viewer/Inspector.fe)，核心库不导入 UI 模块。

## 拾取与辅助线

```feather
var picker = rk.Raycaster();
var guides = rk.Helpers(scene);
guides.Lights = false;
scene.Add(guides);
while (app.Poll(orbit)) {
    if (app.Clicked) {
        var hit = picker.Cast(scene,app.PointerRay(camera));
        guides.Selection = null;
        if (hit!=null && hit.Object is rk.Mesh) { guides.Selection = hit.Object as rk.Mesh; }
    }
    app.Render(scene,camera);
}
```

- `app.PointerX`、`PointerY` 是逻辑窗口坐标。左键松开时，若拖动未超过 3 个逻辑像素，`Clicked` 在本帧为真。`app.Events` 保存这次 Poll 收到的事件，下一次 Poll 会清空。
- 离屏画面使用 `rk.Viewport(width,height,left,top,pixelsWide,pixelsHigh)`。前四项为显示矩形，原点在左上角，后两项为实际渲染尺寸。可传给 `app.Poll(orbit,rect)` 限定拖动起点和滚轮范围。调用 `rk.ScreenRay(camera,x,y,rect)` 获取世界射线，矩形外返回 null。也可以用 `rk.Ray(origin,direction,near,far)` 构造射线。
- `Cast(root,ray)` 返回最近命中，未命中返回 null。`CastAll(root,ray)` 按距离由近到远返回所有命中，未命中返回空数组。共边上的两个三角形可分别命中。Object 是命中节点。网格的 Point、Distance、Normal 在世界空间，法线朝向射线来向。FaceIndex 是几何体索引缓冲中的三角形序号，Barycentric 为重心坐标，UV 为原始 UV0，InstanceId 为实例下标或 -1。下标从 0 开始。
- 拾取使用内置顶点布局、当前 LOD、形变和八权重蒙皮，先测包围盒，再测索引范围内的三角形。会跳过不可见或 `Pickable=false` 的子树。不会读取纹理透明度或执行自定义 HLSL 位移。点、线和精灵默认关闭拾取，设置 `batch.Pickable = true` 后参与查询。
- 命中批次时，PrimitiveIndex 是批次内下标，FaceIndex 和 InstanceId 均为 -1。点和线使用世界单位的 PointThreshold 和 LineThreshold，默认均为 0.05，Point 是射线上的最近点。精灵按相机朝向、旋转和缩放测试矩形，返回 UV。手写射线默认以自身方向为视线，可调用 `ray.Orient(forward,up)` 指定相机方向。
- `rk.Helpers(root)` 会跟踪坐标轴、灯光、导入相机和骨架。用 Axes、Lights、Cameras、Bones 独立控制，CameraRef 可指定另一台相机，Selection 可指定需要显示包围盒的网格。默认辅助线不做深度测试。

## 点、线、精灵与粒子

[Eclipse.cmd](scripts/launch/Eclipse.cmd) 使用原生点图元绘制星空，线段绘制轨道，面向相机的精灵绘制发光核心，粒子绘制尾迹。按 P 暂停，L、S、T 分别切换轨道、星空和尾迹。程序见 [Eclipse.fe](examples/Eclipse/Main.fe)。

![Eclipse 粒子与轨道示例](eclipse.png)

```feather
var sparks = rk.Primitives("sprites");
sparks.Blend = "additive";
sparks.Soft = true;
scene.Add(sparks);
sparks.Emit(math.Vec3.Zero(),math.Vec3.UnitY(),1.5,0.12,math.Vec3.Create(0.2,1,2));
sparks.Update(app.DeltaTime,math.Vec3.Create(0,-0.8,0));
```

`Primitives("points")` 用 Point(position,color,opacity) 添加单像素点，`"lines"` 用 Line(start,end,color,opacity) 添加线段，`"sprites"` 用 Sprite(position,size,color,opacity) 添加精灵。颜色为线性 RGB，Opacity 默认 1。Map 接受 sRGB 纹理。Emit 额外接收速度和寿命，按秒调用 Update 可推进位置、衰减透明度并移除到期粒子。

Blend 支持 alpha、premultiplied、additive，均不写深度。透明网格与每个图元按相机空间中心深度稳定排序，连续的同批图元合并为一次实例绘制。纯加法混合直接整批提交。相交的透明面和线段仍有中心排序的局限。

## HLSL 热重载

```feather
var grid = app.Assets.LoadFragment("shaders/UV.hlsl");
grid.Program.ReloadInterval = 0.25;
```

`WatchShader(device,vertexFile,fragmentFile)` 可同时监听两个阶段。首次加载需要有效程序。之后材质绘制时按间隔读取源码，也可主动调用 Refresh。修改后先编译当前使用的静态、蒙皮和实例化变体，全部成功后才替换程序并增加 Revision。失败时保留上一版，LastError 和控制台会给出文件、行号和编译信息。可在查看器按 M 切到 UV 网格，编辑 [UV.hlsl](examples/Viewer/assets/shaders/UV.hlsl) 验证。

同一 AssetManager 内，相同文件组合共享 ShaderProgram 和编译好的变体，每个材质保留自己的参数。可通过 `grid.Program.Refresh()`、`grid.Program.Revision` 和 `grid.Program.LastError` 检查状态。开发运行会检查两阶段源码和嵌套引用的内容，打包后不再轮询。

文件着色器支持独立一行的 `#include "Weather.hlsl"` 和 `#include <rk/Shadow.hlsl>`。前者相对当前 HLSL 文件解析，后者从库的 shaders 读取。支持嵌套引用，检测循环，使用 `#line` 恢复源文件名和行号。引用在宏处理前展开，因此条件分支中的文件也必须存在，文件名不能用宏代替。直接传给 ShaderMaterial 的源码字符串仍由后端原样编译。

## 车漆、玻璃和环境

运行 [Materials.cmd](scripts/launch/Materials.cmd)。从左到右依次为普通金属、同色清漆车漆、薄玻璃和厚玻璃。按 C 开关第二颗球的清漆，G 开关玻璃透射，R 旋转环境光。示例代码见 [Materials.fe](examples/Materials/Main.fe)。

![从左到右对比金属、清漆、薄玻璃与厚玻璃](materials.png)

```feather
var paint = rk.StandardMaterial(0.87,0.12,0.044,0.84,0.46);
paint.Clearcoat = 1;
paint.ClearcoatRoughness = 0.085;

var glass = rk.StandardMaterial(1,1,1,0,0.065);
glass.Transmission = 1;
glass.IOR = 1.52;
glass.Thickness = 1.42;
glass.AttenuationDistance = 1;
glass.AttenuationColor = math.Vec3.Create(0.055,0.51,0.68);
```

[Standard.hlsl](src/shaders/Standard.hlsl) 用第二层 GGX 高光表现清漆，按菲涅耳反射率衰减底层。透射使用线性 HDR 场景快照，按折射率计算折射方向。Thickness 和 AttenuationDistance 使用相同的场景单位，厚度每增加一个衰减距离，透射颜色就乘一次线性 AttenuationColor。距离为 0 表示不吸收。透明混合仍由 AlphaMode 控制。

- 支持 glTF 的 `KHR_materials_clearcoat`、`KHR_materials_transmission`、`KHR_materials_ior`、`KHR_materials_volume` 参数。这五种光学贴图均支持独立 UV 变换。使用任意一张时，渲染器把发光贴图和五张光学贴图打包到同一张 3×2 图集，保留全部阴影槽。每格按最大边长重采样，最高 2048²，使用重复 UV 和单级线性采样。若原地更新贴图，执行 `material.LayerRevision += 1;` 刷新图集。
- `Anisotropy` 和 `AnisotropyRotation` 调整直射光下的方向性 GGX 高光。Sheen 是线性织物光泽颜色，SheenRoughness 控制散射宽度。Iridescence、FilmIOR、FilmThickness（纳米）控制三波长薄膜近似。glTF 的这三类可选扩展只读取颜色和数值，导入时给出提示，列为必需扩展时拒绝导入。
- `rk.ToonMaterial(r,g,b)` 用 Steps 调整明暗分级，`rk.MatcapMaterial(texture)` 按视空间法线采样材质球。
- 非 BLEND 透射网格按原点视深度从远到近排序，每层前重取快照，可看到已经绘制的玻璃。相交玻璃、同一网格内部和后绘制的透明物体不做逐像素排序。采样越出屏幕时使用环境光。带形变目标的网格占用 t7，透射只采样环境。透射物体不投射实心阴影。厚度由材质给定，不自动计算背面距离。
- `scene.BackgroundMap` 与 `scene.Environment` 都接受线性 RGBA16F 经纬度全景或立方体纹理。前者决定可见背景，后者决定光照与反射。各自使用 BackgroundRotation、EnvironmentRotation（弧度）和 BackgroundIntensity、EnvironmentIntensity，默认背景仍用纯色。

### 反射探针

在 BeginFrame 和 EndFrame 之间调用 `probe.Capture(app.Graphics,scene)`，一次渲染六面。按需更新可避免每帧重复捕获。采集时请隐藏被反射物体，移除对当前探针的环境和背景引用。捕获会暂时使用线性输出，结束后恢复原来的后处理链。

```feather
var probe = rk.ReflectionProbe(app.Device,256);
probe.Position = math.Vec3.Create(0,1,0);
app.Device.BeginFrame();
try {
    probe.Capture(app.Graphics,scene);
    scene.Environment = probe.Texture;
    app.Graphics.Render(scene,camera);
} finally { app.Device.EndFrame(); }
```

也可以将 `probe.Texture` 赋给 `scene.BackgroundMap` 作为天空盒。探针按场景使用，不自动混合多个探针。解除所有引用后调用 `probe.Dispose()`。

### 纹理坐标与颜色

`material.SetUV(slot,uv=0,x=0,y=0,angle=0,sx=1,sy=1)` 与 glTF 的 `KHR_texture_transform` 使用相同顺序。先按两轴缩放，再绕 UV 原点旋转（弧度），最后平移。扩展中指定的 texCoord 优先于纹理引用中的 texCoord。可选 UV0 和 UV1。比如 `paint.SetUV(2,1,0.25,0,math.Pi/2,2,1)` 只改变法线贴图。底色变换同步用于镂空、阴影和几何预处理。

| slot | 贴图 | 采样约定 |
| --- | --- | --- |
| 0 | Map | RGB 从 sRGB 转到线性，Alpha 保持线性 |
| 1 | OrmMap | 线性数据，G 为粗糙度，B 为金属度 |
| 2 | NormalMap | 线性切线空间法线，使用第二套 UV 或旋转时按变换后的 UV 重建切线 |
| 3 | OcclusionMap | 线性 R，未单独绑定时从 OrmMap 取 R |
| 4 | EmissiveMap | RGB 从 sRGB 转到线性，再乘线性 Emissive |
| 5 | ClearcoatMap | 线性 R |
| 6 | ClearcoatRoughnessMap | 线性 G |
| 7 | ClearcoatNormalMap | 切线空间法线，使用 ClearcoatNormalScale |
| 8 | TransmissionMap | 线性 R |
| 9 | ThicknessMap | 线性 G |

顶点色和 glTF 材质因子按线性值处理。脚本设置的 Material.Color 使用 sRGB。内置材质和后处理的最终显示采用同一条分段 sRGB 曲线。纹理解码器保留编码值，同一图像可用于不同用途，颜色转换在 HLSL 中执行。

## Koi、蒙皮与形变

[Koi.fe](examples/Koi/Main.fe) 从同一个 [Koi.glb](examples/Koi/assets/models/Koi.glb) 模板创建两条鱼，各自播放 Swim 动画。按 A 暂停，B 切换骨骼，F 切换鱼鳍形变，S 切换投影。鱼身有四节骨骼，两片鱼鳍分别由形变目标控制。[Pond.hlsl](examples/Koi/assets/shaders/Pond.hlsl) 负责池底的水波光纹和接收阴影。[Koi.blend](examples/Koi/tools/Koi.blend) 保存了鱼的骨架、形变键、内嵌贴图和 Swim 动画，可直接在 Blender 编辑。运行 `& $fe run scripts/assets/BakeKoi.fe` 会按脚本重新生成 GLB，覆盖同名文件。

- glTF 的 joints、inverseBindMatrices、JOINTS_0 和 WEIGHTS_0 生成每个蒙皮实例的 `Mesh.Skin`。关节矩阵按 `inverse(meshWorld) * jointWorld * inverseBind` 计算，缺少逆绑定矩阵时使用单位矩阵。关节数量由 RGBA32F 骨骼纹理高度限制，每个顶点最多八个关节影响。可选的 JOINTS_1 和 WEIGHTS_1 必须成对提供。两组权重合并归一化，颜色、阴影和运动矢量使用相同的蒙皮规则。
- [Mesh.hlsl](src/shaders/Mesh.hlsl) 先按目标权重叠加局部坐标下的位置、法线和切线增量，再执行蒙皮。每个网格最多 32 个形变目标，实际数据还需能装入一张 RGBA32F 纹理。同一节点的多个 primitive 共享 Weights 数组，按下标修改即可。不同节点可对同一几何设置独立的权重，节点初值优先于网格默认值。
- 通过 `clip.Add(node,"weights",times,values)` 添加表情或鱼鳍动画。每个时刻连续存放所有目标的权重。三次样条依次存入全部入切线、全部权重、全部出切线。
- 部分 Blender 导出设置会把骨骼和形变分开。若它们对应同一段动作，用 `model.Mixer.Play(rk.CombineClips("Swim",model.Animations))` 合并互不冲突的轨道，持续时间取最长片段。多个片段写入同一节点的同一属性会报错，请分开播放或只合并选中的片段。
- `Geometry.Format` 保存实际布局。内置几何使用 Position、Normal、TexCoord0、TexCoord1、Tangent 和 Color0。含关节的网格额外提供 Indices 和 Weight。导出自定义顶点缓冲时，将同一个 `render.VertexLayout` 分别传入 `mesh.PackVertices(layout)` 和 `render.VertexBuffer.Create(device,layout,bytes)`，用 `layout.Stride` 读取步长。

## 夜港、多光源与阴影

[Night.fe](examples/Night/Main.fe) 在小岛上放置六盏灯。其中月光用三级方向光阴影，灯塔用旋转聚光灯，码头提灯用全向点光源阴影。正常模式每帧绘制 10 个阴影视图。按 D 依次查看月光级联、灯塔投影、提灯立方体各面的覆盖与遮挡，再按一次恢复。S 开关全部阴影，L 开关码头灯，A 暂停动画。

新场景没有默认直射光。灯和网格都可以加入 Group，跟随父节点变换和 Visible。Direction 是光线射出的局部方向，默认沿 −Z。世界空间中的位置和方向由节点层级决定。颜色使用线性 RGB。关闭单盏灯可将 Intensity 设为 0，隐藏整个灯具则用 Visible。

```feather
var lamp = rk.PointLight();
lamp.Position = math.Vec3.Create(1,2,1);
lamp.Color = math.Vec3.Create(1,0.4,0.12);
lamp.Intensity = 6;
lamp.Range = 5;
lamp.Shadow = rk.Shadow();
lamp.Shadow.Resolution = 256;
scene.Add(lamp);

var spot = rk.SpotLight();
spot.Position = math.Vec3.Create(0,4,1);
spot.Direction = math.Vec3.Create(0,-1,-0.25);
spot.InnerAngle = 0.18;
spot.OuterAngle = 0.42;
spot.Intensity = 50;
spot.Shadow = rk.Shadow();
scene.Add(spot);
```

| 灯光 | 光照 | 阴影开销 |
| --- | --- | --- |
| `DirectionalLight` | 平行光，照度为 lux | 1 张正交深度图，或 2 至 4 级级联 |
| `SpotLight` | 光强为 cd，内外半锥角用弧度，内角小于外角，外角最大 π/2 | 1 张透视深度图 |
| `HemisphereLight` | 沿 Direction 在天空 Color 与地面 Ground 之间按法线插值 | 无投影 |
| `RectAreaLight` | 单面矩形，Width 和 Height 用世界单位，Direction 为出光方向。4×4 面积积分近似 | 无投影 |
| `PointLight` | 光强为 cd，向所有方向发光 | 1 张深度立方体，绘制 6 个面 |

- 点光源和聚光灯按距离平方反比衰减，计算时将距离下限设为 0.01。Range 为 0 时无限延伸，正值让光在指定半径处衰减至零。阴影 Near 和 Far 默认是 0.05 和 50，Far 受正值 Range 限制。
- 为灯设置 `Shadow = rk.Shadow()` 启用投影，设为 null 关闭。Resolution 默认 1024。Bias 为归一化深度偏移，NormalBias 为世界单位偏移。Radius 可选 0 到 4，0 关闭额外滤波。Strength 从 0 到 1。
- 单级方向光用世界坐标 Center、边长 Size 和深度 Depth 定义固定区域。设置 `sun.Shadow.Cascades = 3` 后按相机视锥分段，MaxDistance 限制最远距离，Depth 留出额外投影空间。透视相机用 SplitLambda 在均匀分段与对数分段间插值，正交相机均匀分段。级联中心按纹素对齐，Blend 控制每段末尾的过渡比例，范围为 0 至 0.5。
- 单次渲染最多 16 盏有效灯，超出会报错。6 个平面深度图槽位由方向光与聚光灯共用，另有 2 个立方体槽位。`scene.ShadowBudget` 默认允许 12 个阴影视图，按场景树深度优先顺序分配。预算或槽位不足时保留光照，整盏灯跳过投影。可用 `app.Graphics.LightCount`、`ShadowPasses`、`ShadowDrawCalls` 和 `DroppedShadows` 查看有效灯数、阴影视图数、阴影绘制次数和未分配投影的灯数。
- `scene.ShadowDebug` 取从 1 开始的有效灯序号，0 恢复正常材质。内置受光材质用颜色区分级联或立方体面，暗色表示遮挡，灰色表示没有覆盖。自定义 HLSL 需自行接入。
- [KHR_lights_punctual](https://github.com/KhronosGroup/glTF/tree/main/extensions/2.0/Khronos/KHR_lights_punctual) 导入的灯作为子节点随模型移动，`model.Lights` 按遍历顺序列出实例。保留线性颜色、光度值、范围和半锥角，投影需自行开启。

## Harbor、glTF 和方向光阴影

[Harbor.fe](examples/Harbor/Main.fe) 加载 [Harbor.glb](examples/shared/models/Harbor.glb)，灯塔条纹用的是内嵌 PNG。帆船的起伏与转动来自 GLB 里的 Tide 动画。按 A 暂停或继续，S 开关投影，P 切换硬边与软边，L 让太阳绕小岛转动。运行 `& $fe run scripts/assets/BakeHarbor.fe` 可重新生成这个独立的 GLB。

```feather
// app 和 scene 的初始化见下方“第一个场景”。
var model = rk.LoadGltf(app.Device,"examples/shared/models/Harbor.glb");
scene.Add(model);
var sun = rk.DirectionalLight();
sun.Direction = math.Vec3.Create(0.8,-1,-0.55);
sun.Intensity = 3;
var shadow = rk.Shadow();
shadow.Center = math.Vec3.Create(0,1.6,0);
shadow.Size = 10;
shadow.Depth = 16;
shadow.Radius = 3;
sun.Shadow = shadow;
scene.Add(sun);
```

- `LoadGltf(device,path,sceneIndex=-1)` 返回可直接加入场景的 GltfModel。默认使用文件指定的场景，未指定时选第一个。没有场景列表时按父子关系寻找根节点。也可用 `render.GltfDocument.Parse(bytesOrText,baseDir)` 和 `rk.ImportGltf(device,document,sceneIndex)` 从内存加载。
- 导入器保留节点名称、层级、矩阵或 TRS，按 primitive 拆出子 Mesh，同一模型内复用几何、材质和纹理。修改共享材质会影响所有引用它的节点。若 `model.CameraNodes.Length > 0`，`model.Camera(i)` 会按当前世界矩阵创建相机快照，默认 i 为 0。
- 支持金属度与粗糙度、底色、法线、环境遮蔽、自发光、顶点色、双面、透明模式、`KHR_materials_unlit` 和 `KHR_materials_emissive_strength`。图像支持 GLB 的 bufferView、base64 data URI 和相对文件。外部资源以文档所在目录或 baseDir 为基准。
- 支持三角网格与稀疏 accessor。内置材质可按贴图分别选择 UV0 或 UV1。未知必需扩展、第三套 UV 或不支持的拓扑会报错。查看 `model.Warnings` 了解被忽略的可选功能。压缩网格与纹理的依赖见下文。
- 节点的 `CastShadow`、`ReceiveShadow` 开关作用于整个子树。内置材质使用 [Shadow.hlsl](src/shaders/Shadow.hlsl) 做加权 PCF。MASK 在颜色与深度阶段使用同一裁剪规则，BLEND 按网格原点从远到近混合，关闭深度写入，不投影。相交的透明面可能需要拆成多个网格。自定义片元着色器需自行处理透明度、裁剪与接收阴影。投影与内置颜色阶段共享蒙皮和形变计算。自定义顶点着色器中的额外变形不会自动写入阴影。

## 播放动画

[Mixer.cmd](scripts/launch/Mixer.cmd) 运行[机器人示例](examples/Mixer/Main.fe)。按 W 切换挥手，T 切换呼吸和歪头，R 反转行走方向，P 暂停。脚步标记点亮头顶指示灯，提取的根位移驱动地面刻度移动。

![Mixer 分层动画](mixer.png)

导入模型后，`model.Animations` 按文件顺序列出所选场景中有可播放轨道的片段。每段有 Name 和 Duration（秒）。每个模型都有独立的 Mixer。播放前先检查数组长度，在每帧绘制前调用一次 Update。

```feather
if (model.Animations.Length > 0) {
    model.Mixer.Play(model.Animations[0]);
}
while (app.Poll(orbit)) {
    model.Mixer.Update(app.DeltaTime);
    app.Render(scene,camera);
}
```

也可以直接给 Feather 创建的 Group 或 Mesh 添加轨道。下面的方块每两秒上下往返一次。在主循环里调用 `mixer.Update(app.DeltaTime)`。

```feather
var cube = rk.Mesh(rk.BoxGeometry(),rk.StandardMaterial(0.1,0.65,0.9));
scene.Add(cube);
var lift = rk.AnimationClip("Lift");
lift.Add(cube,"translation",[0,1,2],[0,0,0, 0,2,0, 0,0,0]);
var mixer = rk.AnimationMixer();
mixer.Play(lift);
```

- `clip.Add(node,path,times,values,mode="LINEAR")` 复制时间与数值。时间从非负秒数开始，严格递增。translation 和 scale 每帧三个分量，rotation 是四元数 XYZW。每段中同一节点的同一属性只能添加一次。
- LINEAR 对位置和缩放做线性插值，对旋转做最短弧球面插值。STEP 保持前一帧的值。CUBICSPLINE 为每个关键帧提供入切线、值和出切线，切线按每秒变化量填写，四元数插值后归一化。各轨道在首尾范围外保持最近的值。
- `mixer.Play(clip,loop=true,layer=0)` 立即切换动作。`mixer.CrossFade(clip,seconds,loop=true,layer=0)` 在指定秒数内切换，原动作与新动作同时推进。过渡中再次切换会从当前混合比例开始。缺失的属性逐渐恢复到下层姿态，最底层恢复到建轨时的初值。
- `mixer.Paused` 暂停全部层。`mixer.LayerAt(index)` 返回指定层，默认第 0 层。每层可独立设置 Playing、Speed 和 Weight（0 到 1）。负速度从末尾开始倒放。非循环播放结束后保留终点。用 `mixer.LayerAt().Time()` 读取当前目标片段的时间，`mixer.Seek(seconds,layer)` 定位该片段。
- 调用 `mixer.AddLayer()` 新建一层并取得编号。高层只覆盖有轨道的属性，权重为 0 时完全保留下层姿态。每帧只调用一次 `mixer.Update(delta)`。`mixer.Stop(layer)` 停掉一层并立即还原下层姿态，`mixer.Stop()` 停掉全部层。导入相机参与动画时，在 Update 后调用 `model.Camera(i)`。
- [Koi.fe](examples/Koi/Main.fe) 用第 0 层播放游动，第 1 层控制鱼鳍，第 2 层控制脊柱。按 F 或 B 时用 0.45 秒切到指定姿态，再按一次就切回空片段，让底层动作重新显现。

例如，在上面的升降动画中给方块叠加一层旋转。把这段放在 `mixer.Play(lift)` 之后。

```feather
var layer = mixer.AddLayer();
var turn = rk.AnimationClip("Turn");
turn.Add(cube,"rotation",[0,1,2],[0,0,0,1, 0,1,0,0, 0,0,0,1]);
var control = mixer.LayerAt(layer);
control.Weight = 0.6;
mixer.CrossFade(turn,0.35,true,layer);
```

### 子树、加法层、事件和根位移

- `rk.SubtreeClip(clip,root)` 保留 root 和当前子树中的轨道，第三个参数传 true 则排除这些轨道。筛选结果共享原始关键帧，保留时长和标记。重新组织层级后需重新筛选。
- `layer.Additive = true` 叠加当前采样相对建轨时初值的变化量。位置、缩放和形变权重使用差值，旋转按参考四元数的逆求出相对旋转，再按层权重从单位旋转插值。创建脚本轨道时应先摆好参考姿态。
- 建轨后使用 `clip.AddMarker(seconds,name)` 添加标记。在 Update 后读取 `layer.Events`，事件 Kind 为 marker、loop 或 end，另含 Name、Time 和 Direction（1 或 -1）。每次 Update 清空旧事件。顺放和倒放按实际经过顺序报告，跨多个循环时逐次报告。只报告淡入目标的事件。Seek 不补发事件。
- 设置 `layer.Root = node` 后，该层不再直接写入这个节点的平移。每次 Update 后，`layer.RootDelta` 给出父空间的位移，包含跨循环位移和层权重。淡入淡出对两段位移按帧内平均权重混合。旋转仍由原轨道控制，移动、朝向和物理约束由应用决定。
- 用 `model.Find("Spine 2")` 按名称深度优先查找首个节点。Add 保留局部变换，Attach 将现有世界姿态烘焙到相对 Matrix，并重置局部 TRS，适合把静态道具挂到关节上。LocalToWorld 和 WorldToLocal 变换坐标点。

## Studio 与 PBR

[Studio.fe](examples/Studio/Main.fe) 演示了三种材质、程序化摄影棚光源、环境遮蔽贴图和多分辨率辉光。示例使用 Windows D3D11。按 B 切换辉光、E 切换环境光照、R 切换中间球的粗糙度、M 切换中间球的金属度。底座接触暗部使用预设遮蔽图，地面彩光由片元着色器模拟。Studio 示例未开启实时阴影，场景反射来自环境贴图。

```feather
// 在创建 app 和 scene 后调用。程序退出时用 app.Close() 释放设备资源。
scene.Environment = render.Texture.LoadHdr(app.Device,"examples/shared/environments/Studio.hdr");
scene.EnvironmentIntensity = 1;
scene.EnvironmentRotation = 0;
scene.Post.Add(rk.Bloom(0.52,1.3));
scene.Post.Add(rk.ToneMapping(1));
var brass = rk.StandardMaterial(1,0.72,0.36,1,0.19);
scene.Add(rk.Mesh(rk.SphereGeometry(),brass));
```

- `StandardMaterial(r,g,b,metalness,roughness)` 使用 GGX 镜面分布和 Schlick Fresnel。前三个参数和 Map 采用 sRGB。Metalness 和 Roughness 通常取 0 到 1，粗糙度最低按 0.055 计算。Emission 是底色自发光倍数。
- `OrmMap` 使用线性数据，R 是环境遮蔽，G 和 B 分别乘以粗糙度和金属度。NormalMap 是切线空间法线，NormalScale 缩放 XY，着色器优先采用模型切线，缺失时根据世界位置和 UV 的屏幕导数重建。两者都可省略。
- `scene.Environment` 接受线性 RGBA16F 经纬度全景和立方体纹理。可用 `Texture.LoadHdr` 或 `Texture.DecodeHdr` 读取 Radiance RGBE（-Y +X），不支持 EXR。EnvironmentRotation 的单位为弧度。使用 BackgroundMap 独立设置背景。
- [Environment.hlsl](src/shaders/Environment.hlsl) 在 GPU 端为一张全景生成六档粗糙度反射、漫反射和 BRDF 查找表。首次渲染与更换全景会触发预处理，旋转和强度变化复用缓存。若原地修改同一张纹理，调用 `app.Graphics.InvalidateEnvironment()` 让下一帧重新处理。
- 用 `.\scripts\launch\Studio.cmd "D:\lighting\my.hdr"` 试用自己的全景。示例全景由 [BakeStudio.fe](scripts/assets/BakeStudio.fe) 生成，执行 `& $fe run scripts/assets/BakeStudio.fe` 可重新生成该文件。

## 后处理

运行 `.\scripts\launch\Valley.cmd lens` 可以查看山谷近景。按 F 在全景和近景间切换，D 轮换彩色画面、线性深度、视空间法线和运动矢量，T 切换时间抗锯齿。近景在 TAA 关闭时启用 FXAA。A 暂停水纹，S 切换投影。

![山谷近景](examples/Valley/Lens.png)

每个场景都有独立的 `scene.Post`。按添加顺序执行，返回的效果对象可在运行时修改。下面的配置适用于包含不透明网格的微缩场景。

```feather
var pipe = scene.Post;
var ao = pipe.Add(rk.SSAO(0.5,1.2));
var taa = pipe.Add(rk.TAA(0.9));
var lens = pipe.Add(rk.DepthOfField(5,85,2));
pipe.Add(rk.Bloom(0.35,1.2));
var grade = pipe.Add(rk.ColorGrade());
grade.WhiteBalance = math.Vec3.Create(1.04,1,0.95);
grade.Contrast = 1.05;
pipe.Add(rk.ToneMapping(1));
pipe.Move(1,0);
lens.Enabled = false;
pipe.Scale = 0.85;
```

- `Move(fromIndex,toIndex)` 使用从 0 开始的索引。`Remove(effect)` 移除效果。`Enabled` 控制整个处理链或单个效果。`Scale` 设置主场景和后处理的内部分辨率比例，取值大于 0 且不超过 4，目标尺寸保持不变。
- 无透射材质时，默认空链直接渲染。使用透射、加入效果、设置缩放或指定调试输出时，场景写入线性 RGBA16F。此时自定义片元着色器也应输出线性值。`Output = "color"` 在最后一步转换到 sRGB。`Output = "linear"` 保留处理后的线性值，若要保留超过 1 的亮度，请传入浮点离屏目标，且不要加入色调映射。关闭整条链会跳过可选效果，透射仍需要线性场景快照。
- `Output` 还支持 `"depth"`、`"normals"` 和 `"motion"`。调试输出跳过颜色效果。深度按相机 Near 和 Far 归一化，法线从 −1 至 1 映射至 0 至 1，运动矢量的零值映射到红绿通道的 0.5。

| 效果 | 参数与行为 |
| --- | --- |
| `rk.GTAO(radius,strength)` | 六个方向切片，每侧六个采样点搜索地平线，按余弦可见弧积分，再做双边滤波。与 SSAO 任选其一。 |
| `rk.SSR(strength,distance,thickness)` | 视空间反射光线最多步进 64 次，按几何法线和材质 Roughness 混合。仅覆盖屏幕内的可见信息，未命中时保留原有光照。 |
| `rk.MotionBlur(shutter,limit)` | 复用运动矢量，限制最大像素长度，首次渲染和历史重置后不模糊。 |
| `rk.Outline(width,color)` | 默认使用法线和深度边缘。设置 `effect.SelectedOnly = true` 后，只画 `mesh.Highlighted = true` 的可见轮廓。SSR 和选中描边共用一次遮罩绘制。 |
| `rk.AutoExposure(key,minimum,maximum,speed)` | GPU 逐级归约对数亮度，用真实时间调整增益。默认值为 0.18、0.25、4、3。放在色调映射前，每条链只启用一个。 |
| `rk.SMAA()` | 三阶段形态抗锯齿近似，检测亮度边缘，解析估算亚像素覆盖率，再做邻域混合。没有使用标准 SMAA 查找表。 |
| `rk.LensFlare(strength,threshold)` | 从 HDR 高亮产生沿画面中心分布的彩色镜头鬼影。 |
| `rk.LensDistortion(distortion,dispersion)` | 径向镜头畸变和红蓝通道色散。 |
| `rk.SSAO(radius,strength)` | Radius 用世界单位，Bias 为法线方向判定偏移。按视空间位置采样，结合深度和法线做双边滤波。 |
| `rk.FXAA()` | 亮度边缘检测和沿边采样。Strength 控制结果混合比例，常放在色调映射之后。 |
| `rk.TAA(strength)` | 8 帧抖动序列、速度重投影、深度剔除和邻域钳制。Strength 控制历史权重。 |
| `rk.DepthOfField(focus,focalLength,fStop)` | Focus 用米，FocalLength 用毫米，FStop 是光圈值。按 24 mm 成像高度估算弥散半径，NearBlur 和 FarBlur 分别限制前景和背景模糊的最大像素半径。 |
| `rk.Bloom(strength,threshold)` | 在线性空间按 Threshold 提取高光，叠加三档降采样模糊。 |
| `rk.ColorGrade()` | Exposure 是亮度倍数，WhiteBalance 是线性 RGB 增益，Contrast 围绕 0.18 调整。Lut 接受一张宽 N²、高 N 的线性二维纹理，按蓝色切片横排，每片横轴为红色，纵轴为绿色，建议使用线性过滤。Strength 控制 LUT 混合比例。 |
| `rk.ToneMapping(exposure)` | 先乘曝光倍数，再应用 ACES 近似曲线。每条链最多同时启用一个色调映射和一个 TAA。 |

[FXAA 对照图](tests/FXAA.png) 左侧为原始斜边，右侧为抗锯齿结果。执行 `& $fe run tests/PostTests.fe -- d3d11 compare` 可重新生成。

### 几何数据和时序限制

- 启用 SSAO、GTAO、SSR、描边、运动模糊、景深、TAA 或相应调试模式时，`app.Graphics.NormalDepthTexture()` 返回当前内部纹理。RGB 存视空间几何法线，A 存线性视深度，背景深度为 0。运动模式、运动模糊和 TAA 另有 `MotionTexture()`，RG 存当前 UV 减上一帧 UV，B 为上一帧预期深度，A 为有效标志。未生成时返回 null。两张纹理由渲染器持有，调用方无需释放，不要跨帧保存。
- 几何阶段使用默认顶点路径，覆盖静态网格、蒙皮、形变、实例变换和 MASK 裁剪。BLEND 不写入几何数据。自定义顶点位移、片元裁剪和法线贴图不会自动同步到这些缓冲区。可用 `GeometryDrawCalls` 查看额外绘制次数。
- 一个 Renderer 保留一个连续视图的历史。切换相机、目标、分辨率、投影或处理链，以及大幅跳转时会重置。交替渲染多个视图不会沿用前一个视图的历史。剪辑、传送或同一相机瞬间换景时可主动调用 `scene.Post.ResetHistory()`。透明叠层和快速运动边缘仍可能出现时序残影。

## 第一个场景

在仓库根目录创建 `main.fe` 后执行 `& $fe run main.fe`。在其他项目里导入时请配置[资源管理](#资源管理)。Application 的第五个参数控制是否隐藏窗口，第六个参数可覆盖开发环境的项目资源目录。

```feather
import rk from "./src/RenderKit";
import math;

def main() {
    var app = rk.Application();
    try {
        var scene = rk.Scene();
        var sun = rk.DirectionalLight();
        sun.Direction = math.Vec3.Create(0.55,-0.85,-0.65);
        scene.Add(sun);
        var camera = rk.PerspectiveCamera(45);
        camera.Position = math.Vec3.Create(2,2,5);
        var orbit = rk.OrbitControls(camera);
        scene.Add(rk.Mesh(rk.TorusGeometry(1,0.32),rk.Material(0.95,0.42,0.2)));
        while (app.Poll(orbit)) { app.Render(scene,camera); }
    } finally { app.Close(); }
}
```

## 直接传入 HLSL

在上面的示例中用 `rk.Application(1100,720,"HLSL","d3d11")` 创建设备，然后将创建圆环和循环的两行替换为以下代码。

```feather
var mat = rk.FragmentMaterial(app.Device,
    "float4 u_time; " +
    "float4 main(float4 p:SV_POSITION, float2 uv:TEXCOORD0):SV_TARGET {" +
    "    return float4(uv,0.5+0.5*sin(u_time.x),1);" +
    "}");
scene.Add(rk.Mesh(rk.SphereGeometry(),mat));
var seconds = 0;
while (app.Poll(orbit)) {
    seconds += app.DeltaTime;
    mat.SetVec4("u_time",seconds);
    app.Render(scene,camera);
}
```

- `FragmentMaterial(device, fragment)` 使用默认的 Mesh.hlsl。按顺序接收 float4 SV_POSITION、float4 TEXCOORD0（xy 为 UV0，zw 为 UV1）、float3 TEXCOORD1（世界法线）、float3 TEXCOORD2（世界坐标）、float4 COLOR0 和 float4 TEXCOORD3（切线和手性）。只用 UV0 可声明 float2 TEXCOORD0。可省略末尾不用的参数。
- `ShaderMaterial(device, vertex, fragment)` 可自定义两个阶段。两个字符串也可以用 `stdio.IO.ReadAllText` 读取。顶点属性有 POSITION、NORMAL、TANGENT、TEXCOORD0、TEXCOORD1、COLOR0。带关节时定义 RK_SKIN，第一组关节使用 BLENDINDICES 和 BLENDWEIGHT，第二组使用 TEXCOORD6 和 TEXCOORD7。自定义顶点阶段自行处理蒙皮与形变，t7/s7 与 t8/s8 分别用于形变和骨骼。编译一次后复用材质，出错时查看 `err.message`。
- `mat.SetVec4(name,x,y=0,z=0,w=0)` 按名称缓存 Uniform。矩阵和数组用 `mat.Set(uniform, values)`，其中 values 为列主序或连续分量数组。标量放在 float4 的 x 分量。
- [Shadow.hlsl](src/shaders/Shadow.hlsl) 声明灯光和阴影数据。`u_rkLights.x` 是灯数，`u_rkLightData[64]` 每盏灯占 4 个 float4。用 `shadowAt(i,world,normal,receiver,layer)` 取得阴影可见度。对直射光遍历 `samplesForLight(i)` 个采样点，用 `incident(i,j,world,normal,toLight)` 获取衰减后的辐照颜色及光源方向。半球光用 `hemisphere(i,normal)`。平面阴影用 t6、t9 至 t13，立方体用 t14、t15，比较采样器使用对应的 s 寄存器。拼接源码的示例见 [Koi.fe](examples/Koi/Main.fe)。
- `u_rkEye` 在透视模式下是相机位置和 1，正交模式下是朝向相机的方向和 0。`u_rkNormal` 是模型矩阵的逆转置。材质的 Map 绑定到 t0 和 s0，采样器名为 `s_rkMap`。
- 直接编译源码使用 Windows D3D11 或 D3D12、Shader Model 5.0 和 main 入口。每阶段一个 b0，支持 float4、列主序 float3x3、float4x4 及其数组。源码须自包含。RenderKit 全部着色器使用运行时编译的 HLSL，默认 D3D11。当前不支持 Vulkan、OpenGL 或 Metal。

## 实例绘制、裁剪和 LOD

[Valley.fe](examples/Valley/Main.fe) 将山谷里的 3,796 个方块合并成一个 InstancedMesh。地面、树、桥和水纹共用几何与材质。主相机和方向光各提交一次，HDR 后处理单独计算。按 A 暂停水纹，按 S 切换阴影。

```feather
var boxes = rk.InstancedMesh(rk.BoxGeometry(),rk.StandardMaterial(),1024);
for (var i=0; i<boxes.Count(); i+=1) {
    var p = math.Vec3.Create(i%32-15.5,0,math.Floor(i/32)-15.5);
    boxes.SetMatrixAt(i,math.Mat4.Translate(p));
    boxes.SetColorAt(i,math.Vec3.Create(0.08,0.4+i/2048,0.95));
}
scene.Add(boxes);
```

- 实例使用相对 InstancedMesh 的仿射矩阵。默认矩阵为单位矩阵，颜色为白色。SetColorAt 接受线性 RGB 和可选透明度。GetMatrixAt 可读回局部矩阵。负缩放会修正正反面，法线支持非均匀缩放。
- 每次修改矩阵只更新对应记录和包围盒树上受影响的路径。每次绘制通过 `Device.DrawInstanced`提交整批数据，每条 80 字节。当前采用整批裁剪，透明排序也以批次为单位。跨区域的大场景建议按地块分批，避免超过单帧临时缓冲区容量。
- 实例使用静态几何，不支持独立骨骼和形变。FragmentMaterial 直接复用实例顶点着色器。自定义 ShaderMaterial 需要在 `#ifdef RK_INSTANCE` 中处理实例流，TEXCOORD31 至 TEXCOORD28 依次是矩阵四列，TEXCOORD27 是 RGBA，详见 [Mesh.hlsl](src/shaders/Mesh.hlsl)。
- 场景树每次渲染只收集一次。父节点世界矩阵或局部变换改变时更新相应子树，法线矩阵按需计算。WorldVersion 标识节点世界矩阵版本。通过 `app.Graphics.WorldUpdates`、`Culled` 和 `ShadowCulled` 查看最近一帧的矩阵更新、主相机剔除数和全部阴影视图累计剔除数。
- `mesh.Geometry.Bounds()` 返回局部 Min、Max、Center、Half 和 Radius。`mesh.BoundsAt(mesh.WorldMatrix())` 返回世界包围体。形变按当前权重扩展边界，蒙皮使用各关节变换后包围盒的并集。主相机和阴影相机分别裁剪，屏幕外物体仍可投影。自定义顶点位移超出几何范围时设置 `mesh.FrustumCulled = false`。

```feather
var lod = rk.LOD();
lod.AddLevel(rk.Mesh(rk.SphereGeometry(1,48,24),material),0);
lod.AddLevel(rk.Mesh(rk.SphereGeometry(1,12,6),material),15);
scene.Add(lod);
```

用 AddLevel 按递增距离添加子节点，第一级从 0 开始。LOD 以节点的世界坐标到主相机的距离选级，所有阴影视图复用这个选择。默认 Hysteresis 为 0.1，上例在 15 处切换为低精度，回到 13.5 以内才恢复高精度。

## 压缩资源和异步加载

Meshopt 直接使用 Feather 内置解码器，支持 EXT 和 KHR 两种扩展名。Draco 索引三角形和 KTX2 使用可选的 Windows 动态库。下面的设置只影响当前 PowerShell 会话，路径请指向可信的库目录。普通模型与材质对照示例无需 Blender。

```powershell
$env:FEATHER_RENDER_CODECS = 'E:\SteamLibrary\steamapps\common\Blender\blender.shared'
.\scripts\Test.ps1
```

- Draco 使用 Blender 5.3 的 `bf_intern_draco_bridge.dll` 和 `draco.dll`。KTX2 使用 `ktx.dll`。库按需加载，缺少解码器时错误信息会指出所需文件。仓库未打包这些 DLL。
- `render.Texture.LoadKtx2(device,path)` 和 `DecodeKtx2(device,bytes)` 接受二维 Basis ETC1S、UASTC 或 RGBA8，支持单级和完整 mip 链。Basis 优先转为 BC7，否则使用 RGBA8。用 Format 和 MipCount 检查实际结果。glTF 通过 `KHR_texture_basisu` 引用。KTX2 纹理创建后不可 Update。

```feather
def Report(value: number): void { stdio.Console.PrintLine(value); }

var request = rk.LoadGltfAsync(app.Device,"examples/shared/models/Harbor.glb");
request.OnProgress.Add(Report);
while (app.Poll(controls)) {
    if (!request.Done && request.Poll(1) && !request.Cancelled) {
        scene.Add(request.Result);
    }
    app.Render(scene,camera);
}
if (!request.Done) { request.Cancel(); }
if (request.Result!=null) { request.Result.Dispose(); }
```

后台任务读取整份文档、构建 CPU 网格、读取外部图像并解码 PNG、JPEG 和 JPEG XL。每帧在设备线程调用一次 `Poll(budget)`，每个预算单位上传一个共享网格（含形变数据）或一张纹理，默认预算为 1。KTX2 转码、顶点打包与最后的节点实例化在设备线程执行，单项耗时可能超过一帧。多场景文件也会预加载整份资源。

Progress 从 0 增至 1，前半段表示后台准备，后半段表示上传与实例化。通知在 Poll 内执行。完成时 Result 为 GltfModel，失败时 Poll 抛出错误并释放已上传资源。Cancel 停止后续上传并释放部分结果，后台任务在工作项之间检查取消。底层文件读取和单次解码不会被强制中断。

## 共享 glTF 资源

重复使用同一文件时可创建设备级缓存。键由规范化绝对路径和场景编号组成。缓存驻留期间不会自动检查文件改动。重新加载前调用 Evict，结束使用时调用 Clear 释放模板引用，已创建的实例仍需分别 Dispose。

```feather
var cache = rk.GltfCache(app.Device);
var a = cache.Load("examples/Koi/assets/models/Koi.glb");
var b = cache.Load("examples/Koi/assets/models/Koi.glb");
cache.Evict("examples/Koi/assets/models/Koi.glb");
a.Dispose();
b.Dispose();
cache.Clear();
```

也可以直接使用模板。

```feather
var asset = rk.GltfAsset(app.Device,render.GltfDocument.Load("examples/Koi/assets/models/Koi.glb"));
var first = asset.Instantiate();
var second = asset.Instantiate();
asset.Dispose();
scene.Add(first);
scene.Add(second);
// 在不再使用时分别调用 first.Dispose() 和 second.Dispose()。
```

同一模板的实例共享几何、纹理和解码后的动画关键帧。请将这些数据视为只读。节点、材质参数、骨架、形变权重和 Mixer 各自独立。使用完模板即可释放，存活实例继续持有共享资源。模型 Dispose 会脱离父节点、停止动画并释放自身骨骼纹理。最后一个持有者释放时回收共享缓冲和纹理。手动替换的纹理或外部几何由调用方管理。Remove 仅改变层级，重复调用 LoadGltf 会分别加载资源。

[性能基准与本机结果](benchmarks/README.md) 包含 D3D11 和 D3D12 的帧时间分位数、绘制次数、内存统计及画面误差。运行 `.\scripts\Benchmark.ps1` 可复测。

## 场景与资源

| 接口 | 约定 |
| --- | --- |
| `Scene`、`Group`、`Mesh` | Add、Remove、Child 和 ChildCount 管理子节点。重新挂接保留局部变换。Visible 为 false 或缩放为零时跳过子树。 |
| `Position`、`Rotation`、`Scale` | 整体赋值 math.Vec3。右手系，Y 向上，欧拉角用弧度。局部矩阵按平移、欧拉旋转、Quaternion、缩放和可选 Matrix 的顺序相乘。WorldMatrix() 返回累计矩阵。 |
| `PerspectiveCamera(fov,near,far)` | 垂直视场角用度数。宽高比自动跟随窗口像素或离屏目标。 |
| `OrthographicCamera(height,near,far)` | height 为世界单位。两类相机都可设置 Position、Target、Up。轨道控制按 Y 向上处理。 |
| 几何体 | BoxGeometry、PlaneGeometry（XY）、CylinderGeometry（Y 轴）、SphereGeometry、TorusGeometry（XZ）。生成器使用 16 位索引，顶点最多 65536 个。 |
| `MeshGeometry(render.Mesh.Load(path))` | 提取静态几何，继承 16/32 位索引格式。材质由调用方提供。需要保留层级和材质时使用 LoadGltf。 |
| `Material(r,g,b)` | 0 到 1 的颜色、Map、Gloss、Emission、Unlit。场景直射光加半球补光和边缘光，近似 gamma 2.2，默认 AlphaMode 为 MASK，AlphaCutoff 为 0.5。另可选择 OPAQUE 或 BLEND。Opacity 乘以贴图和顶点的 Alpha。PBR 使用 StandardMaterial。 |
| `Renderer(device,shaders)` | 在已有 Device 的 BeginFrame / EndFrame 之间调用 Render(scene,camera,target)，可组合多个 pass 和 Canvas2D。target 默认指向窗口。DrawCalls 和 ShadowDrawCalls 分别记录最近一次主场景和阴影绘制数。 |

几何体在首次绘制时上传，多个 Mesh 可以共享同一份几何体。调用 Dispose() 释放其 GPU 缓冲，再次绘制会重新上传。Application.Close() 先关闭设备，再关闭窗口。交互式程序通常使用 Application.Render，它管理整帧并自动处理窗口缩放。

## 验证

测试、性能基准、Hello 的 smoke 和示例的 capture 模式默认创建隐藏窗口。直接运行交互示例仍会打开窗口。隐藏窗口仍使用真实 GPU 和桌面图形环境，测试期间会占用 GPU 资源。请同步更新 ProjectFeather 的 window 模块，旧版本可能忽略 Hidden 选项。

```feather
var app = rk.Application(320,240,"Offscreen","d3d11",true);
```

[Test.ps1](scripts/Test.ps1) 自动查找 `tests/*Tests.fe`。默认依次运行 D3D11、D3D12 和 noop。GPU 测试读回离屏画面，noop 只检查逻辑和资源创建。无显示环境可单独选 noop，脚本会临时设置 SDL 虚拟视频驱动。

可选项 `-Blender` 让 Blender 在后台导出 Koi.blend，并把六帧参考数据写入 .work/roundtrip。每个选定后端检查四根骨骼的世界位置、两条形变权重、动画时长、贴图采样和绘制提交。源文件不回写。

`-Images` 额外在 D3D11 与 D3D12 上分别离屏渲染 Lagoon、Materials、Koi，独立于 Backend 列表。比较两个后端，也比较 D3D11 与仓库参考图。RGB 平均绝对误差上限为 0.1 个色阶，任一通道误差超过 2 的像素占比上限为 0.1%。截图和放大 16 倍的差异图在 .work/images。也可单独运行 [TestImages.ps1](scripts/TestImages.ps1)。

```powershell
.\scripts\Test.ps1 -Blender 'E:\SteamLibrary\steamapps\common\Blender\blender.exe' -Images
.\scripts\TestImages.ps1 -Feather $fe
.\scripts\Test.ps1
.\scripts\Test.ps1 -Backend noop
.\scripts\Test.ps1 -Backend d3d11,d3d12 -Feather $fe
```

- [RenderKitTests.fe](tests/RenderKitTests.fe) 检查几何、层级、相机、模型矩阵和自定义 HLSL。
- [ScaleTests.fe](tests/ScaleTests.fe) 检查矩阵复用、主视图与投影裁剪、形变边界、LOD 滞回、实例颜色与投影、共享资源和 12 轮加载释放。
- [LightingTests.fe](tests/LightingTests.fe) 检查金属度、粗糙度、环境旋转、法线、遮蔽、曝光、Bloom 阈值和尺寸变化。
- [PostTests.fe](tests/PostTests.fe) 覆盖缩放与顺序、前后景模糊、色彩转换、LUT、SSAO 遮挡、FXAA 边缘、运动矢量、TAA 历史混合与切镜。
- [PunctualTests.fe](tests/PunctualTests.fe) 检查灯光导入、锥角、衰减、阴影预算、六面投影、级联交界和相机微移。用 Blender 5.3.1 在独立后台进程执行 `blender --background --factory-startup --python scripts/blender/ExportLights.py` 可重新生成 [Punctual.gltf](tests/Punctual.gltf)。
- [SceneTests.fe](tests/SceneTests.fe) 检查多场景选择、相机、共享网格和材质、GLB 内嵌图片、透明排序、镂空投影、遮挡物移动和软阴影边缘。
- [AnimationTests.fe](tests/AnimationTests.fe) 检查独立混合器、三种插值、倒放与循环、连续交叉淡入淡出、分层权重、手写轨道，以及两个 Direct3D 后端上的帆船位移和首尾像素。
- [InteractionTests.fe](tests/InteractionTests.fe) 验证高 DPI 和离屏射线、最近三角形与实例拾取、编译失败回退和热重载恢复。测试故意触发两次 HLSL 编译错误，控制台会显示 brokenColor 与 invalid_instance。
- [PrimitiveTests.fe](tests/PrimitiveTests.fe) 验证点和线的像素、精灵与网格排序、混合模式、粒子生命周期和辅助线开关。
- [ViewerTests.fe](tests/ViewerTests.fe) 使用 FeatherWidget 控件树验证按钮、复选框、滑块、视口缩放、侧栏隔离、模型切换和调试模式。
- [VisualTests.fe](tests/VisualTests.fe) 读回昼夜天空、雾、面光源、玻璃叠层、图集刷新、水面、SSR、曝光历史以及选中描边。
- [ModelingTests.fe](tests/ModelingTests.fe) 验证建模生成器，文字测试使用 Windows 自带的 Arial。
- [MaterialTests.fe](tests/MaterialTests.fe) 检查十套贴图变换、sRGB 转换、清漆、折射、厚度吸收、背景与环境旋转、探针捕获和天空盒方向。
- [AssetTests.fe](tests/AssetTests.fe) 对比无压缩与 Meshopt 的顶点和索引，检查异步通知、取消、错误回收。设置 `FEATHER_RENDER_CODECS` 或传入 `.\scripts\Test.ps1 -CodecDirectory <目录>` 时验证 Draco、Basis 和四级 mip 采样，未配置时检查缺少解码器的报错。压缩样本可用 Blender 后台运行 [ExportCodecs.py](scripts/blender/ExportCodecs.py) 重新生成。
- [DeformTests.fe](tests/DeformTests.fe) 验证逆绑定矩阵、关节混合、UV1、形变初值、实例隔离、片段合并、阴影位置与自定义片元材质。
