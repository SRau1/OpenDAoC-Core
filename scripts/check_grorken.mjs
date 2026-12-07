import fs from 'fs';

const dumps = [
  'C:/Users/Stephen/Desktop/OpenDAOC/db-dumps/dump-opendaoc-202606201147.sql',
  'C:/Users/Stephen/Desktop/OpenDAOC/db-dumps/dump-opendaoc-202606201343.sql',
  'C:/Users/Stephen/Desktop/OpenDAOC/db-dumps/dump-opendaoc-202606200227.sql',
];

function splitTuples(s) {
  const rows = [];
  let i = 0;
  while (i < s.length) {
    if (s[i] !== '(') { i++; continue; }
    i++;
    const fields = [];
    let cur = '';
    let inQ = false;
    while (i < s.length) {
      const ch = s[i];
      if (inQ) {
        if (ch === "'" && s[i + 1] === "'") { cur += "'"; i += 2; continue; }
        if (ch === "'") { inQ = false; i++; continue; }
        cur += ch; i++; continue;
      }
      if (ch === "'") { inQ = true; i++; continue; }
      if (ch === ',') { fields.push(cur); cur = ''; i++; continue; }
      if (ch === ')') { fields.push(cur); rows.push(fields); i++; break; }
      cur += ch; i++;
    }
  }
  return rows;
}

function decodeCreation(stats, race, level, primary, secondary, tertiary, bardSecondaryOnStr = false) {
  const rb = { STR: 60, CON: 60, DEX: 60, QUI: 60, INT: 60, PIE: 60, EMP: 60, CHR: 60 };
  const auto = { STR: 0, CON: 0, DEX: 0, QUI: 0, INT: 0, PIE: 0, EMP: 0, CHR: 0 };
  if (level > 5) {
    auto[primary] += level - 5;
    auto[secondary] += Math.floor((level - 6) / 2) + 1;
    auto[tertiary] += Math.floor((level - 6) / 3) + 1;
  }
  if (bardSecondaryOnStr) {
    auto.STR += auto.EMP;
    auto.EMP = 0;
  }
  let cost = 0;
  const creation = {};
  for (const st of Object.keys(rb)) {
    const above = stats[st] - rb[st] - auto[st];
    creation[st] = above;
    if (above > 0) cost += above + Math.max(0, above - 10) + Math.max(0, above - 15);
  }
  return { auto, creation, cost };
}

for (const dump of dumps) {
  const content = fs.readFileSync(dump, 'utf8');
  const m = content.match(/INSERT INTO `dolcharacters` VALUES (.+?);\r?\n\/\*!40000/s);
  if (!m) { console.log(dump, 'NO MATCH'); continue; }
  const rows = splitTuples(m[1]);
  const g = rows.find(r => r[23] === 'Grorken');
  if (!g) { console.log(dump.split('/').pop(), 'Grorken NOT FOUND'); continue; }
  const stats = { CON: +g[2], DEX: +g[3], STR: +g[4], QUI: +g[5], INT: +g[6], PIE: +g[7], EMP: +g[8], CHR: +g[9] };
  const level = +g[28];
  const preEmp = decodeCreation(stats, +g[27], level, 'CHR', 'EMP', 'CON', false);
  const postStr = decodeCreation(stats, +g[27], level, 'CHR', 'EMP', 'CON', true);
  console.log('===', dump.split('/').pop(), '===');
  console.log('Level:', level, 'Class:', g[29], 'Race:', g[27]);
  console.log('STR:', stats.STR, 'EMP:', stats.EMP, 'CHR:', stats.CHR, 'CON:', stats.CON, 'DEX:', stats.DEX);
  console.log('Decode CHR/EMP/CON (pre-bard_secondary):  cost=', preEmp.cost, 'creation=', Object.entries(preEmp.creation).filter(([,v])=>v>0).map(([k,v])=>`+${v} ${k}`).join(', '));
  console.log('Decode CHR/STR/CON (post-bard_secondary): cost=', postStr.cost, 'creation=', Object.entries(postStr.creation).filter(([,v])=>v>0).map(([k,v])=>`+${v} ${k}`).join(', '));
  const preExpected = { STR: 60, EMP: 83, CHR: 115, CON: 75, DEX: 75 };
  const postExpected = { STR: 83, EMP: 60, CHR: 115, CON: 75, DEX: 75 };
  const matchesPre = Object.keys(preExpected).every(k => stats[k] === preExpected[k]);
  const matchesPost = Object.keys(postExpected).every(k => stats[k] === postExpected[k]);
  console.log('Matches pre-bard_secondary expected:', matchesPre);
  console.log('Matches post-bard_secondary expected:', matchesPost);
  console.log();
}
