from pathlib import Path
import json,hashlib,difflib
r=Path(__file__).resolve().parents[2];t=Path(__file__).resolve().parent;s=r/'tmp/viewport-lines-r1-source'
sha=lambda x:hashlib.sha256(x).hexdigest()
items=[]
for rel in json.loads((t/'before-sha256.json').read_text()):
 current=(r/rel).read_bytes(); frozen=(s/rel).read_bytes();before=(t/'before'/rel).read_text().splitlines(True);after=frozen.decode().splitlines(True)
 blocks=[''.join(after[j:k]) for tag,_,__,j,k in difflib.SequenceMatcher(a=before,b=after).get_opcodes() if tag in ('insert','replace') and k>j]
 checks=[b in current.decode() for b in blocks];assert blocks and all(checks),rel
 if rel.endswith('/AngleTrainingScene.swift'):assert 'usesFullWindowTableViewport' not in current.decode()
 items.append({'file':rel,'wholeFileMatches':current==frozen,'ownedChangedBlocks':len(blocks),'allOwnedChangedBlocksPresent':True,'workspaceSHA':sha(current),'snapshotSHA':sha(frozen)})
 if current!=frozen:
  out=t/'concurrent-deltas'/rel;out.parent.mkdir(parents=True,exist_ok=True);out.with_suffix('.diff').write_text(''.join(difflib.unified_diff(frozen.decode().splitlines(True),current.decode().splitlines(True),fromfile='snapshot/'+rel,tofile='workspace/'+rel)))
for rel,name,nextname in [('CuePhysTests/TrajectoryRendererTests.swift','final class PracticePottingLineTests','final class V75WidthTests'),('CuePhysUITests/TrainingViewMergeUITests.swift','final class TableViewportUITests',None)]:
 def selected(path):
  text=path.read_text();lo=text.index(name);hi=text.find(nextname,lo) if nextname else len(text)
  return text[lo:hi].strip()
 a=selected(r/rel);b=selected(s/rel);assert a==b,rel
 items.append({'file':rel,'class':name,'matches':True,'sha256':sha(a.encode())})
(t/'final-source-verification.json').write_text(json.dumps(items,indent=2));print('All task-owned changes in 10 production files and 2 regression classes match r5; concurrent file changes separately recorded and preserved.')
