# 工程与清单复核候选

qa.focusruleset.1222 对照 8101d6cfaabb051ba39b 与 WORK d447169535ab99343351。用 kb.load_edition 读取两代及逐项 show。范围为 engineering、inventory（排除 inventory.testcase.t03 和 t04）、asset.camera、daily、fps、release、trace.cache。共 253 项，321 条断言，原代全部已复核。本代已有 220 条复核，剩余 101 条中 30 项的 88 条列入 review.json。251 份补证记录中 24 份签名不同，21 份列入 findings.json。其余三项整体暂扣。

原文件及片段共 816 个摘要，覆盖 146 个文件，与冻结代一致。9 个整文件相对上代变化，逐条核对来源、条件、正文、例外、补证和输入。只有 engineering.access.identity 两条断言改写、补证更新，daily 入口断言改了行号，release 补了来源。其余语义与未变片段复用原代。

- FirstRunProfileView.swift 第 36–37、86–105、168–172 行，选择年龄段后需确认，返回修改不提交，跳过和未选择仍可继续。ProfileView.swift 第 220–251 行进入登录面板。LoginView.swift 第 23–55、264–295、328–356 行，受限路径可展开更正联系方式，取消确认不授权。AuthState.swift 第 189–234 行按北京日历限制，已知生日另判。游客禁止导入标志独立于日期，AccountDataCoordinator.swift 第 160、180、187 行均有门禁。AuthService.swift 第 90–129 行验证世代和凭据写入。仅静态实现，不证明真实授权、跨日或迁移成功。
- CueLanguage.swift 第 1787、1805–1809、5849 行仍为本周训练、每日清台及训练。AppMetadata.swift 第 10–15 行由 Bundle 读版本与构建号。保留分发签名、归档及安装回执缺口。候选用例沿用原范围，R12 和 R17 暂停。
- 暂扣 fps 和 inventory.decision.framerate，tasks/IMPLEMENTATION-LOG.md 第 35–38 行现为多语言记录，DR-507 移到 39–42 行。暂扣 inventory.decision.rest，第 40–48 行缺中间方案，DR-506 完整段为 44–52 行。共 13 条待核和三份补证未列入候选。

全程离线，只出复核候选。未签收、同步、重跑产品测试或访问设备与后台。
