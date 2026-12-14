import argparse, json, pathlib, plistlib, subprocess, time
p = argparse.ArgumentParser()
p.add_argument('--udid', required=True)
p.add_argument('--out', required=True)
p.add_argument('--app')
a = p.parse_args()
out = pathlib.Path(a.out); out.mkdir(parents=True, exist_ok=True)
def run(*args):
    return subprocess.check_output(['xcrun', 'simctl', *args], stderr=subprocess.STDOUT)
# This script runs only inside the fleet's exclusive lease.
run('boot', a.udid)
try:
    run('bootstatus', a.udid, '-b')
    if a.app:
        info = plistlib.loads((pathlib.Path(a.app) / 'Info.plist').read_bytes())
        bundle = info['CFBundleIdentifier']
        run('install', a.udid, a.app)
    else:
        bundle = 'com.youbilliards.cuephys'
        run('get_app_container', a.udid, bundle, 'app')
    for state in ['empty', 'freeCompleted']:
        for theme in ['Light', 'Dark']:
            run('launch', '--terminate-running-process', a.udid, bundle,
                '-hasCompletedOnboarding', 'YES', '-hasCompletedProfileOnboarding', 'YES',
                '-firstRun.profileFlow.v1', 'completed', '-AppleLanguages', '(zh-Hans)',
                '-AppleLocale', 'zh_CN', '-v50.inMemoryStore', '-v54.force' + theme,
                '-v54.todayState=' + state)
            time.sleep(7)
            run('io', a.udid, 'screenshot', str(out / (state + '-' + theme + '.png')))
            run('terminate', a.udid, bundle)
    (out / 'result.json').write_text(json.dumps({'udid': a.udid, 'bundle': bundle, 'screenshots': 4}))
finally:
    run('shutdown', a.udid)
print(out)
