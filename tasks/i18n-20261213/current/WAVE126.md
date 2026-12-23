# 第 124–126 批 · 从精讲和计划查找动作、共用配图与旧历史

2026-12-15 · [上批](WAVE122.md) · [验收索引](../../../output/i18n-20261213/evidence.html) · [56 批当前状态](../../../output/i18n-20261213/wave64/126D/current/matrix.tsv) · [测试与回执](../../../output/i18n-20261213/wave64/126D/current/queue.tsv)

## 缺图单项复验

简中从入门日程走到训练，在 iPhone SE 第三代、iOS 17.0 模拟器通过 [ZBC 单项](../../../output/i18n-20261213/wave14/review-zbc/summary.json)。[实包](../../../output/i18n-20261213/wave14/bundle-zbc.json)仍为 703 张。[回传](../../../output/i18n-20261213/wave14/remote-zbc/fetch-verification.json)已复核，[7 对原图与控件树](../../../output/i18n-20261213/wave14/review-zbc/frames.json)包含[缺图提示](../../../output/i18n-20261213/wave14/review-zbc/lesson-missingCard-zh-Hans.png)、[第四杆](../../../output/i18n-20261213/wave14/review-zbc/lesson-missingShot4-zh-Hans.png)与[返回训练](../../../output/i18n-20261213/wave14/review-zbc/lesson-missingReturn-zh-Hans.png)。保留 ZAJ 5/6 及原失败，ZBC 1/1 只覆盖修订的简中入口。

## 本次实现

- [124A 照片标记](../../../output/i18n-20261213/wave64/124A/review.md)。保留拖动、原位小叉与球库的尺寸。标球后球库对应号码增加移除辅助操作，原位小叉可读出操作和球号。按标记 ID 删除。补两个球同位置、同号重新放置后旧操作不能删除新球、撤销与恢复。调试模拟器的两球演示只加纯色测试底图，允许点回重新标记。未访问相册。TP03、05、06、18、25、29、34 继承，TP09、21、24 依业务调整。普通触摸的小叉、密集位置和实际读屏待验。
- [124B 工具历史](../../../output/i18n-20261213/wave64/124B/review.md)。仅在工具记录源笔记确实为空时，派生摘要增加可选来源标记。旧摘要缺标记时原样显示。非空同名笔记「工具使用」、一个空格和用户文字均保留。未改变用户库字段、同步内容、月历口径和查询次数。
- [124C 搜索与引用](../../../output/i18n-20261213/wave64/124C/review.md)。原先 6 处有来源的跨课引用有 3 处无法按展示名搜到目标。完整检索入门计划还发现跨阶段提到的名称。内部版按 4 个动作和 6 个已展示词补搜索，核对原动作摘要和当前记录，再核对计划或签名译表对应字段。只扩展检索，保留可见原名和正文登记范围。修订后[静态复查](../../../output/i18n-20261213/wave64/124C/checked.txt)命中 6/6，计划内 33 个具名出现均命中。离线下一组 c023 指向 c016 的两语互引仍未启用，c022 紧凑选择器应保留 A/B。
- 124 的 [Debug 读回](../../../output/i18n-20261213/wave64/124D/readback.json)核到主包及扩展每语 4,162 个 UI 键，1,006 个 Swift 文件。与远端 74875fb8 相差 FreePlayView 的编译器兼容拆分及并行音频测试，保留差异。搜索改动在此后，见[三文件增量](../../../output/i18n-20261213/wave64/126D/overlay-zbf.json)。同一远端快照 b56fed7c 为小屏 25 项和常规尺寸 84 项准备，不重复计算中间未投测版本。

## 下一批搜索候选

按[术语记录](P2-WAVE28.md)保留「短跟與短拉」和 Short Follow and Draw 的课内语境。[离线工具](reference_candidates.py)仅取已选择来源内确实写出的目标名。预演新增四课后有 12 处具名引用。在不登记目标正文的前提下，除当前 c014 繁中检索词外，[另备两条候选](../../../output/i18n-20261213/wave64/126D/next-search.json)，均由 c023 的练习建议指向 c016。核对两端摘要、来源字段和完整名称。来源撤下、目标已登记、原动作或译文版本改变则候选失效。[两项测试](test_reference_candidates.py)已通过，本次未将候选扩展到 App。

## 用实际读取器检查图文

[检查入口](check_projection.py)可选传入一个或多个已验证的独立图片目录。[清单核验](check_reader_images.py)从现有图片计算摘要，核对母版、已发布图、录制及参数，拒绝与 44 张已登记图冲突的候选。[Swift 验证](ContentProjection.swift)用正式 CueDrillText.Cache 逐课加载，独立核对原图与去字底图，分别制造首图缺失和末图串图，校验失败也能缓存。所有资源只在隔离读取器内使用。

- [下一组 4 个动作](../../../output/i18n-20261213/wave64/126D/projection.log)共 30 张图、每语 153 字段。现行清单无法加载这些新图。候选清单合并后可读取，横竖屏按已核的动作方向表比较。当前 App 未扩大到这 4 课。
- [全量读回](../../../output/i18n-20261213/wave64/126D/all.log)与[检查汇总](../../../output/i18n-20261213/wave64/126D/images.json)覆盖每语 74 动作、12 计划、3,988 字段。71 个图文动作引用 704 张图，3 个纯规则动作无需图片。每语故障样本各 71 次缺图与 71 次串图。[错误日志](../../../output/i18n-20261213/wave64/126D/all.err)保留预期拒绝。实际 App 每语仍为 216 个试点字段，未改 704 张共用图片或正式语言声明。此项只验证加载、映射和故障处理，不能代替页面排版、实际旋转和地区读者复述。

从仓库根目录复核已留存的候选，无需重新导出图片。

```sh
o=output/i18n-20261213
python3 -B tasks/i18n-20261213/current/check_projection.py \
  --images C00 "$o/wave2/x1/candidate" --images C01-C02 "$o/wave9/x1" \
  --images C03-C10 "$o/wave21/x1/C03-C10" --images C11-C24 "$o/wave21/x1/C11-C24" \
  --images C25-C35 "$o/wave21/x1/C25-C35" --images C36-C43 "$o/wave21/x1/C36-C43"
```

## 归档回执

ZBC 正常收尾后可用量仍低于队列要求。F 和 ZB 两个已授权的远端重复包已逐项核验归档，累计 H、I、L、F、ZB 共 1,085,468,818 字节。保留本机原件和[恢复清单](../../../output/i18n-20261213/wave64/116D/archive/README.md)。后续按实时缺口核算。
