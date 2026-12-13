import http.server, json, os, sys, urllib.parse
ROOT=sys.argv[1]; MOCK=os.path.dirname(os.path.abspath(__file__)); B='http://localhost:8099'
P=[(1,'airpods','سماعات لاسلكية برو مع علبة شحن',24.5,32.0,12,'Topad'),
   (2,'headphones','سماعة رأس بلوتوث بعزل الضوضاء',39.9,None,5,'Sony'),
   (3,'watch','ساعة ذكية رياضية مقاومة للماء',29.75,35.0,0,'Huawei'),
   (4,'speaker','سماعة بلوتوث محمولة صوت قوي',15.0,None,8,'JBL'),
   (5,'phone','جوال ذكي 256 جيجا',119.0,135.0,3,'Samsung'),
   (6,'charger','شاحن سريع 65 واط',7.5,9.0,20,'Anker')]
EN={'airpods':'AirPods Pro Wireless Earbuds','headphones':'Noise Cancelling Bluetooth Headphones','watch':'Waterproof Smart Sports Watch','speaker':'Portable Bluetooth Speaker','phone':'Smartphone 256GB','charger':'65W Fast Charger'}
MODE={'m':''}
def prod(p): return {'id':p[0],'slug':p[1],'name':p[2],'name_en':EN[p[1]],'price':p[3],'old':p[4],'stock':p[5],'image':f'{B}/img/{p[1]}.jpg','brand':p[6],'preorder':p[1]=='watch','rating':{'average':4.0+(p[0]%9)/10,'count':12+p[0]*7}}
def detail(p):
    d=prod(p); d.update({'preorder_note':'يصل خلال 10 أيام','short_description':'منتج أصلي بضمان سنة من توباد.','description':'<p>منتج أصلي بضمان سنة كاملة، توصيل سريع داخل الكويت.</p>',
     'highlights':['ضمان سنة','توصيل خلال 24 ساعة','أصلي 100%'],'specs':[{'k':'الضمان','v':'سنة'},{'k':'اللون','v':'أسود'}],
     'sku':f'TP-{p[0]:04d}','images':[{'url':f'{B}/img/{p[1]}.jpg'}],'brand':{'name':p[6],'name_ar':p[6],'slug':p[6].lower(),'logo':f'{B}/img/speaker.jpg'},
     'categories':[{'name':'إلكترونيات','slug':'electronics'}],'rating':{'average':4.6,'count':18}}); return d
def item(n,i,l): return {'name':n,'image':f'{B}/img/{i}.jpg','link':l}
HOME={'slider':{'enabled':True,'autoplay':False,'interval':5,'effect':'slide','slides':[{'image':{'mobile':f'{B}/img/slide0.jpg'},'alt':'عروض','link':'/deals','fit':{}},{'image':{'mobile':f'{B}/img/slide1.jpg'},'alt':'ساعات','link':None,'fit':{}}]},
 'sections':[
  {'type':'categories','cards':[{'title':'سماعات','link':'/c/audio','items':[item('سماعات لاسلكية','airpods','/c/a'),item('سماعات رأس','headphones','/c/b'),item('مكبرات صوت','speaker','/c/c'),item('شواحن','charger','/c/d')]},
                                {'title':'أجهزة ذكية','link':'/c/smart','items':[item('ساعات','watch','/c/e'),item('جوالات','phone','/c/f'),item('شواحن','charger','/c/g'),item('سماعات','airpods','/c/h')]}]},
  {'type':'products','title':'الأكثر مبيعاً','layout':'strip','link':'/deals','products':[prod(p) for p in P]},
  {'type':'brands','title':'تسوق حسب العلامة التجارية'},
  {'type':'products','title':'وصل حديثاً','layout':'grid','products':[prod(p) for p in P[::-1]]}]}
ORDER={'number':'482913','status':'completed','status_ar':'مكتمل','created_at':'2026-12-08T18:20:00+03:00','payment_label':'الدفع عند الاستلام','payment_status_ar':'مدفوع',
 'history':[],'items':[{'name':P[0][2],'slug':'airpods','image':f'{B}/img/airpods.jpg','price':24.5,'qty':1,'total':24.5},{'name':P[3][2],'slug':'speaker','image':f'{B}/img/speaker.jpg','price':15.0,'qty':2,'total':30.0},{'name':P[2][2],'slug':'watch','image':f'{B}/img/watch.jpg','price':29.75,'qty':1,'total':29.75}],
 'subtotal':84.25,'discount':0,'shipping_fee':1.5,'total':85.75,'address':{'country_name':'الكويت','governorate':'حولي','area':'السالمية','block':'10','street':'5','house':'12','name':'أحمد','phone':'+96550000000'},
 'shipment':{'carrier':'courier','carrier_name':'مندوب المتجر','is_courier':True}}
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(s,*a,**k): super().__init__(*a,directory=ROOT,**k)
    def log_message(s,*a): pass
    def j(s,o,code=200,extra=None):
        b=json.dumps(o,ensure_ascii=False).encode(); s.send_response(code); s.send_header('Content-Type','application/json'); s.send_header('Content-Length',len(b))
        for k,v in (extra or {}).items(): s.send_header(k,v)
        s.end_headers(); s.wfile.write(b)
    def do_POST(s):
        n=int(s.headers.get('Content-Length') or 0); s.rfile.read(n)
        if s.path.startswith('/api/shipping/quote'):
            return s.j({'country':'KW','available':True,'min_order':50,'free_over':None,'options':[
                {'id':'standard','label':'توصيل عادي','eta':'خلال 24 ساعة','price':1.5},
                {'id':'express','label':'توصيل سريع','eta':'خلال 3 ساعات','price':3},
                {'id':'pickup','label':'الاستلام من المحل','eta':'يومياً 10 ص – 10 م','price':0,'detail':'السالمية، شارع سالم المبارك، مجمع البحر','pickup':True,'map_url':'https://maps.google.com','note':'جهّز رقم الطلب عند الاستلام'}]})
        if s.path.startswith('/api/cart/discount'): return s.j({'codes_enabled':True,'subtotal':44.75,'coupon':None,'offer':None,'error':None})
        s.j({'ok':True,'message':'تم'})
    def do_PUT(s): s.do_POST()
    def do_GET(s):
        u=urllib.parse.urlparse(s.path); p=u.path
        if p.startswith('/img/'):
            f=os.path.join(MOCK,p[1:]); b=open(f,'rb').read(); s.send_response(200); s.send_header('Content-Type','image/jpeg'); s.send_header('Content-Length',len(b)); s.end_headers(); s.wfile.write(b); return
        if not p.startswith('/api/'): return super().do_GET()
        a=p[5:]
        if MODE['m']=='offline' and a not in ('mode',):
            s.close_connection=True; s.connection.shutdown(2); return
        if a=='csrf': return s.j({},extra={'Set-Cookie':'XSRF-TOKEN=demo; Path=/'})
        if a=='home' and MODE['m']=='a':
            import copy; h=copy.deepcopy(HOME)
            for i,sl in enumerate(h['slider']['slides']): sl['image']['mobile']=f'{B}/img/aslide{i}.jpg'
            return s.j(h)
        if a=='home' and MODE['m']=='n':
            import copy; h=copy.deepcopy(HOME)
            for i,sl in enumerate(h['slider']['slides']): sl['image']['mobile']=f'{B}/img/nslide{i}.jpg'
            return s.j(h)
        if a=='home' and MODE['m']=='g':
            import copy; h=copy.deepcopy(HOME)
            for i,sl in enumerate(h['slider']['slides']): sl['image']['mobile']=f'{B}/img/gslide{i}.jpg'
            return s.j(h)
        if a=='home': return s.j(HOME)
        if a=='brands': return s.j({'brands':[{'slug':b.lower(),'name':b,'name_ar':b,'logo':f'{B}/img/logo_'+b.lower()+'.jpg','count':3} for b in ['Apple','Samsung','Sony','JBL','Anker','Huawei','Xiaomi','Topad']]})
        if a=='categories': return s.j({'categories':[{'id':i,'slug':f'c{i}','name':n,'image':f'{B}/img/{im}.jpg','children':[]} for i,(n,im) in enumerate([('سماعات','airpods'),('سماعات رأس','headphones'),('ساعات ذكية','watch'),('مكبرات صوت','speaker'),('جوالات','phone'),('شواحن','charger'),('إكسسوارات','charger'),('عروض','airpods')])]})
        if a=='settings/public':
            m=MODE['m']
            app={'min_version':'0.12.0' if m=='update' else '','latest_version':'','update_message':'نسخة جديدة من التطبيق متوفرة فيها مزايا وتحسينات. حدّث الآن.',
                 'maintenance':m=='maintenance','maintenance_message':'التطبيق تحت الصيانة لفترة قصيرة، وسنعود قريباً.','android_url':'','ios_url':''}
            pop={'id':7,'image':f'{B}/img/slide0.jpg','link':'/deals','button':'تسوّق العروض','frequency':'always'} if m=='popup' else None
            return s.j({'whatsapp':'96550000000','coupons_enabled':True,'delivery_notice':{'enabled':False},'min_order':{'KW':50},'questions':True,'app':app,'app_popup':pop,
                        'orders':{'customer_cancel':True,'returns':True,'returns_days':14}})
        if a=='mode': MODE['m']=urllib.parse.parse_qs(u.query).get('m',[''])[0]; return s.j({'ok':True})
        if a=='deals': return s.j({'products':[prod(x) for x in P]})
        if a=='orders/reasons': return s.j({'cancel':[{'code':'changed_mind','label':'غيّرت رأيي'},{'code':'wrong_item','label':'طلبت منتجاً خطأ'},{'code':'better_price','label':'وجدت سعراً أفضل'},{'code':'other','label':'سبب آخر'}],
                                            'return':[{'code':'defective','label':'المنتج لا يعمل أو فيه عيب'},{'code':'damaged','label':'وصل تالفاً أو مكسوراً'},{'code':'wrong_item','label':'وصلني منتج غير الذي طلبته'},{'code':'other','label':'سبب آخر'}]})
        if a.endswith('/questions'): return s.j({'enabled':True,'total':3,'pages':2,'page':1,'mine':[],'questions':[
            {'id':1,'name':'فهد','question':'هل تدعم الشحن اللاسلكي؟','answer':'نعم، العلبة تدعم الشحن اللاسلكي Qi.','created_at':'2026-12-02T10:00:00Z'},
            {'id':2,'name':'نورة','question':'كم مدة البطارية مع إلغاء الضوضاء؟','answer':'حوالي 6 ساعات للسماعات و30 ساعة مع العلبة.','created_at':'2026-11-28T10:00:00Z'}]})
        if a=='account/me':
            if MODE['m']=='login': return s.j({'customer':{'id':5,'name':'أحمد الكندري','email':'ahmad@example.com','phone_country':'KW','phone':'50000000','created_at':'2026-01-01'}})
            return s.j({'message':'unauth'},401)
        if a=='app/config': return s.j({'push':{'enabled':False}})
        if a=='orders/view':
            n=urllib.parse.parse_qs(u.query).get('n',[''])[0]
            if n=='1':
                o=dict(ORDER,number='482950',status='new',status_ar='جديد',shipment=None,can_cancel=True,can_return=False,returns=[],
                       address={'pickup':True,'name':'أحمد','phone':'+96550000000'},delivery={'label':'الاستلام من المحل','eta':'يومياً 10 ص – 10 م','address':'السالمية، شارع سالم المبارك، مجمع البحر','map_url':'https://maps.google.com'})
                o['items']=[dict(ORDER['items'][2],preorder=True)]
                return s.j({'order':o})
            return s.j({'order':dict(ORDER,can_cancel=False,can_return=True,return_until='2026-12-22T18:00:00Z',returns=[
                {'id':3,'type':'exchange','type_ar':'استبدال','reason_ar':'وصل تالفاً أو مكسوراً','status':'approved','status_ar':'تمت الموافقة','admin_note':'سيتواصل معك المندوب لاستبدال المنتج.','items':[{'name':P[3][2],'qty':1}],'images':[],'created_at':'2026-12-10T09:00:00Z'}])})
        if a.startswith('img'): pass
        if a=='search': return s.j({'products':[prod(x) for x in P]})
        if a=='site': return s.j({'store':{'phone':'+965 5000 0000','email':'info@example.com'},'footer':{'social':[
            {'type':'whatsapp','label':'واتساب','url':'https://wa.me/1'},{'type':'instagram','label':'انستقرام','url':'https://instagram.com'},{'type':'tiktok','label':'تيك توك','url':'https://tiktok.com'}],
            'columns':[{'links':[{'label':'من نحن','url':'/page/about'},{'label':'الشحن والتوصيل','url':'/page/shipping'}]}],
            'legal':[{'label':'سياسة الخصوصية','url':'/page/privacy'},{'label':'الشروط والأحكام','url':'/page/terms'}]}})
        if a.endswith('/blocks'): return s.j({'blocks':[]})
        if a.endswith('/reviews'): return s.j({'enabled':True,'pages':1,'total':0,'summary':{'average':4.6,'count':18,'distribution':{'5':13,'4':3,'3':1,'2':1,'1':0}},'reviews':[],'me':{}})
        if a.startswith('products/'):
            slug=a.split('/')[1]
            for x in P:
                if x[1]==slug: return s.j({'product':detail(x)})
        return s.j({'message':'not found'},404)
http.server.ThreadingHTTPServer(('127.0.0.1',8099),H).serve_forever()
