# 1.0 补证登记 · 1411 与 1412

2026-12-21 · [验收条件](TP-P8-CuePhys-1.0.md) · [交接](../product-handbook/tech12/plus/HANDOFF.md) · [第一次逐项结果](../product-handbook/tech12/plus/1411.md) · [第二次数值、截图和失败录像](../../output/product-handbook/tech12/plus/edge/focus.html)

## R10 · 两个隔离快照

受管 iPhone 16 模拟器，iOS 26.2，Debug，简中为主，另有英文角度题。身份和数据为测试设置，商品查询固定为空。[1411](../../output/product-handbook/tech12/plus/cases.json) 为 11 过、13 败，[1412](../../output/product-handbook/tech12/plus/edge/cases.json) 为 22 过、4 败，均无跳过。两批都失败。1412 重查 12 个同名失败方法，11 个通过，计数仍失败。另一个旧失败仅补统计分支。未把失败分支埋入新结果，也未重跑先前已过方法。
[指纹与配对记录](../product-handbook/tech12/plus/audit.log)列出 2,716 和 2,288 项摘要、[132 对](../../output/product-handbook/tech12/plus/index.html)与 [180 对](../../output/product-handbook/tech12/plus/edge/index.html)原图及控件树。两批 5,282 个输入中 5,281 个相同，仅隔离 UI 脚本变化。安装包各自核对。[末次对照](../../output/product-handbook/tech12/plus/edge/source-after.txt)时主树另有 16 项变化，含相机、球房及场景。不能外推现行源码、正式候选或全量通过。

## R01 与 T01 · 三处旧缺图和五入口

1411 的 batch-extraction、batch-layout-choice、batch-author-empty 区分批量选形与选空台前后。edit-open、edit-keyboard-invalid、edit-blocked、edit-cancel-unchanged 表明 6/10 改填 88 被拦，取消重开仍为 6。practice-count-0-0 为 V57 专用宿主初态。三处均可追溯，后续计数与统计分支另记。导航覆盖表、同版状态和签名仍待复核。
1411 的 seeded 系列只证明模拟账号和内存样本下五个主入口有内容，历史日有三类记录。1397 另验游客跳过，二者不合并声称飞行模式空安装、游客三档或定稿媒体通过。

## T02 与 guide.V04 · 课程、计划、图集

[1412 连续路径](../product-handbook/tech12/plus/trace.log)中，定杆停点 c010、中袋直线出杆 c012、厚球分离角控制 c026、初级蛇彩 c042、四球同袋走位 c081 各有普通和模拟 Pro 两组。贴库球处理 c058 普通受限，关闭空商品页回到搜索，模拟 Pro 可练。共 11 条各查九阶段，搜索、收藏回流、精讲、加入今日、暂停最小化、恢复计时、结束保存后都只见一条同名历史并能打开详情。c042 普通组未在三秒内捕获提示，排课标识和历史行可核。
这是提前结束并保存，尚有未完成组。单条历史不足以证明数据库只写一次、逐组练完、滚动位置完全保留或已连续练完计划。1411 中断的方法保留原结果。另有模拟 Pro 确认激活走位Ⅱ，看到编排今天和计划进行中。此前取消确认的证据单列。教练仍需在实桌核对架杆与容错。
另查六课十形，从开局图进图集，核总数、索引 1 到 2 及关闭后选中态。多形从最后一形倒序核。独立 [c026 资源复核](../product-handbook/tech12/plus/c026-native.log)含三形 17 杆及 20 图，保留[首次解码环境失败](../product-handbook/tech12/plus/c026-first.log)。未逐帧核完整媒体，不能与早期 61 图合称同一次验收。

## T03 · 保存重试、改分与命中率

1412 同次基本功第 1 课。非法值 2/1 在最小化与后台往返后仍在，纠正为 2/15。注入首次保存失败，重试后只有一条历史。改填 99/15 被拦，修正至 4/15 后仍为一条。1411 的 6/10 取消改分是另一组。今日编排增删排序、组序、有效时长和通知询问后的面板仍需补验。
[score-edited 和 score-statistics-detail](../../output/product-handbook/tech12/plus/edge/focus.html) 可对照同次成绩。历史顶部显示 4 进球、12 组、2%，下方热身 0/50 与定杆停点 4/105 合算为 4/155。统计基础行直接显示 4/155、3%。定杆停点 4/105 在历史为 3%，统计为 4%。历史直接转整数，统计取最近整数，总结源码也有截断写法。成绩数量相符，显示规则未统一。修复时用这两组分数同时断言三个页面。

## T04 与 T08 · 切镜、击球和权益

1411 在角度、瞄准点、分离角、两球、三球、多球中核后台往返和两视图切换，已采题目或阶段及次数一致。多球已用 1 局，不能由此推定全部项目的免费扣减。1412 的[隔离脚本](../../output/product-handbook/tech12/plus/edge/CueLanguageUITests.swift.diff)启用模拟 Pro。翻袋、解球、防守各核瞄准操作、切镜、后台往返、同题再击球。[BOOK-STROKE](../../output/product-handbook/tech12/plus/edge/remote-edge/evidence/tests.log) 第 381、5414、7357 行起，各六次采样的作答数为 0、0、0、1、1、1，免费额度字段全为 0。没有证实免费首击扣次。末笔与解逐数一致、逐页持触、回放撤销、跨页隔离和真机帧节奏未验。
1411 [权益对照](../product-handbook/tech12/plus/paired-benefits.json)中，普通与模拟已购两端均能查看三个详情面板并返回。可见的 9 个计划、8 个工具、23 个动作同序。两端均标 30 个动作，另 7 个未逐项比对。走位Ⅱ已在模拟 Pro 下激活。仍缺真实身份准入、轮长、跨页扣减、完整计划及真实恢复。

## R01、T04 与 T08 · 四个未走完的操作

下列四处都保留失败。原始[日志](../../output/product-handbook/tech12/plus/edge/remote-edge/evidence/tests.log)与[末帧、录像](../../output/product-handbook/tech12/plus/edge/focus.html)记录停在哪里，不能据此断言四个正式功能都故障。
1. V57 首次保存后两批都未见 1，录像有加载指示。[专用宿主](../product-handbook/tech12/plus/fixture.txt)自建内存库与固定归属，读服务仍由外层注入。默认在训练栏，动作库总览需本栏可见并满足归属条件。先让测试读写同库、同归属、同栏目，再补 0→1→2→1→0。
2. 多球游客切镜后仍在第 1 局、已用 1、得分 0，菜单已关闭。脚本未重新开菜单就找下一局。按正式用例先开菜单，再查换一局及限制。早期重启证据有六处输入变化，不能替签。
3. 普通统计页看见 Pro 锁与解锁按钮，未见统计明细。按 premiumLock.unlock 未定位成功。父级另有 pro.locked，须从同状态控件树核实按钮再走订阅和取消，不能认定标识已被覆盖。
4. 角度预测英文小偏差题只见角度练习链接，成功进入训练设置。返回仍有本轮作答和 0.4°，但结果链接消失。页面出现时重出题并清除本题结果，测试注入固定角度，角度相同也不能证明原题还在。跨页返回和同页切镜要分开验。

## 几何角度题 · 显示精度

[angle-small-deviation](../../output/product-handbook/tech12/plus/edge/focus.html) 输入 48°、固定实际角 47.6°。同屏结果卡把角度与误差取整，显示实际 48°、误差 0°，作答行和平均误差保留 0.4°。源码明确区分精度，没有证据表明记录被改写。需评估近似命中提示及设置返回预期，未改题目或评分。

## T11 · 历史交易证据

[旧日志指纹](../product-handbook/tech12/plus/transaction-evidence.json)与[范围说明](../product-handbook/tech12/plus/STATUS.md)保留 b2 的 13 项通过、a1 的日月年三处失败及独立宿主 14 项通过。重名通过不累计。旧 iOS 包的会员服务、订阅管理、购买页和测试与冻结源有差异。1411 和 1412 只能补空商品展示及指定入口返回，不证明当前包断网、批准拒绝、购买中换号或真实交易恢复。
