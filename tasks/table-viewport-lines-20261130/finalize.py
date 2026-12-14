from pathlib import Path
import json
r=Path(__file__).resolve().parents[2];t=Path(__file__).resolve().parent
for name,count in [('pad-r5',4),('phone-r5',2)]:
 d=json.loads((t/(name+'-summary.json')).read_text());assert d['passedTests']==count and d['failedTests']==0 and d['skippedTests']==0,(name,d)
p=t/'RESULTS.md';s=p.read_text();intro='''
## 完成结果

两项原问题及同类页面已修复，教学延长线保留。额外闭合截图巡检发现的iPad竖屏3D→2D返回方向问题。验证为隔离快照的定向模拟器回归，不是全App／真机／发布验收。

|验证|实际结果|覆盖|
|---|---|---|
|r2逻辑／几何|12/12通过|普通线端点、教学延长、缩放／焦点／平移／复位|
|r2标准手机|10/11 UI通过；三球入场点击失败另行处理|11页原始尝试，失败证据保留|
|r2紧凑手机|3/3通过|瞄准点、多球、分离角及复位|
|r5 iPad最终版|4/4通过|分离角横屏＋分离角／角度／多球竖屏；真实长轴及模式往返|
|r5标准手机最终补验|2/2通过|三球、分离角；等待实际方向后入场、缩放／复位／模式往返|

失败轮次没有改记为成功；r2 iPad 4/4自动断言的视觉漏检已补断言并在r5复验。最终r5只在已通过的r2基础增加共享宿主投影归一及测试入场同步；r4隔离快照带入部分并发依赖导致构建失败，原件保留，r5已剔除该非本轮片段；进球线及其他9个生产文件与r2相同。原始xcresult、截图、几何JSON、源码清单及收据均随本记录保存。

'''
s=s.replace('\n## 实现\n',intro+'## 实现\n',1).replace('## 验证进行中','## 验证计划与历史过程',1)
s=s.replace('紧凑手机、iPad横竖屏和截图目视待执行。真机及用户观感待复验。','初始计划：紧凑手机、iPad横竖屏和截图目视；最终结果以上表为准。真机及用户观感尚未复验。')
s=s.replace('### 紧凑手机补验（回传中）','### 紧凑手机补验（已回传）')
s+='\n最终源码归属核查见`final-source-verification.json`；本轮10个生产文件的文件或所改区域、2个测试类均与最终隔离快照一致，并发改动保留。临时构建／测试设备按队列与生命周期规则收尾，原始证据保留。\n'
p.write_text(s)
p=r/'tasks/PROGRESS.md';s=p.read_text();lines=s.splitlines(True);prefix='2026-11-30 进球线与2D缩放';matched=[i for i,l in enumerate(lines) if l.startswith(prefix)];assert len(matched)==1
lines[matched[0]]='2026-11-30 进球线与2D缩放✅DR-484：四个普通练习线段止于目标球，教学延长保留；11页中央2D缩放统一，竖屏返回方向补齐。12项逻辑/几何、最终iPad4项及手机2项通过，紧凑手机3项通过；失败历史及真机边界见[记录](table-viewport-lines-20261130/RESULTS.md)。\n';p.write_text(''.join(lines))
p=r/'docs/design/table-pages/变更与来源.md';s=p.read_text();s=s.replace('，测试进行中不等于完成验收。','；定向模拟器回归已完成，真机及全App验收不在本轮结论内。');p.write_text(s)
print('Final results and only this task progress entry updated from checked summaries.')
