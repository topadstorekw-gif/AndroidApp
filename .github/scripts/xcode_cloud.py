"""Xcode Cloud: عرض آخر البناءات، أو تشغيل بناء واحد على main، أو إضافة آخر نسخة لمجموعة TestFlight الداخلية
(نسخ Xcode Cloud لا تنضاف لها تلقائياً).
لا يطبع أي بيانات حساب في السجل (المستودع عام): أرقام وحالات فقط.
الاستخدام: python xcode_cloud.py status|build|testflight
المتغيرات: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, APP_ID
"""
import json, os, sys, time
import jwt, requests

B = 'https://api.appstoreconnect.apple.com/v1'
WORKFLOW = 'Default'
BRANCH = 'main'


def token():
    key = open(os.environ['ASC_KEY_PATH']).read()
    now = int(time.time())
    return jwt.encode({'iss': os.environ['ASC_ISSUER_ID'], 'iat': now, 'exp': now + 600, 'aud': 'appstoreconnect-v1'},
                      key, algorithm='ES256', headers={'kid': os.environ['ASC_KEY_ID'], 'typ': 'JWT'})


H = {'Authorization': f'Bearer {token()}', 'Content-Type': 'application/json'}


def stop(msg):
    print(f'::error::{msg}')
    sys.exit(1)


def call(method, path, body=None):
    r = requests.request(method, B + path, headers=H, data=json.dumps(body) if body else None, timeout=60)
    if r.status_code >= 400:
        try:
            errs = [(e.get('code'), e.get('title'), e.get('detail')) for e in r.json().get('errors', [])]
        except ValueError:
            errs = []
        stop(f'{method} {path.split("?")[0]} -> {r.status_code} {errs}')
    return r.json() if r.text else {}


mode = sys.argv[1]
if mode not in ('status', 'build', 'testflight'):
    stop('mode must be status, build or testflight')
app = os.environ['APP_ID']

product = call('GET', f'/apps/{app}/ciProduct').get('data') or stop('Xcode Cloud is not set up for this app')
runs = call('GET', f'/ciProducts/{product["id"]}/buildRuns?sort=-number&limit=5')['data']
for r in runs:
    a = r['attributes']
    commit = ((a.get('sourceCommit') or {}).get('commitSha') or '')[:7]
    print('build', a.get('number'), a.get('executionProgress'), a.get('completionStatus'), commit, a.get('finishedDate') or '')

builds = call('GET', f'/builds?filter[app]={app}&sort=-uploadedDate&limit=3&include=preReleaseVersion')
versions = {i['id']: i['attributes'].get('version') for i in builds.get('included', [])}
for b in builds['data']:
    rel = (b['relationships'].get('preReleaseVersion') or {}).get('data') or {}
    print('testflight', versions.get(rel.get('id')), f"({b['attributes'].get('version')})", b['attributes'].get('processingState'))
    d = call('GET', f'/builds/{b["id"]}/buildBetaDetail')['data']['attributes']
    print('   internal:', d.get('internalBuildState'), '| external:', d.get('externalBuildState'),
          '| audience:', b['attributes'].get('buildAudienceType'), '| encryption:', b['attributes'].get('usesNonExemptEncryption'))

groups = call('GET', f'/apps/{app}/betaGroups?limit=20')['data']
for n, g in enumerate(groups, 1):
    a = g['attributes']
    has = call('GET', f'/betaGroups/{g["id"]}/builds?limit=20')['data']
    print('group', n, 'internal:', a.get('isInternalGroup'), '| all builds:', a.get('hasAccessToAllBuilds'),
          '| builds:', [x['attributes'].get('version') for x in has])

if mode == 'status':
    # صلاحية الإشعارات داخل كل نسخة عند أبل: لازم production في TestFlight والمتجر وإلا ما توصل الإشعارات
    b = call('GET', f'/builds?filter[app]={app}&sort=-uploadedDate&limit=25&include=buildBundles')
    bundles = {i['id']: i['attributes'] for i in b.get('included', []) if i['type'] == 'buildBundles'}
    for x in b['data']:
        for r in (x['relationships'].get('buildBundles') or {}).get('data') or []:
            for path, e in ((bundles.get(r['id']) or {}).get('entitlements') or {}).items():
                print('push', x['attributes'].get('version'), path.rsplit('/', 1)[-1], (e or {}).get('aps-environment'))
    sys.exit(0)

if mode == 'testflight':
    if not builds['data'] or builds['data'][0]['attributes'].get('processingState') != 'VALID':
        stop('the newest build is not ready yet')
    new = builds['data'][0]
    inner = [g for g in groups if g['attributes'].get('isInternalGroup')]
    if len(inner) != 1:
        stop(f'expected one internal group, found {len(inner)}')
    call('POST', f'/betaGroups/{inner[0]["id"]}/relationships/builds', {'data': [{'type': 'builds', 'id': new['id']}]})
    d = call('GET', f'/builds/{new["id"]}/buildBetaDetail')['data']['attributes']
    print('added build', new['attributes'].get('version'), 'to the internal group; state:', d.get('internalBuildState'))
    sys.exit(0)

if any(r['attributes'].get('executionProgress') != 'COMPLETE' for r in runs):
    stop('a build is already running; not starting another')

flows = [w for w in call('GET', f'/ciProducts/{product["id"]}/workflows?limit=50')['data']
         if w['attributes'].get('name') == WORKFLOW and w['attributes'].get('isEnabled')]
if len(flows) != 1:
    stop(f'expected one enabled workflow named {WORKFLOW}, found {len(flows)}')
repo = call('GET', f'/ciWorkflows/{flows[0]["id"]}/repository')['data']
refs = [g for g in call('GET', f'/scmRepositories/{repo["id"]}/gitReferences?limit=200')['data']
        if g['attributes'].get('canonicalName') == f'refs/heads/{BRANCH}' and not g['attributes'].get('isDeleted')]
if len(refs) != 1:
    stop(f'branch {BRANCH} not found')

run = call('POST', '/ciBuildRuns', {'data': {'type': 'ciBuildRuns', 'attributes': {}, 'relationships': {
    'workflow': {'data': {'type': 'ciWorkflows', 'id': flows[0]['id']}},
    'sourceBranchOrTag': {'data': {'type': 'scmGitReferences', 'id': refs[0]['id']}}}}})['data']
print('started build', run['attributes'].get('number'), 'on', BRANCH)
