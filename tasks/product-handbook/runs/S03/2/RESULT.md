# S03 第二代 · fps-editor · 待主控复核

2026-12-21 02:18 +08:00，按 PLAN-v2 S03，在 WORK 内部版仅迁移 docs/handbook/cards/V11/fps.md，保留原 ID。CHANGES.tsv 为卡片前后 SHA-256。INPUT.tsv 按原件行段记录，含 SOURCES.tsv 中 FPS、DEC 五个锚点及补证。S01、I03、I04、I08 第二代结果文件可读。

python3 -IB 单卡读回，kb.validate 与 contract.check 通过，11 条声明、18 个直接来源行段，合并原锚点共 21 个摘要复算一致，原锚点 5/5 一致。无出边，计次指向 fps 的延伸阅读由计次侧维护，跨卡失效传播留主控联验。

核查要点为 DR-507、可见但禁用、旧值读取与显式同值写入、低电量与 critical 优先级、静止暂停、旧诊断包四组窗口和首发模拟器记录。119.98 Hz 仅指旧候选固定两杆。整机节电量待核。未重跑实验、构建、全册或发布操作。
