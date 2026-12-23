# T03 · 1412 的组序与短时记录

[原验收项](../../../../test-plans/TP-P8-CuePhys-1.0.md#L20) · [14 对原件行号与实际组序](frames.tsv) · [采集日志](../../../../../output/product-handbook/tech12/plus/edge/remote-edge/evidence/tests.log#L8449) · [原图入口](../../../../../output/product-handbook/tech12/plus/edge/index.html)

**本例可补动作内组序、暂停跨后台与不足一分钟的显示。** 同一测试从 8449 行开始，9008 行通过。仅核对历史原件，未重跑。脚本以控件树为准，包含首屏下方内容。

|阶段|可复核事实|
|---|---|
|现场及后台|测试第 16.97 秒点计时开关。27.50 秒、38.04 秒、41.85 秒三份树均为 00:00:04，按钮均为「继续计时」。中间 30.62 秒最小化，32.63 秒 Home，33.10 秒激活，34.71 秒展开。第 1 杆从 2/1 保留至回来，再改为 2/15，第 2–7 杆均为 0/15。三次采样首尾相隔 14.35 秒。|
|总结与首次保存失败|两树均显示「不足 1 分钟」。定杆停点第 1–7 组依次 2/15、六个 0/15，随后半台直线球第 1–5 组均为 0/10。|
|重试与改分|历史仅一条，详情先半台五组再定杆七组。编辑器中定杆首组进球 2 → 99 → 拒绝后仍 99 → 4。四份编辑树各 12 个组用时秒字段均无值。改后详情仅定杆第 1 组变为 4/15，其他 11 组及组号不变。改前后均 12 组、0 分钟、22:39–22:39。|
|统计|普通展示和展开后均见 1 天、12 组、0 分钟。未用统计汇总推断组序。|

**动作顺序与组序需分开。** 与冻结清单同哈希的 ActiveTrainingViewModel.swift 1494–1516 按命中率降序排列总结动作，组数据沿原数组。TrainingCompletionDraft.swift 120–143 按训练顺序写 orderIndex 和组号。TrainingDataEditorView.swift 7–8、TrainingDetailView.swift 267–269、462 按 orderIndex 和 setNumber 展示，符合本例两页动作先后不同、动作内组序一致的现象。相同分数的组无法靠画面证明底层 ID 未交换。

**有效时长仍只核到短时显示。** ActiveTrainingViewModel.swift 794–807、1558–1559 暂停累计时长后清除起点，保存按整分钟分配。TrainingSummaryView.swift 28–33、108 对不足一分钟单列文案。TrainingCompletionDraft.swift 121–123 创建记录并写分钟。TrainingDetailView.swift 706–715 从记录日期加整分钟生成终点。现场 4 秒与历史 0 分钟相容，22:39–22:39 不能独立证明实际起止。未证精确秒落库、运行中切后台、跨分钟暂停续计或完整剂量。测试运行时间不能当训练时长。

在仓库根执行 `python3 -IB tasks/product-handbook/tech12/focus/duration/check.py` 可对照 TSV。脚本复核 5 份当前源码与冻结摘要、14 份控件树及对应 PNG 摘要，抽取测试时间、时长、组号与分数。原件文件名相对 `output/product-handbook/tech12/plus/edge/review-edge/all/`。未作逐图视觉验收。
