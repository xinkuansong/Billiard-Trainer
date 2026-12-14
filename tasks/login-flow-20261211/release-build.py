import argparse,json,subprocess
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--work',required=True);p.add_argument('--evidence',required=True);a=p.parse_args()
root=Path(__file__).resolve().parents[2];src=root/'output/local-test-runs/4b16d1e3eccb4b3db3714b8a497e878e/work/source';ev=Path(a.evidence)
# Release conditional compilation only: use the public endpoint, never private signing material.
(src/'Config/Secrets.xcconfig').write_text(next(line for line in (src/'Config/Debug.xcconfig').read_text().splitlines() if line.startswith('API_BASE_URL ='))+'\n')
cmd=['make','-f',str(src/'scripts/Makefile'),'test','TEST_ACTION=build','TEST_CONFIGURATION=Release','SCHEME=CuePhysUITour','TEST_DESTINATION=generic/platform=iOS Simulator',f'BUILD_DIR={a.work}',f'DERIVED_DATA={a.work}/DerivedData',f'TEST_LOG={ev}/release.log','TEST_BUILD_SETTINGS=CODE_SIGNING_ALLOWED=NO ARCHS=arm64 ONLY_ACTIVE_ARCH=YES']
(ev/'command.json').write_text(json.dumps(cmd,indent=2))
with (ev/'driver.log').open('w') as out:
 result=subprocess.run(cmd,cwd=src,stdout=out,stderr=subprocess.STDOUT)
raise SystemExit(result.returncode)
