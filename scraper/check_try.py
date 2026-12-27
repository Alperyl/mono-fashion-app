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
log([a['src'].split('?')[0] for a in s.select('script[src]') if not a['src'].startswith("http") or "aksesuarix" in a["src"]])
log(str(s.select_one('.price')))
for a in s.find_all(string=re.compile(r'BÖLGE SEÇ|Bölge Seç|Türkiye$')):
 if len(a.strip())<60:log(str(a.parent.parent)[:650])
log(re.findall(r'.{0,40}(?:currency|region|country|bolge|paraBirimi).{0,65}',str(s),re.I)[:18])
time.sleep(8)
p=read(urljoin(root,s.select_one('a.image-inner[href*="/u/"]')['href']))
log(str(p.select_one('.price')))
log(re.findall(r'.{0,32}(?:priceCurrency|price["\x27]|TRY\b|USD\b|₺).{0,55}',str(p))[:20])
