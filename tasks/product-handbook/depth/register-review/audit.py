"""Run from repository root with python3 -B. Default is read-only."""
import csv
import sys
from collections import defaultdict
from pathlib import Path
from collections import Counter
import json,re
p=Path("docs/handbook/assessments/register.json")
a=json.loads(p.read_text())
b=json.loads(Path("docs/handbook/editions/ae24019eecf6b5304a76/handbook.json").read_text())["items"]
h=[(i["id"],c["sources"][0],c["value"]) for i in b if i["id"] in a and i["id"].startswith("archive.") for c in i["claims"]]
m=[(k,r,v) for k,r,v in h if "归档提及" in v]
cache={}
def line(r):
 f,n=r.split("#L")
 if f not in cache:cache[f]=Path(f).read_text().splitlines()
 return cache[f][int(n.split("-")[0])-1]

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "register"))
import check_register as sol
from handbook import kb
paths = dict(I="tasks/IMPLEMENTATION-LOG.md", F="tasks/FAILURE-LOG.md",
             C="CuePhys/Core/Components/BTPressableStyle.swift", P="tasks/phases/P2-data-layer.md")
def expand(x):
    return paths[x[0]]+"#L"+x[1:].replace("-", "-L")

notes = """353 I1877-1881 实施DR-011，动作库按训记参照改版。
1982 I2093-2098 实施DR-014，收紧全局字号密度。
1338 I2470-2475 实施DR-022，测验复用导航状态组件，无副行时仅留标题。
1333 I2455-2462 实施DR-023，将相同动效参数收进共享常量。
1322 I2444-2450 DR-024用确定近景进场替代v5机位约定。
1321 I1756-1761 DR-025只为分离角图谱的八色板豁免通用线色规则。
1300 I1717-1722 v18暂缓时沿用DR-027防穿模，未承诺所有打点都能摆杆。
1299 I1703-1709 v19实施DR-028，统一球杆显隐和运杆转回放时机。
1298 I1693-1698 v20实施DR-029加塞吃库图谱并接学习入口。
1286 I1680-1686 v21总结合并记述DR-030学习入口指向c073。
1288 I1680-1686 W5是同一DR-030的接线批次，两个学习页共用c073目标。
1241 I1233-1237 v29回述v28试打序列控制DR-061已合并，未新增一套播放控制。
1234 I1218-1225,I1203-1210 DR-062区分走位链与独立阶梯，DR-063二审把纯数值力度改为定性词为主，方位改按竖屏。
1225 I1203-1210 W13复用DR-063的竖屏袋名和定性杆法。
1222 I1178-1187 DR-064首轮是T03、T08专用组件试点，配图与组件清单后由实施日志FL-028返工覆盖。
1218 I1162-1171 DR-065的v32.2修订以12张直达卡替代单卡索引。
956 I2637-2649,I2730-2732 DR-095将课程进度移到右侧，后续细化位置和进度线。
954 I2651-2659 DR-096统一Pro角标与权益显示，局部检查未覆盖真实交易。
965 I2746-2749,I2755-2758,I2767-2770,I2779-2782,I2786-2789,I2793-2797,F1220-1232,I2798-2809,I2810-2820 v54实施DR-104/105标题折叠与独立明细、107/108排序摘要与按日编号。109/110逐动作入口排版遭FL-054视觉打回，111/112调整图列、防重与分隔点，113另定模版分列和整次计数。
876 I2831-2844 同行并记两项实施，DR-115直达首页并单独选择云同步，DR-116另改我的菜单图标。
28 I2888-2892 训练页复用记录页DR-122分段图标样式，文档和铅笔是训练页选图。
944 I3960-3964,F1315-1319,I3973-3979,I3493-3499,I3563,I3573,I3591,I3626,I3640,I3649,I3684,I3705,I3737,I3752,I3758,I3764,I3770,I3778,I3784,I3791,I3797,I3803,I3809,I3815,I3822,I3829,I3836,I3843,I3849,I3856,I3864,I3872,I3880,I3888,I3895,I3903 v63并记DR-241回放收尾、FL-067补球修复和DR-243落袋提示。DR-184分离捕获与运动，185–212仅为探索区间，含199接触舍入、201求根界、206袋几何，194–196、200、209属外观。213–215实施软袋收集，216–221处理碰撞、材料和支撑，222–227统一预测、早停和准备数据复用，228–233逐路检查结果，234切换默认入口，235仍是残差候选。
866 I4237-4240,I4246-4249,I4256-4259,I4267-4274,I4283-4292,I4299 DR-276补自旋尾段，277淘汰候选，278/279修近袋误差界。FL-070指出选择性兼容测试不足，DR-281修台面误捕获并复验。
833 I4397-4400,I4422-4427 DR-294脚本落位被指出穿模和慢落，DR-297改按真实袋壁接触。
831 I4422-4425,I4439-4444 DR-298接替DR-297的落位方案，穿底环后沿支架滚至挡头。
829 I4397-4409,I4439-4442,I4457-4463 DR-298实看暴露跨杆消失，DR-299补DR-294未做的支架驻留，保留回桌移除及满链先进先出。
825 I4491-4496,I4506-4510 DR-302以球房探针替代解析反射，DR-303追加按高度淡出台呢染色。
616 I6949-6954 DR-443将两球首、次袋改蓝绿常亮，区别于准度和分离角的三秒提示。
1913 I7129-7134 DR-453修共享2D手势入口，以起点是否在桌内决定准入。
1366 C5-7,F688-694 按压组件明写FL-004沿用plain无着色约束，排除失败日志同号的动作搜索问题。
1477 F765-767,F776-778,F787-789,F798-800 UI审查汇总FL-011至014台呢、标题、空状态和订阅价格问题，未将占位内容计入修复。
1480 F810-816 FL-015追溯基础功图标爆框到重复缩放。
1479 F821-827 QA-P9补FL-016几何角度训练免费次数拦截。
1453 F843-851,F865-871 矩阵沿用FL-018越界保护，另发现FL-020直球解允许母球先吃库。
1451 F865-874 第三梯队继续处理FL-020并列解受无序遍历影响的问题。
1414 F906-912 重叠标注验收发现FL-024，虚线相位推进停滞导致死循环。
1324 F926-932 v11 Y1按FL-026返工三种瞄准方法的定义。
1216 F937-945 v33援引FL-027保留袋口失败基线，仅复用禁止为测试造特例的原则。
1242 F944-945,I2412 v29复用FL-027先核断言前提的要求，保留裸构造默认值测试。
1221 I957-963,F947-949 v30风格与缺图打回对应实施日志FL-028，排除失败日志同号的v23放大镜。
1198 I913-924 v36借FL-029提示保存错误被吞的风险，原案是动作解码，未据此证明同步已修。
1207 I937-939,P324-326,F944-945 v31收尾落实FL-029同步门禁并依FL-027保留既有失败。
1209 I937-939,P324-326 内容批按FL-029第三条标出副分类校验盲区，属于后续门禁要求。
1210 I913-924,I934-939,F944-945 W0沿用FL-029处理静默解码，按FL-027保留袋口失败。
1204 I862-866,F983-985 v34仅把T01配图FL-030列作工作区隔离原因，排除失败日志同号的签名配置问题。
980 F1003-1006,F1014-1017,F1025-1028,F1036-1039,I847-849,I838-840,I829-831 v50按失败日志FL-031至034修SceneKit面数、迁移、未托管关系与截图基线，排除实施日志同号的包体、精讲及最小化问题。
1024 I829-834,F1025-1028 记分页最小化返工对应实施日志FL-033，排除v50的iOS17关系图。
884 F1091,F1101,F1112,F1121,F1129,F1141,F1148,I2583,F1166,I2600,F1187,I2622,I2661,I2673,F1201,I2689,I2697,I2736,I2709,I2716,F1208,F1216,I2739,I2760,I2790 v57复验FL-039至045的点按、取证、宿主与标题问题，FL-048隔离虚拟身份。DR-090收紧球库，DR-092自动取景与FL-051后续方案均撤回。DR-093右移次数，097改记分键，098/099调整输入确认与心得，FL-052补收键盘入口。100恢复球形进度，101处理未开始退出，102自动编号并追查FL-053字号环境，103按来源命名，106由28缩至24pt。
1712 F1372-1377 FL-078纠正切点参照，虚线过切点并平行白色瞄准线。
118 F1379-1385 FL-079用长程探针区分滑动和滚动，替代单一短程减速度外推。
1766 F1421,F1429,F1437,F1445,I4887,F1468,I4898,I4912,I4907 每日清台汇总FL-084至087结果栏、锚点、遮挡和重开修复。DR-330提示分层经FL-090撤占位恢复桌面，331调整眼位，332改球库和连续上手，333统一打点盘几何。
803 F1453-1459 FL-088补验低机位内壁，按反馈加粗皮革颗粒。
899 F1461-1466 V015按FL-089隔离旧配色并重导。
1740 F1717-1722 中袋篇依FL-113修正拼接缝截断三条管道线。
673 F2430-2436,I6589-6590 R08进度引用FL-181自定义按键返工，当时3D失败、平板未验，未声称已关闭。
437 F2470-2475 FL-184返修选档按钮，去符号并减弱底框，仍待复阅。
1771 F2592-2598 两球走位按FL-202处理小屏信息容量和冗余球库。
1876 I6972-6979 FL-213改同组不放回抽取，第三球固定黑八。
501 I7182-7187 FL-232将观察库次接入判题，保留首答和历史。
3 F2908-2914 离线防守按FL-247复核联合遮挡分类并补题，未接入App。
1995 F2937-2943 防守补搜修复FL-250启动脚本同名递归，题量另属批量结果。
364 F3148-3154 v66引用FL-276说明扎杆与跳球共享接线和整页验收缺口，范围收至3D。
2135 F3158-3164,F3185-3190 v67的FL-277是采集夹具返工，含拖动误抓球、漏跑选择器和菜单误选球，原失败留存。
2236 F3386,F3401,F3408,F3415 v79.2按FL-315、317、318、319分别追溯入场取景、轨迹悬空、来源遮挡、显式换维。""".splitlines()
assert len(m)==len(notes)==64 and len(set(k for k,r,v in m))==43
links=defaultdict(list)
for (k,r,v),note in zip(m,notes):
    n,refs,msg=note.split(" ",2)
    assert r.endswith("#L"+n) and all(x in line(r) for x in re.findall(r"(?:DR|FL)-\d+",v))
    targets=list(map(expand,refs.split(",")))
    raw="\n".join("\n".join(sol.raw_lines(t,cache)) for t in targets)
    assert set(re.findall(r"(?:DR|FL)-\d+",v)) <= set(re.findall(r"(?:DR|FL)-\d+",raw)), (n,v)
    links[k].append((r,msg,targets))

selected={i["id"]:i for i in b if i["state"]=="待核" and i["id"].startswith(("archive.","inventory.market."))}
assert selected.keys()==a.keys() and len(a)==508
index={ref:(codes,label,kind,title) for codes,label,kind,title,ref in sol.scan(Path.cwd())}
assert len(h)==len(set(r for k,r,v in h))==2894
with open(sol.MARKETS) as f:
    rows=list(csv.DictReader(f,delimiter="\t"))
markets={row["地区代码"]:(j,row) for j,row in enumerate(rows,2)}
assert len(rows)==len(markets)==175
assert {k for k in a if k.startswith("inventory.")}=={"inventory.market."+c.lower() for c in markets}|{"inventory.market.policy"}
out={}
for k,i in selected.items():
    if k.startswith("archive."):
        old=sol.check_history(i,index,cache)
        assert (old["result"]=="pending") == (k in links)
        if k in links:
            base=old["finding"].split("证据支持")[0]
            refs=old["evidence"].copy()
            for r,msg,targets in links[k]:
                base+="归档"+r.split("#")[1]+"　"+msg
                refs.extend(targets)
            base+="以上仅核历史关联，当前实现和验收须另查。"
            new=sol.assessment("checked","历史定位",base,refs)
        else:
            new=old
    elif k.endswith(".policy"):
        old=new=sol.check_policy(i,markets,cache)
        assert all(s in i["summary"] for s in ("175个地区","暂缓6个","依据不足21个","148个逐项","没有正式批准市场"))
    else:
        old=new=sol.check_market(i,markets,cache)
        row=markets[k.split(".")[-1].upper()][1]
        assert all(row[x] in new["finding"] for x in ("地区代码","国家或地区","主要分组","当前流程评估","发行决定","开放前条件"))
    assert a[k] in (old,new),k
    assert not kb.SENSITIVE.search(json.dumps(new,ensure_ascii=False))
    for ref in new["evidence"]:
        assert kb.locate(ref)[1]>0
        sol.raw_lines(ref,cache)
    out[k]=new
assert len(out)==508 and all(x["result"]=="checked" and not x["owner"] and not x["gap"] for x in out.values())
if sys.argv[1:]==["--apply"]:
    assert json.loads(p.read_text())==a
    p.write_text(json.dumps(out,ensure_ascii=False,indent=2)+"\n")
assert json.loads(p.read_text())==out
print(len(out),len(h),len(links),len(m),len(set(r for x in out.values() for r in x["evidence"])))
print(Counter(row["当前流程评估"] for row in rows),Counter(row["发行决定"] for row in rows))
