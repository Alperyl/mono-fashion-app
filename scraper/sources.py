"""Refresh the Shopify stores from their public product collections."""
import json
from concurrent.futures import ThreadPoolExecutor
from bs4 import BeautifulSoup
from stores import DATA, STORES, shopify, fetch, validate
from normalize import match, TYPES


def selection(brand):
    items = []
    try:
        products = fetch('https://'+STORES[brand]+'/products.json?limit=150').json()['products']
        products.sort(key=lambda p: 'gömlek' not in p['title'].lower())
        for row in products[:35]:
            if not row.get('images') or match(TYPES,row['title'],row.get('product_type'))=='Diğer':
                continue
            try:
                p = shopify(row,brand)
                if p and p['category']!='Diğer':
                    items.append(p)
            except (ValueError, KeyError, TypeError, IndexError, OSError) as e:
                if not items:
                    print('::warning::',brand,str(e)[:100])
            if len(items)>=8:
                break
    except (ValueError, KeyError, OSError) as e:
        print('::warning::',brand,str(e)[:100])
    print('::notice::',brand,len(items),'verified')
    return items


def refresh():
    path=DATA/'products.json'
    old=json.loads(path.read_text())
    dates={p['id']:p['added_at'] for p in old}
    with ThreadPoolExecutor(3) as pool:
        for brand,items in zip([5,6,7],pool.map(selection,[5,6,7])):
            if len(items)<3:
                continue
            for p in items:
                p['added_at']=dates.get(p['id'],p['added_at'])
            old=items+[p for p in old if p['brand']!=brand or not p.get('product_url')]
    validate(json.loads((DATA/'brands.json').read_text()),old,json.loads((DATA/'outfits.json').read_text()))
    path.write_text(json.dumps(old,ensure_ascii=False,indent=2)+'\n')


if __name__=='__main__':
    refresh()
    url='https://www.aksesuarix.com/u/89748/black-grey-chaos-contrast-sweatpant-siyah-erkek-esofmanalti'
    s=BeautifulSoup(fetch(url).content,'html.parser')
    for t in s.select('script[type="application/ld+json"]'):
        d=json.loads(t.get_text())
        if 'offers' in d:
            print('::notice::',str(d['offers'])[:500])
    print('::notice::',[str(t)[:135] for t in s.find_all(string=lambda x:x and x.strip() in ['S','M','L','XL','TRY','TL']) for t in [t.parent]][:10])
