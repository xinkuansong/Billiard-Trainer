# 两页分类图标统一（DR-497）

2026-12-08，北京时间。用户先认可独立矢量对照稿，再授权同时修改动作库、练习页的侧栏和右侧分类标题。

## 合同与实现

- 对照稿与生成源存于 `output/library-icons-20261208/category-icons-v1.svg`、`.png`、`draw.py`。
- 12个24×24矢量画布、1.65线宽的原图形直接转为模板SVG资产，保存矢量表示。`vector-audit.json`核对全部路径与批准稿相同；仅将currentColor替换为模板黑色。
- 新共享 `BTLibraryCategorySymbol` / `BTLibraryCategoryIcon(symbol:isSelected:)`。两页共用全部、基础、准度、走位；其余分类保持各自语义。容器统一22pt；未选中btTextSecondary，选中与分类标题btPrimary，颜色随系统浅深外观。图形不随选中变化，不带金色。
- 动作库与练习页各两处消费，共4处；标题说明、筛选逻辑、排序、侧栏76pt/行高60pt及原按钮标识保留。图标为装饰语义，父级标题仍供辅助功能读取。
- 旧BTDrillCategoryIcon仍供统计页使用，本次未修改。新Swift文件已登记工程；project.yml的CuePhys目录自动包含该文件和资产，无需变更生成源配置。
- 工作区已有其他任务改动，仅局部更新目标文件并保存改前副本。验证用独立复制前后哈希一致的源码快照；不把后续共享工作区变化冒称已验。

## 验证范围

两页分类切换与标题/侧栏视觉；受限手机优先。复用既有GroupFilterLayoutUITests的动作库、练习页重复切换方法，不新增实现镜像测试，也不使用前轮向只读源码目录写截图的巡游方法。

语法、pbxproj格式、差异空白和12个SVG来源核对通过。完整原生测试构建成功；两项原生测试通过，0失败、0跳过。Assets.car包含全部12个矢量图标。已打开核对11张首轮原生截图，分类图标正常显示，绿色选中/灰色未选中和标题图标一致；分类标题及说明无新增截断。暗色、真机安装/用户观感、iPad与大字号未验。

## 本轮执行

- Mac mini：Xcode26.2 / iOS26.2 / iPhone SE第三代；任务 `library-icons-compact-20261208-r1`。
- 冻结快照 `48897aa4ad2a149fa506b5152cbba45ead799b69f81b084388a9c5fdbe5c6f8e`，复制前后4,916个输入一致。
- 两个既有方法：`GroupFilterLayoutUITests/testLibraryRepeatedGroups`、`testPracticeRepeatedGroups`；均通过。

## 证据与收尾

- 原始结果与日志：`output/library-icons-20261208/compact-r1/`，回传校验成功。33张分类截图存于`attachments/`，11张首轮审图映射见`selected-screenshots.json`。
- 图标原稿路径审计：`vector-audit.json`；编译后包内12项矢量：`bundled-icons.json`；30个相关源码/资产与被测快照一致：`final-source-audit.json`。
- 动作库5类×3轮、练习页6类×3轮切换；标题与卡片间距20pt。截图中动作库筛选会包含次分类匹配，右侧仍按内容主分类分组，沿用既有行为。
- [原生视觉审查](../ui-reviews/UR-20261208-library-icons.md)。未覆盖的分类底部标题不冒称已逐一原生审图；共享映射与全部资产已核对。
- 临时模拟器已由生命周期入口删除（`evidence/lease-after.json`为deleted）。远端队列按complete收尾，保留本地冻结快照和原始证据；移除仅本任务的临时复制目录。
