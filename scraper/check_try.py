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
s=read(root)
for name in ['theme-home.min.js','js.demeti.min.js']:
 js=session.get(root+'themes/aksesuarix/js/'+name).text
 log((name,len(js)))
 for term in ['UlkeSec','ParaBirimiSec','BolgeDegistir','ParaBirimiDegistir','GecerliBolge']:
  hits=list(re.finditer(term,js,re.I))
  if hits:log([js[m.start()-90:m.end()+220] for m in hits[:5]])
time.sleep(6)
p=read(root+'u/89748/black-grey-chaos-contrast-sweatpant-siyah-erkek-esofmanalti')
log(str(p.select_one('.price')))
log(re.findall(r'.{0,32}(?:priceCurrency|price["\x27]|TRY\b|USD\b|₺).{0,55}',str(p))[:20])
