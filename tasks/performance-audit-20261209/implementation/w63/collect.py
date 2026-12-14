"""Recover the final device-side snapshot when the polling window closes before the last rest tick.
Read-only within the app, including when Instruments has already closed the process.
"""
from pathlib import Path
import sys,json,subprocess,os
import xml.etree.ElementTree as ET
folder=Path(sys.argv[1]).resolve()
dest=Path(sys.argv[2]).resolve()
source=Path(__file__).resolve().parent
manifest=json.loads((folder/'record.json').read_text())['cmd']
udid=manifest[manifest.index('--device')+1];bundle=manifest[manifest.index('--')+1]
assert bundle=='com.youbilliards.w63power'
def pull(item,dst):
    assert not dst.exists()
    subprocess.run(['xcrun','devicectl','device','copy','from','--device',udid,'--domain-type','appDataContainer','--domain-identifier',bundle,'--source','Documents/'+item,'--destination',str(dst),'--timeout','90'],check=True)
state=folder/'state.json'
if not state.exists():pull('W51/direct.json',state)
s=json.loads(state.read_text())
if not (folder/'raw').exists():pull('W63',folder/'raw')
paths=list((folder/'raw').glob('block-*.json'))
print('status',s['pid'],s['status'],len(paths),'batches')
assert s['records']==len(paths)
assert not s['storageError']
if not (folder/'toc.xml').exists():
    subprocess.run(['xcrun','xctrace','export','--input',folder/'power.trace','--toc','--output',folder/'toc.xml'],env=dict(os.environ,LIBDISPATCH_COOPERATIVE_POOL_STRICT='1'),check=True)
toc=ET.parse(folder/'toc.xml')
assert int(toc.find('.//target/process').get('pid'))==s['pid']
subprocess.run([sys.executable,'-B',source/'export.py',folder,'SystemPowerLevel','ProcessSubsystemPowerImpact','device-thermal-state-intervals','DeviceChargingState','DisplayBrightnessLevel'],check=True)
subprocess.run([sys.executable,'-B',source/'frames.py',folder,dest],check=True)
