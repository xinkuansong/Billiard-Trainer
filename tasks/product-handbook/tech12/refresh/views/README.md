# 界面与场景资源独立复核

qa.bookviews.1221 · WORK。清洁代 8bb0df02ac41da7750b6，初查 be8f5b55f3faa9cb73e6，事件基线 12b720a179c50b84c933。写出时另核 5ac5c41d72a08415e708，本组条目、引用摘要、补证和裁定指纹一致。review.json 固定在事件基线，换代后由主控再核目标输入。

## 范围与依据

- 采集器 surfaces 的 125 项均在本次范围内，104 个界面与 21 个资源或策略条目。按条目复查 104 条入口、104 条构造来源和 21 条资源声明。229 条均未持有当代有效复核，65 条输入相对清洁代改变。另有 113 项独立补证，43 项补证指纹改变。其余 12 项没有补证记录。只将可复核的 113 项列入 findings.json。
- 从 scripts/handbook/surfaces.py 读取采集定义，重新按当前文件取条目，核对正文、断言、例外、19 条依赖或关联、来源和输入。901 种引用，连同完整文件共 962 个摘要，覆盖 167 个文件。逐条按行段及所在文件重算，与固定代一致。独立核对补证内容、裁定、绑定输入以及复核资格，仅在内存检查事件格式与候选资格。
- 入口依据 docs/design/v47/route-coverage.csv、MainTabView、AppRouter、RootView、各宿主及页面文件。186 处优先构造位置逐行核对类型，保留调试、模拟器及预览限定。v47 截图名、分类和旧测试用于历史定位。页面族 P 编号不证明当前布局。逐页核对补证，未变化的内容对照清洁代和原件行段。历史说明和当前静态实现分开。

## 初审发现及修订复查

- 16 个资源条目的 33 处 project.pbxproj 行号均后移 9 行。逐条与清洁代片段摘要匹配，另查 project.yml 和消费点。精讲清单 704 个 HEIC 文件名均匹配 PNG 母版，母版 1842 张，旧预览 1313 张。仅核文件与工程映射，未解码。TrainingRoom/README.md、ROOM-LIGHTS-20261217 及 BakedTrainingRoom 140–157 行分别支持显示外壳、花叶变化与独立反射模型。
- 已核 CueLanguage 5839–5843 行五个入口、SettingsView 238–259 行装备入口、CueStyle 3–35 行偏好、CueLanguage 2308–2316 行五款名称、CueStyleModel 145–146 行 PNG 子目录。BreakFlowRunner 200–208、582–588、659–664 行覆盖开球启用、停稳和取消。旧 120 帧偏好显示与运行按 60，保留旧 30，见 UserPreferences 81–87、213–221 行和 AngleSceneView 163–166、1439–1448 行。历史采样仅按 LAUNCH-60-20261219 所列条件理解。
- DR-511 见 docs/00-讨论记录.md 5–13 行、camera-stance/ROLLOUT、CameraRig 40–125 行及 P01CameraMotion 382 行。俯身和起身基准 1.025 秒与 0.95 秒，长按看线按转角与距离调整，额外退台暂缓。未扩大各页手势许可。
- 已核选图步骤和批量编排、RootView 调试分支、次数夹具及购买入口重定位。统计宿主 StatisticsView 56 行使用 ProAccessGate，已从购买页直接调用中移除。保留 ProOffer 的购买与状态两个调用。FreePlayView 725、727 行和 ThreeBallPracticeView 92 行均可回查。
- 唯一变化的补证结论为 view.StatisticsView。HistoryCalendarView 104 行、StatisticsView 33–99 行核身份、活动状态和门槛。StatisticsDashboard 142–200、275–317、434–441 行核选柱与时长，StatisticsDetails 125–201 行和 TP-StatisticsInsights 29–37 行核周期明细与工具、模拟分列。测试卡后增安装说明未改变引用范围，未据此认定真机操作通过。

## 未通过与未验

本代复核范围内未留不支持的断言或补证。旧代错位的引用不签回。本次没有执行产品测试、构建、页面验收、设备操作、同步或签收。未判断实际可达性、画面、会员交易、功耗、媒体权属、候选包及发售状态。
