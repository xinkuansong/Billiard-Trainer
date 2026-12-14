#!/usr/bin/env python3
"""Read-only representative SQLite scan costs on frozen simulator databases.
These are executed SQLite query costs, not app query counts or device timings.
"""
import argparse,ctypes,json,pathlib,sqlite3,time
p=argparse.ArgumentParser();p.add_argument('stores',nargs='+');p.add_argument('--output',required=True);a=p.parse_args()
lib=ctypes.CDLL('/usr/lib/libsqlite3.dylib'); ptr=ctypes.c_void_p
lib.sqlite3_open_v2.argtypes=[ctypes.c_char_p,ctypes.POINTER(ptr),ctypes.c_int,ctypes.c_char_p]
lib.sqlite3_prepare_v2.argtypes=[ptr,ctypes.c_char_p,ctypes.c_int,ctypes.POINTER(ptr),ptr]
lib.sqlite3_step.argtypes=[ptr];lib.sqlite3_stmt_status.argtypes=[ptr,ctypes.c_int,ctypes.c_int]
lib.sqlite3_finalize.argtypes=[ptr];lib.sqlite3_close.argtypes=[ptr]
owner="ZOWNERKEY = 'account:v53-server-user'"
queries={
'pending_count':f"SELECT COUNT(*) FROM ZTRAININGREADRECORD WHERE {owner} AND ZSOURCEENTITY IN ('TrainingSession','AngleTestResult') AND (ZSTATE = 'pending' OR ZSUMMARYVERSION != 3)",
'pending_page':f"SELECT ZKEY,ZSOURCEID,ZSOURCEREVISION FROM ZTRAININGREADRECORD WHERE {owner} AND ZSOURCEENTITY IN ('TrainingSession','AngleTestResult') AND (ZSTATE = 'pending' OR ZSUMMARYVERSION != 3) ORDER BY ZSOURCEDATE DESC,ZKEY LIMIT 16",
'empty_pending_exists':f"SELECT Z_PK FROM ZTRAININGREADRECORD WHERE {owner} AND ZSOURCEENTITY='TrainingSession' AND ZSTATE='pending' LIMIT 1",
'discovery_first':f"SELECT ZID,ZKIND,ZDATE FROM ZTRAININGSESSION WHERE {owner} ORDER BY ZDATE LIMIT 32",
'discovery_tail':f"SELECT ZID,ZKIND,ZDATE FROM ZTRAININGSESSION WHERE {owner} ORDER BY ZDATE LIMIT 32 OFFSET 3000",
'read_first_page':f"SELECT ZKEY,ZSUMMARY FROM ZTRAININGREADRECORD WHERE {owner} AND ZSOURCEENTITY='TrainingSession' AND ZKEY > '' ORDER BY ZKEY LIMIT 128",
}
result={'scope':'representative read-only SQLite queries on frozen stores; not instrumented app query counts','stores':[]}
for name in a.stores:
 path=pathlib.Path(name).resolve();con=sqlite3.connect('file:'+str(path)+'?mode=ro',uri=True)
 versions=[x[0] for x in con.execute("SELECT DISTINCT ZSUMMARYVERSION FROM ZTRAININGREADRECORD")]
 # Match the actual fixture's persisted format, do not count all rows as outdated.
 version=max(versions) if versions else 3
 db=ptr();assert lib.sqlite3_open_v2(str(path).encode(),ctypes.byref(db),1,None)==0
 item={'path':str(path),'formatVersion':version,'sessions':con.execute('SELECT COUNT(*) FROM ZTRAININGSESSION').fetchone()[0],'summaries':con.execute('SELECT COUNT(*) FROM ZTRAININGREADRECORD').fetchone()[0],'queries':{}}
 for key,query in queries.items():
  query=query.replace('ZSUMMARYVERSION != 3','ZSUMMARYVERSION != '+str(version));statement=ptr()
  assert lib.sqlite3_prepare_v2(db,query.encode(),-1,ctypes.byref(statement),None)==0,(key,query)
  rows=0;begin=time.monotonic()
  while True:
   status=lib.sqlite3_step(statement)
   if status==101:break
   assert status==100,status
   rows+=1
  item['queries'][key]={'sql':query,'plan':con.execute('EXPLAIN QUERY PLAN '+query).fetchall(),'rowsReturned':rows,'fullScanSteps':lib.sqlite3_stmt_status(statement,1,0),'sorts':lib.sqlite3_stmt_status(statement,2,0),'vmSteps':lib.sqlite3_stmt_status(statement,4,0),'hostMilliseconds':(time.monotonic()-begin)*1000}
  lib.sqlite3_finalize(statement)
 lib.sqlite3_close(db);con.close();result['stores'].append(item)
pathlib.Path(a.output).write_text(json.dumps(result,indent=2))
for s in result['stores']:print(s['sessions'],{k:v['fullScanSteps'] for k,v in s['queries'].items()})
