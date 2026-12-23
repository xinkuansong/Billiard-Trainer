# 球房与装备名称核对

2026-12-15 · G6、E3 · 内部试读候选。范围为 3 种球房、5 种球桌、6 种檯布、6 种球面图案、11 款球杆和两组球杆风格。款式名称由应用定义。相关器材名按画面和使用对象核实，尚待台湾、香港及英语地区读者试读。

| 概念 | 用词与依据 | 验收时请读者复述 |
|---|---|---|
| 小头杆、大头杆 | 「小頭桿風格／大頭桿風格」及 Small-tip style / Large-tip style。台湾[落袋先生的选杆指南](https://cueshop.com.tw/blogs/%E6%A1%BF%E4%B9%8B%E5%A6%82%E8%AA%BC-cue-s-story/1)区分不同地区的桿名和实物类型。按项目 `docs/05-信息架构与交互设计.md` DR-196，这里只切材质与配色。加上“风格”，英文沿用外观分类，避免推断球种、真实口径和击球效果。 | 从墨龙换到锦鲤会改变杆头尺寸、打点或杆速吗？ |
| 前节、后把、前臂、握把 | 前節 / shaft、後節 / butt、前臂 / forearm、握把 / grip，缠绕物用 wrap。[McDermott 后节分解图](https://www.mcdermottcue.com/2018-Catalog-Web_Low.pdf#page=7)区分握把、前臂与整个后节。[台湾 JC Cues 零件名称](https://www.jccues.com/portfolio/categories/)列有前后节、先角和握把缠线等用语。原文只指线绕，Thread wrap 不指定纤维原料。 | 浪潮的枫木、图案和握把分别在哪一段？ |
| 剑纹、先角、插花 | 前节的 V 形木纹用 chevron grain，黄铜色先角用 brass-colored ferrule。[Craftsman 样品说明](https://craftsmancues.com/34-maximus-heritage-snooker-cue---ash-ebony--cocobolo-1994-p.asp)分列前节纹理、先角与皮头。前臂装饰按[McDermott 样品表](https://www.mcdermottcue.com/2020-Catalog-LOW.pdf#page=38)用 points，繁中试用「插角」。材质颜色与实物用料分别表述。 | 先角与触球的皮头分别在哪里？剑纹和前臂装饰能否分清？ |
| 台呢、球桌、颗星参考点 | 檯布 / cloth、球檯 / table、球檯刻度點 / table sights。参照[台湾教育部「撞球」](https://dict.revised.moe.edu.tw/dictView.jsp?ID=119732&la=0&powerMode=0)、[台湾行政院公报设备清单](https://gazette.nat.gov.tw/EG_FileManager/eguploadpub/eg015111/ch05/type2/gov40/num6/OEg.pdf#page=190)、项目 T03 和 [WPA 球桌图 §2.1](https://wpapool.com/wp-content/uploads/2025/10/2025-African-Heyball-Open-Athletes-Guide.pdf#page=27)。开关与预览都用 sights。 | 关掉刻度点后，哪些标记消失，檯布置球点是否保留？ |
| 球贴纸 | 「球面圖案」及 Ball designs。以 `BallStickerStyle.swift` 的球号纹理命名和六个样式为准，选择影响号码字形与花纹，球号本身及颜色含义保持原样。 | 选择极简样式后是否还能认清同一个球号？ |

## 状态与边界

- `TableStyle.charcoal` 在简中显示“标准”，英语显示 Standard。`TableStyle.standard` 显示“经典原木”，英语显示 Classic Wood。不能从 rawValue 推断屏幕文字。球杆的新安装默认样式是 `inkDragon`，明确选择原款时保留 `original`。
- 组合说明使用当前偏好。预览辅助值来自实际安装的球房、球桌、台呢和刻度状态，缺省球房读作“默认”。保留简中原来的措辞和断句。检查辅助值时需区分父按钮、选中标记和场景预览本身。
- 选择页的词表不会更改球房墙面纹理、模型材质、预览资源、训练场景内部调试标签、原始偏好值或击球计算。场景中的固定中文另行检查。离线字符串校验无法证明页面可达、实体朗读或换语言后真实材质已更新。
