"""Run only the approved share UI matrix, using independent simulator app copies."""
from pathlib import Path
import argparse, json, subprocess, sys
p = argparse.ArgumentParser()
p.add_argument('--products', required=True)
a = p.parse_args()
root = Path(__file__).resolve().parents[2]
cases = [
    ('pad-light', ['--role', 'standard-pad', '--selector', 'CuePhysUITests/TrainingShareFlowUITests']),
    ('compact-light', ['--role', 'compact-phone', '--selector', 'CuePhysUITests/TrainingShareFlowUITests']),
    ('notch-dark', ['--role', 'notch-phone', '--dark', '--selector', 'CuePhysUITests/TrainingShareFlowUITests']),
    ('photos-allow', ['--role', 'notch-phone', '--selector', 'CuePhysUITests/LaunchPermissionUITests/testGuestTrainingAndSharePhotoDecision', '--photo-choice', 'allow']),
    ('photos-deny', ['--role', 'notch-phone', '--selector', 'CuePhysUITests/LaunchPermissionUITests/testGuestTrainingAndSharePhotoDecision', '--photo-choice', 'deny']),
    ('photos-save', ['--role', 'compact-phone', '--selector', 'CuePhysUITests/W1_ShareSavePhotosUITests']),
]
for name, options in cases:
    print('MATRIX_START ' + name, flush=True)
    command = [sys.executable, str(root / 'scripts/local_test_lifecycle.py'), 'run',
        '--task', 'training-share-w2-' + name, '--', sys.executable,
        str(root / 'tasks/training-share-20261205/run-ui.py'), '--products', a.products, *options]
    subprocess.run(command, cwd=root, check=True)
    print('MATRIX_PASSED ' + name, flush=True)
