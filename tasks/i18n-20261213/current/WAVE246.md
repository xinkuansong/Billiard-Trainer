# 246D · 总览返回与合计重新校验

2026-12-16 · G2、T1 · [首次总数检查](WAVE244.md)

从训练总览点结束时，成绩仍有错误，继续训练应返回第一个出错动作。原来只设动作下标会留在总览，现在同步切回单项。若降低另一组的总数、删除一组或移除动作，重新检查仍在等待的总数草稿。保持原数据实际可表达的范围，不另设任意球数上限。

[独立 Swift 检查](../../../output/i18n-20261213/wave64/246D/score-probe.log)记录 1,025 种总数及另一动作减少后重新生效的边界。[Release 构建核对](../../../output/local-test-runs/1fd31b56339340c8b9ff300f77522f7c/evidence/score-input.json)。

ZDCB · iPhone SE 第三代、iOS 17.0。[9 项模型通过，1 项界面失败](../../../output/i18n-20261213/wave14/review-zdcb/tests.json)。两种解除超限条件均通过，错误动作可以从总览切回。原生测试点按总数中央，删除后仍为 15，与常规屏相同，未触发后面的切语动作。保留[原图与控件树](../../../output/i18n-20261213/wave14/review-zdcb/index.html)和 1,640 项外置证据。仅退役已完成诊断的临时设备，见[备份清单](../../../output/i18n-20261213/wave64/252D/audit-zdcb/fleet-plan.json)和[复核](../../../output/i18n-20261213/wave64/252D/audit-zdcb/fleet-final.log)。
