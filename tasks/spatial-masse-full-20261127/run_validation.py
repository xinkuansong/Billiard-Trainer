"""Run inside simulator_fleet's lease; await SpringBoard before XCTest launch."""
import argparse
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
TASK = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument('--udid', required=True)
parser.add_argument('--phase', required=True)
parser.add_argument('--ui', action='store_true')
args = parser.parse_args()
selectors = ['-only-testing:CuePhysUITests/SpatialQuizUITests/testBothPagesSuccessfulStrokeReplayDemoAndRetry'] if args.ui else [
    '-only-testing:CuePhysTests/SpatialMasseFullAdmissionTests/testBundledBankExactlyMatchesFullAudit',
    '-only-testing:CuePhysTests/SpatialMasseFullAdmissionTests/testExcludedMasseReferenceKeepsOutsideFailureDespiteLaterPocket',
    '-only-testing:CuePhysTests/SpatialQuizBankTests',
    '-skip-testing:CuePhysTests/SpatialQuizBankTests/testFullJumpReferenceAudit',
    '-only-testing:CuePhysTests/SpatialQuizTests',
    '-only-testing:CuePhysTests/SpatialQuizSessionTests',
    '-only-testing:CuePhysTests/SpatialQuizIntegrationTests']
run = json.loads((TASK/'execution.json').read_bytes())['testRun']
command = ['make','-f',str(ROOT/'scripts/Makefile'),'_test','TEST_ACTION=test-without-building',
    f'TEST_DESTINATION=platform=iOS Simulator,id={args.udid}',
    f'DERIVED_DATA={ROOT/run}/work/DerivedData', 'TEST_CODE_COVERAGE=NO',
    'TEST_BUILD_SETTINGS='+' '.join(selectors),
    f'TEST_LOG={TASK}/{args.phase}.log',f'TEST_JUNIT={TASK}/{args.phase}.xml',
    f'TEST_RESULT_BUNDLE={TASK}/{args.phase}.xcresult']
raise SystemExit(subprocess.call(['python3',str(ROOT/'scripts/spatial-quiz/with-booted.py'),
    args.udid,*command], cwd=ROOT))
