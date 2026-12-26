import re, collections
from stores import fetch
from bs4 import BeautifulSoup
for host in ('www.flawwears.com','www.aksesuarix.com'):
 try:
    r=fetch('https://'+host+'/sitemap.xml')
    urls=re.findall('<loc>(.*?)</loc>',r.text)
    print('::notice::',host,len(urls),urls[:4],urls[-3:],collections.Counter(u.split('/')[3] for u in urls if u.count('/')>=3).most_common(3),r.text[:200].replace('\n',' '))
    if 'flaw' in host:
        print('::notice::',fetch('https://'+host+'/robots.txt').text.replace('\n',' ')[:600])
 except Exception as e: print('::warning::',str(e))
