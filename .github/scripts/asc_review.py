"""App Store Connect: فحص وتحديث معلومات المراجعة وإعادة إرسال النسخة للمراجعة.
لا يطبع أي بيانات حساب أو ملاحظات في السجل (المستودع عام) — فقط حالات ونعم/لا.
الاستخدام: python asc_review.py check|submit
المتغيرات: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, APP_ID, VERSION,
  DEMO_SHA (sha256 لـ "user:pass" للمقارنة)، DEMO_USER/DEMO_PASS (مخفية في السجل)، NOTES_FILE (نص ملاحظات المراجع)
"""
import hashlib, json, os, sys, time
import jwt, requests

B = 'https://api.appstoreconnect.apple.com/v1'


def token():
    key = open(os.environ['ASC_KEY_PATH']).read()
    now = int(time.time())
    return jwt.encode({'iss': os.environ['ASC_ISSUER_ID'], 'iat': now, 'exp': now + 1100, 'aud': 'appstoreconnect-v1'},
                      key, algorithm='ES256', headers={'kid': os.environ['ASC_KEY_ID'], 'typ': 'JWT'})


H = {'Authorization': f'Bearer {token()}', 'Content-Type': 'application/json'}


def call(method, path, body=None):
    r = requests.request(method, B + path, headers=H, data=json.dumps(body) if body else None, timeout=60)
    if r.status_code >= 400:
        errs = [(e.get('code'), e.get('title'), e.get('detail')) for e in r.json().get('errors', [])]
        print(f'::error::{method} {path.split("?")[0]} -> {r.status_code} {errs}')
        sys.exit(1)
    return r.json() if r.text else {}


mode = sys.argv[1]
app = os.environ['APP_ID']
ver = os.environ['VERSION']

v = call('GET', f'/apps/{app}/appStoreVersions?filter[versionString]={ver}&filter[platform]=IOS')['data']
if not v:
    print('::error::version not found'); sys.exit(1)
v = v[0]
print('version', ver, 'state:', v['attributes'].get('appStoreState'), '| review state:', v['attributes'].get('appVersionState'))

rd = call('GET', f'/appStoreVersions/{v["id"]}/appStoreReviewDetail')['data']
a = rd['attributes']
demo_ok = hashlib.sha256(f"{a.get('demoAccountName') or ''}:{a.get('demoAccountPassword') or ''}".encode()).hexdigest() == os.environ.get('DEMO_SHA', '')
full = open(os.environ['NOTES_FILE'], encoding='utf-8').read().strip()
notes = a.get('notes') or ''
print('demo required:', a.get('demoAccountRequired'), '| demo matches:', demo_ok,
      '| notes length:', len(notes), '| full notes present:', 'Delivery: we deliver' in notes)

subs = call('GET', f'/reviewSubmissions?filter[app]={app}&filter[platform]=IOS&include=items&limit=10')
for s in subs['data']:
    print('submission', s['id'][:8], s['attributes'].get('state'), s['attributes'].get('submittedDate'))
for it in subs.get('included', []):
    if it['type'] == 'reviewSubmissionItems':
        print('  item', it['id'][:8], it['attributes'].get('state'), 'resolved:', it['attributes'].get('resolved'))

if mode != 'submit':
    sys.exit(0)

du, dp = os.environ.get('DEMO_USER', ''), os.environ.get('DEMO_PASS', '')
if hashlib.sha256(f'{du}:{dp}'.encode()).hexdigest() != os.environ.get('DEMO_SHA', ''):
    print('::error::demo inputs do not match demo_sha; not submitting'); sys.exit(1)
attrs = {}
if not demo_ok:
    attrs.update({'demoAccountName': du, 'demoAccountPassword': dp, 'demoAccountRequired': True})
if 'Delivery: we deliver' not in notes:
    attrs['notes'] = full[:4000]
if attrs:
    call('PATCH', f'/appStoreReviewDetails/{rd["id"]}', {'data': {'type': 'appStoreReviewDetails', 'id': rd['id'], 'attributes': attrs}})
    print('review details updated:', sorted(k for k in attrs if not k.startswith('demoAccountP')))

open_sub = next((s for s in subs['data'] if s['attributes'].get('state') == 'UNRESOLVED_ISSUES'), None)
if open_sub:
    items = call('GET', f'/reviewSubmissions/{open_sub["id"]}/items')['data']
    for it in items:
        if it['attributes'].get('state') != 'APPROVED' and not it['attributes'].get('resolved'):
            call('PATCH', f'/reviewSubmissionItems/{it["id"]}', {'data': {'type': 'reviewSubmissionItems', 'id': it['id'],
                 'attributes': {'resolved': True}}})
            print('item marked resolved', it['id'][:8])
    call('PATCH', f'/reviewSubmissions/{open_sub["id"]}', {'data': {'type': 'reviewSubmissions', 'id': open_sub['id'],
         'attributes': {'submitted': True}}})
    print('resubmitted', open_sub['id'][:8])
else:
    s = call('POST', '/reviewSubmissions', {'data': {'type': 'reviewSubmissions', 'attributes': {'platform': 'IOS'},
             'relationships': {'app': {'data': {'type': 'apps', 'id': app}}}}})['data']
    call('POST', '/reviewSubmissionItems', {'data': {'type': 'reviewSubmissionItems', 'relationships': {
         'reviewSubmission': {'data': {'type': 'reviewSubmissions', 'id': s['id']}},
         'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': v['id']}}}}})
    call('PATCH', f'/reviewSubmissions/{s["id"]}', {'data': {'type': 'reviewSubmissions', 'id': s['id'],
         'attributes': {'submitted': True}}})
    print('submitted new', s['id'][:8])

time.sleep(5)
v2 = call('GET', f'/appStoreVersions/{v["id"]}')['data']
print('version state now:', v2['attributes'].get('appStoreState'), '|', v2['attributes'].get('appVersionState'))
