import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';

const args = process.argv.slice(2);
function getArg(name, fallback) {
  const prefix = `--${name}=`;
  const hit = args.find((x) => x.startsWith(prefix));
  return hit ? hit.slice(prefix.length) : fallback;
}

const workspace = getArg('workspace', 'C:/Users/tangz/Desktop/Vision');
const root = getArg('root', `${workspace}/book_ingestion/zengshan_buyi`);
const bookTitle = getArg('book-title', '增删卜易');
const sourceBasis = getArg('source', 'https://tjxsgw.com/iching/buyi/');
const manifestDir = `${root}/manifests`;
const outRoot = `${root}/semantic_annotations`;
const chunkOutDir = `${outRoot}/chunks`;
const chapterOutDir = `${outRoot}/chapters`;
const reportDir = `${root}/reports`;

if (!path.resolve(root).startsWith(path.resolve(workspace))) {
  throw new Error(`Refusing to write outside workspace: ${root}`);
}

fs.rmSync(outRoot, { recursive: true, force: true });
fs.mkdirSync(chunkOutDir, { recursive: true });
fs.mkdirSync(chapterOutDir, { recursive: true });
fs.mkdirSync(reportDir, { recursive: true });

const read = (p) => fs.readFileSync(p, 'utf8').replace(/^\uFEFF/, '');
const write = (p, s) => fs.writeFileSync(p, s, 'utf8');
const sha256 = (s) => crypto.createHash('sha256').update(s, 'utf8').digest('hex');
const short = (s, n = 96) => {
  const t = (s || '').replace(/\s+/g, ' ').trim();
  return t.length > n ? `${t.slice(0, n)}...` : t;
};
const mdEscape = (s) => (s || '').replace(/\|/g, '\\|');

const chapters = JSON.parse(read(`${manifestDir}/chapters_manifest.json`));
const chunks = JSON.parse(read(`${manifestDir}/chunks_manifest.json`));

const termCatalog = [
  ['用神', '取用'], ['元神', '取用'], ['忌神', '取用'], ['仇神', '取用'],
  ['世爻', '世应'], ['应爻', '世应'], ['世应', '世应'],
  ['父母', '六亲'], ['兄弟', '六亲'], ['子孙', '六亲'], ['妻财', '六亲'], ['官鬼', '六亲'],
  ['日辰', '日月'], ['月建', '日月'], ['月将', '日月'], ['太岁', '日月'],
  ['动爻', '动变'], ['变爻', '动变'], ['动变', '动变'], ['回头生', '动变'], ['回头克', '动变'],
  ['旬空', '空破'], ['空亡', '空破'], ['月破', '空破'], ['墓', '空破'], ['绝', '空破'],
  ['飞神', '飞伏'], ['伏神', '飞伏'], ['飞伏', '飞伏'],
  ['进神', '进退'], ['退神', '进退'],
  ['六合', '关系'], ['六冲', '关系'], ['三合', '关系'], ['三刑', '关系'], ['六害', '关系'],
  ['青龙', '六神'], ['朱雀', '六神'], ['勾陈', '六神'], ['螣蛇', '六神'], ['腾蛇', '六神'], ['白虎', '六神'], ['玄武', '六神'],
  ['黄金策', '书源'], ['千金赋', '书源'], ['易冒', '书源'], ['海底眼', '书源'],
  ['野鹤曰', '作者评语'], ['觉子曰', '作者评语'], ['余曰', '作者评语'], ['断曰', '作者评语'],
  ['求财', '门类'], ['婚姻', '门类'], ['疾病', '门类'], ['家宅', '门类'], ['出行', '门类'], ['行人', '门类'], ['功名', '门类'], ['寿元', '门类'], ['胎孕', '门类'], ['茔葬', '门类']
];

function getChunkText(chunkFile) {
  const content = read(chunkFile);
  const marker = '\n## Text\n';
  const idx = content.indexOf(marker);
  return idx >= 0 ? content.slice(idx + marker.length).trim() : content.trim();
}

function splitUnits(text) {
  return text
    .split(/(?<=[。！？；])|\n+/u)
    .map((x) => x.trim())
    .filter(Boolean);
}

function getTerms(text) {
  const hits = [];
  for (const [term, category] of termCatalog) {
    const escaped = term.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const count = (text.match(new RegExp(escaped, 'g')) || []).length;
    if (count > 0) hits.push({ term, category, count });
  }
  return hits.sort((a, b) => b.count - a.count || a.category.localeCompare(b.category, 'zh-CN'));
}

const ruleCue = /(宜|忌|不宜|最喜|最忌|喜|须|必须|若|如若|凡占|占.*者|主|必|许|难|不可|不利|为吉|为凶|有救|无救|应在|应于|待|逢|值|化|克|生|冲|合)/u;
const dictumCue = /(黄金策曰|古云|古以|旧注|原注|海底眼曰|易冒亦曰|诸书|前贤|旧系|谓之)/u;
const authorCue = /(野鹤曰|觉子曰|余曰|断曰|客曰|予曰|或曰|答曰)/u;
const caseCue = /(如|又如).{0,30}?(月|年).{0,8}?日.{0,20}?占.{0,80}?得/u;
const outcomeCue = /(果|后果|应|遂|竟|后|至|于.*日|于.*年|于.*月)/u;

function classifyChapter(title) {
  if (/序|目录/.test(title)) return 'front_matter';
  if (/八卦|卦象|八宫|浑天|六亲|世应|动变|用神|五行|四时|月将|日辰|六神|六合|六冲|三刑|暗动|动散|旬空|归魂|游魂/.test(title)) return 'foundation_rules';
  if (/月破|飞伏|进退|随鬼|独发|两现|星煞|黄金策|天时/.test(title)) return 'advanced_rules';
  if (/身命|终身|功名|寿元|趋避|父母|兄弟|子嗣|学业|求名|童试|科考|庭试|乡试|升选|在任|武试|从军|署印|面圣|养亲|修陵|官|品级/.test(title)) return 'career_family_life';
  if (/求财|开行|店|货|借贷|债|六畜|博|会|行险/.test(title)) return 'wealth_commerce';
  if (/婚姻|子嗣|父母否|纳宠|娶|胎孕|产|婴/.test(title)) return 'marriage_birth';
  if (/出行|舟行|行人|避讼|争|讼|罪/.test(title)) return 'travel_litigation';
  if (/疾病|痘疹|病源|鬼神|延医/.test(title)) return 'medicine_ritual';
  if (/家宅|盖造|宫室|动土|迁居|入火|宅|马房|猪圈|同居|衙|寺院/.test(title)) return 'dwelling_construction';
  if (/茔|地|穴|葬|祖|修补|冢/.test(title)) return 'burial_geomancy';
  return 'other';
}

function extractCases(units) {
  const cases = [];
  for (let i = 0; i < units.length; i++) {
    const u = units[i];
    if (!caseCue.test(u) && !(u.includes('占') && u.includes('得') && /月|年|日/.test(u))) continue;
    const context = [u, units[i + 1] || '', units[i + 2] || '', units[i + 3] || ''].join(' ');
    const date = short((context.match(/[甲乙丙丁戊己庚辛壬癸][子丑寅卯辰巳午未申酉戌亥]日|[子丑寅卯辰巳午未申酉戌亥]月|[甲乙丙丁戊己庚辛壬癸][子丑寅卯辰巳午未申酉戌亥]年/g) || []).join('、'), 60);
    const q = context.match(/占([^得。；]{1,60})得/u);
    const hex = context.match(/得([^。；\s]{1,24})(卦|之|变)?/u);
    const outcomeUnit = [units[i + 1] || '', units[i + 2] || '', units[i + 3] || '', units[i + 4] || ''].find((x) => outcomeCue.test(x)) || '';
    cases.push({
      cue: short(u, 120),
      date,
      question: q ? short(q[1], 80) : '',
      hexagram: hex ? short(hex[1], 40) : '',
      outcome: short(outcomeUnit, 140),
      annotation: '卦例用于把规则落到具体事项；应重点核对用神、世应、动爻、日月、空破及作者如何从条件推到结果。'
    });
  }
  return cases;
}

function extractRules(units) {
  const rules = [];
  for (const u of units) {
    if (u.length < 8) continue;
    if (ruleCue.test(u) || dictumCue.test(u)) {
      const type = dictumCue.test(u) ? '断语/旧说' : '规则句';
      rules.push({
        type,
        cue: short(u, 140),
        annotation: annotateRule(u)
      });
    }
  }
  return rules;
}

function extractAuthorNotes(units) {
  return units
    .filter((u) => authorCue.test(u))
    .slice(0, 50)
    .map((u) => ({ cue: short(u, 140), annotation: annotateAuthorNote(u) }));
}

function annotateRule(u) {
  const notes = [];
  if (/用神|主事爻/.test(u)) notes.push('围绕用神/主事爻确定判断焦点。');
  if (/日辰|月建|月将|太岁/.test(u)) notes.push('以时间权重判断爻力，不可脱离日月。');
  if (/动|化|变/.test(u)) notes.push('强调动变是事件发展的机制。');
  if (/空|破|墓|绝/.test(u)) notes.push('涉及爻的可用性、失效、待时或衰败。');
  if (/世|应/.test(u)) notes.push('涉及主客/彼我关系，但需按事项限制其适用范围。');
  if (/黄金策|旧注|古|诸书|易冒|海底眼/.test(u)) notes.push('这是与旧说或他书的对话，应标记为比较/校正材料。');
  if (/宜|忌|不宜|最喜|最忌/.test(u)) notes.push('包含明确取舍，可转写为知识库规则。');
  return notes.length ? notes.join(' ') : '规则性语句，需要结合章节门类和上下文解释。';
}

function annotateAuthorNote(u) {
  if (/野鹤曰|觉子曰|余曰/.test(u) && /谬|不验|宜删|看破|分占/.test(u)) {
    return '作者在校正旧说或提出分占/删改原则，是本书“增删”精神的关键证据。';
  }
  if (/断曰/.test(u)) return '这是卦例中的判断结论，应与前文卦象条件和后文验应一起读。';
  if (/客曰|予曰|或曰|答曰/.test(u)) return '问答体材料，用来说明疑难、反驳或规则边界。';
  return '作者评语，通常体现取舍、校正、经验判断或规则边界。';
}

function chunkAnnotation(chunk, text) {
  const units = splitUnits(text);
  const terms = getTerms(text);
  const rules = extractRules(units);
  const cases = extractCases(units);
  const authorNotes = extractAuthorNotes(units);
  const category = classifyChapter(chunk.ChapterTitle);
  const semanticStatus =
    cases.length || rules.length || authorNotes.length
      ? 'semantic_features_detected'
      : 'low_feature_density_or_short_text';
  return { units, terms, rules, cases, authorNotes, category, semanticStatus };
}

const annotations = [];
const chapterAgg = new Map();

for (const chunk of chunks) {
  const text = getChunkText(chunk.ChunkFile);
  const ann = chunkAnnotation(chunk, text);
  const outFile = `${chunkOutDir}/${chunk.ChunkId}_semantic.md`;
  const termLines = ann.terms.length
    ? ann.terms.slice(0, 30).map((t) => `- ${t.term} [${t.category}] x${t.count}`).join('\n')
    : '- No terms detected.';
  const ruleLines = ann.rules.length
    ? ann.rules.slice(0, 20).map((r, idx) => `### Rule ${idx + 1}: ${r.type}\n\n- Cue: ${r.cue}\n- Annotation: ${r.annotation}`).join('\n\n')
    : 'No rule cues detected.';
  const caseLines = ann.cases.length
    ? ann.cases.map((c, idx) => `### Case ${idx + 1}\n\n- Cue: ${c.cue}\n- Date markers: ${c.date || 'unavailable'}\n- Question: ${c.question || 'unavailable'}\n- Hexagram cue: ${c.hexagram || 'unavailable'}\n- Outcome cue: ${c.outcome || 'unavailable'}\n- Annotation: ${c.annotation}`).join('\n\n')
    : 'No case cues detected.';
  const authorLines = ann.authorNotes.length
    ? ann.authorNotes.slice(0, 20).map((a, idx) => `- Note ${idx + 1}: ${a.cue}\n  - Annotation: ${a.annotation}`).join('\n')
    : '- No author/commentary cues detected.';

  const md = `# ${chunk.ChunkId} - Semantic Annotation

## Source

- Book: ${bookTitle}
- Chapter: ${chunk.ChapterTitle}
- Source URL: ${chunk.SourceUrl}
- Chunk file: ${chunk.ChunkFile}
- Chunk SHA256: ${chunk.Sha256}
- Semantic status: ${ann.semanticStatus}
- Chapter category: ${ann.category}

## Semantic Scope

This chunk contains ${text.length} characters, ${ann.units.length} sentence/paragraph units, ${ann.rules.length} rule cues, ${ann.cases.length} case cues, ${ann.authorNotes.length} author/commentary cues, and ${ann.terms.length} predefined term hits.

## Terms

${termLines}

## Rules And Dicta

${ruleLines}

## Divination Cases

${caseLines}

## Authorial / Commentary Notes

${authorLines}

## Expert Reading Note

This annotation is a structured semantic pass. It identifies where rules, cases, and authorial corrections occur, and gives interpretive notes. It is not a philological critical edition; line-by-line historical collation still requires manual review against editions.
`;
  write(outFile, md);

  const record = {
    chunkId: chunk.ChunkId,
    chapterIndex: Number(chunk.ChapterIndex),
    chapterTitle: chunk.ChapterTitle,
    sourceUrl: chunk.SourceUrl,
    charCount: text.length,
    semanticStatus: ann.semanticStatus,
    category: ann.category,
    termHits: ann.terms.length,
    ruleCues: ann.rules.length,
    caseCues: ann.cases.length,
    authorNoteCues: ann.authorNotes.length,
    outputFile: outFile
  };
  annotations.push(record);

  const key = String(chunk.ChapterIndex);
  if (!chapterAgg.has(key)) {
    chapterAgg.set(key, {
      chapterIndex: Number(chunk.ChapterIndex),
      title: chunk.ChapterTitle,
      sourceUrl: chunk.SourceUrl,
      category: ann.category,
      chunks: 0,
      chars: 0,
      rules: 0,
      cases: 0,
      authorNotes: 0,
      termTotals: new Map(),
      files: []
    });
  }
  const agg = chapterAgg.get(key);
  agg.chunks++;
  agg.chars += text.length;
  agg.rules += ann.rules.length;
  agg.cases += ann.cases.length;
  agg.authorNotes += ann.authorNotes.length;
  agg.files.push(outFile);
  for (const t of ann.terms) {
    agg.termTotals.set(t.term, (agg.termTotals.get(t.term) || 0) + t.count);
  }
}

for (const agg of chapterAgg.values()) {
  const topTerms = [...agg.termTotals.entries()].sort((a, b) => b[1] - a[1]).slice(0, 20);
  const chapterLabel = `CH${String(agg.chapterIndex).padStart(3, '0')}`;
  const md = `# ${chapterLabel} - ${agg.title} - Chapter Semantic Annotation

## Source

- Source URL: ${agg.sourceUrl}
- Category: ${agg.category}
- Chunks annotated: ${agg.chunks}
- Characters covered: ${agg.chars}

## Semantic Metrics

- Rule/dictum cues: ${agg.rules}
- Divination case cues: ${agg.cases}
- Author/commentary cues: ${agg.authorNotes}

## Top Terms

${topTerms.length ? topTerms.map(([term, count]) => `- ${term}: ${count}`).join('\n') : '- No terms detected.'}

## Chapter-Level Reading

${chapterReading(agg)}

## Chunk Annotation Files

${agg.files.map((f) => `- ${f}`).join('\n')}
`;
  write(`${chapterOutDir}/${chapterLabel}_${safeFile(agg.title)}_semantic.md`, md);
}

function chapterReading(agg) {
  if (agg.category === 'front_matter') return '本章属于序目录层，主要说明全书缘起、目录结构、学习路径和作者自我定位。阅读时应把它作为全书方法论入口，而非具体断卦规则。';
  if (agg.category === 'foundation_rules') return '本章属于基础规则层，主要用于建立六爻盘的语法。应优先抽取为术语定义、判断条件和规则优先级。';
  if (agg.category === 'advanced_rules') return '本章属于高级规则层，处理月破、飞伏、进退、独发、两现、黄金策等复杂条件，是全书规则校正和断语解释的密集区域。';
  if (agg.category === 'career_family_life') return '本章属于身命家庭功名层，将基础规则落到个人长期趋势、科举仕途和六亲关系。阅读时应区分历史制度语境和现代可用解释。';
  if (agg.category === 'wealth_commerce') return '本章属于财富商业层，以妻财、兄弟、子孙、世应和动变为核心，关注得财、破财、交易方向和经营风险。';
  if (agg.category === 'marriage_birth') return '本章属于婚姻生育层，重点在财官取用、世应关系、子嗣胎孕和历史婚姻制度语境。现代使用需避免价值偏见。';
  if (agg.category === 'travel_litigation') return '本章属于出行诉讼层，重点在行人、路途、争讼、罪责和风险避让，应与现实法律安全边界区分。';
  if (agg.category === 'medicine_ritual') return '本章属于疾病医疗层，重点在用神旺衰、子孙为医药、官鬼为病灾等传统规则。只能作历史术数研究，不可替代医学。';
  if (agg.category === 'dwelling_construction') return '本章属于家宅营造层，关注宅舍、动土、迁居、六亲安危和空间类象。应与现代建筑安全分开。';
  if (agg.category === 'burial_geomancy') return '本章属于阴宅地理层，重点在父母爻、世爻、子孙、地形、修补和分占法，含强烈历史风水语境。';
  return '本章为其他类别，需要结合上下文继续人工解释。';
}

function safeFile(s) {
  return (s || 'chapter').replace(/[\\/:*?"<>|\s]+/g, '_').slice(0, 80);
}

function csvEscape(v) {
  const s = String(v ?? '');
  return /[",\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
}

const csvHeader = ['chunkId','chapterIndex','chapterTitle','sourceUrl','charCount','semanticStatus','category','termHits','ruleCues','caseCues','authorNoteCues','outputFile'];
const csv = [csvHeader.join(',')].concat(
  annotations.map((r) => csvHeader.map((h) => csvEscape(r[h])).join(','))
).join('\n');
write(`${outRoot}/semantic_manifest.csv`, csv);
write(`${outRoot}/semantic_manifest.json`, JSON.stringify(annotations, null, 2));

const totals = annotations.reduce((a, r) => {
  a.chunks++;
  a.chars += r.charCount;
  a.rules += r.ruleCues;
  a.cases += r.caseCues;
  a.authorNotes += r.authorNoteCues;
  a.termHits += r.termHits;
  a.withCases += r.caseCues > 0 ? 1 : 0;
  a.withRules += r.ruleCues > 0 ? 1 : 0;
  a.lowFeature += r.semanticStatus === 'low_feature_density_or_short_text' ? 1 : 0;
  a.categories[r.category] = (a.categories[r.category] || 0) + 1;
  return a;
}, { chunks: 0, chars: 0, rules: 0, cases: 0, authorNotes: 0, termHits: 0, withCases: 0, withRules: 0, lowFeature: 0, categories: {} });

const topChaptersByCases = [...chapterAgg.values()].sort((a, b) => b.cases - a.cases).slice(0, 15);
const topChaptersByRules = [...chapterAgg.values()].sort((a, b) => b.rules - a.rules).slice(0, 15);

const report = `# ${bookTitle} - Expert-Style Semantic Ingestion Report

## Status

- Status: SEMANTIC_STRUCTURE_PASS_COMPLETE
- Source basis: full readable web-source ingestion at ${sourceBasis}
- Input chunks: ${totals.chunks}
- Characters covered: ${totals.chars}
- Semantic annotation files: ${annotations.length}
- Chapter annotation files: ${chapterAgg.size}
- Rule/dictum cues detected: ${totals.rules}
- Divination case cues detected: ${totals.cases}
- Chunks containing case cues: ${totals.withCases}
- Author/commentary cues detected: ${totals.authorNotes}
- Chunks with rule cues: ${totals.withRules}
- Low feature-density chunks: ${totals.lowFeature}

## Category Coverage

${Object.entries(totals.categories).sort((a, b) => b[1] - a[1]).map(([k, v]) => `- ${k}: ${v} chunks`).join('\n')}

## Chapters With Most Case Cues

${topChaptersByCases.map((c) => `- CH${String(c.chapterIndex).padStart(3, '0')} ${c.title}: cases=${c.cases}, rules=${c.rules}, author_notes=${c.authorNotes}`).join('\n')}

## Chapters With Most Rule/Dictum Cues

${topChaptersByRules.map((c) => `- CH${String(c.chapterIndex).padStart(3, '0')} ${c.title}: rules=${c.rules}, cases=${c.cases}, author_notes=${c.authorNotes}`).join('\n')}

## Expert-Level Synthesis

Note: the default synthesis block is tuned for 《增删卜易》. When using this template for another book, rewrite this section from the generated chapter and chunk annotations rather than reusing these conclusions unchanged.

### 1. 本书的核心不是背断语，而是规则取舍

《增删卜易》反复通过“野鹤曰”“觉子曰”“余曰”校正旧注、黄金策、易冒、海底眼等传统说法。其精神是：断语必须服从用神、日月、动变、事项和实占验应。

### 2. 用神中心是全书总枢纽

所有门类最终都回到“所问何事，以何爻为用”。本书不鼓励一卦兼断所有事，尤其在地理、婚姻、疾病等章节中反复强调分占。

### 3. 日月是爻力的权重系统

月建、日辰不是装饰信息，而是判断旺衰、空破、冲合、生克是否有力的尺度。许多规则只有在日月条件下才成立。

### 4. 动变是事件发展的机制

动爻、变爻、回头生克、化空、化破、化鬼、化进退，是判断事情从当前走向未来的关键。

### 5. 空破不是简单的“无”

旬空、月破在近病、久病、婚姻、求财、功名、应期等场景中含义不同。空可待冲实，破可待填实，也可能表示无根或失效。

### 6. 世应重要但不能机械泛化

本书多次纠正“凡事重应”的误用。自占、代占、兼彼此、婚姻、求财等场景中，世应的权重必须服从事项。

### 7. 分占法是避免误断的高级原则

特别在地理、家宅、婚姻、六亲等章节，本书强调一卦问一事。问地形不等于问功名财福，问婚姻不等于兼断父母子嗣。

### 8. 卦例是规则校验装置

本书大量卦例不是故事附录，而是用来证明“某条旧说可删、某条规则可存、某个条件优先”的证据结构。

### 9. 门类章节反映历史社会结构

科举、仕宦、纳宠、仆役、家宅、阴宅、痘疹、延医等门类都带有明清社会制度和民俗背景。现代知识库必须保留历史语境，不能直接现代化套用。

### 10. 高风险应用必须降格为文献解释

疾病、产育、诉讼、工程营造、阴宅修补等内容只能作为传统术数文献研究，不能替代医学、法律、工程或安全判断。

## What This Pass Accomplishes

This pass gives every chunk a semantic annotation file and gives every chapter an aggregate semantic reading. It detects rules, cases, authorial comments, and terms, and links them back to the exact source URL and chunk file.

## What It Still Does Not Prove

- It does not prove that the web text is identical to the user's scanned PDF.
- It does not create a critical edition or compare variant readings.
- It does not guarantee flawless expert interpretation of every historical phrase.
- It is an expert-style structural semantic pass, not a finished scholarly commentary.

## Recommended Next Validation

1. Build a QA test set from the detected cases and rules.
2. Ask retrieval questions against random chunks and verify source linkage.
3. Manually review high-density chapters such as 增删黄金策千金赋、婚姻、疾病、求财、家宅、茔葬.
4. Add cross-book comparison with 《卜筮正宗》《易冒》《黄金策》.
`;

write(`${reportDir}/expert_semantic_ingestion_report.md`, report);
write(`${outRoot}/semantic_totals.json`, JSON.stringify(totals, null, 2));

console.log(JSON.stringify({
  status: 'SEMANTIC_STRUCTURE_PASS_COMPLETE',
  chunks: totals.chunks,
  chapters: chapterAgg.size,
  chars: totals.chars,
  ruleCues: totals.rules,
  caseCues: totals.cases,
  authorNoteCues: totals.authorNotes,
  outRoot,
  report: `${reportDir}/expert_semantic_ingestion_report.md`
}, null, 2));
