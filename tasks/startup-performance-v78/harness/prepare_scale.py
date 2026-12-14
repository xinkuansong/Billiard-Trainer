#!/usr/bin/env python3
"""Extend only the isolated v76 fixture for v78 three-year and dense datasets."""
from pathlib import Path
import json,shutil
ROOT=Path(__file__).resolve().parents[3]
run=json.loads((ROOT/'tasks/startup-performance-v78/run.json').read_text()); source=Path(run['work'])/'native-source'
p=source/'CuePhys/App/TabPerformanceFixture.swift';s=p.read_text()
a='static let count = Int(ProcessInfo.processInfo.environment["V76_COUNT"] ?? "0") ?? 0';assert s.count(a)==1;s=s.replace(a,a+'\n    static let spanDays = Int(ProcessInfo.processInfo.environment["V78_SPAN_DAYS"] ?? "365") ?? 365')
s=s.replace('i*17 % 365', 'i*17 % spanDays').replace('count == 0 ? 0 : 365','count == 0 ? 0 : spanDays')
a='if i % 50 == 49 { try context.save(); await Task.yield() }';assert s.count(a)==1;s=s.replace(a,'''if i % 50 == 49 {
                try context.save()
                try JSONSerialization.data(withJSONObject:["phase":"generate","completed":i+1,"total":count]).write(to:root.appendingPathComponent("v78-progress.json"),options:.atomic)
                await Task.yield()
            }''')
p.write_text(s)
p=source/'CuePhys/App/TabPerformanceAuditFixture.swift';s=p.read_text()
a='try require(sessions.allSatisfy { $0.reportingDate >= Calendar.current.date(byAdding:.year,value:-1,to:Calendar.current.startOfDay(for:baseDate))! },"statisticsDateWindow")';assert s.count(a)==1
s=s.replace(a,'''var allMade: [String:Int] = [:], allTarget: [String:Int] = [:], allSets: [String:Int] = [:]
        var yearMade: [String:Int] = [:], yearTarget: [String:Int] = [:], yearSets: [String:Int] = [:]
        let yearStart = calendar.date(byAdding:.year,value:-1,to:calendar.startOfDay(for:baseDate))!
        for row in sessions where row.kind == "drill" {
            for entry in row.drillEntries {
                let category = stats.categoryMapping[entry.drillId] ?? "combined"
                for set in entry.sets {
                    allMade[category,default:0] += set.madeBalls; allTarget[category,default:0] += set.targetBalls; allSets[category,default:0] += 1
                    if row.reportingDate >= yearStart {
                        yearMade[category,default:0] += set.madeBalls; yearTarget[category,default:0] += set.targetBalls; yearSets[category,default:0] += 1
                    }
                }
            }
        }
        try require(allMade == expected.made && allTarget == expected.target && allSets == expected.setCounts,"allYearsGeneratedCategoryTotals")
        try require(Set(stats.categorySuccessRates.map(\\.id)) == Set(yearTarget.filter { $0.value > 0 }.keys),"yearCategoryMembership")''')
s=s.replace('category.made == expected.made[category.id,default:0] && category.target == expected.target[category.id,default:0] && category.totalSets == expected.setCounts[category.id,default:0]', 'category.made == yearMade[category.id,default:0] && category.target == yearTarget[category.id,default:0] && category.totalSets == yearSets[category.id,default:0]')
p.write_text(s)
for name in ['V78MixedReadAudit.swift']:
 shutil.copy2(ROOT/'tasks/startup-performance-v78/harness'/name,source/'CuePhys/App'/name)
shutil.copy2(ROOT/'tasks/startup-performance-v78/harness/V78ScaleReadTests.swift',source/'CuePhysUITests/V78ScaleReadTests.swift')
print(source)
