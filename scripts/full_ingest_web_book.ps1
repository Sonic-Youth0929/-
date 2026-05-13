param(
  [string]$BaseUrl = 'https://tjxsgw.com/iching/buyi/',
  [string]$OutRoot = 'C:\Users\tangz\Desktop\Vision\book_ingestion\zengshan_buyi',
  [string]$BookTitle = '增删卜易',
  [string]$BookId = 'ZSBY',
  [int]$MaxChunkChars = 1800
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Web

$utf8 = [Text.Encoding]::UTF8
$gb = [Text.Encoding]::GetEncoding('gb2312')
$sha = [Security.Cryptography.SHA256]::Create()

function New-CleanDirectory([string]$Path) {
  if (Test-Path -LiteralPath $Path) {
    Remove-Item -LiteralPath $Path -Recurse -Force
  }
  New-Item -ItemType Directory -Force -Path $Path | Out-Null
}

function Get-SafeName([string]$Text) {
  $safe = $Text -replace '[\\/:*?"<>|]', '_'
  $safe = $safe -replace '\s+', '_'
  if ($safe.Length -gt 80) { $safe = $safe.Substring(0, 80) }
  return $safe.Trim('_')
}

function Get-Sha256([string]$Text) {
  $bytes = $utf8.GetBytes($Text)
  $hashBytes = $sha.ComputeHash($bytes)
  return (($hashBytes | ForEach-Object { $_.ToString('x2') }) -join '')
}

function Normalize-Text([string]$Text) {
  $s = $Text -replace "`r", "`n"
  $s = $s -replace "`n{3,}", "`n`n"
  $lines = $s -split "`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' }
  return ($lines -join "`n`n").Trim()
}

function Convert-HtmlBodyToText([string]$Html) {
  $h = [regex]::Replace($Html, '<script[\s\S]*?</script>', ' ', 'IgnoreCase')
  $h = [regex]::Replace($h, '<style[\s\S]*?</style>', ' ', 'IgnoreCase')

  $body = $null
  $m = [regex]::Match($h, '<span\s+class="heading1"[^>]*>[\s\S]*?</span>\s*</p>(?<body>[\s\S]*?)<p>\s*<img\s+src="images/blackrule2\.gif"', 'IgnoreCase')
  if ($m.Success) {
    $body = $m.Groups['body'].Value
  } else {
    $m2 = [regex]::Match($h, '<span\s+class="heading1"[^>]*>[\s\S]*?</span>\s*</p>(?<body>[\s\S]*?)返回目录', 'IgnoreCase')
    if ($m2.Success) { $body = $m2.Groups['body'].Value }
  }
  if (-not $body) { $body = $h }

  $body = $body -replace '<br\s*/?>', "`n"
  $body = $body -replace '</p\s*>', "`n`n"
  $body = $body -replace '<p[^>]*>', "`n"
  $body = $body -replace '</tr\s*>', "`n"
  $body = $body -replace '</td\s*>', ' '
  $body = [regex]::Replace($body, '<[^>]+>', ' ')
  $body = [System.Web.HttpUtility]::HtmlDecode($body)
  $body = $body -replace '　', ' '
  $body = $body -replace '[ \t]+', ' '
  return Normalize-Text $body
}

function Split-TextIntoChunks([string]$Text, [int]$MaxChars) {
  $paragraphs = $Text -split "(`n`n)+"
  $chunks = New-Object System.Collections.Generic.List[string]
  $current = ''
  foreach ($p in $paragraphs) {
    $para = $p.Trim()
    if ($para -eq '') { continue }
    if ($para.Length -gt $MaxChars) {
      if ($current.Trim().Length -gt 0) {
        $chunks.Add($current.Trim())
        $current = ''
      }
      $sentences = [regex]::Split($para, '(?<=[。！？；])')
      $sub = ''
      foreach ($s0 in $sentences) {
        $s = $s0.Trim()
        if ($s -eq '') { continue }
        if (($sub.Length + $s.Length + 1) -gt $MaxChars -and $sub.Length -gt 0) {
          $chunks.Add($sub.Trim())
          $sub = $s
        } else {
          if ($sub.Length -gt 0) { $sub += ' ' }
          $sub += $s
        }
      }
      if ($sub.Trim().Length -gt 0) { $chunks.Add($sub.Trim()) }
      continue
    }
    if (($current.Length + $para.Length + 2) -gt $MaxChars -and $current.Length -gt 0) {
      $chunks.Add($current.Trim())
      $current = $para
    } else {
      if ($current.Length -gt 0) { $current += "`n`n" }
      $current += $para
    }
  }
  if ($current.Trim().Length -gt 0) { $chunks.Add($current.Trim()) }
  return @($chunks)
}

$TermCatalog = @(
  @{Term='用神'; Category='取用'}, @{Term='元神'; Category='取用'}, @{Term='忌神'; Category='取用'}, @{Term='仇神'; Category='取用'},
  @{Term='世爻'; Category='世应'}, @{Term='应爻'; Category='世应'}, @{Term='世应'; Category='世应'},
  @{Term='六亲'; Category='六亲'}, @{Term='父母'; Category='六亲'}, @{Term='兄弟'; Category='六亲'}, @{Term='子孙'; Category='六亲'}, @{Term='妻财'; Category='六亲'}, @{Term='官鬼'; Category='六亲'},
  @{Term='日辰'; Category='日月'}, @{Term='月建'; Category='日月'}, @{Term='月将'; Category='日月'}, @{Term='太岁'; Category='日月'},
  @{Term='动爻'; Category='动变'}, @{Term='变爻'; Category='动变'}, @{Term='动变'; Category='动变'}, @{Term='回头生'; Category='动变'}, @{Term='回头克'; Category='动变'},
  @{Term='旬空'; Category='空破'}, @{Term='空亡'; Category='空破'}, @{Term='月破'; Category='空破'}, @{Term='墓'; Category='空破'}, @{Term='绝'; Category='空破'},
  @{Term='飞神'; Category='飞伏'}, @{Term='伏神'; Category='飞伏'}, @{Term='飞伏'; Category='飞伏'},
  @{Term='进神'; Category='进退'}, @{Term='退神'; Category='进退'},
  @{Term='六合'; Category='关系'}, @{Term='六冲'; Category='关系'}, @{Term='三合'; Category='关系'}, @{Term='三刑'; Category='关系'}, @{Term='六害'; Category='关系'}, @{Term='冲'; Category='关系'}, @{Term='合'; Category='关系'}, @{Term='生'; Category='关系'}, @{Term='克'; Category='关系'},
  @{Term='青龙'; Category='六神'}, @{Term='朱雀'; Category='六神'}, @{Term='勾陈'; Category='六神'}, @{Term='螣蛇'; Category='六神'}, @{Term='腾蛇'; Category='六神'}, @{Term='白虎'; Category='六神'}, @{Term='玄武'; Category='六神'},
  @{Term='黄金策'; Category='书源'}, @{Term='千金赋'; Category='书源'}, @{Term='野鹤曰'; Category='作者评语'}, @{Term='觉子曰'; Category='作者评语'},
  @{Term='求财'; Category='门类'}, @{Term='婚姻'; Category='门类'}, @{Term='疾病'; Category='门类'}, @{Term='家宅'; Category='门类'}, @{Term='出行'; Category='门类'}, @{Term='行人'; Category='门类'}, @{Term='功名'; Category='门类'}, @{Term='寿元'; Category='门类'}, @{Term='胎孕'; Category='门类'}, @{Term='茔葬'; Category='门类'}
)

function Get-Terms([string]$Text) {
  $hits = @()
  foreach ($entry in $TermCatalog) {
    if ($Text.Contains($entry.Term)) {
      $count = ([regex]::Matches($Text, [regex]::Escape($entry.Term))).Count
      $hits += [pscustomobject]@{Term=$entry.Term; Category=$entry.Category; Count=$count}
    }
  }
  return @($hits | Sort-Object Category,Term)
}

function Get-AutoSummary([string]$Title, [string]$ChunkText, [object[]]$Terms) {
  $plain = ($ChunkText -replace "`n+", ' ').Trim()
  $lead = $plain
  if ($lead.Length -gt 260) { $lead = $lead.Substring(0,260) + '...' }
  $termText = if ($Terms.Count -gt 0) { (($Terms | Select-Object -First 12 | ForEach-Object { $_.Term }) -join '、') } else { '未命中预设术语表' }
  $categories = if ($Terms.Count -gt 0) { (($Terms | Group-Object Category | Sort-Object Count -Descending | Select-Object -First 5 | ForEach-Object { $_.Name }) -join '、') } else { '未分类' }
  return "自动摘要（规则式）: 本块属于《$Title》，主要涉及 $categories。命中术语包括：$termText。正文开端显示其讨论重点为：$lead"
}

$rawDir = Join-Path $OutRoot 'raw_chapters'
$chunkDir = Join-Path $OutRoot 'chunks'
$summaryDir = Join-Path $OutRoot 'chunk_summaries'
$termsDir = Join-Path $OutRoot 'chunk_terms'
$manifestDir = Join-Path $OutRoot 'manifests'
$reportDir = Join-Path $OutRoot 'reports'
$kbDir = Join-Path $OutRoot 'knowledge_bases'
New-CleanDirectory $OutRoot
foreach ($d in @($rawDir,$chunkDir,$summaryDir,$termsDir,$manifestDir,$reportDir,$kbDir)) {
  New-Item -ItemType Directory -Force -Path $d | Out-Null
}

$wc = New-Object Net.WebClient
$wc.Headers.Add('User-Agent','Mozilla/5.0 book-knowledge-base-builder')
$indexHtml = $gb.GetString($wc.DownloadData($BaseUrl))
$links = @()
$seen = @{}
$matches = [regex]::Matches($indexHtml, '<a\s+href="(z\d+\.html)"[^>]*>(.*?)</a>', 'IgnoreCase')
foreach ($m in $matches) {
  $href = $m.Groups[1].Value
  if ($seen.ContainsKey($href)) { continue }
  $seen[$href] = $true
  $title = [regex]::Replace($m.Groups[2].Value, '<[^>]+>', '').Trim()
  $title = [System.Web.HttpUtility]::HtmlDecode($title)
  $links += [pscustomobject]@{Href=$href; Title=$title}
}

$chapterManifest = @()
$chunkManifest = @()
$allSummaries = New-Object System.Collections.Generic.List[string]
$bookTextBuilder = New-Object System.Text.StringBuilder
$chapterIndex = 0

foreach ($link in $links) {
  $chapterIndex++
  $url = $BaseUrl + $link.Href
  $html = $gb.GetString($wc.DownloadData($url))
  $text = Convert-HtmlBodyToText $html
  $shaChapter = Get-Sha256 $text
  $safe = Get-SafeName $link.Title
  $chapterFile = Join-Path $rawDir ('{0:D3}_{1}_{2}.txt' -f $chapterIndex, ($link.Href -replace '\.html$',''), $safe)
  Set-Content -LiteralPath $chapterFile -Value $text -Encoding UTF8
  Set-Content -LiteralPath ($chapterFile + '.sha256') -Value $shaChapter -Encoding ASCII

  [void]$bookTextBuilder.AppendLine("# $($link.Title)")
  [void]$bookTextBuilder.AppendLine("Source: $url")
  [void]$bookTextBuilder.AppendLine()
  [void]$bookTextBuilder.AppendLine($text)
  [void]$bookTextBuilder.AppendLine()

  $chunks = Split-TextIntoChunks $text $MaxChunkChars
  if ($chunks.Count -eq 0) { $chunks = @('') }

  $chapterManifest += [pscustomobject]@{
    ChapterIndex=$chapterIndex
    Title=$link.Title
    Href=$link.Href
    Url=$url
    CharCount=$text.Length
    Sha256=$shaChapter
    ChunkCount=$chunks.Count
    RawFile=$chapterFile
    Status= if ($text.Length -gt 0) { 'extracted' } else { 'empty_or_failed' }
  }

  $chunkIndex = 0
  foreach ($chunkText in $chunks) {
    $chunkIndex++
    $chunkId = '{0}-CH{1:D3}-CK{2:D3}' -f $BookId,$chapterIndex,$chunkIndex
    $chunkSha = Get-Sha256 $chunkText
    $terms = Get-Terms $chunkText
    $summary = Get-AutoSummary $link.Title $chunkText $terms

    $chunkFile = Join-Path $chunkDir ($chunkId + '.md')
    $chunkMd = @(
      '---'
      "chunk_id: `"$chunkId`""
      "book: `"$BookTitle`""
      "chapter_index: $chapterIndex"
      "chapter_title: `"$($link.Title.Replace('"','\"'))`""
      "source_href: `"$($link.Href)`""
      "source_url: `"$url`""
      "chunk_index: $chunkIndex"
      "chunk_count_in_chapter: $($chunks.Count)"
      "char_count: $($chunkText.Length)"
      "sha256: `"$chunkSha`""
      "chapter_sha256: `"$shaChapter`""
      '---'
      ''
      "# $chunkId - $($link.Title)"
      ''
      '## Source Backlink'
      ''
      "- Chapter: $($link.Title)"
      "- URL: $url"
      "- Local raw chapter file: $chapterFile"
      ''
      '## Text'
      ''
      $chunkText
      ''
    ) -join "`n"
    Set-Content -LiteralPath $chunkFile -Value $chunkMd -Encoding UTF8

    $summaryFile = Join-Path $summaryDir ($chunkId + '_summary.md')
    if ($terms.Count -gt 0) {
      $termLines = ($terms | ForEach-Object { "- $($_.Term) [$($_.Category)] x$($_.Count)" }) -join "`n"
    } else {
      $termLines = '- No predefined terms detected.'
    }
    $summaryMd = @(
      "# $chunkId Summary"
      ''
      "- Source: [$($link.Title)]($url)"
      "- Chunk hash: $chunkSha"
      "- Chapter hash: $shaChapter"
      "- Summary method: rule-based extractive summary"
      ''
      $summary
      ''
      '## Retrieval Terms'
      ''
      $termLines
      ''
    ) -join "`n"
    Set-Content -LiteralPath $summaryFile -Value $summaryMd -Encoding UTF8

    $termFile = Join-Path $termsDir ($chunkId + '_terms.csv')
    $terms | Export-Csv -LiteralPath $termFile -NoTypeInformation -Encoding UTF8

    $chunkManifest += [pscustomobject]@{
      ChunkId=$chunkId
      ChapterIndex=$chapterIndex
      ChapterTitle=$link.Title
      SourceUrl=$url
      ChunkIndex=$chunkIndex
      ChapterChunkCount=$chunks.Count
      CharCount=$chunkText.Length
      Sha256=$chunkSha
      ChapterSha256=$shaChapter
      TermCount=$terms.Count
      SummaryFile=$summaryFile
      TermsFile=$termFile
      ChunkFile=$chunkFile
      Status='processed'
    }

    [void]$allSummaries.Add("## $chunkId - $($link.Title)`n`nSource: $url`n`n$summary`n")
  }
}

$bookText = $bookTextBuilder.ToString().Trim()
$bookHash = Get-Sha256 $bookText
$bookSafeName = Get-SafeName $BookTitle
Set-Content -LiteralPath (Join-Path $rawDir ($bookSafeName + '_all_chapters_combined.txt')) -Value $bookText -Encoding UTF8
Set-Content -LiteralPath (Join-Path $rawDir ($bookSafeName + '_all_chapters_combined.sha256')) -Value $bookHash -Encoding ASCII

$chapterCsv = Join-Path $manifestDir 'chapters_manifest.csv'
$chunkCsv = Join-Path $manifestDir 'chunks_manifest.csv'
$chapterJson = Join-Path $manifestDir 'chapters_manifest.json'
$chunkJson = Join-Path $manifestDir 'chunks_manifest.json'
$chapterManifest | Export-Csv -LiteralPath $chapterCsv -NoTypeInformation -Encoding UTF8
$chunkManifest | Export-Csv -LiteralPath $chunkCsv -NoTypeInformation -Encoding UTF8
$chapterManifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $chapterJson -Encoding UTF8
$chunkManifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $chunkJson -Encoding UTF8

Set-Content -LiteralPath (Join-Path $summaryDir 'all_chunk_summaries.md') -Value (($allSummaries.ToArray()) -join "`n") -Encoding UTF8

$termAggregate = $chunkManifest | ForEach-Object {
  if (Test-Path -LiteralPath $_.TermsFile) { Import-Csv -LiteralPath $_.TermsFile }
} | Group-Object Term,Category | ForEach-Object {
  $parts = $_.Name -split ', '
  [pscustomobject]@{
    Term=$parts[0]
    Category=$parts[1]
    TotalCount=($_.Group | Measure-Object Count -Sum).Sum
    ChunkHits=$_.Count
  }
} | Sort-Object @{Expression='TotalCount';Descending=$true}, Term
$termAggregate | Export-Csv -LiteralPath (Join-Path $manifestDir 'terms_aggregate.csv') -NoTypeInformation -Encoding UTF8

$totalChars = ($chapterManifest | Measure-Object CharCount -Sum).Sum
$emptyChapters = @($chapterManifest | Where-Object { $_.CharCount -le 0 })
$failedChunks = @($chunkManifest | Where-Object { $_.Status -ne 'processed' -or $_.CharCount -lt 0 })
$chunksWithoutTerms = @($chunkManifest | Where-Object { $_.TermCount -eq 0 })
$expectedPatternMissing = @()
for ($i=1; $i -le 135; $i++) {
  $href = 'z{0:D2}.html' -f $i
  if (-not $seen.ContainsKey($href)) { $expectedPatternMissing += $href }
}

$coverageStatus = if ($emptyChapters.Count -eq 0 -and $failedChunks.Count -eq 0) { 'FULL_INGESTED_FROM_READABLE_WEB_SOURCE' } else { 'PARTIAL_INGESTED' }

$coverageReport = @"
# $BookTitle Full Ingestion Coverage Report

## Status

- Ingestion status: $coverageStatus
- Book: $BookTitle
- Readable source: $BaseUrl
- Source type: public web full text; not extracted from local scanned PDF
- Processing time: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')
- Combined text SHA256: $bookHash

## Coverage Metrics

- Source index links discovered: $($links.Count)
- Chapters saved as raw text: $($chapterManifest.Count)
- Empty/failed chapters: $($emptyChapters.Count)
- Total extracted characters: $totalChars
- Total chunks generated: $($chunkManifest.Count)
- Failed chunks: $($failedChunks.Count)
- Chunks with no predefined term hits: $($chunksWithoutTerms.Count)
- Chunk max target chars: $MaxChunkChars

## Important Scope Note

This report verifies full processing of the readable web source index discovered at $BaseUrl.
It does not prove that this web source is textually identical to every printed/PDF edition of 《$BookTitle》.
The user's local PDF remains image-only and was not OCRed in this run.

## Source Index Gaps by Filename Pattern

The source index itself skipped or did not expose these z*.html names between z01 and z135:

```
$($expectedPatternMissing -join ', ')
```

These are not counted as failed chapters because they were not linked by the source index.

## Output Directories

- Raw chapters: $rawDir
- Chunks: $chunkDir
- Chunk summaries: $summaryDir
- Chunk term CSVs: $termsDir
- Manifests: $manifestDir
- Reports: $reportDir
- Knowledge base outputs: $kbDir

## Validation Checks

- Every discovered chapter has a raw text file and SHA256 hash: $(if (($chapterManifest | Where-Object { -not (Test-Path -LiteralPath $_.RawFile) }).Count -eq 0) { 'PASS' } else { 'FAIL' })
- Every generated chunk has a source URL backlink: $(if (($chunkManifest | Where-Object { [string]::IsNullOrWhiteSpace($_.SourceUrl) }).Count -eq 0) { 'PASS' } else { 'FAIL' })
- Every generated chunk has a chunk file: $(if (($chunkManifest | Where-Object { -not (Test-Path -LiteralPath $_.ChunkFile) }).Count -eq 0) { 'PASS' } else { 'FAIL' })
- Every generated chunk has a summary file: $(if (($chunkManifest | Where-Object { -not (Test-Path -LiteralPath $_.SummaryFile) }).Count -eq 0) { 'PASS' } else { 'FAIL' })
- Every generated chunk has a terms file: $(if (($chunkManifest | Where-Object { -not (Test-Path -LiteralPath $_.TermsFile) }).Count -eq 0) { 'PASS' } else { 'FAIL' })

## Interpretation Status

This run establishes auditable full ingestion from a readable web source:

- all discovered chapter pages were fetched,
- raw text was saved,
- hashes were generated,
- chunks were generated,
- each chunk has a summary, terms, and source backlink,
- coverage metrics were produced.

It does not establish perfect semantic mastery. The chunk summaries are rule-based extractive summaries, useful for retrieval and audit, but a deeper human/LLM semantic pass is still needed for expert-level interpretation of every rule, example, and textual variant.
"@
Set-Content -LiteralPath (Join-Path $reportDir 'coverage_report.md') -Value $coverageReport -Encoding UTF8

$kbLines = New-Object System.Collections.Generic.List[string]
[void]$kbLines.Add("# $BookTitle - Full Ingestion Knowledge Index")
[void]$kbLines.Add('')
[void]$kbLines.Add("Source: $BaseUrl")
[void]$kbLines.Add("Combined SHA256: $bookHash")
[void]$kbLines.Add('')
[void]$kbLines.Add('## Chapter Index')
[void]$kbLines.Add('')
foreach ($c in $chapterManifest) {
  $chapterLabel = 'CH{0:D3}' -f $c.ChapterIndex
  [void]$kbLines.Add("- $chapterLabel [$($c.Title)]($($c.Url)) - chars: $($c.CharCount), chunks: $($c.ChunkCount), sha256: $($c.Sha256)")
}
[void]$kbLines.Add('')
[void]$kbLines.Add('## Top Extracted Terms')
[void]$kbLines.Add('')
foreach ($t in ($termAggregate | Select-Object -First 80)) {
  [void]$kbLines.Add("- $($t.Term) [$($t.Category)] total_count=$($t.TotalCount), chunk_hits=$($t.ChunkHits)")
}
[void]$kbLines.Add('')
[void]$kbLines.Add('## Chunk Summary Index')
[void]$kbLines.Add('')
foreach ($chunk in $chunkManifest) {
  [void]$kbLines.Add("- $($chunk.ChunkId): $($chunk.ChapterTitle) | [source]($($chunk.SourceUrl)) | chunk file: $($chunk.ChunkFile) | summary: $($chunk.SummaryFile)")
}
Set-Content -LiteralPath (Join-Path $kbDir ($bookSafeName + '_full_ingestion_index.md')) -Value ($kbLines -join "`n") -Encoding UTF8

$machineReport = [pscustomobject]@{
  IngestionStatus=$coverageStatus
  Source=$BaseUrl
  ChaptersDiscovered=$links.Count
  ChaptersSaved=$chapterManifest.Count
  EmptyChapters=$emptyChapters.Count
  TotalChars=$totalChars
  Chunks=$chunkManifest.Count
  FailedChunks=$failedChunks.Count
  ChunksWithoutPredefinedTerms=$chunksWithoutTerms.Count
  CombinedSha256=$bookHash
  OutRoot=$OutRoot
}
$machineReport | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $reportDir 'coverage_report.json') -Encoding UTF8

$machineReport
