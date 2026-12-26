from stores import fetch
from bs4 import BeautifulSoup
import re
for url in ['https://www.aksesuarix.com/erkek','https://www.flawwears.com/erkek-pantolon']:
 s=BeautifulSoup(fetch(url).content,'html.parser')
 a=s.select_one('a.image-inner, .productItem a.detailLink')
 for n in range(5):
    print('::notice::',url,n,str(a.attrs)[:155], ' '.join(a.stripped_strings)[:230])
    a=a.parent
 print('::notice::',url,[(a.get_text(strip=True)[:24],a['href'][:80]) for a in s.select('a[href]') if re.search('sayfa=|page=|tum-urunler|tumu|yeni-gelenler',a['href'].lower())][:12])
 print('::notice::',url,[str(c)[:190] for c in s.select('select')][-4:])
