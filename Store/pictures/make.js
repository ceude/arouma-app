// The pictures for the App Store, 1320 x 2868 (iPhone 6.9 inch), nine for every language.
//   node make.js <folder with the parts> <folder for the results> [language ...]
// Parts: screen_<page>_<language>.png (pictures of the app from scripts/screens.sh), room_<language>.jpg, near_<language>.jpg,
// art_<artwork>_<language>.jpg, ground_green.jpg, ground_paper.jpg.
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const [parts, out, ...only] = process.argv.slice(2), here = __dirname, W = 1320, H = 2868;
const T = {
  ar: [
    ['room', 'شجرة عائلتك، لوحةً في صدر المجلس', 'من جدّكم الأول إلى أصغر حفيد'],
    ['tree', 'كل الأسماء في شجرة واحدة', 'قرّبها، وابحث، واعرف كل فرع'],
    ['paste', 'الصق القائمة، والشجرة تكبر', 'من الواتساب أو Excel أو بصوتك'],
    ['six', 'ست لوحات من تراثنا', 'وكلها باسم عائلتك'],
    ['near', 'كل ورقة اسم،<br>وكل غصن نسب', 'تفاصيل تُرى من قرب'],
    ['relation', 'مَن هو بالنسبة لك؟', 'الخيط الذهبي يصلكما بالجد الذي يجمعكما'],
    ['branches', 'لكل فرعٍ من يعرفه', 'أرسله لقريبك، يكمله، وأنت تعتمده'],
    ['wall', 'شاهدها على جدارك أولًا', 'واختر المقاس الذي يناسب المكان'],
    ['files', 'ملف جاهز للمطبعة', 'ملف رقمي تطبعه لدى المطابع، ولا تُشحن لوحة مطبوعة'],
  ],
  tr: [
    ['room', 'Ailenizin ağacı, duvarınızda bir tablo', 'İlk dededen en küçük toruna'],
    ['tree', 'Bütün isimler tek ağaçta', 'Yakınlaştırın, arayın, her dalı tanıyın'],
    ['paste', 'Listeyi yapıştırın, ağaç büyüsün', 'WhatsApp’tan, Excel’den ya da sesinizle'],
    ['six', 'Geleneğimizden altı tablo', 'Hepsi ailenizin adıyla'],
    ['near', 'Her yaprak bir isim,<br>her dal bir soy', 'Yakından bakılsın diye çizildi'],
    ['relation', 'Kim neyiniz olur?', 'Altın ip ikinizi ortak atanıza bağlar'],
    ['branches', 'Her dalı bilen tamamlasın', 'Gönderin, akrabanız doldursun, siz onaylayın'],
    ['wall', 'Önce duvarınızda görün', 'Yerinize uyan ölçüyü seçin'],
    ['files', 'Matbaaya hazır dosya', 'Dijital dosyadır, baskı yapılan yerlerde bastırabilirsiniz'],
  ],
  en: [
    ['room', 'Your family tree, a work of art for your wall', 'From the first ancestor to the youngest grandchild'],
    ['tree', 'Every name in one tree', 'Zoom in, search, know every branch'],
    ['paste', 'Paste a list, watch the tree grow', 'From WhatsApp, from Excel or by voice'],
    ['six', 'Six artworks from our heritage', 'Each one made with your family’s name'],
    ['near', 'Every leaf a name,<br>every bough a lineage', 'Drawn to be seen up close'],
    ['relation', 'How are you related?', 'A golden thread joins you at your shared ancestor'],
    ['branches', 'Each branch by those who know it', 'Send it, a relative completes it, you approve'],
    ['wall', 'See it on your wall first', 'Choose the size that fits the room'],
    ['files', 'Ready for the print shop', 'A digital file for any print shop. Nothing is shipped'],
  ],
};
const GREEN = new Set(['paste', 'relation', 'wall']);            // the others stand on paper
const type = f => (f.endsWith('png') ? 'image/png' : f.endsWith('ttf') ? 'font/ttf' : 'image/jpeg');
const data = f => `data:${type(f)};base64,${fs.readFileSync(f).toString('base64')}`;
const part = n => { for (const e of ['.png', '.jpg']) { const f = path.join(parts, n + e); if (fs.existsSync(f)) return data(f); } throw new Error('missing part ' + n); };
const engine = path.join(here, '../../Engine/fonts/'), app = path.join(here, '../../App/Resources/Fonts/');
const FONTS = [['Amiri', 700, engine + 'Amiri-Bold.ttf'], ['Plex', 500, app + 'IBMPlexSans-Medium.ttf'], ['PlexAr', 500, app + 'IBMPlexSansArabic-Medium.ttf']]
  .map(([n, w, f]) => `@font-face{font-family:${n};font-weight:${w};src:url(${data(f)})}`).join('');
const CSS = `${FONTS}
*{box-sizing:border-box;margin:0}body{width:${W}px;height:${H}px;overflow:hidden;position:relative;font-family:Plex,PlexAr}
.bg{position:absolute;inset:0;background-size:cover}
.words{position:absolute;left:84px;right:84px;top:0;height:600px;display:flex;flex-direction:column;justify-content:center;align-items:center;text-align:center;gap:22px}
h1{font:700 104px/1.22 Amiri;text-wrap:balance}h1:lang(ar){font-size:116px;line-height:1.34}
p{font-weight:500;font-size:45px;line-height:1.36;text-wrap:balance}p:lang(ar){font-family:PlexAr,Plex;font-size:47px;line-height:1.5}
.pale h1{color:#F0D79A}.pale p{color:#F3EEDF}.dark h1{color:#12372A}.dark p{color:#33473D}
.phone{position:absolute;left:50%;transform:translateX(-50%);top:612px;width:1012px;padding:17px;border-radius:150px;background:linear-gradient(105deg,#3a3d3b,#141715 12%,#0e100f 88%,#454846);box-shadow:0 0 0 3px #00000055,0 46px 90px #00000066,0 14px 26px #00000055}
.phone img{display:block;width:978px;height:2125px;border-radius:134px;object-fit:cover;object-position:top}
.wall{position:absolute;left:96px;right:96px;top:596px;display:grid;grid-template-columns:1fr 1fr;gap:52px 60px;justify-items:center}
.fr{padding:13px;background:linear-gradient(120deg,#6b482b,#3f2817 55%,#573822);box-shadow:0 2px 3px #0006,0 26px 38px #2a1a0a66,0 7px 12px #2a1a0a55}.fr img{display:block;width:474px;height:677px;box-shadow:0 0 0 2px #1c1007}`;
function page(l, [kind, big, small]) {
  const pale = kind === 'room' || kind === 'near' || GREEN.has(kind), words = extra => `<div class="words" ${extra || ''}><h1>${big}</h1><p>${small}</p></div>`;
  let b;
  if (kind === 'room') b = `<img class="bg" style="width:${W}px;height:${H}px;object-fit:cover" src="${part('room_' + l)}"><div class="bg" style="background:linear-gradient(#0b241bf2,#0b241bd9 13%,#0b241b80 21%,#0b241b00 30%)"></div>${words('style="height:640px"')}`;
  else if (kind === 'near') b = `<img class="bg" style="width:${W}px;height:${H}px;object-fit:cover" src="${part('near_' + l)}"><div class="bg" style="background:linear-gradient(#0f2e2200 74%,#0f2e2299 86%,#0f2e22cc)"></div>${words('style="top:auto;bottom:60px;height:560px"')}`;
  else if (kind === 'six') b = `<div class="bg" style="background-image:url(${part('ground_paper')})"></div>${words()}<div class="wall">${['mahtut', 'layl', 'najd', 'sadu', 'shamsa', 'nakhla'].map(a => `<div class="fr"><img src="${part('art_' + a + '_' + l)}"></div>`).join('')}</div>`;
  else b = `<div class="bg" style="background-image:url(${part(GREEN.has(kind) ? 'ground_green' : 'ground_paper')})"></div>${words()}<div class="phone"><img src="${part('screen_' + kind + '_' + l)}"></div>`;
  return `<!doctype html><html lang="${l}" dir="${l === 'ar' ? 'rtl' : 'ltr'}"><head><meta charset="utf-8"><style>${CSS}</style></head><body class="${pale ? 'pale' : 'dark'}">${b}</body></html>`;
}
(async () => {
  const b = await chromium.launch(), jobs = Object.keys(T).filter(l => !only.length || only.includes(l)).flatMap(l => T[l].map((t, i) => [l, t, i + 1])); let bad = 0;
  await Promise.all([0, 1].map(async () => {
    const p = await b.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 1 });
    for (let j; (j = jobs.shift());) {
      const [l, t, n] = j, d = path.join(out, l); fs.mkdirSync(d, { recursive: true });
      try {
        await p.setContent(page(l, t)); await p.evaluate(() => document.fonts.ready);
        const e = await p.evaluate(() => { const w = document.querySelector('.words'), r = w.getBoundingClientRect(), o = []; for (const c of w.children) { const q = c.getBoundingClientRect(); if (q.top < r.top - 1 || q.bottom > r.bottom + 1 || c.scrollWidth > c.clientWidth + 1) o.push(c.tagName); } for (const i of document.images) if (!i.naturalWidth) o.push('image'); return o; });
        const f = path.join(d, `${n}-${t[0]}.jpg`); await p.screenshot({ path: f, type: 'jpeg', quality: 93 }); console.log(f, e.length ? 'TOO LARGE ' + e : 'ok'); bad += e.length;
      } catch (e) { bad++; console.log(l, t[0], e.message.split('\n')[0]); }
    }
  }));
  await b.close(); process.exit(bad ? 1 : 0);
})();
