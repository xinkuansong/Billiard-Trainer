"""Local responsive review, including all control paths."""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess, re
from readthrough import BASE,check
folder=BASE/'w6'
src=(folder/'ghosts.html').read_text()
chrome='/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
verify="""
const decoded={};
for (const [k,v] of Object.entries(assets)) {
  const pic=new Image();pic.src='data:image/jpeg;base64,'+v;
  pic.hidden=true;document.body.append(pic);decoded[k]=pic;
}
window.addEventListener('load',()=>{
  const seen=new Set();
  for (const c of el('camera').children) {
    c.click();
    for (const a of el('layer').children) {
      a.click();el('view').children[0].click();
      if(el('screen').children.length!==4)throw Error('grid');
      el('screen').children[1].click();
      for (const m of el('modes').children) {
        m.click();
        const img=el('screen').querySelector('img');
        const loaded=decoded[img.dataset.key];
        if(!loaded.complete||loaded.src!==img.src)throw Error('load');
        if(loaded.naturalWidth!==1920 || loaded.naturalHeight!==1080 || img.dataset.key!==[c,a,m].map(b=>b.dataset.value).join('-')) throw Error('mismatch');
        seen.add(img.dataset.key);
      }
    }
  }
  el('view').children[0].click();
  el('layer').children[0].click();
  el('camera').children[0].click();
  document.body.dataset.checked=[seen.size,document.documentElement.clientWidth,document.documentElement.scrollWidth,el('screen').children.length].join(',');
});
"""
with TemporaryDirectory() as t:
    d=Path(t)
    page=d/'check.html'
    page.write_text(src.replace('</script>',verify+'</script>'))
    cmd=[chrome,'--headless','--disable-gpu','--no-first-run','--no-default-browser-check',
         '--disable-background-networking','--user-data-dir='+str(d/'profile'),'--virtual-time-budget=12000']
    for width,height in ((1280,1060),(420,1140)):
        body=subprocess.check_output(cmd+[f'--window-size={width},{height}','--dump-dom',page.as_uri()],stderr=subprocess.DEVNULL)
        match=re.search(b'data-checked="([0-9,]+)"',body)
        check(match is not None,'control exercise incomplete')
        count,viewport,extent,grid=map(int,match[1].split(b','))
        check(count==36 and viewport==extent and grid==4,'layout')
        print([count,viewport,extent,grid])
    subprocess.run(cmd+['--window-size=1280,1040','--screenshot='+str(folder/'four-states.png'),
                        (folder/'ghosts.html').resolve().as_uri()],check=True,stderr=subprocess.DEVNULL)
