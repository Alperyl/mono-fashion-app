"""Check public Turkish storefronts before importing products."""
import json
from concurrent.futures import ThreadPoolExecutor
from bs4 import BeautifulSoup
from stores import DATA, fetch

def inspect(b):
    try:
        r = fetch(b['url'])
        s = BeautifulSoup(r.content,'html.parser')
        print('::notice::',b['name'],r.url,len(r.content),s.title.get_text(strip=True)[:85] if s.title else '',[a['href'] for a in s.select('a[href]') if a.img][:5], [a.get('src','')[:65] for a in s.select('script[src]')][:3])
    except Exception as e:
        print('::warning::',b['name'],str(e)[:150])

if __name__=='__main__':
    with ThreadPoolExecutor(5) as pool:
        list(pool.map(inspect,[b for b in json.loads((DATA/'brands.json').read_text()) if b['id'] not in (3,4)]))
