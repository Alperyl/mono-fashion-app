"""Check product discovery on the public storefronts."""
from concurrent.futures import ThreadPoolExecutor
from bs4 import BeautifulSoup
from stores import fetch

def inspect(url):
    try:
        r=fetch('https://'+url)
        s=BeautifulSoup(r.content,'html.parser')
        links=list(dict.fromkeys(a['href'] for a in s.select('a[href]') if len(a['href'])>30))
        if 'aksesuarix' in url and links:
            print('::notice::',url,links[-18:])
        print('::notice::',url,r.url,' '.join(s.stripped_strings)[:220],links[:3])
    except Exception as e:
        print('::warning::',url,str(e)[:120])

if __name__=='__main__':
    with ThreadPoolExecutor(5) as pool:
        list(pool.map(inspect,['www.atestudios.com','atestudios.com.tr','www.atestudios.com.tr','atestudios.co','www.aksesuarix.com/erkek','www.zara.com/tr/tr/','www.bershka.com/tr/erkek-c1010193856.html','www.pullandbear.com/tr/erkek-n6228','www.zara.com/robots.txt','www.bershka.com/robots.txt','www.pullandbear.com/robots.txt']))
