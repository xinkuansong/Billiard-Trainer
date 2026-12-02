# 启动页进度行底部适配（DR-485 r2）

用户依据小屏原生图画线，要求将进度条和百分比移至接近屏幕底部，并查看不同设备。以Orchestrator/SwiftUI Developer执行：原中央组合保持，进度行独立锚定内容安全区底部上32pt（20pt行中心距安全区底边42pt）；避免Home indicator。用户图SE无底部安全区，目标约距屏底42pt。

本轮只改IntroWelcomeView的overlay附着位置及padding；真实进度、Q淡入和路由不变。用既有真实内容暂挂用例核底部位置、居中、与标语不重叠和正常进入；iPad增加横屏启动截图。待验范围：SE3、iPhone16ProMax、iPadPro13横竖，iOS26.3.1；不等同真机/全App回归。三台均使用fleet共享核心、同一冻结源和构建，串行取证；原有人工专用标准手机/iPad11现场保留。

完成：同一冻结源构建成功，SE3/Pro Max各1项、iPad横竖2项，4/4定向UI通过、0失败、0跳过。iPad屏幕级补取证重复2/2通过。三种设备均iOS26.3.1，未安装真机、未做全App回归。

| 原生窗口 | 进度行中心距物理底边 | 结果 |
|---|---:|---|
| SE3 375×667 | 42pt | 红线位置附近、居中，加载后进入首页 |
| Pro Max 440×956 | 76pt（含底部安全区） | 居中，避开手势区域 |
| iPad竖屏 1032×1376 | 62pt | 无遮挡/重叠 |
| iPad横屏 1376×1032 | 62pt | 无遮挡/重叠 |

Q/标题/标语保留中央组合；SE旧新截图品牌区域(0,300,750,920)逐像素比对无变化。四张原图均已目视复核；75%对应真实准备项3/4，测试仅延迟真实内容任务，不注入百分比。

证据：`output/startup-progress-20261130/bottom-r7/`：compact.png、large.png、pad-portrait.png、pad-landscape.png，以及summary、AX矩形、源文件和二进制SHA256。初次XCTest app.screenshot横屏保留了竖屏裁切框，不能作为验收；已保留pad-landscape-app-crop.png。补用simctl屏幕级原图display-016（2752×2064）确认实际横屏正常，未改图修补布局。

冻结源run：42a780a27a334dcea76435ce55fd0812；snapshot=e17e1a7aa08a1a417ff93ef2a52e5a11f04e1a79d721bba171f97ce99dd65c99。
构建run：c78378307326443e870393d5e3b95c63。
设备run：SE 1f2b9163bb5144548b2426a49bcdf674、Pro Max b12270f6ffb94e9a84477a9c078dd864、iPad ce49f6f0a5ce490d900c3c1942de05fd；屏幕补证e7c329c711b5413c91d1bde6e3178e42。所有原始xcresult/log位于各run的evidence，构建后两个相关Swift源与冻结副本一致。

收尾：三台测试结束均shutdown并释放租约；屏幕补证工作区已自动回收，其他五个自有工作区完成审查后通过生命周期complete回收，原始证据保留。没有擦除模拟器、操作其他任务评审设备或发布。


## DR-485 r3：用户反馈轨道过短与本体偏左

r2的整组居中无法满足用户明确的轨道本体居中；改为窗口56%宽、上限360pt，两侧百分比等宽槽。SE轨道210pt（原144pt），Pro Max246.4pt，iPad360pt；底部位置不变。startup.progress测量对象改为轨道，补宽度/边距断言；仍实测真实加载状态与完成进入。完成：本轮新冻结源24167d5222863ed3ece2d204a4d09cc3dbca0f5e95a7bfc35b77e476f540b353构建成功（exit0）。SE与Pro Max各1/1，iPad横竖2/2，全部0失败/0跳过；测量对象为轨道自身。原生AX实测：SE x82.5/宽210/中心187.5，Pro Max x96.667/宽246.667/中心220，iPad竖x336/宽360/中心516，横x508/宽360/中心688（单位pt，均与窗口中线一致）；底部距离保持原合同。

四种布局截图已逐张目视：条变长、本体居中、百分比右侧完整且不挤出屏幕。SE品牌区逐像素与r7相同。75%为实际准备项3/4，加载完成进入首页及切Tab不再出现遮罩仍通过。完整App/真机/旧Runtime不在本轮验证范围。

本轮证据：`output/startup-progress-20261130/centered-r8/`，四张原图、device-comparison.png、summary/manifest、verified-inputs.json；横屏使用屏幕级原图display-015，未用XCTest app.screenshot裁切图作结论。

生命周期run：source b7226c9fb80c468f8c402d2a72846224、build b3823cc85d4f4b6189067b4d3de0f529、SE bf653ea320f5422c8f702e9692dd8c4e、Pro Max 3246248afe7b4a2baa2bc96378ad468e、iPad 4eef7fea5310436abee21a50ccabe7be。各run/evidence保留原始日志/xcresult。测试work自动回收，源/构建work通过生命周期complete收尾；三台shutdown并归还租约，未擦除设备、未动真机。
