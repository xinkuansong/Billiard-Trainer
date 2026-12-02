# 静止按住瞄准特写审查（2026-12-03）

结论：定向验证通过。iPhone17Pro/iOS26.2原生触摸拖动后保持8秒，第2/5秒全屏原图均在松手前完成采集。开启场景16帧持续显示，关闭场景4帧无特写；松手后收起由原生断言确认。原图不经裁切或合成。

|场景|第2秒|第5秒|核对结果|
|---|---|---|---|
|bank-3D-3|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/20E712D5-6EC3-4B7D-9ECE-C1BC9C330827.png)|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/17C561D1-44A1-4806-8390-87101451EB7E.png)|均显示特写；两帧SHA256相同|
|bank-2D-3|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/078C2FE2-324C-413A-8364-C01E91461750.png)|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/250B8AC6-FD48-42EB-B7BB-145715FEED31.png)|均显示特写|
|defense-3D|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/98BAB1C7-02CA-46BD-BD5C-22103683334D.png)|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/CB8E0137-C61D-4970-8F44-21A6D8AF8013.png)|均显示特写；两帧SHA256相同|
|defense-2D|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/52569DFC-416E-4BB5-9BBF-1A2F17E08970.png)|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/B9836AB8-C34A-4C3C-972A-62DD47CDE721.png)|均显示特写|
|3D准度-closeup|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/16A22677-1A62-4ED4-B63C-923C79733915.png)|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/03A4D579-5129-4E0D-9937-AEDCCDCD2756.png)|均显示特写；两帧SHA256相同|
|2D准度-closeup|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/8FA2969D-2609-48B3-9D7D-B9A3727D38D4.png)|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/D1DBBB0E-72F8-4F38-BE1E-032D2E5AAAC3.png)|均显示特写|
|jumpPractice-closeup-false|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/671EBAFC-1F14-4AD8-9F3F-C97E4CC0C891.png)|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/D04DE530-31A6-49E6-BC80-723111E3DA5B.png)|均无特写（开关关闭）；两帧SHA256相同|
|jumpPractice-closeup-true|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/A329ACE4-8D1B-46BC-99DB-2D2350ACEB57.png)|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/918C7D78-DF38-446C-A43A-5E556AEEEFE4.png)|均显示特写|
|massePractice-closeup-false|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/6CBB3B0B-8D79-4DA1-8AF5-6BF4B0030BBD.png)|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/AA4CAF43-5FFA-4AAA-9BEA-D4D90FF07CB9.png)|均无特写（开关关闭）；两帧SHA256相同|
|massePractice-closeup-true|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/BA031839-C484-4B59-82E4-DEF0F93C1FE6.png)|[原图](../../output/held-input-autosave-20261203/after-r2/attachments/A3455B11-19BC-45C6-B6B2-2C9DCF06A1CB.png)|均显示特写|

共20帧，15张不同原图逐张目视，另5张经完整文件哈希确认与已审帧一致。截图附件写入时间可能在触摸结束后批量记录，采集时点以测试helper的2/5秒调度和完成早于8秒的断言为依据。

对应共享TP10/11/13/23/25/35局部影响项；力度与打点的保存竞争和最终值通过真实ViewModel落库测试验证，未额外宣称其真机手势验收。iPad、iOS17、真机与整页视觉矩阵未覆盖。[实现与测试记录](../table-page-adaptation/HELD-INPUT-AUTOSAVE-20261203.md)。
