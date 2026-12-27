from aksesuarix import storefront,select_turkey,prices,listing,ROOT
from sitemap import _accessory_pages
from itertools import islice
from urllib.parse import urljoin
from bs4 import BeautifulSoup
import time
with storefront() as client:
 country=select_turkey(client)
 html=listing(client,ROOT+'erkek?sayfa=1',country)
 details={}
 for card in html.select(".product-item[data-id]"):
  link=card.select_one("a.image-inner")
  url=urljoin(ROOT,link["href"]).split("?")[0]
  details[url]=prices(card.select_one(".price"))
 rows=list(islice(_accessory_pages(lambda url:html),len(details)))
 print("::notice::",len(rows),"TRY")
 for item in [rows[i] for i in (0,4,5,6,7)]:
  url=item['product_url']
  print("::notice::",item["title"],url,item["price"],details[url])
 for i in (0,4):
  time.sleep(6)
  p=BeautifulSoup(client.get(rows[i]["product_url"],timeout=25).content,'html.parser',from_encoding='utf8')
  amounts=prices(p.select_one('.price'))
  print("::notice::",rows[i]['title'],amounts)
  assert amounts==details[rows[i]['product_url']]
 time.sleep(4)
 page=listing(client,ROOT+'kadin?sayfa=1',country)
 print('::notice::',len([prices(c) for c in page.select('.product-item[data-id] .price')]),'TRY kadin')
