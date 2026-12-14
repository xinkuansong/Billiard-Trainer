# R1b 原生基线 rail 失败诊断（只读）

结论：这次失败来自旧测试对设备能力的无条件“rail 已安装”假设，与冻结基线实际采用的合法 fallback 不一致。**不是 R1b 候选导致，也不是新球/复制后才丢失 shader。** 未修改生产/测试，未重新运行任何作业；仅新增本文。

## 直接证据与源码因果链

证据目录：`output/performance-wave1-20261209/before-native-r1-evidence/evidence`。`snapshot-manifest.json` 的 snapshot 为 `a89980f8bede793b181c07de7370161b0091daae79b691edc35394758da4bb30`，origin.commit=`c9a35029451b7648a63532272dfed29173fceeea`。已逐项比对 manifest 与 git show c9：ClothAppearanceTests、MobileRailAppearance、MobileReferenceLighting、AngleTrainingScene 的 SHA 全部一致；不是读取当前候选测试来冒充旧基线。

- `tests.log:61` 开始 rail 用例；**62** 是 `[StaticClothIrradiance] reference fallback: resource("32-bit float filtering unsupported")`，**63** 是 `[MobileRailAppearance] original finish fallback: unsupportedContract`；第一条断言失败才在 **66**。首个 setup 已进入 fallback。
- 冻结源码 `StaticClothIrradiance.swift:43` 仅在 `device.supports32BitFloatFiltering == false` 时生成上述精确文案。这是本次运行实际能力判断的证据，不是根据模拟器型号猜测。
- `MobileRailAppearance.swift:21–25` 的 texture 合同同时要求固定 model identity、固定 emitter SHA、`supports32BitFloatFiltering`。任一不满足抛 unsupportedContract。安装在 `47–55` 先验证 shader，再获取 texture，成功后才写 attenuation/finish/UV 与纹理绑定；本次已知能力项为 false，足以使安装失败。
- 冻结 `MobileReferenceLighting.swift:499–505` 捕获安装失败，去除 UV finish、将 bedRailVisibility 置 nil 并记录 fallback；最终仍安装原来的 cloth shader。rail 的三段标记全部 0 与 texture=nil 正好符合该路径。
- `StaticClothRailReuse.restoring` 在旧 helper:20 已处理受控 shader 改写。若只是字符串恢复不匹配，不能解释 UV 和 texture 同时缺失；本次日志已经证明安装前置拒绝。

同一 baseline suite 其余四个 ClothAppearanceTests 方法通过，但它们不证明本机执行了“支持 32-bit float filtering 的 rail 分支”；本报告也不把本次失败转换成 R1b 已通过。

## 具体失败阶段

从失败方法开始/结束区间提取，恰有 56 条断言：源码 helper 行 22、23、24、26 各 14 条。旧测试顺序共有 14 次 installed=true 检查。下表按调用序和日志每四条失败对应；旧测试没有显式 stage 标签，此映射由顺序与数量重建，后续应加入标签直接证实。

| 原测试调用位置 | 检查阶段 | tests.log 失败行 |
|---|---|---|
| 35 | 初始 liveReference / tournament setup | 66–69 |
| 37 | 对已存在场景再次 apply | 70–73 |
| 40 / green | 原绿台呢 | 74–77 |
| 40 / tournamentBlue | 换蓝台呢 | 80–83 |
| 40 / mistGray | 换灰台呢 | 86–89 |
| 40 / burgundy | 换酒红台呢 | 92–95 |
| 40 / blueGray | 换蓝灰台呢 | 98–101 |
| 40 / camel | 换驼色台呢 | 104–107 |
| 46 | configureBallInstances 创建 40 球后的容量更新 | 111–114 |
| 48 | 临时俯视 overlay | 115–118 |
| 53 / walnut | 重建 walnut 场景 | 123–126 |
| 55 / walnut | walnut 再次 apply | 127–130 |
| 53 / tournament | 重建 tournament 场景 | 133–136 |
| 55 / tournament | tournament 再次 apply | 137–140 |

旧测试 50 的 reflection bake 和 59 的 legacy 本来期望 installed=false，未出现对应失败。不存在“首次安装正确、后面某个生命周期首次退化”的证据；从头到尾的 installed=true 假设均不成立。

## 建议的最小夹具修订（由主控决定）

1. **先锁身份，后按能力选预期**：在生命周期之前分别严格断言 ModelAssetTrial.identity、emitter SHA 与固定 rail 资源的存在/大小/SHA；记录 MTLDevice.name、registryID、supports32BitFloatFiltering。不得因为 model/资源/hash 错误而把整个测试改为 fallback 通过。manifest 中模型与 bin 的 SHA 已匹配，但运行时 Bundle 身份仍应由测试明确断言。
2. 能力支持：保持当前所有 installed=true 的强断言（标记恰好一次、texture 存在、1024×512/r32Float），反射/legacy 仍必须无 rail。不可降低断言或让安装失败自动改变 expected。
3. 能力不支持：新增或明确分支验证 **完整 fallback 合同**，同样遍历全部生命周期；rail declaration/attenuation/finish/UV 与纹理绑定必须不存在，原 cloth program/基础曝光等仍存在，渲染不能出现 shader error。不要仅删四个断言，也不要直接 skip 整个方法。
4. helper 接受 `stage`（初装、重装、每种颜色、扩容、overlay、反射、room rebuild、legacy）并把节点/材质名、能力和实际标记次数/纹理属性写入 JSON 附件或断言消息。这样下次失败能直接定位，而非继续按四条一组推断。
5. 本队列设备无法证明成功安装分支；该分支须在实际支持此能力的设备/运行环境补跑原强断言与图像对照。不要伪造设备 capability 或改生产 shader/纹理格式来迁就旧测试。当前 R1b-r1 已冻结/排队，不应在它运行时修改来源来追平结果。

本机不支持能力的具体判定已经可复核；本报告不外推到所有模拟器、所有 Mac 或真实 iPad。其他 native UI 失败不属于本次 rail 诊断范围。

## 身份

- 旧测试 SHA：`f109160d86c58da5e3b385606e8fc01cbbd1b8a34986bf5d67c7c899f849f634`
- MobileRailAppearance SHA：`14e87e251009d392d96e5bf145e950830e26f89147c4db794e88bc1d24848507`
- 旧 MobileReferenceLighting SHA：`1eabe842ab0a1a0034d7c80e50dec9fb837734ef5e461a890792058ad53ee1ab`
- AngleTrainingScene SHA：`a179ae1acc3e3fc7acde119e72dccd10b5bf26301135d3ef49be0cae05dfee3d`
- StaticClothIrradiance SHA：`d5da3e35434c19cc25d6df544f911ccba2c852d0533ae11727c7aca5658913a3`
- 固定模型资产 SHA：`73e43df002f07637656b767fdc105033d10f0d764f6d91aa7a5276cf1c885fb6`
- rail bin SHA：`38d7ee09f09888a38198c0e3e18e83331124cda76100987ff225c06c1c925375`
- tests.log SHA：`e4bdaa76e0000692243765b64fa01f1ee36fac450008cabc669534a9fbbc6176`
- snapshot-manifest.json SHA：`44c893251f96a9c48f0301913acc793bcd71976dc1c857e7fe25c0784d6224ee`
- tests.command.json SHA：`f729ca5216fad414a483a05b21ffffb0e841840da43c6742028ba0b8e1dfad5c`

## 已授权夹具修订（待中央执行）

已在 d04c 独立树仅改 `ClothAppearanceTests.testRailAppearanceSurvivesMaterialLifecycles` 与 `CryptoKit` import。没有改生产。恢复原函数并移除 import 后精确重现上一交接测试 SHA `6871e722c85b8a381514c15019e3e96562967457b5355bfba19958b4bc0d2b21`，证明其他测试内容未变；其余 6 个已交接源文件 SHA 保持。

- 先验证 Bundle 实际模型文件的完整 filename:SHA、ModelAssetTrial.identity、emitter SHA、rail bin 的 2 MiB 大小与 SHA；这些断言在能力两分支都执行，资源错误不会被降为 fallback 成功。
- 预期只取自实际 `MTLDevice.supports32BitFloatFiltering` 和固定生命周期类型；不读取“是否装成功”决定预期，不 skip。
- 支持路径保留 attenuation/finish/UV 恰好一次、纹理存在/1024×512/r32Float，并增加 declaration 恰好一次。
- 不支持路径严格断言三段与 declaration 为 0、原始 KVC binding 本身 nil、整个 source 不残留 bedRailVisibility、geometry 不残留 railUVWorld。所有 liveReference 阶段还验证基础 cloth shader 的 body、emission/diffuse 写段各一次及 physicallyBased；空 shader 不可过。用验证过的正确 emitter 直接调用 texture 也必须抛 unsupportedContract。
- 保留 reflection/legacy 无 rail、新球扩容/复制、颜色与 room 重装全部阶段；16 阶段按名称记录。`rail-lifecycle-capability-and-stages` JSON 附件含 device name/registry/capability、资源身份、每阶段/材质的标记次数、binding/texture、尺寸/格式与 surface SHA。

已执行 `xcrun swiftc -frontend -parse -D DEBUG CuePhysTests/ClothAppearanceTests.swift` 和不加 DEBUG 的 parse，均 exit 0；`git diff --check` 通过。**parse 只证明语法，不是类型检查、构建或运行通过**。由主控用同一修订测试分别跑冻结改前与候选，支持能力分支仍须在支持设备验收。

新测试文件 SHA：`4f825e05f0ec7a06f988cf99a8f37664de7040a080f2046aa0a50f01e6cc2c03`。已同步 `R1b-TESTS.json` 的测试身份与本次修订元数据。主树 R1b 测试里另有主控追加的工作量输出，集成时仅合并本函数/import，保留主控输出；本树整文件 SHA 不代表主树合并后的最终 SHA。
