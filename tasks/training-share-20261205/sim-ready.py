"""Wait for the leased simulator's SpringBoard before installing UI runners."""
import os, subprocess, sys

device = sys.argv[1]
assert os.environ.get('QIUJI_SIMULATOR_LEASE_TOKEN'), 'Acquire a simulator lease first'
subprocess.run(['xcrun', 'simctl', 'boot', device], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
subprocess.run(['xcrun', 'simctl', 'bootstatus', device, '-b'], check=True)
try:
    subprocess.run(sys.argv[2:], check=True)
finally:
    subprocess.run(['xcrun', 'simctl', 'shutdown', device], check=True)
