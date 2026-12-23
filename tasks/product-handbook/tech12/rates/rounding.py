#!/usr/bin/env python3
"""Exercise the production Swift enum against an independent small-integer oracle."""
from pathlib import Path
import hashlib, subprocess, sys, tempfile
p=Path(sys.argv[1]) / "CuePhys/Data/Services/StatisticsInsights.swift"
a=p.read_text()
enum=a[a.index('enum TrainingSuccessRate {'):].split('\n}',1)[0]+'\n}\n'
print("source",hashlib.sha256(p.read_bytes()).hexdigest(),"enum",hashlib.sha256(enum.encode()).hexdigest(),flush=True)
oracle=r"""
var comparisons = 0, ties = 0
for t in 1...1000 {
    for m in 0...t {
        let received = TrainingSuccessRate.percent(made:m,target:t)
        let expected = (200 * m + t) / (2 * t)
        precondition(received == expected, "\(m)/\(t): \(String(describing: received)) != \(expected)")
        comparisons += 1
        if (m * 200) % (2 * t) == t { ties += 1 }
    }
}
print("comparisons", comparisons, "half points", ties, "mismatches", 0)
for (m,t) in [(4,155),(4,105),(4,15),(23,40),(1,200),(1,201),(29,100),(199,200),(0,0)] {
    print("\(m)/\(t)",TrainingSuccessRate.percent(made:m,target:t).map { "\($0)%" } ?? "nil")
}
"""
with tempfile.TemporaryDirectory(prefix='cuephys-rate-') as cache:
    subprocess.run(['xcrun','swift','-module-cache-path',cache,'-'],input=enum+oracle,text=True,check=True)
