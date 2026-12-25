from concurrent.futures import ThreadPoolExecutor
import re
from bs4 import BeautifulSoup
from stores import fetch

def inspect(url):
    try:
        r=fetch('https://'+url)
        print('::notice::',url,len(r.content),re.findall(r'(?i)sitemap:.*',r.text)[:10], ' '.join(r.text.split())[:280])
        if 'aksesuarix' in url and 'xml' not in url:
            s=BeautifulSoup(r.content,'html.parser')
            print('::notice::',sorted([a['href'] for a in s.select('a[href]') if 'aksesuarix.com/' in a['href']],key=len)[-5:], [a.get('src','') for a in s.select('img')][-6:])
    except Exception as e:
        print('::warning::',url,str(e)[:120])
if __name__=='__main__':
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(inspect,['www.aksesuarix.com/sitemap.xml','www.aksesuarix.com/erkek','www.aksesuarix.com/robots.txt','www.zara.com/robots.txt','www.bershka.com/robots.txt','www.pullandbear.com/robots.txt','www.fakemood.com/products.json?limit=3','giesto.com/products.json?limit=3']))
