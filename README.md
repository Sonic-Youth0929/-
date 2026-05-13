# 时也运也 / shi-ye-yun-ye

这是我用来把中国传统占卜书籍（1.0版本只包括了卜筮的经典流派，后续还会增加命理学内容），整理成可追溯、可检索、可上传到 Custom GPT Knowledge 或向量数据库的知识库。

这个skill和传统的吃书类书籍归纳整理不同的是，中国传统占卜理论需要反复理解、验证，一条线可以解释成多个链条，所以本skill尝试建立一套可以复核的证据链：来源是否可读、处理了哪些章节、每章 hash 是什么、切了哪些块、每块摘要和术语是什么、语义标注覆盖到哪里、还有哪些不能声称已经完成。

根据该skill制作的Custom GPT 链接：https://chatgpt.com/g/g-6a04956c9ca881919b02bb668f8c1815-shi-ye-yun-ye

## 核心用途

- 处理本地 EPUB、PDF OCR 文本、网页全文、章节材料。
- 生成 Markdown 知识库。
- 生成 raw section、chunk、summary、term CSV、manifest、coverage report。
- 对每个 chunk 和 chapter 做语义标注。
- 区分“已经机械覆盖”和“已经专家级理解”。
- 支持主文本 + 注解本的对读体系。

## 核心原则

不要在没有证据链时声称“已经完整吸收”。

Skill 会区分这些状态：

- `UNREADABLE_REQUIRES_OCR`
- `READABLE_BUT_NOT_INGESTED`
- `FULL_INGESTED_FROM_READABLE_WEB_SOURCE`
- `FULL_INGESTED_FROM_LOCAL_TEXT_OR_OCR`
- `SEMANTICALLY_INDEXED_AND_EXPERT_STYLE_ANNOTATED`
- `FINAL_CRITICAL_COMMENTARY`

最后一个状态只应在完成版本校勘、人工复核、问答验证后使用。

## 目录结构

```text
shi-ye-yun-ye/
  SKILL.md
  README.md
  GITHUB_UPLOAD.md
  LICENSE
  .gitignore
  agents/
    openai.yaml
  scripts/
    full_ingest_epub_book.ps1
    full_ingest_web_book.ps1
    semantic_ingest_generic_book.mjs
    semantic_ingest_web_book.mjs
```

## 依赖

- Codex Skills 支持。
- Windows PowerShell 5+。
- Node.js 18+。

当前脚本不依赖第三方 npm 包。

## 安装方式

把整个文件夹复制到 Codex skills 目录：

```powershell
Copy-Item -Recurse -Force `
  "C:\path\to\shi-ye-yun-ye" `
  "$env:USERPROFILE\.codex\skills\shi-ye-yun-ye"
```

然后重启或刷新 Codex skill。

## 典型调用方式

在 Codex 中这样请求：

```text
[$shi-ye-yun-ye](C:\Users\<你>\.codex\skills\shi-ye-yun-ye\SKILL.md)
请把这本书完整整理成知识库，并生成 coverage report、hash、chunks、semantic annotations。
```

## EPUB 全量入库

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\scripts\full_ingest_epub_book.ps1" `
  -EpubPath "C:\path\to\book.epub" `
  -OutRoot "C:\path\to\book_ingestion\book_id" `
  -BookTitle "Book Title" `
  -BookAuthor "Author" `
  -BookId "BOOKID"
```

输出包括：

- `raw_chapters/`
- `chunks/`
- `chunk_summaries/`
- `chunk_terms/`
- `manifests/`
- `reports/`
- `knowledge_bases/`

## 通用语义标注

```powershell
node ".\scripts\semantic_ingest_generic_book.mjs" `
  --workspace="C:/path/to/workspace" `
  --root="C:/path/to/book_ingestion/book_id" `
  --book-title="Book Title" `
  --book-author="Author" `
  --source="C:/path/to/source.epub"
```

输出包括：

- `semantic_annotations/chunks/`
- `semantic_annotations/chapters/`
- `manifests/semantic_manifest.csv`
- `manifests/semantic_totals.json`
- `reports/expert_semantic_ingestion_report.md`
- `reports/semantic_validation_report.md`

## 网页全文入库

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\scripts\full_ingest_web_book.ps1" `
  -BaseUrl "https://example.com/book/" `
  -OutRoot "C:\path\to\book_ingestion\book_id" `
  -BookTitle "Book Title" `
  -BookId "BOOKID"
```

网页脚本是模板，默认适合章节索引清晰的网站。换新网站前必须检查 HTML、编码、链接规则和正文抽取规则。

## 知识库输出适合做什么

- 上传 Custom GPT Knowledge。
- 导入向量数据库。
- 建立读书知识库。
- 做主文本和注解本对读。
- 检索章节、术语、规则、断语、案例、版本校勘。

## 重要安全规则

- 不使用盗版镜像、泄露文件、付费墙绕过或未授权电子书下载。
- 优先使用用户提供的本地文件、本地 OCR、合法公开全文。
- 不伪造页码、章节号、来源位置。
- 对版权文本避免长篇逐字复现，优先做转述、概念映射、检索摘要。
- 对医学、法律、投资等高风险内容，只做文献解释，不做现实建议。

## 适合的最终工作流

1. 读取来源并判断可读性。
2. 全量抽取文本。
3. 保存章节与 hash。
4. 切块并保存来源回链。
5. 生成摘要、术语和 manifest。
6. 生成 coverage report。
7. 语义标注规则、断语、案例、作者评注、术语。
8. 生成 semantic validation。
9. 再做人工复核、版本校勘和问答测试。

## 限制

这个 skill 能证明“处理覆盖”，但不能自动证明“最终学术定本”或“完美专家理解”。对于古籍、注本、异本、OCR 文本，仍需人工复核和校勘。

