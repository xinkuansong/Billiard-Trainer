# W1C 用户提交后取景双试点

2026-11-30。W1已闭合，本批已完成：r3新鲜构建与25/25原生验证通过，0失败、0跳过。历史过程如下。

共享TeachingCameraHost新增按宿主选择加入的完整业务输入快照与提交状态；P05/Bank持有状态，其他页默认nil。最终输入覆盖所有可见球位、顺序角色、袋口、约束和模式，排除派生解/力度/打点/辅助线。显式用户提交先公开当前杆第三人称；可靠杆向只补齐仍有效请求。有效手势和成功人称选择取消旧所有权。

P05按在桌1/2/3球完整性判定，目标仍为①；临时2D内不切，退出后续接求解。Bank补目标/障碍拖动、增减球、袋/库数/选解提交。重复输入、纯查看、拖回原位、离页不复位，正式2D不强开3D；DR-482最后目标移除后的母球观察保留。

新增宿主断言覆盖缺项、手动全桌/同一第三人称/捏合后的晚交付、重复提交、完整临时输入比较、取消和正式2D。保留W0的慢求解、真实无解、临时2D选齐续解、完整计划和Bank目标编辑原断言。新增P05正式UI真实选三球两袋、临时2D改第二袋；复用Bank真实拖动UI。

本地受管新鲜build-for-testing预检：`output/local-test-runs/4b73d45a8aa544f580cf32a54833fcfd`，generic iOS Simulator，不占模拟器；仍在运行。当前工作区可能并发变化，最终原生验证使用独立冻结快照，不能用本地编译代替。

首次本地预检exit2（底层Xcode65）：链接缺`TeachingCameraHost.teachingCameraDecisionResolvedAim`默认实现；编译开始后本任务追加该协议需求，较早TeachingTableHost.o没有新符号而后编译消费者已产生新witness。原日志保留，尚非固定源码构建结果。后续改独立冻结源码构建，避免活动工作区输入漂移。

固定输入r1：commit `30d6acf51bc4c7fb3ba79fee6fe4488b13bc37bf`，snapshot `5763c2f40f5fb43bcd28cfee0b77f2ff3a17546d98adfc637b04f2d1d575f9b6`，4,843文件冻结前/后/副本哈希与执行位一致。受管本地预检 `8e13bff6b01c48de8d226d7a88359922`，只构建固定副本。测试选择器22项记录`r1-selectors.json`。

r1冻结后的代码复核发现DR-482例外需要严格限定为“桌上只剩母球”，而不是“当前目标角色为空”（尚有其他目标且缺项时不得复位）。工作区已缩紧此判断，未修改r1固定输入，须在后续修订快照补验缺项退出。

补充两用例已用r1新鲜App模块+iOS Simulator SDK完成类型检查（exit0，supplement-typecheck.log）。为避免重复原生构建，r1只承担固定源码编译预检，尚未提交模拟器；模拟器统一验证纳入两项补充的r2（24选择器），仍需新鲜构建和实际执行。

固定源码r1本地新鲜build-for-testing：exit0，App/Tests/UITests全部构建成功，日志`output/local-test-runs/8e13bff6b01c48de8d226d7a88359922/evidence/build.log`。未运行测试；工作目录由管理器成功收尾。补充两项SDK检查exit0。r2冻结commit `317a4cd02b965e0c56b390f4be081e8c9b1aea13`，仍4,843文件三方相等，原生24项尚待入队。

r2已入全局FIFO685，job`shot-camera-v79-w1c-r2`，snapshot`6f50549e1722ec59899c31fdbde011729c859a29aa68cc01b78436b31def6dfe`。24选择器，iPhone17Pro/iOS26.2，实际结果待回传。源码独立归档恢复4,843输入全部一致，`source-through-w1c-r2.bundle` SHA`b49c21c95cabee44b5c00e9e513274696fc2fef79869918e49d7e701e96d6b41`。

r2运行时继续复核真实页面生命周期：BTTeachingTablePage.suspendActivity先endTemporaryTopDown、后planning.onDisappear，先前仅VM.stop内取消仍可能在页面离开/后台时先提交。主工作区新增cancelTemporaryTopDown并仅对已接新决策状态的页面走取消；P05/Bank补suspendTeachingActivity转发stop，保持已有停止逻辑幂等。Bank真实UI追加临时2D有效编辑→Home→恢复仍FP断言，宿主通过TeachingTableHost协议调用suspend验证。未改r2运行输入，待后续r3固定源复验。

## r2原生结果

原件逐文件回传核验、复制xcresult后串行导出：24项24通过、0失败、0跳过，`r2/test-summary.json`。22宿主/回归与2正式UI全部实际命中；包括Bank真实封锁目标无解在俯视内先交付、P05约19.7秒真实无解、慢求解、不同完整顺序、手动全桌/同一人称/捏合后三次晚结果保姿态。六张原图已逐张实看，见`tasks/ui-reviews/UR-20261130-v79-W1C-camera.md`。

因真实页面后台取消补充尚未在r2，仍不标本批闭合。r3新增完整输入的约束画后清除/实际提交/重复关闭和①杆公开方向断言，连同原24项共25选择器，固定commit `d1b6acc9c37cd049b236bbdb0e845a7282e11bd0`，snapshot `01d334044a5f6b009561e4b26b88aa31273ec26fc98d5fbece96361ec881b091`；新Home/activate API SDK检查exit0，语法检查通过。r3已提交，等原生结果。

## r3最终验收 · 2026-11-30

FIFO686 exit0，25/25通过、0失败、0跳过；23宿主/规则+2正式UI，选择器逐项命中（r3/selector-audit.json）。新鲜App/Tests/UITests构建通过，原xcresult逐文件核验回传；复制后串行summary/attachments导出。7个本批生产/测试文件与冻结源哈希仍完全一致。

新增约束画后清除不复位、实际约束提交回①、重复关闭一次消费、协议suspend取消全部通过；Bank真实临时编辑→Home→恢复仍第一人称通过。8张r3原生图全部实看：Bank编辑退出是沿现有自由杆向默认第三人称；后台恢复第一人称；P05改第二袋后仍从母球沿①方向第三人称，“未满足约束”原业务反馈保留，不称走位成功。未出现本组截图中的新增遮挡；静态截图不证明连续转场，W6短录屏与跨设备/真机仍待。

源归档恢复核验全部4,843输入；r3本地冗余副本按归档校验和lsof检查已清理。模拟器由成功入口自动回收，远端队列按证据回传后complete收尾。W1C闭合；下一批W2依赖就绪。
