"""Check the delivered W4 edit list, captions and references without synthesizing speech."""
import copy
import json
from readthrough import OUT, FPS, STARTS, check, digest, evidence, references, score, timecode


def verify(edit):
    rows,facts = evidence()
    check(edit['fps']==FPS and edit['cases']==facts,'source values')
    check([c['start'] for c in edit['chapters']]==[s*FPS for s in STARTS[:-1]],'chapter boundaries')
    cases = {r['id']:r for r in rows.values()}
    cursor = count = 0
    blocks = (OUT/'readthrough.srt').read_text().strip().split('\n\n')
    for c,source in zip(edit['chapters'],score(),strict=True):
        check(c['title']==source['title'] and c['start']==cursor,c['title'])
        for s,original in zip(c['shots'],source['shots'],strict=True):
            sid = s['id']
            check(all(s[k]==original[k] for k in ['id','cases','visual']),sid+' text')
            check(s['start']==cursor<s['end'] and s['transitionFrames']==(0 if original['hold'] else 12),sid+' time')
            refs = references(original,facts)
            check(s['refs']==refs,sid+' sources')
            for ref in refs:
                if ref['id'] in cases:
                    for name in ref['fields']:
                        node = cases[ref['id']]
                        for key in name.split('.'):
                            node = node[key]
                        check(node is not None,sid+' '+name)
            for line,expected in zip(s['lines'],original['lines'],strict=True):
                check(line['text']==expected['text'] and line['refs']==refs,sid+' line')
                check(cursor<=line['start']<line['end']<=s['end']-s['transitionFrames'],sid+' overlap')
                index,timing,*words = blocks[count].splitlines()
                check(int(index)==count+1 and ''.join(words)==line['text'] and
                      timing==timecode(line['start'],True)+' --> '+timecode(line['end'],True),sid+' subtitle')
                count += 1
                cursor = line['end']
            if original['hold']:
                check(s['end']-cursor==original['weight'],sid+' hold')
            for key,p in zip(original['play'],s['playback'],strict=True):
                r = rows[s['cases'][0]]
                frames = r['frames'+key]
                check(p['id']==r['id'] and p['side']==key and cursor<=p['launch']<p['settled']<s['end']
                      and 0<=p['settled']-p['launch']-frames['duration']*FPS<1,sid+' full speed')
                for event,t,note in zip(r[key]['events'],frames['eventTimes'],p['events'],strict=True):
                    check(event==note['event'] and t==note['t'] and
                          abs(note['frame']-p['launch']-t*FPS)<=.5,sid+' event')
            cursor = s['end']
        check(cursor==c['end'],c['title']+' end')
    check(cursor==STARTS[-1]*FPS and count==len(blocks),'length')
    print(f'{cursor} frames, {count} captions verified')


if __name__=='__main__':
    report = json.loads((OUT/'validation.json').read_bytes())
    for k,name in [('timeline','timeline.json'),('audio','readthrough.m4a')]:
        check(digest((OUT/name).read_bytes())==report[k+'SHA256'],k+' digest')
    edit = json.loads((OUT/'timeline.json').read_bytes())
    verify(edit)
    for label,mutate in [
        ('gap',lambda ci:ci[1]['shots'][0].update(start=1501)),
        ('source',lambda ci:ci[5]['shots'][5]['lines'][0].update(refs=[])),
        ('truncated',lambda ci:ci[7]['shots'][1]['playback'][0].update(settled=32000)),
        ('event',lambda ci:ci[7]['shots'][9]['playback'][1]['events'][1].update(frame=0))
    ]:
        test = copy.deepcopy(edit)
        mutate(test['chapters'])
        try:
            verify(test)
        except ValueError as exc:
            print('rejected',label,exc)
        else:
            raise ValueError('accepted '+label)
