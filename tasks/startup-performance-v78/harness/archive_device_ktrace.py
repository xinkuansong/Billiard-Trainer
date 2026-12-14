#!/usr/bin/env python3
from pathlib import Path
import json,gzip,hashlib,subprocess,shutil,os
import argparse
parser=argparse.ArgumentParser(description='Losslessly archive PID/path/time-matched, closed Instruments temporary files.')
parser.add_argument('--inventory',type=Path,required=True)
parser.add_argument('--report',type=Path,required=True)
parser.add_argument('--directory',type=Path,required=True)
args=parser.parse_args()
assert not args.report.exists(), 'Keep prior evidence; use a new report path'
items=json.loads(args.inventory.read_text());dest=args.directory;dest.mkdir(mode=0o700,exist_ok=True);report=[]
assert all(x['exactProcessNamePIDFound'] and x['installedPathFound'] and x['openHandles']==0 for x in items)

for item in items:
 source=Path(item['file']);target=dest/(source.name+'.gz');assert not target.exists();before=source.stat();assert before.st_size==item['bytes']
 check=subprocess.run(['lsof','-nP',str(source)],capture_output=True);assert check.returncode==1 and not check.stdout and not check.stderr
 first=hashlib.sha256();count=0
 with source.open('rb') as src,gzip.open(target,'xb',compresslevel=1) as out:
  while data:=src.read(4*1024**2):first.update(data);out.write(data);count+=len(data)
 with target.open('rb') as archived:os.fsync(archived.fileno())
 second=hashlib.sha256();restored=0
 with gzip.open(target,'rb') as src:
  while data:=src.read(4*1024**2):second.update(data);restored+=len(data)
 assert restored==count==before.st_size and first.digest()==second.digest()
 after=source.stat();assert (before.st_size,before.st_mtime_ns,before.st_ino)==(after.st_size,after.st_mtime_ns,after.st_ino)
 check=subprocess.run(['lsof','-nP',str(source)],capture_output=True);assert check.returncode==1 and not check.stdout and not check.stderr
 item.update({'archive':str(target),'uncompressedSHA256':first.hexdigest(),'compressedBytes':target.stat().st_size,'roundTripExact':True})
 report.append(item);args.report.write_text(json.dumps(report,indent=2));source.unlink();item['temporaryRemoved']=True;args.report.write_text(json.dumps(report,indent=2));print(source.name,'savedMiB',round((count-target.stat().st_size)/1024**2,1),flush=True)
print('freeGiB',shutil.disk_usage(dest).free/1024**3,flush=True)
