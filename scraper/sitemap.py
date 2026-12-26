import requests,re,time
for url in ['https://www.flawwears.com/sitemap/products/0.xml','https://www.flawwears.com/robots.txt','https://www.aksesuarix.com/sitemap.xml','https://www.aksesuarix.com/erkek']:
 time.sleep(.5)
 r=requests.get(url,timeout=25)
 print('::notice::',url,r.status_code,len(r.content),len(re.findall('<loc>',r.text)), ' '.join(r.text.split())[:700])
 if 'aksesuarix' in url:
    print('::notice::',re.findall('<url>.*?</url>',r.text,re.S)[550:551], re.findall(r'href="([^"]*(?:Page|page|sayfa)[^"]*)"',r.text)[:4])
    pos=r.text.find('/u/')
    print('::notice::',' '.join(r.text[pos:pos+1300].split())[:560])
