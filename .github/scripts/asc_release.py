"""App Store Connect: إرسال نسخة جديدة للمراجعة (بعد رفع البناء بـ testflight.yml).
لا يطبع أي بيانات حساب أو ملاحظات في السجل (المستودع عام) — فقط حالات ونعم/لا.
الاستخدام: python asc_release.py status|submit
  status : قراءة فقط (النسخ وحالاتها، لغات الصفحة، آخر البناءات)
  submit : ينشئ النسخة (أو يكمل نسخة مفتوحة)، يربط البناء، يكتب «ما الجديد» بكل اللغات، ثم يرسلها للمراجعة
المتغيرات: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, APP_ID, VERSION, BUILD, WHATS_NEW, RELEASE_TYPE (MANUAL|AFTER_APPROVAL), NOTES_FILE
"""
import json, os, sys, time
import jwt, requests

B = 'https://api.appstoreconnect.apple.com/v1'
EDITABLE = {'PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED', 'INVALID_BINARY'}


def token():
    key = open(os.environ['ASC_KEY_PATH']).read()
    now = int(time.time())
    return jwt.encode({'iss': os.environ['ASC_ISSUER_ID'], 'iat': now, 'exp': now + 1100, 'aud': 'appstoreconnect-v1'},
                      key, algorithm='ES256', headers={'kid': os.environ['ASC_KEY_ID'], 'typ': 'JWT'})


def call(method, path, body=None):
    r = requests.request(method, B + path, timeout=60, data=json.dumps(body) if body else None,
                         headers={'Authorization': f'Bearer {token()}', 'Content-Type': 'application/json'})
    if r.status_code >= 400:
        errs = [(e.get('code'), e.get('title'), e.get('detail')) for e in r.json().get('errors', [])]
        print(f'::error::{method} {path.split("?")[0]} -> {r.status_code} {errs}')
        sys.exit(1)
    return r.json() if r.text else {}


def stop(msg):
    print(f'::error::{msg}')
    sys.exit(1)


def ref(kind, id_):
    return {'data': {'type': kind, 'id': id_}}


mode, app = sys.argv[1], os.environ['APP_ID']
ver, build_no = os.environ['VERSION'], os.environ['BUILD']


def find_build():
    d = call('GET', f'/builds?filter[app]={app}&filter[version]={build_no}&filter[preReleaseVersion.version]={ver}&limit=5')['data']
    return d[0] if d else None


versions = call('GET', f'/apps/{app}/appStoreVersions?filter[platform]=IOS&limit=10')['data']
for x in versions:
    a = x['attributes']
    print('version', a.get('versionString'), '| state:', a.get('appStoreState'), '| release:', a.get('releaseType'))
    for loc in call('GET', f'/appStoreVersions/{x["id"]}/appStoreVersionLocalizations')['data']:
        la = loc['attributes']
        print('   locale', la.get('locale'), '| whatsNew:', repr(la.get('whatsNew')), '| description:', bool(la.get('description')))
        if mode == 'status':  # الوصف ظاهر للناس في App Store أصلاً
            print(la.get('description'), '\n   keywords:', la.get('keywords'), '| support:', la.get('supportUrl'))
for x in call('GET', f'/builds?filter[app]={app}&sort=-uploadedDate&limit=4')['data']:
    a = x['attributes']
    print('build', a.get('version'), a.get('processingState'), a.get('uploadedDate'), '| expired:', a.get('expired'))
subs = call('GET', f'/reviewSubmissions?filter[app]={app}&filter[platform]=IOS&limit=10')['data']
for s in subs:
    print('submission', s['id'][:8], s['attributes'].get('state'), s['attributes'].get('submittedDate'))

if mode == 'status':
    sys.exit(0)
if mode != 'submit':
    stop('mode must be status or submit')

text, release = os.environ['WHATS_NEW'].replace('\\n', '\n').strip(), os.environ['RELEASE_TYPE']
if not text:
    stop('WHATS_NEW is empty')
if release not in ('MANUAL', 'AFTER_APPROVAL'):
    stop('RELEASE_TYPE must be MANUAL or AFTER_APPROVAL')

# 1) البناء لازم يخلص معالجة أبل
b = None
for _ in range(60):
    b = find_build()
    state = b['attributes'].get('processingState') if b else 'not visible yet'
    if state == 'VALID':
        break
    if state in ('FAILED', 'INVALID'):
        stop(f'build {build_no} is {state}')
    print('waiting for build', build_no, state, flush=True)
    time.sleep(30)
else:
    stop(f'build {build_no} is still not ready')
print('build ready:', build_no)

# 2) النسخة: نفس الرقم، أو نسخة مفتوحة لم تُرسل، أو جديدة
v = next((x for x in versions if x['attributes']['versionString'] == ver), None)
if v and v['attributes'].get('appStoreState') not in EDITABLE:
    stop(f'version {ver} is {v["attributes"].get("appStoreState")}; nothing to submit')
v = v or next((x for x in versions if x['attributes'].get('appStoreState') in EDITABLE), None)
attrs = {'versionString': ver, 'releaseType': release}
if v:
    call('PATCH', f'/appStoreVersions/{v["id"]}', {'data': {'type': 'appStoreVersions', 'id': v['id'], 'attributes': attrs}})
    print('version updated:', v['attributes']['versionString'], '->', ver)
else:
    v = call('POST', '/appStoreVersions', {'data': {'type': 'appStoreVersions', 'attributes': {'platform': 'IOS', **attrs},
             'relationships': {'app': ref('apps', app)}}})['data']
    print('version created:', ver)
call('PATCH', f'/appStoreVersions/{v["id"]}/relationships/build', ref('builds', b['id']))
print('build attached:', build_no)

# 3) «ما الجديد» بكل لغات الصفحة
for loc in call('GET', f'/appStoreVersions/{v["id"]}/appStoreVersionLocalizations')['data']:
    call('PATCH', f'/appStoreVersionLocalizations/{loc["id"]}', {'data': {'type': 'appStoreVersionLocalizations', 'id': loc['id'],
         'attributes': {'whatsNew': text}}})
    print('whatsNew saved:', loc['attributes']['locale'])

# 4) معلومات المراجعة تنتقل من النسخة السابقة: لا نرسل إذا ناقصة
rd = call('GET', f'/appStoreVersions/{v["id"]}/appStoreReviewDetail').get('data')
ra = rd['attributes'] if rd else {}
print('review contact:', bool(ra.get('contactEmail')), '| demo account:', bool(ra.get('demoAccountName') and ra.get('demoAccountPassword')))
if not (ra.get('contactEmail') and ra.get('demoAccountName') and ra.get('demoAccountPassword')):
    stop('review details are incomplete; not submitted')
if 'Delivery: we deliver' not in (ra.get('notes') or ''):
    notes = open(os.environ['NOTES_FILE'], encoding='utf-8').read().strip()[:4000]
    call('PATCH', f'/appStoreReviewDetails/{rd["id"]}', {'data': {'type': 'appStoreReviewDetails', 'id': rd['id'], 'attributes': {'notes': notes}}})
    print('review notes updated')

# 5) الإرسال للمراجعة
busy = [s for s in subs if s['attributes'].get('state') in ('WAITING_FOR_REVIEW', 'IN_REVIEW', 'UNRESOLVED_ISSUES')]
if busy:
    stop(f'another submission is {busy[0]["attributes"]["state"]}; not submitted')
s = next((s for s in subs if s['attributes'].get('state') == 'READY_FOR_REVIEW'), None) or call('POST', '/reviewSubmissions', {
    'data': {'type': 'reviewSubmissions', 'attributes': {'platform': 'IOS'}, 'relationships': {'app': ref('apps', app)}}})['data']
if not call('GET', f'/reviewSubmissions/{s["id"]}/items')['data']:
    call('POST', '/reviewSubmissionItems', {'data': {'type': 'reviewSubmissionItems', 'relationships': {
         'reviewSubmission': ref('reviewSubmissions', s['id']), 'appStoreVersion': ref('appStoreVersions', v['id'])}}})
call('PATCH', f'/reviewSubmissions/{s["id"]}', {'data': {'type': 'reviewSubmissions', 'id': s['id'], 'attributes': {'submitted': True}}})
print('submitted', s['id'][:8])

time.sleep(8)
a = call('GET', f'/appStoreVersions/{v["id"]}')['data']['attributes']
print('version state now:', a.get('versionString'), a.get('appStoreState'), '| release:', a.get('releaseType'))
