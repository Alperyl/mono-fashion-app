const {chromium} = require('playwright-core');
(async()=>{
 const browser = await chromium.launch({channel:'chrome',headless:true});
 try {
  const page = await browser.newPage({viewport:{width:390,height:844}});
  page.on('pageerror',e=>console.log('::warning::'+e.message.slice(0,200)));
  page.on('console',m=>{if(m.type()==='error')console.log('::warning::'+m.text().slice(0,200))});
  const res = await page.goto('https://raw.githack.com/Alperyl/mono-fashion-app/gh-pages/index.html');
  console.log('::notice::'+res.status()+' '+await page.title());
  await page.waitForSelector('flutter-view',{timeout:40000});
  await page.waitForSelector('#loading',{state:'detached',timeout:20000});
  await page.waitForTimeout(3500);
  await page.mouse.click(180,650);
  await page.waitForTimeout(4500);
  const gender=await page.evaluate(()=>localStorage.getItem('flutter.defaultGender'));
  console.log('::notice::Gender '+gender);
  if(!gender)throw new Error('Gender selection failed');
 } finally {await browser.close()}
})().catch(e=>{console.error('::error::'+e.message.slice(0,280));process.exitCode=1});
