import gzip,re
from bs4 import BeautifulSoup
from stores import fetch
from concurrent.futures import ThreadPoolExecutor

def check(url):
    try:
        r=fetch('https://'+url)
        if 'xml' in url:
            body=(gzip.decompress(r.content) if r.content[:2]==b'\x1f\x8b' else r.content).decode()
            links=re.findall('<loc>(.*?)</loc>',body)
            print('::notice::',url,len(body),links[:2],[l for l in links if 'tr' in l.lower().split('/')[-1]][:4])
        else:
            s=BeautifulSoup(r.content,'html.parser')
            print('::notice::',url,r.url,' '.join(r.text.split())[:140], [t.get('content') for t in s.select('meta[property^="og:"]')][:6])
            print('::notice::',url,[a.get_text(strip=True)[:500] for a in s.select('script[type="application/ld+json"]')][-2:], [str(e)[:100] for e in s.select('[class*=beden], [class*=size], [class*=varyant]')][:6])
    except Exception as exc:
        print('::warning::',str(exc)[:150])
with ThreadPoolExecutor(5) as pool:
    list(pool.map(check,['atestudiostr.com/products.json?limit=2','atestudiostr.com/','www.aksesuarix.com/u/89748/black-grey-chaos-contrast-sweatpant-siyah-erkek-esofmanalti','www.zara.com/sitemaps/sitemap-index.xml.gz','www.bershka.com/sitemap/sitemap_indice.xml.gz','www.pullandbear.com/2/info/sitemaps/sitemap-index-products-pb.xml']))
