const fs=require('fs');const s=fs.readFileSync(__dirname+'/icons.js','utf8');const b=fs.readFileSync(__dirname+'/hunter.b64','utf8').trim();
fs.writeFileSync(__dirname+'/page.html',fs.readFileSync(__dirname+'/page_head.html','utf8')+s.replace('__HUNTER_B64__',b)+fs.readFileSync(__dirname+'/page_tail.html','utf8'));
