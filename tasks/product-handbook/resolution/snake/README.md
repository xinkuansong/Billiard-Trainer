# 1a 初级蛇彩的三处权限

补丁只面向 scripts/handbook/content.py、scripts/handbook/test_content.py、docs/handbook/cards/V04/guide.V04.md。主控负责合入和全书收尾。先决资料为 docs/handbook-decisions/snake-access.md 第 3–5、9 行、P18 第 267 行及已核实的来源表。

单课免费，走位Ⅱ计划与蛇彩专项各需 Pro。课程或计划字段违反定稿时标冲突。决定、旧要求废止依据或 Swift 详情、试打、计划预览与编排、专项的关键判断变化时转待核。静态核对只覆盖引用片段，无法验证整个 Swift 运行时。guide.V04 继续待核，T02、T08 和教学复核保留。未改动原课或执行设备测试。

隔离运行使用本目录的采集器、测试和主卡副本，其余来源读取工作区。首次 initial.log 中两项失败，查询识别到 P18 与发布资料锚点过期。主控核实并更新锚点后，使用相同断言复验，结果见 test.log。仓库根目录可用 git apply --check tasks/product-handbook/resolution/snake/snake.patch 核对应用条件，合入后用 python3 -IB scripts/handbook/test_content.py -v 复测。
