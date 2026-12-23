# CuePhys 球桌品牌贴花

用户于2026-11-16认可H桌侧布局，2026-12-06批准V2袋口Logo上下组合并要求替换App正式资源，五桌款共用。

- 从桌外看，每条长边左段 `CuePhys: 台球训练`，右段 `www.youbilliards.com`；两短边为品牌文字。
- 六袋口向外的皮革弧面为 F5 贯通版在上、`CuePhys`在下。中英文统一 ASCII 冒号和一个普通空格。
- `layout.json` 保存 H 的投影、尺寸及源模型校验值；`artwork/` 是批准字形的透明遮罩。
- 源模型坐标为米、Z 向上。输出顶点属于 `Plane_001` 局部坐标；运行时的缩放和轴转换由既有加载器负责。

## 生成

在仓库根目录运行（Blender 4.5.6 LTS 已验证）：

```sh
/Applications/Blender.app/Contents/MacOS/Blender --background --python scripts/table-branding/build_decals.py
```

可在 `--` 后加 `--output /absolute/output/path` 单独复算。脚本校验正式默认 USDZ 的 SHA256，从原三角面裁出贴合表面的字标区域，向外偏移 0.15 mm 防止共面闪烁，不修改源模型。19个投影合并为13个区域，共292个三角形；运行时合并为一个装饰条节点、六个可点选袋口节点，以及独立的短库台呢字标节点。遮罩为 1024×1024 RGBA，分行留边，启用 mipmap。JSON 和 PNG 共 248,044 字节。

2026-12-23 六个袋口共用的标志换为 F5。只重建遮罩中的图形，网格、字标、坐标与光照不变。参见[实测记录](../../tasks/table-page-adaptation/F5-20261223.md)。

2026-12-18 仅更新两条长边的官网网址。沿用圆体粗字，贴花高 34 mm，按 2151 × 213 字稿等比展宽至 343.35 mm，中心不变。其余 11 个区域逐值保持。两次独立生成的正式输出 SHA256 一致。

- `TableBrandingMask.png`: `f0a0f8f95480eca33ce8e5f791ada27626277a2dab8284937b6b9525056fef54`
- `TableBrandingMesh.json`: `7a20ebc2db7a0ea0390f3bf9e58111f57e690f41736825d13cff6e2e9ed799ba`

## App 接入与验证

`TableAppearance` 在原材质槽捕获后安装 `TableBranding`；换肤只切换字色。经典原木与象牙白蜡木的深色皮革使用浅色墨，炭黑／樱花的浅皮革使用品牌绿，胡桃使用深色墨；持久角色底色优先使用深色墨，清除后恢复桌款色。装饰条文字统一深色。移动端使用球桌同源漫反射照明，去掉会冲淡细字的镜面反光。

字标袋口索引参与既有点选识别；原袋口高亮材质与物理几何保持。`AngleTrainingScene` 在普通 2D 隐藏字标，并从临时俯视副场景排除字标节点。设置页沿用真实共用场景预览。

`CuePhysTests/TableBrandingTests` 验证五桌款、六袋口坐标对应、重复换肤、高亮清除及两种俯视路径，并产生原生 SceneKit 渲染附件。实际设置页/训练页另用 `TableStyleUITests` 验证。验收结果及限制见 `tasks/table-logo-20261205/RESULTS.md`；自动渲染不等于真机性能或用户视觉验收。

标志取自正式 `BrandLogoMark.imageset/brand.logo-mark.svg` 的白色轮廓。`artwork/PocketLogo.png` 去掉外围透明留白后等比居中置于原 1747 × 1403 画布。`layout.json`同时锁定Logo与USDZ哈希。V2 初版桌侧顶点、法线和 UV 的历史复算证据：`output/table-logo-20261205/integration/asset-verification.json`。

2026-12-06追加：按用户红圈，仅在左短库绿色台呢顶面中央加CuePhys，120×27.01mm，柔和金色#D8B86A、85%不透明度（按用户反馈缩小25%），沿短库方向阅读。该独立节点在普通/旋转2D与临时俯视保留，原桌外品牌仍隐藏。坐标测量与原生证据见`tasks/cloth-wordmark-20261206/RESULTS.md`。
