# 实拍复查

先读[本轮结果](RESULTS.md)。只在需要重新采图时从项目根目录执行 `bash tasks/i18n-20261213/real/run.sh`。需要 Xcode、XcodeGen、APFS 文件克隆与仓库已登记且空闲的 compact-phone-floor。脚本会把旧输出保留在带时间戳的同级目录。重新运行会采用届时工作区源码，日期、计时与滚动距离可能变化，不能直接代替本次证据。

- [prepare.sh](prepare.sh) 在本地测试生命周期的临时目录内克隆工程并更换包标识。[apply.py](apply.py) 读取未改动的基线，按页面试译相应字符串与显示值。[phrases.tsv](phrases.tsv) 的三列依次是原文、繁中、英文。仅供所选页面状态使用，不可作为正式字符串目录或数据迁移工具。
- [RealTests.swift](RealTests.swift) 是 UI 自动化脚本。构建和实拍通过 [step.sh](step.sh) 调用仓库设备租约工具。测试只用本地数据，在会员场景仅读取本地商品。测试失败时，先看对应的 xcresult、构建日志和设备租约记录。
- [collect.py](collect.py) 根据 xcresult 清单复制附件。[gallery.py](gallery.py) 核验原图、生成三栏图和离线 HTML。[check.swift](check.swift) 在本地 WebKit 打开每页、解码原图并验证点击放大。最后仍要逐张检查加载态、裁切、缺字与混排。
