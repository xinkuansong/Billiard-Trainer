from prepare21 import *
from typecheck20 import stubs
sdk=subprocess.check_output(['xcrun','--sdk','iphoneos','--show-sdk-path'],text=True).strip()
with tempfile.TemporaryDirectory(dir=here) as cache:
    for mode in ('roll','turn'):
        src=stubs.encode()+generate(mode)['LampBench.swift']
        subprocess.run(['xcrun','swiftc','-frontend','-typecheck','-D','DEBUG','-swift-version','5',
            '-target','arm64-apple-ios17.0','-sdk',sdk,'-module-cache-path',cache,'-suppress-warnings','-'],
            input=src,check=True)
        print(mode,'typecheck passed')
