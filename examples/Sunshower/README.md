# 晴浦港 · 太阳雨中的小渔港堤岸

[一分钟运镜](#镜头) · [离屏导出](#离屏导出) · [资产和渲染](#资产和渲染)

![晴浦港全景](Overview.png)

从仓库前的鱼箱往海上看，最近的一艘是朝凪丸，蓝顶的是潮風丸，红顶的日向丸会解缆绕行。进驾驶舱可以从船尾敞开的门往里看。沿滑道一侧把视点降到水面以下，就能看到鱼群、旧轮胎和沉底的锚链。

## 启动

双击 [Sunshower.cmd](../../scripts/launch/Sunshower.cmd) 即可。需要 Windows、新版 Feather 和 RenderKit 的 FeatherWidget 子模块。启动器优先使用 `FEATHER_EXE`，其次尝试相邻 ProjectFeather 的 dist/release 和 build/release，最后查找 PATH。已包含几何和贴图，运行时不需要 Blender 或 Python。

也可以从 RenderKit.fe 仓库根目录执行以下命令。

```powershell
.\scripts\launch\Sunshower.cmd
.\scripts\launch\Sunshower.cmd d3d12
```

从仓库根目录执行 `featherpack build examples/Sunshower` 可生成带专属图标的 `dist/Sunshower.exe`，运行参数与脚本相同。详见[独立打包](../../README.md#独立项目与打包)。

默认 D3D11。启动时自动循环播放，界面隐藏。按 **H** 显示或收起 FeatherWidget 控制栏。拖动时间轴可定位，左右方向键切镜头，Home 回到开场，空格暂停或继续，Esc 退出。

按 **F** 从当前视点切换到自由观察。左键旋转，右键平移，滚轮缩放。动画继续播放，再按 F 回到当前时间的运镜。想看舱内细节可以先跳到第 7 镜再按 F。

## 镜头

| 秒 | 内容 |
| --- | --- |
| 0–6 | 底座全景，沿港口对角线推近 |
| 6–10 | 从船首望向渔协和候船室 |
| 10–14 | 系船柱上的海鸥起飞 |
| 14–18 | 乐器硬箱、透明伞和水洼 |
| 18–22 | 舢板下的猫抬头 |
| 22–26 | 风向袋、浮球和晒网 |
| 26–31 | 从船尾推进潮風丸驾驶舱 |
| 31–36 | 从卷帘门下看拍卖黑板、磅秤和碎冰 |
| 36–40 | 横移经过候船室的玻璃窗 |
| 40–45 | 从剖面下潜到海床 |
| 45–49 | 防波堤与灯塔 |
| 49–55 | 跟拍日向丸和尾流 |
| 55–60 | 彩虹、回泊和全景 |

## 资产和渲染

- [Port.fe](Port.fe) 加载分组网格和材质。[Film.fe](Film.fe) 负责时间、镜头、船只及动物。[Deck.fe](Deck.fe) 与主场景共用设备，只有打开界面时才把画面送入控件。
- [Bake.py](../../scripts/Sunshower/Bake.py) 生成 [Port.bin](assets/models/Port.bin) 和 [Port.json](assets/models/Port.json)。JSON 记录各网格的字节偏移与长度。顶点采用 RenderKit 的 72 字节布局，第二套 UV 保存表面编号和动画权重，索引为 32 位。[Plates.ps1](../../scripts/Sunshower/Plates.ps1) 绘制标牌、地图、价格表和仪表图集。晴浦港、船名和班次等均为虚构。
- [Weather.hlsl](assets/shaders/Weather.hlsl) 共享风、云和噪声函数。[Motion.hlsl](assets/shaders/Motion.hlsl) 驱动风雨和水面起伏。[Paint.hlsl](assets/shaders/Paint.hlsl) 实现分段光照、投影、潮痕和焦散。[Veil.hlsl](assets/shaders/Veil.hlsl) 绘制透明面、光柱、泡沫和雨丝。
- [Harbor.hlsl](assets/shaders/Harbor.hlsl) 读取线性场景快照和水平镜像。港湾、堤岸水洼、仓库水渍分别取世界高度 0、1.016、1.105。每个高度多绘制一次反射视图。波纹和尾流来自解析函数，船、鱼和猫使用预设路径及距离响应，不做流体、碰撞或寻路模拟。自定义顶点动画不会自动同步到内置阴影和法线深度通道，细小摆动的投影可能有偏差。

需要重建资产时，从仓库根目录运行 `python scripts/Sunshower/Bake.py` 和 `.\scripts\Sunshower\Plates.ps1`。后者使用 Windows 字体和 System.Drawing。

## 离屏导出

以下命令在仓库根目录运行，使用隐藏窗口。截图参数依次为输出前缀、后端和一个或多个秒数。`preview` 输出 1600 × 1000 原图，`capture` 缩采样到 960 × 600，`controls` 会带上控制栏。

```powershell
New-Item .work -ItemType Directory -Force | Out-Null
.\scripts\launch\Sunshower.cmd preview .work/port d3d11 1 7 21 29 34 38 44 52 57
.\scripts\launch\Sunshower.cmd controls .work/ui d3d12 7
```

导出整段影片时，RenderKit 以固定的每秒 24 帧绘制 1440 帧。可在后端参数之后追加起始帧编号（从 0 开始）和帧数，仅重绘指定片段。可用 Blender 5.3 在后台将序列编码成无声 H.264 视频。再次执行前请另选输出目录，避免覆盖同名文件。

```powershell
New-Item .work/sunshower-frames -ItemType Directory
.\scripts\launch\Sunshower.cmd sequence .work/sunshower-frames/port d3d11
& 'E:\SteamLibrary\steamapps\common\Blender\blender.exe' --background --factory-startup --disable-autoexec --python-exit-code 1 --python scripts/Sunshower/Encode.py -- .work/sunshower-frames .work/Sunshower.mp4
```
