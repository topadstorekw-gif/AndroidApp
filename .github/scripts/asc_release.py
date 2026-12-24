"""App Store Connect: إرسال نسخة جديدة للمراجعة (بعد رفع البناء بـ testflight.yml).
لا يطبع أي بيانات حساب أو ملاحظات في السجل (المستودع عام) — فقط حالات ونعم/لا.
الاستخدام: python asc_release.py status|submit
  status : قراءة فقط (النسخ وحالاتها، لغات الصفحة، آخر البناءات، وهل معلومات المراجع والتصنيف العمري كاملة)
  submit : ينشئ النسخة (أو يكمل نسخة مفتوحة)، يربط البناء، يكتب «ما الجديد» بكل اللغات وملاحظات المراجع من NOTES_FILE، ثم يرسلها للمراجعة
           إذا وقف تشغيل سابق قبل آخر خطوة، نفس الأمر مرة ثانية يكمل من مكانه
المتغيرات: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, APP_ID, VERSION, BUILD, WHATS_NEW, RELEASE_TYPE (MANUAL|AFTER_APPROVAL), NOTES_FILE
"""
import json, os, sys, time
import jwt, requests

B = 'https://api.appstoreconnect.apple.com/v1'
EDITABLE = {'PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED', 'INVALID_BINARY'}
ADDED = 'READY_FOR_REVIEW'  # النسخة مضافة لإرسال لم يُضغط «إرسال» عليه بعد
BUSY = {'WAITING_FOR_REVIEW', 'IN_REVIEW', 'UNRESOLVED_ISSUES', 'CANCELING', 'COMPLETING'}


def token():
    key = open(os.environ['ASC_KEY_PATH']).read()
    now = int(time.time())
    return jwt.encode({'iss': os.environ['ASC_ISSUER_ID'], 'iat': now, 'exp': now + 1100, 'aud': 'appstoreconnect-v1'},
                      key, algorithm='ES256', headers={'kid': os.environ['ASC_KEY_ID'], 'typ': 'JWT'})


def stop(msg):
    print(f'::error::{msg}')
    sys.exit(1)


def call(method, path, body=None):
    name = f'{method} {path.split("?")[0]}'
    for last in (False, False, True) if method == 'GET' else (True,):  # القراءة تُعاد إذا تعطلت أبل لحظة، والكتابة لا (حتى لا تتكرر)
        try:
            r = requests.request(method, B + path, timeout=60, data=json.dumps(body) if body else None,
                                 headers={'Authorization': f'Bearer {token()}', 'Content-Type': 'application/json'})
            if last or r.status_code != 429 and r.status_code < 500:
                break
        except OSError as e:  # انقطاع أو انتهاء الوقت
            if last:
                stop(f'{name} -> no answer ({type(e).__name__})')
        time.sleep(10)
    if r.status_code >= 400:
        try:
            errs = r.json().get('errors', [])
        except ValueError:
            errs = [{'title': 'the answer is not JSON'}]
        # أبل تحط السبب الفعلي (أي حقل ناقص) داخل associatedErrors
        errs += [x for e in errs for xs in ((e.get('meta') or {}).get('associatedErrors') or {}).values() for x in xs]
        stop(f'{name} -> {r.status_code} {[(e.get("code"), e.get("title"), e.get("detail")) for e in errs]}')
    return r.json() if r.text else {}


def ref(kind, id_):
    return {'data': {'type': kind, 'id': id_}}


def same(a, b):  # نفس النص بدون فرق المسافات والأسطر
    return ' '.join((a or '').split()) == ' '.join((b or '').split())


def state_of(v):  # appStoreState قديم عند أبل، والأسماء اللي نحتاجها نفسها في الاثنين
    return v['attributes'].get('appVersionState') or v['attributes'].get('appStoreState')


def review_detail(v):
    d = call('GET', f'/appStoreVersions/{v["id"]}/appStoreReviewDetail').get('data')
    return (d['id'], d['attributes']) if d else (None, {})


mode, app = sys.argv[1], os.environ['APP_ID']
ver, build_no = os.environ['VERSION'], os.environ['BUILD']
notes = open(os.environ['NOTES_FILE'], encoding='utf-8').read().strip()
VERSIONS = f'/apps/{app}/appStoreVersions?filter[platform]=IOS&limit=10'
SUBS = f'/reviewSubmissions?filter[app]={app}&filter[platform]=IOS&limit=10'


def find_build():
    d = call('GET', f'/builds?filter[app]={app}&filter[version]={build_no}&filter[preReleaseVersion.version]={ver}&limit=5')['data']
    return d[0] if d else None


versions = call('GET', VERSIONS)['data']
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
for s in call('GET', SUBS)['data']:
    print('submission', s['id'][:8], s['attributes'].get('state'), s['attributes'].get('submittedDate'))

if mode == 'status':  # جاهزية الإرسال: نعم/لا وأسماء الأسئلة الفاضية فقط
    for x in versions[:2]:
        b = call('GET', f'/appStoreVersions/{x["id"]}/build').get('data')
        a = review_detail(x)[1]
        print('ready?', x['attributes'].get('versionString'), '| build:', b and b['attributes'].get('version'), '| contact:', bool(a.get('contactEmail')),
              '| demo name:', bool(a.get('demoAccountName')), '| demo password:', bool(a.get('demoAccountPassword')), '| notes = file:', same(a.get('notes'), notes))
    print('ready? content rights:', bool(call('GET', f'/apps/{app}')['data']['attributes'].get('contentRightsDeclaration')))
    for x in call('GET', f'/apps/{app}/appInfos')['data']:
        a = call('GET', f'/appInfos/{x["id"]}/ageRatingDeclaration')['data']['attributes']
        print('ready? age rating', x['attributes'].get('state'), '| empty answers:', [k for k, y in a.items() if y is None])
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

# 2) النسخة: نفس الرقم، أو نسخة مفتوحة لم تُرسل، أو جديدة (نقرأ من جديد لأن الانتظار ممكن طال)
versions, subs = call('GET', VERSIONS)['data'], call('GET', SUBS)['data']
busy = [s['attributes']['state'] for s in subs if s['attributes'].get('state') in BUSY]
if busy:
    stop(f'another submission is {busy[0]}; nothing changed')
v = next((x for x in versions if x['attributes']['versionString'] == ver), None)
state = state_of(v) if v else None
if v and state not in EDITABLE | {ADDED}:
    stop(f'version {ver} is {state}; nothing to submit')
if state == ADDED:
    print('already added to a submission by an earlier run:', ver)
else:
    v = v or next((x for x in versions if state_of(x) in EDITABLE), None)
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

    # 3) «ما الجديد» بكل لغات الصفحة (تنتقل من النسخة السابقة، وممكن تتأخر لحظات)
    for _ in range(10):
        locs = call('GET', f'/appStoreVersions/{v["id"]}/appStoreVersionLocalizations')['data']
        if locs:
            break
        time.sleep(15)
    else:
        stop('the new version has no localizations; not submitted')
    for loc in locs:
        call('PATCH', f'/appStoreVersionLocalizations/{loc["id"]}', {'data': {'type': 'appStoreVersionLocalizations', 'id': loc['id'],
             'attributes': {'whatsNew': text}}})
        print('whatsNew saved:', loc['attributes']['locale'])

    # 4) معلومات المراجع تنتقل من النسخة السابقة: لا نرسل إذا ناقصة، والملاحظات دائماً مثل الملف
    rid, ra = review_detail(v)
    print('review contact:', bool(ra.get('contactEmail')), '| demo account:', bool(ra.get('demoAccountName') and ra.get('demoAccountPassword')))
    if not (ra.get('contactEmail') and ra.get('demoAccountName') and ra.get('demoAccountPassword')):
        stop('review details are incomplete; not submitted')
    if not same(ra.get('notes'), notes):
        call('PATCH', f'/appStoreReviewDetails/{rid}', {'data': {'type': 'appStoreReviewDetails', 'id': rid, 'attributes': {'notes': notes}}})
        print('review notes updated')

# 5) نقرأ من أبل ما انحفظ فعلاً، ولا نرسل إذا فيه شي غير المطلوب
for _ in range(5):
    a = call('GET', f'/appStoreVersions/{v["id"]}')['data']['attributes']
    locs = call('GET', f'/appStoreVersions/{v["id"]}/appStoreVersionLocalizations')['data']
    checks = {
        'version': a.get('versionString') == ver,
        'release type': a.get('releaseType') == release,
        'build': (call('GET', f'/appStoreVersions/{v["id"]}/build').get('data') or {}).get('id') == b['id'],
        "what's new": bool(locs) and all(same(loc['attributes'].get('whatsNew'), text) for loc in locs),
    }
    if all(checks.values()):
        break
    time.sleep(10)
else:
    stop(f'saved at Apple but different from the request: {[k for k, ok in checks.items() if not ok]}; not submitted')
print('checked at Apple:', ', '.join(checks), '| review notes = file:', same(review_detail(v)[1].get('notes'), notes))

# 6) الإرسال للمراجعة
s = next((s for s in subs if s['attributes'].get('state') == 'READY_FOR_REVIEW'), None) or call('POST', '/reviewSubmissions', {
    'data': {'type': 'reviewSubmissions', 'attributes': {'platform': 'IOS'}, 'relationships': {'app': ref('apps', app)}}})['data']
items = [i for i in call('GET', f'/reviewSubmissions/{s["id"]}/items?include=appStoreVersion')['data'] if i['attributes'].get('state') != 'REMOVED']
if any((((i.get('relationships') or {}).get('appStoreVersion') or {}).get('data') or {}).get('id') != v['id'] for i in items):
    stop('the open submission holds something else; not submitted')
if not items:
    call('POST', '/reviewSubmissionItems', {'data': {'type': 'reviewSubmissionItems', 'relationships': {
         'reviewSubmission': ref('reviewSubmissions', s['id']), 'appStoreVersion': ref('appStoreVersions', v['id'])}}})
    print('added to the submission')
for _ in range(10):  # أبل ترفض الإرسال إذا جاء قبل ما تتغير حالة النسخة
    state = state_of(call('GET', f'/appStoreVersions/{v["id"]}')['data'])
    if state == ADDED:
        break
    print('waiting: version is', state, flush=True)
    time.sleep(15)
call('PATCH', f'/reviewSubmissions/{s["id"]}', {'data': {'type': 'reviewSubmissions', 'id': s['id'], 'attributes': {'submitted': True}}})
print('submitted', s['id'][:8])

for _ in range(20):
    time.sleep(8)
    x = call('GET', f'/appStoreVersions/{v["id"]}')['data']
    if state_of(x) in ('WAITING_FOR_REVIEW', 'IN_REVIEW'):
        break
else:
    stop(f'sent, but version {ver} still shows {state_of(x)}')
print('version state now:', x['attributes'].get('versionString'), state_of(x), '| release:', x['attributes'].get('releaseType'))
