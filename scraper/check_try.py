import re, time
from stores import session
from bs4 import BeautifulSoup
from urllib.parse import urljoin
root="https://www.aksesuarix.com/"
def log(x):
 print("::notice::"+' '.join(str(x).split()).replace('%','%25')[:2600])
def read(url):
 r=session.get(url, timeout=25)
 log((url,r.status_code,list(session.cookies.keys())))
 return BeautifulSoup(r.content,'html.parser',from_encoding="utf8")
from aksesuarix import storefront,select_turkey,prices
session=storefront()
def status(r,*args,**kwargs):
 log((r.status_code,r.request.method,list(r.cookies.keys()),re.findall(r'"(?:GecerliUlke|GecerliBolge|ParaBirimi)":[^,]{1,12}',r.text)[:4]))
 if 'ajax.php' in r.url:log(r.text[:250])
session.hooks['response'].append(status)
log(select_turkey(session))
time.sleep(5)
s=read(root+'erkek?sayfa=1')
log(str(s.select_one('.product-item .price')))
for card in s.select('.product-item[data-id]')[:5]:
 a=card.select_one('a.image-inner')
 log((a.img.get('alt'),urljoin(root,a['href']),card.select_one('.price').get_text(' ',strip=True),prices(card.select_one('.price'))))
time.sleep(5)
p=read(root+'u/89748/black-grey-chaos-contrast-sweatpant-siyah-erkek-esofmanalti')
log(str(p.select_one('.price')))
