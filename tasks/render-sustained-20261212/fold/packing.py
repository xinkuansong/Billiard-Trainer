from pathlib import Path
import os,subprocess
here=Path(__file__).resolve().parent
work=Path(os.environ['QIUJI_TEST_WORK'])
subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',here/'packing.swift','-o',work/'probe'],check=True)
subprocess.run([work/'probe',here/'packing.swift'],check=True)
