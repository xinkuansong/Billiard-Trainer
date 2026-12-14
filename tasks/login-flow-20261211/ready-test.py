"""Run inside a simulator lease; wait for SpringBoard before starting XCTest."""
import subprocess, sys
subprocess.run(['xcrun','simctl','bootstatus',sys.argv[1],'-b'],check=True)
raise SystemExit(subprocess.run(sys.argv[2:]).returncode)
