// Thay chỗ trống số bản trong bài thử: node ghi-so-ban.mjs <thư mục nguồn> <thư mục ra> (TRUOC, CU, MOI lấy từ biến môi trường).
import { mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import path from 'node:path';
const [nguon, ra] = process.argv.slice(2);
mkdirSync(ra, { recursive: true });
for (const n of readdirSync(nguon)) {
  let t = readFileSync(path.join(nguon, n), 'utf8');
  for (const k of ['TRUOC', 'CU', 'MOI']) {
    const v = process.env[k];
    if (!/^\d+\.\d+\.\d+$/.test(v ?? '')) throw new Error(`Số bản ${k} không hợp lệ: ${v}`);
    t = t.replaceAll(`@RX_${k}@`, v.replaceAll('.', '\\.')).replaceAll(`@SO_${k}@`, v.replaceAll('.', '')).replaceAll(`@${k}@`, v);
  }
  if (/@(RX_|SO_)?(TRUOC|CU|MOI)@/.test(t)) throw new Error(`Còn chỗ trống số bản trong ${n}`);
  writeFileSync(path.join(ra, n), t, { mode: 0o755 });
}
