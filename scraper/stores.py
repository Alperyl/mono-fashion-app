"""Discover public storefront product pages and validate their structured data."""
import json
import re
from urllib.parse import urljoin, urlsplit

import requests
from bs4 import BeautifulSoup

STORES = {3: 'flawwears.com', 4: 'manchcollection.com'}
session = requests.Session()
session.headers.update({'User-Agent': 'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/131.0.0.0 Mobile Safari/537.36', 'Accept-Language': 'tr-TR,tr;q=0.9'})


def page(url):
    response = session.get(url, timeout=18)
    print('::notice::', urlsplit(url).hostname, response.status_code, len(response.content))
    response.raise_for_status()
    return BeautifulSoup(response.content, 'html.parser', from_encoding='utf-8')


def discover(host):
    root = 'https://' + host + '/'
    soup = page(root)
    links = list(dict.fromkeys(urljoin(root, a['href']).split('?')[0] for a in soup.select('a[href]')))
    links = [u for u in links if urlsplit(u).hostname in (host, 'www.' + host)]
    paths = [urlsplit(u).path for u in links if re.search('pantolon|sweat|baggy|oversize|tisort', u, re.I)]
    print('::notice::', host, soup.title.get_text(strip=True)[:70], len(links), paths[:10],
          [s.get('id') for s in soup.select('script[id]')][:8])
    return [urljoin(root, p) for p in paths]


if __name__ == '__main__':
    for host in STORES.values():
        try:
            links = discover(host)
            if links:
                soup = page(max(links, key=len))
                print('::notice::', host, [s.get_text(strip=True)[:800] for s in soup.select('script[type="application/ld+json"]')][:5],
                      [s.get('class') for s in soup.select('[class*=size], [class*=variant], [class*=beden]')][:10])
        except requests.RequestException as error:
            print('::warning::', str(error)[:140])
    for route in ['products.json?limit=2','sitemap.xml']:
        r = session.get('https://manchcollection.com/'+route,timeout=18)
        print('::notice::',route,r.status_code,r.text[:380].replace('\n',' '))
    s=page('https://manchcollection.com/')
    print('::notice::', [a['href'] for a in s.select('a[href]') if a.find('img')][:16], [urlsplit(t['src']).path[:70] for t in s.select('script[src]')][:12])
