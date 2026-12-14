from harness import *
import kernel
poses=['base','turn','low','high','rack','fp']
s=once(program(arms),'["high","rack","fp"]',json.dumps(poses))
inputs={}
for k in ['early','late']:
    inputs.update(json.loads((base/(k+'.json')).read_bytes())['inputs'])
src=kernel.driverSource.replace("['base','turn','low','high','rack']",repr(poses))
src=once(src,"json.loads(frozen(pose+'-time.json'))['images']['W']",repr({k:inputs[k]['images']['B'] for k in poses})+'[pose]')
kernel.driverSource=src.replace("else:raise RuntimeError('No quiet window')","else:(ev/'busy.txt').write_text('exploratory')")
trial(arms,s,381213)
