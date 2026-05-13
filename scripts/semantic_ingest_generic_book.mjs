import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';

const args = process.argv.slice(2);

function getArg(name, fallback = '') {
  const prefix = `--${name}=`;
  const hit = args.find((x) => x.startsWith(prefix));
  return hit ? hit.slice(prefix.length) : fallback;
}

const workspace = getArg('workspace', 'C:/Users/tangz/Desktop/Vision');
const root = getArg('root', `${workspace}/book_ingestion/book`);
const bookTitle = getArg('book-title', 'Book');
const bookAuthor = getArg('book-author', '');
const sourceBasis = getArg('source', '');
const manifestDir = path.join(root, 'manifests');
const outRoot = path.join(root, 'semantic_annotations');
const chunkOutDir = path.join(outRoot, 'chunks');
const chapterOutDir = path.join(outRoot, 'chapters');
const reportDir = path.join(root, 'reports');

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
const short = (s, n = 120) => {
  const t = String(s || '').replace(/\s+/g, ' ').trim();
  return t.length > n ? `${t.slice(0, n)}...` : t;
};
const csv = (v) => `"${String(v ?? '').replace(/"/g, '""')}"`;

function asArray(value) {
  if (Array.isArray(value)) return value;
  if (!value) return [];
  return [value];
}

const chapters = asArray(JSON.parse(read(path.join(manifestDir, 'chapters_manifest.json'))));
const chunks = asArray(JSON.parse(read(path.join(manifestDir, 'chunks_manifest.json'))));

function readJsonIfExists(p, fallback) {
  if (!fs.existsSync(p)) return fallback;
  return JSON.parse(read(p));
}

const coverage = readJsonIfExists(path.join(reportDir, 'coverage_report.json'), {});

const termCatalog = [
  ['用神', '取用'], ['原神', '取用'], ['元神', '取用'], ['忌神', '取用'], ['仇神', '取用'], ['主象', '取用'],
  ['世爻', '世应'], ['应爻', '世应'], ['世应', '世应'], ['间爻', '世应'],
  ['父母', '六亲'], ['兄弟', '六亲'], ['子孙', '六亲'], ['妻财', '六亲'], ['官鬼', '六亲'], ['六亲', '六亲'],
  ['日辰', '日月'], ['月建', '日月'], ['月破', '空破'], ['旬空', '空破'], ['空亡', '空破'], ['出空', '空破'],
  ['动爻', '动变'], ['变爻', '动变'], ['发动', '动变'], ['回头生', '动变'], ['回头克', '动变'], ['暗动', '动变'],
  ['飞神', '飞伏'], ['伏神', '飞伏'], ['飞伏', '飞伏'],
  ['进神', '进退'], ['退神', '进退'], ['进退', '进退'],
  ['反吟', '反伏'], ['伏吟', '反伏'],
  ['六合', '关系'], ['六冲', '关系'], ['三合', '关系'], ['三刑', '关系'], ['六害', '关系'], ['合处逢冲', '关系'], ['冲中逢合', '关系'],
  ['长生', '生旺墓绝'], ['帝旺', '生旺墓绝'], ['墓', '生旺墓绝'], ['绝', '生旺墓绝'], ['绝处逢生', '生旺墓绝'], ['绝处逄生', '生旺墓绝'],
  ['青龙', '六兽'], ['朱雀', '六兽'], ['勾陈', '六兽'], ['螣蛇', '六兽'], ['腾蛇', '六兽'], ['白虎', '六兽'], ['玄武', '六兽'], ['六兽', '六兽'],
  ['黄金策', '书源'], ['千金赋', '书源'], ['天玄赋', '书源'], ['易林补遗', '书源'], ['卜筮全书', '书源'], ['增删卜易', '书源'], ['易隐', '书源'], ['易冒', '书源'],
  ['十八论', '结构'], ['十八问', '结构'], ['卜筮格言', '结构'], ['启蒙节要', '结构'], ['辨谬', '结构'], ['辟', '辨谬'], ['辨', '辨谬'],
  ['天时', '门类'], ['年时', '门类'], ['国朝', '门类'], ['征战', '门类'], ['身命', '门类'], ['婚姻', '门类'], ['产育', '门类'],
  ['病症', '门类'], ['病体', '门类'], ['医药', '门类'], ['鬼神', '门类'], ['种作', '门类'], ['蚕桑', '门类'], ['六畜', '门类'],
  ['求名', '门类'], ['仕宦', '门类'], ['求财', '门类'], ['家宅', '门类'], ['坟墓', '门类'], ['求师', '门类'], ['学馆', '门类'],
  ['词讼', '门类'], ['避乱', '门类'], ['逃亡', '门类'], ['失脱', '门类'], ['出行', '门类'], ['行人', '门类'], ['舟船', '门类'], ['娼家', '门类'], ['船家宅', '门类'],
  ['焦氏易林', '易林'], ['易林', '易林'], ['焦赣', '易林'], ['焦延寿', '易林'], ['尚秉和', '易林注'], ['俞琰', '易林序跋'],
  ['乾', '卦名'], ['坤', '卦名'], ['屯', '卦名'], ['蒙', '卦名'], ['需', '卦名'], ['讼', '卦名'], ['师', '卦名'], ['比', '卦名'], ['小畜', '卦名'], ['履', '卦名'], ['泰', '卦名'], ['否', '卦名'], ['同人', '卦名'], ['大有', '卦名'], ['谦', '卦名'], ['豫', '卦名'], ['随', '卦名'], ['蛊', '卦名'], ['临', '卦名'], ['观', '卦名'], ['噬嗑', '卦名'], ['贲', '卦名'], ['剥', '卦名'], ['复', '卦名'], ['无妄', '卦名'], ['大畜', '卦名'], ['颐', '卦名'], ['大过', '卦名'], ['坎', '卦名'], ['离', '卦名'], ['咸', '卦名'], ['恒', '卦名'], ['遁', '卦名'], ['大壮', '卦名'], ['晋', '卦名'], ['明夷', '卦名'], ['家人', '卦名'], ['睽', '卦名'], ['蹇', '卦名'], ['解', '卦名'], ['损', '卦名'], ['益', '卦名'], ['夬', '卦名'], ['姤', '卦名'], ['萃', '卦名'], ['升', '卦名'], ['困', '卦名'], ['井', '卦名'], ['革', '卦名'], ['鼎', '卦名'], ['震', '卦名'], ['艮', '卦名'], ['渐', '卦名'], ['归妹', '卦名'], ['丰', '卦名'], ['旅', '卦名'], ['巽', '卦名'], ['兑', '卦名'], ['涣', '卦名'], ['节', '卦名'], ['中孚', '卦名'], ['小过', '卦名'], ['既济', '卦名'], ['未济', '卦名'],
  ['伏象', '象例'], ['互卦', '象例'], ['通卦', '象例'], ['卦象', '象例'], ['象', '象例'], ['纳甲', '象例'], ['爻', '象例'], ['卦', '象例'],
  ['汲古', '校勘'], ['宋本', '校勘'], ['元本', '校勘'], ['依', '校勘'], ['误', '校勘'], ['衍文', '校勘'], ['删', '校勘'], ['校', '校勘'], ['按', '注解']
];

function getChunkText(chunkFile) {
  const content = read(chunkFile);
  const marker = '\n## Text\n';
  const idx = content.indexOf(marker);
  return idx >= 0 ? content.slice(idx + marker.length).trim() : content.trim();
}

function splitUnits(text) {
  return String(text || '')
    .split(/(?<=[。．！？；;?])|\n+/u)
    .map((x) => x.trim())
    .filter(Boolean);
}

function getTerms(text) {
  const hits = [];
  for (const [term, category] of termCatalog) {
    const escaped = term.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const count = (String(text).match(new RegExp(escaped, 'g')) || []).length;
    if (count > 0) hits.push({ term, category, count });
  }
  return hits.sort((a, b) => b.count - a.count || a.term.localeCompare(b.term, 'zh-CN'));
}

function classifyChapter(title) {
  if (bookTitle.includes('焦氏易林')) {
    if (/序|导言|例言|校勘|读者须知|说明|前言|目录|跋|书名页|Cover/i.test(title)) return 'yilin_front_matter';
    if (/焦氏易林注卷/.test(title)) return 'yilin_commentary_volume';
    if (/之第[一二三四五六七八九十百]+/.test(title)) return bookTitle.includes('注') ? 'yilin_commentary_hexagram' : 'yilin_primary_hexagram_forest';
    if (/卷[一二三四五六七八九十百]+/.test(title)) return bookTitle.includes('注') ? 'yilin_commentary_volume' : 'yilin_primary_volume';
    return 'yilin_other';
  }
  if (/目录|凡例|格言|卜筮正宗$/.test(title)) return 'front_matter';
  if (/启蒙|纳音|装卦|安世|六兽起例|月破定例/.test(title)) return 'foundation_apparatus';
  if (/用神分类|世应论|用神问答|原忌仇神|飞神|伏神|六兽评论|四生|月破论|旬空论|反吟|伏吟|旺相|合中带克|合处逢冲|绝处[逢逄]生|变出进退|卦有验不验/.test(title)) return 'core_eighteen_treatises';
  if (/^辟|^辨/.test(title)) return 'polemics_and_corrections';
  if (/黄金策|千金赋/.test(title)) return 'golden_policy_general';
  if (/^(天时|年时|国朝|征战|身命|婚姻|产育|进人口|病症|病体|医药|鬼神|种作|蚕桑|六畜|求名|仕宦|求财|家宅|坟墓|求师|学馆|词讼|避乱|逃亡|失脱|出行|行人|舟船|娼家|船家宅)$/.test(title)) return 'golden_policy_applied_domains';
  if (/^第.+问/.test(title)) return 'eighteen_questions_cases';
  if (/何知章|妖孽赋|搜鬼论/.test(title)) return 'omen_and_synthesis';
  return 'other';
}

const ruleCue = /(凡占|凡卜|俱以|以.+为用神|为用神|宜|不宜|不可|最喜|最怕|须|必须|当|应|若|如|乃|谓之|名为|主|断曰|黄金策云|古云|曰|云)/u;
const dictumCue = /(黄金策云|千金赋|古云|书曰|诀曰|旧注|原注|曰|云)/u;
const authorCue = /(王洪绪|刘诚意|余曰|予曰|断曰|答曰|问曰|客曰|或曰|予故|故辨|故辟|今予|余故|不然|谬|误)/u;
const yilinRuleCue = /(【[^】]+】|通《[^》]+》|伏《[^》]+》|按：|为[^。．！？；;?]{1,18}(象|卦|爻)|汲古|宋本|元本|依[^。．！？；;?]{1,24}(本|校|删)|衍文|误|从之|卦象|伏象|纳甲)/u;
const caseCue = /([甲乙丙丁戊己庚辛壬癸][子丑寅卯辰巳午未申酉戌亥].{0,8}(日|月|年)|一人|有人|予占|自占|代占|占.{0,30}得|卜.{0,30}得|得.{1,16}卦|断曰|果验|后验)/u;
const outcomeCue = /(果|验|后|应于|许.{0,8}日|至.{0,8}日|遂|乃|竟|不验)/u;

function annotateRule(unit) {
  if (bookTitle.includes('焦氏易林')) {
    const notes = [];
    if (/【[^】]+】/.test(unit)) notes.push('林辞条目：通常以变卦名标识一条易林诗辞或其注文。');
    if (/通《|伏《|伏象|互卦|卦象|纳甲|爻/.test(unit)) notes.push('象例解释：以卦象、伏象、通卦、纳甲或爻位说明林辞意象来源。');
    if (/汲古|宋本|元本|误|依|删|衍文|校/.test(unit)) notes.push('版本校勘：记录底本、异文、误字、衍文或点校取舍。');
    if (/按：|尚氏|丁云|陈朴园/.test(unit)) notes.push('注文评议：注者或前人解释用于连接文辞、象学与版本判断。');
    return notes.length ? notes.join(' ') : '易林语义线索：应按“本卦-之卦-林辞-象例/校勘”链条解释。';
  }
  const notes = [];
  if (/用神|主象|原神|忌神|仇神/.test(unit)) notes.push('取用体系：判断重心落在主事之爻及其生克链条。');
  if (/世|应/.test(unit)) notes.push('世应关系：用于区分己方、对方、主客及关系互动。');
  if (/日辰|月建|月破|旬空|空亡|出空/.test(unit)) notes.push('时令权重：以日月、空破、出空决定爻的有效性和应期。');
  if (/动|变|回头|暗动|进神|退神/.test(unit)) notes.push('动变机制：将静态卦象转为事件变化过程。');
  if (/飞神|伏神|飞伏/.test(unit)) notes.push('飞伏结构：处理用神不现、隐伏与显露。');
  if (/合|冲|刑|害|三合|六合|六冲/.test(unit)) notes.push('关系结构：以合冲刑害判定成败、阻隔、反复或转机。');
  if (/黄金策|千金赋|旧注|原注|古云|书曰/.test(unit)) notes.push('书源对话：此处引用或修订既有术数文本。');
  if (/谬|误|辟|辨|不然/.test(unit)) notes.push('辨谬校正：用于标出本书反对的旧说或偏说。');
  return notes.length ? notes.join(' ') : '规则性语句：需结合本章门类、用神、世应、日月动变共同解释。';
}

function extractRules(units) {
  const rules = [];
  for (const unit of units) {
    if (unit.length < 4) continue;
    if (ruleCue.test(unit) || dictumCue.test(unit) || (bookTitle.includes('焦氏易林') && yilinRuleCue.test(unit))) {
      rules.push({
        type: bookTitle.includes('焦氏易林') && yilinRuleCue.test(unit) ? '易林象例/校注' : (dictumCue.test(unit) ? '断语/书证' : '规则/判准'),
        cue: short(unit, 160),
        annotation: annotateRule(unit)
      });
    }
  }
  return rules;
}

function extractCases(units) {
  const cases = [];
  for (let i = 0; i < units.length; i++) {
    const unit = units[i];
    if (!caseCue.test(unit)) continue;
    const context = [unit, units[i + 1] || '', units[i + 2] || '', units[i + 3] || ''].join(' ');
    const date = (context.match(/[甲乙丙丁戊己庚辛壬癸][子丑寅卯辰巳午未申酉戌亥](?:日|月|年)?/g) || []).slice(0, 8).join('、');
    const question = context.match(/(?:占|卜|问)([^。．！？；;?]{1,50})/u);
    const hexagram = context.match(/得([^。．！？；;?\s]{1,24}卦)/u);
    const outcome = [unit, units[i + 1] || '', units[i + 2] || '', units[i + 3] || '', units[i + 4] || ''].find((x) => outcomeCue.test(x)) || '';
    cases.push({
      cue: short(unit, 150),
      date: date || 'unavailable',
      question: question ? short(question[0], 80) : 'unavailable',
      hexagram: hexagram ? short(hexagram[1], 60) : 'unavailable',
      outcome: outcome ? short(outcome, 160) : 'unavailable',
      annotation: '卦例线索：用于追踪起卦事项、卦象条件、断语理由与验辞之间的因果链。'
    });
  }
  return cases;
}

function extractAuthorNotes(units) {
  return units
    .filter((unit) => authorCue.test(unit) || (bookTitle.includes('焦氏易林') && /(按：|汲古|宋本|元本|依|误|校|删|衍文|尚氏|丁云|陈朴园|从之)/.test(unit)))
    .map((unit) => ({
      cue: short(unit, 160),
      annotation: bookTitle.includes('焦氏易林')
        ? '易林注释/校勘语气：标示卦象解释、版本异文、尚氏象学或点校取舍。'
        : (/谬|误|辟|辨/.test(unit)
        ? '校正/辨谬语气：标示本书对旧说、俗说或他书断法的取舍。'
        : '作者/问答/断案语气：应与前后卦例和规则链条合读。')
    }));
}

function expertNote(category, ann) {
  const parts = [];
  if (category === 'foundation_apparatus') parts.push('本块属于装卦、纳甲、五行、六亲、六兽等基础器具层，是后文断法能成立的底层符号系统。');
  if (category === 'core_eighteen_treatises') parts.push('本块属于十八论核心规则层，负责定义用神、飞伏、空破、反伏、进退、合冲等判准。');
  if (category === 'polemics_and_corrections') parts.push('本块属于辨谬层，应重点记录本书反对何种旧说，以及它用何种原则替代。');
  if (category === 'golden_policy_applied_domains') parts.push('本块属于黄金策门类层，是把通用规则投射到具体事项的检索入口。');
  if (category === 'eighteen_questions_cases') parts.push('本块属于十八问答卦例层，应重点追踪“问题-卦象-断曰-后验”的证成路径。');
  if (category === 'yilin_primary_hexagram_forest') parts.push('本块属于《焦氏易林》主文本的一宫易林：以本卦为纲，排列六十四变卦林辞。');
  if (category === 'yilin_commentary_hexagram' || category === 'yilin_commentary_volume') parts.push('本块属于《焦氏易林注》解释层：重点记录林辞、卦象解释、通卦/伏象、版本校勘和注文取舍。');
  if (category === 'yilin_front_matter') parts.push('本块属于序跋、导言、例言或校勘说明，是理解注解原则、版本系统和读法的入口。');
  if (ann.cases.length) parts.push(`检测到 ${ann.cases.length} 条卦例/验辞线索，可作为后续专家校注的优先对象。`);
  if (ann.rules.length) parts.push(`检测到 ${ann.rules.length} 条规则或断语线索，可抽象成知识库规则卡片。`);
  return parts.join(' ') || '本块语义密度较低或偏目录/短段，主要作为结构与检索定位材料。';
}

function annotateChunk(chunk, text) {
  const units = splitUnits(text);
  const terms = getTerms(text);
  const rules = extractRules(units);
  const cases = extractCases(units);
  const authorNotes = extractAuthorNotes(units);
  const category = classifyChapter(chunk.ChapterTitle);
  const semanticStatus = (rules.length || cases.length || authorNotes.length || terms.length)
    ? 'semantic_features_detected'
    : 'low_feature_density_or_short_text';
  return { units, terms, rules, cases, authorNotes, category, semanticStatus };
}

const annotations = [];
const chapterAgg = new Map();

for (const chunk of chunks) {
  const text = getChunkText(chunk.ChunkFile);
  const ann = annotateChunk(chunk, text);
  const outFile = path.join(chunkOutDir, `${chunk.ChunkId}_semantic.md`);
  const termLines = ann.terms.length
    ? ann.terms.slice(0, 40).map((t) => `- ${t.term} [${t.category}] x${t.count}`).join('\n')
    : '- No predefined terms detected.';
  const ruleLines = ann.rules.length
    ? ann.rules.slice(0, 25).map((r, idx) => `### Rule ${idx + 1}: ${r.type}\n\n- Cue: ${r.cue}\n- Annotation: ${r.annotation}`).join('\n\n')
    : 'No rule cues detected.';
  const caseLines = ann.cases.length
    ? ann.cases.slice(0, 25).map((c, idx) => `### Case ${idx + 1}\n\n- Cue: ${c.cue}\n- Date markers: ${c.date}\n- Question: ${c.question}\n- Hexagram cue: ${c.hexagram}\n- Outcome cue: ${c.outcome}\n- Annotation: ${c.annotation}`).join('\n\n')
    : 'No case cues detected.';
  const authorLines = ann.authorNotes.length
    ? ann.authorNotes.slice(0, 25).map((a, idx) => `- Note ${idx + 1}: ${a.cue}\n  - Annotation: ${a.annotation}`).join('\n')
    : '- No author/commentary cues detected.';

  write(outFile, `# ${chunk.ChunkId} - Semantic Annotation

## Source

- Book: ${bookTitle}
- Author: ${bookAuthor || 'unavailable'}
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

${expertNote(ann.category, ann)}
`);

  annotations.push({
    ChunkId: chunk.ChunkId,
    ChapterIndex: chunk.ChapterIndex,
    ChapterTitle: chunk.ChapterTitle,
    Category: ann.category,
    CharCount: text.length,
    UnitCount: ann.units.length,
    RuleCueCount: ann.rules.length,
    CaseCueCount: ann.cases.length,
    AuthorCueCount: ann.authorNotes.length,
    TermHitCount: ann.terms.reduce((sum, t) => sum + t.count, 0),
    SemanticStatus: ann.semanticStatus,
    SourceUrl: chunk.SourceUrl,
    ChunkFile: chunk.ChunkFile,
    SemanticFile: outFile,
    ChunkTextSha256: sha256(text)
  });

  const key = String(chunk.ChapterIndex);
  if (!chapterAgg.has(key)) {
    chapterAgg.set(key, {
      ChapterIndex: chunk.ChapterIndex,
      ChapterTitle: chunk.ChapterTitle,
      Category: ann.category,
      Chunks: 0,
      CharCount: 0,
      UnitCount: 0,
      RuleCueCount: 0,
      CaseCueCount: 0,
      AuthorCueCount: 0,
      TermHitCount: 0,
      Terms: new Map(),
      Files: []
    });
  }
  const agg = chapterAgg.get(key);
  agg.Chunks += 1;
  agg.CharCount += text.length;
  agg.UnitCount += ann.units.length;
  agg.RuleCueCount += ann.rules.length;
  agg.CaseCueCount += ann.cases.length;
  agg.AuthorCueCount += ann.authorNotes.length;
  agg.TermHitCount += ann.terms.reduce((sum, t) => sum + t.count, 0);
  for (const term of ann.terms) {
    const k = `${term.term}\t${term.category}`;
    agg.Terms.set(k, (agg.Terms.get(k) || 0) + term.count);
  }
  agg.Files.push(outFile);
}

const chapterRows = [...chapterAgg.values()].sort((a, b) => Number(a.ChapterIndex) - Number(b.ChapterIndex));

for (const chapter of chapterRows) {
  const topTerms = [...chapter.Terms.entries()]
    .map(([k, count]) => {
      const [term, category] = k.split('\t');
      return { term, category, count };
    })
    .sort((a, b) => b.count - a.count || a.term.localeCompare(b.term, 'zh-CN'))
    .slice(0, 30);

  write(path.join(chapterOutDir, `CH${String(chapter.ChapterIndex).padStart(3, '0')}_semantic.md`), `# CH${String(chapter.ChapterIndex).padStart(3, '0')} - ${chapter.ChapterTitle}

## Scope

- Book: ${bookTitle}
- Chapter category: ${chapter.Category}
- Chunks: ${chapter.Chunks}
- Characters covered in semantic pass: ${chapter.CharCount}
- Sentence/paragraph units: ${chapter.UnitCount}
- Rule cues: ${chapter.RuleCueCount}
- Case cues: ${chapter.CaseCueCount}
- Author/commentary cues: ${chapter.AuthorCueCount}
- Term occurrences: ${chapter.TermHitCount}

## Top Terms

${topTerms.length ? topTerms.map((t) => `- ${t.term} [${t.category}] x${t.count}`).join('\n') : '- No predefined terms detected.'}

## Chunk Annotation Files

${chapter.Files.map((f) => `- ${f}`).join('\n')}
`);
}

const semanticManifestPath = path.join(manifestDir, 'semantic_manifest.csv');
const semanticManifest = [
  ['ChunkId', 'ChapterIndex', 'ChapterTitle', 'Category', 'CharCount', 'UnitCount', 'RuleCueCount', 'CaseCueCount', 'AuthorCueCount', 'TermHitCount', 'SemanticStatus', 'SourceUrl', 'ChunkFile', 'SemanticFile', 'ChunkTextSha256'].map(csv).join(','),
  ...annotations.map((row) => [
    row.ChunkId, row.ChapterIndex, row.ChapterTitle, row.Category, row.CharCount, row.UnitCount, row.RuleCueCount,
    row.CaseCueCount, row.AuthorCueCount, row.TermHitCount, row.SemanticStatus, row.SourceUrl, row.ChunkFile, row.SemanticFile, row.ChunkTextSha256
  ].map(csv).join(','))
].join('\n');
write(semanticManifestPath, semanticManifest);

const totals = {
  BookTitle: bookTitle,
  BookAuthor: bookAuthor || 'unavailable',
  Source: sourceBasis || coverage.Source || 'unavailable',
  SemanticStatus: 'SEMANTICALLY_INDEXED_AND_EXPERT_STYLE_ANNOTATED',
  Chapters: chapters.length,
  Chunks: chunks.length,
  SemanticChunkFiles: annotations.length,
  SemanticChapterFiles: chapterRows.length,
  TotalSemanticChars: annotations.reduce((sum, row) => sum + row.CharCount, 0),
  TotalUnits: annotations.reduce((sum, row) => sum + row.UnitCount, 0),
  TotalRuleCues: annotations.reduce((sum, row) => sum + row.RuleCueCount, 0),
  TotalCaseCues: annotations.reduce((sum, row) => sum + row.CaseCueCount, 0),
  TotalAuthorCues: annotations.reduce((sum, row) => sum + row.AuthorCueCount, 0),
  TotalTermOccurrences: annotations.reduce((sum, row) => sum + row.TermHitCount, 0),
  CategoryDistribution: Object.fromEntries(
    [...annotations.reduce((m, row) => m.set(row.Category, (m.get(row.Category) || 0) + 1), new Map()).entries()].sort()
  )
};
write(path.join(manifestDir, 'semantic_totals.json'), `${JSON.stringify(totals, null, 2)}\n`);

const categoryLines = Object.entries(totals.CategoryDistribution)
  .map(([category, count]) => `- ${category}: ${count} chunks`)
  .join('\n');

const bookSpecificSynthesis = bookTitle.includes('卜筮正宗') ? `
## Book-Specific Semantic Synthesis

1. 《卜筮正宗》的核心取向是“正宗化”：以用神、原神、忌神、仇神、飞伏、进退、反吟、伏吟、旬空、月破等作为卦内纲领，减少神煞、定位、互卦等机械旧说的权重。
2. “启蒙节要”是底层器具层，提供纳音、五行、地支、六亲、八宫、装卦、世应、六兽、月破、旬空等操作语言。
3. “十八论”是规则层，定义六爻判断的核心变量；其中缺失或未单独出现的标题应以本 EPUB 实际正文为准，不补造章节。
4. “辟谬/辨谬”是本书区别于《易林补遗》《卜筮全书》《增删卜易》等文本的关键层，必须单独检索，不能混作普通断语。
5. “黄金策总断千金赋直解”与后续门类是门类化应用层，把通用六爻规则落到天时、婚姻、求财、家宅、病症、词讼、逃亡、行人等事项。
6. “十八问答附占验”是卦例验证层，应重点追踪起卦问题、取用、动变、空破、合冲、断曰和果验之间的证成链。
7. 本书对病症、医药、鬼神、词讼等高风险领域的内容应作为历史术数文献理解，不作为现代医疗、法律或现实决策建议。
8. 与《增删卜易》相比，本书更强调体系整理、辨误和书源订正；与《黄金策》相比，它不是单纯赋文，而是带有王洪绪注释和校正式重构。
` : bookTitle.includes('焦氏易林') ? `
## Book-Specific Semantic Synthesis

1. 《焦氏易林》属于易占、易林、象辞系统，不是六爻纳甲断法；它以六十四本卦为纲，每一宫下列六十四“之卦”林辞，理论规模为 4096 条。
2. 主文本的知识单元应按“本卦之第几 -> 之卦 -> 林辞 -> 吉凶/事象/典故意象”来检索。
3. 注解本的知识单元应按“林辞条目 -> 卦象解释 -> 伏象/通卦/纳甲/爻位 -> 版本校勘 -> 注者按语”来检索。
4. 《焦氏易林注》重点不是重新占断，而是解释林辞为何从卦象中推出，且大量保留汲古、宋本、元本等异文取舍。
5. 与《卜筮正宗》《增删卜易》等六爻书不同，《焦氏易林》不以用神、世应、日月、动变为主轴；若与六爻知识库合用，必须标记为不同系统。
6. 主文本和注解本应成对使用：主文本提供林辞原貌，注解本提供象例、校勘和解释证据。若二者文字不同，应记录为异文，不可直接混并。
7. 本语义 pass 已识别条目、象例、校勘、注文线索；最终的专家级定论仍需逐条对照主文本、注本和版本系统。
` : `
## Book-Specific Semantic Synthesis

This report records a structured semantic pass over the provided book. For final scholarly conclusions, review the generated chapter and chunk annotations, then add manual collation and QA notes.
`;

write(path.join(reportDir, 'expert_semantic_ingestion_report.md'), `# ${bookTitle} Expert Semantic Ingestion Report

## Status

- Semantic status: ${totals.SemanticStatus}
- Book: ${bookTitle}
- Author: ${totals.BookAuthor}
- Source basis: ${totals.Source}
- Source ingestion status: ${coverage.IngestionStatus || 'unavailable'}
- Chapters/sections from manifest: ${totals.Chapters}
- Chunks from manifest: ${totals.Chunks}
- Semantic chunk annotations created: ${totals.SemanticChunkFiles}
- Semantic chapter annotations created: ${totals.SemanticChapterFiles}
- Semantic characters covered: ${totals.TotalSemanticChars}
- Sentence/paragraph units: ${totals.TotalUnits}
- Rule/dictum cues: ${totals.TotalRuleCues}
- Divination case cues: ${totals.TotalCaseCues}
- Author/commentary cues: ${totals.TotalAuthorCues}
- Term occurrences: ${totals.TotalTermOccurrences}

## Category Distribution

${categoryLines}

${bookSpecificSynthesis}

## What This Proves

- Every chunk listed in the chunk manifest was read back from disk and annotated.
- The pass separates rules, dicta, cases, author/commentary notes, terms, and chapter category.
- The output is suitable for Custom GPT Knowledge, vector database ingestion, and later manual expert review.

## What This Does Not Prove

- It is not a critical edition and does not collate variant editions.
- It does not claim perfect human-level mastery of every卦例; it creates an auditable semantic map so each detail can be retrieved, checked, and deepened.
- Chapter boundaries follow the readable EPUB text and inferred headings; where this EPUB lacks or merges headings, the report preserves that uncertainty instead of fabricating missing sections.
`);

const missingSemantic = chunks.filter((chunk) => !fs.existsSync(path.join(chunkOutDir, `${chunk.ChunkId}_semantic.md`)));
const missingChapterSemantic = chapters.filter((chapter) => !fs.existsSync(path.join(chapterOutDir, `CH${String(chapter.ChapterIndex).padStart(3, '0')}_semantic.md`)));
const manifestRows = annotations.length;
const semanticFiles = fs.readdirSync(chunkOutDir).filter((name) => name.endsWith('_semantic.md')).length;
const chapterFiles = fs.readdirSync(chapterOutDir).filter((name) => name.endsWith('_semantic.md')).length;

write(path.join(reportDir, 'semantic_validation_report.md'), `# ${bookTitle} Semantic Validation Report

## Checks

- Chunk manifest rows: ${chunks.length}
- Semantic manifest rows: ${manifestRows}
- Semantic chunk files: ${semanticFiles}
- Chapter manifest rows: ${chapters.length}
- Semantic chapter files: ${chapterFiles}
- Missing semantic chunk files: ${missingSemantic.length}
- Missing semantic chapter files: ${missingChapterSemantic.length}
- Every semantic annotation has source backlink: ${annotations.every((row) => row.SourceUrl && row.SemanticFile) ? 'PASS' : 'FAIL'}
- Semantic status: ${missingSemantic.length === 0 && missingChapterSemantic.length === 0 ? 'PASS' : 'FAIL'}

## Missing Chunk Files

${missingSemantic.length ? missingSemantic.map((x) => `- ${x.ChunkId}`).join('\n') : '- None'}

## Missing Chapter Files

${missingChapterSemantic.length ? missingChapterSemantic.map((x) => `- CH${String(x.ChapterIndex).padStart(3, '0')} ${x.Title}`).join('\n') : '- None'}

## Scope Note

This validation proves mechanical coverage of the readable EPUB-derived chunks. It does not prove manual collation against other editions.
`);

console.log(JSON.stringify(totals, null, 2));
