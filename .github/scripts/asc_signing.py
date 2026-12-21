"""توقيع نسخة App Store بدون جهاز مسجّل: عبر App Store Connect API.

setup   : ينشئ شهادة توزيع مؤقتة (مفتاح جديد) + ملف App Store profile، يثبّتهما في keychain مؤقت،
          ويعدّل إعداد Release لهدف Runner فقط إلى التوقيع اليدوي بهما.
cleanup : يلغي الشهادة ويحذف الـ profile (لا يؤثر على النسخ المرفوعة) ويحذف الـ keychain.

المتغيرات: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, RUNNER_TEMP, GITHUB_ENV, GITHUB_RUN_ID
"""
import base64, json, os, subprocess, sys, time, urllib.request, urllib.error

import jwt
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.primitives.serialization import pkcs12
from cryptography.x509.oid import NameOID

API = 'https://api.appstoreconnect.apple.com/v1'
BUNDLE = 'com.topadstore.topad'
# (المعرّف، معرّف إعداد Release للهدف في project.pbxproj، اسم المتغير في GITHUB_ENV)
TARGETS = [
    (BUNDLE, '97C147071CF9000F007C117D', 'PROFILE_NAME'),
    (BUNDLE + '.ImageNotification', 'E1A70000000000000000000F', 'PROFILE_NAME_EXT'),  # صور الإشعارات
]
TEAM = '9FXY974VSP'
TMP = os.environ['RUNNER_TEMP']
STATE = os.path.join(TMP, 'asc_state.json')
KC = os.path.join(TMP, 'signing.keychain-db')
KC_PASS = 'ci-' + os.environ.get('GITHUB_RUN_ID', 'x')


def token():
    key = open(os.environ['ASC_KEY_PATH']).read()
    now = int(time.time())
    return jwt.encode(
        {'iss': os.environ['ASC_ISSUER_ID'], 'iat': now, 'exp': now + 1100, 'aud': 'appstoreconnect-v1'},
        key, algorithm='ES256', headers={'kid': os.environ['ASC_KEY_ID'], 'typ': 'JWT'})


def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method, data=json.dumps(body).encode() if body else None)
    req.add_header('Authorization', 'Bearer ' + token())
    req.add_header('Content-Type', 'application/json')
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        msg = e.read().decode(errors='replace')
        print(f'::error::App Store Connect {method} {path} → {e.code}: {msg[:1500]}')
        raise SystemExit(1)


def sh(*a):
    subprocess.run(a, check=True)


def bundle_id(identifier, create):
    ids = call('GET', f'/bundleIds?filter[identifier]={identifier}&limit=50')['data']
    found = next((b for b in ids if b['attributes']['identifier'] == identifier), None)
    if found or not create:
        return found
    return call('POST', '/bundleIds', {'data': {'type': 'bundleIds', 'attributes': {
        'identifier': identifier, 'name': identifier.split('.')[-1], 'platform': 'IOS'}}})['data']


def enable_capability(bid, cap):
    """يفعّل ميزة على معرّف التطبيق إذا لم تكن مفعّلة (قبل إنشاء الـ profile حتى تدخل فيه)."""
    have = call('GET', f'/bundleIds/{bid}/bundleIdCapabilities')['data']
    if any(c['attributes']['capabilityType'] == cap for c in have):
        return
    call('POST', '/bundleIdCapabilities', {'data': {'type': 'bundleIdCapabilities',
        'attributes': {'capabilityType': cap, 'settings': []},
        'relationships': {'bundleId': {'data': {'type': 'bundleIds', 'id': bid}}}}})
    print('capability enabled:', cap)


def setup():
    # المعرّفات: التطبيق مسجّل يدوياً (مع الإشعارات)، والإضافات تُسجّل تلقائياً
    bundles = {}
    for ident, _, _ in TARGETS:
        b = bundle_id(ident, create=ident != BUNDLE)
        if not b:
            print(f'::error::المعرّف {ident} غير مسجّل في developer.apple.com ← Identifiers'); raise SystemExit(1)
        bundles[ident] = b
    enable_capability(bundles[BUNDLE]['id'], 'ASSOCIATED_DOMAINS')  # روابط المتجر تفتح في التطبيق (1.0.3)

    # شهادة توزيع مؤقتة بمفتاح جديد
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    csr = (x509.CertificateSigningRequestBuilder()
           .subject_name(x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, 'KingFuture CI')]))
           .sign(key, hashes.SHA256()))
    csr_pem = csr.public_bytes(serialization.Encoding.PEM).decode()
    cert = call('POST', '/certificates', {'data': {'type': 'certificates', 'attributes': {
        'csrContent': csr_pem, 'certificateType': 'DISTRIBUTION'}}})['data']
    state = {'cert': cert['id'], 'profiles': []}
    json.dump(state, open(STATE, 'w'))
    der = base64.b64decode(cert['attributes']['certificateContent'])
    p12 = pkcs12.serialize_key_and_certificates(
        b'ci', key, x509.load_der_x509_certificate(der), None,
        # macOS security لا يقبل تشفير PKCS12 الحديث (AES): نستخدم الصيغة القديمة 3DES + SHA1
        serialization.PrivateFormat.PKCS12.encryption_builder().kdf_rounds(50000)
        .key_cert_algorithm(pkcs12.PBES.PBESv1SHA1And3KeyTripleDESCBC).hmac_hash(hashes.SHA1())
        .build(KC_PASS.encode()))
    p12_path = os.path.join(TMP, 'dist.p12')
    open(p12_path, 'wb').write(p12)

    # keychain مؤقت
    sh('security', 'create-keychain', '-p', KC_PASS, KC)
    sh('security', 'set-keychain-settings', '-lut', '21600', KC)
    sh('security', 'unlock-keychain', '-p', KC_PASS, KC)
    sh('security', 'import', p12_path, '-k', KC, '-P', KC_PASS, '-T', '/usr/bin/codesign', '-T', '/usr/bin/security')
    sh('security', 'set-key-partition-list', '-S', 'apple-tool:,apple:,codesign:', '-s', '-k', KC_PASS, KC)
    cur = subprocess.run(['security', 'list-keychains', '-d', 'user'], capture_output=True, text=True).stdout
    sh('security', 'list-keychains', '-d', 'user', '-s', KC, *[l.strip().strip('"') for l in cur.split()])
    os.remove(p12_path)

    pdir = os.path.expanduser('~/Library/MobileDevice/Provisioning Profiles')
    os.makedirs(pdir, exist_ok=True)
    pbx = 'ios/Runner.xcodeproj/project.pbxproj'
    s = open(pbx).read()
    env = open(os.environ['GITHUB_ENV'], 'a')
    run = os.environ.get('GITHUB_RUN_ID', str(int(time.time())))
    for ident, cfg_id, var in TARGETS:
        # profile App Store لكل هدف مربوط بنفس الشهادة
        name = f'KingFuture CI {run} {ident.split(".")[-1]}'
        prof = call('POST', '/profiles', {'data': {'type': 'profiles',
            'attributes': {'name': name, 'profileType': 'IOS_APP_STORE'},
            'relationships': {'bundleId': {'data': {'type': 'bundleIds', 'id': bundles[ident]['id']}},
                              'certificates': {'data': [{'type': 'certificates', 'id': cert['id']}]}}}})['data']
        state['profiles'].append(prof['id'])
        json.dump(state, open(STATE, 'w'))
        uuid = prof['attributes']['uuid']
        open(os.path.join(pdir, uuid + '.mobileprovision'), 'wb').write(
            base64.b64decode(prof['attributes']['profileContent']))

        # إعداد Release لهذا الهدف فقط (الحزم والمكتبات بدون تغيير)
        start = s.index(f'{cfg_id} /* Release */ = {{')
        end = s.index('name = Release;', start)
        block = s[start:end]
        assert 'CODE_SIGN_STYLE = Automatic;' in block, f'Release block {cfg_id} not found'
        block = block.replace('CODE_SIGN_STYLE = Automatic;',
            'CODE_SIGN_STYLE = Manual;\n\t\t\t\tCODE_SIGN_IDENTITY = "Apple Distribution";\n'
            '\t\t\t\t"CODE_SIGN_IDENTITY[sdk=iphoneos*]" = "Apple Distribution";\n'
            f'\t\t\t\tPROVISIONING_PROFILE_SPECIFIER = "{name}";')
        s = s[:start] + block + s[end:]
        env.write(f'{var}={name}\n')
        print('signing ready:', ident, name)
    open(pbx, 'w').write(s)
    env.close()


def cleanup():
    if os.path.exists(STATE):
        st = json.load(open(STATE))
        for pid in st.get('profiles', []):
            try: call('DELETE', f'/profiles/{pid}')
            except SystemExit: pass
        if st.get('cert'):
            try: call('DELETE', f'/certificates/{st["cert"]}')
            except SystemExit: pass
        os.remove(STATE)
    subprocess.run(['security', 'delete-keychain', KC])


if __name__ == '__main__':
    {'setup': setup, 'cleanup': cleanup}[sys.argv[1]]()
