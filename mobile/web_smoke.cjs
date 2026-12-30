const {chromium} = require('playwright-core');
(async()=>{
 const browser = await chromium.launch({channel:'chrome',headless:true});
 try {
  const urls=['https://raw.githack.com/Alperyl/mono-fashion-app/gh-pages/index.html',
    'https://rawcdn.githack.com/Alperyl/mono-fashion-app/'+process.env.WEB_COMMIT+'/index.html',
    'https://alperyl.github.io/mono-fashion-app/'];
  let ok=0;
  await Promise.all(urls.map(async url=>{
   const page = await browser.newPage({viewport:{width:390,height:844}});
   let errors=0;
   const log=x=>console.log('::notice::'+new URL(url).host+' '+x.replace(/\s+/g,' ').slice(0,600));
   page.on('pageerror',e=>log(e.message));
   page.on('console',m=>{if(m.type()==='error'&&errors++<3)log(m.text())});
   try {
    const res = await page.goto(url);
    log(res.status()+' '+await page.title());
    if(!res.ok())return;
    if((await page.title()).includes('Notice')){
      log(await page.locator('body').innerText());
      log(await page.locator('button,a,input').evaluateAll(els=>els.map(e=>e.innerText+' '+e.tagName).join(' | ')));
      const next=page.getByText(/continue|proceed|view content|open page/i).last();
      await next.click({timeout:9000});
    }
    await page.waitForSelector('flutter-view',{timeout:45000});
    await page.waitForSelector('#loading',{state:'detached',timeout:20000});
    await page.waitForTimeout(4000);
    await page.mouse.click(180,650);
    await page.waitForTimeout(5500);
    const gender=await page.evaluate(()=>localStorage.getItem('flutter.defaultGender'));
    log('Gender '+gender+' '+await page.title());
    if(gender)ok++;
   } catch(e){log(e.message)}
  }));
  if(!ok)throw new Error('No verified public URL');
 } finally {await browser.close()}
})().catch(e=>{console.error('::error::'+e.message.slice(0,280));process.exitCode=1});
