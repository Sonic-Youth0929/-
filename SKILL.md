---
name: shi-ye-yun-ye
description: Full, auditable book-ingestion and knowledge-base workflow for books, PDFs, OCR text, legal web full texts, notes, and chapter collections. Use when asked to fully read, ingest, audit, chunk, summarize, semantically annotate, build a retrieval knowledge system, validate coverage, or prove what has and has not been absorbed from a book or corpus. Especially useful for scanned PDFs, broken text layers, alternative readable web sources, Custom GPT Knowledge, vector databases, and expert-style chapter-by-chapter semantic review.
---

# 时也运也

## Purpose

Turn a book or corpus into an auditable, retrieval-ready knowledge system. Do not merely summarize. Produce evidence that shows what was readable, what was processed, what was chunked, what was semantically annotated, and what remains unverified.

## Core Rule

Never claim full-book absorption unless there is a manifest proving coverage. Distinguish:

- `UNREADABLE_REQUIRES_OCR`
- `READABLE_BUT_NOT_INGESTED`
- `FULL_INGESTED_FROM_READABLE_WEB_SOURCE`
- `FULL_INGESTED_FROM_LOCAL_TEXT_OR_OCR`
- `SEMANTICALLY_INDEXED_AND_EXPERT_STYLE_ANNOTATED`
- `FINAL_CRITICAL_COMMENTARY` only after manual/variant review and QA validation

## Workflow

### 1. Readability Audit

For every user file and candidate web source, record:

- title, author, path/URL, source type
- access status
- readability status
- page count or chapter count
- character count when extractable
- blockers: image-only scan, broken text layer, OCR needed, 403/429, captcha, encoding issue, catalog-only page
- source role: primary image source, readable text source, reference source, candidate only

Output a source audit table when multiple sources exist.

### 2. Source Selection

Use sources in this order:

1. user-provided clean text or OCR
2. local PDF text layer if readable
3. local OCR from the user's PDF
4. public-domain or legally available online full text
5. catalog/reference pages only for structure, not 正文

Do not use piracy mirrors, leaked files, paywall bypasses, or unauthorized ebook downloads. If a web text replaces an unreadable PDF, say so explicitly.

### 3. Full Ingestion

For the selected readable source, produce:

- `raw_chapters/`: one text file per chapter or source unit
- one SHA256 per chapter
- combined full text and combined SHA256
- `chunks/`: source-linked chunk files
- `chunk_summaries/`: one summary per chunk
- `chunk_terms/`: terms per chunk
- `manifests/chapters_manifest.csv`
- `manifests/chunks_manifest.csv`
- `manifests/terms_aggregate.csv`
- `reports/coverage_report.md`
- `knowledge_bases/<book>_full_ingestion_index.md`

Each chunk must include:

- chunk id
- book title
- chapter title
- source URL or page range
- chunk index
- char count
- chunk SHA256
- source backlink

### 4. Semantic Ingestion

After full ingestion, create expert-style semantic annotation:

- detect rules and dicta
- detect examples/cases
- detect authorial commentary
- extract terms
- classify chapter/category
- create one semantic annotation per chunk
- create one aggregate annotation per chapter
- generate `expert_semantic_ingestion_report.md`
- generate `semantic_validation_report.md`

Keep machine-detected cues separate from final scholarly interpretation. Label uncertain or low-density chunks.

### 5. Validation

Before final response, check:

- chapter count equals manifest count
- chunk count equals manifest count
- every chunk has annotation, summary, terms, and source backlink
- hashes match saved raw text
- coverage report states source scope
- semantic report states what it proves and what it does not prove

If local PDF was not OCRed, keep it labeled separately even if web full text was fully processed.

## Script Templates

Use bundled scripts when the source is a chapter-indexed web text or a readable local EPUB. For other layouts, inspect the source first and adapt the extractor before claiming coverage.

### Web full ingestion

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<skill>/scripts/full_ingest_web_book.ps1" `
  -BaseUrl "https://example.com/book/" `
  -OutRoot "C:\path\to\book_ingestion\book_id" `
  -BookTitle "Book Title" `
  -BookId "BOOKID"
```

This script is a tested template. It assumes a chapter index with `z*.html`-style links and GB2312 HTML by default. For different sites, inspect the HTML and adapt the link regex, encoding, and body extraction section before running.

### Local EPUB full ingestion

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<skill>/scripts/full_ingest_epub_book.ps1" `
  -EpubPath "C:\path\to\book.epub" `
  -OutRoot "C:\path\to\book_ingestion\book_id" `
  -BookTitle "Book Title" `
  -BookAuthor "Author" `
  -BookId "BOOKID"
```

This script reads EPUB spine HTML, converts readable HTML to text, infers sections from headings, saves per-section raw text, hashes, chunks, chunk summaries, term CSVs, manifests, a coverage report, and a knowledge index. If the EPUB is one large HTML file, report that chapter boundaries are inferred. Do not fabricate missing headings; preserve source irregularities in the reports.

### Generic semantic ingestion

```powershell
node "<skill>/scripts/semantic_ingest_generic_book.mjs" `
  --workspace="C:/path/to/workspace" `
  --root="C:/path/to/book_ingestion/book_id" `
  --book-title="Book Title" `
  --book-author="Author" `
  --source="C:/path/or/source/url"
```

For a known domain or book family, add a book-specific synthesis after reading the generated annotations. Do not reuse conclusions from a different book. The semantic pass proves auditable coverage and retrieval structure; it does not prove a final critical edition or perfect expert mastery.

## Output Language

Use the user's language. For Chinese classical texts, preserve original terminology but paraphrase long passages. Avoid long verbatim reproduction of copyrighted material.

## Final Answer Requirements

Report:

- ingestion status
- coverage numbers
- key files and directories
- whether full text was processed
- whether semantic annotation was completed
- what still cannot be claimed

Be honest: auditable processing is not the same as perfect understanding.
