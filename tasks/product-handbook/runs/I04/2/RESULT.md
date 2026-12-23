# I04 · 第二代 · 独立静态盘点（待主控接收）

实际命令 `python3 -IB scripts/handbook/surfaces.py --inventory I04` 退出 0，原始输出 inventory.json，stderr.log 为空。输入 4651 个摘要。按 21 个族（2 个运行规则族）登记 4538 文件，其中 1381 映射、3157 排除，必需目录缺失 0；families.tsv 给各族分母。非 I04 归属详见 handoff.tsv，唯一未归属 SequenceReplay 为空目录，尚需确认用途。

## 原件交叉核对

- `find CuePhys/Resources/DrillTutorials -type f` 1842，`find CuePhys/Resources/TutorialFigures -type f` 704 与采集一致。704 发布图有母版对应，1138 其他母版。原始结果中引用缺图、无引用发布图、发布图缺清单、清单多余、母版缺失均 0。其余母版保留历史和待归属，不判可删除。
- `project.yml#L94-L98` 排除母版、视频及发布图自动源扫描；`project.yml#L160-L168` 显式加发布 HEIC 目录。`CuePhys.xcodeproj/project.pbxproj#L5050` 主目标资源 phase 有 TutorialFigures，母版目录名称没有 Resources phase 项。项目注释内历史数量并非当前分母。需正式包验证内容。
- `project.yml#L78-L79` 排除退役模型，`CuePhys.xcodeproj/project.pbxproj#L5008` 生产桌体名虽 Trial 前缀仍在资源 phase；两生产模型的实际 SHA 对照成功。详 `inventory.json` 的身份与打包证据。
- `project.yml#L150-L176` 示范旧视频与逐帧预览排除，品牌影片另有 `project.yml#L144-L146`；资产存在、工程映射和实际播放均是独立验证阶段。

## 尚待覆盖

全量文件清单、摘要、工程引用、精讲消费者在原始 JSON。其他资源族现有消费路径是族级线索，动态资源名、源 Blender 工程、球桌/球房烘焙派生责任、逐件视听授权、实际包清单、设备显示播放未逐件验。尤其资产目录以外的项目设计和媒体母版在本次分母外，需后续分片补查，不能据 4538 文件判全册完成。权属及设备何时达标交原专项复核。

## B02 合同检查

独立调用 surfaces.entries 时本域返回 21 张卡，已有非空 claims 的卡 0 张。采集器作者须补齐或确认新代实现，主控收件前须复验状态及跨域关联。INPUT.tsv 的全量摘要重读无漂移（见 selftest.log）。
