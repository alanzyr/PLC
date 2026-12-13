const svg = document.querySelector('svg');
const url = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(new XMLSerializer().serializeToString(svg));
const img = new Image(); img.src = url; await img.decode();
const draw = n => { const c = document.createElement('canvas'); c.width = c.height = n; const x = c.getContext('2d'); x.imageSmoothingQuality = 'high'; x.drawImage(img, 0, 0, n, n); return [c, x]; };
const [big] = draw(512);
const [, ctx] = draw(64);
const d = ctx.getImageData(0, 0, 64, 64).data;
let bin = ''; for (let i = 0; i < d.length; i++) bin += String.fromCharCode(d[i]);
return JSON.stringify({ png: big.toDataURL('image/png').split(',')[1], rgba: btoa(bin) });
