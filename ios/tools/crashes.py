"""Prints, in a few lines each, what crashed on the build machine while the checks ran."""
import glob, json, os
for f in sorted(glob.glob(os.path.expanduser('~/Library/Logs/DiagnosticReports/*.ips')), key=os.path.getmtime)[-12:]:
    try:
        head, body = open(f).read().split('\n', 1); b = json.loads(body)
        print('CRASH', b.get('procName'), b.get('captureTime'), b.get('exception'), json.dumps(b.get('termination'))[:300], json.dumps(b.get('asi'))[:900])
        im = b['usedImages']; t = b['threads'][b.get('faultingThread', 0)]
        for r in (b.get('lastExceptionBacktrace') or t['frames'])[:26]: print('   ', im[r['imageIndex']].get('name'), r.get('symbol', hex(r['imageOffset'])), r.get('sourceLine', ''))
    except Exception as e: print('CRASH?', os.path.basename(f), e)
