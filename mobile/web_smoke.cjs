const {chromium} = require('playwright-core');
(async()=>{
 const browser = await chromium.launch({channel:'chrome',headless:true});
 try {
  const urls=['https://raw.githack.com/Alperyl/mono-fashion-app/gh-pages/index.html',
    'https://rawcdn.githack.com/Alperyl/mono-fashion-app/'+process.env.WEB_COMMIT+'/index.html'];
  let ok=0;
  await Promise.all(urls.map(async url=>{
   const page = await browser.newPage({viewport:{width:390,height:844}});
   let errors=0, photos=0;
   page.on('response',res=>{
    if(res.ok() && res.headers()['content-type']?.startsWith('image/') &&
        new URL(res.url()).hostname !== new URL(url).hostname) photos++;
   });
   const log=x=>console.log('::notice::'+new URL(url).host+' '+x.replace(/\s+/g,' ').slice(0,600));
   page.on('pageerror',e=>log(e.message));
   page.on('console',m=>{if(m.type()==='error'&&errors++<2)log(m.text())});
   try {
    const res = await page.goto(url);
    log(res.status()+' '+await page.title());
    if(!res.ok())return;
    if((await page.title()).includes('Notice')){
      const next=page.getByRole("button",{name:"Open the page"});
      await next.click({timeout:9000});
    }
    await page.waitForSelector('flutter-view',{timeout:45000});
    await page.waitForSelector('#loading',{state:'detached',timeout:20000});
    await page.waitForTimeout(4000);
    await page.mouse.click(180,650);
    await page.waitForTimeout(9000);
    const gender=await page.evaluate(()=>localStorage.getItem('flutter.defaultGender'));
    log('Gender '+gender+' '+await page.title());
    // CanvasKit draws decoded images directly onto the canvas, without img nodes.
    const card = await page.screenshot({clip:{x:22,y:250,width:140,height:182}});
    log('Image responses '+photos+', first product PNG bytes '+card.length);
    if(gender && photos>0 && card.length>4000)ok++;
   } catch(e){log(e.message)}
  }));
  if(!ok)throw new Error('No verified public URL');
 } finally {await browser.close()}
})().catch(e=>{console.error('::error::'+e.message.slice(0,280));process.exitCode=1});
