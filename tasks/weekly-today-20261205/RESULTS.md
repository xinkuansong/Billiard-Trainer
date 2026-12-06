# 本周训练「今天」标识

日期：2026-12-05（北京时间）。用户已确认：当天上方显示“今天”，当天圆点沿用米白实心填充，未训练无勾、已训练有勾。不增加文字胶囊。

## 范围与实现

- 仅 `TrainingHomeView.weeklyDayCell` 的文字、填充和描边条件变化。保留 22pt 圆、11pt 标签、七列等分、现有今天淡底及训练记录判定；无需球桌页面合同变更。
- `isToday` 与 `isTrained` 独立：填充取两者任一为真，勾仍只取 `isTrained`。
- 保留无障碍标签中的星期、训练状态和“今天”；不新增可点击元素。
- 跨天、时区改变及回到前台继续使用原有 `readDay` 刷新链，源码已检查；本轮没有修改日期或统计口径。

## 验证状态

- 改前：iPhone SE 3 / iOS 17.0 上的已安装版本，内存夹具 empty/freeCompleted × Light/Dark，4 张原图；与用户提供截图互证。路径 `output/weekly-today-20261205/before-r2/`。旧安装包非本轮重新构建，故只作视觉基线，不称同源构建对照。
- 初次截图脚本误把 simctl listapps 输出当 XML plist，解析失败；设备已正常关机并释放。改为按确切 bundle 验证安装后重跑成功，没有改 App 或删数据。
- 改后：SE 3 / iOS 17.0 与 iPhone 13 / iOS 26.3.1，分别检查 empty/freeCompleted × Light/Dark，共 8 张原生截图，全部已逐张打开目视。未训练当天实心无勾，已训练当天有勾，两态均保留“今天”；无文字截断、七列间距和卡片高度保持。
- 源码 diff 空白检查通过；本次纯样式改动不新增镜像单元测试。
- Debug arm64 模拟器 App 构建退出 0，原始日志有 `** BUILD SUCCEEDED **`。本轮为构建＋截图检查，没有执行 XCTest；8 张截图不计作 8 项自动化测试。
- 构建前归档本次 View 源码，结束后 SHA-256 与工作区一致。进度文档体积及本次 diff 空白检查通过。
- 跨午夜/时区的既有处理仅源码检查，本轮未改变系统时钟或实等过夜；真机安装、iPad及 VoiceOver 实听未执行。
- 两台模拟器均已关机并释放租约；受管工作目录状态 `reclaimed`、整轮退出 0。清理阶段可用空间增加 1,384,960,000 字节（约 1.29 GiB），不等同整个任务净增量。
- 保留最终构建日志、源码身份、8 张最终图及4张必要基线；本轮没有额外成功过程图需要退役。未提交或推送代码。
- 取证边界：改前脚本曾使用既有 `-dailyClearance.resetHomeState` 清台测试参数，影响该 SE 模拟器的清台草稿/完成偏好；改后已移除该参数。内存训练夹具不作为用户真实训练数据，手机未操作。

本次构建与截图证据：`output/local-test-runs/ee4ea9ea11b44a1f93d5e8724aa7f20e/evidence/`。

## 代表性原图

- [未训练·浅色](../../output/local-test-runs/ee4ea9ea11b44a1f93d5e8724aa7f20e/evidence/notch-phone/empty-Light.png)
- [已训练·深色](../../output/local-test-runs/ee4ea9ea11b44a1f93d5e8724aa7f20e/evidence/notch-phone/freeCompleted-Dark.png)
- [视觉审查](../ui-reviews/UR-20261205-weekly-today.md)
