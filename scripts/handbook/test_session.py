"""Run the real CLI against a tiny isolated project, with no network or Git."""
import json,sys,subprocess,unittest,hashlib
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from unittest.mock import patch
import session
import test_workflow

class OpeningSearch(unittest.TestCase):
    def test_opaque_path_is_stable_even_when_digest_contains_phone_like_digits(self):
        # Already anonymized keys can contain runs of digits by chance.
        label = 'redacted/' + 'a' * 52 + '13800138000b'
        watch = {label: 'unchanged'}
        self.assertRegex(label, session.maintenance.IDENTIFIER)
        self.assertEqual(session.maintenance.private_labels(session.kb, watch), watch)

    def test_multi_ball_banks_leave_room_for_quota_and_practice(self):
        def item(key, title, summary):
            return dict(id=key, title=title, summary=summary, state='已核', aliases=[],
                        sources=[], related=[], body='', claims=[dict(kind='原件',
                        value=summary, conditions='')])

        # Title matches can fill the entire opening view on their own.
        banks = [item(f'bank.multi.{n}', f'多球走位 {n} 球题库', '球形')
                 for n in range(3, 8)]
        quota = item('engineering.access.quota', '专项练习免费额度', '会员门禁')
        source = Path(__file__).resolve().parents[2] / 'docs/handbook/assessments/substance.json'
        quota['assessment'] = json.loads(source.read_text(encoding='utf-8'))[quota['id']]
        practice = item('journey.topics', '练习入口', '在练习栏选择多球走位')
        edition = dict(generation='fixture', items=banks + [quota, practice])
        with patch.object(session.kb, 'current', return_value=edition), \
             patch.object(session.kb, 'health', return_value=(set(), [])):
            briefs = session.start('多球走位')['briefs']

        visible = {row['id']: row['summary'] for row in briefs[:4]}
        self.assertTrue(any(bank['id'] in visible for bank in banks), visible)
        self.assertIn(practice['id'], visible)
        self.assertIn(quota['id'], visible)
        summary = visible[quota['id']]
        self.assertRegex(summary, r'多球走位每天免费\s*1\s*局')
        self.assertRegex(summary, r'多球常规一轮\s*5\s*局')
        self.assertRegex(summary, r'自由练习需要\s*Pro[^。]*不能按常规轮长判断结束')


class Session(test_workflow.Scenario):
    def launch(self,script,params,stdin=None,bad=False):
        args=[sys.executable,'-IB',str(Path(__file__).with_name(script)),'--root',str(self.root)]
        if script=='session.py':args+=['--providers','']
        result=subprocess.run(args+params,text=True,input=json.dumps(stdin),capture_output=True)
        if bad:
            self.assertNotEqual(result.returncode,0)
            self.assertNotIn('FAKE_PRIVATE_',result.stderr+result.stdout)
        else:
            self.assertEqual(result.returncode,0,result.stderr)
            if script=='session.py':return json.loads(result.stdout)

    def session(self,*params,**kwargs):
        return self.launch('session.py',list(params),**kwargs)

    def finish(self,reason='改变计数规则',bad=False):
        return self.session('finish','--task','quota.1','--reason',reason,'--verification','仅静态',
                            '--path','CuePhys/shared.swift',bad=bad)

    def test_lifecycle(self):
        g=self.cli('build','--site')['generation']
        self.assertEqual(g,self.session('start','shared')['generation'])
        first=self.finish()
        self.assertEqual(g,first['generation'])
        self.assertEqual(first['registration'],'none')
        self.finish('FAKE_PRIVATE_TEST',bad=True)
        self.assertEqual(self.cli('changes')['total'],1)
        (self.raw/'shared.swift').write_text('disabled')
        a=self.finish()
        self.assertEqual(a['affected'],4)
        self.assertEqual(a['stale'],4)
        self.assertEqual(a['status'],'updated')
        self.assertEqual(a['registration'],'added')
        self.assertCountEqual(a['needs_review'],['shared','first','second','nested'])
        repeated=self.finish()
        self.assertEqual(repeated['generation'],a['generation'])
        self.assertEqual(repeated['registration'],'recorded')
        history=self.cli('changes','quota.1')['history']
        self.assertEqual(len(history),1)
        self.assertEqual(history[0]['session']['paths'],['CuePhys/shared.swift'])
        self.assertEqual(self.cli('todo','过期')['total'],4)
        self.assertEqual(self.cli('changes')['total'],2)
        self.assertTrue((self.doc/'editions'/a['generation']/'pending.tsv').is_file())
        (self.task/'PAUSED').touch()
        self.assertEqual(self.finish()['status'],'paused')
        self.assertEqual(self.session('start')['status'],'paused')

    def test_start_reads_details_and_suppresses_stale_conclusions(self):
        self.cli('build','--site')
        before={p.relative_to(self.root):(p.stat().st_size,p.stat().st_mtime_ns)
                for p in self.root.rglob('*') if p.is_file()}
        x=self.session('start','shared')['briefs'][0]
        self.assertEqual(x['summary'],'测试开关')
        self.assertIn('CuePhys/shared.swift',x['sources'])
        self.assertCountEqual(x['consumers'],['first','second','nested'])
        self.session('start','FAKE_PRIVATE_QUERY',bad=True)
        self.assertEqual(before,{p.relative_to(self.root):(p.stat().st_size,p.stat().st_mtime_ns)
                                 for p in self.root.rglob('*') if p.is_file()})
        (self.raw/'shared.swift').write_text('new source')
        changed=self.session('start','shared')['briefs'][0]
        self.assertEqual(changed['state'],'过期')
        self.assertNotIn('summary',changed)

    def test_skill_and_tool_updates_are_recorded_once(self):
        self.cli('build','--site')
        paths=['.agents/skills/local/SKILL.md','.agents/skills/local/agents/openai.yaml',
               'scripts/handbook/test_regression.py','CuePhys/Core/DesignSystem/IconToken.swift',
               'Config/Debug.xcconfig']
        for name in paths+['Config/Secrets.xcconfig']:
            path=self.root/name
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_text('FAKE_PRIVATE_PLACEHOLDER')
        self.finish()
        def record():
            return self.session('finish','--task','workflow.2','--reason','增补入口','--verification','本地回归',
                                *[arg for name in paths for arg in ('--path',name)])
        r=record()
        self.assertEqual(r['untracked_paths'],[])
        self.assertEqual(r['registration'],'added')
        self.assertEqual(record()['registration'],'recorded')
        self.assertEqual(self.cli('changes','workflow.2')['total'],1)
        self.session('finish','--task','bad','--reason','测试','--verification','范围',
                     '--path','Config/Secrets.xcconfig',bad=True)
        self.assertNotIn('Secrets.xcconfig',json.dumps(self.cli('changes')))
        self.assertNotIn('FAKE_PRIVATE_',json.dumps(self.cli('changes')))

    def test_hook(self):
        g=self.cli('build','--site')['generation']
        cmd='*** Begin Patch\n*** Update File: CuePhys/shared.swift\n@@\n+FAKE_PRIVATE_TRAP\n*** End Patch'
        event=dict(hook_event_name='PostToolUse',session_id='test-session',turn_id='one',
                   cwd=str(self.root.resolve()),tool_name='apply_patch',tool_input={'command':cmd})
        def fire(**kw):return self.session('hook',stdin=dict(event,**kw))
        markers=self.task/'session-markers'
        for other in [dict(agent_id='child'),dict(permission_mode='plan'),dict(cwd='/'),
                      dict(tool_name='Bash'),dict(hook_event_name='Stop')]:
            self.assertEqual(fire(**other),{})
        self.assertFalse(markers.exists())
        fire()
        fire(tool_input={'command':'*** Begin Patch\n*** Update File: CuePhys/first.swift\n*** Update File: CuePhys/side.swift\n*** End Patch'})
        marker=next(markers.glob('*.json'))
        self.assertNotIn('FAKE_PRIVATE_',marker.read_text())
        self.assertNotIn('test-session',marker.read_text())
        (self.raw/'shared.swift').write_text('disabled')
        fire(hook_event_name='Stop',turn_id='two')
        self.assertEqual(self.session('start')['generation'],g)
        self.assertEqual(fire(hook_event_name='Stop'),{})
        again=self.session('start')['generation']
        self.assertNotEqual(again,g)
        fire(hook_event_name='Stop')
        self.assertEqual(self.session('start')['generation'],again)
        self.assertEqual(self.cli('changes','auto-stop')['total'],1)
        self.assertEqual(self.cli('changes','auto-stop')['history'][0]['session']['paths'],
                         ['CuePhys/first.swift','CuePhys/shared.swift','CuePhys/side.swift'])

    def ruling(self):
        g=self.cli('build','--site')['generation']
        c=self.cli('show','shared')['matches'][0]['claims'][0]
        e=dict(claim=c['id'],sources=c['sources'],input=c['input'],decision='accept',
               reviewer='independent',scope='WORK',id='primary',base=g)
        p=self.root/'event.json'
        p.write_text(json.dumps(e))
        g=self.cli('review','--event',str(p))['generation']
        (self.doc/'assessments').mkdir()
        p=self.doc/'assessments/test.json'
        extra=self.raw/'extra.swift'
        extra.write_text('extra proof\n')
        r=dict(scope='静态实现',finding='稀有检索词',gap='',owner='',result='checked',evidence=['CuePhys/extra.swift#L1'])
        p.write_text(json.dumps(dict(shared=r)))
        self.assertEqual(self.cli('show','shared')['matches'][0]['state'],'过期')
        self.launch('assess.py',['--base',g,'--reviewer','qa','shared'],bad=True)
        g=self.cli('sync')['generation']
        extra.write_text('late change')
        self.launch('assess.py',['--base',g,'--reviewer','qa','shared'],bad=True)
        extra.write_text('extra proof\n')
        self.launch('assess.py',['--base',g,'--reviewer','qa','shared'])
        g=self.cli('sync')['generation']
        self.assertEqual(self.cli('show','shared')['matches'][0]['state'],'已核')
        self.assertEqual(self.cli('find','稀有检索词')['matches'][0]['id'],'shared')
        self.assertEqual(self.cli('sync')['generation'],g)
        self.assertTrue(self.cli('verify')['equivalent'])
        return p,extra,g

    def test_proof_drift(self):
        p,extra,g=self.ruling()
        self.assertIn('shared',self.cli('impact','CuePhys/extra.swift')['direct'])
        extra.write_text('extra proof\nnew line\n')
        view=self.cli('show','shared')['matches'][0]
        self.assertEqual(view['state'],'过期')
        self.assertNotIn('assessment',view)
        a=self.cli('sync')
        self.assertIn('shared',a['pending'])
        self.assertIn('nested',a['pending'])
        self.assertIn('nested',a['active'])
        self.assertNotIn('稀有检索词',(self.doc/'editions'/a['generation']/'index.html').read_text())
        self.assertEqual(self.cli('show','shared','--at','edition/'+g)['matches'][0]['state'],'已核')

    def test_ruling_drift(self):
        p,extra,g=self.ruling()
        r=json.loads(p.read_text())
        r['shared']['finding']='无证改写'
        p.write_text(json.dumps(r))
        self.assertIn('shared',self.cli('sync')['pending'])
        self.assertNotIn('assessment',self.cli('show','shared')['matches'][0])
        r['shared']['evidence']=['../private#L3']
        p.write_text(json.dumps(r))
        self.cli('sync',bad=True)
        self.assertIn('shared',self.cli('show','shared')['pending'])

    def test_late_annotation(self):
        self.cli('build','--site')
        (self.raw/'shared.swift').write_text('disabled')
        (self.raw/'side.swift').write_text('changed')
        first=self.finish()
        def later():
            return self.session('finish','--task','parallel.2','--reason','交互变动',
                                '--verification','另查实机','--path','CuePhys/side.swift')
        other=later()
        self.assertNotEqual(other['generation'],first['generation'])
        self.assertEqual(later()['generation'],other['generation'])
        self.assertEqual(self.cli('changes','parallel.2')['history'][0]['objects'],['side'])
        self.assertEqual(self.cli('changes','quota.1')['total'],1)
        self.assertEqual(self.cli('changes')['total'],3)

    def test_retry_does_not_claim_another_edit(self):
        self.cli('build','--site')
        (self.raw/'shared.swift').write_text('my edit')
        self.assertEqual(self.finish()['registration'],'added')
        (self.raw/'side.swift').write_text('independent edit')
        r=self.finish()
        self.assertEqual(r['status'],'updated')
        self.assertEqual(r['registration'],'recorded')
        self.assertEqual(self.cli('changes','quota.1')['total'],1)
        self.assertEqual(self.cli('changes')['history'][0]['task'],'sync')

    def test_redact_paths_before_markers_and_inventory(self):
        self.cli('build','--site')
        paths=['tasks/certificates/sample.key','tasks/13800138000.md',
               'tasks/11112222-3333-4444-5555-666677778888.txt']
        for path in paths:
            f=self.root/path
            f.parent.mkdir(exist_ok=True,parents=True)
            f.write_text('sample')
            self.session('finish','--task','examples','--reason','fixture','--verification','local',
                         '--path',path,bad=True)
            self.session('hook',stdin=dict(hook_event_name='PostToolUse',session_id='user',
                         turn_id='one',cwd=str(self.root.resolve()),tool_name='apply_patch',
                         tool_input={'command':'*** Add File: '+path}))
        self.assertFalse((self.task/'session-markers').exists())
        r=self.cli('sync')
        self.assertEqual(len(r['changes']['new_files']),2)
        self.assertTrue(all(s.startswith('redacted/') for s in r['changes']['new_files']))
        self.assertEqual(self.cli('check')['status'],'unchanged')

    def test_audit_unavailable(self):
        g=self.cli('build')['generation']
        data=json.loads((self.doc/'editions'/g/'handbook.json').read_text())
        p=self.task/'audit'/data['audit']/'state.json'
        p.write_text('{}')
        self.assertIn('audit.unavailable',self.session('start')['missing'])
        self.assertEqual(self.session('start')['stale'],5)
